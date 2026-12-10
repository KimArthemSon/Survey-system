<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up()
{
    Schema::table('users', function (Blueprint $table) {
        // Add client_id if it doesn't exist yet (from the new multi-client schema)
        if (!Schema::hasColumn('users', 'client_id')) {
            $table->unsignedBigInteger('client_id')->nullable()->after('id');
            $table->foreign('client_id')->references('id')->on('clients')->nullOnDelete();
        }
        
        $table->string('profile_img')->nullable()->after('password');
        $table->timestamp('email_verified_at')->nullable()->after('profile_img');
    });
}

public function down()
{
    Schema::table('users', function (Blueprint $table) {
        $table->dropColumn(['profile_img', 'email_verified_at']);
    });
}
};
