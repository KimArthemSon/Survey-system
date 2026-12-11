<?php

use Illuminate\Support\Facades\Route;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\ClientApprovalController;
use App\Http\Controllers\Api\AdminClientController;
use App\Http\Controllers\Api\AdminUserController;
use App\Http\Controllers\Api\Client\FieldOfficerController;
use App\Http\Controllers\Api\Officer\OfficerAuthController;
use App\Http\Controllers\Api\Client\SurveyController;
use App\Http\Controllers\Api\Client\ChoiceListController;

/*
|--------------------------------------------------------------------------
| Public Routes (No token required)
|--------------------------------------------------------------------------
*/
// Registration Flow (Verify First, Register Second)
Route::post('/send-otp', [AuthController::class, 'sendOtp'])->middleware('throttle:5,1');
Route::post('/verify-otp', [AuthController::class, 'verifyOtp'])->middleware('throttle:5,1');
Route::post('/register', [AuthController::class, 'register']);

// Password Recovery
Route::post('/forgot-password', [AuthController::class, 'forgotPassword'])->middleware('throttle:5,1');
Route::post('/reset-password', [AuthController::class, 'resetPassword'])->middleware('throttle:5,1');

// Login
Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:10,1');

// Field officer login (rate limited inside the controller)
Route::post('/officer/login', [OfficerAuthController::class, 'login']);

/*
|--------------------------------------------------------------------------
| Protected Routes (Admin and client accounts)
|--------------------------------------------------------------------------
*/
Route::middleware(['auth:sanctum', 'web.user'])->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);
    Route::get('/me', [AuthController::class, 'me']);
});

/*
|--------------------------------------------------------------------------
| Client Only Routes
|--------------------------------------------------------------------------
*/
Route::middleware(['auth:sanctum', 'client'])
    ->prefix('client/field-officers')
    ->controller(FieldOfficerController::class)
    ->group(function () {
        Route::get('/', 'index');
        Route::post('/', 'store');
        Route::get('/{id}', 'show')->whereNumber('id');
        Route::patch('/{id}', 'update')->whereNumber('id');
        Route::post('/{id}/token', 'regenerateToken')->whereNumber('id');
        Route::post('/{id}/revoke', 'revoke')->whereNumber('id');
        Route::post('/{id}/deactivate', 'deactivate')->whereNumber('id');
        Route::post('/{id}/activate', 'activate')->whereNumber('id');
        Route::get('/{id}/activity', 'activity')->whereNumber('id');
    });

/*
|--------------------------------------------------------------------------
| Field Officer Routes (Mobile app)
|--------------------------------------------------------------------------
*/
Route::middleware(['auth:sanctum', 'field_officer'])->prefix('officer')->group(function () {
    Route::get('/me', [OfficerAuthController::class, 'me']);
    Route::post('/logout', [OfficerAuthController::class, 'logout']);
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

    // All registered clients (approvals stay in ClientApprovalController)
    Route::get('/admin/clients', [AdminClientController::class, 'index']);

    // Admin Account CRUD
    Route::get('/admin/admins', [AdminUserController::class, 'index']);
    Route::post('/admin/admins', [AdminUserController::class, 'store']);
    Route::get('/admin/admins/{id}', [AdminUserController::class, 'show']);
    Route::put('/admin/admins/{id}', [AdminUserController::class, 'update']);
    Route::delete('/admin/admins/{id}', [AdminUserController::class, 'destroy']);
});

Route::middleware(['auth:sanctum', 'client'])->prefix('client')->group(function () {
    Route::get('/surveys', [SurveyController::class, 'index']);
    Route::post('/surveys', [SurveyController::class, 'store']);
    Route::get('/surveys/{id}', [SurveyController::class, 'show'])->whereNumber('id');
    Route::patch('/surveys/{id}', [SurveyController::class, 'update'])->whereNumber('id');
    Route::delete('/surveys/{id}', [SurveyController::class, 'destroy'])->whereNumber('id');
    Route::put('/surveys/{id}/questionnaire', [SurveyController::class, 'saveQuestionnaire'])->whereNumber('id');

    Route::get('/choice-lists', [ChoiceListController::class, 'index']);
    Route::post('/choice-lists', [ChoiceListController::class, 'store']);
    Route::patch('/choice-lists/{id}', [ChoiceListController::class, 'update'])->whereNumber('id');
});

