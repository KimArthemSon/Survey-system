<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AuditLog;
use App\Models\LoginAttempt;
use App\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\ValidationException;
use Carbon\Carbon;

class AuthController extends Controller
{
    /**
     * Register a new user
     */
    public function register(Request $request)
    {
        // Validate incoming data
        $request->validate([
            'name' => 'required|string|max:150',
            'email' => 'required|email|unique:users,email',
            'password' => 'required|string|min:6|confirmed',
        ]);

        // Create the user
        $user = User::create([
            'name' => $request->name,
            'email' => $request->email,
            'password' => Hash::make($request->password),
            'role' => 'field_officer',
            'status' => 'pending',
        ]);

        // Log the registration action
        AuditLog::create([
            'user_id' => $user->id,
            'action' => 'user_registered',
            'subject_type' => 'User',
            'subject_id' => $user->id,
            'created_at' => Carbon::now(),
        ]);

        // Uniform Success Response
        return response()->json([
            'success' => true,
            'message' => 'User registered successfully. Awaiting admin approval.',
            'data' => [
                'user' => $user
            ]
        ], 201);
    }

    /**
     * Login user and create token
     */
    public function login(Request $request)
    {
        // Validate incoming data
        $request->validate([
            'email' => 'required|email',
            'password' => 'required',
        ]);

        $user = User::where('email', $request->email)->first();

        // Check if user exists and password matches
        if (!$user || !Hash::check($request->password, $user->password)) {
            // Log failed attempt
            LoginAttempt::create([
                'email' => $request->email,
                'ip_address' => $request->ip(),
                'successful' => false,
                'attempted_at' => Carbon::now(),
            ]);
            
            // Throw ValidationException (Global handler will catch this and format it uniformly)
            throw ValidationException::withMessages([
                'email' => ['The provided credentials are incorrect.'],
            ]);
        }

        // Check if user is approved
        if ($user->status !== 'approved') {
            // Log failed attempt (due to status)
            LoginAttempt::create([
                'email' => $request->email,
                'ip_address' => $request->ip(),
                'successful' => false,
                'attempted_at' => Carbon::now(),
            ]);

            // Uniform Error Response for Account Status
            return response()->json([
                'success' => false,
                'message' => 'Your account is ' . $user->status . '. Please contact admin.',
            ], 403);
        }

        // Log successful attempt
        LoginAttempt::create([
            'email' => $request->email,
            'ip_address' => $request->ip(),
            'successful' => true,
            'attempted_at' => Carbon::now(),
        ]);

        // Create Sanctum Token
        $token = $user->createToken('flutter-app', ['*'], now()->addDays(30))->plainTextToken;

        // Uniform Success Response
        return response()->json([
            'success' => true,
            'message' => 'Login successful.',
            'data' => [
                'user' => $user,
                'token' => $token,
            ]
        ]);
    }

    /**
     * Logout user (revoke token)
     */
    public function logout(Request $request)
    {
        // Revoke the current token
        $request->user()->currentAccessToken()->delete();

        // Uniform Success Response
        return response()->json([
            'success' => true,
            'message' => 'Logged out successfully.',
        ]);
    }
}