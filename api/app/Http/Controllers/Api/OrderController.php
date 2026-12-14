<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Order\SetPaymentMethodRequest;
use App\Http\Requests\Order\StoreOrderRequest;
use App\Http\Resources\OrderResource;
use App\Http\Resources\StatusHistoryResource;
use App\Models\Order;
use App\Services\OrderService;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class OrderController extends Controller
{
    use ApiResponse;

    public function __construct(private readonly OrderService $orderService)
    {
    }

    /**
     * List orders belonging to the authenticated customer.
     */
    public function index(Request $request): JsonResponse
    {
        $user = $request->user();

        $query = Order::where('user_id', $user->id)
            ->with(['service'])
            ->orderByDesc('created_at');

        if ($request->filled('status')) {
            $status = $request->query('status');
            $query->where('status', $status);
        }

        if ($request->filled('search')) {
            $search = $request->query('search');
            $query->where(function ($q) use ($search) {
                $q->where('order_number', 'like', "%{$search}%")
                    ->orWhereHas('service', fn ($s) => $s->where('name', 'like', "%{$search}%"));
            });
        }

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
     * Create a new laundry order for the authenticated customer.
     */
    public function store(StoreOrderRequest $request): JsonResponse
    {
        $order = $this->orderService->createOrder(
            $request->validated(),
            $request->user(),
        );

        return $this->success(new OrderResource($order), 'Pesanan berhasil dibuat.', 201);
    }

    /**
     * Show a single order (only the owner can access it).
     */
    public function show(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOwnership($request, $order);

        $order->load(['service', 'details', 'statusHistories.changedBy']);

        return $this->success(new OrderResource($order));
    }

    /**
     * Tracking timeline of an order.
     */
    public function tracking(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOwnership($request, $order);

        $order->load(['service', 'details', 'statusHistories.changedBy']);

        $histories = $order->statusHistories->sortBy('created_at');

        $timeline = collect(Order::STATUSES)->map(function (string $status, int $index) use ($histories, $order) {
            $history = $histories->firstWhere('status', $status);
            $isCurrent = $order->status === $status;

            return [
                'status' => $status,
                'label' => Order::STATUS_LABELS[$status],
                'is_current' => $isCurrent,
                'is_done' => $index < $order->statusIndex(),
                'changed_at' => $history?->created_at?->toIso8601String(),
                'notes' => $history?->notes,
                'changed_by' => $history?->changedBy?->name,
            ];
        })->values();

        return $this->success([
            'order' => new OrderResource($order),
            'timeline' => $timeline,
            'status_histories' => StatusHistoryResource::collection($histories),
        ]);
    }

    /**
     * Summary of order counts per status for the customer.
     */
    public function summary(Request $request): JsonResponse
    {
        $userId = $request->user()->id;

        $counts = Order::where('user_id', $userId)
            ->selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        return $this->success([
            'total' => (int) $counts->sum(),
            'active' => (int) $counts->reject(fn ($v, $k) => $k === 'completed')->sum(),
            'completed' => (int) ($counts['completed'] ?? 0),
            'by_status' => collect(Order::STATUSES)->mapWithKeys(
                fn (string $status) => [$status => (int) ($counts[$status] ?? 0)]
            ),
        ]);
    }

    /**
     * Customer memilih metode pembayaran (cash/transfer) untuk pesanan siap diambil.
     */
    public function setPaymentMethod(SetPaymentMethodRequest $request, Order $order): JsonResponse
    {
        $this->authorizeOwnership($request, $order);

        $this->orderService->setPaymentMethod(
            $order,
            $request->validated('payment_method'),
            $request->validated('payment_channel')
        );

        $order->refresh()->load(['service', 'details', 'statusHistories.changedBy']);

        return $this->success(new OrderResource($order), 'Metode pembayaran berhasil disimpan.');
    }

    /**
     * Customer reports that payment has been made -> paid_pending (awaiting admin verification).
     */
    public function markPaid(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOwnership($request, $order);
        $this->orderService->markPaidByCustomer($order);
        $order->refresh()->load(['service', 'details', 'statusHistories.changedBy', 'verifiedBy', 'weightLockedBy']);
        return $this->success(new OrderResource($order), 'Pembayaran dilaporkan. Menunggu verifikasi admin.');
    }

    /**
     * Ensure the authenticated customer only accesses their own orders.
     */
    private function authorizeOwnership(Request $request, Order $order): void
    {
        if ($order->user_id !== $request->user()->id) {
            abort(403, 'Pesanan tidak ditemukan.');
        }
    }
}
