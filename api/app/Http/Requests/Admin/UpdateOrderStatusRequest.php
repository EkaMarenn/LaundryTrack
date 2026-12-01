<?php

namespace App\Http\Requests\Admin;

use App\Models\Order;
use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class UpdateOrderStatusRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'status' => [
                'required',
                'string',
                Rule::in(Order::STATUSES),
            ],
            'notes' => ['nullable', 'string', 'max:500'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'status.required' => 'Status wajib diisi.',
            'status.in' => 'Status tidak valid.',
        ];
    }

    /**
     * Business rule: status may only move forward in the washing flow,
     * never backwards, and 'completed' is terminal.
     */
    public function withValidator($validator): void
    {
        $validator->after(function ($validator): void {
            $order = $this->route('order');

            if (!$order instanceof Order) {
                return;
            }

            $currentIndex = $order->statusIndex();
            $newIndex = array_search($this->input('status'), Order::STATUSES, true);

            if ($newIndex === false) {
                return;
            }

            if ($newIndex === $currentIndex) {
                $validator->errors()->add(
                    'status',
                    'Status pesanan sudah ' . Order::STATUS_LABELS[$order->status] . '.'
                );
            } elseif ($newIndex < $currentIndex) {
                $validator->errors()->add(
                    'status',
                    'Status tidak boleh dikembalikan ke tahap sebelumnya.'
                );
            }
        });
    }
}
