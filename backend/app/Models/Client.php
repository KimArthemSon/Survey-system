<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;

class Client extends Model
{
    use HasFactory;

    protected $fillable = [
        'name',
        'status',
        'contact_number',
        'address',
        'logo_url',
        'rejection_reason', // <-- MUST BE HERE
    ];

    protected $casts = [
        'status' => 'string',
    ];

    public function fieldOfficers()
{
    return $this->hasMany(FieldOfficer::class);
}

    public function users()
    {
        return $this->hasMany(User::class);
    }

    public function surveys()
{
    return $this->hasMany(Survey::class);
}

public function choiceLists()
{
    return $this->hasMany(ChoiceList::class);
}
}