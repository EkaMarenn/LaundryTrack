<?php

namespace App\Http\Requests\Admin;

use Illuminate\Foundation\Http\FormRequest;

class StoreOrderRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    /**
     * Admin membuat pesanan untuk pelanggan. Berat cucian diinput terpisah
     * lewat aksi "Input Berat" setelah pesanan dibuat.
     *
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'user_id' => ['required', 'integer', 'exists:users,id,role,customer'],
            'service_id' => ['required', 'integer', 'exists:services,id'],
            'notes' => ['nullable', 'string', 'max:1000'],
            'estimated_completion_at' => ['nullable', 'date', 'after_or_equal:now'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'user_id.required' => 'Pelanggan wajib dipilih.',
            'user_id.exists' => 'Pelanggan tidak ditemukan.',
            'service_id.required' => 'Silakan pilih jenis layanan.',
            'estimated_completion_at.after_or_equal' => 'Estimasi selesai tidak boleh di masa lalu.',
        ];
    }
}
