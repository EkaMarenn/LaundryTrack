<?php

namespace App\Http\Requests\Admin;

use Illuminate\Foundation\Http\FormRequest;

class InputWeightRequest extends FormRequest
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
            'weight_kg' => ['required', 'numeric', 'min:0.5', 'max:50'],
        ];
    }

    /**
     * @return array<string, string>
     */
    public function messages(): array
    {
        return [
            'weight_kg.required' => 'Berat cucian wajib diisi.',
            'weight_kg.numeric' => 'Berat cucian harus berupa angka.',
            'weight_kg.min' => 'Berat cucian minimal 0.5 kg.',
            'weight_kg.max' => 'Berat cucian maksimal 50 kg.',
        ];
    }
}
