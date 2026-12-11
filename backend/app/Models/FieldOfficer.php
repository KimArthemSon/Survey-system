<?php

namespace App\Models;

use Carbon\CarbonInterface;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\HasApiTokens;

class FieldOfficer extends Authenticatable
{
    use HasApiTokens;

    // No 0, O, 1, I or L, so the token is easy to type on a phone
    private const ALPHABET = '23456789ABCDEFGHJKMNPQRSTUVWXYZ';

    protected $fillable = ['client_id', 'name', 'max_devices', 'token_expires_at', 'status', 'last_login_at'];

    protected $hidden = ['token_hash'];

    protected $attributes = ['status' => 'active', 'max_devices' => 1];

    protected $casts = [
        'token_generated_at' => 'datetime',
        'token_expires_at'   => 'datetime',
        'last_login_at'      => 'datetime',
        'max_devices'        => 'integer',
    ];

    public function client()
    {
        return $this->belongsTo(Client::class);
    }

    public function devices()
    {
        return $this->hasMany(FieldOfficerDevice::class);
    }

    public function activeDevices()
    {
        return $this->devices()->whereNull('released_at');
    }

    public static function hashAccessToken(string $plain): string
    {
        $normalized = strtoupper(preg_replace('/[^A-Za-z0-9]/', '', $plain));

        return hash('sha256', $normalized);
    }

    /**
     * Create or replace the access token and save the officer.
     * Ends all sessions and frees all device slots.
     * Returns the plain token, which is never stored.
     */
    public function issueAccessToken(?CarbonInterface $expiresAt): string
    {
        $raw = '';
        for ($i = 0; $i < 16; $i++) {
            $raw .= self::ALPHABET[random_int(0, strlen(self::ALPHABET) - 1)];
        }

        DB::transaction(function () use ($raw, $expiresAt) {
            $this->forceFill([
                'token_hash'         => self::hashAccessToken($raw),
                'token_last4'        => substr($raw, -4),
                'token_generated_at' => now(),
                'token_expires_at'   => $expiresAt,
                // A deactivated officer stays deactivated
                'status'             => $this->status === 'deactivated' ? 'deactivated' : 'active',
            ])->save();

            $this->tokens()->delete();
            $this->activeDevices()->update(['released_at' => now()]);
        });

        return implode('-', str_split($raw, 4));
    }

    /** Terminate now (revoked) or deactivate. Ends all sessions. */
    public function endAccess(string $status = 'revoked'): void
    {
        DB::transaction(function () use ($status) {
            $this->update(['status' => $status]);
            $this->tokens()->delete();
        });
    }

    public function isExpired(): bool
    {
        return $this->token_expires_at !== null && $this->token_expires_at->isPast();
    }

    /** Error code if the officer may not use the app, otherwise null. */
    public function blockReason(): ?string
    {
        return match (true) {
            $this->client?->status !== 'active' => 'CLIENT_INACTIVE',
            $this->status === 'deactivated'     => 'OFFICER_DEACTIVATED',
            $this->status === 'revoked'         => 'TOKEN_REVOKED',
            $this->isExpired()                  => 'TOKEN_EXPIRED',
            default                             => null,
        };
    }

    public function surveys()
{
    return $this->belongsToMany(Survey::class, 'survey_assignments')->withTimestamps();
}
}