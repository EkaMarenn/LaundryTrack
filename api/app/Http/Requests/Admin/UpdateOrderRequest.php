<?php

namespace App\Http\Requests\Admin;

use Illuminate\Foundation\Http\FormRequest;

class UpdateOrderRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Berat cucian sengaja tidak termasuk di sini: gunakan endpoint
     * khusus input berat agar alurnya terpisah dari edit pesanan.
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'service_id' => ['sometimes', 'required', 'integer', 'exists:services,id'],
            'notes' => ['sometimes', 'nullable', 'string', 'max:1000'],
            'estimated_completion_at' => ['sometimes', 'nullable', 'date'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'service_id.exists' => 'Layanan tidak ditemukan.',
            'estimated_completion_at.date' => 'Format estimasi selesai tidak valid.',
        ];
    }
}
