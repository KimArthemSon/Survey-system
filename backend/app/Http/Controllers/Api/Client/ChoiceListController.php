<?php

namespace App\Http\Controllers\Api\Client;

use App\Http\Controllers\Controller;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\ValidationException;

class ChoiceListController extends Controller
{
    /** List the client's choice lists */
    public function index(Request $request)
    {
        $lists = $request->user()->client->choiceLists()->with('items')->orderBy('name')->get();

        return response()->json(['success' => true, 'data' => $lists]);
    }

    /** Create a reusable choice list */
    public function store(Request $request)
    {
        $data = $request->validate([
            'name'      => 'required|string|max:150',
            'choices'   => 'required|array|min:1|max:100',
            'choices.*' => 'required|string|max:200',
        ]);

        $this->assertUniqueChoices($data['choices'], 'choices');

        $list = DB::transaction(function () use ($request, $data) {
            $list = $request->user()->client->choiceLists()->create(['name' => $data['name']]);

            foreach (array_values($data['choices']) as $i => $label) {
                $list->items()->create(['label' => $label, 'position' => $i + 1]);
            }

            return $list;
        });

        return response()->json(['success' => true, 'data' => $list->load('items')], 201);
    }

    /** Rename the list or add choices */
    public function update(Request $request, int $id)
    {
        $list = $request->user()->client->choiceLists()->find($id);

        if (!$list) {
            return response()->json(['success' => false, 'message' => 'Choice list not found.'], 404);
        }

        $data = $request->validate([
            'name'          => 'sometimes|required|string|max:150',
            'add_choices'   => 'sometimes|array|max:100',
            'add_choices.*' => 'required|string|max:200',
        ]);

        $this->assertUniqueChoices($data['add_choices'] ?? [], 'add_choices');

        DB::transaction(function () use ($list, $data) {
            if (isset($data['name'])) {
                $list->update(['name' => $data['name']]);
            }

            $position = (int) $list->items()->max('position');

            foreach ($data['add_choices'] ?? [] as $label) {
                // A choice that already exists, in any letter case, is skipped
                $exists = $list->items()->whereRaw('LOWER(label) = ?', [mb_strtolower(trim($label))])->exists();

                if (!$exists) {
                    $list->items()->create(['label' => $label, 'position' => ++$position]);
                }
            }
        });

        return response()->json(['success' => true, 'data' => $list->load('items')]);
    }

    /** Choices that differ only in letter case are duplicates */
    private function assertUniqueChoices(array $labels, string $field): void
    {
        $normalized = array_map(fn ($label) => mb_strtolower(trim($label)), $labels);

        if (count($normalized) === count(array_unique($normalized))) {
            return;
        }

        throw ValidationException::withMessages([
            $field => ['Choices must be different from each other, not only in letter case.'],
        ]);
    }
}