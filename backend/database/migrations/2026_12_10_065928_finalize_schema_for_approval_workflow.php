<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up()
    {
        // ---------------------------------------------------------
        // 1. Fix the 'clients' table for the approval workflow
        // ---------------------------------------------------------
        DB::statement("ALTER TABLE clients MODIFY COLUMN status ENUM('pending','active','rejected','banned','deactivated') NOT NULL DEFAULT 'pending'");

        Schema::table('clients', function (Blueprint $table) {
            if (!Schema::hasColumn('clients', 'rejection_reason')) {
                $table->text('rejection_reason')->nullable()->after('status');
            }
        });

        // ---------------------------------------------------------
        // 2. Safely add the Foreign Key to the 'users' table
        // ---------------------------------------------------------
        // Check if the foreign key already exists in the database
        $fkExists = DB::select("SELECT CONSTRAINT_NAME FROM information_schema.TABLE_CONSTRAINTS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'users' AND CONSTRAINT_NAME = 'users_client_id_foreign'");
        
        // Only add it if it doesn't exist
        if (empty($fkExists)) {
            Schema::table('users', function (Blueprint $table) {
                $table->foreign('client_id')->references('id')->on('clients')->nullOnDelete();
            });
        }
    }

    public function down()
    {
        // Safely drop the foreign key if it exists
        $fkExists = DB::select("SELECT CONSTRAINT_NAME FROM information_schema.TABLE_CONSTRAINTS WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'users' AND CONSTRAINT_NAME = 'users_client_id_foreign'");
        if (!empty($fkExists)) {
            Schema::table('users', function (Blueprint $table) {
                $table->dropForeign('users_client_id_foreign');
            });
        }

        // Reverse the clients changes
        Schema::table('clients', function (Blueprint $table) {
            if (Schema::hasColumn('clients', 'rejection_reason')) {
                $table->dropColumn('rejection_reason');
            }
        });

        DB::statement("ALTER TABLE clients MODIFY COLUMN status ENUM('active','banned','deactivated') NOT NULL DEFAULT 'active'");
    }
};