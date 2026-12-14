<?php
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\DB;

return new class extends Migration {
    public function up(): void
    {
        Schema::table('orders', function (Blueprint $table) {
            if (!Schema::hasColumn('orders', 'weight_locked_at')) {
                $table->timestamp('weight_locked_at')->nullable()->after('weight_kg');
            }
            if (!Schema::hasColumn('orders', 'weight_locked_by')) {
                $table->foreignId('weight_locked_by')->nullable()->after('weight_locked_at')->constrained('users')->nullOnDelete();
            }
            if (!Schema::hasColumn('orders', 'verified_at')) {
                $table->timestamp('verified_at')->nullable()->after('paid_at');
            }
            if (!Schema::hasColumn('orders', 'verified_by')) {
                $table->foreignId('verified_by')->nullable()->after('verified_at')->constrained('users')->nullOnDelete();
            }
            if (!Schema::hasColumn('orders', 'payment_token_hash')) {
                $table->string('payment_token_hash', 64)->nullable()->after('verified_by');
            }
            if (!Schema::hasColumn('orders', 'payment_token_expires_at')) {
                $table->timestamp('payment_token_expires_at')->nullable()->after('payment_token_hash');
            }
            if (!Schema::hasColumn('orders', 'payment_token_used_at')) {
                $table->timestamp('payment_token_used_at')->nullable()->after('payment_token_expires_at');
            }
        });

        // Migrate payment_status values: 'paid' => 'verified', others stay 'unpaid'
        // Expand enum to allow new values. Use raw SQL for MySQL enum.
        try {
            DB::statement("ALTER TABLE orders MODIFY payment_status ENUM('unpaid','paid_pending','verified','paid') NOT NULL DEFAULT 'unpaid'");
        } catch (\Throwable $e) {
            // SQLite or other: ignore
        }
        DB::table('orders')->where('payment_status', 'paid')->update([
            'payment_status' => 'verified',
            'verified_at' => DB::raw('COALESCE(paid_at, updated_at, created_at)'),
        ]);
        try {
            DB::statement("ALTER TABLE orders MODIFY payment_status ENUM('unpaid','paid_pending','verified') NOT NULL DEFAULT 'unpaid'");
        } catch (\Throwable $e) {
            // ignore
        }
    }

    public function down(): void
    {
        try {
            DB::statement("ALTER TABLE orders MODIFY payment_status ENUM('unpaid','paid') NOT NULL DEFAULT 'unpaid'");
            DB::table('orders')->where('payment_status', 'verified')->update(['payment_status' => 'paid']);
        } catch (\Throwable $e) {}
        Schema::table('orders', function (Blueprint $table) {
            foreach (['payment_token_used_at','payment_token_expires_at','payment_token_hash','verified_by','verified_at','weight_locked_by','weight_locked_at'] as $col) {
                if (Schema::hasColumn('orders', $col)) {
                    if (in_array($col,['verified_by','weight_locked_by'])) $table->dropForeign([$col]);
                    $table->dropColumn($col);
                }
            }
        });
    }
};
