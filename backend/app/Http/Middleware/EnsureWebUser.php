<?php

namespace App\Http\Middleware;

use App\Models\User;
use Closure;
use Illuminate\Http\Request;

class EnsureWebUser
{
    public function handle(Request $request, Closure $next)
    {
        if (!$request->user() instanceof User) {
            return response()->json(['success' => false, 'message' => 'Not allowed.'], 403);
        }

        return $next($request);
    }
}