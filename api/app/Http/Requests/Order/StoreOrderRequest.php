<?php

namespace App\Http\Requests\Order;

use Illuminate\Foundation\Http\FormRequest;

class StoreOrderRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Customer hanya memilih layanan + catatan.
     * Berat cucian diinput oleh admin setelah pesanan diterima.
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'service_id' => ['required', 'integer', 'exists:services,id'],
            'notes' => ['nullable', 'string', 'max:1000'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'service_id.required' => 'Silakan pilih jenis layanan.',
            'service_id.exists' => 'Layanan tidak ditemukan.',
            'notes.max' => 'Catatan maksimal 1000 karakter.',
        ];
    }
}
