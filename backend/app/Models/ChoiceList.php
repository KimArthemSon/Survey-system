<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class ChoiceList extends Model
{
    protected $fillable = ['client_id', 'name', 'is_generated'];

    protected $casts = ['is_generated' => 'boolean'];

    public function client()
    {
        return $this->belongsTo(Client::class);
    }

    public function questions()
    {
        return $this->hasMany(Question::class);
    }

    public function items()
    {
        return $this->hasMany(ChoiceItem::class)->orderBy('position');
    }
}