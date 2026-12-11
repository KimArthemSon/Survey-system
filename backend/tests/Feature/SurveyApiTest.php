<?php

namespace Tests\Feature;

use App\Models\Client;
use App\Models\User;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class SurveyApiTest extends TestCase
{
    private array $log = [];

    protected function setUp(): void
    {
        parent::setUp();

        // Hand-built schema: the app migrations use MySQL-only SQL.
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

        Schema::create('surveys', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('client_id');
            $t->unsignedBigInteger('created_by');
            $t->unsignedBigInteger('duplicated_from')->nullable();
            $t->string('title', 200);
            $t->text('description')->nullable();
            $t->string('tag', 100)->nullable();
            $t->unsignedInteger('target_responses')->nullable();
            $t->string('collection_mode')->default('online');
            $t->boolean('officers_can_share_link')->default(false);
            $t->string('status')->default('draft');
            $t->char('public_token', 36)->nullable()->unique();
            $t->timestamps();
        });

        Schema::create('survey_versions', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('survey_id');
            $t->unsignedInteger('version_number')->default(1);
            $t->json('settings')->nullable();
            $t->timestamp('published_at')->nullable();
            $t->timestamps();
            $t->unique(['survey_id', 'version_number']);
        });

        Schema::create('choice_lists', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('client_id');
            $t->string('name', 150);
            $t->boolean('is_generated')->default(false);
            $t->timestamps();
        });

        Schema::create('choice_items', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('choice_list_id');
            $t->string('label', 200);
            $t->unsignedInteger('position')->default(0);
        });

        Schema::create('questions', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('survey_version_id');
            $t->unsignedBigInteger('source_question_id')->nullable();
            $t->unsignedInteger('position')->default(0);
            $t->string('type');
            $t->string('label', 500);
            $t->boolean('required')->default(false);
            $t->unsignedBigInteger('choice_list_id')->nullable();
            $t->json('settings')->nullable();
            $t->timestamps();
        });

        Schema::create('responses', function (Blueprint $t) {
            $t->id();
            $t->unsignedBigInteger('survey_id');
            $t->char('client_uuid', 36);
            $t->timestamps();
        });
    }

    private function hit(string $label, \Closure $call)
    {
        try {
            $response = $call();
            $body = (string) $response->getContent();
            $this->log[] = sprintf(
                "[%s] %-52s %s  %s",
                now()->format('H:i:s'),
                $label,
                $response->getStatusCode(),
                substr(preg_replace('/\s+/', ' ', $body), 0, 420)
            );

            return $response;
        } catch (\Throwable $e) {
            $this->log[] = sprintf('[FAULT] %-50s EXCEPTION %s: %s', $label, class_basename($e), $e->getMessage());
            $this->fail("{$label} threw " . $e->getMessage());
        }
    }

    public function test_survey_and_choice_list_apis(): void
    {
        $client = Client::create(['name' => 'Client A', 'status' => 'active']);
        $user = User::create([
            'client_id' => $client->id, 'email' => 'a@example.com',
            'password' => 'password123', 'role' => 'client', 'status' => 'active',
        ]);
        Sanctum::actingAs($user);

        // ---------- Survey basics ----------
        $this->hit('GET /client/surveys (empty)', fn () => $this->getJson('/api/client/surveys'));

        $create = $this->hit('POST /client/surveys (title only)', fn () => $this->postJson('/api/client/surveys', [
            'title' => 'Political Survey',
        ]));
        $surveyId = $create->json('data.id');

        $this->hit('POST /client/surveys (all fields)', fn () => $this->postJson('/api/client/surveys', [
            'title' => 'Barangay Survey', 'description' => 'Desc', 'tag' => 'local',
            'target_responses' => 100, 'collection_mode' => 'both', 'officers_can_share_link' => true,
        ]));

        $this->hit('POST /client/surveys (no title)', fn () => $this->postJson('/api/client/surveys', []));
        $this->hit('POST /client/surveys (title 201 chars)', fn () => $this->postJson('/api/client/surveys', ['title' => str_repeat('x', 201)]));
        $this->hit('POST /client/surveys (target 0)', fn () => $this->postJson('/api/client/surveys', ['title' => 'X', 'target_responses' => 0]));
        $this->hit('POST /client/surveys (bad mode)', fn () => $this->postJson('/api/client/surveys', ['title' => 'X', 'collection_mode' => 'bogus']));

        $this->hit('GET /client/surveys (list)', fn () => $this->getJson('/api/client/surveys'));
        $this->hit('GET /client/surveys?search=Political', fn () => $this->getJson('/api/client/surveys?search=Political'));
        $this->hit('GET /client/surveys?status=draft', fn () => $this->getJson('/api/client/surveys?status=draft'));
        $this->hit('GET /client/surveys?status=bogus', fn () => $this->getJson('/api/client/surveys?status=bogus'));
        $this->hit('GET /client/surveys?tag=local', fn () => $this->getJson('/api/client/surveys?tag=local'));

        $this->hit('GET /client/surveys/{id}', fn () => $this->getJson("/api/client/surveys/{$surveyId}"));
        $this->hit('GET /client/surveys/999999', fn () => $this->getJson('/api/client/surveys/999999'));

        $patch = $this->hit('PATCH /client/surveys/{id}', fn () => $this->patchJson("/api/client/surveys/{$surveyId}", [
            'title' => 'Political Survey 2026', 'description' => 'Edited',
        ]));
        $this->hit('PATCH /client/surveys/{id} empty', fn () => $this->patchJson("/api/client/surveys/{$surveyId}", []));

        // ---------- Choice lists ----------
        $list = $this->hit('POST /client/choice-lists', fn () => $this->postJson('/api/client/choice-lists', [
            'name' => 'Mayor candidates', 'choices' => ['Candidate A', 'Candidate B', 'Candidate C'],
        ]));
        $listId = $list->json('data.id');

        $this->hit('POST /client/choice-lists (duplicate choices)', fn () => $this->postJson('/api/client/choice-lists', [
            'name' => 'Dup', 'choices' => ['A', 'A'],
        ]));
        $this->hit('POST /client/choice-lists (case dup A/a)', fn () => $this->postJson('/api/client/choice-lists', [
            'name' => 'CaseDup', 'choices' => ['A', 'a'],
        ]));
        $this->hit('POST /client/choice-lists (no choices)', fn () => $this->postJson('/api/client/choice-lists', ['name' => 'Empty']));

        $this->hit('GET /client/choice-lists', fn () => $this->getJson('/api/client/choice-lists'));
        $this->hit('PATCH /client/choice-lists/{id} add', fn () => $this->patchJson("/api/client/choice-lists/{$listId}", [
            'add_choices' => ['Undecided', 'Candidate A'],
        ]));
        $this->hit('PATCH /client/choice-lists/{id} rename', fn () => $this->patchJson("/api/client/choice-lists/{$listId}", [
            'name' => 'Mayor bets',
        ]));
        $this->hit('PATCH /client/choice-lists/999999', fn () => $this->patchJson('/api/client/choice-lists/999999', ['name' => 'X']));

        // ---------- Questionnaire ----------
        $save = $this->hit('PUT questionnaire (typed choices + saved list + rating)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [
                [
                    'type' => 'dropdown', 'label' => 'Which barangay do you live in?', 'required' => true,
                    'choices' => ['Barangay 1', 'Barangay 2', 'Barangay 3'],
                ],
                ['type' => 'checkbox', 'label' => 'Which candidates have you heard of?', 'choice_list_id' => $listId],
                ['type' => 'rating', 'label' => 'How would you rate Candidate A?'],
            ],
        ]));

        $questions = $save->json('data.latest_version.questions') ?? [];
        $ids = array_map(fn ($q) => $q['id'], $questions);

        $this->hit('PUT questionnaire (same questions with ids)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [
                ['id' => $ids[0] ?? null, 'type' => 'dropdown', 'label' => 'Which barangay do you live in?', 'required' => true,
                 'choices' => ['Barangay 1', 'Barangay 2', 'Barangay 3']],
                ['id' => $ids[1] ?? null, 'type' => 'checkbox', 'label' => 'Which candidates have you heard of?', 'choice_list_id' => $listId],
                ['id' => $ids[2] ?? null, 'type' => 'rating', 'label' => 'How would you rate Candidate A?'],
            ],
        ]));

        $this->hit('PUT questionnaire (dropdown no choices)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'dropdown', 'label' => 'No choices here']],
        ]));
        $this->hit('PUT questionnaire (duplicate choices)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'radio', 'label' => 'Dup', 'choices' => ['A', 'A']]],
        ]));
        $this->hit('PUT questionnaire (case dup choices A/a)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'radio', 'label' => 'Case dup', 'choices' => ['A', 'a']]],
        ]));
        $this->hit('PUT questionnaire (choices + list both)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'radio', 'label' => 'Both', 'choices' => ['A'], 'choice_list_id' => $listId]],
        ]));
        $this->hit('PUT questionnaire (bad type)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'slider', 'label' => 'Bad']],
        ]));
        $this->hit('PUT questionnaire (no questions key)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", []));
        $this->hit('PUT questionnaire (foreign question id)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['id' => 999999, 'type' => 'text', 'label' => 'Ghost']],
        ]));

        // Other client's choice list is rejected
        $other = Client::create(['name' => 'Client B', 'status' => 'active']);
        $otherUser = User::create([
            'client_id' => $other->id, 'email' => 'b@example.com',
            'password' => 'password123', 'role' => 'client', 'status' => 'active',
        ]);

        Sanctum::actingAs($otherUser);
        $otherListId = $this->postJson('/api/client/choice-lists', ['name' => 'Their list', 'choices' => ['X']])->json('data.id');
        $this->hit('GET /client/surveys/{id} as other client', fn () => $this->getJson("/api/client/surveys/{$surveyId}"));
        $this->hit('PATCH /client/choice-lists/{id} as other client', fn () => $this->patchJson("/api/client/choice-lists/{$otherListId}", ['name' => 'Hijack']));
        $this->hit('PUT questionnaire as other client', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'text', 'label' => 'Nope']],
        ]));

        Sanctum::actingAs($user);
        $this->hit('PUT questionnaire with other client list id', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'radio', 'label' => 'Foreign list', 'choice_list_id' => $otherListId]],
        ]));

        // What the saved questions look like, and whether the list stayed stable
        $saved = $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [
                ['type' => 'dropdown', 'label' => 'Which barangay do you live in?', 'required' => true,
                 'choices' => ['Barangay 1', 'Barangay 2', 'Barangay 3']],
                ['type' => 'checkbox', 'label' => 'Which candidates have you heard of?', 'choice_list_id' => $listId],
            ],
        ]);
        $this->log[] = 'SHAPE ' . substr(preg_replace('/\s+/', ' ', (string) $saved->getContent()), 0, 1600);
        $repeat = $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [
                ['id' => $saved->json('data.latest_version.questions.0.id'), 'type' => 'dropdown', 'label' => 'Which barangay do you live in?', 'required' => true,
                 'choices' => ['Barangay 1', 'Barangay 2', 'Barangay 3']],
                ['id' => $saved->json('data.latest_version.questions.1.id'), 'type' => 'checkbox', 'label' => 'Which candidates have you heard of?', 'choice_list_id' => $listId],
            ],
        ]);
        $this->log[] = sprintf(
            'STABILITY listCount=%d firstListFirstSave=%s secondSave=%s questionIds=%s',
            \App\Models\ChoiceList::count(),
            $saved->json('data.latest_version.questions.0.choice_list_id'),
            $repeat->json('data.latest_version.questions.0.choice_list_id'),
            json_encode([$saved->json('data.latest_version.questions.0.id'), $repeat->json('data.latest_version.questions.0.id')])
        );

        $this->hit('PUT questionnaire (201 questions)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => array_fill(0, 201, ['type' => 'text', 'label' => 'Q']),
        ]));

        // Published list: add is allowed, removal must be blocked.
        // The list is also used by a question of a published other survey.
        $typedListId = $saved->json('data.latest_version.questions.0.choice_list_id');
        $published = \App\Models\Survey::create([
            'client_id' => $client->id, 'created_by' => $user->id, 'title' => 'Published one', 'status' => 'published',
        ]);
        $publishedVersion = $published->versions()->create(['version_number' => 1, 'published_at' => now()]);
        \App\Models\Question::create([
            'survey_version_id' => $publishedVersion->id, 'position' => 1,
            'type' => 'radio', 'label' => 'Old published question', 'choice_list_id' => $typedListId,
        ]);
        $this->hit('PUT questionnaire (add choice to published list)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [
                ['id' => $saved->json('data.latest_version.questions.0.id'), 'type' => 'dropdown', 'label' => 'Which barangay do you live in?', 'required' => true,
                 'choices' => ['Barangay 1', 'Barangay 2', 'Barangay 3', 'Barangay 4']],
                ['id' => $saved->json('data.latest_version.questions.1.id'), 'type' => 'checkbox', 'label' => 'Which candidates have you heard of?', 'choice_list_id' => $listId],
            ],
        ]));
        $this->hit('PUT questionnaire (remove published choice)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [
                ['id' => $saved->json('data.latest_version.questions.0.id'), 'type' => 'dropdown', 'label' => 'Which barangay do you live in?', 'required' => true,
                 'choices' => ['Barangay 1', 'Barangay 2']],
                ['id' => $saved->json('data.latest_version.questions.1.id'), 'type' => 'checkbox', 'label' => 'Which candidates have you heard of?', 'choice_list_id' => $listId],
            ],
        ]));

        // ---------- Published version blocks save ----------
        $versionId = $save->json('data.latest_version.id');
        \App\Models\SurveyVersion::find($versionId)?->update(['published_at' => now()]);
        $this->hit('PUT questionnaire (version published)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'text', 'label' => 'Blocked']],
        ]));

        // ---------- Questionnaire wipes omitted questions ----------
        \App\Models\SurveyVersion::find($versionId)?->update(['published_at' => null]);
        $empty = $this->hit('PUT questionnaire (empty array)', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [],
        ]));
        $this->hit('GET survey after empty save', fn () => $this->getJson("/api/client/surveys/{$surveyId}"));

        // ---------- Delete rules ----------
        $this->hit('DELETE published survey', function () use ($surveyId, $versionId) {
            \App\Models\SurveyVersion::find($versionId)?->update(['published_at' => now()]);
            \App\Models\Survey::find($surveyId)?->update(['status' => 'published']);

            return $this->deleteJson("/api/client/surveys/{$surveyId}");
        });
        $this->hit('PATCH closed survey', function () use ($surveyId) {
            \App\Models\Survey::find($surveyId)?->update(['status' => 'closed']);

            return $this->patchJson("/api/client/surveys/{$surveyId}", ['title' => 'Closed edit']);
        });
        \App\Models\Survey::find($surveyId)?->update(['status' => 'draft']);
        \DB::table('responses')->insert([
            'survey_id' => $surveyId, 'client_uuid' => (string) \Illuminate\Support\Str::uuid(),
            'created_at' => now(), 'updated_at' => now(),
        ]);
        $this->hit('DELETE survey with responses', fn () => $this->deleteJson("/api/client/surveys/{$surveyId}"));
        \DB::table('responses')->where('survey_id', $surveyId)->delete();
        $this->hit('DELETE draft survey', fn () => $this->deleteJson("/api/client/surveys/{$surveyId}"));
        $this->hit('GET deleted survey', fn () => $this->getJson("/api/client/surveys/{$surveyId}"));

        // ---------- Wrong method ----------
        $this->hit('DELETE /client/choice-lists/{id} (no route)', fn () => $this->deleteJson("/api/client/choice-lists/{$listId}"));

        fwrite(STDERR, "\n===== SURVEY API RESULTS =====\n" . implode("\n", $this->log) . "\n==============================\n");

        $this->assertTrue(true);
    }

    public function test_extra_edges(): void
    {
        $a = Client::create(['name' => 'A', 'status' => 'active']);
        $userA = User::create([
            'client_id' => $a->id, 'email' => 'a2@example.com',
            'password' => 'password123', 'role' => 'client', 'status' => 'active',
        ]);
        $b = Client::create(['name' => 'B', 'status' => 'active']);
        $userB = User::create([
            'client_id' => $b->id, 'email' => 'b2@example.com',
            'password' => 'password123', 'role' => 'client', 'status' => 'active',
        ]);

        Sanctum::actingAs($userA);
        $surveyId = $this->postJson('/api/client/surveys', ['title' => 'Edge survey'])->json('data.id');
        $listA = $this->postJson('/api/client/choice-lists', ['name' => 'List A', 'choices' => ['A1']])->json('data.id');

        $this->hit('PATCH survey target_responses=null', fn () => $this->patchJson("/api/client/surveys/{$surveyId}", ['target_responses' => null]));
        $this->hit('PATCH survey description 5001 chars', fn () => $this->patchJson("/api/client/surveys/{$surveyId}", ['description' => str_repeat('d', 5001)]));
        $this->hit('PUT question choices 101 items', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'radio', 'label' => 'Too many', 'choices' => array_map(fn ($i) => "C{$i}", range(1, 101))]],
        ]));
        $this->hit('PUT question choices empty array', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'radio', 'label' => 'Empty', 'choices' => []]],
        ]));
        $this->hit('PUT question required=1', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'text', 'label' => 'Req', 'required' => 1]],
        ]));
        $this->hit('PUT text question with choice_list_id', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'text', 'label' => 'Text with list', 'choice_list_id' => $listA]],
        ]));
        $this->hit('GET surveys?status=bogus', fn () => $this->getJson('/api/client/surveys?status=bogus'));
        $this->hit('POST choice list A/a', fn () => $this->postJson('/api/client/choice-lists', [
            'name' => 'Case list', 'choices' => ['A', 'a'],
        ]));
        $this->hit('PUT questionnaire A/a', fn () => $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'radio', 'label' => 'Case dup', 'choices' => ['A', 'a']]],
        ]));

        // Generated list follows the question label and disappears with the question
        $generated = $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['type' => 'dropdown', 'label' => 'Old label', 'choices' => ['X', 'Y']]],
        ]);
        $qid = $generated->json('data.latest_version.questions.0.id');
        $generatedId = $generated->json('data.latest_version.questions.0.choice_list_id');
        $renamed = $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", [
            'questions' => [['id' => $qid, 'type' => 'dropdown', 'label' => 'New label', 'choices' => ['X', 'Y']]],
        ]);
        $this->log[] = sprintf(
            'GENERATED id=%s nameAfterRename=%s sameList=%s',
            $generatedId,
            \App\Models\ChoiceList::find($generatedId)?->name,
            $renamed->json('data.latest_version.questions.0.choice_list_id') === $generatedId ? 'yes' : 'no'
        );
        $beforeOrphan = \App\Models\ChoiceList::where('client_id', $a->id)->count();
        $this->putJson("/api/client/surveys/{$surveyId}/questionnaire", ['questions' => []]);
        $this->log[] = sprintf(
            'ORPHANS before=%d after empty save=%d',
            $beforeOrphan,
            \App\Models\ChoiceList::where('client_id', $a->id)->count()
        );

        Sanctum::actingAs($userB);
        $this->hit('PATCH client A list as client B', fn () => $this->patchJson("/api/client/choice-lists/{$listA}", ['name' => 'Hijack']));

        fwrite(STDERR, "\n===== EXTRA EDGE RESULTS =====\n" . implode("\n", $this->log) . "\n==============================\n");
        $this->assertTrue(true);
    }

    public function test_auth_guards(): void
    {
        $this->app['auth']->forgetGuards();
        $this->hit('GET /client/surveys no token', fn () => $this->getJson('/api/client/surveys'));

        $client = Client::create(['name' => 'Pending Co', 'status' => 'pending']);
        $user = User::create([
            'client_id' => $client->id, 'email' => 'p@example.com',
            'password' => 'password123', 'role' => 'client', 'status' => 'active',
        ]);
        Sanctum::actingAs($user);
        $this->hit('GET /client/surveys pending client', fn () => $this->getJson('/api/client/surveys'));

        fwrite(STDERR, "\n===== AUTH GUARD RESULTS =====\n" . implode("\n", $this->log) . "\n==============================\n");

        $this->assertTrue(true);
    }
}
