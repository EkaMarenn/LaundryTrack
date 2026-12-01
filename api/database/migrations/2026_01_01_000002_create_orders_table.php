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
        Schema::create('orders', function (Blueprint $table) {
            $table->id();
            $table->string('order_number', 50)->unique();
            $table->foreignId('user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignId('service_id')->constrained('services')->restrictOnDelete();
            $table->decimal('weight_kg', 10, 2)->default(0);
            $table->text('notes')->nullable();
            $table->enum('status', [
                'order_received',
                'washing',
                'drying',
                'ironing',
                'ready_for_pickup',
                'completed',
            ])->default('order_received');
            $table->dateTime('estimated_completion_at')->nullable();
            $table->decimal('total_price', 12, 2)->nullable();
            $table->timestamps();

            $table->index('status');
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('orders');
    }
};
