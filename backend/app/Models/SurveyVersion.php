<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class SurveyVersion extends Model
{
    protected $fillable = ['survey_id', 'version_number', 'settings', 'published_at'];

    protected $casts = ['settings' => 'array', 'published_at' => 'datetime'];

    public function survey()
    {
        return $this->belongsTo(Survey::class);
    }

    public function questions()
    {
        return $this->hasMany(Question::class)->orderBy('position');
    }

    public function isDraft(): bool
    {
        return $this->published_at === null;
    }
}