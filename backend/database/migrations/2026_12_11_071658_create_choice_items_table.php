<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::create('choice_items', function (Blueprint $table) {
            $table->id();
            $table->foreignId('choice_list_id')->constrained('choice_lists')->cascadeOnDelete();
            $table->string('label', 200);
            $table->unsignedInteger('position')->default(0);
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('choice_items');
    }
};