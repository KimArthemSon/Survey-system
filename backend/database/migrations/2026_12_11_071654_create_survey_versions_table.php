<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('survey_versions', function (Blueprint $table) {
            $table->id();
            $table->foreignId('survey_id')->constrained('surveys')->cascadeOnDelete();
            $table->unsignedInteger('version_number')->default(1);
            $table->json('settings')->nullable();
            $table->timestamp('published_at')->nullable(); // null = draft
            $table->timestamps();

            $table->unique(['survey_id', 'version_number'], 'uq_version');
            $table->unique(['id', 'survey_id'], 'uq_version_survey');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('survey_versions');
    }
};