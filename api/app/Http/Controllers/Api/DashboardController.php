<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\OrderResource;
use App\Models\Order;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;

class DashboardController extends Controller
{
    use ApiResponse;

    /**
     * Customer dashboard summary.
     */
    public function index(Request $request): JsonResponse
    {
        $userId = (int) $request->user()->id;

        $payload = Cache::remember("cust_dash:{$userId}", 20, function () use ($userId) {
            $row = Order::where('user_id', $userId)
                ->selectRaw("COUNT(*) as total_orders")
                ->selectRaw("SUM(CASE WHEN status != 'completed' THEN 1 ELSE 0 END) as active_orders")
                ->selectRaw("SUM(CASE WHEN status IN ('washing','drying','ironing') THEN 1 ELSE 0 END) as in_progress")
                ->selectRaw("SUM(CASE WHEN status = 'order_received' THEN 1 ELSE 0 END) as new_orders")
                ->selectRaw("SUM(CASE WHEN status = 'ready_for_pickup' THEN 1 ELSE 0 END) as ready_for_pickup")
                ->selectRaw("SUM(CASE WHEN status = 'completed' THEN 1 ELSE 0 END) as completed")
                ->selectRaw("COALESCE(SUM(CASE WHEN payment_status = 'verified' THEN total_price ELSE 0 END), 0) as total_spent")
                ->first();

            $active = Order::where('user_id', $userId)
                ->active()
                ->with(['service:id,name,price_per_kg,duration_hours'])
                ->orderByRaw('estimated_completion_at IS NULL, estimated_completion_at ASC')
                ->orderByDesc('created_at')
                ->limit(20)
                ->get();

            $recent = Order::where('user_id', $userId)
                ->with(['service:id,name,price_per_kg,duration_hours'])
                ->orderByDesc('created_at')
                ->limit(5)
                ->get();

            return [
                'stats' => [
                    'total_orders' => (int) ($row->total_orders ?? 0),
                    'active_orders' => (int) ($row->active_orders ?? 0),
                    'in_progress' => (int) ($row->in_progress ?? 0),
                    'new_orders' => (int) ($row->new_orders ?? 0),
                    'ready_for_pickup' => (int) ($row->ready_for_pickup ?? 0),
                    'completed' => (int) ($row->completed ?? 0),
                    'total_spent' => (float) ($row->total_spent ?? 0),
                ],
                'active_orders' => OrderResource::collection($active)->resolve(),
                'recent_orders' => OrderResource::collection($recent)->resolve(),
            ];
        });

        return $this->success($payload);
    }
}
