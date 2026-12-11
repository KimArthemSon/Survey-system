<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('field_officer_devices', function (Blueprint $table) {
            $table->id();
            $table->foreignId('field_officer_id')->constrained('field_officers');
            $table->string('device_uuid', 64);
            $table->enum('platform', ['android', 'ios']);
            $table->string('model', 100)->nullable();
            $table->string('os_version', 30)->nullable();
            $table->string('app_version', 30)->nullable();
            $table->timestamp('first_seen_at')->nullable();
            $table->timestamp('last_seen_at')->nullable();
            $table->timestamp('released_at')->nullable(); // set = no longer uses a device slot

            $table->unique(['field_officer_id', 'device_uuid'], 'uq_device');
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('field_officer_devices');
    }
};