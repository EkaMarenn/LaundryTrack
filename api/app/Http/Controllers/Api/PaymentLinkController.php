<?php
namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Order;
use App\Models\User;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class PaymentLinkController extends Controller
{
    use ApiResponse;

    public function exchange(Request $request, string $token): JsonResponse
    {
        // rate limit basic: throttle via middleware is better, but keep simple
        $hash = hash('sha256', $token);
        $order = Order::where('payment_token_hash', $hash)->first();
        if (!$order) {
            return $this->error('Link pembayaran tidak valid.', 404);
        }
        if ($order->payment_token_expires_at && $order->payment_token_expires_at->isPast()) {
            return $this->error('Link pembayaran sudah kedaluwarsa. Silakan login manual.', 410);
        }
        if (!in_array($order->status, ['ready_for_pickup','completed'], true)) {
            return $this->error('Pesanan belum siap diambil.', 409);
        }
        $user = User::find($order->user_id);
        if (!$user) {
            return $this->error('Akun tidak ditemukan.', 404);
        }
        // create a limited-use auth token (session for this payment)
        $plain = $user->createToken('payment-link', ['payment:only'])->plainTextToken;
        return $this->success([
            'token' => $plain,
            'order_id' => $order->id,
            'user' => ['id'=>$user->id,'name'=>$user->name,'email'=>$user->email,'role'=>$user->role],
        ], 'Link valid.');
    }
}
