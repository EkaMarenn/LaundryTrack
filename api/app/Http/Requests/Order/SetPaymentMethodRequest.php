<?php

namespace App\Http\Requests\Order;

use Illuminate\Foundation\Http\FormRequest;

class SetPaymentMethodRequest extends FormRequest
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
            'payment_method' => ['required', 'string', 'in:cash,transfer'],
            'payment_channel' => [
                'nullable',
                'string',
                'required_if:payment_method,transfer',
                'in:bca,bni,bri,mandiri,bsi,gopay,ovo,dana,shopeepay',
            ],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'payment_method.required' => 'Metode pembayaran wajib dipilih.',
            'payment_method.in' => 'Metode pembayaran harus cash atau transfer.',
            'payment_channel.required_if' => 'Pilih bank atau e-wallet untuk pembayaran transfer.',
            'payment_channel.in' => 'Saluran pembayaran tidak valid.',
        ];
    }
}
