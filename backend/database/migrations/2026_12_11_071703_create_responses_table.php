<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('responses', function (Blueprint $table) {
            $table->id();
            $table->foreignId('survey_id')->constrained('surveys');
            $table->unsignedBigInteger('survey_version_id');
            $table->foreignId('field_officer_id')->nullable()->constrained('field_officers'); // null = online
            $table->foreignId('device_id')->nullable()->constrained('field_officer_devices');
            $table->char('client_uuid', 36)->unique(); // blocks duplicate submits
            $table->enum('status', ['completed', 'partial', 'refused'])->default('completed');
            $table->json('answers');
            $table->boolean('consent_given')->nullable();
            $table->decimal('latitude', 10, 7)->nullable();
            $table->decimal('longitude', 10, 7)->nullable();
            $table->timestamp('submitted_at')->nullable();
            $table->timestamps();

            $table->index(['survey_id', 'submitted_at']);
            $table->foreign(['survey_version_id', 'survey_id'])->references(['id', 'survey_id'])->on('survey_versions');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('responses');
    }
};