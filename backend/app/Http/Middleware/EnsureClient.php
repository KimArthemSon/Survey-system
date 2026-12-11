<?php

namespace App\Http\Middleware;

use App\Models\User;
use Closure;
use Illuminate\Http\Request;

class EnsureClient
{
    public function handle(Request $request, Closure $next)
    {
        $user = $request->user();

        if (!$user instanceof User || $user->role !== 'client'
            || $user->status !== 'active' || $user->client?->status !== 'active') {
            return response()->json(['success' => false, 'message' => 'Active client account required.'], 403);
        }

        return $next($request);
    }
}