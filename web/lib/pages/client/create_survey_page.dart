import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_theme.dart';
import 'respondent_page.dart';
import '../../models/survey_models.dart';

/// Surveys > Create survey.
/// The admin writes a title, adds questions of different types, then saves a
/// draft or publishes to get the respondent link.
class CreateSurveyPage extends StatefulWidget {
  const CreateSurveyPage({super.key});

  @override
  State<CreateSurveyPage> createState() => _CreateSurveyPageState();
}

class _CreateSurveyPageState extends State<CreateSurveyPage> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final List<Question> _questions = [Question(id: newId())];

  String _code = generateSurveyCode();
  bool _published = false;
  double _zoom = 1.0; // 1.0 = 100%

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ------------------------------------------------------------ Questions

  void _addQuestion() => setState(() => _questions.add(Question(id: newId())));

  void _deleteQuestion(Question q) => setState(() => _questions.remove(q));

  void _duplicateQuestion(Question q) => setState(() {
    final i = _questions.indexOf(q);
    _questions.insert(i + 1, q.copy());
  });

  void _reorder(int oldIndex, int newIndex) => setState(() {
    if (newIndex > oldIndex) newIndex -= 1;
    final q = _questions.removeAt(oldIndex);
    _questions.insert(newIndex, q);
  });

  // ------------------------------------------------------- Save / publish

  /// Returns a message if something is missing, or null if all is fine.
  String? _validate() {
    if (_title.text.trim().isEmpty) return 'Please enter a survey title.';
    if (_questions.isEmpty) return 'Add at least one question.';
    for (var i = 0; i < _questions.length; i++) {
      final q = _questions[i];
      if (q.text.trim().isEmpty) return 'Question ${i + 1} needs some text.';
      if (q.type.hasOptions) {
        final filled = q.options.where((o) => o.trim().isNotEmpty).length;
        if (filled < 2) return 'Question ${i + 1} needs at least 2 options.';
      }
    }
    return null;
  }

  Survey _build({required bool published}) {
    return Survey(
      code: _code,
      title: _title.text.trim(),
      description: _description.text.trim(),
      published: published,
      questions: [
        for (final q in _questions)
          Question(
            id: q.id,
            type: q.type,
            text: q.text.trim(),
            isRequired: q.isRequired,
            options: q.type.hasOptions
                ? q.options
                      .map((o) => o.trim())
                      .where((o) => o.isNotEmpty)
                      .toList()
                : <String>[],
          ),
      ],
    );
  }

  void _saveDraft() {
    if (_title.text.trim().isEmpty) {
      _snack('Please enter a survey title.');
      return;
    }
    SurveyStore.save(_build(published: false));
    _snack('Draft saved');
  }

  void _publish() {
    final problem = _validate();
    if (problem != null) {
      _snack(problem);
      return;
    }
    SurveyStore.save(_build(published: true));
    setState(() => _published = true);
  }

  void _startNew() {
    setState(() {
      _title.clear();
      _description.clear();
      _questions
        ..clear()
        ..add(Question(id: newId()));
      _code = generateSurveyCode();
      _published = false;
    });
  }

  // ------------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);

    // Ctrl + mouse wheel zooms: text and width grow with the zoom level.
    return CtrlWheelZoom(
      zoom: _zoom,
      onChanged: (z) => setState(() => _zoom = z),
      builder: (context, physics) => withZoom(
        context,
        _zoom,
        SingleChildScrollView(
          physics: physics,
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 780 * _zoom),
              child: _published ? _publishedView(p) : _builder(p),
            ),
          ),
        ),
      ),
    );
  }

  Widget _builder(AppPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ---- Title and description ----
        Container(
          decoration: appCardDecoration(p),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GradientBar(),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _title,
                      cursorColor: p.brand,
                      style: displayStyle(
                        size: 26,
                        color: p.ink,
                        letterSpacing: -0.6,
                      ),
                      decoration: _underline(
                        p,
                        'Untitled survey',
                        displayStyle(
                          size: 26,
                          color: p.muted.withValues(alpha: 0.6),
                          letterSpacing: -0.6,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _description,
                      cursorColor: p.brand,
                      minLines: 1,
                      maxLines: 3,
                      style: bodyStyle(size: 15, color: p.ink),
                      decoration: _underline(
                        p,
                        'Survey description (optional)',
                        bodyStyle(size: 15, color: p.muted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ---- Questions (drag the handle to reorder) ----
        ReorderableListView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          itemCount: _questions.length,
          onReorder: _reorder,
          proxyDecorator: (child, index, animation) =>
              Material(color: Colors.transparent, child: child),
          itemBuilder: (context, i) {
            final q = _questions[i];
            return Padding(
              key: ValueKey(q.id),
              padding: const EdgeInsets.only(bottom: 16),
              child: _QuestionEditor(
                index: i,
                question: q,
                onDuplicate: () => _duplicateQuestion(q),
                onDelete: () => _deleteQuestion(q),
              ),
            );
          },
        ),

        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: _addQuestion,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add question'),
            style: OutlinedButton.styleFrom(
              foregroundColor: p.brand,
              side: BorderSide(color: p.border),
              backgroundColor: p.surface,
              textStyle: bodyStyle(size: 14.5, weight: FontWeight.w600),
              padding: const EdgeInsets.symmetric(vertical: 18),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ),
        const SizedBox(height: 28),

        // ---- Actions ----
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: _publish,
              icon: const Icon(Icons.public_rounded),
              label: const Text('Publish'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color.fromARGB(255, 35, 24, 245),
                foregroundColor: Colors.white,
                textStyle: bodyStyle(size: 14.5, weight: FontWeight.w600),
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 18,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            OutlinedButton(
              onPressed: _saveDraft,
              style: OutlinedButton.styleFrom(
                foregroundColor: p.ink,
                side: BorderSide(color: p.border),
                textStyle: bodyStyle(size: 14.5, weight: FontWeight.w600),
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 18,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Save draft'),
            ),
          ],
        ),
      ],
    );
  }

  /// Shown after publishing: the link to share with respondents.
  Widget _publishedView(AppPalette p) {
    final link = surveyLink(_code);

    return Container(
      padding: const EdgeInsets.all(32),
      decoration: appCardDecoration(p),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: kGreen.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.check_rounded, color: kGreen, size: 32),
          ),
          const SizedBox(height: 18),
          Text(
            'Survey published!',
            style: displayStyle(size: 24, color: p.ink, letterSpacing: -0.5),
          ),
          const SizedBox(height: 6),
          Text(
            'Share this link with your respondents.',
            style: bodyStyle(size: 14.5, color: p.muted),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
            decoration: BoxDecoration(
              color: p.bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Expanded(
                  child: SelectableText(
                    link,
                    maxLines: 1,
                    style: bodyStyle(size: 14, color: p.ink),
                  ),
                ),
                IconButton(
                  tooltip: 'Copy link',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: link));
                    _snack('Link copied');
                  },
                  icon: Icon(Icons.copy_rounded, size: 20, color: p.brand),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    settings: RouteSettings(name: '/s/$_code'),
                    builder: (_) => RespondentPage(code: _code, showBack: true),
                  ),
                ),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Open respondent page'),
                style: FilledButton.styleFrom(
                  backgroundColor: kPrimary,
                  foregroundColor: Colors.white,
                  textStyle: bodyStyle(size: 14.5, weight: FontWeight.w600),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 18,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              OutlinedButton(
                onPressed: _startNew,
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.ink,
                  side: BorderSide(color: p.border),
                  textStyle: bodyStyle(size: 14.5, weight: FontWeight.w600),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 18,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text('Create another survey'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

InputDecoration _underline(AppPalette p, String hint, TextStyle hintStyle) {
  return InputDecoration(
    isDense: true,
    hintText: hint,
    hintStyle: hintStyle,
    contentPadding: const EdgeInsets.symmetric(vertical: 8),
    enabledBorder: UnderlineInputBorder(
      borderSide: BorderSide(color: p.border),
    ),
    focusedBorder: UnderlineInputBorder(
      borderSide: BorderSide(color: p.brand, width: 2),
    ),
  );
}

// ---------------------------------------------------------------------------
// One question card in the builder
// ---------------------------------------------------------------------------

class _QuestionEditor extends StatefulWidget {
  const _QuestionEditor({
    required this.index,
    required this.question,
    required this.onDuplicate,
    required this.onDelete,
  });

  final int index;
  final Question question;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  State<_QuestionEditor> createState() => _QuestionEditorState();
}

class _QuestionEditorState extends State<_QuestionEditor> {
  late final TextEditingController _text;
  final List<TextEditingController> _opts = [];

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: widget.question.text);
    for (final o in widget.question.options) {
      _opts.add(TextEditingController(text: o));
    }
  }

  @override
  void dispose() {
    _text.dispose();
    for (final c in _opts) {
      c.dispose();
    }
    super.dispose();
  }

  void _changeType(QuestionType t) {
    setState(() {
      final q = widget.question;
      q.type = t;
      // Start choice questions with two options.
      if (t.hasOptions && _opts.isEmpty) {
        for (final label in const ['Option 1', 'Option 2']) {
          q.options.add(label);
          _opts.add(TextEditingController(text: label));
        }
      }
    });
  }

  void _addOption() {
    setState(() {
      final q = widget.question;
      final label = 'Option ${q.options.length + 1}';
      q.options.add(label);
      _opts.add(TextEditingController(text: label));
    });
  }

  void _removeOption(int i) {
    setState(() {
      widget.question.options.removeAt(i);
      final c = _opts.removeAt(i);
      // Dispose after the frame, when the text field no longer uses it.
      WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = AppPalette.of(context);
    final q = widget.question;

    final textField = TextField(
      controller: _text,
      onChanged: (v) => q.text = v,
      cursorColor: p.brand,
      style: bodyStyle(size: 15.5, weight: FontWeight.w600, color: p.ink),
      decoration: _boxField(p, 'Question'),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
      decoration: appCardDecoration(p),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ---- Drag handle and number ----
          Row(
            children: [
              ReorderableDragStartListener(
                index: widget.index,
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      Icons.drag_indicator_rounded,
                      color: p.muted,
                      size: 22,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Question ${widget.index + 1}',
                style: bodyStyle(
                  size: 12.5,
                  weight: FontWeight.w600,
                  color: p.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // ---- Question text and type ----
          LayoutBuilder(
            builder: (context, c) {
              final typeBox = _typeDropdown(p, q);
              if (c.maxWidth >= 560) {
                return Row(
                  children: [
                    Expanded(child: textField),
                    const SizedBox(width: 14),
                    SizedBox(width: 200, child: typeBox),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [textField, const SizedBox(height: 10), typeBox],
              );
            },
          ),
          const SizedBox(height: 16),

          // ---- Options or a preview of the answer ----
          if (q.type.hasOptions) _optionsEditor(p, q) else _preview(p, q),

          // ---- Footer ----
          const SizedBox(height: 8),
          Divider(height: 1, color: p.border),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text('Required', style: bodyStyle(size: 13.5, color: p.muted)),
              const SizedBox(width: 8),
              Switch(
                value: q.isRequired,
                activeTrackColor: kPrimary,
                onChanged: (v) => setState(() => q.isRequired = v),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Duplicate',
                onPressed: widget.onDuplicate,
                icon: Icon(Icons.copy_rounded, size: 20, color: p.muted),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: widget.onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 22,
                  color: p.muted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _typeDropdown(AppPalette p, Question q) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: p.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<QuestionType>(
          value: q.type,
          isExpanded: true,
          dropdownColor: p.surface,
          borderRadius: BorderRadius.circular(12),
          icon: Icon(Icons.keyboard_arrow_down_rounded, color: p.muted),
          items: [
            for (final t in QuestionType.values)
              DropdownMenuItem(
                value: t,
                child: Row(
                  children: [
                    Icon(t.icon, size: 18, color: p.muted),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        t.label,
                        overflow: TextOverflow.ellipsis,
                        style: bodyStyle(size: 14, color: p.ink),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: (t) {
            if (t != null) _changeType(t);
          },
        ),
      ),
    );
  }

  Widget _optionsEditor(AppPalette p, Question q) {
    Widget leading(int i) {
      switch (q.type) {
        case QuestionType.multipleChoice:
          return Icon(Icons.radio_button_unchecked, size: 20, color: p.muted);
        case QuestionType.checkboxes:
          return Icon(
            Icons.check_box_outline_blank_rounded,
            size: 20,
            color: p.muted,
          );
        default:
          return SizedBox(
            width: 20,
            child: Text(
              '${i + 1}.',
              style: bodyStyle(size: 13.5, color: p.muted),
            ),
          );
      }
    }

    return Column(
      children: [
        for (var i = 0; i < _opts.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                leading(i),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _opts[i],
                    onChanged: (v) => q.options[i] = v,
                    cursorColor: p.brand,
                    style: bodyStyle(size: 14.5, color: p.ink),
                    decoration: _underline(
                      p,
                      'Option ${i + 1}',
                      bodyStyle(size: 14.5, color: p.muted),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Remove option',
                  onPressed: _opts.length > 1 ? () => _removeOption(i) : null,
                  icon: Icon(Icons.close_rounded, size: 18, color: p.muted),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _addOption,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add option'),
            style: TextButton.styleFrom(
              foregroundColor: p.brand,
              textStyle: bodyStyle(size: 13.5, weight: FontWeight.w600),
            ),
          ),
        ),
      ],
    );
  }

  /// Gray hint of what the respondent will see for the other types.
  Widget _preview(AppPalette p, Question q) {
    final hint = bodyStyle(size: 14, color: p.muted);

    switch (q.type) {
      case QuestionType.shortText:
        return _previewLine(p, 'Short answer text');
      case QuestionType.paragraph:
        return _previewLine(p, 'Long answer text');
      case QuestionType.rating:
        return Row(
          children: [
            for (var n = 0; n < 5; n++)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Icon(
                  Icons.star_outline_rounded,
                  size: 28,
                  color: p.muted,
                ),
              ),
          ],
        );
      case QuestionType.yesNo:
        return Row(
          children: [
            for (final label in const ['Yes', 'No'])
              Container(
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.border),
                ),
                child: Text(label, style: hint),
              ),
          ],
        );
      case QuestionType.date:
        return Row(
          children: [
            Icon(Icons.event_rounded, size: 20, color: p.muted),
            const SizedBox(width: 10),
            Text('Month, day, year', style: hint),
          ],
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _previewLine(AppPalette p, String text) {
    return Container(
      width: 320,
      padding: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: p.border)),
      ),
      child: Text(text, style: bodyStyle(size: 14, color: p.muted)),
    );
  }
}

InputDecoration _boxField(AppPalette p, String hint) {
  OutlineInputBorder border(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c),
  );

  return InputDecoration(
    hintText: hint,
    hintStyle: bodyStyle(size: 15, color: p.muted),
    filled: true,
    fillColor: p.bg,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: border(p.border),
    enabledBorder: border(p.border),
    focusedBorder: border(p.brand),
  );
}
