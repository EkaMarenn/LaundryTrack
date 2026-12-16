<?php

namespace App\Services;

use App\Models\Order;
use App\Models\OrderDetail;
use App\Models\OrderStatusHistory;
use App\Models\Service;
use App\Models\User;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

class OrderService
{
    private function bustCustomerDashboardCache(int $userId): void
    {
        Cache::forget("cust_dash:{$userId}");
    }

    /**
     * Create a new order for a customer (or via admin on behalf of a customer).
     */
    public function createOrder(array $data, User $customer, ?User $actor = null): Order
    {
        $service = Service::where('id', $data['service_id'] ?? null)->first();

        if (!$service || !$service->is_available) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Layanan yang dipilih tidak tersedia.'], 422)
            );
        }

        return DB::transaction(function () use ($data, $customer, $service, $actor) {
            $number = OrderNumberGenerator::generate();
            $attempts = 0;
            while (Order::where('order_number', $number)->exists() && $attempts < 5) {
                $number = OrderNumberGenerator::generate();
                $attempts++;
            }

            $estimated = !empty($data['estimated_completion_at'])
                ? \Carbon\Carbon::parse($data['estimated_completion_at'])
                : now()->addHours($service->duration_hours);

            $weight = array_key_exists('weight_kg', $data) && $data['weight_kg'] !== null && $data['weight_kg'] !== ''
                ? (float) $data['weight_kg'] : null;
            $totalPrice = $weight !== null ? (float) round($weight * $service->price_per_kg, 2) : null;

            $order = Order::create([
                'order_number' => $number,
                'user_id' => $customer->id,
                'service_id' => $service->id,
                'weight_kg' => $weight,
                'notes' => $data['notes'] ?? null,
                'status' => 'order_received',
                'estimated_completion_at' => $estimated,
                'total_price' => $totalPrice,
                'payment_status' => Order::PAYMENT_UNPAID,
            ]);

            $this->createDetails($order, $data['items'] ?? null, $service, $weight);

            OrderStatusHistory::create([
                'order_id' => $order->id,
                'status' => 'order_received',
                'changed_by_id' => $actor?->id,
                'notes' => 'Pesanan dibuat' . ($actor ? ' oleh admin.' : ' oleh pelanggan.'),
                'created_at' => now(),
            ]);

            return $order->load(['service', 'details', 'statusHistories']);
        });
    }

    public function confirmOrder(Order $order, User $actor): Order
    {
        if ($order->status !== 'order_received') {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Hanya pesanan berstatus Pesanan Diterima yang dapat dikonfirmasi.'], 409)
            );
        }
        if ($order->isConfirmed()) {
            return $order;
        }
        $order->update([
            'confirmed_at' => now(),
            'confirmed_by' => $actor->id,
        ]);
        return $order;
    }

    public function updateOrder(Order $order, array $data): bool
    {
        if ($order->status === 'completed') {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Pesanan yang sudah selesai tidak dapat diubah.'], 422)
            );
        }
        if ($order->status !== 'order_received' || $order->isConfirmed()) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Info pesanan hanya dapat diedit saat Pesanan Diterima dan belum dikonfirmasi.'], 409)
            );
        }

        if (isset($data['service_id'])) {
            $service = Service::find($data['service_id']);
            if (!$service || !$service->is_available) {
                throw new \Illuminate\Http\Exceptions\HttpResponseException(
                    response()->json(['success' => false, 'message' => 'Layanan tujuan tidak tersedia.'], 422)
                );
            }
        }

        return DB::transaction(function () use ($order, $data) {
            $updates = [];
            if (array_key_exists('service_id', $data)) $updates['service_id'] = $data['service_id'];
            if (array_key_exists('notes', $data)) $updates['notes'] = $data['notes'];
            if (array_key_exists('estimated_completion_at', $data)) $updates['estimated_completion_at'] = $data['estimated_completion_at'];

            $order->fill($updates);
            $service = Service::find($order->service_id);

            // Recalculate totals/details from single source of truth (service + weight)
            if ($service) {
                if ($order->weight_kg !== null && (float)$order->weight_kg > 0) {
                    $order->total_price = round((float)$order->weight_kg * (float)$service->price_per_kg, 2);
                } else {
                    // weight not set yet -> keep total empty
                    $order->total_price = null;
                }
                $this->syncOrderDetail($order, $service, $order->weight_kg !== null ? (float)$order->weight_kg : null);
            }

            $order->save();
            return true;
        });
    }

    /**
     * Admin inputs the received weight. Locked after confirmation (2-step on client). Backend enforces lock.
     */
    public function inputWeight(Order $order, float $weight, ?User $actor = null, bool $lock = true): Order
    {
        if ($order->status === 'completed') {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Berat pesanan yang sudah selesai tidak dapat diubah.'], 422)
            );
        }
        if (!$order->isConfirmed()) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Pesanan harus dikonfirmasi terlebih dahulu sebelum mengisi berat.'], 409)
            );
        }
        if ($order->weight_locked_at !== null) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Berat sudah dikunci dan tidak dapat diubah lagi.'], 409)
            );
        }

        $service = $order->service()->firstOrFail();
        $total = (float) round($weight * (float) $service->price_per_kg, 2);

        return DB::transaction(function () use ($order, $weight, $service, $total, $actor, $lock) {
            $order->update([
                'weight_kg' => $weight,
                'total_price' => $total,
                'weight_locked_at' => $lock ? now() : null,
                'weight_locked_by' => $lock ? $actor?->id : null,
            ]);

            $this->syncOrderDetail($order, $service, $weight);

            return $order;
        });
    }

    private function assertPayable(Order $order): void
    {
        if (!$order->isReadyOrBeyond()) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Pembayaran hanya dapat dilakukan setelah pesanan berstatus Siap Diambil.'], 409)
            );
        }
        if ($order->weight_locked_at === null || $order->weight_kg === null) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Berat cucian harus dikunci sebelum pembayaran.'], 409)
            );
        }
        if ($order->total_price === null || (float)$order->total_price <= 0) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Total pembayaran belum tersedia.'], 409)
            );
        }
    }

    /**
     * Customer chooses payment method (cash / transfer) and optional channel.
     */
    public function setPaymentMethod(Order $order, string $method, ?string $channel = null): Order
    {
        $this->assertPayable($order);
        if (in_array($order->payment_status, [Order::PAYMENT_VERIFIED, 'paid'], true)) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Pesanan ini sudah lunas/diverifikasi, metode pembayaran tidak dapat diubah.'], 422)
            );
        }
        $order->update([
            'payment_method' => $method,
            'payment_channel' => $method === 'transfer' ? $channel : null,
        ]);
        return $order;
    }

    /**
     * Customer reports payment made (or confirms cash intent) -> paid_pending.
     */
    public function markPaidByCustomer(Order $order): Order
    {
        $this->assertPayable($order);
        if ($order->payment_status === Order::PAYMENT_VERIFIED) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Pembayaran sudah diverifikasi.'], 409)
            );
        }
        if ($order->payment_status === Order::PAYMENT_PENDING) {
            return $order; // idempotent
        }
        if ($order->payment_method === null) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Pilih metode pembayaran terlebih dahulu.'], 422)
            );
        }
        $order->update([
            'payment_status' => Order::PAYMENT_PENDING,
            'paid_at' => now(),
        ]);
        return $order;
    }

    /**
     * Admin verifies payment. Only allowed transition to verified.
     */
    public function verifyPayment(Order $order, User $admin): Order
    {
        $this->assertPayable($order);
        if ($order->payment_status === Order::PAYMENT_VERIFIED) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Pembayaran sudah diverifikasi dan tidak dapat diubah.'], 409)
            );
        }
        if (!in_array($order->payment_status, [Order::PAYMENT_UNPAID, Order::PAYMENT_PENDING], true)) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Status pembayaran tidak valid untuk diverifikasi.'], 409)
            );
        }
        // cash can go unpaid->verified, transfer/non-cash should be paid_pending first (but allow admin override for cash)
        if ($order->payment_status === Order::PAYMENT_UNPAID && $order->payment_method !== 'cash') {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Customer harus melaporkan pembayaran terlebih dahulu sebelum diverifikasi.'], 409)
            );
        }
        if ($order->payment_method === null) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Pelanggan belum memilih metode pembayaran.'], 422)
            );
        }

        $now = now();
        $order->update([
            'payment_status' => Order::PAYMENT_VERIFIED,
            'paid_at' => $order->paid_at ?? $now,
            'verified_at' => $now,
            'verified_by' => $admin->id,
        ]);
        return $order;
    }

    /** Backward compat name */
    public function confirmPayment(Order $order, ?User $admin = null): Order
    {
        if ($admin) return $this->verifyPayment($order, $admin);
        $order->update(['payment_status' => Order::PAYMENT_VERIFIED, 'paid_at' => $order->paid_at ?? now(), 'verified_at' => now()]);
        return $order;
    }

    /**
     * Update order status (admin only) and record the audit trail.
     */
    public function updateStatus(Order $order, array $data, User $actor): bool
    {
        $newStatus = $data['status'];
        if ($newStatus === $order->status) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Status pesanan sudah ' . Order::STATUS_LABELS[$order->status] . '.'], 422)
            );
        }
        $currentIndex = $order->statusIndex();
        $newIndex = array_search($newStatus, Order::STATUSES, true);
        if ($newIndex < $currentIndex) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Status tidak boleh dikembalikan ke tahap sebelumnya.'], 422)
            );
        }

        if ($newStatus !== 'order_received' && !$order->isConfirmed()) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Pesanan harus dikonfirmasi admin sebelum diproses lebih lanjut.'], 409)
            );
        }

        // Must have locked weight before progressing beyond order_received
        if ($newStatus !== 'order_received' && $order->weight_locked_at === null) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json(['success' => false, 'message' => 'Berat cucian harus diisi dan dikunci sebelum status diproses lebih lanjut.'], 422)
            );
        }

        if ($newStatus === 'completed') {
            if ($order->status !== 'ready_for_pickup') {
                throw new \Illuminate\Http\Exceptions\HttpResponseException(
                    response()->json(['success' => false, 'message' => 'Status Selesai hanya dapat dipilih dari status Siap Diambil.'], 409)
                );
            }
            if ($order->payment_status !== Order::PAYMENT_VERIFIED) {
                throw new \Illuminate\Http\Exceptions\HttpResponseException(
                    response()->json(['success' => false, 'message' => 'Pembayaran belum diverifikasi. Verifikasi pembayaran terlebih dahulu sebelum menyelesaikan pesanan.'], 409)
                );
            }
        }

        $order->update(['status' => $newStatus]);

        OrderStatusHistory::create([
            'order_id' => $order->id,
            'status' => $newStatus,
            'changed_by_id' => $actor->id,
            'notes' => $data['notes'] ?? null,
            'created_at' => now(),
        ]);
        return true;
    }

    private function createDetails(Order $order, ?array $items, Service $service, ?float $weight = null): void
    {
        if (!empty($items)) {
            // explicit items: keep but recalc subtotal from service price
            $price = (float) $service->price_per_kg;
            foreach ($items as $item) {
                $w = (float) ($item['weight_kg'] ?? 0);
                OrderDetail::create([
                    'order_id' => $order->id,
                    'item_name' => $item['item_name'] ?: $service->name,
                    'quantity' => (int) ($item['quantity'] ?? 1),
                    'weight_kg' => $w,
                    'price_per_kg' => $price,
                    'subtotal' => round($w * $price, 2),
                ]);
            }
            $this->recalculateOrderTotal($order);
            return;
        }
        $this->syncOrderDetail($order, $service, $weight);
    }

    /**
     * Single source of truth for order detail snapshot + total.
     */
    private function syncOrderDetail(Order $order, Service $service, ?float $weight): void
    {
        $price = (float) $service->price_per_kg;
        $hasWeight = $weight !== null && $weight > 0;
        $subtotal = $hasWeight ? round($weight * $price, 2) : 0.0;

        // Keep one primary detail row (legacy name 'Cucian' or previous service name)
        $detail = $order->details()->orderBy('id')->first();
        $payload = [
            'item_name' => $service->name,
            'quantity' => 1,
            'weight_kg' => $hasWeight ? $weight : 0,
            'price_per_kg' => $price,
            'subtotal' => $subtotal,
        ];
        if ($detail) {
            $detail->update($payload);
            // remove extra legacy rows if any
            $order->details()->where('id', '!=', $detail->id)->delete();
        } else {
            OrderDetail::create(array_merge(['order_id' => $order->id], $payload));
        }

        $order->total_price = $hasWeight ? $subtotal : null;
        // persist total if order already exists
        if ($order->exists) {
            $order->save();
        }
    }

    private function recalculateOrderTotal(Order $order): void
    {
        $sum = (float) $order->details()->sum('subtotal');
        $order->total_price = $sum > 0 ? round($sum, 2) : null;
        if ($order->exists) $order->save();
    }
}