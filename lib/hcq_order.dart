import 'dart:math';

import 'hcq.dart';
import 'types.dart';

/// Display order only. Answer values and history use canonical question IDs and
/// option indices regardless of the presentation language or order.
class HcqOrder {
  HcqOrder._(this.sections, this.choices, this.custom);
  final List<HcqSection> sections;
  final Map<String, List<int>> choices;
  final bool custom;

  factory HcqOrder.create({
    bool shuffleSections = false,
    bool shuffleQuestions = false,
    bool shuffleOptions = false,
    Random? random,
  }) {
    final sections = [...hcqSections];
    if (shuffleSections) sections.shuffle(random);
    final choices = <String, List<int>>{};
    final ordered = <HcqSection>[];
    for (final section in sections) {
      final items = [...section.items];
      if (shuffleQuestions) items.shuffle(random);
      ordered.add(section.withItems(items));
      for (final item in items) {
        final indices = List.generate(item.options.length, (i) => i);
        if (shuffleOptions) indices.shuffle(random);
        if (indices.isNotEmpty) choices[item.id] = indices;
      }
    }
    return HcqOrder._(
      ordered,
      choices,
      shuffleSections || shuffleQuestions || shuffleOptions,
    );
  }

  String number(int page, HcqItem item) =>
      '${page + 1}.${sections[page].items.indexOf(item) + 1}';

  Data get metadata => {
    if (custom)
      'questionnaireOrder': {
        'sections': [
          for (final section in sections) [for (final q in section.items) q.id],
        ],
        'options': choices,
      },
  };

  factory HcqOrder.restore(Data entry) {
    final saved = entry['questionnaireOrder'];
    if (saved == null) return HcqOrder.create();
    const invalid = FormatException('Invalid questionnaire order');
    if (saved is! Data ||
        saved['sections'] is! List ||
        saved['options'] is! Data) {
      throw invalid;
    }
    final options = saved['options'] as Data;
    final remaining = {...hcqSections};
    final sections = <HcqSection>[];
    final choices = <String, List<int>>{};
    for (final ids in saved['sections'] as List) {
      if (ids is! List || ids.isEmpty || ids.toSet().length != ids.length) {
        throw invalid;
      }
      final section = remaining
          .where((s) => s.items.any((q) => q.id == ids.first))
          .firstOrNull;
      if (section == null ||
          section.items.length != ids.length ||
          !section.items.every((q) => ids.contains(q.id))) {
        throw invalid;
      }
      remaining.remove(section);
      sections.add(
        section.withItems([for (final id in ids) hcqQuestions[id]!]),
      );
      for (final item in section.items) {
        final count = item.options.length;
        if (count == 0) continue;
        final indices = options[item.id];
        if (indices is! List ||
            indices.length != count ||
            indices.toSet().length != count ||
            indices.any((i) => i is! int || i < 0 || i >= count)) {
          throw invalid;
        }
        choices[item.id] = List<int>.from(indices);
      }
    }
    if (remaining.isNotEmpty || choices.length != options.length) throw invalid;
    return HcqOrder._(sections, choices, true);
  }
}
