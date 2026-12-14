<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\InputWeightRequest;
use App\Http\Requests\Admin\StoreOrderRequest;
use App\Http\Requests\Admin\UpdateOrderRequest;
use App\Http\Requests\Admin\UpdateOrderStatusRequest;
use App\Http\Requests\Admin\UpdatePaymentStatusRequest;
use App\Http\Resources\OrderResource;
use App\Models\Order;
use App\Models\Service;
use App\Models\User;
use App\Services\OrderService;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\StreamedResponse;

class AdminOrderController extends Controller
{
    use ApiResponse;

    public function __construct(private readonly OrderService $orderService)
    {
    }

    /**
     * All orders with filters.
     */
    public function index(Request $request): JsonResponse
    {
        $query = $this->buildFilteredQuery($request);

        $perPage = min((int) $request->query('per_page', 15), 50);
        $orders = $query->paginate($perPage);

        return $this->success([
            'items' => $orders->getCollection()->map(fn (Order $order) => new OrderResource($order)),
            'meta' => [
                'current_page' => $orders->currentPage(),
                'last_page' => $orders->lastPage(),
                'per_page' => $orders->perPage(),
                'total' => $orders->total(),
            ],
        ]);
    }

    /**
     * Export filtered orders as CSV (Excel-friendly).
     */
    public function export(Request $request): StreamedResponse
    {
        $orders = $this->buildFilteredQuery($request)->get();
        $filename = 'pesanan-umbahno-' . now()->format('Ymd-His') . '.csv';

        return response()->streamDownload(function () use ($orders) {
            $handle = fopen('php://output', 'w');
            // UTF-8 BOM so Excel opens Indonesian characters correctly.
            fwrite($handle, "\xEF\xBB\xBF");

            fputcsv($handle, [
                'No. Pesanan',
                'Tanggal Pesanan',
                'Pelanggan',
                'Email',
                'Telepon',
                'Layanan',
                'Berat (kg)',
                'Total (Rp)',
                'Status',
                'Metode Pembayaran',
                'Status Pembayaran',
                'Dibayar Pada',
                'Estimasi Selesai',
                'Catatan',
            ]);

            foreach ($orders as $order) {
                fputcsv($handle, [
                    $order->order_number,
                    $order->created_at?->format('Y-m-d H:i:s'),
                    $order->user?->name,
                    $order->user?->email,
                    $order->user?->phone,
                    $order->service?->name,
                    $order->weight_kg !== null ? number_format((float) $order->weight_kg, 2, '.', '') : '',
                    $order->total_price !== null ? number_format((float) $order->total_price, 2, '.', '') : '',
                    $order->status,
                    $order->payment_method ?? '',
                    $order->payment_status ?? 'unpaid',
                    $order->paid_at?->format('Y-m-d H:i:s'),
                    $order->estimated_completion_at?->format('Y-m-d H:i:s'),
                    $order->notes ?? '',
                ]);
            }

            fclose($handle);
        }, $filename, [
            'Content-Type' => 'text/csv; charset=UTF-8',
        ]);
    }

    /**
     * Create an order on behalf of a customer.
     */
    public function store(StoreOrderRequest $request): JsonResponse
    {
        $customer = User::where('id', $request->validated('user_id'))
            ->where('role', 'customer')
            ->firstOrFail();

        $order = $this->orderService->createOrder($request->validated(), $customer, $request->user());

        return $this->success(new OrderResource($order), 'Pesanan pelanggan berhasil ditambahkan.', 201);
    }

    /**
     * Order detail for admin.
     */
    public function show(Order $order): JsonResponse
    {
        $order->load(['user', 'service', 'details', 'statusHistories.changedBy']);

        return $this->success(new OrderResource($order));
    }

    /**
     * Update mutable order fields.
     */
    public function update(UpdateOrderRequest $request, Order $order): JsonResponse
    {
        $this->orderService->updateOrder($order, $request->validated());

        $order->refresh()->load(['user', 'service', 'details', 'statusHistories.changedBy']);

        return $this->success(new OrderResource($order), 'Pesanan berhasil diperbarui.');
    }

    /**
     * Input received weight (separate action, not part of edit order).
     */
    public function inputWeight(InputWeightRequest $request, Order $order): JsonResponse
    {
        $this->orderService->inputWeight($order, (float) $request->validated('weight_kg'), $request->user(), true);

        $order->refresh()->load(['user', 'service', 'details', 'statusHistories.changedBy']);

        return $this->success(new OrderResource($order), 'Berat cucian berhasil dikunci dan total diperbarui.');
    }

    /**
     * Update order status (advance the washing flow).
     */
    public function updateStatus(UpdateOrderStatusRequest $request, Order $order): JsonResponse
    {
        $this->orderService->updateStatus($order, $request->validated(), $request->user());

        $order->refresh()->load(['user', 'service', 'details', 'statusHistories.changedBy']);

        return $this->success(new OrderResource($order), 'Status pesanan berhasil diperbarui.');
    }

