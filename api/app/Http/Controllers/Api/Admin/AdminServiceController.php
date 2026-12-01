<?php

namespace App\Http\Controllers\Api\Admin;

use App\Http\Controllers\Controller;
use App\Http\Requests\Admin\StoreServiceRequest;
use App\Http\Resources\ServiceResource;
use App\Models\Service;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class AdminServiceController extends Controller
{
    use ApiResponse;

    /**
     * All services (admin sees unavailable too).
     */
    public function index(Request $request): JsonResponse
    {
        $query = Service::query()->orderByDesc('created_at');

        if ($request->filled('search')) {
            $query->where('name', 'like', "%{$request->query('search')}%");
        }

        return $this->success(ServiceResource::collection($query->get()));
    }

    public function store(StoreServiceRequest $request): JsonResponse
    {
        $service = Service::create([
            'name' => $request->validated('name'),
            'description' => $request->validated('description'),
            'price_per_kg' => $request->validated('price_per_kg'),
            'duration_hours' => $request->validated('duration_hours'),
            'is_available' => $request->validated('is_available') ?? true,
        ]);

        return $this->success(new ServiceResource($service), 'Layanan berhasil ditambahkan.', 201);
    }

    public function update(StoreServiceRequest $request, Service $service): JsonResponse
    {
        $service->update([
            'name' => $request->validated('name'),
            'description' => $request->validated('description'),
            'price_per_kg' => $request->validated('price_per_kg'),
            'duration_hours' => $request->validated('duration_hours'),
            'is_available' => $request->validated('is_available') ?? $service->is_available,
        ]);

        return $this->success(new ServiceResource($service), 'Layanan berhasil diperbarui.');
    }

    /**
     * Toggle availability without touching other fields.
     */
    public function toggle(Service $service): JsonResponse
    {
        $service->update(['is_available' => !$service->is_available]);

        return $this->success(new ServiceResource($service), 'Status ketersediaan layanan diperbarui.');
    }

    public function destroy(Service $service): JsonResponse
    {
        if ($service->orders()->exists()) {
            return $this->error('Layanan masih dipakai pesanan dan tidak dapat dihapus.', 422);
        }

        $service->delete();

        return $this->success(null, 'Layanan berhasil dihapus.');
    }
}
