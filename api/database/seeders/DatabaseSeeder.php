<?php

namespace Database\Seeders;

use App\Models\Service;
use App\Models\User;
use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    /**
     * Seed the application's database.
     */
    public function run(): void
    {
        User::updateOrCreate(
            ['email' => 'admin@laundrytrack.com'],
            [
                'name' => 'Admin LaundryTrack',
                'password' => 'password',
                'role' => 'admin',
                'phone' => '081234567890',
                'address' => 'Jl. Admin Laundry No. 1',
            ]
        );

        User::updateOrCreate(
            ['email' => 'customer@laundrytrack.com'],
            [
                'name' => 'Pelanggan Contoh',
                'password' => 'password',
                'role' => 'customer',
                'phone' => '081234567891',
                'address' => 'Jl. Pelanggan No. 2',
            ]
        );

        $services = [
            [
                'name' => 'Cuci Kering',
                'description' => 'Cuci hingga kering tanpa setrika.',
                'price_per_kg' => 8000,
                'duration_hours' => 24,
                'is_available' => true,
            ],
            [
                'name' => 'Cuci Setrika',
                'description' => 'Cuci hingga kering kemudian di-setrika.',
                'price_per_kg' => 12000,
                'duration_hours' => 36,
                'is_available' => true,
            ],
            [
                'name' => 'Cuci Seluruh',
                'description' => 'Paket lengkap cuci, kering, dan setrika.',
                'price_per_kg' => 15000,
                'duration_hours' => 48,
                'is_available' => true,
            ],
            [
                'name' => 'Selimut & Bed Cover',
                'description' => 'Perawatan khusus untuk selimut dan bed cover.',
                'price_per_kg' => 20000,
                'duration_hours' => 48,
                'is_available' => true,
            ],
        ];

        foreach ($services as $service) {
            Service::updateOrCreate(
                ['name' => $service['name']],
                $service
            );
        }
    }
}
