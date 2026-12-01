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
        $filename = 'pesanan-laundrytrack-' . now()->format('Ymd-His') . '.csv';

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
        $this->orderService->inputWeight($order, (float) $request->validated('weight_kg'));

        $order->refresh()->load(['user', 'service', 'details', 'statusHistories.changedBy']);

        return $this->success(new OrderResource($order), 'Berat cucian berhasil disimpan dan total diperbarui.');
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
     * Admin confirms or resets payment status.
     */
    public function updatePaymentStatus(UpdatePaymentStatusRequest $request, Order $order): JsonResponse
    {
        $status = $request->validated('payment_status');

        if ($status === 'paid') {
            $this->orderService->confirmPayment($order);
            $message = 'Pembayaran berhasil dikonfirmasi.';
        } else {
            $order->update(['payment_status' => 'unpaid', 'paid_at' => null]);
            $message = 'Status pembayaran diubah menjadi belum dibayar.';
        }

        $order->refresh()->load(['user', 'service', 'details', 'statusHistories.changedBy']);

        return $this->success(new OrderResource($order), $message);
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
            $search = $request->query('search');
            $query->where(function ($q) use ($search) {
                $q->where('order_number', 'like', "%{$search}%")
                    ->orWhereHas('user', fn ($u) => $u->where('name', 'like', "%{$search}%"))
                    ->orWhereHas('user', fn ($u) => $u->where('email', 'like', "%{$search}%"));
            });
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
