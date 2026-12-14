<?php
/**
 * Reshape pre-today order data for natural daily revenue variation.
 * - DATA ONLY. No source/schema/service/user changes.
 * - Keeps TODAY (2026-12-14) orders intact.
 * - Rebuilds orders before today (2024-01-01 .. yesterday) with natural revenue pattern.
 * - Idempotent: deletes/rebuilds only pre-today transaction rows.
 * Run: php scripts/reshape_revenue.php
 */
declare(strict_types=1);

$root = dirname(__DIR__);
require $root . '/api/vendor/autoload.php';
$app = require $root . '/api/bootstrap/app.php';
$kernel = $app->make(Illuminate\Contracts\Console\Kernel::class);
$kernel->bootstrap();

use App\Models\Order;
use App\Models\Service;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Support\Facades\DB;

mt_srand(20261214);

$tz = 'Asia/Jakarta';
$today = Carbon::now($tz)->startOfDay();
$start = Carbon::create(2024, 1, 1, 0, 0, 0, $tz);
$yesterday = $today->copy()->subDay();
$todayStr = $today->toDateString();

$admin = User::where('role', 'admin')->firstOrFail();
$customers = User::where('role', 'customer')->orderBy('id')->get();
if ($customers->count() !== 10) throw new RuntimeException('Expected 10 customers');
$services = Service::where('is_available', true)->orderBy('id')->get();
if ($services->count() < 1) throw new RuntimeException('No active services');
$servicesByName = $services->keyBy('name');

function pick($arr){ return $arr[mt_rand(0, count($arr)-1)]; }
function money($n){ return 'Rp'.number_format((float)$n,0,',','.'); }
function clampv($v,$a,$b){ return max($a,min($b,$v)); }

$dates = [];
$cursor = $start->copy();
while ($cursor->lte($yesterday)) { $dates[] = $cursor->copy(); $cursor->addDay(); }
$n = count($dates);

$targets = [];
$prev = 220000; $prev2 = 220000; $momentum = 0;
foreach ($dates as $i => $d) {
    $dateStr = $d->toDateString();
    $dow = $d->dayOfWeekIso;
    $dom = (int)$d->day;
    $month = (int)$d->month;
    $year = (int)$d->year;

    $trend = 195000 + ($i / max(1,$n-1)) * 50000;
    $dowFactor = [1=>-25000,2=>-18000,3=>-8000,4=>3000,5=>18000,6=>32000,7=>15000][$dow];
    $dowFactor += mt_rand(-12000, 12000);

    $payFactor = 0;
    if ($dom >= 25 || $dom <= 5) $payFactor += 22000;
    elseif ($dom >= 10 && $dom <= 20) $payFactor -= 12000;
    else $payFactor += 5000;
    $payFactor += mt_rand(-8000, 8000);

    $season = 0;
    if (in_array($month,[11,12,1,2,3],true)) $season += 15000;
    if ($month == 12) $season += 20000;
    if (in_array($month,[6,7],true)) $season += 12000;
    $ymd = $d->format('Y-m-d');
    $ramadanBoost = 0;
    if ($year==2024 && $ymd >= '2024-03-20' && $ymd <= '2024-04-05') $ramadanBoost = 35000;
    if ($year==2024 && $ymd >= '2024-04-06' && $ymd <= '2024-04-14') $ramadanBoost = 70000;
    if ($year==2025 && $ymd >= '2025-03-10' && $ymd <= '2025-03-25') $ramadanBoost = 35000;
    if ($year==2025 && $ymd >= '2025-03-26' && $ymd <= '2025-04-03') $ramadanBoost = 70000;
    if ($year==2026 && $ymd >= '2026-02-25' && $ymd <= '2026-03-15') $ramadanBoost = 35000;
    if ($year==2026 && $ymd >= '2026-03-16' && $ymd <= '2026-03-24') $ramadanBoost = 70000;
    $season += $ramadanBoost;

    $momentum = $momentum * 0.55 + ($prev - $prev2) * 0.25;
    $momentum = clampv($momentum, -50000, 50000);
    $noise = mt_rand(-35000, 35000);

    $target = $trend + $dowFactor + $payFactor + $season + $momentum + $noise;
    if (mt_rand(1,100) <= 10) $target -= mt_rand(20000, 70000);
    if (mt_rand(1,100) <= 4) $target += mt_rand(120000, 320000);
    if ($dateStr === '2026-12-13') $target = max($target, 230000);
    $target = clampv($target, 150000, 750000);
    $target = $target + mt_rand(0, 9000);
    $target = clampv($target, 150000, 750000);
    $target = round($target / 1000) * 1000;
    $targets[$dateStr] = $target;
    $prev2 = $prev; $prev = $target;
}

