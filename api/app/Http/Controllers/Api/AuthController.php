<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\Auth\LoginRequest;
use App\Http\Requests\Auth\RegisterRequest;
use App\Http\Requests\Auth\UpdateProfileRequest;
use App\Http\Resources\UserResource;
use App\Models\User;
use App\Traits\ApiResponse;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;

class AuthController extends Controller
{
    use ApiResponse;

    public function register(RegisterRequest $request): JsonResponse
    {
        $user = User::create([
            'name' => $request->validated('name'),
            'email' => $request->validated('email'),
            'password' => $request->validated('password'),
            'phone' => $request->validated('phone'),
            'address' => $request->validated('address'),
            'role' => 'customer',
        ]);

        $token = $user->createToken('mobile')->plainTextToken;

        return $this->success([
            'user' => new UserResource($user),
            'token' => $token,
        ], 'Registrasi berhasil. Selamat datang di Umbahno!', 201);
    }

    public function login(LoginRequest $request): JsonResponse
    {
        $user = User::where('email', $request->validated('email'))->first();

        if (!$user || !Hash::check($request->validated('password'), $user->password)) {
            return $this->error('Email atau password salah.', 401);
        }

        // Transparently upgrade legacy bcrypt cost (e.g. 12 -> 10) on successful login.
        if (Hash::needsRehash($user->password)) {
            $user->forceFill(['password' => Hash::make($request->validated('password'))])->save();
        }

        // Revoke previous tokens so one active device session is kept.
        $user->tokens()->delete();
        $token = $user->createToken('mobile')->plainTextToken;

        return $this->success([
            'user' => new UserResource($user),
            'token' => $token,
        ], 'Login berhasil.');
    }

    public function me(Request $request): JsonResponse
    {
        return $this->success(new UserResource($request->user()));
    }

    public function updateProfile(UpdateProfileRequest $request): JsonResponse
    {
        /** @var User $user */
        $user = $request->user();
        $data = $request->safe()->except(['current_password', 'new_password']);

        if ($request->filled('new_password')) {
            if (!$request->filled('current_password')
                || !Hash::check($request->input('current_password'), $user->password)) {
                return $this->error('Password saat ini tidak cocok.', 422, [
                    'current_password' => ['Password saat ini tidak cocok.'],
                ]);
            }
        }

        $user->update($data);

        if ($request->filled('new_password')) {
            $user->update(['password' => $request->validated('new_password')]);
        }

        return $this->success(new UserResource($user->fresh()), 'Profil berhasil diperbarui.');
    }

    public function logout(Request $request): JsonResponse
    {
        $request->user()->currentAccessToken()?->delete();

        return $this->success(null, 'Logout berhasil.');
    }
}