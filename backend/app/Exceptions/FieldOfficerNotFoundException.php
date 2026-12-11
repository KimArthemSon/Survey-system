<?php

namespace App\Exceptions;

use Exception;
use Illuminate\Http\JsonResponse;

class FieldOfficerNotFoundException extends Exception
{
    public function render(): JsonResponse
    {
        return response()->json([
            'success' => false,
            'message' => 'Field officer not found.',
        ], 404);
    }
}