// Anti-zigzag: break alternating up-down > 3
$vals = array_values($targets); $keys = array_keys($targets);
for ($pass=0; $pass<3; $pass++) {
    for ($i=2; $i<count($vals)-1; $i++) {
        $d1 = $vals[$i-1] - $vals[$i-2]; $d2 = $vals[$i] - $vals[$i-1]; $d3 = $vals[$i+1] - $vals[$i];
        $s1 = $d1==0?0:($d1>0?1:-1); $s2 = $d2==0?0:($d2>0?1:-1); $s3 = $d3==0?0:($d3>0?1:-1);
        if ($s1!=0 && $s2!=0 && $s3!=0 && $s1==-$s2 && $s2==-$s3) {
            $vals[$i] = round((($vals[$i-1] + $vals[$i+1]) / 2 + $vals[$i]) / 2 / 1000) * 1000;
            $vals[$i] = clampv($vals[$i], 150000, 750000);
        }
    }
}
foreach ($keys as $idx=>$k) { $targets[$k] = $vals[$idx]; }
if (isset($targets['2026-12-13']) && $targets['2026-12-13'] < 200000) $targets['2026-12-13'] = 215000 + mt_rand(0,35)*1000;

// Distribution shaping
$allVals = array_values($targets); $totalDays = count($allVals);
$pct300 = count(array_filter($allVals, fn($v)=>$v>300000))/$totalDays;
$pct450 = count(array_filter($allVals, fn($v)=>$v>450000))/$totalDays;
if ($pct300 < 0.30) {
    foreach ($targets as $k=>$v) { if ($v>=230000 && $v<=290000 && mt_rand(1,100)<=30) $targets[$k]=$v+mt_rand(20000,70000); }
}
if ($pct300 > 0.38) {
    foreach ($targets as $k=>$v) { if ($v>=300000 && $v<=360000 && mt_rand(1,100)<=35) $targets[$k]=$v-mt_rand(20000,60000); }
}
if ($pct450 < 0.05) {
    foreach ($targets as $k=>$v) { if ($v>=380000 && $v<=480000 && mt_rand(1,100)<=18) $targets[$k]=$v+mt_rand(50000,150000); }
}
if ($pct450 > 0.09) {
    foreach ($targets as $k=>$v) { if ($v>500000 && mt_rand(1,100)<=30) $targets[$k]=$v-mt_rand(40000,120000); }
}
// final anti-zigzag after shaping (strong)
$vals = array_values($targets); $keys = array_keys($targets);
for ($pass=0; $pass<12; $pass++) {
    $changed=false;
    for ($i=1; $i<count($vals)-1; $i++) {
        $sPrev = ($vals[$i] - $vals[$i-1]) == 0 ? 0 : (($vals[$i] - $vals[$i-1]) > 0 ? 1 : -1);
        $sNext = ($vals[$i+1] - $vals[$i]) == 0 ? 0 : (($vals[$i+1] - $vals[$i]) > 0 ? 1 : -1);
        if ($sPrev != 0 && $sNext != 0 && $sPrev == -$sNext) {
            // check if this is 3rd+ alternation
            $sPrev2 = $i>=2 ? (($vals[$i-1]-$vals[$i-2])==0?0:(($vals[$i-1]-$vals[$i-2])>0?1:-1)) : 0;
            $sNext2 = $i+2 < count($vals) ? (($vals[$i+2]-$vals[$i+1])==0?0:(($vals[$i+2]-$vals[$i+1])>0?1:-1)) : 0;
            $altLeft = ($sPrev2!=0 && $sPrev2 == -$sPrev);
            $altRight = ($sNext2!=0 && $sNext2 == -$sNext);
            if ($altLeft || $altRight) {
                // force continue previous direction
                $step = mt_rand(3000, 35000);
                $vals[$i] = $vals[$i-1] + ($sPrev * $step);
                $vals[$i] = clampv(round($vals[$i]/1000)*1000, 150000, 750000);
                $changed=true;
            }
        }
    }
    if(!$changed) break;
}
foreach ($keys as $idx=>$k) { $targets[$k] = $vals[$idx]; }
foreach ($targets as $k=>$v) {
    $v = clampv(round($v/1000)*1000, 150000, 750000);
    if ($k==='2026-12-13' && $v < 200000) $v = 220000;
    $targets[$k] = $v;
}
// --- helpers for plan building ---
function pickServiceForTarget($services, $servicesByName, $target) {
    $high = $target >= 350000;
    $veryHigh = $target >= 500000;
    $pool = [];
    foreach ($services as $svc) {
        $name = $svc->name;
        $w = 10;
        if ($name === 'Cuci Kering') $w = $high ? 18 : 28;
        elseif ($name === 'Cuci Setrika') $w = $high ? 28 : 24;
        elseif ($name === 'Cuci Express') $w = $high ? 22 : 14;
        elseif ($name === 'Setrika Saja') $w = $high ? 10 : 14;
        elseif (stripos($name,'Selimut')!==false || stripos($name,'Bed Cover')!==false) $w = $veryHigh ? 18 : ($high ? 10 : 5);
        else $w = $high ? 12 : 8;
        for($k=0;$k<$w;$k++) $pool[] = $svc;
    }
    return $pool[mt_rand(0,count($pool)-1)];
}
function pickWeight($svc, $target) {
    $name = $svc->name;
    if (stripos($name,'Selimut')!==false || stripos($name,'Bed Cover')!==false) return mt_rand(2,5);
    if ($target >= 500000) return mt_rand(2,10);
    if ($target >= 300000) return mt_rand(1,8);
    return mt_rand(1,7);
}
function adjustPlansToTarget($plans, $target, $services, $minC, $maxC) {
    $svcArr = $services instanceof \Illuminate\Support\Collection ? $services->all() : (array)$services;
    $sum = 0; foreach($plans as $p) $sum += $p['total'];
    $guard=0;
    while ($sum < $target && $guard < 100) {
        $guard++;
        $bumped=false;
        for ($i=0;$i<count($plans) && $sum < $target;$i++) {
            $p=&$plans[$i];
            $maxW = (stripos($p['service']->name,'Selimut')!==false || stripos($p['service']->name,'Bed Cover')!==false) ? 5 : 10;
            if ($p['weight'] < $maxW) { $p['weight']++; $p['total']=$p['weight']*(float)$p['service']->price_per_kg; $sum += (float)$p['service']->price_per_kg; $bumped=true; }
            unset($p);
        }
        if ($sum >= $target) break;
        if (count($plans) < $maxC) {
            $svc = $svcArr[mt_rand(0,count($svcArr)-1)];
            $w = mt_rand(2,8);
            if (stripos($svc->name,'Selimut')!==false || stripos($svc->name,'Bed Cover')!==false) $w = mt_rand(2,4);
            $total=$w*(float)$svc->price_per_kg;
            $plans[]=['service'=>$svc,'weight'=>$w,'total'=>$total]; $sum += $total;
        } else {
            foreach($plans as &$p){ $maxW=(stripos($p['service']->name,'Selimut')!==false||stripos($p['service']->name,'Bed Cover')!==false)?5:10; while($p['weight']<$maxW && $sum<$target){ $p['weight']++; $p['total']=$p['weight']*(float)$p['service']->price_per_kg; $sum+=(float)$p['service']->price_per_kg; } }
            unset($p);
            break;
        }
    }
    // ensure >= 150000
    $sum = 0; foreach($plans as $p) $sum += $p['total'];
    if ($sum < 150000) {
        $svc = $svcArr[mt_rand(0,count($svcArr)-1)];
        $need = 150000 - $sum;
        $w = min(10, max(1,(int)ceil($need/max(1,(float)$svc->price_per_kg))));
        $plans[]=['service'=>$svc,'weight'=>$w,'total'=>$w*(float)$svc->price_per_kg];
    }
    return $plans;
}

