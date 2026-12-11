<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('survey_assignments', function (Blueprint $table) {
            $table->id();
            $table->foreignId('survey_id')->constrained('surveys')->cascadeOnDelete();
            $table->foreignId('field_officer_id')->constrained('field_officers');
            $table->timestamps();

            $table->unique(['survey_id', 'field_officer_id'], 'uq_assignment');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('survey_assignments');
    }
};