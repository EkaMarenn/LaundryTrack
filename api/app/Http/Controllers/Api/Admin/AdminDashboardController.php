<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\OrderResource;
use App\Models\Order;
use App\Models\Service;
use App\Models\User;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;

class AdminDashboardController extends Controller
{
    use ApiResponse;

    /**
     * Admin dashboard summary.
     */
    public function index(): JsonResponse
    {
        $counts = Order::selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        $recent = Order::with(['user', 'service'])
            ->orderByDesc('created_at')
            ->limit(10)
            ->get();

        $revenue = (float) Order::where('payment_status', 'paid')->sum('total_price');
        $unpaidRevenue = (float) Order::where('payment_status', 'unpaid')
            ->whereNotNull('total_price')
            ->sum('total_price');

        return $this->success([
            'stats' => [
                'total_orders' => (int) $counts->sum(),
                'new_orders' => (int) ($counts['order_received'] ?? 0),
                'washing' => (int) ($counts['washing'] ?? 0),
                'drying' => (int) ($counts['drying'] ?? 0),
                'ironing' => (int) ($counts['ironing'] ?? 0),
                'ready_for_pickup' => (int) ($counts['ready_for_pickup'] ?? 0),
                'completed' => (int) ($counts['completed'] ?? 0),
                'in_progress' => (int) (($counts['washing'] ?? 0) + ($counts['drying'] ?? 0) + ($counts['ironing'] ?? 0)),
                'total_customers' => User::where('role', 'customer')->count(),
                'total_services' => Service::count(),
                'revenue' => $revenue,
                'unpaid_revenue' => $unpaidRevenue,
                'orders_today' => Order::whereDate('created_at', today())->count(),
            ],
            'recent_orders' => $recent->map(fn (Order $order) => new OrderResource($order)),
        ]);
    }
}
