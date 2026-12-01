<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Resources\OrderResource;
use App\Http\Resources\UserResource;
use App\Models\Order;
use App\Models\User;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminCustomerController extends Controller
{
    use ApiResponse;

    /**
     * All customers.
     */
    public function index(Request $request): JsonResponse
    {
        $query = User::where('role', 'customer')->orderByDesc('created_at');

        if ($request->filled('search')) {
            $search = $request->query('search');
            $query->where(function ($q) use ($search) {
                $q->where('name', 'like', "%{$search}%")
                    ->orWhere('email', 'like', "%{$search}%")
                    ->orWhere('phone', 'like', "%{$search}%");
            });
        }

        $perPage = min((int) $request->query('per_page', 15), 50);
        $customers = $query->withCount('orders')->paginate($perPage);

        return $this->success([
            'items' => $customers->getCollection()->map(fn (User $user) => [
                'id' => $user->id,
                'name' => $user->name,
                'email' => $user->email,
                'phone' => $user->phone,
                'address' => $user->address,
                'orders_count' => (int) $user->orders_count,
                'created_at' => $user->created_at?->toIso8601String(),
            ]),
            'meta' => [
                'current_page' => $customers->currentPage(),
                'last_page' => $customers->lastPage(),
                'per_page' => $customers->perPage(),
                'total' => $customers->total(),
            ],
        ]);
    }

    /**
     * Customer detail with order history.
     */
    public function show(User $customer): JsonResponse
    {
        if ($customer->role !== 'customer') {
            return $this->error('Pengguna bukan pelanggan.', 422);
        }

        $orders = Order::where('user_id', $customer->id)
            ->with(['service'])
            ->orderByDesc('created_at')
            ->get();

        return $this->success([
            'customer' => new UserResource($customer),
            'orders' => $orders->map(fn (Order $order) => new OrderResource($order)),
            'stats' => [
                'total_orders' => $orders->count(),
                'active' => $orders->where('status', '!=', 'completed')->count(),
                'completed' => $orders->where('status', 'completed')->count(),
            ],
        ]);
    }
}