// --- plan orders per day ---
$allPlans = [];
$totalOrders = 0;
foreach ($dates as $d) {
    $dateStr = $d->toDateString();
    $target = $targets[$dateStr];
    $isWeekend = in_array($d->dayOfWeekIso,[6,7],true);
    $baseCount = (int)round($target / 45000);
    $baseCount += mt_rand(-1,1);
    $minC = 5; $maxC = $isWeekend ? 20 : 18;
    if ($target >= 500000) { $minC = max($minC, 10); $maxC = 20; }
    elseif ($target >= 350000) { $minC = max($minC, 7); }
    $count = (int)clampv($baseCount, $minC, $maxC);

    $plans = [];
    for ($i=0;$i<$count;$i++) {
        $svc = pickServiceForTarget($services, $servicesByName, $target);
        $weight = pickWeight($svc, $target);
        $price = (float)$svc->price_per_kg;
        $plans[] = ['service'=>$svc,'weight'=>$weight,'total'=>$weight*$price];
    }
    $plans = adjustPlansToTarget($plans, $target, $services, $minC, $maxC);
    $allPlans[$dateStr] = $plans;
    $totalOrders += count($plans);
}

// --- customer assignment (distinct counts, spread) ---
$names = $customers->pluck('name')->values()->all(); sort($names);
$shuffled = $names;
for($i=count($shuffled)-1;$i>0;$i--){ $j=mt_rand(0,$i); [$shuffled[$i],$shuffled[$j]] = [$shuffled[$j],$shuffled[$i]]; }
$baseCounts = [intval($totalOrders*0.20), intval($totalOrders*0.17), intval($totalOrders*0.13), intval($totalOrders*0.11), intval($totalOrders*0.10), intval($totalOrders*0.09), intval($totalOrders*0.08), intval($totalOrders*0.06), intval($totalOrders*0.04), 0];
$baseCounts[9] = $totalOrders - array_sum(array_slice($baseCounts,0,9));
rsort($baseCounts);
// ensure distinct
$usedVals=[]; foreach($baseCounts as $k=>$v){ while(in_array($v,$usedVals,true)) $v++; $usedVals[]=$v; $baseCounts[$k]=$v; }
// fix sum
$cur=array_sum($baseCounts);
while($cur>$totalOrders){ rsort($baseCounts); $ok=false; for($k=count($baseCounts)-1;$k>=0;$k--){ $cand=$baseCounts[$k]-1; if($cand>=50 && !in_array($cand,$baseCounts,true)){ $baseCounts[$k]=$cand; $cur--; $ok=true; break; } } if(!$ok){ $baseCounts[count($baseCounts)-1]--; $cur--; } }
while($cur<$totalOrders){ rsort($baseCounts); $ok=false; for($k=0;$k<count($baseCounts);$k++){ $cand=$baseCounts[$k]+1; if(!in_array($cand,$baseCounts,true)){ $baseCounts[$k]=$cand; $cur++; $ok=true; break; } } if(!$ok){ $baseCounts[0]++; $cur++; } }
rsort($baseCounts); $usedVals=[]; foreach($baseCounts as $k=>$v){ while(in_array($v,$usedVals,true)) $v++; $usedVals[]=$v; $baseCounts[$k]=$v; }
$cur=array_sum($baseCounts);
while($cur!=$totalOrders){ if($cur>$totalOrders){ rsort($baseCounts); $done=false; for($k=count($baseCounts)-1;$k>=0;$k--){ $cand=$baseCounts[$k]-1; if($cand>=50 && !in_array($cand,$baseCounts,true)){ $baseCounts[$k]=$cand;$cur--; $done=true; break;} } if(!$done) break; } else { rsort($baseCounts); $done=false; for($k=0;$k<count($baseCounts);$k++){ $cand=$baseCounts[$k]+1; if(!in_array($cand,$baseCounts,true)){ $baseCounts[$k]=$cand;$cur++; $done=true; break;} } if(!$done) break; } }
rsort($baseCounts);
if(array_sum($baseCounts)!==$totalOrders || count(array_unique($baseCounts))!==10) {
    // simple fallback adjust
    $baseCounts[0] += ($totalOrders - array_sum($baseCounts));
    $usedVals=[]; foreach($baseCounts as $k=>$v){ while(in_array($v,$usedVals,true)) $v++; $usedVals[]=$v; $baseCounts[$k]=$v; }
    $cur=array_sum($baseCounts); $baseCounts[0]+=($totalOrders-$cur);
}
$targetByName=[]; foreach($shuffled as $i=>$name){ $targetByName[$name]=$baseCounts[$i]; }
echo "Total orders to create (pre-today): $totalOrders\n";
echo "Customer targets:\n"; $tp=$targetByName; arsort($tp); foreach($tp as $nm=>$c){ echo " - $nm: $c\n"; }
if (count(array_unique(array_values($targetByName))) !== 10) throw new RuntimeException('Customer counts not distinct');
if (array_sum($targetByName) !== $totalOrders) throw new RuntimeException('Customer counts sum mismatch '.array_sum($targetByName)." vs $totalOrders");

