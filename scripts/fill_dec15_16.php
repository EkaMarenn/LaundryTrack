<?php
/**
 * Fill orders for 2026-12-15 and 2026-12-16 (Asia/Jakarta) - DATA ONLY.
 * Idempotent: skips order_numbers that already exist. Does NOT delete/overwrite existing orders.
 * Run: php scripts/fill_dec15_16.php
 */
declare(strict_types=1);

$root = dirname(__DIR__);
require $root . '/api/vendor/autoload.php';
$app = require $root . '/api/bootstrap/app.php';
$kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
$kernel->bootstrap();

use Carbon\Carbon;
use Illuminate\Support\Facades\DB;

$tz = 'Asia/Jakarta';
$now = Carbon::now($tz);
echo "NOW=" . $now->toDateTimeString() . " ($tz)\n";

$admin = DB::table('users')->where('role','admin')->first();
if (!$admin) { throw new RuntimeException('Admin not found'); }
$customers = DB::table('users')->where('role','customer')->orderBy('id')->get()->keyBy('name');
$services = DB::table('services')->where('is_available',1)->orderBy('id')->get()->keyBy('name');
if ($services->count() < 1) throw new RuntimeException('No active services');

function svc($services, $name){ if(!isset($services[$name])) throw new RuntimeException("Service not found: $name"); return $services[$name]; }
function cust($customers, $name){ if(!isset($customers[$name])) throw new RuntimeException("Customer not found: $name"); return $customers[$name]; }

$plans = [];

// ===== 2026-12-15 (full day) =====
// 5 Selesai verified, 1 Disetrika, 1 Siap Diambil unpaid, 1 Siap Diambil paid_pending
$plans[] = ['code'=>'U-20261215-0001','date'=>'2026-12-15','created'=>'2026-12-15 07:10:00','customer'=>'Nadia','service'=>'Cuci Kering','weight'=>7,'status'=>'completed','payment_status'=>'verified','method'=>'cash','paid'=>'2026-12-15 09:50:00','verified'=>'2026-12-15 10:30:00','notes'=>'Lipat rapi'];
$plans[] = ['code'=>'U-20261215-0002','date'=>'2026-12-15','created'=>'2026-12-15 08:05:00','customer'=>'Shoffi','service'=>'Cuci Setrika','weight'=>6,'status'=>'completed','payment_status'=>'verified','method'=>'transfer','paid'=>'2026-12-15 11:40:00','verified'=>'2026-12-15 12:20:00','notes'=>null];
$plans[] = ['code'=>'U-20261215-0003','date'=>'2026-12-15','created'=>'2026-12-15 09:30:00','customer'=>'Valen','service'=>'Cuci Express','weight'=>7,'status'=>'completed','payment_status'=>'verified','method'=>'transfer','paid'=>'2026-12-15 13:10:00','verified'=>'2026-12-15 13:40:00','notes'=>'Tanpa pewangi'];
$plans[] = ['code'=>'U-20261215-0004','date'=>'2026-12-15','created'=>'2026-12-15 10:20:00','customer'=>'Mutiara','service'=>'Cuci Setrika','weight'=>4,'status'=>'ironing','payment_status'=>'unpaid','method'=>null,'paid'=>null,'verified'=>null,'notes'=>'Jangan disetrika terlalu panas'];
$plans[] = ['code'=>'U-20261215-0005','date'=>'2026-12-15','created'=>'2026-12-15 11:15:00','customer'=>'Icha','service'=>'Cuci Setrika','weight'=>8,'status'=>'completed','payment_status'=>'verified','method'=>'cash','paid'=>'2026-12-15 14:30:00','verified'=>'2026-12-15 15:10:00','notes'=>'Pisahkan baju putih'];
$plans[] = ['code'=>'U-20261215-0006','date'=>'2026-12-15','created'=>'2026-12-15 14:05:00','customer'=>'Pipit','service'=>'Cuci Kering','weight'=>5,'status'=>'ready_for_pickup','payment_status'=>'unpaid','method'=>null,'paid'=>null,'verified'=>null,'notes'=>null];
$plans[] = ['code'=>'U-20261215-0007','date'=>'2026-12-15','created'=>'2026-12-15 13:40:00','customer'=>'Lika','service'=>'Setrika Saja','weight'=>7,'status'=>'completed','payment_status'=>'verified','method'=>'cash','paid'=>'2026-12-15 16:30:00','verified'=>'2026-12-15 17:05:00','notes'=>'Ambil sore'];
$plans[] = ['code'=>'U-20261215-0008','date'=>'2026-12-15','created'=>'2026-12-15 15:30:00','customer'=>'Anisa','service'=>'Cuci Express','weight'=>3,'status'=>'ready_for_pickup','payment_status'=>'paid_pending','method'=>'transfer','paid'=>'2026-12-15 18:10:00','verified'=>null,'notes'=>'Pakai parfum lembut'];

