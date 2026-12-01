<?php

namespace App\Http\Resources;

use App\Models\OrderDetail;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * @mixin OrderDetail
 */
class OrderDetailResource extends JsonResource
{
    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'item_name' => $this->item_name,
            'quantity' => (int) $this->quantity,
            'weight_kg' => (float) $this->weight_kg,
            'price_per_kg' => (float) $this->price_per_kg,
            'subtotal' => (float) $this->subtotal,
        ];
    }
}
