<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('surveys', function (Blueprint $table) {
            $table->id();
            $table->foreignId('client_id')->constrained('clients');
            $table->foreignId('created_by')->constrained('users');
            $table->foreignId('duplicated_from')->nullable()->constrained('surveys')->nullOnDelete();
            $table->string('title', 200);
            $table->text('description')->nullable();
            $table->string('tag', 100)->nullable();
            $table->unsignedInteger('target_responses')->nullable();
            $table->enum('collection_mode', ['online', 'field_officer', 'both'])->default('online');
            $table->boolean('officers_can_share_link')->default(false);
            $table->enum('status', ['draft', 'published', 'closed'])->default('draft');
            $table->char('public_token', 36)->nullable()->unique();
            $table->timestamps();

            $table->index(['client_id', 'status']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('surveys');
    }
};