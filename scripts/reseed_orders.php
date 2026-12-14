<?php
/**
 * Reseed orders/orders_details/order_status_histories only.
 * - Does NOT touch source code, services, users, or schema.
 * - Idempotent: truncates transaction tables then refills.
 * - Reads active services from DB (no hardcoded prices).
 *
 * Run: php scripts/reseed_orders.php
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

mt_srand(20261214);

$tz = 'Asia/Jakarta';
$today = Carbon::now($tz)->startOfDay(); // 2026-12-14
$start = Carbon::create(2024, 1, 1, 0, 0, 0, $tz);
$todayStr = $today->toDateString();

$admin = User::where('role', 'admin')->firstOrFail();
$customers = User::where('role', 'customer')->orderBy('id')->get();
if ($customers->count() !== 10) {
    throw new RuntimeException('Expected 10 customers, found ' . $customers->count());
}

$services = Service::where('is_available', true)->orderBy('id')->get();
if ($services->count() < 1) {
    throw new RuntimeException('No available services found');
}
$servicesByName = $services->keyBy('name');

$weights = [
    'Cuci Kering' => 32,
    'Cuci Setrika' => 28,
    'Cuci Express' => 12,
    'Setrika Saja' => 10,
    'Selimut & Bed Cover' => 6,
];
$pool = [];
foreach ($services as $svc) {
    $w = $weights[$svc->name] ?? 8;
    for ($i = 0; $i < $w; $i++) $pool[] = $svc;
}
if (empty($pool)) $pool = $services->all();

function pick($arr) { return $arr[mt_rand(0, count($arr) - 1)]; }
function money($n) { return 'Rp' . number_format((float)$n, 0, ',', '.'); }

echo "== Backup expected in backups/ ==\n";
echo "Services (active):\n";
foreach($services as $s){ echo " - {$s->name} | {$s->price_per_kg}/kg | {$s->duration_hours}h\n"; }

$notes = [null,null,null,'Tanpa pewangi','Pisahkan baju putih','Lipat rapi','Jangan disetrika terlalu panas','Ambil sore',null,'Cuci terpisah'];
$statusFlow = ['order_received','washing','drying','ironing','ready_for_pickup','completed'];

// PASS 1: build plans for all days (no customer assignment yet)
$allPlans = []; // [dateStr => [plans...]]
$cursor = $start->copy();
while ($cursor->lte($today)) {
    $date = $cursor->copy();
    $dateStr = $date->toDateString();
    $isWeekend = in_array($date->dayOfWeekIso, [6,7], true);
    $isToday = $date->isSameDay($today);
    $is13 = $dateStr === '2026-12-13';

    $ordersPlan = [];
    $dayRevenue = 0.0;

    $makeCompleted = function() use (&$ordersPlan,&$dayRevenue,$pool,$notes,$date) {
        $svc = pick($pool);
        $weight = mt_rand(1,8);
        if (stripos($svc->name,'Selimut') !== false || stripos($svc->name,'Bed Cover') !== false) {
            $weight = mt_rand(1,3);
        }
        $total = $weight * (float)$svc->price_per_kg;
        $hour = mt_rand(7,19); $minute = mt_rand(0,59);
        $ordersPlan[] = [
            'service'=>$svc,'weight'=>$weight,'total'=>$total,
            'created_at'=>$date->copy()->setTime($hour,$minute,mt_rand(0,59)),
            'note'=>$notes[mt_rand(0,count($notes)-1)],
            'method'=>(mt_rand(0,1)===0)?'cash':'transfer',
            'status'=>'completed','payment_status'=>'verified',
        ];
        $dayRevenue += $total;
    };

    if ($isToday) {
        // today: mixed demo, verified revenue ~112000 (100k-130k)
        $mk = function($svcName,$weight,$status,$payStatus,$method,$hour,$min,$note=null) use (&$ordersPlan,$servicesByName,$date){
            $svc = $servicesByName[$svcName] ?? $servicesByName->first();
            $total = $weight ? $weight*(float)$svc->price_per_kg : null;
            $ordersPlan[] = [
                'service'=>$svc,'weight'=>$weight,'total'=>$total,
                'created_at'=>$date->copy()->setTime($hour,$min,mt_rand(0,59)),
                'note'=>$note,'method'=>$method,'status'=>$status,'payment_status'=>$payStatus,
            ];
        };
        $mk('Cuci Kering',8,'completed','verified','cash',9,10,null);          // 24000
        $mk('Cuci Kering',6,'completed','verified','transfer',10,5,'Lipat rapi'); // 18000
        $mk('Cuci Setrika',4,'completed','verified','cash',10,40,null);        // 20000 => 62000? wait compute
        // adjust to get ~100-130k verified. Let's be explicit:
        $ordersPlan = [];
        $mk('Cuci Kering',8,'completed','verified','cash',8,15,null);          // 24000
        $mk('Cuci Setrika',6,'completed','verified','transfer',9,5,'Lipat rapi'); // 30000
        $mk('Cuci Kering',6,'completed','verified','cash',10,0,null);          // 18000
        $mk('Cuci Express',4,'completed','verified','transfer',10,45,null);    // 40000 => total 112000
        $mk('Cuci Setrika',4,'ready_for_pickup','paid_pending','cash',11,10,null);
        $mk('Setrika Saja',4,'ready_for_pickup','unpaid',null,11,35,null);
        $mk('Cuci Setrika',3,'washing','unpaid',null,8,30,null);
        $mk('Cuci Kering',5,'drying','unpaid',null,8,50,null);
        $mk('Cuci Express',null,'order_received','unpaid',null,12,5,'Tanpa pewangi');
        $dayRevenue = 112000;
    } else {
        $minRevenue = $is13 ? 200000 : 70000;
        $dayCount = $isWeekend ? mt_rand(4,9) : mt_rand(2,8);
        if (!$isWeekend && $dayCount > 6 && mt_rand(0,100) < 40) $dayCount = mt_rand(3,6);
        if ($is13) $dayCount = max($dayCount, 5);

        for($i=0;$i<$dayCount;$i++) $makeCompleted();

        while ($dayRevenue < $minRevenue) {
            $bumped = false;
            for($j=0;$j<count($ordersPlan);$j++){
                $p = &$ordersPlan[$j];
                if ($p['weight'] < 8) {
                    $p['weight'] += 1;
                    $newTotal = $p['weight'] * (float)$p['service']->price_per_kg;
                    $dayRevenue += ($newTotal - $p['total']);
                    $p['total'] = $newTotal;
                    $bumped = true;
                    if ($dayRevenue >= $minRevenue) { unset($p); break; }
                }
                unset($p);
            }
            if ($dayRevenue >= $minRevenue) break;
            $cap = $isWeekend ? 9 : 8;
            if (count($ordersPlan) >= $cap) {
                // force max weights
                foreach($ordersPlan as &$p){
                    if($p['weight'] < 8){ $newTotal = 8*(float)$p['service']->price_per_kg; $dayRevenue += ($newTotal-$p['total']); $p['weight']=8; $p['total']=$newTotal; }
                    if($dayRevenue >= $minRevenue) break;
                }
                unset($p);
                if ($dayRevenue < $minRevenue) { $makeCompleted(); } // last resort (can exceed cap slightly)
                continue;
            } else {
                $makeCompleted();
            }
        }
        // cap 13th to reasonable
        if ($is13) {
            while($dayRevenue > 270000) {
                $reduced=false;
                for($j=count($ordersPlan)-1;$j>=0;$j--){
                    $p=&$ordersPlan[$j];
                    if($p['weight']>1 && $dayRevenue - (float)$p['service']->price_per_kg >= 200000){
                        $p['weight']--; $p['total']=$p['weight']*(float)$p['service']->price_per_kg; $dayRevenue -= (float)$p['service']->price_per_kg; $reduced=true;
                    }
                    unset($p);
                    if($dayRevenue <= 260000) break;
                }
                if(!$reduced) break;
            }
        }
    }

    $allPlans[$dateStr] = $ordersPlan;
    $cursor->addDay();
}

$totalOrders = 0;
foreach($allPlans as $d=>$ps){ $totalOrders += count($ps); }
echo "Total orders to create: $totalOrders\n";

// PASS 2: assign customers with distinct counts summing to totalOrders
$names = $customers->pluck('name')->values()->all();
sort($names); // deterministic base
// deterministic shuffle
$shuffled = $names;
for($i=count($shuffled)-1;$i>0;$i--){ $j=mt_rand(0,$i); [$shuffled[$i],$shuffled[$j]] = [$shuffled[$j],$shuffled[$i]]; }

// build 10 distinct counts summing to $totalOrders
// base distribution: 2 loyal, 4 medium, 4 rare
$base = [850, 720, 560, 500, 460, 420, 260, 240, 220, 200]; // sum 4430
$sumBase = array_sum($base);
$diff = $totalOrders - $sumBase; // distribute diff
// distribute diff across slots while keeping distinct and reasonable
$i = 0;
while($diff != 0){
    $idx = $i % 10;
    if($diff > 0){ $base[$idx]++; $diff--; }
    else { if($base[$idx] > 100){ $base[$idx]--; $diff++; } }
    $i++;
    if($i > 200000) break;
}
// ensure distinct
rsort($base);
for($a=0;$a<10;$a++){
    for($b=$a+1;$b<10;$b++){
        if($base[$a] === $base[$b]){
            // bump $a (larger) up
            $base[$a]++;
            // adjust last down if possible to keep sum
            for($k=9;$k>=0;$k--){
                if($k!==$a && $base[$k] > 100 && !in_array($base[$k]-1, [$base[$a]], true)){
                    // but need to be careful; simple: reduce last
                }
            }
        }
    }
}
// robust distinct fix
rsort($base);
$seen = [];
foreach($base as $k=>$v){
    while(in_array($v,$seen,true)) $v++;
    $seen[] = $v;
    $base[$k]=$v;
}
// fix sum back to totalOrders
$cur = array_sum($base);
while($cur > $totalOrders){
    // reduce largest that won't collide
    rsort($base);
    $ok=false;
    for($k=count($base)-1;$k>=0;$k--){
        $candidate = $base[$k]-1;
        if($candidate < 50) continue;
        if(in_array($candidate,$base,true)) continue;
        $base[$k]=$candidate; $cur--; $ok=true; break;
    }
    if(!$ok){ $base[count($base)-1]--; $cur--; }
}
while($cur < $totalOrders){
    rsort($base);
    $ok=false;
    for($k=0;$k<count($base);$k++){
        $candidate = $base[$k]+1;
        if(in_array($candidate,$base,true)) continue;
        $base[$k]=$candidate; $cur++; $ok=true; break;
    }
    if(!$ok){ $base[0]++; $cur++; }
}
// final distinctness guarantee
rsort($base);
$usedVals=[];
foreach($base as $k=>$v){ while(in_array($v,$usedVals,true)){$v++;} $usedVals[]=$v; $base[$k]=$v; }
// adjust sum after distinctness nudges
$cur=array_sum($base);
while($cur !== $totalOrders){
    if($cur > $totalOrders){
        rsort($base);
        $reduced=false;
        for($k=count($base)-1;$k>=0;$k--){ $cand=$base[$k]-1; if($cand>=50 && !in_array($cand,$base,true)){ $base[$k]=$cand; $cur--; $reduced=true; break; } }
        if(!$reduced) break;
    } else {
        rsort($base);
        $added=false;
        for($k=0;$k<count($base);$k++){ $cand=$base[$k]+1; if(!in_array($cand,$base,true)){ $base[$k]=$cand; $cur++; $added=true; break; } }
        if(!$added) break;
    }
}
rsort($base);
if(array_sum($base) !== $totalOrders || count(array_unique($base)) !== 10){
    throw new RuntimeException('Could not build distinct customer counts. sum='.array_sum($base).' total='.$totalOrders.' unique='.count(array_unique($base)).' counts='.implode(',',$base));
}

$targetByName = [];
foreach($shuffled as $i=>$name){ $targetByName[$name] = $base[$i]; }

echo "Customer targets (distinct):\n";
$tp = $targetByName; arsort($tp); foreach($tp as $n=>$t){ echo " - $n: $t\n"; }
echo "Sum: ".array_sum($targetByName)."\n";

// Build assignment pool
$customerPool = [];
foreach ($targetByName as $name => $t) { for ($x=0;$x<$t;$x++) $customerPool[] = $name; }
for($i=count($customerPool)-1;$i>0;$i--){ $j=mt_rand(0,$i); [$customerPool[$i],$customerPool[$j]] = [$customerPool[$j],$customerPool[$i]]; }
$poolIdx = 0;
$usedCount = array_fill_keys(array_keys($targetByName), 0);

$pickCustomer = function() use (&$customerPool,&$poolIdx,&$usedCount,$targetByName){
    $n=count($customerPool);
    for($k=0;$k<$n;$k++){
        $idx = ($poolIdx + $k) % $n;
        $name = $customerPool[$idx];
        if (($usedCount[$name] ?? 0) < ($targetByName[$name] ?? 0)) {
            $poolIdx = ($idx + 1) % $n;
            $usedCount[$name]++;
            return $name;
        }
    }
    // should not happen
    $name = array_key_first($targetByName);
    $usedCount[$name] = ($usedCount[$name]??0)+1;
    return $name;
};

$customersByName = $customers->keyBy('name');

// PASS 3: write to DB
DB::statement('SET FOREIGN_KEY_CHECKS=0');
OrderStatusHistory::truncate();
OrderDetail::truncate();
Order::truncate();
DB::statement('SET FOREIGN_KEY_CHECKS=1');

$created = 0;
ksort($allPlans);
foreach ($allPlans as $dateStr => $ordersPlan) {
    $seq = 1;
    // sort by created_at for stable numbering
    usort($ordersPlan, function($a,$b){ return $a['created_at'] <=> $b['created_at']; });
    foreach ($ordersPlan as $plan) {
        $svc = $plan['service'];
        $custName = $pickCustomer();
        $cust = $customersByName[$custName];
        $createdAt = $plan['created_at'];
        $weight = $plan['weight'];
        $total = $plan['total'];
        $status = $plan['status'];
        $paymentStatus = $plan['payment_status'] ?? 'unpaid';
        $method = $plan['method'] ?? null;

        $confirmedAt = null; $confirmedBy = null;
        $weightLockedAt = null; $weightLockedBy = null;
        $paidAt = null; $verifiedAt = null; $verifiedBy = null;

        $hasWeight = ($weight !== null && $weight > 0);
        $isBeforeReady = in_array($status,['order_received','washing','drying','ironing'],true);
        $isReady = $status === 'ready_for_pickup';
        $isCompleted = $status === 'completed';

        if ($status !== 'order_received') {
            $confirmedAt = $createdAt->copy()->addMinutes(mt_rand(5,20));
            $confirmedBy = $admin->id;
        }
        if ($hasWeight && $status !== 'order_received') {
            $weightLockedAt = $confirmedAt ? $confirmedAt->copy()->addMinutes(mt_rand(2,15)) : $createdAt->copy()->addMinutes(15);
            $weightLockedBy = $admin->id;
        }

        if ($status === 'order_received') {
            $method = null; $paymentStatus = 'unpaid'; $paidAt=null; $verifiedAt=null; $verifiedBy=null;
            $total = null; $weight = null; $hasWeight=false;
            $confirmedAt=null; $confirmedBy=null; $weightLockedAt=null; $weightLockedBy=null;
        }
        if ($isBeforeReady) {
            $method = null; $paymentStatus = 'unpaid'; $paidAt=null; $verifiedAt=null; $verifiedBy=null;
        }
        if ($isReady) {
            $readyAt = $createdAt->copy()->addHours(max(2, min((int)$svc->duration_hours, 24)));
            if ($paymentStatus === 'paid_pending') {
                $paidAt = $readyAt->copy()->addMinutes(mt_rand(10,90));
                $verifiedAt = null; $verifiedBy = null;
            } elseif ($paymentStatus === 'verified') {
                $paidAt = $readyAt->copy()->addMinutes(mt_rand(10,60));
                $verifiedAt = $paidAt->copy()->addMinutes(mt_rand(5,30));
                $verifiedBy = $admin->id;
            } else { // unpaid
                $paidAt = null; $verifiedAt = null; $verifiedBy = null; $method = null;
            }
        }
        if ($isCompleted) {
            $paymentStatus = 'verified';
            if (!$method) $method = (mt_rand(0,1)===0)?'cash':'transfer';
            // Keep verified_at on the SAME calendar day as the order (daily revenue rule)
            $endOfDay = $createdAt->copy()->endOfDay();
            $now = Carbon::now($tz);
            if ($endOfDay->gt($now)) $endOfDay = $now->copy();
            $verifiedAt = $createdAt->copy()->addMinutes(mt_rand(30, 240));
            if ($verifiedAt->gt($endOfDay)) $verifiedAt = $endOfDay->copy()->subMinutes(mt_rand(1,30));
            if ($verifiedAt->lte($createdAt)) $verifiedAt = $createdAt->copy()->addMinutes(15);
            $paidAt = $verifiedAt->copy()->subMinutes(mt_rand(5, min(30, max(5, (int)$verifiedAt->diffInMinutes($createdAt)))));
            if ($paidAt->lt($createdAt)) $paidAt = $createdAt->copy()->addMinutes(1);
            if ($paidAt->gt($verifiedAt)) $paidAt = $verifiedAt->copy()->subMinutes(1);
            $verifiedBy = $admin->id;
        }

        $orderNumber = sprintf('U-%s-%04d', Carbon::parse($dateStr, $tz)->format('Ymd'), $seq);
        $seq++;
        $estHours = (int) ($svc->duration_hours ?? 24);
        $estimated = $createdAt->copy()->addHours($estHours);

        $orderId = DB::table('orders')->insertGetId([
            'order_number' => $orderNumber,
            'user_id' => $cust->id,
            'service_id' => $svc->id,
            'weight_kg' => $weight,
            'weight_locked_at' => $weightLockedAt,
            'weight_locked_by' => $weightLockedBy,
            'notes' => $plan['note'] ?? null,
            'status' => $status,
            'confirmed_at' => $confirmedAt,
            'confirmed_by' => $confirmedBy,
            'estimated_completion_at' => $estimated,
            'total_price' => $total,
            'payment_method' => ($isBeforeReady || ($isReady && $paymentStatus==='unpaid')) ? null : $method,
            'payment_channel' => null,
            'payment_status' => $paymentStatus,
            'paid_at' => $paidAt,
            'verified_at' => $verifiedAt,
            'verified_by' => $verifiedBy,
            'created_at' => $createdAt,
            'updated_at' => $verifiedAt ?? $paidAt ?? $weightLockedAt ?? $confirmedAt ?? $createdAt,
        ]);

        $detailWeight = $hasWeight ? (float)$weight : 0.0;
        $detailSubtotal = $hasWeight ? (float)$total : 0.0;
        DB::table('order_details')->insert([
            'order_id' => $orderId,
            'item_name' => $svc->name,
            'quantity' => 1,
            'weight_kg' => $detailWeight,
            'price_per_kg' => $svc->price_per_kg,
            'subtotal' => $detailSubtotal,
            'created_at' => $createdAt,
            'updated_at' => $createdAt,
        ]);

        $endIdx = array_search($status, $statusFlow, true);
        if ($endIdx === false) $endIdx = 0;
        $baseTs = $createdAt->copy();
        $stepMinutes = max(30, (int) round(($estHours * 60) / 6));
        $now = Carbon::now($tz);
        for($i=0;$i<=$endIdx;$i++){
            $st = $statusFlow[$i];
            $ts = $baseTs->copy()->addMinutes($i * $stepMinutes);
            if ($i === 0) $ts = $baseTs->copy();
            if ($st === 'ready_for_pickup') {
                $ref = $paidAt ?? $baseTs->copy()->addMinutes(max(60,$estHours*45));
                $ts = $ref->copy()->subMinutes(20);
                if ($ts->lte($baseTs)) $ts = $baseTs->copy()->addMinutes($i*$stepMinutes);
            }
            if ($st === 'completed' && $verifiedAt) {
                $ts = $verifiedAt->copy()->addMinutes(5);
            }
            if ($ts->gt($now)) $ts = $now->copy()->subMinutes(max(1, ($endIdx-$i)*5));
            if ($i > 0 && $ts->lte($baseTs)) $ts = $baseTs->copy()->addMinutes($i);
            // ensure monotonic
            DB::table('order_status_histories')->insert([
                'order_id' => $orderId,
                'status' => $st,
                'changed_by_id' => $i===0 ? null : $admin->id,
                'notes' => $i===0 ? 'Pesanan dibuat oleh pelanggan.' : null,
                'created_at' => $ts,
            ]);
            $baseTs = $ts; // monotonic anchor
        }

        $created++;
    }
}

echo "\n== SELESAI ==\n";
echo "Total orders: ".Order::count()."\n";
echo "Tanggal pertama: ".Order::min('created_at')."\n";
echo "Tanggal terakhir: ".Order::max('created_at')."\n";

$revRows = DB::select("SELECT DATE(verified_at) d, SUM(total_price) rev, COUNT(*) c FROM orders WHERE payment_status='verified' AND verified_at IS NOT NULL AND DATE(verified_at) < ? GROUP BY DATE(verified_at) ORDER BY rev ASC LIMIT 5", [$todayStr]);
echo "5 hari pendapatan terendah (sebelum hari ini):\n";
foreach($revRows as $r){ echo " - {$r->d}: Rp".number_format((float)$r->rev,0,',','.')." ({$r->c} order)\n"; }

$minRev = DB::selectOne("SELECT DATE(verified_at) d, SUM(total_price) rev FROM orders WHERE payment_status='verified' AND verified_at IS NOT NULL AND DATE(verified_at) < ? GROUP BY DATE(verified_at) ORDER BY rev ASC LIMIT 1", [$todayStr]);
echo "Pendapatan harian terendah: ".($minRev ? money($minRev->rev)." ({$minRev->d})" : 'n/a')."\n";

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
    WHERE DATE_ADD('2024-01-01', INTERVAL seq DAY) < ?
  ) days
  LEFT JOIN (SELECT DATE(verified_at) d, SUM(total_price) rev FROM orders WHERE payment_status='verified' GROUP BY DATE(verified_at)) r ON r.d=days.d
  WHERE COALESCE(r.rev,0) < 70000
) t", [$todayStr]);
echo "Hari dengan pendapatan < 70000 (sampai kemarin): ".$daysBelow->c."\n";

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
foreach($rows as $r){ echo " - {$r->name}: {$r->c}\n"; }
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
