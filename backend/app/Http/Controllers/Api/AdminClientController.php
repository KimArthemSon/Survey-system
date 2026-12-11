<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Client;
use Illuminate\Http\Request;

class AdminClientController extends Controller
{
    /**
     * GET /api/admin/clients
     *
     * Lists every registered client organization, newest first, with the
     * account that registered it and its survey / field officer counts.
     * Optional ?status=active|pending|rejected|banned filter.
     */
    public function index(Request $request)
    {
        if (!$request->user() || $request->user()->role !== 'admin') {
            abort(403, 'Unauthorized. Admin access required.');
        }

        $status = $request->query('status');

        $clients = Client::query()
            ->when(
                in_array($status, ['pending', 'active', 'rejected', 'banned', 'deactivated'], true),
                fn ($q) => $q->where('status', $status)
            )
            ->with('users:id,client_id,email,created_at')
            ->withCount(['surveys', 'fieldOfficers'])
            ->latest()
            ->get();

        return response()->json([
            'success' => true,
            'data'    => $clients,
        ]);
    }
}
