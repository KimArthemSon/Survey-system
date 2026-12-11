<?php

namespace Tests\Feature;

use App\Models\Client;
use App\Models\User;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class FieldOfficerApiTest extends TestCase
{
    private array $log = [];

    protected function setUp(): void
    {
        parent::setUp();

        // Build the schema by hand: one app migration uses MySQL-only SQL,
        // so the normal migrate path cannot run on the SQLite test database.
        Schema::create('clients', function (Blueprint $t) {
            $t->id();
            $t->string('name', 150);
            $t->string('status')->default('active');
            $t->string('contact_number', 20)->nullable();
            $t->text('address')->nullable();
            $t->string('logo_url')->nullable();
            $t->text('rejection_reason')->nullable();
            $t->timestamps();
        });

        Schema::create('users', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('client_id')->nullable();
            $t->string('email', 190)->unique();
            $t->string('password');
            $t->string('profile_img')->nullable();
            $t->timestamp('email_verified_at')->nullable();
            $t->string('role')->default('client');
            $t->string('status')->default('active');
            $t->string('rejection_reason', 255)->nullable();
            $t->rememberToken();
            $t->timestamps();
        });

        Schema::create('field_officers', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('client_id');
            $t->string('name', 150);
            $t->char('token_hash', 64)->unique();
            $t->char('token_last4', 4);
            $t->timestamp('token_generated_at')->nullable();
            $t->timestamp('token_expires_at')->nullable();
            $t->unsignedTinyInteger('max_devices')->default(1);
            $t->string('status')->default('active');
            $t->timestamp('last_login_at')->nullable();
            $t->timestamps();
        });

        Schema::create('field_officer_devices', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('field_officer_id');
            $t->string('device_uuid', 64);
            $t->string('platform');
            $t->string('model', 100)->nullable();
            $t->string('os_version', 30)->nullable();
            $t->string('app_version', 30)->nullable();
            $t->timestamp('first_seen_at')->nullable();
            $t->timestamp('last_seen_at')->nullable();
            $t->timestamp('released_at')->nullable();
            $t->unique(['field_officer_id', 'device_uuid']);
        });

        Schema::create('audit_logs', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('user_id')->nullable();
            $t->string('action', 100);
            $t->string('subject_type', 100)->nullable();
            $t->unsignedBigInteger('subject_id')->nullable();
            $t->json('details')->nullable();
            $t->timestamp('created_at')->useCurrent();
        });

        Schema::create('login_attempts', function (Blueprint $t) {
            $t->id();
            $t->string('identifier', 190);
            $t->string('ip_address', 45);
            $t->boolean('successful');
            $t->timestamp('attempted_at')->useCurrent();
        });

        Schema::create('personal_access_tokens', function (Blueprint $t) {
            $t->id();
            $t->morphs('tokenable');
            $t->text('name');
            $t->string('token', 64)->unique();
            $t->text('abilities')->nullable();
            $t->timestamp('last_used_at')->nullable();
            $t->timestamp('expires_at')->nullable();
            $t->timestamps();
        });
    }

    private function hit(string $label, \Closure $call)
    {
        try {
            $response = $call();
            $this->log[] = sprintf(
                "%-44s %s  %s",
                $label,
                $response->getStatusCode(),
                substr(preg_replace('/\s+/', ' ', (string) $response->getContent()), 0, 240)
            );

            return $response;
        } catch (\Throwable $e) {
            $this->log[] = sprintf('%-44s EXCEPTION %s: %s', $label, class_basename($e), $e->getMessage());
            $this->fail("{$label} threw " . $e->getMessage());
        }
    }

    public function test_field_officer_apis(): void
    {
        $client = Client::create(['name' => 'wlc', 'status' => 'active']);
        $user = User::create([
            'client_id' => $client->id,
            'email' => 'client@example.com',
            'password' => 'password123',
            'role' => 'client',
            'status' => 'active',
        ]);
        Sanctum::actingAs($user);

        $this->hit('GET /client/field-officers', fn () => $this->getJson('/api/client/field-officers'));

        $store = null;
        $this->hit('POST /client/field-officers', function () use (&$store) {
            return $store = $this->postJson('/api/client/field-officers', [
                'name' => 'Juan Dela Cruz',
                'max_devices' => 2,
                'token_expires_at' => '2027-01-10T16:00:00+08:00',
            ]);
        });
        $officerId = $store?->json('data.field_officer.id');
        $token = $store?->json('data.access_token');

        $this->hit('GET ...?status=active', fn () => $this->getJson('/api/client/field-officers?status=active'));
        $this->hit('GET ...?search=Juan', fn () => $this->getJson('/api/client/field-officers?search=Juan'));
        $this->hit('GET /client/field-officers/{id}', fn () => $this->getJson("/api/client/field-officers/{$officerId}"));
        $this->hit('PATCH {id} max_devices=2', fn () => $this->patchJson("/api/client/field-officers/{$officerId}", ['max_devices' => 2]));
        $this->hit('PATCH {id} token_expires_at=null', fn () => $this->patchJson("/api/client/field-officers/{$officerId}", ['token_expires_at' => null]));
        $this->hit('PATCH {id} max_devices=0', fn () => $this->patchJson("/api/client/field-officers/{$officerId}", ['max_devices' => 0]));

        $login = null;
        $this->hit('POST /officer/login', function () use (&$login, $token) {
            return $login = $this->postJson('/api/officer/login', [
                'access_token' => $token,
                'device_uuid' => 'device-1',
                'platform' => 'android',
                'model' => 'Samsung A14',
                'os_version' => '14',
                'app_version' => '1.0.0',
            ]);
        });
        $session = $login?->json('data.token');

        $this->hit('POST /officer/login device-2', fn () => $this->postJson('/api/officer/login', [
            'access_token' => $token, 'device_uuid' => 'device-2', 'platform' => 'ios',
        ]));
        $this->hit('POST /officer/login device-3 (limit)', fn () => $this->postJson('/api/officer/login', [
            'access_token' => $token, 'device_uuid' => 'device-3', 'platform' => 'android',
        ]));

        $authed = fn () => $this->withHeader('Authorization', "Bearer {$session}");
        $this->hit('GET /officer/me', fn () => $authed()->getJson('/api/officer/me'));
        $this->hit('POST /officer/logout', fn () => $authed()->postJson('/api/officer/logout'));
        $this->hit('GET /officer/me after logout', fn () => $authed()->getJson('/api/officer/me'));
        $this->hit('GET /officer/me no bearer', fn () => $this->getJson('/api/officer/me'));

        $regen = null;
        $this->hit('POST {id}/token', function () use (&$regen, $officerId) {
            return $regen = $this->postJson("/api/client/field-officers/{$officerId}/token");
        });
        $token2 = $regen?->json('data.access_token');

        $this->hit('GET {id}/activity', fn () => $this->getJson("/api/client/field-officers/{$officerId}/activity"));

        $this->hit('POST {id}/revoke', fn () => $this->postJson("/api/client/field-officers/{$officerId}/revoke", ['reason' => 'Lost phone']));
        $this->hit('POST {id}/revoke (again)', fn () => $this->postJson("/api/client/field-officers/{$officerId}/revoke", ['reason' => 'Lost phone']));
        $this->hit('POST {id}/revoke no reason', fn () => $this->postJson("/api/client/field-officers/{$officerId}/revoke", []));

        $this->hit('POST /officer/login revoked token', fn () => $this->postJson('/api/officer/login', [
            'access_token' => $token2, 'device_uuid' => 'device-4', 'platform' => 'android',
        ]));

        $this->hit('POST {id}/deactivate', fn () => $this->postJson("/api/client/field-officers/{$officerId}/deactivate"));
        $this->hit('POST {id}/activate', fn () => $this->postJson("/api/client/field-officers/{$officerId}/activate"));
        $this->hit('POST {id}/activate (again)', fn () => $this->postJson("/api/client/field-officers/{$officerId}/activate"));

        $this->postJson("/api/client/field-officers/{$officerId}/deactivate");
        $this->hit('POST {id}/token while deactivated', fn () => $this->postJson("/api/client/field-officers/{$officerId}/token"));
        $this->hit('GET {id}/activity p2', fn () => $this->getJson("/api/client/field-officers/{$officerId}/activity?page=2"));

        $other = Client::create(['name' => 'other', 'status' => 'active']);
        $otherUser = User::create([
            'client_id' => $other->id, 'email' => 'other@example.com',
            'password' => 'password123', 'role' => 'client', 'status' => 'active',
        ]);
        Sanctum::actingAs($otherUser);
        $notMine = $this->hit('GET {id} as other client', fn () => $this->getJson("/api/client/field-officers/{$officerId}"));
        $notMine->assertStatus(404)->assertJson(['message' => 'Field officer not found.']);
        $missing = $this->hit('GET /client/field-officers/999999', fn () => $this->getJson('/api/client/field-officers/999999'));
        $missing->assertStatus(404)->assertJson(['message' => 'Field officer not found.']);
        $badMethod = $this->hit('DELETE {id} (no route)', fn () => $this->deleteJson("/api/client/field-officers/{$officerId}"));
        $badMethod->assertStatus(405)->assertJson(['message' => 'Method not allowed for this endpoint.']);

        Sanctum::actingAs($user);
        $this->hit('POST no name', fn () => $this->postJson('/api/client/field-officers', ['max_devices' => 99]));
        $this->hit('POST past expiry', fn () => $this->postJson('/api/client/field-officers', ['name' => 'X', 'token_expires_at' => '2020-01-01 00:00:00']));
        $this->hit('GET ?status=bogus', fn () => $this->getJson('/api/client/field-officers?status=bogus'));

        fwrite(STDERR, "\n===== FIELD OFFICER API RESULTS =====\n" . implode("\n", $this->log) . "\n=====================================\n");

        $this->assertTrue(true);
    }

    /** Officer session paths, without impersonating a client user. */
    public function test_officer_session_apis(): void
    {
        $client = Client::create(['name' => 'wlc', 'status' => 'active']);
        $user = User::create([
            'client_id' => $client->id, 'email' => 'c@example.com',
            'password' => 'password123', 'role' => 'client', 'status' => 'active',
        ]);
        Sanctum::actingAs($user);
        $store = $this->postJson('/api/client/field-officers', ['name' => 'Ana']);
        $token = $store->json('data.access_token');
        $id = $store->json('data.field_officer.id');
        $this->app['auth']->forgetGuards();

        $login = $this->postJson('/api/officer/login', [
            'access_token' => $token, 'device_uuid' => 'dev-a', 'platform' => 'android',
        ]);
        $session = $login->json('data.token');

        $fresh = function () { $this->app['auth']->forgetGuards(); };

        $fresh();
        $me = $this->hit('GET /officer/me (valid session)', fn () => $this->withHeader('Authorization', "Bearer {$session}")->getJson('/api/officer/me'));
        $me->assertOk()->assertJsonPath('data.name', 'Ana');
        $fresh();
        $logout = $this->hit('POST /officer/logout (valid session)', fn () => $this->withHeader('Authorization', "Bearer {$session}")->postJson('/api/officer/logout'));
        $logout->assertOk();
        $fresh();
        $afterLogout = $this->hit('GET /officer/me (after logout)', fn () => $this->withHeader('Authorization', "Bearer {$session}")->getJson('/api/officer/me'));
        $afterLogout->assertStatus(401);
        $fresh();
        $noToken = $this->hit('GET /officer/me (no token)', fn () => $this->getJson('/api/officer/me'));
        $noToken->assertStatus(401);

        // Same phone can log in again after logout
        $again = $this->postJson('/api/officer/login', [
            'access_token' => $token, 'device_uuid' => 'dev-a', 'platform' => 'android',
        ]);
        $this->hit('POST /officer/login again same device', fn () => $again);
        $session2 = $again->json('data.token');

        // Expired token
        $this->app['auth']->forgetGuards();
        \App\Models\FieldOfficer::find($id)->update(['token_expires_at' => now()->subDay()]);
        $this->hit('GET /officer/me (expired)', fn () => $this->withHeader('Authorization', "Bearer {$session2}")->getJson('/api/officer/me'));
        $this->hit('POST /officer/login (expired)', fn () => $this->postJson('/api/officer/login', [
            'access_token' => $token, 'device_uuid' => 'dev-b', 'platform' => 'android',
        ]));

        // Client inactive
        $this->app['auth']->forgetGuards();
        \App\Models\FieldOfficer::find($id)->update(['token_expires_at' => null]);
        $client->update(['status' => 'deactivated']);
        $this->hit('POST /officer/login (client inactive)', fn () => $this->postJson('/api/officer/login', [
            'access_token' => $token, 'device_uuid' => 'dev-c', 'platform' => 'android',
        ]));
        $client->update(['status' => 'active']);

        // Rate limit: 5 failures per device
        for ($i = 0; $i < 6; $i++) {
            $r = $this->postJson('/api/officer/login', [
                'access_token' => 'AAAA-BBBB-CCCC-DDDD', 'device_uuid' => 'dev-ratelimit', 'platform' => 'android',
            ]);
            if ($i >= 4) {
                $this->hit("POST /officer/login bad token #" . ($i + 1), fn () => $r);
            }
        }

        fwrite(STDERR, "\n===== OFFICER SESSION RESULTS =====\n" . implode("\n", $this->log) . "\n===================================\n");
        $this->assertTrue(true);
    }
}