// ===== 2026-12-16 (today, up to now) =====
// verified revenue >=150k from Selesai-verified; mix: Diterima, Dicuci, Dijemur/Disetrika, Siap Diambil unpaid & paid_pending
$plans[] = ['code'=>'U-20261216-0001','date'=>'2026-12-16','created'=>'2026-12-16 05:35:00','customer'=>'Viola','service'=>'Cuci Express','weight'=>8,'status'=>'completed','payment_status'=>'verified','method'=>'cash','paid'=>'2026-12-16 07:10:00','verified'=>'2026-12-16 07:25:00','notes'=>'Minta selesai pagi'];
$plans[] = ['code'=>'U-20261216-0002','date'=>'2026-12-16','created'=>'2026-12-16 06:05:00','customer'=>'Dea','service'=>'Cuci Express','weight'=>9,'status'=>'completed','payment_status'=>'verified','method'=>'transfer','paid'=>'2026-12-16 07:50:00','verified'=>'2026-12-16 08:05:00','notes'=>null];
$plans[] = ['code'=>'U-20261216-0003','date'=>'2026-12-16','created'=>'2026-12-16 06:20:00','customer'=>'Pipit','service'=>'Cuci Kering','weight'=>5,'status'=>'washing','payment_status'=>'unpaid','method'=>null,'paid'=>null,'verified'=>null,'notes'=>'Cuci terpisah'];
$plans[] = ['code'=>'U-20261216-0004','date'=>'2026-12-16','created'=>'2026-12-16 06:45:00','customer'=>'Mutiara','service'=>'Cuci Setrika','weight'=>4,'status'=>'ironing','payment_status'=>'unpaid','method'=>null,'paid'=>null,'verified'=>null,'notes'=>null];
$plans[] = ['code'=>'U-20261216-0005','date'=>'2026-12-16','created'=>'2026-12-16 07:05:00','customer'=>'Lika','service'=>'Cuci Kering','weight'=>6,'status'=>'ready_for_pickup','payment_status'=>'unpaid','method'=>null,'paid'=>null,'verified'=>null,'notes'=>'Ambil siang'];
$plans[] = ['code'=>'U-20261216-0006','date'=>'2026-12-16','created'=>'2026-12-16 07:30:00','customer'=>'Nadia','service'=>'Setrika Saja','weight'=>3,'status'=>'ready_for_pickup','payment_status'=>'paid_pending','method'=>'transfer','paid'=>'2026-12-16 08:00:00','verified'=>null,'notes'=>null];
$plans[] = ['code'=>'U-20261216-0007','date'=>'2026-12-16','created'=>'2026-12-16 07:55:00','customer'=>'Icha','service'=>'Selimut & Bed Cover','weight'=>null,'status'=>'order_received','payment_status'=>'unpaid','method'=>null,'paid'=>null,'verified'=>null,'notes'=>'Selimut tebal'];

// --- helpers ---
function statusFlow(): array { return ['order_received','washing','drying','ironing','ready_for_pickup','completed']; }
function statusIndex(string $s): int { $i=array_search($s, statusFlow(), true); return $i===false?0:$i; }

function buildHistories(string $status, Carbon $createdAt, Carbon $now, Carbon $estimated, ?Carbon $paidAt, ?Carbon $verifiedAt, int $adminId): array {
    $flow = statusFlow();
    $idx = statusIndex($status);
    $rows = [];
    $prev = $createdAt->copy();
    // step spacing based on estimated duration
    $totalMinutes = max(60, $createdAt->diffInMinutes($estimated));
    $step = max(15, (int) round($totalMinutes / 6));
    for ($i=0; $i <= $idx; $i++) {
        $st = $flow[$i];
        if ($i === 0) {
            $ts = $createdAt->copy();
        } else {
            $ts = $prev->copy()->addMinutes($step + rand(0,10));
        }
        if ($st === 'ready_for_pickup' && $paidAt) {
            $ts = $paidAt->copy()->subMinutes(rand(5,15));
        }
        if ($st === 'completed') {
            $base = $verifiedAt ? $verifiedAt->copy()->addMinutes(2) : $prev->copy()->addMinutes($step);
            $ts = $base;
        }
        // clamp to now
        if ($ts->gt($now)) $ts = $now->copy()->subSeconds(max(5, ($idx-$i+1)*30));
        if ($i > 0 && $ts->lte($prev)) $ts = $prev->copy()->addMinutes(1);
        if ($ts->gt($now)) $ts = $now->copy();
        $note = $i === 0 ? 'Pesanan dibuat oleh pelanggan.' : null;
        $rows[] = ['status'=>$st,'changed_by_id'=>$i===0?null:$adminId,'notes'=>$note,'created_at'=>$ts->toDateTimeString()];
        $prev = $ts;
    }
    return $rows;
}

$inserted = [];
$skipped = [];

