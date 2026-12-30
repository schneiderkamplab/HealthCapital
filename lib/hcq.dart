import 'package:twelve_cdt/response_history.dart';

import 'types.dart';

part 'hcq_instrument.dart';

const hcqVersion = 'HCQ-2026-1829250-s001-en-v1';

class HcqSection {
  const HcqSection(this.title, this.intro, this.items);
  final String title, intro;
  final List<HcqItem> items;
}

class HcqItem {
  const HcqItem(
    this.id,
    this.label,
    this.options, {
    this.multiple = false,
    this.other,
  });
  final String id, label;
  final List<String> options;
  final bool multiple;
  final int? other;
  bool get numeric => options.isEmpty && id != '1.1';
  bool get count => id == '2.5' || id == '2.6';

  bool valid(dynamic answer) {
    if (options.isEmpty) {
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
    if (picks.any((n) => n is! int || n < 0 || n >= options.length) ||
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
