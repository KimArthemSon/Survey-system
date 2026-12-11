<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Mail\OtpMail;
use App\Models\AuditLog;
use App\Models\Client;
use App\Models\LoginAttempt;
use App\Models\OtpCode;
use App\Models\PasswordReset;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;
use Illuminate\Validation\ValidationException;

class AuthController extends Controller
{
    /**
     * Step 1: Send OTP to verify email ownership (No account created yet)
     */
    public function sendOtp(Request $request)
    {
        $request->validate(['email' => 'required|email']);

        // Prevent registering if email already exists
        if (User::where('email', $request->email)->exists()) {
            return response()->json([
                'success' => false,
                'message' => 'This email is already registered. Please login instead.',
            ], 409);
        }

        $otp = str_pad(random_int(0, 999999), 6, '0', STR_PAD_LEFT);

        // Invalidate old unused OTPs for this email
        OtpCode::where('email', $request->email)
            ->where('purpose', 'registration')
            ->whereNull('used_at')
            ->update(['used_at' => now()]);

        OtpCode::create([
            'email'      => $request->email,
            'code'       => $otp,
            'purpose'    => 'registration',
            'expires_at' => Carbon::now()->addMinutes(15),
        ]);

        Mail::to($request->email)->send(new OtpMail($otp, 'registration'));

        return response()->json([
            'success' => true,
            'message' => 'Verification code sent to your email.',
        ]);
    }

    /**
     * Step 2: Verify OTP and return a temporary Registration Token
     */
    public function verifyOtp(Request $request)
    {
        $request->validate(['email' => 'required|email', 'code' => 'required|string|size:6']);

        $otp = OtpCode::where('email', $request->email)
            ->where('purpose', 'registration')
            ->whereNull('used_at')
            ->where('expires_at', '>', Carbon::now())
            ->latest()
            ->first();

        if (!$otp || $otp->code !== $request->code) {
            return response()->json(['success' => false, 'message' => 'Invalid or expired code.'], 400);
        }

        // Mark OTP as used
        $otp->update(['used_at' => Carbon::now()]);

        // Generate a secure, temporary token valid for 15 minutes (900 seconds)
        $verificationToken = Str::random(64);
        Cache::put('verified_email_' . $request->email, $verificationToken, 900);

        return response()->json([
            'success' => true,
            'message' => 'Email verified successfully. Please complete your registration.',
            'data'    => ['verification_token' => $verificationToken],
        ]);
    }

    /**
     * Step 3: Complete Registration (Requires Verification Token)
     */
    public function register(Request $request)
    {
        $request->validate([
            'email'                => 'required|email',
            'verification_token'   => 'required|string',
            'client_name'          => 'required|string|max:150', // Company/Organization Name
            'client_address'       => 'nullable|string|max:500',
            'client_contact'       => 'nullable|string|max:20',
            'client_logo'          => 'nullable|image|mimes:jpeg,png,jpg,gif|max:2048',
            'password'             => 'required|string|min:6|confirmed',
            'profile_img'          => 'nullable|image|mimes:jpeg,png,jpg,gif|max:2048',
        ]);

        // 1. Verify the temporary token from Cache
        $cachedToken = Cache::get('verified_email_' . $request->email);

        if (!$cachedToken || !hash_equals($cachedToken, $request->verification_token)) {
            return response()->json([
                'success' => false,
                'message' => 'Email verification expired or invalid. Please verify your email again.',
            ], 400);
        }

        // 2. Handle optional image uploads
        $logoUrl = $request->hasFile('client_logo') ? asset('storage/' . $request->file('client_logo')->store('client_logos', 'public')) : null;
        $profileUrl = $request->hasFile('profile_img') ? asset('storage/' . $request->file('profile_img')->store('user_profiles', 'public')) : null;

        // 3. Create Client Organization (Status: pending)
        $client = Client::create([
            'name'           => $request->client_name,
            'address'        => $request->client_address,
            'contact_number' => $request->client_contact,
            'logo_url'       => $logoUrl,
            'status'         => 'pending',
        ]);

        // 4. Create User (Status: pending, Email Verified) - NO NAME FIELD
        $user = User::create([
            'client_id'         => $client->id,
            'email'             => $request->email,
            'password'          => $request->password,
            'role'              => 'client',
            'status'            => 'pending',
            'profile_img'       => $profileUrl,
            'email_verified_at' => Carbon::now(),
        ]);

        // 5. Clear the token from Cache so it can't be reused
        Cache::forget('verified_email_' . $request->email);

        AuditLog::create([
            'user_id'      => $user->id,
            'action'       => 'user_registered',
            'subject_type' => 'User',
            'subject_id'   => $user->id,
            'created_at'   => Carbon::now(),
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Registration successful. Your account is now awaiting admin approval.',
            'data'    => ['user_id' => $user->id, 'client_id' => $client->id],
        ], 201);
    }

