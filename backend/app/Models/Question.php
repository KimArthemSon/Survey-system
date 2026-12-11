<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class Question extends Model
{
    public const TYPES = ['radio', 'dropdown', 'yes_no', 'checkbox', 'rating', 'likert', 'nps', 'number', 'text', 'date'];

    // These types need a choice list
    public const CHOICE_TYPES = ['radio', 'dropdown', 'checkbox'];

    protected $fillable = [
        'survey_version_id', 'source_question_id', 'position', 'type',
        'label', 'required', 'choice_list_id', 'settings',
    ];

    protected $casts = ['required' => 'boolean', 'settings' => 'array'];

    public function version()
    {
        return $this->belongsTo(SurveyVersion::class, 'survey_version_id');
    }

    public function choiceList()
    {
        return $this->belongsTo(ChoiceList::class);
    }

    public function sourceQuestion()
    {
        return $this->belongsTo(self::class, 'source_question_id');
    }
}