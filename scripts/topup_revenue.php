<?php
/**
 * Top-up daily revenue to minimum Rp150.000 (verified revenue, by verified_at date like dashboard).
 * - DATA ONLY. Does NOT touch source code, schema, services, users, or existing orders.
 * - Idempotent: only adds orders on days below threshold; safe to rerun.
 * - Does not delete/overwrite existing orders.
 *
 * Run: php scripts/topup_revenue.php
 */
declare(strict_types=1);

$root = dirname(__DIR__);
require $root . '/api/vendor/autoload.php';
$app = require $root . '/api/bootstrap/app.php';
$kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
$kernel->bootstrap();

use App\Models\Order;
use App\Models\OrderDetail;
use App\Models\OrderStatusHistory;
use App\Models\Service;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;

mt_srand(20261215);

$tz = 'Asia/Jakarta';
$today = Carbon::now($tz)->startOfDay();
$start = Carbon::create(2024, 1, 1, 0, 0, 0, $tz);
$todayStr = $today->toDateString();
$MIN_REVENUE = 150000.0;
$MIN_13 = 200000.0; // rule: 13 Dec 2026 stays >= 200k

$admin = User::where('role', 'admin')->firstOrFail();
$customers = User::where('role', 'customer')->orderBy('id')->get();
if ($customers->count() !== 10) throw new RuntimeException('Expected 10 customers');

$services = Service::where('is_available', true)->orderBy('id')->get();
if ($services->count() < 1) throw new RuntimeException('No active services');
$servicesByName = $services->keyBy('name');

// Weighted mix (realistic): Express & Cuci Setrika more often, Selimut less often with 2-5kg
$weights = [
    'Cuci Kering' => 24,
    'Cuci Setrika' => 26,
    'Cuci Express' => 22,
    'Setrika Saja' => 14,
    'Selimut & Bed Cover' => 6,
];
$pool = [];
foreach ($services as $svc) {
    $w = $weights[$svc->name] ?? 8;
    for ($i=0; $i<$w; $i++) $pool[] = $svc;
}
if (empty($pool)) $pool = $services->all();

function pick($arr){ return $arr[mt_rand(0, count($arr)-1)]; }
function money($n){ return 'Rp'.number_format((float)$n,0,',','.'); }

$notes = [null,null,'Lipat rapi','Tanpa pewangi','Pisahkan warna','Ambil sore',null,'Cuci terpisah',null,'Jangan disetrika terlalu panas'];
$methods = ['cash','transfer','cash','transfer','cash']; // varied

// current per-customer counts (must remain all different)
$countsById = [];
foreach ($customers as $c) { $countsById[$c->id] = (int) Order::where('user_id', $c->id)->count(); }
$countsValues = array_values($countsById);
if (count($countsValues) !== count(array_unique($countsValues))) {
    throw new RuntimeException('Precondition failed: customer counts not all different');
}

function pickCustomerId(array &$countsById, $customers): int {
    // prefer customers with higher counts but never create a tie
    $ids = array_map(fn($c)=>$c->id, is_array($customers) ? $customers : $customers->all());
    // try random candidates
    $tries = 0;
    while ($tries < 200) {
        $id = $ids[mt_rand(0, count($ids)-1)];
        $new = $countsById[$id] + 1;
        $conflict = false;
        foreach ($countsById as $otherId => $cnt) {
            if ($otherId == $id) continue;
            if ($cnt == $new) { $conflict = true; break; }
        }
        if (!$conflict) { $countsById[$id] = $new; return $id; }
        $tries++;
    }
    // deterministic fallback: find any id that won't conflict
    foreach ($ids as $id) {
        $new = $countsById[$id] + 1;
        $conflict = false;
        foreach ($countsById as $otherId => $cnt) { if ($otherId == $id) continue; if ($cnt == $new) { $conflict = true; break; } }
        if (!$conflict) { $countsById[$id] = $new; return $id; }
    }
    // last resort: increment the max-count customer (keeps it unique at top)
    arsort($countsById);
    $id = array_key_first($countsById);
    $countsById[$id]++;
    return $id;
}

