<?php

namespace App\Http\Middleware;

use App\Models\FieldOfficer;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Str;

class EnsureFieldOfficer
{
    public function handle(Request $request, Closure $next)
    {
        $officer = $request->user();

        if (!$officer instanceof FieldOfficer) {
            return response()->json(['success' => false, 'message' => 'Field officer access only.'], 403);
        }

        if ($code = $officer->blockReason()) {
            return response()->json(['success' => false, 'code' => $code, 'message' => 'Access is no longer valid.'], 403);
        }

        $officer->activeDevices()
            ->where('device_uuid', Str::after($officer->currentAccessToken()->name, 'device:'))
            ->update(['last_seen_at' => now()]);

        return $next($request);
    }
}