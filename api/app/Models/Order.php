<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Order extends Model
{
    use HasFactory;

    public const STATUSES = [
        'order_received',
        'washing',
        'drying',
        'ironing',
        'ready_for_pickup',
        'completed',
    ];

    public const STATUS_LABELS = [
        'order_received' => 'Pesanan Diterima',
        'washing' => 'Dicuci',
        'drying' => 'Dijemur',
        'ironing' => 'Disetrika',
        'ready_for_pickup' => 'Siap Diambil',
        'completed' => 'Selesai',
    ];

    public const PAYMENT_UNPAID = 'unpaid';
    public const PAYMENT_PENDING = 'paid_pending';
    public const PAYMENT_VERIFIED = 'verified';

    protected $fillable = [
        'order_number',
        'user_id',
        'service_id',
        'weight_kg',
        'weight_locked_at',
        'weight_locked_by',
        'notes',
        'status',
        'confirmed_at',
        'confirmed_by',
        'estimated_completion_at',
        'total_price',
        'payment_method',
        'payment_channel',
        'payment_status',
        'paid_at',
        'verified_at',
        'verified_by',
        'payment_token_hash',
        'payment_token_expires_at',
        'payment_token_used_at',
    ];

    protected function casts(): array
    {
        return [
            'weight_kg' => 'float',
            'total_price' => 'float',
            'estimated_completion_at' => 'datetime',
            'paid_at' => 'datetime',
            'verified_at' => 'datetime',
            'weight_locked_at' => 'datetime',
            'payment_token_expires_at' => 'datetime',
            'payment_token_used_at' => 'datetime',
            'confirmed_at' => 'datetime',
        ];
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function service(): BelongsTo
    {
        return $this->belongsTo(Service::class);
    }

    public function details(): HasMany
    {
        return $this->hasMany(OrderDetail::class);
    }

    public function statusHistories(): HasMany
    {
        return $this->hasMany(OrderStatusHistory::class);
    }

    public function verifiedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'verified_by');
    }

    public function weightLockedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'weight_locked_by');
    }

    public function confirmedBy(): BelongsTo
    {
        return $this->belongsTo(User::class, 'confirmed_by');
    }

    public function isConfirmed(): bool
    {
        return $this->confirmed_at !== null;
    }

    public function isReadyOrBeyond(): bool
    {
        return in_array($this->status, ['ready_for_pickup','completed'], true);
    }

    /**
     * Index of the current status inside the status flow.
     */
    public function statusIndex(): int
    {
        $index = array_search($this->status, self::STATUSES, true);

        return $index === false ? 0 : $index;
    }

    public function scopeStatus(Builder $query, ?string $status): Builder
    {
        return $status ? $query->where('status', $status) : $query;
    }

    public function scopeCompleted(Builder $query): Builder
    {
        return $query->where('status', 'completed');
    }

    public function scopeActive(Builder $query): Builder
    {
        return $query->whereNot('status', 'completed');
    }
}