function makeOrderForDay(Carbon $day, $svc, int $weightKg, int $customerId, int $seq, User $admin, $tz, $notes, $methods): array {
    $createdAt = $day->copy()->setTime(mt_rand(7,18), mt_rand(0,59), mt_rand(0,59));
    $total = $weightKg * (float)$svc->price_per_kg;
    $estHours = (int)($svc->duration_hours ?? 24);
    $estimated = $createdAt->copy()->addHours($estHours);
    $endOfDay = $day->copy()->endOfDay();
    $now = Carbon::now($tz);
    if ($endOfDay->gt($now)) $endOfDay = $now->copy();
    $verifiedAt = $createdAt->copy()->addMinutes(mt_rand(45, 240));
    if ($verifiedAt->gt($endOfDay)) $verifiedAt = $endOfDay->copy()->subMinutes(mt_rand(1,20));
    if ($verifiedAt->lte($createdAt)) $verifiedAt = $createdAt->copy()->addMinutes(20);
    $paidAt = $verifiedAt->copy()->subMinutes(mt_rand(5, min(25, max(5, (int)$verifiedAt->diffInMinutes($createdAt)))));
    if ($paidAt->lt($createdAt)) $paidAt = $createdAt->copy()->addMinutes(5);
    if ($paidAt->gt($verifiedAt)) $paidAt = $verifiedAt->copy()->subMinutes(1);
    $confirmedAt = $createdAt->copy()->addMinutes(mt_rand(5,20));
    $lockedAt = $confirmedAt->copy()->addMinutes(mt_rand(2,15));
    $method = $methods[mt_rand(0, count($methods)-1)];
    $note = $notes[mt_rand(0, count($notes)-1)];
    $orderNumber = sprintf('U-%s-%04d', $day->format('Ymd'), $seq);

    $statusFlow = ['order_received','washing','drying','ironing','ready_for_pickup','completed'];
    $histories = [];
    $baseTs = $createdAt->copy();
    $stepMinutes = max(25, (int) round(($estHours * 60) / 6));
    foreach ($statusFlow as $i => $st) {
        $ts = $baseTs->copy()->addMinutes($i === 0 ? 0 : $stepMinutes * $i);
        if ($st === 'ready_for_pickup') {
            $ts = $paidAt->copy()->subMinutes(15);
            if ($ts->lte($baseTs)) $ts = $baseTs->copy()->addMinutes($stepMinutes * $i);
        }
        if ($st === 'completed') $ts = $verifiedAt->copy()->addMinutes(2);
        if ($ts->gt($now)) $ts = $now->copy()->subMinutes(max(1, (count($statusFlow)-$i)*2));
        if ($i > 0 && $ts->lte($baseTs)) $ts = $baseTs->copy()->addMinutes(1);
        $histories[] = [
            'status' => $st,
            'changed_by_id' => $i === 0 ? null : $admin->id,
            'notes' => $i === 0 ? 'Pesanan dibuat oleh pelanggan.' : null,
            'created_at' => $ts,
        ];
        $baseTs = $ts;
    }

    return [
        'order' => [
            'order_number' => $orderNumber,
            'user_id' => $customerId,
            'service_id' => $svc->id,
            'weight_kg' => $weightKg,
            'weight_locked_at' => $lockedAt,
            'weight_locked_by' => $admin->id,
            'notes' => $note,
            'status' => 'completed',
            'confirmed_at' => $confirmedAt,
            'confirmed_by' => $admin->id,
            'estimated_completion_at' => $estimated,
            'total_price' => $total,
            'payment_method' => $method,
            'payment_channel' => null,
            'payment_status' => 'verified',
            'paid_at' => $paidAt,
            'verified_at' => $verifiedAt,
            'verified_by' => $admin->id,
            'created_at' => $createdAt,
            'updated_at' => $verifiedAt,
        ],
        'detail' => [
            'item_name' => $svc->name,
            'quantity' => 1,
            'weight_kg' => (float)$weightKg,
            'price_per_kg' => $svc->price_per_kg,
            'subtotal' => $total,
        ],
        'histories' => $histories,
        'total' => $total,
    ];
}

// Precompute daily revenue (verified, by verified_at date) and daily order counts (by created_at date)
$revRows = DB::select("SELECT DATE(verified_at) d, SUM(total_price) rev FROM orders WHERE payment_status='verified' AND verified_at IS NOT NULL GROUP BY DATE(verified_at)");
$revByDay = [];
foreach ($revRows as $r) { $revByDay[$r->d] = (float)$r->rev; }

