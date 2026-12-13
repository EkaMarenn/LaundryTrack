<?php

namespace App\Services;

use App\Models\Order;
use App\Models\OrderDetail;
use App\Models\OrderStatusHistory;
use App\Models\Service;
use App\Models\User;
use Illuminate\Support\Facades\DB;

class OrderService
{
    /**
     * Create a new order for a customer (or via admin on behalf of a customer).
     *
     * @param  array{service_id?: int, weight_kg?: float|null, notes?: string, items?: array, estimated_completion_at?: string|null} $data
     * @param  User  $customer
     * @param  User|null  $actor  Admin who created the order, if any.
     * @return \App\Models\Order
     * @throws \Exception
     */
    public function createOrder(array $data, User $customer, ?User $actor = null): Order
    {
        $service = Service::where('id', $data['service_id'] ?? null)->first();

        if (!$service || !$service->is_available) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json([
                    'success' => false,
                    'message' => 'Layanan yang dipilih tidak tersedia.',
                ], 422)
            );
        }

        return DB::transaction(function () use ($data, $customer, $service, $actor) {
            $number = OrderNumberGenerator::generate();

            // Keep generating while a race creates a duplicate.
            $attempts = 0;
            while (Order::where('order_number', $number)->exists() && $attempts < 5) {
                $number = OrderNumberGenerator::generate();
                $attempts++;
            }

            $estimated = !empty($data['estimated_completion_at'])
                ? \Carbon\Carbon::parse($data['estimated_completion_at'])
                : now()->addHours($service->duration_hours);

            $weight = array_key_exists('weight_kg', $data) && $data['weight_kg'] !== null && $data['weight_kg'] !== ''
                ? (float) $data['weight_kg']
                : null;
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
                'payment_status' => 'unpaid',
            ]);

            if ($weight !== null) {
                $this->createDetails($order, $data['items'] ?? null, $service, $weight);
            }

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

    /**
     * Update an order's mutable fields (admin only).
     * Weight is intentionally NOT part of this payload: it is recorded via
     * a dedicated "input berat" action after the order is created.
     *
     * @param  array{service_id?: int, notes?: string|null, estimated_completion_at?: string|null} $data
     * @return bool
     */
    public function updateOrder(Order $order, array $data): bool
    {
        if ($order->status === 'completed') {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json([
                    'success' => false,
                    'message' => 'Pesanan yang sudah selesai tidak dapat diubah.',
                ], 422)
            );
        }

        if (isset($data['service_id'])) {
            $service = Service::find($data['service_id']);
            if (!$service || !$service->is_available) {
                throw new \Illuminate\Http\Exceptions\HttpResponseException(
                    response()->json([
                        'success' => false,
                        'message' => 'Layanan tujuan tidak tersedia.',
                    ], 422)
                );
            }
        }

        $updates = [];

        if (array_key_exists('service_id', $data)) {
            $updates['service_id'] = $data['service_id'];
        }
        if (array_key_exists('notes', $data)) {
            $updates['notes'] = $data['notes'];
        }
        if (array_key_exists('estimated_completion_at', $data)) {
            $updates['estimated_completion_at'] = $data['estimated_completion_at'];
        }

        // Recalculate price when the service changes (only if weight already recorded).
        if (isset($updates['service_id']) && $order->weight_kg !== null) {
            $service = Service::find($updates['service_id'] ?? $order->service_id);
            $updates['total_price'] = round((float) $order->weight_kg * (float) $service->price_per_kg, 2);
        }

        $order->update($updates);

        return true;
    }

    /**
     * Admin inputs the received weight AFTER the order was created.
     * Recalculates the total and updates the summary detail row.
     */
    public function inputWeight(Order $order, float $weight): Order
    {
        if ($order->status === 'completed') {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json([
                    'success' => false,
                    'message' => 'Berat pesanan yang sudah selesai tidak dapat diubah.',
                ], 422)
            );
        }

        $service = $order->service()->firstOrFail();
        $total = (float) round($weight * (float) $service->price_per_kg, 2);

        return DB::transaction(function () use ($order, $weight, $service, $total) {
            $order->update([
                'weight_kg' => $weight,
                'total_price' => $total,
            ]);

            $detail = $order->details()->where('item_name', 'Cucian')->first();
            if ($detail) {
                $detail->update([
                    'weight_kg' => $weight,
                    'price_per_kg' => $service->price_per_kg,
                    'subtotal' => $total,
                ]);
            } else {
                OrderDetail::create([
                    'order_id' => $order->id,
                    'item_name' => 'Cucian',
                    'quantity' => 1,
                    'weight_kg' => $weight,
                    'price_per_kg' => $service->price_per_kg,
                    'subtotal' => $total,
                ]);
            }

            return $order;
        });
    }

    /**
     * Customer chooses payment method (cash / transfer) and optional channel.
     */
    public function setPaymentMethod(Order $order, string $method, ?string $channel = null): Order
    {
        if ($order->payment_status === 'paid') {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json([
                    'success' => false,
                    'message' => 'Pesanan ini sudah lunas, metode pembayaran tidak dapat diubah.',
                ], 422)
            );
        }

        $order->update([
            'payment_method' => $method,
            'payment_channel' => $method === 'transfer' ? $channel : null,
        ]);

        return $order;
    }

    /**
     * Admin confirms payment received. Revenue only counted when paid.
     */
    public function confirmPayment(Order $order): Order
    {
        if ($order->payment_status === 'paid') {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json([
                    'success' => false,
                    'message' => 'Pesanan ini sudah ditandai lunas.',
                ], 422)
            );
        }

        if ($order->payment_method === null) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json([
                    'success' => false,
                    'message' => 'Pelanggan belum memilih metode pembayaran.',
                ], 422)
            );
        }

        if ($order->weight_kg === null || $order->total_price === null) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json([
                    'success' => false,
                    'message' => 'Berat cucian belum diinput oleh admin, total pembayaran belum tersedia.',
                ], 422)
            );
        }

        $order->update([
            'payment_status' => 'paid',
            'paid_at' => now(),
        ]);

        return $order;
    }

    /**
     * Update order status (admin only) and record the audit trail.
     *
     * @param  array{status: string, notes?: string|null} $data
     * @return bool
     * @throws \Illuminate\Validation\ValidationException
     */
    public function updateStatus(Order $order, array $data, User $actor): bool
    {
        $newStatus = $data['status'];

        if ($newStatus === $order->status) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json([
                    'success' => false,
                    'message' => 'Status pesanan sudah ' . Order::STATUS_LABELS[$order->status] . '.',
                ], 422)
            );
        }

        $currentIndex = $order->statusIndex();
        $newIndex = array_search($newStatus, Order::STATUSES, true);

        if ($newIndex < $currentIndex) {
            throw new \Illuminate\Http\Exceptions\HttpResponseException(
                response()->json([
                    'success' => false,
                    'message' => 'Status tidak boleh dikembalikan ke tahap sebelumnya.',
                ], 422)
            );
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

    /**
     * Create detail rows. Falls back to a single summary row when items absent.
     */
    private function createDetails(Order $order, ?array $items, Service $service, ?float $weight = null): void
    {
        $price = $service->price_per_kg;
        $weight ??= (float) ($order->weight_kg ?? 0);

        if (!empty($items)) {
            foreach ($items as $item) {
                $weight = (float) ($item['weight_kg'] ?? 0);
                OrderDetail::create([
                    'order_id' => $order->id,
                    'item_name' => $item['item_name'],
                    'quantity' => (int) ($item['quantity'] ?? 1),
                    'weight_kg' => $weight,
                    'price_per_kg' => $price,
                    'subtotal' => round($weight * (float) $price, 2),
                ]);
            }

            return;
        }

        OrderDetail::create([
            'order_id' => $order->id,
            'item_name' => 'Cucian',
            'quantity' => 1,
            'weight_kg' => $weight,
            'price_per_kg' => $price,
            'subtotal' => round($weight * (float) $price, 2),
        ]);
    }
}
