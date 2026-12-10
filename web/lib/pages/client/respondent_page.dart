import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import '../sticker_logo.dart';
import '../../models/survey_models.dart';

// The respondent page is public and always uses the light look.
const _p = AppPalette.light;

/// Public page opened from the survey link (/#/s/<code>). No login needed.
/// Shows the questions, checks the required ones and saves the answers.
class RespondentPage extends StatefulWidget {
  const RespondentPage({super.key, required this.code, this.showBack = false});

  /// Code from the link, for example "k7m2xq".
  final String code;

  /// Shows a "Back" button (used when opened from the admin builder).
  final bool showBack;

  @override
  State<RespondentPage> createState() => _RespondentPageState();
}

class _RespondentPageState extends State<RespondentPage> {
  // Answers by question id: String, List<String> or int.
  final Map<String, Object?> _answers = {};
  final Set<String> _missing = {};
  bool _submitted = false;
  double _zoom = 1.0; // 1.0 = 100%
  int _formKey = 0; // changes to clear the text fields

  Survey? get _survey {
    final s = SurveyStore.find(widget.code);
    return (s != null && s.published) ? s : null;
  }

  // -------------------------------------------------------------- Actions

  bool _isAnswered(Question q) {
    final v = _answers[q.id];
    if (v == null) return false;
    if (v is String) return v.trim().isNotEmpty;
    if (v is List) return v.isNotEmpty;
    if (v is int) return v > 0;
    return true;
  }

  void _set(Question q, Object? value) {
    _answers[q.id] = value;
    if (_missing.remove(q.id)) setState(() {});
  }

  void _submit(Survey s) {
    final missing = <String>{
      for (final q in s.questions)
        if (q.isRequired && !_isAnswered(q)) q.id,
    };

    if (missing.isNotEmpty) {
      setState(() {
        _missing
          ..clear()
          ..addAll(missing);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please answer all required questions.')),
      );
      return;
    }

    // TODO: send the answers to your Laravel API instead.
    SurveyStore.submit(s.code, _answers);
    setState(() {
      _missing.clear();
      _submitted = true;
    });
  }

  void _reset() {
    setState(() {
      _answers.clear();
      _missing.clear();
      _submitted = false;
      _formKey++;
    });
  }

  Future<void> _pickDate(Question q) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (d == null || !mounted) return;
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    setState(() {
      _answers[q.id] = '${d.year}-$mm-$dd';
      _missing.remove(q.id);
    });
  }

  // ------------------------------------------------------------------ UI

  @override
  Widget build(BuildContext context) {
    final survey = _survey;

    return Scaffold(
      backgroundColor: _p.bg,
      // Ctrl + mouse wheel zooms: text and width grow with the zoom level.
      body: CtrlWheelZoom(
        zoom: _zoom,
        onChanged: (z) => setState(() => _zoom = z),
        builder: (context, physics) => withZoom(
          context,
          _zoom,
          SafeArea(
            child: SingleChildScrollView(
              physics: physics,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: 680 * _zoom),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _topBar(),
                      const SizedBox(height: 20),
                      if (survey == null)
                        _unavailable()
                      else if (_submitted)
                        _thanks()
                      else
                        KeyedSubtree(
                          key: ValueKey(_formKey),
                          child: _form(survey),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Row(
      children: [
        const StickerLogo(size: 32, fontSize: 15),
        const Spacer(),
        if (widget.showBack)
          TextButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, size: 18),
            label: const Text('Back'),
            style: TextButton.styleFrom(
              foregroundColor: _p.muted,
              textStyle: bodyStyle(size: 14, weight: FontWeight.w600),
            ),
          ),
      ],
    );
  }

  Widget _unavailable() {
    return Container(
      padding: const EdgeInsets.all(36),
      decoration: appCardDecoration(_p),
      child: Column(
        children: [
          Icon(Icons.link_off_rounded, size: 44, color: _p.muted),
          const SizedBox(height: 14),
          Text(
            'Survey not available',
            style: displayStyle(size: 22, color: _p.ink, letterSpacing: -0.4),
          ),
          const SizedBox(height: 6),
          Text(
            'This link is invalid, or the survey is not published.',
            textAlign: TextAlign.center,
            style: bodyStyle(size: 14.5, color: _p.muted),
          ),
        ],
      ),
    );
  }

  Widget _thanks() {
    return Container(
      padding: const EdgeInsets.all(36),
      decoration: appCardDecoration(_p),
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
            'Thank you!',
            style: displayStyle(size: 26, color: _p.ink, letterSpacing: -0.5),
          ),
          const SizedBox(height: 6),
          Text(
            'Your response has been recorded.',
            style: bodyStyle(size: 15, color: _p.muted),
          ),
          const SizedBox(height: 22),
          TextButton(
            onPressed: _reset,
            style: TextButton.styleFrom(
              foregroundColor: kPrimary,
              textStyle: bodyStyle(size: 14.5, weight: FontWeight.w600),
            ),
            child: const Text('Submit another response'),
          ),
        ],
      ),
    );
  }

