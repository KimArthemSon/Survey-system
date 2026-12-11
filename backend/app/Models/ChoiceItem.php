<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;

class ChoiceItem extends Model
{
    public $timestamps = false;

    protected $fillable = ['choice_list_id', 'label', 'position'];

    public function choiceList()
    {
        return $this->belongsTo(ChoiceList::class);
    }
}