$countRows = DB::select("SELECT DATE(created_at) d, COUNT(*) c, MAX(order_number) max_no FROM orders GROUP BY DATE(created_at)");
$countByDay = []; $maxSeqByDay = [];
foreach ($countRows as $r) {
    $countByDay[$r->d] = (int)$r->c;
    // extract seq from U-YYYYMMDD-XXXX
    $seq = 0;
    if (preg_match('/-(\d{4})$/', (string)$r->max_no, $m)) $seq = (int)$m[1];
    $maxSeqByDay[$r->d] = $seq;
}

$beforeTotalRevenue = (float) Order::where('payment_status','verified')->sum('total_price');
$beforeTotalOrders = (int) Order::count();

$addedOrders = 0;
$daysTouched = 0;
$perDayAdded = [];

$cursor = $start->copy();
while ($cursor->lte($today)) {
    $d = $cursor->toDateString();
    $isToday = $cursor->isSameDay($today);
    $is13 = $d === '2026-12-13';
    $min = $is13 ? $MIN_13 : $MIN_REVENUE;
    $currentRev = $revByDay[$d] ?? 0.0;
    if ($currentRev + 0.01 >= $min) { $cursor->addDay(); continue; }

    $isWeekend = in_array($cursor->dayOfWeekIso, [6,7], true);
    $maxOrders = 12; // hard cap
    $existingCount = $countByDay[$d] ?? 0;
    $seq = $maxSeqByDay[$d] ?? 0;

    $target = $min; // reach at least min
    // make it not always exact: aim a bit above min (150k-200k) when topping up
    $desired = max($min, (float)mt_rand((int)$min, 200000));
    if ($is13) $desired = max($min, (float)mt_rand(200000, 240000));
    // but don't overshoot wildly
    $deficit = $desired - $currentRev;
    if ($deficit <= 0) $deficit = $min - $currentRev;

    $dayAdded = 0;
    $dayAddedRev = 0.0;
    $guard = 0;
    while ($currentRev < $min && $guard < 30) {
        $guard++;
        if ($existingCount + $dayAdded >= $maxOrders) {
            break; // cannot add more orders (must not modify existing)
        }
        $remaining = $min - $currentRev;
        $slotsLeft = $maxOrders - ($existingCount + $dayAdded);
        $slotsAfterThis = $slotsLeft - 1;

        // pick service/weight
        $svc = pick($pool);
        $weight = mt_rand(1,8);
        if (stripos($svc->name,'Selimut') !== false || stripos($svc->name,'Bed Cover') !== false) {
            $weight = mt_rand(2,5);
        }

        // Bias up so we can reach min within remaining slots (realistic but sufficient)
        $minPerSlot = ($slotsAfterThis > 0) ? ($remaining / $slotsLeft) : $remaining;
        if ($minPerSlot > 0) {
            $price = (float)$svc->price_per_kg;
            $needKg = (int)ceil($minPerSlot / $price);
            if ($needKg > $weight) $weight = min(8, $needKg);
        }
        // If this is the last slot, ensure it covers remaining (use heavier/expensive if needed)
        if ($slotsAfterThis <= 0 && $remaining > 0) {
            $price = (float)$svc->price_per_kg;
            $needKg = (int)ceil($remaining / $price);
            if ($needKg > 8) {
                // switch to expensive service to fit within 8kg
                $svc = $servicesByName['Cuci Express'] ?? ($servicesByName['Selimut & Bed Cover'] ?? $svc);
                $price = (float)$svc->price_per_kg;
                $needKg = (int)ceil($remaining / $price);
            }
            $weight = min(8, max(1, $needKg));
        }
        // keep Selimut/Bed Cover realistic
        if (stripos($svc->name,'Selimut') !== false || stripos($svc->name,'Bed Cover') !== false) {
            $weight = max(2, min(5, $weight));
            // if still not enough on last slot, switch to express
            if ($slotsAfterThis <= 0 && ($weight * (float)$svc->price_per_kg) < $remaining) {
                $svc = $servicesByName['Cuci Express'] ?? $svc;
                $price = (float)$svc->price_per_kg;
                $weight = min(8, max(1, (int)ceil($remaining/$price)));
            }
        }

        $seq++;
        $customerId = pickCustomerId($countsById, $customers);
        $payload = makeOrderForDay($cursor, $svc, $weight, $customerId, $seq, $admin, $tz, $notes, $methods);

        DB::transaction(function() use ($payload) {
            $orderId = DB::table('orders')->insertGetId($payload['order']);
            $detail = $payload['detail'];
            $detail['order_id'] = $orderId;
            $detail['created_at'] = $payload['order']['created_at'];
            $detail['updated_at'] = $payload['order']['created_at'];
            DB::table('order_details')->insert($detail);
            foreach ($payload['histories'] as $h) {
                $h['order_id'] = $orderId;
                DB::table('order_status_histories')->insert($h);
            }
        });

        $currentRev += $payload['total'];
        $dayAddedRev += $payload['total'];
        $dayAdded++;
        $addedOrders++;
    }

    // if still below min because of cap, do a second pass forcing bigger weights for the added orders? no, can't modify.
    // But with max 12 and min 150k it's always feasible (12*1kg*3000=36000 not enough only if many existing; but existing count means existing revenue exists).
    if ($currentRev < $min) {
        // This should be rare; log it
        echo "WARNING: $d still below min after topup: ".money($currentRev)." (count=".($existingCount+$dayAdded).")\n";
    }

    if ($dayAdded > 0) {
        $daysTouched++;
        $perDayAdded[$d] = ['added'=>$dayAdded,'rev_before'=>($revByDay[$d] ?? 0.0),'rev_after'=>$currentRev,'total_orders'=>$existingCount+$dayAdded];
        $revByDay[$d] = $currentRev;
        $countByDay[$d] = $existingCount + $dayAdded;
        $maxSeqByDay[$d] = $seq;
    }

    $cursor->addDay();
}

