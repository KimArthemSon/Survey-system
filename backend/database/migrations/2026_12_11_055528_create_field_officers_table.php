<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('field_officers', function (Blueprint $table) {
            $table->id();
            $table->foreignId('client_id')->constrained('clients');
            $table->string('name', 150);
            $table->char('token_hash', 64)->unique();
            $table->char('token_last4', 4);
            $table->timestamp('token_generated_at')->nullable();
            $table->timestamp('token_expires_at')->nullable(); // null = never expires
            $table->unsignedTinyInteger('max_devices')->default(1);
            $table->enum('status', ['active', 'revoked', 'deactivated'])->default('active');
            $table->timestamp('last_login_at')->nullable();
            $table->timestamps();

            $table->index(['client_id', 'status']);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('field_officers');
    }
};