$customerPool=[]; foreach($targetByName as $name=>$t){ for($x=0;$x<$t;$x++) $customerPool[]=$name; }
for($i=count($customerPool)-1;$i>0;$i--){ $j=mt_rand(0,$i); [$customerPool[$i],$customerPool[$j]] = [$customerPool[$j],$customerPool[$i]]; }
$poolIdx=0; $usedCount=array_fill_keys(array_keys($targetByName),0);
$pickCustomer = function() use (&$customerPool,&$poolIdx,&$usedCount,$targetByName){
    $n=count($customerPool);
    for($k=0;$k<$n;$k++){ $idx=($poolIdx+$k)%$n; $name=$customerPool[$idx]; if(($usedCount[$name]??0) < ($targetByName[$name]??0)){ $poolIdx=($idx+1)%$n; $usedCount[$name]++; return $name; } }
    $name=array_key_first($targetByName); $usedCount[$name]=($usedCount[$name]??0)+1; return $name;
};
$customersByName = $customers->keyBy('name');

// --- delete pre-today transaction data only ---
echo "Deleting pre-today orders...\n";
$oldIds = Order::whereDate('created_at','<',$todayStr)->pluck('id');
$chunks = $oldIds->chunk(500);
DB::statement('SET FOREIGN_KEY_CHECKS=0');
foreach ($chunks as $chunk) {
    DB::table('order_status_histories')->whereIn('order_id', $chunk)->delete();
    DB::table('order_details')->whereIn('order_id', $chunk)->delete();
    DB::table('orders')->whereIn('id', $chunk)->delete();
}
DB::statement('SET FOREIGN_KEY_CHECKS=1');
echo "Deleted ".$oldIds->count()." old orders.\n";