foreach ($plans as $p) {
    $createdAt = Carbon::parse($p['created'], $tz);
    if ($createdAt->gt($now)) {
        echo "SKIP (future): {$p['code']} {$p['created']}\n";
        $skipped[] = $p['code'].' (future)';
        continue;
    }
    $exists = DB::table('orders')->where('order_number', $p['code'])->exists();
    if ($exists) {
        echo "SKIP (exists): {$p['code']}\n";
        $skipped[] = $p['code'].' (exists)';
        continue;
    }

    $svc = svc($services, $p['service']);
    $cus = cust($customers, $p['customer']);
    $weight = $p['weight'] !== null ? (int)$p['weight'] : null;
    $pricePerKg = (float)$svc->price_per_kg;
    $total = $weight !== null ? $weight * $pricePerKg : null;
    $estHours = (int)($svc->duration_hours ?? 24);
    $estimated = $createdAt->copy()->addHours($estHours);

    $isReceived = $p['status'] === 'order_received';
    $confirmedAt = $isReceived ? null : $createdAt->copy()->addMinutes(rand(5,20));
    $confirmedBy = $isReceived ? null : $admin->id;
    $lockedAt = null; $lockedBy = null;
    if (!$isReceived && $weight !== null) {
        $lockedAt = $confirmedAt->copy()->addMinutes(rand(2,10));
        $lockedBy = $admin->id;
    }

    $paidAt = $p['paid'] ? Carbon::parse($p['paid'], $tz) : null;
    $verifiedAt = $p['verified'] ? Carbon::parse($p['verified'], $tz) : null;
    $verifiedBy = $verifiedAt ? $admin->id : null;

    // safety: no times after now
    foreach (['createdAt'=>$createdAt,'confirmedAt'=>$confirmedAt,'lockedAt'=>$lockedAt,'paidAt'=>$paidAt,'verifiedAt'=>$verifiedAt] as $k=>$v) {
        if ($v && $v->gt($now)) throw new RuntimeException("{$p['code']} has $k after now: ".$v->toDateTimeString());
    }

    // rule checks
    if (!$isReceived) {
        if (!$confirmedAt || !$lockedAt || $weight === null) throw new RuntimeException("{$p['code']} beyond received must be confirmed+locked+weighted");
    } else {
        if ($confirmedAt || $lockedAt || $weight !== null) throw new RuntimeException("{$p['code']} received must not be confirmed/locked/weighted");
    }
    if (!in_array($p['status'], ['ready_for_pickup','completed'], true)) {
        if ($p['method'] !== null || $p['payment_status'] !== 'unpaid' || $paidAt || $verifiedAt) throw new RuntimeException("{$p['code']} pre-ready must have no payment");
    }
    if ($p['status'] === 'completed') {
        if ($p['payment_status'] !== 'verified' || !$verifiedAt) throw new RuntimeException("{$p['code']} completed must be verified");
    }
    if ($p['payment_status'] === 'paid_pending' && !$paidAt) throw new RuntimeException("{$p['code']} paid_pending needs paid_at");
    if ($p['payment_status'] === 'verified' && (!$paidAt || !$verifiedAt)) throw new RuntimeException("{$p['code']} verified needs paid_at+verified_at");

    DB::beginTransaction();
    try {
        $orderId = DB::table('orders')->insertGetId([
            'order_number' => $p['code'],
            'user_id' => $cus->id,
            'service_id' => $svc->id,
            'weight_kg' => $weight,
            'weight_locked_at' => $lockedAt,
            'weight_locked_by' => $lockedBy,
            'notes' => $p['notes'],
            'status' => $p['status'],
            'confirmed_at' => $confirmedAt,
            'confirmed_by' => $confirmedBy,
            'estimated_completion_at' => $estimated,
            'total_price' => $total,
            'payment_method' => $p['method'],
            'payment_channel' => null,
            'payment_status' => $p['payment_status'],
            'paid_at' => $paidAt,
            'verified_at' => $verifiedAt,
            'verified_by' => $verifiedBy,
            'created_at' => $createdAt,
            'updated_at' => $verifiedAt ?? $paidAt ?? $lockedAt ?? $confirmedAt ?? $createdAt,
        ]);

        DB::table('order_details')->insert([
            'order_id' => $orderId,
            'item_name' => $svc->name,
            'quantity' => 1,
            'weight_kg' => $weight !== null ? (float)$weight : 0,
            'price_per_kg' => $pricePerKg,
            'subtotal' => $total ?? 0,
            'created_at' => $createdAt,
            'updated_at' => $createdAt,
        ]);

        $histories = buildHistories($p['status'], $createdAt, $now, $estimated, $paidAt, $verifiedAt, (int)$admin->id);
        foreach ($histories as $h) {
            DB::table('order_status_histories')->insert([
                'order_id' => $orderId,
                'status' => $h['status'],
                'changed_by_id' => $h['changed_by_id'],
                'notes' => $h['notes'],
                'created_at' => $h['created_at'],
            ]);
        }

        DB::commit();
        $inserted[] = $p['code'];
        echo "INSERTED: {$p['code']} {$p['customer']} {$p['service']} {$p['status']} {$p['payment_status']} total=" . ($total ?? 0) . "\n";
    } catch (Throwable $e) {
        DB::rollBack();
        throw $e;
    }
}

echo "\n== SUMMARY ==\n";
echo "Inserted: " . count($inserted) . "\n";
foreach ($inserted as $c) echo " - $c\n";
echo "Skipped: " . count($skipped) . "\n";
foreach ($skipped as $c) echo " - $c\n";