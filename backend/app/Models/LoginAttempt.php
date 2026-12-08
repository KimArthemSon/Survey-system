<?php
namespace App\Models;
use Illuminate\Database\Eloquent\Model;

class LoginAttempt extends Model
{
    protected $table = 'login_attempts';
    
    // Disable timestamps because your schema uses 'attempted_at' instead of created_at/updated_at
    public $timestamps = false; 

    protected $fillable = [
        'email',
        'ip_address',
        'successful',
        'attempted_at',
    ];

    protected $casts = [
        'successful' => 'boolean',
        'attempted_at' => 'datetime',
    ];
}