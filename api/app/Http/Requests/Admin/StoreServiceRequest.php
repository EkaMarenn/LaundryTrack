<?php

namespace App\Http\Requests\Admin;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class StoreServiceRequest extends FormRequest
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
        $service = $this->route('service');

        return [
            'name' => ['required', 'string', 'max:100'],
            'description' => ['nullable', 'string', 'max:1000'],
            'price_per_kg' => ['required', 'numeric', 'min:0', 'max:9999999'],
            'duration_hours' => ['required', 'integer', 'min:1', 'max:720'],
            'is_available' => ['sometimes', 'boolean'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'name.required' => 'Nama layanan wajib diisi.',
            'name.max' => 'Nama layanan maksimal 100 karakter.',
            'price_per_kg.required' => 'Harga per kg wajib diisi.',
            'price_per_kg.min' => 'Harga per kg tidak boleh negatif.',
            'duration_hours.required' => 'Estimasi durasi wajib diisi.',
            'duration_hours.min' => 'Estimasi durasi minimal 1 jam.',
            'duration_hours.max' => 'Estimasi durasi maksimal 720 jam.',
        ];
    }
}
