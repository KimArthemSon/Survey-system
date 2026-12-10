<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AuditLog;
use App\Models\Client;
use Carbon\Carbon;
use Illuminate\Http\Request;

class ClientApprovalController extends Controller
{
    /**
     * GET /api/admin/pending-clients
     */
    public function index(Request $request)
    {
        // Defense-in-depth: ensure only admins can access this
        if ($request->user()->role !== 'admin') {
            abort(403, 'Admin access required.');
        }

        // Fetch pending clients and their associated users (excluding 'name' since we dropped it)
        $clients = Client::where('status', 'pending')
            ->with('users:id,email,created_at') 
            ->latest()
            ->get();

        return response()->json([
            'success' => true, 
            'data'    => $clients
        ]);
    }

    /**
     * POST /api/admin/clients/{id}/approve
     */
    public function approve(Request $request, $id)
    {
        if ($request->user()->role !== 'admin') {
            abort(403, 'Admin access required.');
        }

        $client = Client::findOrFail($id);
        
        if ($client->status !== 'pending') {
            return response()->json(['success' => false, 'message' => 'Client is not pending.'], 400);
        }

        // Approve the client organization
        $client->update([
            'status'           => 'active',
            'rejection_reason' => null,
        ]);

        // Approve all users linked to this client
        $client->users()->update(['status' => 'active']);

        AuditLog::create([
            'user_id'      => $request->user()->id,
            'action'       => 'client.approved',
            'subject_type' => 'Client',
            'subject_id'   => $client->id,
            'created_at'   => Carbon::now(),
        ]);

        return response()->json(['success' => true, 'message' => 'Client approved successfully.']);
    }

    /**
     * POST /api/admin/clients/{id}/reject
     */
    public function reject(Request $request, $id)
    {
        if ($request->user()->role !== 'admin') {
            abort(403, 'Admin access required.');
        }
        
        $request->validate(['reason' => 'required|string|max:500']);

        $client = Client::findOrFail($id);
        
        if ($client->status !== 'pending') {
            return response()->json(['success' => false, 'message' => 'Client is not pending.'], 400);
        }

        // Reject the client organization and save the reason
        $client->update([
            'status'           => 'rejected',
            'rejection_reason' => $request->reason,
        ]);

        // Reject all users linked to this client
        $client->users()->update(['status' => 'rejected']);

        AuditLog::create([
            'user_id'      => $request->user()->id,
            'action'       => 'client.rejected',
            'subject_type' => 'Client',
            'subject_id'   => $client->id,
            'details'      => ['reason' => $request->reason],
            'created_at'   => Carbon::now(),
        ]);

        return response()->json(['success' => true, 'message' => 'Client rejected successfully.']);
    }
}