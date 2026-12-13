<?php

use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\DashboardController;
use App\Http\Controllers\Api\OrderController;
use App\Http\Controllers\Api\ServiceController;
use App\Http\Controllers\Api\Admin\AdminCustomerController;
use App\Http\Controllers\Api\Admin\AdminDashboardController;
use App\Http\Controllers\Api\Admin\AdminOrderController;
use App\Http\Controllers\Api\Admin\AdminServiceController;
use Illuminate\Support\Facades\Route;

// Public routes
Route::prefix('v1')->group(function () {
    Route::post('/register', [AuthController::class, 'register']);
    Route::post('/login', [AuthController::class, 'login']);

    Route::get('/services', [ServiceController::class, 'index']);

    Route::middleware('auth:sanctum')->group(function () {
        // Auth
        Route::post('/logout', [AuthController::class, 'logout']);
        Route::get('/me', [AuthController::class, 'me']);
        Route::put('/profile', [AuthController::class, 'updateProfile']);

        // Customer routes
        Route::prefix('customer')->group(function () {
            Route::get('/dashboard', [DashboardController::class, 'index']);

            Route::get('/orders', [OrderController::class, 'index']);
            Route::post('/orders', [OrderController::class, 'store']);
            Route::get('/orders/summary', [OrderController::class, 'summary']);
            Route::get('/orders/{order}', [OrderController::class, 'show']);
            Route::get('/orders/{order}/tracking', [OrderController::class, 'tracking']);
            Route::put('/orders/{order}/payment-method', [OrderController::class, 'setPaymentMethod']);
        });

        // Admin routes
        Route::prefix('admin')->middleware('admin')->group(function () {
            Route::get('/dashboard', [AdminDashboardController::class, 'index']);
            Route::get('/dashboard/chart-revenue', [AdminDashboardController::class, 'chartRevenue']);
            Route::get('/dashboard/export-yearly', [AdminDashboardController::class, 'exportYearlyRevenue']);

            // Orders
            Route::get('/orders/export', [AdminOrderController::class, 'export']);
            Route::get('/orders', [AdminOrderController::class, 'index']);
            Route::post('/orders', [AdminOrderController::class, 'store']);
            Route::get('/orders/{order}', [AdminOrderController::class, 'show']);
            Route::put('/orders/{order}', [AdminOrderController::class, 'update']);
            Route::put('/orders/{order}/status', [AdminOrderController::class, 'updateStatus']);
            Route::put('/orders/{order}/weight', [AdminOrderController::class, 'inputWeight']);
            Route::put('/orders/{order}/payment-status', [AdminOrderController::class, 'updatePaymentStatus']);

            // Services
            Route::get('/services', [AdminServiceController::class, 'index']);
            Route::post('/services', [AdminServiceController::class, 'store']);
            Route::put('/services/{service}', [AdminServiceController::class, 'update']);
            Route::put('/services/{service}/toggle', [AdminServiceController::class, 'toggle']);
            Route::delete('/services/{service}', [AdminServiceController::class, 'destroy']);

            // Customers
            Route::get('/customers', [AdminCustomerController::class, 'index']);
            Route::get('/customers/{customer}', [AdminCustomerController::class, 'show']);
        });
    });
});
