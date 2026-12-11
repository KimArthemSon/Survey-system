<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class SurveyResponse extends Model
{
    protected $table = 'responses';

    protected $fillable = [
        'survey_id', 'survey_version_id', 'field_officer_id', 'device_id', 'client_uuid',
        'status', 'answers', 'consent_given', 'latitude', 'longitude', 'submitted_at',
    ];

    protected $casts = ['answers' => 'array', 'consent_given' => 'boolean', 'submitted_at' => 'datetime'];

    public function survey()
    {
        return $this->belongsTo(Survey::class);
    }

    public function fieldOfficer()
    {
        return $this->belongsTo(FieldOfficer::class);
    }
}