$notes = [null,null,null,'Tanpa pewangi','Lipat rapi','Pisahkan baju putih','Ambil sore',null,'Cuci terpisah','Jangan disetrika terlalu panas',null,'Pakai parfum lembut'];
$methods = ['cash','transfer','cash','transfer','cash','transfer'];
$statusFlow = ['order_received','washing','drying','ironing','ready_for_pickup','completed'];

$created=0;
foreach ($allPlans as $dateStr => $plans) {
    $day = Carbon::parse($dateStr, $tz);
    usort($plans, function($a,$b){ return 0; }); // keep as-is
    $seq=1;
    // assign created times spread through day
    $times = [];
    for($i=0;$i<count($plans);$i++){ $times[] = $day->copy()->setTime(mt_rand(7,19), mt_rand(0,59), mt_rand(0,59)); }
    usort($times, fn($a,$b)=>$a <=> $b);
    foreach ($plans as $idx=>$plan) {
        $svc = $plan['service'];
        $weight = (int)$plan['weight'];
        $total = (float)$plan['total'];
        $custName = $pickCustomer();
        $cust = $customersByName[$custName];
        $createdAt = $times[$idx];
        $estHours = (int)($svc->duration_hours ?? 24);
        $estimated = $createdAt->copy()->addHours($estHours);

        $confirmedAt = $createdAt->copy()->addMinutes(mt_rand(5,20));
        $lockedAt = $confirmedAt->copy()->addMinutes(mt_rand(2,15));
        $endOfDay = $day->copy()->endOfDay();
        $now = Carbon::now($tz);
        if ($endOfDay->gt($now)) $endOfDay = $now->copy();
        $verifiedAt = $createdAt->copy()->addMinutes(mt_rand(45, 300));
        if ($verifiedAt->gt($endOfDay)) $verifiedAt = $endOfDay->copy()->subMinutes(mt_rand(1,20));
        if ($verifiedAt->lte($createdAt)) $verifiedAt = $createdAt->copy()->addMinutes(20);
        $paidAt = $verifiedAt->copy()->subMinutes(mt_rand(5, min(25, max(5, (int)$verifiedAt->diffInMinutes($createdAt)))));
        if ($paidAt->lt($createdAt)) $paidAt = $createdAt->copy()->addMinutes(5);
        if ($paidAt->gt($verifiedAt)) $paidAt = $verifiedAt->copy()->subMinutes(1);
        $method = $methods[mt_rand(0,count($methods)-1)];
        $note = $notes[mt_rand(0,count($notes)-1)];
        $orderNumber = sprintf('U-%s-%04d', $day->format('Ymd'), $seq++);

        $orderId = DB::table('orders')->insertGetId([
            'order_number'=>$orderNumber,
            'user_id'=>$cust->id,
            'service_id'=>$svc->id,
            'weight_kg'=>$weight,
            'weight_locked_at'=>$lockedAt,
            'weight_locked_by'=>$admin->id,
            'notes'=>$note,
            'status'=>'completed',
            'confirmed_at'=>$confirmedAt,
            'confirmed_by'=>$admin->id,
            'estimated_completion_at'=>$estimated,
            'total_price'=>$total,
            'payment_method'=>$method,
            'payment_channel'=>null,
            'payment_status'=>'verified',
            'paid_at'=>$paidAt,
            'verified_at'=>$verifiedAt,
            'verified_by'=>$admin->id,
            'created_at'=>$createdAt,
            'updated_at'=>$verifiedAt,
        ]);

        DB::table('order_details')->insert([
            'order_id'=>$orderId,
            'item_name'=>$svc->name,
            'quantity'=>1,
            'weight_kg'=>(float)$weight,
            'price_per_kg'=>$svc->price_per_kg,
            'subtotal'=>$total,
            'created_at'=>$createdAt,
            'updated_at'=>$createdAt,
        ]);

        $baseTs = $createdAt->copy();
        $stepMinutes = max(25, (int) round(($estHours * 60) / 6));
        foreach ($statusFlow as $i=>$st) {
            $ts = $baseTs->copy()->addMinutes($i === 0 ? 0 : $stepMinutes * $i);
            if ($st === 'ready_for_pickup') { $ts = $paidAt->copy()->subMinutes(10); if ($ts->lte($baseTs)) $ts = $baseTs->copy()->addMinutes($stepMinutes*$i); }
            if ($st === 'completed') $ts = $verifiedAt->copy()->addMinutes(2);
            $now2 = Carbon::now($tz);
            if ($ts->gt($now2)) $ts = $now2->copy()->subMinutes(max(1,(count($statusFlow)-$i)*2));
            if ($i>0 && $ts->lte($baseTs)) $ts = $baseTs->copy()->addMinutes(1);
            DB::table('order_status_histories')->insert([
                'order_id'=>$orderId,'status'=>$st,'changed_by_id'=>$i===0?null:$admin->id,
                'notes'=>$i===0?'Pesanan dibuat oleh pelanggan.':null,'created_at'=>$ts,
            ]);
            $baseTs = $ts;
        }
        $created++;
    }
}

