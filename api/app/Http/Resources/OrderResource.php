<?php

namespace App\Http\Resources;

use App\Models\Order;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin Order
 */
class OrderResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'order_number' => $this->order_number,
            'status' => $this->status,
            'status_label' => Order::STATUS_LABELS[$this->status] ?? $this->status,
            'current_step' => $this->statusIndex() + 1,
            'weight_kg' => (float) $this->weight_kg,
            'notes' => $this->notes,
            'total_price' => $this->total_price !== null ? (float) $this->total_price : null,
            'payment_method' => $this->payment_method,
            'payment_channel' => $this->payment_channel,
            'payment_status' => $this->payment_status ?? 'unpaid',
            'paid_at' => $this->paid_at?->toIso8601String(),
            'estimated_completion_at' => $this->estimated_completion_at?->toIso8601String(),
            'created_at' => $this->created_at?->toIso8601String(),
            'updated_at' => $this->updated_at?->toIso8601String(),
            'service' => $this->whenLoaded('service', fn () => new ServiceResource($this->service)),
            'user' => $this->whenLoaded('user', fn () => [
                'id' => $this->user->id,
                'name' => $this->user->name,
                'email' => $this->user->email,
                'phone' => $this->user->phone,
                'address' => $this->user->address,
            ]),
            'details' => $this->whenLoaded('details', fn () => OrderDetailResource::collection($this->details)),
            'status_histories' => $this->whenLoaded('statusHistories', fn () => StatusHistoryResource::collection($this->statusHistories)),
        ];
    }
}
