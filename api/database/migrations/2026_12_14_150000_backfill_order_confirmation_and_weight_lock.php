<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        if (!Schema::hasTable('orders')) return;
        $adminId = DB::table('users')->where('role','admin')->value('id');

        // Backfill confirmation + weight lock for advanced statuses
        $advanced = ['washing','drying','ironing','ready_for_pickup','completed'];
        $orders = DB::table('orders')->whereIn('status', $advanced)->get();
        foreach ($orders as $o) {
            $updates = [];
            $created = $o->created_at ? \Carbon\Carbon::parse($o->created_at) : now();
            if (empty($o->confirmed_at)) {
                $updates['confirmed_at'] = $created->copy()->addMinutes(10);
                $updates['confirmed_by'] = $adminId;
            }
            $weight = $o->weight_kg;
            $price = DB::table('services')->where('id', $o->service_id)->value('price_per_kg') ?? 8000;
            if ($weight === null || (float)$weight <= 0) {
                $weight = (($o->id % 8) + 1);
                $updates['weight_kg'] = $weight;
                $updates['total_price'] = round($weight * $price, 2);
            } else {
                $expected = round(((float)$weight) * $price, 2);
                if ($o->total_price === null || (float)$o->total_price != $expected) {
                    $updates['total_price'] = $expected;
                }
            }
            if (empty($o->weight_locked_at)) {
                $lockAt = $created->copy()->addMinutes(20);
                if (!empty($updates['confirmed_at'])) $lockAt = \Carbon\Carbon::parse($updates['confirmed_at'])->copy()->addMinutes(5);
                elseif (!empty($o->confirmed_at)) $lockAt = \Carbon\Carbon::parse($o->confirmed_at)->copy()->addMinutes(5);
                $updates['weight_locked_at'] = $lockAt;
                $updates['weight_locked_by'] = $adminId;
            }
            if (!empty($updates)) {
                DB::table('orders')->where('id', $o->id)->update($updates);
            }
        }

        // Fix history notes: "Pesanan dibuat" only for order_received
        DB::table('order_status_histories')
            ->where('status','!=','order_received')
            ->where('notes','like','Pesanan dibuat%')
            ->update(['notes'=>null]);

        // Ensure each order has an initial order_received history
        $missing = DB::table('orders')
            ->leftJoin('order_status_histories as osh', function($j){
                $j->on('osh.order_id','=','orders.id')->where('osh.status','=','order_received');
            })
            ->whereNull('osh.id')
            ->select('orders.id','orders.created_at')
            ->get();
        foreach($missing as $m){
            DB::table('order_status_histories')->insert([
                'order_id'=>$m->id,
                'status'=>'order_received',
                'changed_by_id'=>null,
                'notes'=>'Pesanan dibuat oleh pelanggan.',
                'created_at'=>$m->created_at ?? now(),
            ]);
        }
    }

    public function down(): void
    {
        // data backfill; no-op
    }
};