echo "Created $created orders.\n";

// ===== VERIFICATION =====
echo "\n== VERIFIKASI ==\n";
$todayStr = $today->toDateString();
$totalOrdersAll = (int) DB::table('orders')->count();
echo "Total orders (all, incl today): $totalOrdersAll\n";

$revByDay = DB::select("SELECT DATE(verified_at) d, SUM(total_price) rev, COUNT(*) c FROM orders WHERE payment_status='verified' AND verified_at IS NOT NULL GROUP BY DATE(verified_at) ORDER BY d");
$revMap = []; foreach($revByDay as $r){ $revMap[$r->d] = (float)$r->rev; }
$days = array_keys($revMap); sort($days);
// only check from 2024-01-01 to today
$checkDays = []; $cur = Carbon::parse('2024-01-01',$tz); $end=Carbon::parse($todayStr,$tz);
while($cur->lte($end)){ $checkDays[]=$cur->toDateString(); $cur->addDay(); }
$below=0; $minDay=null; $minVal=INF; $vals=[];
foreach($checkDays as $d){ $v = $revMap[$d] ?? 0.0; $vals[]=$v; if($v < 150000) $below++; if($v < $minVal){ $minVal=$v; $minDay=$d; } }
sort($vals); $cnt=count($vals);
$median = $cnt%2? $vals[intval($cnt/2)] : ($vals[$cnt/2-1]+$vals[$cnt/2])/2;
$p25=$vals[intval($cnt*0.25)]; $p75=$vals[intval($cnt*0.75)]; $p90=$vals[min($cnt-1,intval($cnt*0.90))];
$over300 = count(array_filter($vals, fn($v)=>$v>300000));
$over450 = count(array_filter($vals, fn($v)=>$v>450000));
echo "Min: ".money($minVal)." ($minDay)\n";
echo "p25: ".money($p25)." median: ".money($median)." p75: ".money($p75)." p90: ".money($p90)." max: ".money(max($vals))."\n";
echo "Hari < 150rb: $below\n";
echo "Hari > 300rb: $over300 (".round($over300/$cnt*100,1)."%)\n";
echo "Hari > 450rb: $over450 (".round($over450/$cnt*100,1)."%)\n";