    /**
     * Admin verifies payment (2-step confirm on client). No manual reset to unpaid after verified.
     */
    public function updatePaymentStatus(UpdatePaymentStatusRequest $request, Order $order): JsonResponse
    {
        $status = $request->validated('payment_status');

        if ($status === 'verified' || $status === 'paid') {
            $this->orderService->verifyPayment($order, $request->user());
            $message = 'Pembayaran berhasil diverifikasi.';
        } elseif ($status === 'unpaid') {
            if ($order->payment_status === \App\Models\Order::PAYMENT_VERIFIED) {
                return $this->error('Pembayaran yang sudah diverifikasi tidak dapat dibatalkan.', 409);
            }
            $order->update(['payment_status' => \App\Models\Order::PAYMENT_UNPAID, 'paid_at' => null, 'verified_at' => null, 'verified_by' => null]);
            $message = 'Status pembayaran diubah menjadi belum dibayar.';
        } else {
            return $this->error('Transisi status pembayaran tidak valid.', 422);
        }

        $order->refresh()->load(['user', 'service', 'details', 'statusHistories.changedBy', 'verifiedBy', 'weightLockedBy']);

        return $this->success(new OrderResource($order), $message);
    }

    /**
     * Confirm order info (after this, edit is locked).
     */
    public function confirm(Request $request, Order $order): JsonResponse
    {
        $this->orderService->confirmOrder($order, $request->user());
        $order->refresh()->load(['user', 'service', 'details', 'statusHistories.changedBy', 'verifiedBy', 'weightLockedBy', 'confirmedBy']);
        return $this->success(new OrderResource($order), 'Pesanan berhasil dikonfirmasi.');
    }

    /**
     * Generate/return a magic payment link for the order (for WhatsApp).
     */
    public function paymentLink(Request $request, Order $order): JsonResponse
    {
        if (!$order->isReadyOrBeyond()) {
            return $this->error('Link pembayaran hanya dapat dibuat setelah pesanan Siap Diambil.', 409);
        }
        if ($order->weight_locked_at === null || $order->total_price === null || (float)$order->total_price <= 0) {
            return $this->error('Berat/total pesanan belum valid untuk pembayaran.', 409);
        }
        // generate fresh token if missing/expired
        if (empty($order->payment_token_hash) || !$order->payment_token_expires_at || $order->payment_token_expires_at->isPast()) {
            $plain = rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '=');
            $order->update([
                'payment_token_hash' => hash('sha256', $plain),
                'payment_token_expires_at' => now()->addHours(48),
                'payment_token_used_at' => null,
            ]);
        } else {
            // we cannot recover plain token; regenerate
            $plain = rtrim(strtr(base64_encode(random_bytes(32)), '+/', '-_'), '=');
            $order->update([
                'payment_token_hash' => hash('sha256', $plain),
                'payment_token_expires_at' => now()->addHours(48),
                'payment_token_used_at' => null,
            ]);
        }

        $base = rtrim((string) config('app.frontend_url', env('APP_BASE_URL', 'http://localhost:8080')), '/');
        $url = $base . '/p/' . $plain;
        $order->refresh();

        return $this->success([
            'url' => $url,
            'expires_at' => $order->payment_token_expires_at?->toIso8601String(),
        ], 'Link pembayaran dibuat.');
    }

    /**
     * Build query with shared filters (index + export).
     */
    private function buildFilteredQuery(Request $request)
    {
        $query = Order::with(['user', 'service'])
            ->orderByDesc('created_at');

        if ($request->filled('status')) {
            $query->where('status', $request->query('status'));
        }

        if ($request->filled('search')) {
            $search = trim((string) $request->query('search'));
            if ($search !== '') {
                $query->where(function ($q) use ($search) {
                    $q->where('order_number', 'like', "%{$search}%")
                        ->orWhereHas('user', fn ($u) => $u->where('name', 'like', "%{$search}%"))
                        ->orWhereHas('user', fn ($u) => $u->where('email', 'like', "%{$search}%"));
                });
            }
        }

        // service filter (single or multi) - ANDed with other filters
        if ($request->filled('service_ids')) {
            $ids = $request->query('service_ids');
            if (is_string($ids)) {
                $ids = array_filter(explode(',', $ids));
            }
            if (is_array($ids) && count($ids) > 0) {
                $query->whereIn('service_id', array_map('intval', $ids));
            }
        } elseif ($request->filled('service_id')) {
            $query->where('service_id', (int) $request->query('service_id'));
        }

        if ($request->filled('date')) {
            $query->whereDate('created_at', $request->query('date'));
        }

        if ($request->filled('date_from')) {
            $query->whereDate('created_at', '>=', $request->query('date_from'));
        }

        if ($request->filled('date_to')) {
            $query->whereDate('created_at', '<=', $request->query('date_to'));
        }

        if ($request->filled('month')) {
            $query->whereMonth('created_at', (int) $request->query('month'));
        }

        if ($request->filled('year')) {
            $query->whereYear('created_at', (int) $request->query('year'));
        }

        if ($request->filled('payment_status')) {
            $query->where('payment_status', $request->query('payment_status'));
        }

        return $query;
    }
}

