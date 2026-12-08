<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;

class AuditLog extends Model
{
    protected $table = 'audit_logs';
    public $timestamps = false; // Your schema only uses 'created_at'

    protected $fillable = [
        'user_id',
        'action',
        'subject_type',
        'subject_id',
        'details',
        'created_at',
    ];

    protected $casts = [
        'details' => 'array', // Automatically converts JSON to PHP array and vice versa
        'created_at' => 'datetime',
    ];
}