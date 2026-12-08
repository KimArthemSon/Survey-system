<?php
use Illuminate\Support\Facades\Route;
use Illuminate\Http\Request;
use App\Http\Controllers\Api\AuthController;

// Public routes (No token required)
Route::post('/register', [AuthController::class, 'register']);
// Allow 5 login attempts every 15 minutes
Route::post('/login', [AuthController::class, 'login'])->middleware('throttle:5,15');

// Protected routes (Requires Sanctum Token)
Route::middleware('auth:sanctum')->group(function () {
    Route::post('/logout', [AuthController::class, 'logout']);
    
    // Route to get the currently logged-in user's details
    Route::get('/user', function (Request $request) {
        return $request->user();
    });
});