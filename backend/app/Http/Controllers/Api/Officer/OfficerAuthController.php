<?php

namespace App\Http\Controllers\Api\Officer;

use App\Http\Controllers\Controller;
use App\Models\FieldOfficer;
use App\Models\LoginAttempt;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\RateLimiter;

class OfficerAuthController extends Controller
{
    /** Log in with the access token from the client */
    public function login(Request $request)
    {
        $data = $request->validate([
            'access_token' => 'required|string|max:64',
            'device_uuid'  => 'required|string|max:64',
            'platform'     => 'required|in:android,ios',
            'model'        => 'nullable|string|max:100',
            'os_version'   => 'nullable|string|max:30',
            'app_version'  => 'nullable|string|max:30',
        ]);

        // Failed attempts allowed per 15 minutes
        $limits = [
            'officer-login:ip:' . $request->ip()          => 20,
            'officer-login:device:' . $data['device_uuid'] => 5,
        ];

        foreach ($limits as $key => $max) {
            if (RateLimiter::tooManyAttempts($key, $max)) {
                return $this->fail('TOO_MANY_ATTEMPTS', 'Too many attempts. Try again later.', 429);
            }
        }

        $hash = FieldOfficer::hashAccessToken($data['access_token']);

        $result = DB::transaction(function () use ($data, $hash) {
            // Lock the row so two phones cannot take the last slot together
            $officer = FieldOfficer::where('token_hash', $hash)->lockForUpdate()->first();

            if (!$officer) {
                return ['INVALID_TOKEN', 'Invalid token.', 401];
            }

            if ($code = $officer->blockReason()) {
                return [$code, 'You cannot log in. Contact your organization.', 403];
            }

            $device = $officer->devices()->firstOrNew(['device_uuid' => $data['device_uuid']]);
            $needsSlot = !$device->exists || $device->released_at !== null;

            if ($needsSlot && $officer->activeDevices()->count() >= $officer->max_devices) {
                return ['DEVICE_LIMIT_REACHED', 'This token is already used on another device.', 403];
            }

            $device->fill([
                'platform'      => $data['platform'],
                'model'         => $data['model'] ?? null,
                'os_version'    => $data['os_version'] ?? null,
                'app_version'   => $data['app_version'] ?? null,
                'first_seen_at' => $device->first_seen_at ?? now(),
                'last_seen_at'  => now(),
                'released_at'   => null,
            ])->save();

            $name = 'device:' . $data['device_uuid'];
            $officer->tokens()->where('name', $name)->delete();
            $officer->update(['last_login_at' => now()]);

            return [$officer, $officer->createToken($name, ['officer'])->plainTextToken];
        });

        $success = $result[0] instanceof FieldOfficer;

        LoginAttempt::create([
            'identifier'   => $hash,
            'ip_address'   => $request->ip(),
            'successful'   => $success,
            'attempted_at' => now(),
        ]);

        if (!$success) {
            foreach (array_keys($limits) as $key) {
                RateLimiter::hit($key, 900);
            }

            return $this->fail(...$result);
        }

        [$officer, $token] = $result;

        return response()->json([
            'success' => true,
            'message' => 'Login successful.',
            'data'    => ['field_officer' => $officer->load('client'), 'token' => $token],
        ]);
    }

    /** Check that access is still valid */
    public function me(Request $request)
    {
        return response()->json(['success' => true, 'data' => $request->user()->load('client')]);
    }

    /** End this session. The device keeps its slot. */
    public function logout(Request $request)
    {
        $request->user()->currentAccessToken()->delete();

        return response()->json(['success' => true, 'message' => 'Logged out successfully.']);
    }

    private function fail(string $code, string $message, int $status)
    {
        return response()->json(['success' => false, 'code' => $code, 'message' => $message], $status);
    }
}