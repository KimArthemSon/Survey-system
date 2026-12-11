<?php

namespace App\Http\Controllers\Api\Client;

use App\Http\Controllers\Controller;
use App\Models\ChoiceList;
use App\Models\Question;
use App\Models\Survey;
use Illuminate\Http\Exceptions\HttpResponseException;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class SurveyController extends Controller
{
    /** List surveys (?search= &status= &tag=) */
    public function index(Request $request)
    {
        $filters = $request->validate([
            'search' => 'nullable|string|max:200',
            'status' => 'nullable|in:draft,published,closed',
            'tag'    => 'nullable|string|max:100',
            'page'   => 'nullable|integer|min:1',
        ]);

        $surveys = $request->user()->client->surveys()
            ->withCount('responses')
            ->when($filters['search'] ?? null, fn ($q, $s) => $q->where('title', 'like', "%{$s}%"))
            ->when($filters['status'] ?? null, fn ($q, $s) => $q->where('status', $s))
            ->when($filters['tag'] ?? null, fn ($q, $s) => $q->where('tag', $s))
            ->latest()
            ->paginate(20);

        return response()->json(['success' => true, 'data' => $surveys]);
    }

    /** Create a draft survey with an empty version 1 */
    public function store(Request $request)
    {
        $data = $request->validate($this->rules('required'));

        $survey = DB::transaction(function () use ($request, $data) {
            $survey = $request->user()->client->surveys()
                ->create($data + ['created_by' => $request->user()->id]);
            $survey->versions()->create(['version_number' => 1]);

            return $survey;
        });

        return response()->json(['success' => true, 'data' => $this->full($survey->refresh())], 201);
    }

    /** Survey with its latest questionnaire */
    public function show(Request $request, int $id)
    {
        return response()->json(['success' => true, 'data' => $this->full($this->find($request, $id))]);
    }

    /** Edit title, description and settings */
    public function update(Request $request, int $id)
    {
        $survey = $this->find($request, $id);

        if ($survey->status === 'closed') {
            $this->stop('A closed survey cannot be edited.', 409);
        }

        $survey->update($request->validate($this->rules('sometimes|required')));

        return response()->json(['success' => true, 'data' => $survey]);
    }

    /** Delete a draft survey */
    public function destroy(Request $request, int $id)
    {
        $survey = $this->find($request, $id);

        if ($survey->status !== 'draft' || $survey->responses()->exists()) {
            $this->stop('Only a draft survey without responses can be deleted.', 409);
        }

        $survey->delete();

        return response()->json(['success' => true, 'message' => 'Survey deleted.']);
    }

    /** Save the whole questionnaire (Save draft). Array order = question order. */
    public function saveQuestionnaire(Request $request, int $id)
    {
        $survey = $this->find($request, $id);

        $data = $request->validate([
            'questions'                  => 'present|array|max:200',
            'questions.*.id'             => 'nullable|integer|distinct',
            'questions.*.type'           => ['required', Rule::in(Question::TYPES)],
            'questions.*.label'          => 'required|string|max:500',
            'questions.*.required'       => 'sometimes|boolean',
            'questions.*.settings'       => 'nullable|array',
            'questions.*.choice_list_id' => [
                'nullable', 'integer',
                Rule::exists('choice_lists', 'id')->where('client_id', $survey->client_id),
            ],
            'questions.*.choices'        => 'nullable|array|min:1|max:100',
            'questions.*.choices.*'      => 'required|string|max:200',
        ]);

        DB::transaction(function () use ($survey, $data) {
            $version = $survey->versions()->orderByDesc('version_number')->lockForUpdate()->first();

            if (!$version || !$version->isDraft()) {
                $this->stop('This version is published. Create a new version to edit it.', 409);
            }

            $existing = $version->questions()->get()->keyBy('id');
            $kept = [];

            foreach (array_values($data['questions']) as $i => $input) {
                $question = null;

                if (!empty($input['id'])) {
                    $question = $existing->get($input['id'])
                        ?? $this->invalid("questions.$i.id", 'Question is not part of this survey draft.');
                }

                $values = [
                    'position'       => $i + 1,
                    'type'           => $input['type'],
                    'label'          => $input['label'],
                    'required'       => $input['required'] ?? false,
                    'settings'       => $input['settings'] ?? null,
                    'choice_list_id' => $this->choiceListId($survey, $question, $input, $i),
                ];

                if ($question) {
                    $question->update($values);
                } else {
                    $question = $version->questions()->create($values);
                }

                $kept[] = $question->id;
            }

            $version->questions()->whereNotIn('id', $kept)->delete();

            // Lists made from typed choices go away with their last question
            $this->deleteUnusedGeneratedLists($survey->client_id);
        });

        return response()->json([
            'success' => true,
            'message' => 'Draft saved.',
            'data'    => $this->full($survey),
        ]);
    }

    /** Use a saved list, or build one from typed choices */
    private function choiceListId(Survey $survey, ?Question $question, array $input, int $i): ?int
    {
        if (!in_array($input['type'], Question::CHOICE_TYPES)) {
            if (!empty($input['choice_list_id']) || !empty($input['choices'])) {
                $this->invalid("questions.$i.choices", 'This question type does not use choices.');
            }

            return null;
        }

        if (!empty($input['choice_list_id'])) {
            if (!empty($input['choices'])) {
                $this->invalid("questions.$i.choices", 'Send choices or choice_list_id, not both.');
            }

            return $input['choice_list_id'];
        }

        $labels = $input['choices'] ?? $this->invalid("questions.$i.choices", 'This question needs choices.');

        if (count($labels) !== count($this->uniqueLabels($labels))) {
            $this->invalid("questions.$i.choices", 'Choices must be different from each other, not only in letter case.');
        }

        $list = $question?->choiceList;

        // Typed choices belong to this question, so never overwrite a saved list
        if ($list && !$list->is_generated) {
            $list = null;
        }

        if ($list) {
            $old = $list->items()->pluck('label')->all();

            if ($old === $labels) {
                $list->update(['name' => $this->listName($input['label'])]);

                return $list->id;
            }

            $users = Question::where('choice_list_id', $list->id);
            $locked = (clone $users)->whereHas('version', fn ($q) => $q->whereNotNull('published_at'))->exists();

            if ($locked && array_diff($old, $labels)) {
                $this->invalid("questions.$i.choices", 'Published choices cannot be renamed or removed, only added.');
            }

            // Another draft question shares this list, so leave it alone
            if (!$locked && $users->where('id', '!=', $question->id)->exists()) {
                $list = null;
            }

            $list?->update(['name' => $this->listName($input['label'])]);
        }

        $list ??= ChoiceList::create([
            'client_id'    => $survey->client_id,
            'name'         => $this->listName($input['label']),
            'is_generated' => true,
        ]);

        // Keeps the ids of unchanged choices
        $list->items()->whereNotIn('label', $labels)->delete();

        foreach ($labels as $position => $label) {
            $list->items()->updateOrCreate(['label' => $label], ['position' => $position + 1]);
        }

        return $list->id;
    }

    /** Labels that differ only in letter case count as duplicates */
    private function uniqueLabels(array $labels): array
    {
        return array_unique(array_map(fn ($label) => mb_strtolower(trim($label)), $labels));
    }

    private function listName(string $label): string
    {
        return Str::limit(trim($label), 150, '');
    }

    /** Remove generated lists that no question uses any more */
    private function deleteUnusedGeneratedLists(int $clientId): void
    {
        ChoiceList::where('client_id', $clientId)
            ->where('is_generated', true)
            ->whereDoesntHave('questions')
            ->delete();
    }

    private function rules(string $title): array
    {
        return [
            'title'                   => "$title|string|max:200",
            'description'             => 'nullable|string|max:5000',
            'tag'                     => 'nullable|string|max:100',
            'target_responses'        => 'nullable|integer|min:1|max:1000000',
            'collection_mode'         => 'sometimes|required|in:online,field_officer,both',
            'officers_can_share_link' => 'sometimes|boolean',
        ];
    }

    private function full(Survey $survey): Survey
    {
        return $survey->load('latestVersion.questions.choiceList.items');
    }

    private function find(Request $request, int $id): Survey
    {
        return $request->user()->client->surveys()->find($id) ?? $this->stop('Survey not found.', 404);
    }

    private function stop(string $message, int $status): never
    {
        throw new HttpResponseException(response()->json(['success' => false, 'message' => $message], $status));
    }

    private function invalid(string $field, string $message): never
    {
        throw ValidationException::withMessages([$field => [$message]]);
    }
}