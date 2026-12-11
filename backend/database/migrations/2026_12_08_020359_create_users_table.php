<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('users', function (Blueprint $table) {
            $table->id();
            $table->string('name', 150);
            $table->string('email', 190)->unique();
            $table->string('password');
            $table->enum('role', ['admin', 'client', 'field_officer'])->default('client');
            $table->enum('status', ['pending', 'approved', 'rejected', 'deactivated'])->default('pending');
            $table->string('rejection_reason', 255)->nullable();
            $table->timestamps(); // Creates created_at and updated_at
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('users');
    }
};
