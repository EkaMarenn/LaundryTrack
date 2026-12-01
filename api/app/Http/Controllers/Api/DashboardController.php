<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\OrderResource;
use App\Models\Order;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DashboardController extends Controller
{
    use ApiResponse;

    /**
     * Customer dashboard summary.
     */
    public function index(Request $request): JsonResponse
    {
        $userId = $request->user()->id;

        $counts = Order::where('user_id', $userId)
            ->selectRaw('status, COUNT(*) as total')
            ->groupBy('status')
            ->pluck('total', 'status');

        $active = Order::where('user_id', $userId)
            ->active()
            ->with(['service'])
            ->orderByRaw('estimated_completion_at IS NULL, estimated_completion_at ASC')
            ->orderByDesc('created_at')
            ->get();

        $recent = Order::where('user_id', $userId)
            ->with(['service'])
            ->orderByDesc('created_at')
            ->limit(5)
            ->get();

        $completedCount = (int) ($counts['completed'] ?? 0);
        $inProgress = (int) (($counts['washing'] ?? 0) + ($counts['drying'] ?? 0) + ($counts['ironing'] ?? 0));

        return $this->success([
            'stats' => [
                'total_orders' => (int) $counts->sum(),
                'active_orders' => $active->count(),
                'in_progress' => $inProgress,
                'new_orders' => (int) ($counts['order_received'] ?? 0),
                'ready_for_pickup' => (int) ($counts['ready_for_pickup'] ?? 0),
                'completed' => $completedCount,
            ],
            'active_orders' => $active->map(fn (Order $o) => new OrderResource($o)),
            'recent_orders' => $recent->map(fn (Order $o) => new OrderResource($o)),
        ]);
    }
}
