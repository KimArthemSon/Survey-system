import 'dart:math';

import 'package:flutter/material.dart';

// ---------------------------------------------------------------------------
// Question types
// ---------------------------------------------------------------------------

enum QuestionType {
  shortText,
  paragraph,
  multipleChoice,
  checkboxes,
  dropdown,
  rating,
  yesNo,
  date,
}

extension QuestionTypeInfo on QuestionType {
  String get label => switch (this) {
    QuestionType.shortText => 'Short answer',
    QuestionType.paragraph => 'Paragraph',
    QuestionType.multipleChoice => 'Multiple choice',
    QuestionType.checkboxes => 'Checkboxes',
    QuestionType.dropdown => 'Dropdown',
    QuestionType.rating => 'Rating (1-5)',
    QuestionType.yesNo => 'Yes / No',
    QuestionType.date => 'Date',
  };

  IconData get icon => switch (this) {
    QuestionType.shortText => Icons.short_text_rounded,
    QuestionType.paragraph => Icons.notes_rounded,
    QuestionType.multipleChoice => Icons.radio_button_checked_rounded,
    QuestionType.checkboxes => Icons.check_box_outlined,
    QuestionType.dropdown => Icons.arrow_drop_down_circle_outlined,
    QuestionType.rating => Icons.star_outline_rounded,
    QuestionType.yesNo => Icons.toggle_on_outlined,
    QuestionType.date => Icons.event_rounded,
  };

  /// True for types where the admin writes the answer choices.
  bool get hasOptions =>
      this == QuestionType.multipleChoice ||
      this == QuestionType.checkboxes ||
      this == QuestionType.dropdown;
}

// ---------------------------------------------------------------------------
// Question and survey
// ---------------------------------------------------------------------------

class Question {
  Question({
    required this.id,
    this.type = QuestionType.shortText,
    this.text = '',
    this.isRequired = false,
    List<String>? options,
  }) : options = options ?? <String>[];

  final String id;
  QuestionType type;
  String text;
  bool isRequired;
  final List<String> options;

  /// A new question with the same content and a new id.
  Question copy() => Question(
    id: newId(),
    type: type,
    text: text,
    isRequired: isRequired,
    options: [...options],
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'type': type.name,
    'text': text,
    'required': isRequired,
    'options': options,
  };

  factory Question.fromJson(Map<String, dynamic> j) => Question(
    id: j['id'] as String,
    type: QuestionType.values.byName(j['type'] as String),
    text: j['text'] as String,
    isRequired: j['required'] as bool,
    options: List<String>.from(j['options'] as List),
  );
}

class Survey {
  Survey({
    required this.code,
    this.title = '',
    this.description = '',
    List<Question>? questions,
    this.published = false,
  }) : questions = questions ?? <Question>[];

  /// Short code used in the respondent link, for example "k7m2xq".
  final String code;
  String title;
  String description;
  final List<Question> questions;
  bool published;

  Map<String, dynamic> toJson() => {
    'code': code,
    'title': title,
    'description': description,
    'published': published,
    'questions': [for (final q in questions) q.toJson()],
  };

  factory Survey.fromJson(Map<String, dynamic> j) => Survey(
    code: j['code'] as String,
    title: j['title'] as String,
    description: j['description'] as String,
    published: j['published'] as bool,
    questions: [
      for (final q in j['questions'] as List)
        Question.fromJson(q as Map<String, dynamic>),
    ],
  );
}

// ---------------------------------------------------------------------------
// Helpers
// ---------------------------------------------------------------------------

final _rng = Random();

/// Unique id for a question.
String newId() =>
    '${DateTime.now().microsecondsSinceEpoch}${_rng.nextInt(9999)}';

/// Short random code for the respondent link (no look-alike characters).
String generateSurveyCode() {
  const chars = 'abcdefghjkmnpqrstuvwxyz23456789';
  return List.generate(6, (_) => chars[_rng.nextInt(chars.length)]).join();
}

/// Full link shown after publishing, for example
/// http://localhost:5000/#/s/k7m2xq
String surveyLink(String code) {
  try {
    return '${Uri.base.origin}/#/s/$code';
  } catch (_) {
    return '/#/s/$code';
  }
}

// ---------------------------------------------------------------------------
// Storage (temporary)
// ---------------------------------------------------------------------------

/// Keeps surveys and responses in memory so you can try the whole flow.
/// Everything is lost when the page is refreshed, and a link opened in
/// another tab or device will not find the survey.
///
/// TODO: replace each method with a call to your Laravel API
///   save()          -> POST/PUT /api/surveys
///   find()          -> GET  /api/surveys/{code}   (public, no login)
///   submit()        -> POST /api/surveys/{code}/responses  (public)
///   responseCount() -> GET  /api/surveys/{code}/responses/count
class SurveyStore {
  SurveyStore._();

  static final Map<String, Survey> _surveys = {};
  static final Map<String, List<Map<String, Object?>>> _responses = {};

  static void save(Survey s) {
    // Stored as a copy, so later edits in the builder don't change it.
    _surveys[s.code] = Survey.fromJson(s.toJson());
  }

  static Survey? find(String code) => _surveys[code];

  static void submit(String code, Map<String, Object?> answers) {
    _responses.putIfAbsent(code, () => []).add(Map.of(answers));
  }

  static int responseCount(String code) => _responses[code]?.length ?? 0;
}