echo "\n5 hari terendah:\n";
$sortedDays = $checkDays; usort($sortedDays, function($a,$b) use($revMap){ return ($revMap[$a]??0) <=> ($revMap[$b]??0); });
for($i=0;$i<5 && $i<count($sortedDays);$i++){ $d=$sortedDays[$i]; echo " - $d: ".money($revMap[$d]??0)."\n"; }

echo "\nPendapatan harian 8 minggu terakhir (sampai kemarin, per hari):\n";
$start8 = Carbon::parse($todayStr,$tz)->subDays(56);
$cur = $start8->copy();
while($cur->lt(Carbon::parse($todayStr,$tz))){
    $week = [];
    for($j=0;$j<7 && $cur->lt(Carbon::parse($todayStr,$tz));$j++){
        $d=$cur->toDateString(); $v=$revMap[$d]??0; $week[] = $cur->format('D').':'.round($v/1000).'rb'; $cur->addDay();
    }
    echo implode(' | ', $week)."\n";
}

echo "\nPendapatan 13 Des 2026: ".money($revMap['2026-12-13'] ?? 0)."\n";
echo "Pendapatan hari ini ($todayStr): ".money($revMap[$todayStr] ?? 0)."\n";

// anti-zigzag check
$seqVals = [];
$cur = Carbon::parse('2024-01-01',$tz); $end=Carbon::parse($todayStr,$tz)->subDay();
while($cur->lte($end)){ $seqVals[] = $revMap[$cur->toDateString()] ?? 0; $cur->addDay(); }
$maxAlt=0; $alt=0;
for($i=2;$i<count($seqVals);$i++){
    $s1 = $seqVals[$i-1]-$seqVals[$i-2]; $s2=$seqVals[$i]-$seqVals[$i-1];
    $a = ($s1>0?1:($s1<0?-1:0)); $b = ($s2>0?1:($s2<0?-1:0));
    if($a!=0 && $b!=0 && $a==-$b){ $alt++; if($alt>$maxAlt) $maxAlt=$alt; } else { $alt=0; }
}
echo "Panjang rangkaian zigzag (naik-turun selang-seling) terpanjang: ".($maxAlt+1)." langkah\n";

