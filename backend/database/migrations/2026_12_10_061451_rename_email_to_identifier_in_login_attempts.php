<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up()
{
    Schema::table('login_attempts', function (Blueprint $table) {
        if (Schema::hasColumn('login_attempts', 'email')) {
            $table->renameColumn('email', 'identifier');
        }
    });
}

public function down()
{
    Schema::table('login_attempts', function (Blueprint $table) {
        if (Schema::hasColumn('login_attempts', 'identifier')) {
            $table->renameColumn('identifier', 'email');
        }
    });
}
};
