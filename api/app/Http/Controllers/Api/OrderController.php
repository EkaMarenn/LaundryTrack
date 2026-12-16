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
use Illuminate\Support\Facades\Cache;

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
            ->select([
                'id','order_number','user_id','service_id','status','confirmed_at','confirmed_by',
                'weight_kg','weight_locked_at','weight_locked_by','notes','total_price',
                'payment_method','payment_channel','payment_status','paid_at','verified_at','verified_by',
                'estimated_completion_at','created_at','updated_at'
            ])
            ->with(['service:id,name,price_per_kg,duration_hours,description'])
            ->orderByDesc('created_at')
            ->orderByDesc('id');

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

        $perPage = min(max((int) $request->query('per_page', 20), 1), 50);
        $orders = $query->paginate($perPage);

        return $this->success([
            'items' => OrderResource::collection($orders->getCollection())->resolve(),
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
        Cache::forget("cust_dash:{$request->user()->id}");

        return $this->success(new OrderResource($order), 'Pesanan berhasil dibuat.', 201);
    }

    /**
     * Show a single order (only the owner can access it).
     */
    public function show(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOwnership($request, $order);

        $order->load(['service', 'details', 'statusHistories.changedBy', 'confirmedBy:id,name', 'weightLockedBy:id,name', 'verifiedBy:id,name']);

        return $this->success(new OrderResource($order));
    }

    /**
     * Tracking timeline of an order.
     */
    public function tracking(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOwnership($request, $order);

        $order->load(['service', 'details', 'statusHistories.changedBy', 'confirmedBy:id,name', 'weightLockedBy:id,name', 'verifiedBy:id,name']);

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

        $total = (int) $counts->sum();
        $completed = (int) ($counts['completed'] ?? 0);

        return $this->success([
            'total' => $total,
            'active' => $total - $completed,
            'completed' => $completed,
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

        $order->refresh()->load(['service', 'details', 'statusHistories.changedBy', 'confirmedBy:id,name', 'weightLockedBy:id,name', 'verifiedBy:id,name']);
        Cache::forget("cust_dash:{$request->user()->id}");

        return $this->success(new OrderResource($order), 'Metode pembayaran berhasil disimpan.');
    }

    /**
     * Customer reports that payment has been made -> paid_pending (awaiting admin verification).
     */
    public function markPaid(Request $request, Order $order): JsonResponse
    {
        $this->authorizeOwnership($request, $order);
        $this->orderService->markPaidByCustomer($order);
        $order->refresh()->load(['service', 'details', 'statusHistories.changedBy', 'verifiedBy:id,name', 'weightLockedBy:id,name', 'confirmedBy:id,name']);
        Cache::forget("cust_dash:{$request->user()->id}");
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
