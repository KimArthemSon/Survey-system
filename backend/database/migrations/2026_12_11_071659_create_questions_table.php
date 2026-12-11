<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('questions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('survey_version_id')->constrained('survey_versions')->cascadeOnDelete();
            $table->foreignId('source_question_id')->nullable()->constrained('questions')->nullOnDelete();
            $table->unsignedInteger('position')->default(0);
            $table->enum('type', ['radio', 'dropdown', 'yes_no', 'checkbox', 'rating', 'likert', 'nps', 'number', 'text', 'date']);
            $table->string('label', 500);
            $table->boolean('required')->default(false);
            $table->foreignId('choice_list_id')->nullable()->constrained('choice_lists');
            $table->json('settings')->nullable();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('questions');
    }
};