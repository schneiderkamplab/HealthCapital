import 'package:twelve_cdt/response_history.dart';

import 'package:twelve_cdt/language.dart';

import 'types.dart';

part 'hcq_instrument.dart';

const hcqVersion = 'HCQ-2026-1829250-s001-en-v1';

class HcqSection {
  const HcqSection(this._title, this._intro, this.items);
  final String _title, _intro;
  HcqSection withItems(List<HcqItem> ordered) =>
      HcqSection(_title, _intro, ordered);
  int get index => int.parse(items.first.id.split('.').first) - 1;
  String get title => wordingFor('section.$index', _title);
  String get intro => wordingFor('intro.$index', _intro);
  final List<HcqItem> items;
}

class HcqItem {
  const HcqItem(
    this.id,
    this._label,
    this._options, {
    this.multiple = false,
    this.other,
  });
  final String id, _label;
  final List<String> _options;
  String get label => wordingFor('q.$id', _label);
  List<String> get options => [
    for (final (i, option) in _options.indexed) wordingFor('o.$id.$i', option),
  ];
  final bool multiple;
  final int? other;
  bool get numeric => _options.isEmpty && id != '1.1';
  bool get count => id == '2.5' || id == '2.6';

  bool valid(dynamic answer) {
    if (_options.isEmpty) {
      if (answer is! String || answer.trim().isEmpty || answer.length > 100) {
        return false;
      }
      if (!numeric) return true;
      if (count) return RegExp(r'^\d{1,6}$').hasMatch(answer);
      return RegExp(r'^\d{1,6}([.,]\d{1,4})?$').hasMatch(answer) &&
          double.parse(answer.replaceAll(',', '.')) > 0;
    }
    if (answer is! Data ||
        answer.keys.any((key) => key != 'selected' && key != 'other')) {
      return false;
    }
    final picks = answer['selected'];
    if (picks is! List ||
        picks.isEmpty ||
        picks.length > options.length ||
        (!multiple && picks.length != 1)) {
      return false;
    }
    if (picks.any((n) => n is! int || n < 0 || n >= _options.length) ||
        picks.toSet().length != picks.length) {
      return false;
    }
    if (answer.containsKey('other')) {
      final detail = answer['other'];
      if (other == null ||
          !picks.contains(other) ||
          detail is! String ||
          detail.length > 500) {
        return false;
      }
    }
    return true;
  }

  String describe(dynamic answer) {
    if (answer is String) return answer;
    return [
      for (final int i in answer['selected'])
        if (i == other && (answer['other'] ?? '').isNotEmpty)
          "${options[i]} — ${answer['other']}"
        else
          options[i],
    ].join('\n');
  }
}

final hcqQuestions = {
  for (final section in hcqSections)
    for (final question in section.items) question.id: question,
};

bool validHcq(Data values) {
  final answers = values['answers'];
  if (values.containsKey('history') &&
      !validHistory(
        values['history'],
        drawing: false,
        check: (key, v) =>
            hcqQuestions.containsKey(key) &&
            (v == null || hcqQuestions[key]!.valid(v)),
      )) {
    return false;
  }
  return values.length == (values.containsKey('history') ? 3 : 2) &&
      values['instrument'] == hcqVersion &&
      answers is Data &&
      answers.keys.any((key) => key != '1.1') &&
      answers.entries.every((e) => hcqQuestions[e.key]?.valid(e.value) == true);
}
