<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\AuditLog;
use App\Models\User;
use Carbon\Carbon;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class AdminUserController extends Controller
{
    /**
     * Guard: only admins may use this controller.
     */
    private function ensureAdmin(Request $request)
    {
        if (!$request->user() || $request->user()->role !== 'admin') {
            abort(403, 'Unauthorized. Admin access required.');
        }
    }

    /**
     * GET /api/admin/admins  -> list all admin accounts
     */
    public function index(Request $request)
    {
        $this->ensureAdmin($request);

        $admins = User::where('role', 'admin')
            ->select('id', 'email', 'status', 'profile_img', 'created_at', 'updated_at')
            ->latest()
            ->paginate(15);

        return response()->json([
            'success' => true,
            'data'    => $admins,
        ]);
    }

    /**
     * POST /api/admin/admins  -> create a new admin account
     */
    public function store(Request $request)
    {
        $this->ensureAdmin($request);

        $data = $request->validate([
            'email'       => 'required|email|max:190|unique:users,email',
            'password'    => 'required|string|min:6|confirmed',
            'status'      => 'nullable|in:active,deactivated',
            'profile_img' => 'nullable|image|mimes:jpeg,png,jpg,gif|max:2048',
        ]);

        // Optional profile image
        $profileUrl = null;
        if ($request->hasFile('profile_img')) {
            $profileUrl = asset('storage/' . $request->file('profile_img')->store('user_profiles', 'public'));
        }

        $admin = User::create([
            'client_id'         => null,              // Admins are not tied to a client
            'email'             => $data['email'],
            'password'          => $data['password'], // Auto-hashed by $casts in Model
            'role'              => 'admin',
            'status'            => $data['status'] ?? 'active',
            'profile_img'       => $profileUrl,
            'email_verified_at' => Carbon::now(),     // Admin accounts are pre-verified
        ]);

        AuditLog::create([
            'user_id'      => $request->user()->id,
            'action'       => 'admin.created',
            'subject_type' => 'User',
            'subject_id'   => $admin->id,
            'details'      => ['created_email' => $admin->email],
            'created_at'   => Carbon::now(),
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Admin account created successfully.',
            'data'    => $admin->only('id', 'email', 'role', 'status', 'profile_img'),
        ], 201);
    }

    /**
     * GET /api/admin/admins/{id}  -> view one admin
     */
    public function show(Request $request, $id)
    {
        $this->ensureAdmin($request);

        $admin = User::where('role', 'admin')
            ->select('id', 'email', 'status', 'profile_img', 'created_at', 'updated_at')
            ->findOrFail($id);

        return response()->json([
            'success' => true,
            'data'    => $admin,
        ]);
    }

    /**
     * PUT /api/admin/admins/{id}  -> update an admin
     */
    public function update(Request $request, $id)
    {
        $this->ensureAdmin($request);

        $admin = User::where('role', 'admin')->findOrFail($id);

        $data = $request->validate([
            'email'       => ['sometimes', 'required', 'email', 'max:190', Rule::unique('users', 'email')->ignore($admin->id)],
            'password'    => 'nullable|string|min:6|confirmed',
            'status'      => 'sometimes|in:active,deactivated',
            'profile_img' => 'nullable|image|mimes:jpeg,png,jpg,gif|max:2048',
        ]);

        // Replace profile image only if a new file was uploaded
        if ($request->hasFile('profile_img')) {
            $data['profile_img'] = asset('storage/' . $request->file('profile_img')->store('user_profiles', 'public'));
        } else {
            unset($data['profile_img']);
        }

        // Password is optional on update; only set when provided
        if (empty($data['password'])) {
            unset($data['password']);
        }

        $admin->update($data);

        AuditLog::create([
            'user_id'      => $request->user()->id,
            'action'       => 'admin.updated',
            'subject_type' => 'User',
            'subject_id'   => $admin->id,
            'details'      => ['fields' => array_keys($data)],
            'created_at'   => Carbon::now(),
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Admin account updated successfully.',
            'data'    => $admin->only('id', 'email', 'role', 'status', 'profile_img'),
        ]);
    }

    /**
     * DELETE /api/admin/admins/{id}  -> delete an admin
     */
    public function destroy(Request $request, $id)
    {
        $this->ensureAdmin($request);

        $admin = User::where('role', 'admin')->findOrFail($id);

        // Guard 1: an admin cannot delete their own account
        if ($admin->id === $request->user()->id) {
            return response()->json([
                'success' => false,
                'message' => 'You cannot delete your own admin account.',
            ], 400);
        }

        // Guard 2: never allow the system to be left with zero admins
        if (User::where('role', 'admin')->count() <= 1) {
            return response()->json([
                'success' => false,
                'message' => 'Cannot delete the last remaining admin account.',
            ], 400);
        }

        $admin->delete(); 

        AuditLog::create([
            'user_id'      => $request->user()->id,
            'action'       => 'admin.deleted',
            'subject_type' => 'User',
            'subject_id'   => $admin->id,
            'details'      => ['deleted_email' => $admin->email],
            'created_at'   => Carbon::now(),
        ]);

        return response()->json([
            'success' => true,
            'message' => 'Admin account deleted successfully.',
        ]);
    }
}