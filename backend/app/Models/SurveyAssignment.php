<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class SurveyAssignment extends Model
{
    protected $fillable = ['survey_id', 'field_officer_id'];
}