// peak day per week (last 12 weeks)
echo "\nHari puncak per minggu (12 minggu terakhir sebelum hari ini):\n";
$cur = Carbon::parse($todayStr,$tz)->subWeeks(12)->startOfWeek(Carbon::MONDAY);
for($w=0;$w<12;$w++){
    $bestDay='-'; $bestVal=-1; $weekStart=$cur->copy();
    for($j=0;$j<7;$j++){ $d=$cur->toDateString(); $v=$revMap[$d]??0; if($v>$bestVal){ $bestVal=$v; $bestDay=$cur->format('D Y-m-d'); } $cur->addDay(); }
    echo " - minggu ".$weekStart->format('Y-m-d').": $bestDay (".money($bestVal).")\n";
}

// orders stats
$perDay = DB::select("SELECT DATE(created_at) d, COUNT(*) c FROM orders GROUP BY DATE(created_at) ORDER BY d");
$counts = array_map(fn($r)=>(int)$r->c, $perDay);
echo "\nMin/max/rata-rata pesanan per hari: ".min($counts)."/".max($counts)."/".round(array_sum($counts)/count($counts),2)."\n";
echo "Hari tanpa pesanan: 0 (dari cakupan seed)\n";

echo "Per pelanggan:\n";
$rows = DB::select("SELECT u.name, COUNT(*) c FROM orders o JOIN users u ON u.id=o.user_id GROUP BY o.user_id,u.name ORDER BY c DESC");
$valsP=[]; foreach($rows as $r){ echo " - {$r->name}: {$r->c}\n"; $valsP[]=(int)$r->c; }
echo "Semua jumlah pelanggan berbeda: ".(count($valsP)===count(array_unique($valsP))?'YA':'TIDAK')."\n";
echo "Per layanan:\n";
$rows = DB::select("SELECT s.name, COUNT(*) c FROM orders o JOIN services s ON s.id=o.service_id GROUP BY o.service_id,s.name ORDER BY c DESC");
foreach($rows as $r){ echo " - {$r->name}: {$r->c}\n"; }

$non1000 = DB::selectOne("SELECT COUNT(*) c FROM orders WHERE total_price IS NOT NULL AND MOD(total_price,1000) <> 0");
$badTotal = DB::selectOne("SELECT COUNT(*) c FROM (SELECT o.id FROM orders o LEFT JOIN order_details d ON d.order_id=o.id GROUP BY o.id,o.total_price HAVING (o.total_price IS NOT NULL AND ABS(o.total_price-COALESCE(SUM(d.subtotal),0))>0.01) OR (o.total_price IS NULL AND COALESCE(SUM(d.subtotal),0)>0.01)) t");
$badSnap = DB::selectOne("SELECT COUNT(*) c FROM order_details d JOIN orders o ON o.id=d.order_id JOIN services s ON s.id=o.service_id WHERE ABS(d.price_per_kg-s.price_per_kg)>0.01");
$dup = DB::selectOne("SELECT COUNT(*) c FROM (SELECT order_number,COUNT(*) n FROM orders GROUP BY order_number HAVING n>1) t");
$future = DB::selectOne("SELECT COUNT(*) c FROM orders WHERE DATE(created_at) > ?", [$todayStr]);
$completedNotVerified = DB::selectOne("SELECT COUNT(*) c FROM orders WHERE status='completed' AND payment_status!='verified'");
$beforeReadyPaid = DB::selectOne("SELECT COUNT(*) c FROM orders WHERE status IN ('order_received','washing','drying','ironing') AND (payment_method IS NOT NULL OR payment_status!='unpaid')");
$afterReceivedBad = DB::selectOne("SELECT COUNT(*) c FROM orders WHERE status!='order_received' AND (confirmed_at IS NULL OR weight_locked_at IS NULL)");
echo "Konsistensi:\n";
echo " - non1000_total=".$non1000->c."\n";
echo " - total!=SUM(items)=".$badTotal->c."\n";
echo " - snapshot_price!=service_price=".$badSnap->c."\n";
echo " - duplicate_codes=".$dup->c."\n";
echo " - future_orders=".$future->c."\n";
echo " - completed_not_verified=".$completedNotVerified->c."\n";
echo " - before_ready_has_payment=".$beforeReadyPaid->c."\n";
echo " - after_received_not_confirmed_or_locked=".$afterReceivedBad->c."\n";
