<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Survey extends Model
{
    protected $fillable = [
        'client_id', 'created_by', 'duplicated_from', 'title', 'description', 'tag',
        'target_responses', 'collection_mode', 'officers_can_share_link', 'status', 'public_token',
    ];

    protected $attributes = ['status' => 'draft', 'collection_mode' => 'online'];

    protected $casts = ['officers_can_share_link' => 'boolean', 'target_responses' => 'integer'];

    public function client()
    {
        return $this->belongsTo(Client::class);
    }

    public function creator()
    {
        return $this->belongsTo(User::class, 'created_by');
    }

    public function versions()
    {
        return $this->hasMany(SurveyVersion::class);
    }

    public function latestVersion()
    {
        return $this->hasOne(SurveyVersion::class)->ofMany('version_number', 'max');
    }

    public function publishedVersion()
    {
        return $this->hasOne(SurveyVersion::class)
            ->ofMany(['version_number' => 'max'], fn ($q) => $q->whereNotNull('published_at'));
    }

    public function fieldOfficers()
    {
        return $this->belongsToMany(FieldOfficer::class, 'survey_assignments')->withTimestamps();
    }

    public function responses()
    {
        return $this->hasMany(SurveyResponse::class);
    }
}