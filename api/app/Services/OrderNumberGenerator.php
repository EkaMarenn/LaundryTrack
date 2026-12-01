<?php

namespace App\Services;

use App\Models\Order;

class OrderNumberGenerator
{
    /**
     * Generate a unique, sequential daily order number: LT-YYYYMMDD-XXXX
     */
    public static function generate(): string
    {
        $prefix = 'LT-' . now()->format('Ymd') . '-';

        $last = Order::query()
            ->where('order_number', 'like', $prefix . '%')
            ->orderByDesc('id')
            ->value('order_number');

        $sequence = 1;
        if ($last) {
            $sequence = (int) substr($last, -4) + 1;
        }

        return $prefix . str_pad((string) $sequence, 4, '0', STR_PAD_LEFT);
    }
}
