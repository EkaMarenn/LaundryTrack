<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Resources\ServiceResource;
use App\Models\Service;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;

class ServiceController extends Controller
{
    use ApiResponse;

    /**
     * Public list of available laundry services.
     */
    public function index(): JsonResponse
    {
        $services = Service::available()
            ->orderBy('price_per_kg')
            ->get();

        return $this->success(ServiceResource::collection($services));
    }
}