    /**
     * Forgot Password: Send OTP
     */
    public function forgotPassword(Request $request)
    {
        $request->validate(['email' => 'required|email']);
        $user = User::where('email', $request->email)->first();

        if ($user) {
            $otp = str_pad(random_int(0, 999999), 6, '0', STR_PAD_LEFT);
            PasswordReset::create([
                'user_id'    => $user->id,
                'token_hash' => hash('sha256', $otp),
                'expires_at' => Carbon::now()->addMinutes(15),
                'created_at' => Carbon::now(),
            ]);
            Mail::to($request->email)->send(new OtpMail($otp, 'password_reset'));
        }

        return response()->json(['success' => true, 'message' => 'If an account exists, a reset code has been sent.']);
    }

    /**
     * Reset Password: Verify OTP and update password
     */
    public function resetPassword(Request $request)
    {
        $request->validate([
            'email'    => 'required|email',
            'code'     => 'required|string|size:6',
            'password' => 'required|string|min:6|confirmed',
        ]);

        $user = User::where('email', $request->email)->first();
        if (!$user) return response()->json(['success' => false, 'message' => 'Invalid or expired reset code.'], 400);

        $submittedHash = hash('sha256', $request->code);
        $resetRecord = PasswordReset::where('user_id', $user->id)
            ->where('token_hash', $submittedHash)
            ->whereNull('used_at')
            ->where('expires_at', '>', Carbon::now())
            ->latest('created_at')
            ->first();

        if (!$resetRecord) return response()->json(['success' => false, 'message' => 'Invalid or expired reset code.'], 400);

        $user->password = $request->password;
        $user->save();
        $resetRecord->update(['used_at' => Carbon::now()]);
        $user->tokens()->delete();

        return response()->json(['success' => true, 'message' => 'Password reset successfully.']);
    }

    /**
     * Login user and create token
     */
    public function login(Request $request)
    {
        $request->validate(['email' => 'required|email', 'password' => 'required']);
        $user = User::where('email', $request->email)->first();

        if (!$user || !Hash::check($request->password, $user->password)) {
            LoginAttempt::create([
                'identifier' => $request->email,
                'ip_address' => $request->ip(),
                'successful' => false,
                'attempted_at' => Carbon::now(),
            ]);
            throw ValidationException::withMessages(['email' => ['The provided credentials are incorrect.']]);
        }

        if ($user->status === 'pending') {
            return response()->json(['success' => false, 'message' => 'Your account is pending admin approval.'], 403);
        }

        if ($user->status === 'rejected') {
            $reason = $user->client?->rejection_reason ?? 'No reason provided.';
            return response()->json(['success' => false, 'message' => 'Account rejected. Reason: ' . $reason], 403);
        }

        if (!in_array($user->status, ['active', 'approved'], true)) {
            return response()->json(['success' => false, 'message' => 'Your account is ' . $user->status . '.'], 403);
        }

        LoginAttempt::create([
            'identifier' => $request->email,
            'ip_address' => $request->ip(),
            'successful' => true,
            'attempted_at' => Carbon::now(),
        ]);

        $token = $user->createToken('flutter-app', ['*'], now()->addDays(30))->plainTextToken;

        return response()->json([
            'success' => true,
            'message' => 'Login successful.',
            'data' => [
                'user'  => $user->load('client'), // Client name will be available here via $user->client->name
                'token' => $token,
            ]
        ]);
    }

    /**
     * Logout user
     */
    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();
        return response()->json(['success' => true, 'message' => 'Logged out successfully.']);
    }

    /**
     * GET /api/me - Verify token and return current user details
     */
    public function me(Request $request)
    {
        return response()->json([
            'success' => true,
            'data'    => $request->user()->load('client'),
        ]);
    }
}
