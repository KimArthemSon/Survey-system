<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class FieldOfficerDevice extends Model
{
    // The table uses first_seen_at and last_seen_at instead
    public $timestamps = false;

    protected $fillable = [
        'field_officer_id', 'device_uuid', 'platform', 'model', 'os_version',
        'app_version', 'first_seen_at', 'last_seen_at', 'released_at',
    ];

    protected $casts = [
        'first_seen_at' => 'datetime',
        'last_seen_at'  => 'datetime',
        'released_at'   => 'datetime',
    ];

    public function fieldOfficer()
    {
        return $this->belongsTo(FieldOfficer::class);
    }
}