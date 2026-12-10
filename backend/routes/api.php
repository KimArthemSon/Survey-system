<?php

use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\ClientApprovalController;
use App\Http\Controllers\Api\AdminUserController;

/*
|--------------------------------------------------------------------------
| Public Routes (No token required)
|--------------------------------------------------------------------------
*/
// Registration Flow (Verify First, Register Second)
Route::post('/send-otp', [AuthController::class, 'sendOtp']);
Route::post('/verify-otp', [AuthController::class, 'verifyOtp']);
Route::post('/register', [AuthController::class, 'register']);

// Password Recovery
Route::post('/forgot-password', [AuthController::class, 'forgotPassword']);
Route::post('/reset-password', [AuthController::class, 'resetPassword']);

// Login
Route::post('/login', [AuthController::class, 'login']);

/*
|--------------------------------------------------------------------------
| Protected Routes (Requires Sanctum Token)
|--------------------------------------------------------------------------
*/
Route::middleware('auth:sanctum')->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/me', [AuthController::class, 'me']);
});

/*
|--------------------------------------------------------------------------
| Admin Only Routes
|--------------------------------------------------------------------------
*/
Route::middleware(['auth:sanctum', 'admin'])->group(function () {
    // Client Approval Workflow
    Route::get('/admin/pending-clients', [ClientApprovalController::class, 'index']);
    Route::post('/admin/clients/{id}/approve', [ClientApprovalController::class, 'approve']);
    Route::post('/admin/clients/{id}/reject', [ClientApprovalController::class, 'reject']);

    // Admin Account CRUD
    Route::get('/admin/admins', [AdminUserController::class, 'index']);
    Route::post('/admin/admins', [AdminUserController::class, 'store']);
    Route::get('/admin/admins/{id}', [AdminUserController::class, 'show']);
    Route::put('/admin/admins/{id}', [AdminUserController::class, 'update']);
    Route::delete('/admin/admins/{id}', [AdminUserController::class, 'destroy']);
});