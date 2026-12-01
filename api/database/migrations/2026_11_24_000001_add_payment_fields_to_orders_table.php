<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            // Berat cucian tidak wajib saat pesanan dibuat (dilakukan admin setelah pesanan diterima).
            $table->decimal('weight_kg', 10, 2)->nullable()->default(null)->change();

            // Metode & status pembayaran (cash / transfer).
            $table->enum('payment_method', ['cash', 'transfer'])->nullable()->after('total_price');
            $table->enum('payment_status', ['unpaid', 'paid'])->default('unpaid')->after('payment_method');
            $table->dateTime('paid_at')->nullable()->after('payment_status');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            $table->dropColumn(['payment_method', 'payment_status', 'paid_at']);

            $table->decimal('weight_kg', 10, 2)->default(0)->nullable(false)->change();
        });
    }
};