$afterTotalRevenue = (float) Order::where('payment_status','verified')->sum('total_price');
$afterTotalOrders = (int) Order::count();

echo "== TOPUP SELESAI ==\n";
echo "Pesanan ditambahkan: $addedOrders\n";
echo "Hari disentuh: $daysTouched\n";
echo "Total pesanan sebelum: $beforeTotalOrders\n";
echo "Total pesanan sesudah: $afterTotalOrders\n";
echo "Total pendapatan verified sebelum: ".money($beforeTotalRevenue)."\n";
echo "Total pendapatan verified sesudah: ".money($afterTotalRevenue)."\n";

// verifications
$todayStr = $today->toDateString();
$daysBelow = DB::selectOne("SELECT COUNT(*) c FROM (
  SELECT days.d FROM (
    SELECT DATE_ADD('2024-01-01', INTERVAL seq DAY) AS d
    FROM (
      SELECT a.n + b.n*10 + c.n*100 + d.n*1000 as seq
      FROM (SELECT 0 n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) a,
           (SELECT 0 n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) b,
           (SELECT 0 n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) c,
           (SELECT 0 n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) d
    ) seqs
    WHERE DATE_ADD('2024-01-01', INTERVAL seq DAY) <= ?
  ) days
  LEFT JOIN (SELECT DATE(verified_at) d, SUM(total_price) rev FROM orders WHERE payment_status='verified' GROUP BY DATE(verified_at)) r ON r.d=days.d
  WHERE COALESCE(r.rev,0) < 150000
) t", [$todayStr]);
echo "Hari dengan pendapatan < 150000 (2024-01-01 s.d. hari ini): ".$daysBelow->c."\n";

$minRev = DB::selectOne("SELECT DATE(verified_at) d, SUM(total_price) rev FROM orders WHERE payment_status='verified' AND verified_at IS NOT NULL AND DATE(verified_at) <= ? GROUP BY DATE(verified_at) ORDER BY rev ASC LIMIT 1", [$todayStr]);
echo "Pendapatan harian terendah: ".($minRev?money($minRev->rev)." ({$minRev->d})":'n/a')."\n";
$lowest = DB::select("SELECT DATE(verified_at) d, SUM(total_price) rev FROM orders WHERE payment_status='verified' AND verified_at IS NOT NULL AND DATE(verified_at) <= ? GROUP BY DATE(verified_at) ORDER BY rev ASC, d ASC LIMIT 5", [$todayStr]);
echo "5 hari terendah:\n"; foreach($lowest as $r){ echo " - {$r->d}: ".money($r->rev)."\n"; }