  Widget _form(Survey s) {
    final hasRequired = s.questions.any((q) => q.isRequired);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ---- Header ----
        Container(
          decoration: appCardDecoration(_p),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const GradientBar(),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      s.title,
                      style: displayStyle(
                        size: 28,
                        color: _p.ink,
                        height: 1.25,
                        letterSpacing: -0.7,
                      ),
                    ),
                    if (s.description.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        s.description,
                        style: bodyStyle(
                          size: 15,
                          height: 1.55,
                          color: _p.muted,
                        ),
                      ),
                    ],
                    if (hasRequired) ...[
                      const SizedBox(height: 14),
                      Text(
                        '* Required',
                        style: bodyStyle(size: 13, color: kRed),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ---- Questions ----
        for (final q in s.questions)
          Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: _questionCard(q),
          ),
        const SizedBox(height: 4),

        // ---- Buttons ----
        Row(
          children: [
            FilledButton(
              onPressed: () => _submit(s),
              style: FilledButton.styleFrom(
                backgroundColor: kPrimary,
                foregroundColor: Colors.white,
                textStyle: bodyStyle(size: 15, weight: FontWeight.w600),
                padding: const EdgeInsets.symmetric(
                  horizontal: 32,
                  vertical: 18,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Submit'),
            ),
            const SizedBox(width: 12),
            TextButton(
              onPressed: _reset,
              style: TextButton.styleFrom(
                foregroundColor: _p.muted,
                textStyle: bodyStyle(size: 14.5, weight: FontWeight.w500),
              ),
              child: const Text('Clear form'),
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _questionCard(Question q) {
    final missing = _missing.contains(q.id);

    return Container(
      padding: const EdgeInsets.all(22),
      decoration: appCardDecoration(_p, borderColor: missing ? kRed : null),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(text: q.text),
                if (q.isRequired)
                  const TextSpan(
                    text: ' *',
                    style: TextStyle(color: kRed),
                  ),
              ],
            ),
            style: bodyStyle(
              size: 16,
              weight: FontWeight.w600,
              color: _p.ink,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          _input(q),
          if (missing) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.error_outline_rounded, size: 16, color: kRed),
                const SizedBox(width: 6),
                Text(
                  'This question is required',
                  style: bodyStyle(size: 13, color: kRed),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _input(Question q) {
    switch (q.type) {
      case QuestionType.shortText:
        return TextField(
          onChanged: (v) => _set(q, v),
          cursorColor: kPrimary,
          style: bodyStyle(size: 15, color: _p.ink),
          decoration: _fieldDecoration('Your answer'),
        );

      case QuestionType.paragraph:
        return TextField(
          onChanged: (v) => _set(q, v),
          cursorColor: kPrimary,
          minLines: 4,
          maxLines: 8,
          style: bodyStyle(size: 15, color: _p.ink),
          decoration: _fieldDecoration('Your answer'),
        );

      case QuestionType.multipleChoice:
        return _choices(q, q.options, multi: false);

      case QuestionType.yesNo:
        return _choices(q, const ['Yes', 'No'], multi: false);

      case QuestionType.checkboxes:
        return _choices(q, q.options, multi: true);

      case QuestionType.dropdown:
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: _p.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _p.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _answers[q.id] as String?,
              isExpanded: true,
              dropdownColor: _p.surface,
              borderRadius: BorderRadius.circular(12),
              hint: Text(
                'Choose an answer',
                style: bodyStyle(size: 15, color: _p.muted),
              ),
              items: [
                for (final o in q.options)
                  DropdownMenuItem(
                    value: o,
                    child: Text(o, style: bodyStyle(size: 15, color: _p.ink)),
                  ),
              ],
              onChanged: (v) => setState(() {
                _answers[q.id] = v;
                _missing.remove(q.id);
              }),
            ),
          ),
        );

      case QuestionType.rating:
        final value = (_answers[q.id] as int?) ?? 0;
        return Row(
          children: [
            for (var n = 1; n <= 5; n++)
              IconButton(
                tooltip: '$n',
                onPressed: () => setState(() {
                  _answers[q.id] = n;
                  _missing.remove(q.id);
                }),
                icon: Icon(
                  n <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 34,
                  color: n <= value ? kAmber : _p.muted,
                ),
              ),
            if (value > 0)
              Padding(
                padding: const EdgeInsets.only(left: 8),
                child: Text(
                  '$value / 5',
                  style: bodyStyle(size: 14, color: _p.muted),
                ),
              ),
          ],
        );

      case QuestionType.date:
        final picked = _answers[q.id] as String?;
        return Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: () => _pickDate(q),
            icon: const Icon(Icons.event_rounded, size: 20),
            label: Text(picked ?? 'Pick a date'),
            style: OutlinedButton.styleFrom(
              foregroundColor: picked == null ? _p.muted : _p.ink,
              side: BorderSide(color: _p.border),
              backgroundColor: _p.bg,
              textStyle: bodyStyle(size: 15),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
    }
  }

  /// Radio-style (one answer) or checkbox-style (many answers) options.
  Widget _choices(Question q, List<String> options, {required bool multi}) {
    final current = _answers[q.id];

    return Column(
      children: [
        for (final o in options)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _ChoiceTile(
              label: o,
              multi: multi,
              selected: multi
                  ? ((current as List<String>?) ?? const <String>[]).contains(o)
                  : current == o,
              onTap: () => setState(() {
                if (multi) {
                  final list = [...((current as List<String>?) ?? <String>[])];
                  list.contains(o) ? list.remove(o) : list.add(o);
                  _answers[q.id] = list;
                } else {
                  _answers[q.id] = o;
                }
                _missing.remove(q.id);
              }),
            ),
          ),
      ],
    );
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({
    required this.label,
    required this.selected,
    required this.multi,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool multi;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final IconData icon = multi
        ? (selected
              ? Icons.check_box_rounded
              : Icons.check_box_outline_blank_rounded)
        : (selected
              ? Icons.radio_button_checked_rounded
              : Icons.radio_button_unchecked_rounded);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? kPrimary.withValues(alpha: 0.08) : null,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? kPrimary : _p.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 22, color: selected ? kPrimary : _p.muted),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: bodyStyle(size: 15, color: _p.ink)),
            ),
          ],
        ),
      ),
    );
  }
}

InputDecoration _fieldDecoration(String hint) {
  OutlineInputBorder border(Color c) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: c),
  );

  return InputDecoration(
    hintText: hint,
    hintStyle: bodyStyle(size: 15, color: _p.muted),
    filled: true,
    fillColor: _p.bg,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    border: border(_p.border),
    enabledBorder: border(_p.border),
    focusedBorder: border(kPrimary),
  );
}
