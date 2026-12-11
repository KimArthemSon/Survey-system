<?php

namespace App\Http\Controllers\Api\Client;

use App\Exceptions\FieldOfficerNotFoundException;
use App\Http\Controllers\Controller;
use App\Models\AuditLog;
use App\Models\FieldOfficer;
use Carbon\Carbon;
use Illuminate\Http\Request;

class FieldOfficerController extends Controller
{
    private const DEFAULT_EXPIRY_DAYS = 30;

    /** List field officers (?search= &status=) */
    public function index(Request $request)
    {
        $request->validate([
            'search' => 'nullable|string|max:150',
            'status' => 'nullable|in:active,revoked,deactivated',
        ]);

        $officers = $request->user()->client->fieldOfficers()
            ->withCount('activeDevices')
            ->when($request->search, fn ($q, $s) => $q->where('name', 'like', "%{$s}%"))
            ->when($request->status, fn ($q, $s) => $q->where('status', $s))
            ->latest()
            ->paginate(20);

        return response()->json(['success' => true, 'data' => $officers]);
    }

    /** Add a field officer and create the token (shown once) */
    public function store(Request $request)
    {
        $data = $request->validate([
            'name'             => 'required|string|max:150',
            'max_devices'      => 'sometimes|integer|min:1|max:10',
            'token_expires_at' => 'nullable|date|after:now', // send null for no expiry
        ]);

        $officer = $request->user()->client->fieldOfficers()->make([
            'name'        => $data['name'],
            'max_devices' => $data['max_devices'] ?? 1,
        ]);

        $token = $officer->issueAccessToken($this->expiry($request));
        $this->audit($request, $officer, 'field_officer_created');

        return response()->json([
            'success' => true,
            'message' => 'Field officer created. Copy the token now, it will not be shown again.',
            'data'    => ['field_officer' => $officer, 'access_token' => $token],
        ], 201);
    }

    /** Field officer details */
    public function show(Request $request, int $id)
    {
        $officer = $this->find($request, $id)->loadCount('activeDevices');

        return response()->json(['success' => true, 'data' => $officer]);
    }

    /** Edit name, device limit or expiry */
    public function update(Request $request, int $id)
    {
        $officer = $this->find($request, $id);

        $data = $request->validate([
            'name'             => 'sometimes|required|string|max:150',
            'max_devices'      => 'sometimes|required|integer|min:1|max:10',
            'token_expires_at' => 'sometimes|nullable|date|after:now',
        ]);

        if ($request->exists('token_expires_at')) {
            $data['token_expires_at'] = $this->expiry($request);
        }

        $officer->update($data);
        $this->audit($request, $officer, 'field_officer_updated', $data);

        return response()->json(['success' => true, 'data' => $officer]);
    }

    /** Create a new token. The old token and all sessions stop working. */
    public function regenerateToken(Request $request, int $id)
    {
        $officer = $this->find($request, $id);
        $request->validate(['token_expires_at' => 'nullable|date|after:now']);

        if ($officer->status === 'deactivated') {
            return $this->conflict('Activate the officer first.');
        }

        $token = $officer->issueAccessToken($this->expiry($request));
        $this->audit($request, $officer, 'field_officer_token_created');

        return response()->json([
            'success' => true,
            'message' => 'New token created. Copy it now, it will not be shown again.',
            'data'    => ['field_officer' => $officer, 'access_token' => $token],
        ]);
    }

    /** Terminate access now */
    public function revoke(Request $request, int $id)
    {
        $officer = $this->find($request, $id);
        $data = $request->validate(['reason' => 'required|string|max:255']);

        if ($officer->status !== 'active') {
            return $this->conflict('Only an active officer can be revoked.');
        }

        $officer->endAccess('revoked');
        $this->audit($request, $officer, 'field_officer_revoked', $data);

        return response()->json(['success' => true, 'message' => 'Access terminated.']);
    }

    /** Deactivate the officer */
    public function deactivate(Request $request, int $id)
    {
        $officer = $this->find($request, $id);
        $officer->endAccess('deactivated');
        $this->audit($request, $officer, 'field_officer_deactivated');

        return response()->json(['success' => true, 'message' => 'Field officer deactivated.']);
    }

    /** Re-enable a deactivated officer. A new token is still needed. */
    public function activate(Request $request, int $id)
    {
        $officer = $this->find($request, $id);

        if ($officer->status !== 'deactivated') {
            return $this->conflict('Officer is not deactivated.');
        }

        $officer->update(['status' => 'revoked']);
        $this->audit($request, $officer, 'field_officer_activated');

        return response()->json(['success' => true, 'message' => 'Officer enabled. Create a new token.']);
    }

    /** History of actions on this officer */
    public function activity(Request $request, int $id)
    {
        $officer = $this->find($request, $id);

        $logs = AuditLog::where('subject_type', 'FieldOfficer')
            ->where('subject_id', $officer->id)
            ->orderByDesc('id')
            ->paginate(20);

        return response()->json(['success' => true, 'data' => $logs]);
    }

    /** Only officers of the logged-in client; others return 404 */
    private function find(Request $request, int $id): FieldOfficer
    {
        $officer = $request->user()->client->fieldOfficers()->find($id);

        if (!$officer) {
            throw new FieldOfficerNotFoundException();
        }

        return $officer;
    }

    private function expiry(Request $request): ?Carbon
    {
        if (!$request->exists('token_expires_at')) {
            return now()->addDays(self::DEFAULT_EXPIRY_DAYS);
        }

        $value = $request->input('token_expires_at');

        return $value ? Carbon::parse($value)->setTimezone(config('app.timezone')) : null;
    }

    private function conflict(string $message)
    {
        return response()->json(['success' => false, 'message' => $message], 409);
    }

    private function audit(Request $request, FieldOfficer $officer, string $action, ?array $details = null): void
    {
        AuditLog::query()->insert([
            'user_id'      => $request->user()->id,
            'action'       => $action,
            'subject_type' => 'FieldOfficer',
            'subject_id'   => $officer->id,
            'details'      => $details ? json_encode($details) : null,
            'created_at'   => now(),
        ]);
    }
}