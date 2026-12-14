<?php
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            $table->index('created_at', 'orders_created_at_idx');
            $table->index('status', 'orders_status_idx');
            $table->index('user_id', 'orders_user_id_idx');
            $table->index('payment_status', 'orders_payment_status_idx');
            $table->index('verified_at', 'orders_verified_at_idx');
            $table->index(['payment_status','verified_at'], 'orders_pay_verified_at_idx');
        });
        Schema::table('order_details', function (Blueprint $table) {
            $table->index('order_id', 'order_details_order_id_idx');
        });
        Schema::table('order_status_histories', function (Blueprint $table) {
            $table->index('order_id', 'order_status_histories_order_id_idx');
            $table->index('created_at', 'order_status_histories_created_at_idx');
        });
    }

    public function down(): void
    {
        Schema::table('order_status_histories', function (Blueprint $table) {
            $table->dropIndex('order_status_histories_order_id_idx');
            $table->dropIndex('order_status_histories_created_at_idx');
        });
        Schema::table('order_details', function (Blueprint $table) {
            $table->dropIndex('order_details_order_id_idx');
        });
        Schema::table('orders', function (Blueprint $table) {
            $table->dropIndex('orders_created_at_idx');
            $table->dropIndex('orders_status_idx');
            $table->dropIndex('orders_user_id_idx');
            $table->dropIndex('orders_payment_status_idx');
            $table->dropIndex('orders_verified_at_idx');
            $table->dropIndex('orders_pay_verified_at_idx');
        });
    }
};
