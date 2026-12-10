<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up()
{
    Schema::create('password_resets', function (Blueprint $table) {
        $table->id();
        $table->unsignedBigInteger('user_id');
        $table->char('token_hash', 64)->unique();
        $table->dateTime('expires_at');
        $table->dateTime('used_at')->nullable();
        $table->timestamp('created_at')->nullable();
        
        $table->foreign('user_id')->references('id')->on('users')->onDelete('cascade');
    });
}

public function down()
{
    Schema::dropIfExists('password_resets');
}
};
