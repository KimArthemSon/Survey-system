<?php

use Illuminate\Foundation\Application;
use Illuminate\Foundation\Configuration\Exceptions;
use Illuminate\Foundation\Configuration\Middleware;
use Illuminate\Validation\ValidationException;
use Illuminate\Auth\AuthenticationException;
use Symfony\Component\HttpKernel\Exception\MethodNotAllowedHttpException;
use Symfony\Component\HttpKernel\Exception\NotFoundHttpException;

return Application::configure(basePath: dirname(__DIR__))
    ->withRouting(
        web: __DIR__.'/../routes/web.php',
        api: __DIR__.'/../routes/api.php',
        commands: __DIR__.'/../routes/console.php',
    )
    ->withMiddleware(function (Middleware $middleware) {
       $middleware->alias([
        'admin' => \App\Http\Middleware\EnsureUserIsAdmin::class,
        'client' => \App\Http\Middleware\EnsureClient::class,
        'field_officer' => \App\Http\Middleware\EnsureFieldOfficer::class,
        'web.user' => \App\Http\Middleware\EnsureWebUser::class,
    ]);
    })
    ->withExceptions(function (Exceptions $exceptions) {
        
        // This intercepts ALL errors for API routes
        $exceptions->renderable(function (Throwable $e, $request) {
            
            // Only apply this to API routes
            if ($request->is('api/*')) {
                
                // 1. Validation Errors (e.g., missing email, wrong password format)
                if ($e instanceof ValidationException) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Validation failed.',
                        'errors' => $e->errors(), // Contains specific field errors
                    ], 422);
                }

                // 2. Authentication Errors (e.g., invalid Sanctum token)
                if ($e instanceof AuthenticationException) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Unauthenticated. Please login again.',
                    ], 401);
                }

                // 3. Not Found Errors (e.g., wrong URL)
                if ($e instanceof NotFoundHttpException) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Endpoint not found.',
                    ], 404);
                }

                // 4. Wrong HTTP method for an existing route
                if ($e instanceof MethodNotAllowedHttpException) {
                    return response()->json([
                        'success' => false,
                        'message' => 'Method not allowed for this endpoint.',
                    ], 405, $e->getHeaders());
                }

                // 5. Generic Server Errors (500)
                return response()->json([
                    'success' => false,
                    'message' => $e->getMessage() ?: 'Internal server error.',
                ], 500);
            }
        });

    })->create();