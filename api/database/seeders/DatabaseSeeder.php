<?php

namespace Database\Seeders;

use App\Models\Order;
use App\Models\OrderDetail;
use App\Models\OrderStatusHistory;
use App\Models\Service;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class DatabaseSeeder extends Seeder
{
    /** 10 pelanggan wajib ada. */
    const CUSTOMERS = [
        ['name' => 'Valen',     'email' => 'valen@gmail.com',     'phone' => '08123450001'],
        ['name' => 'Dea',       'email' => 'dea@gmail.com',       'phone' => '08123450002'],
        ['name' => 'Nadia',     'email' => 'nadia@gmail.com',     'phone' => '08123450003'],
        ['name' => 'Viola',     'email' => 'viola@gmail.com',     'phone' => '08123450004'],
        ['name' => 'Pipit',     'email' => 'pipit@gmail.com',     'phone' => '08123450005'],
        ['name' => 'Mutiara',   'email' => 'mutiara@gmail.com',   'phone' => '08123450006'],
        ['name' => 'Lika',      'email' => 'lika@gmail.com',      'phone' => '08123450007'],
        ['name' => 'Shoffi',    'email' => 'shoffi@gmail.com',    'phone' => '08123450008'],
        ['name' => 'Icha',      'email' => 'icha@gmail.com',      'phone' => '08123450009'],
        ['name' => 'Anisa',     'email' => 'anisa@gmail.com',     'phone' => '08123450010'],
    ];

    /** Layanan laundry (harga per kg). */
    const SERVICES = [
        ['name' => 'Cuci Kering', 'description' => 'Cuci hingga kering tanpa setrika.', 'price_per_kg' => 8000, 'duration_hours' => 24],
        ['name' => 'Cuci Setrika', 'description' => 'Cuci hingga kering kemudian di-setrika.', 'price_per_kg' => 12000, 'duration_hours' => 36],
        ['name' => 'Cuci Seluruh', 'description' => 'Paket lengkap cuci, kering, dan setrika.', 'price_per_kg' => 15000, 'duration_hours' => 48],
        ['name' => 'Selimut & Bed Cover', 'description' => 'Perawatan khusus untuk selimut dan bed cover.', 'price_per_kg' => 20000, 'duration_hours' => 48],
    ];

    public function run(): void
    {
        mt_srand(20260101); // reproducible

        // --- 1. Admin ---
        // Hapus akun admin lama (email lama) agar tidak ada duplikat.
        User::whereIn('email', ['admin@laundrytrack.com', 'admin@kenetakkumbahne.com'])->delete();
        User::updateOrCreate(
            ['email' => 'admin@umbahno.com'],
            [
                'name' => 'Admin Umbahno',
                'password' => Hash::make('admin123'),
                'role' => 'admin',
                'phone' => '081234567890',
                'address' => 'Jl. Admin Laundry No. 1',
            ]
        );

        // --- 2. Pelanggan: hapus yang lama (kecuali admin), buat ulang 10 pelanggan ---
        User::where('role', 'customer')->delete();

        $customerRows = [];
        foreach (self::CUSTOMERS as $c) {
            $customerRows[] = User::create([
                'name' => $c['name'],
                'email' => $c['email'],
                'password' => Hash::make($c['name'] . '#2026'),
                'role' => 'customer',
                'phone' => $c['phone'],
                'address' => 'Jl. Pelanggan ' . $c['name'] . ' No. 1',
            ]);
        }

        // --- 3. Layanan ---
        foreach (self::SERVICES as $svc) {
            Service::updateOrCreate(
                ['name' => $svc['name']],
                array_merge($svc, ['is_available' => true])
            );
        }
        $services = Service::where('is_available', true)->get();

        // --- 4. Hapus semua pesanan lama (cascade hapus detail & riwayat status) ---
        OrderDetail::query()->delete();
        OrderStatusHistory::query()->delete();
        Order::query()->delete();

        // --- 5. Generate pesanan harian: 1 Jan 2024 sampai hari ini ---
        $startDate = Carbon::create(2024, 1, 1, 0, 0, 0);
        $today = Carbon::now(); // Asia/Jakarta (config/app.php)
        $todayStart = $today->copy()->startOfDay();

        // Pass 1: tentukan jumlah pesanan tiap hari (deterministik).
        $dayCounts = [];
        $cursor = $startDate->copy();
        while ($cursor->lte($todayStart)) {
            $isWeekend = in_array($cursor->dayOfWeek, [Carbon::SATURDAY, Carbon::SUNDAY]);
            $dayOrders = $isWeekend ? mt_rand(4, 7) : mt_rand(2, 6);

            // Tren naik pelan: 2026 sedikit lebih ramai.
            $yearBonus = $cursor->year >= 2026 && mt_rand(1, 10) === 1 ? 1 : 0;
            $dayCounts[$cursor->toDateString()] = $dayOrders + $yearBonus;
            $cursor->addDay();
        }
        $totalOrders = array_sum($dayCounts);

        // Pass 2: distribusi pelanggan berbobot — 2 loyal, 4 sedang, 4 jarang.
        // Total tetap sama, setiap pelanggan mendapat jumlah berbeda (semua unik).
        $loyalTotal = (int) round($totalOrders * 0.36);
        $loyalA = intdiv($loyalTotal, 2) + 5;
        $loyalB = $loyalTotal - $loyalA;

        $mediumTotal = (int) round($totalOrders * 0.44);
        $mBase = intdiv($mediumTotal, 4);
        $medium = [$mBase + 6, $mBase + 2, $mBase - 2, $mBase - 6];
        $medium[0] += $mediumTotal - array_sum($medium);

        $rareTotal = $totalOrders - $loyalTotal - $mediumTotal;
        $rBase = intdiv($rareTotal, 4);
        $rare = [$rBase + 6, $rBase + 2, $rBase - 2, $rBase - 6];
        $rare[0] += $rareTotal - array_sum($rare);

        $counts = [$loyalA, $loyalB, $medium[0], $medium[1], $medium[2], $medium[3], $rare[0], $rare[1], $rare[2], $rare[3]];

        // Pool pelanggan sesuai bobot, lalu diacak dengan seed tetap agar tersebar 2024–2026.
        $pool = [];
        foreach ($counts as $idx => $count) {
            $pool = array_merge($pool, array_fill(0, $count, $idx));
        }
        for ($i = count($pool) - 1; $i > 0; $i--) {
            $j = mt_rand(0, $i);
            $tmp = $pool[$i];
            $pool[$i] = $pool[$j];
            $pool[$j] = $tmp;
        }

        $created = 0;
        $skipped = 0;
        $poolIndex = 0;
        $cursor = $startDate->copy();

        while ($cursor->lte($todayStart)) {
            $dayOrders = $dayCounts[$cursor->toDateString()];

            for ($k = 0; $k < $dayOrders; $k++) {
                $svc = $services[mt_rand(0, $services->count() - 1)];
                $cust = $customerRows[$pool[$poolIndex % count($pool)]];
                $poolIndex++;

                $seq = str_pad($k + 1, 4, '0', STR_PAD_LEFT);
                $orderNumber = 'U-' . $cursor->format('Ymd') . '-' . $seq;
                if (Order::where('order_number', $orderNumber)->exists()) {
                    $skipped++;
                    continue;
                }

                $weight = mt_rand(1, 8); // kg bilangan bulat
                $totalPrice = $weight * $svc->price_per_kg; // selalu kelipatan 1.000

                // Jam transaksi antara 08:00 s.d. 16:59 WIB
                $hour = mt_rand(8, 16);
                $minute = mt_rand(0, 59);
                $paidAt = $cursor->copy()->setTime($hour, $minute, 0);

                // Tidak boleh ada pesanan setelah sekarang (tanggal maupun jam).
                if ($paidAt->gt($today)) {
                    $paidAt = $today->copy()->subMinutes(mt_rand(5, 180));
                }

                // Umur pesanan (hari): positif = sudah lewat, 0 = hari ini.
                $dayAge = (int) $paidAt->copy()->startOfDay()->diffInDays($todayStart);

                // Status sesuai umur pesanan
                if ($dayAge > 3) {
                    // Lebih dari 3 hari lalu: semua Selesai + sudah dibayar.
                    $status = 'completed';
                    $paymentStatus = 'paid';
                } elseif ($dayAge >= 1) {
                    // 1–3 hari lalu: campuran alur (Baru, Diproses, Siap Diambil, Selesai).
                    $status = ['order_received', 'washing', 'drying', 'ironing', 'ready_for_pickup', 'completed'][mt_rand(0, 5)];
                    $readyToPay = in_array($status, ['completed', 'ready_for_pickup']);
                    $payChance = match ($status) {
                        'order_received' => 35, // cash dibayar saat diterima
                        'washing' => 25,
                        'drying' => 20,
                        'ironing' => 15,
                        default => 0,
                    };
                    $paymentStatus = $readyToPay || mt_rand(1, 100) <= $payChance ? 'paid' : 'unpaid';
                } else {
                    // Hari ini: Baru/Diproses/Siap Diambil (biasanya belum selesai).
                    $status = ['order_received', 'washing', 'drying', 'ironing', 'ready_for_pickup'][mt_rand(0, 4)];
                    $payChance = match ($status) {
                        'order_received' => 30,
                        'washing' => 20,
                        'drying' => 15,
                        'ironing' => 10,
                        'ready_for_pickup' => 60,
                    };
                    $paymentStatus = mt_rand(1, 100) <= $payChance ? 'paid' : 'unpaid';
                }

                // Estimasi selesai sesuai durasi layanan (24/36/48 jam).
                $estimatedCompletionAt = $paidAt->copy()->addHours($svc->duration_hours);

                $order = Order::create([
                    'order_number' => $orderNumber,
                    'user_id' => $cust->id,
                    'service_id' => $svc->id,
                    'weight_kg' => $weight,
                    'total_price' => $totalPrice,
                    'status' => $status,
                    'payment_status' => $paymentStatus,
                    'payment_method' => ['cash', 'transfer'][mt_rand(0, 1)],
                    'payment_channel' => null,
                    'paid_at' => $paymentStatus === 'paid' ? $paidAt : null,
                    'estimated_completion_at' => $estimatedCompletionAt,
                    'notes' => 'Pesanan U ' . $cursor->format('d M Y'),
                    'created_at' => $paidAt,
                    'updated_at' => $paidAt,
                ]);

                // Detail pesanan
                OrderDetail::create([
                    'order_id' => $order->id,
                    'item_name' => $svc->name,
                    'quantity' => 1,
                    'weight_kg' => $weight,
                    'price_per_kg' => $svc->price_per_kg,
                    'subtotal' => $totalPrice,
                    'created_at' => $paidAt,
                    'updated_at' => $paidAt,
                ]);

                // Riwayat status berurutan dari Pesanan Diterima sampai status akhir
                $statusFlow = ['order_received','washing','drying','ironing','ready_for_pickup','completed'];
                $endIdx = array_search($status, $statusFlow, true);
                if ($endIdx === false) $endIdx = 0;
                $stepMinutes = 30;
                for ($si = 0; $si <= $endIdx; $si++) {
                    $st = $statusFlow[$si];
                    $ts = (clone $paidAt)->addMinutes($si * $stepMinutes);
                    OrderStatusHistory::create([
                        'order_id' => $order->id,
                        'status' => $st,
                        'changed_by_id' => ($si === 0 ? null : User::where('role','admin')->value('id')),
                        'notes' => $si === 0 ? 'Pesanan dibuat oleh pelanggan.' : null,
                        'created_at' => $ts,
                    ]);
                }

                // Konfirmasi + kunci berat untuk status lanjutan
                if ($status !== 'order_received') {
                    $order->update([
                        'confirmed_at' => (clone $paidAt)->addMinutes(10),
                        'confirmed_by' => User::where('role','admin')->value('id'),
                        'weight_locked_at' => (clone $paidAt)->addMinutes(20),
                        'weight_locked_by' => User::where('role','admin')->value('id'),
                    ]);
                }

                $created++;
            }

            $cursor->addDay();
        }

        // --- Normalisasi: pastikan order lanjutan sudah confirmed+locked (idempotent) ---
        $adminUser = User::where('role','admin')->first();
        $advancedStatuses = ['washing','drying','ironing','ready_for_pickup','completed'];
        Order::whereIn('status', $advancedStatuses)->get()->each(function($o) use ($adminUser){
            $updates = [];
            if(empty($o->confirmed_at)){ $updates['confirmed_at']= ($o->created_at ?? now())->copy()->addMinutes(10); $updates['confirmed_by']=$adminUser?->id; }
            if(empty($o->weight_locked_at)){ $updates['weight_locked_at']= ($o->created_at ?? now())->copy()->addMinutes(20); $updates['weight_locked_by']=$adminUser?->id; }
            if($o->weight_kg === null || (float)$o->weight_kg <= 0){ $w=($o->id % 8)+1; $price=$o->service?->price_per_kg ?? 8000; $updates['weight_kg']=$w; $updates['total_price']=round($w*$price,2); }
            if(!empty($updates)) $o->update($updates);
        });
        OrderStatusHistory::where('status','!=','order_received')->where('notes','like','Pesanan dibuat%')->update(['notes'=>null]);

        $this->ensureDec13RevenueTopUp($adminUser);

        // --- Ringkasan ---
        $this->command?->info("Seed selesai: {$created} pesanan baru, {$skipped} dilewati.");
        $dist = [];
        foreach ($counts as $idx => $count) {
            $dist[] = $customerRows[$idx]->name . '=' . $count;
        }
        $this->command?->info('Distribusi target: ' . implode(', ', $dist));
        $this->command?->info("Total pesanan: " . Order::count());
        $this->command?->info("Total pelanggan: " . User::where('role', 'customer')->count());
        $this->command?->info("Total detail: " . OrderDetail::count());
    }

    /**
     * Idempotent: ensure 2026-12-13 has >= 200k verified revenue (without touching existing orders).
     */
    private function ensureDec13RevenueTopUp($adminUser): void
    {
        $day = '2026-12-13';
        $rev = (float) Order::where('payment_status','verified')->whereDate('verified_at',$day)->sum('total_price');
        if ($rev >= 200000) return;

        $services = Service::all()->keyBy('name');
        $users = User::where('role','customer')->get()->keyBy('name');
        $rows = [
            ['code'=>'U-20261213-0008','customer'=>'Lika','service'=>'Cuci Setrika','weight'=>6,'method'=>'cash','created'=>'2026-12-13 10:15:00','paid'=>'2026-12-13 13:10:00','verified'=>'2026-12-13 13:20:00','notes'=>'Pisahkan baju putih'],
            ['code'=>'U-20261213-0009','customer'=>'Shoffi','service'=>'Cuci Kering','weight'=>6,'method'=>'transfer','created'=>'2026-12-13 11:30:00','paid'=>'2026-12-13 14:05:00','verified'=>'2026-12-13 14:15:00','notes'=>null],
            ['code'=>'U-20261213-0010','customer'=>'Icha','service'=>'Cuci Seluruh','weight'=>4,'method'=>'cash','created'=>'2026-12-13 12:45:00','paid'=>'2026-12-13 16:00:00','verified'=>'2026-12-13 16:10:00','notes'=>'Tanpa pewangi'],
        ];

        foreach ($rows as $r) {
            if (Order::where('order_number',$r['code'])->exists()) continue;
            $cust = $users[$r['customer']] ?? null;
            $svc = $services[$r['service']] ?? null;
            if (!$cust || !$svc) continue;
            $weight = (int)$r['weight'];
            $total = $weight * (float)$svc->price_per_kg;
            $createdAt = \Carbon\Carbon::parse($r['created'],'Asia/Jakarta');
            $paidAt = \Carbon\Carbon::parse($r['paid'],'Asia/Jakarta');
            $verifiedAt = \Carbon\Carbon::parse($r['verified'],'Asia/Jakarta');

            $order = Order::create([
                'order_number'=>$r['code'],'user_id'=>$cust->id,'service_id'=>$svc->id,
                'weight_kg'=>$weight,'weight_locked_at'=>$createdAt->copy()->addMinutes(20),'weight_locked_by'=>$adminUser?->id,
                'notes'=>$r['notes'],'status'=>'completed','confirmed_at'=>$createdAt->copy()->addMinutes(10),'confirmed_by'=>$adminUser?->id,
                'estimated_completion_at'=>$createdAt->copy()->addDay(),'total_price'=>$total,
                'payment_method'=>$r['method'],'payment_channel'=>null,'payment_status'=>'verified',
                'paid_at'=>$paidAt,'verified_at'=>$verifiedAt,'verified_by'=>$adminUser?->id,
                'created_at'=>$createdAt,'updated_at'=>$verifiedAt,
            ]);
            OrderDetail::create(['order_id'=>$order->id,'item_name'=>$svc->name,'quantity'=>1,'weight_kg'=>$weight,'price_per_kg'=>$svc->price_per_kg,'subtotal'=>$total,'created_at'=>$createdAt,'updated_at'=>$createdAt]);
            $flow=['order_received','washing','drying','ironing','ready_for_pickup','completed'];
            foreach($flow as $i=>$st){
                $ts=$createdAt->copy()->addMinutes($i*30);
                if($st==='ready_for_pickup') $ts=$paidAt->copy()->subMinutes(30);
                if($st==='completed') $ts=$verifiedAt->copy()->addMinutes(10);
                OrderStatusHistory::create(['order_id'=>$order->id,'status'=>$st,'changed_by_id'=>$i===0?null:$adminUser?->id,'notes'=>$i===0?'Pesanan dibuat oleh pelanggan.':null,'created_at'=>$ts]);
            }
        }
    }

    /** Tabel 10 pelanggan untuk ditampilkan setelah selesai. */
    public function customerTable(): array
    {
        return self::CUSTOMERS;
    }
}