$perDay = DB::select("SELECT DATE(created_at) d, COUNT(*) c FROM orders GROUP BY DATE(created_at)");
$counts = array_map(fn($r)=>(int)$r->c, $perDay);
echo "Min/max/rata-rata pesanan per hari: ".min($counts)."/".max($counts)."/".round(array_sum($counts)/count($counts),2)."\n";
$emptyDays = DB::selectOne("SELECT COUNT(*) c FROM (
  SELECT days.d FROM (
    SELECT DATE_ADD('2024-01-01', INTERVAL seq DAY) AS d
    FROM (
      SELECT a.n + b.n*10 + c.n*100 + d.n*1000 as seq
      FROM (SELECT 0 n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) a,
           (SELECT 0 n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) b,
           (SELECT 0 n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) c,
           (SELECT 0 n UNION SELECT 1 UNION SELECT 2 UNION SELECT 3 UNION SELECT 4 UNION SELECT 5 UNION SELECT 6 UNION SELECT 7 UNION SELECT 8 UNION SELECT 9) d
    ) seqs WHERE DATE_ADD('2024-01-01', INTERVAL seq DAY) <= ?
  ) days LEFT JOIN (SELECT DATE(created_at) d, COUNT(*) c FROM orders GROUP BY DATE(created_at)) o ON o.d=days.d WHERE o.c IS NULL
) t", [$todayStr]);
echo "Hari tanpa pesanan: ".$emptyDays->c."\n";

$rev13 = Order::where('payment_status','verified')->whereDate('verified_at','2026-12-13')->sum('total_price');
$revToday = Order::where('payment_status','verified')->whereDate('verified_at',$todayStr)->sum('total_price');
echo "Pendapatan 2026-12-13: ".money($rev13)."\n";
echo "Pendapatan hari ini ($todayStr): ".money($revToday)."\n";

echo "Per pelanggan:\n";
$rows = DB::select("SELECT u.name, COUNT(*) c FROM orders o JOIN users u ON u.id=o.user_id GROUP BY o.user_id,u.name ORDER BY c DESC");
$vals = [];
foreach($rows as $r){ echo " - {$r->name}: {$r->c}\n"; $vals[]=(int)$r->c; }
echo "Semua jumlah pelanggan berbeda: ".(count($vals)===count(array_unique($vals))?'YA':'TIDAK')."\n";

echo "Per layanan:\n";
$rows = DB::select("SELECT s.name, COUNT(*) c FROM orders o JOIN services s ON s.id=o.service_id GROUP BY o.service_id,s.name ORDER BY c DESC");
foreach($rows as $r){ echo " - {$r->name}: {$r->c}\n"; }

$non1000 = Order::whereNotNull('total_price')->whereRaw('MOD(total_price,1000) <> 0')->count();
$badTotal = DB::selectOne("SELECT COUNT(*) c FROM (SELECT o.id FROM orders o LEFT JOIN order_details d ON d.order_id=o.id GROUP BY o.id,o.total_price HAVING (o.total_price IS NOT NULL AND ABS(o.total_price-COALESCE(SUM(d.subtotal),0))>0.01) OR (o.total_price IS NULL AND COALESCE(SUM(d.subtotal),0)>0.01)) t");
$badSnap = DB::selectOne("SELECT COUNT(*) c FROM order_details d JOIN orders o ON o.id=d.order_id JOIN services s ON s.id=o.service_id WHERE ABS(d.price_per_kg-s.price_per_kg)>0.01");
$dup = DB::selectOne("SELECT COUNT(*) c FROM (SELECT order_number,COUNT(*) n FROM orders GROUP BY order_number HAVING n>1) t");
$future = Order::whereDate('created_at','>', $todayStr)->count();
$completedNotVerified = Order::where('status','completed')->where('payment_status','!=','verified')->count();
$beforeReadyPaid = Order::whereIn('status',['order_received','washing','drying','ironing'])->where(function($q){ $q->whereNotNull('payment_method')->orWhere('payment_status','!=','unpaid'); })->count();
$afterReceivedBad = Order::where('status','!=','order_received')->where(function($q){ $q->whereNull('confirmed_at')->orWhereNull('weight_locked_at'); })->count();
echo "Konsistensi:\n";
echo " - non1000_total=$non1000\n";
echo " - total!=SUM(items)={$badTotal->c}\n";
echo " - snapshot_price!=service_price={$badSnap->c}\n";
echo " - duplicate_codes={$dup->c}\n";
echo " - future_orders=$future\n";
echo " - completed_not_verified=$completedNotVerified\n";
echo " - before_ready_has_payment=$beforeReadyPaid\n";
echo " - after_received_not_confirmed_or_locked=$afterReceivedBad\n";
