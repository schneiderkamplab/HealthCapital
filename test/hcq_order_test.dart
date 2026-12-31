import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sdu_health_capital/drawing_settings.dart';
import 'package:sdu_health_capital/hcq.dart';
import 'package:sdu_health_capital/hcq_order.dart';
import 'package:sdu_health_capital/main.dart';
import 'package:sdu_health_capital/response_book.dart';
import 'package:sdu_health_capital/study.dart';
import 'package:sdu_health_capital/types.dart';

import 'health_test.dart' show Memory;
import 'study_test.dart' show form, link;

void main() {
  test(
    'All eight combinations are independent and round-trip through the archive',
    () async {
      for (var flags = 0; flags < 8; flags++) {
        final order = HcqOrder.create(
          shuffleSections: flags & 1 != 0,
          shuffleQuestions: flags & 2 != 0,
          shuffleOptions: flags & 4 != 0,
          random: Random(42),
        );
        expect(
          order.sections.map((s) => s.index).toList().join(),
          flags & 1 == 0 ? '012345' : isNot('012345'),
        );
        expect(
          order.sections.any(
            (s) =>
                s.items.first.id != hcqSections[s.index].items.first.id ||
                s.items.last.id != hcqSections[s.index].items.last.id,
          ),
          flags & 2 != 0,
        );
        expect(order.choices.values.any((v) => v[0] != 0), flags & 4 != 0);
        final entry = <String, dynamic>{...form, ...order.metadata};
        final upload = Submission.prepare(link, [entry]);
        expect(upload.json.contains('questionnaireOrder'), flags != 0);
        expect(upload.json, isNot(contains('PRIVATE_')));
        final vault = Memory();
        await ResponseBook(vault).finish([entry], upload, false);
        final book = ResponseBook(vault);
        await book.load(false);
        final restored = book.switchTo(book.archive.single, false).single;
        expect(HcqOrder.restore(restored).metadata, order.metadata);
        expect(restored['answers'], form['answers']);
      }
    },
  );
  test('Reject duplicate indices and unknown IDs', () {
    final data = jsonDecode(
      jsonEncode(HcqOrder.create(shuffleOptions: true).metadata),
    ) as Data;
    data['questionnaireOrder']['options']['1.2'] = [0, 0, 1];
    expect(() => HcqOrder.restore(data), throwsFormatException);
    data['questionnaireOrder']['options']['1.2'] = [0, 1, 2];
    data['questionnaireOrder']['sections'][0][0] = 'unknown';
    expect(() => HcqOrder.restore(data), throwsFormatException);
  });
  testWidgets(
    'Switches default off, save independently and preserve the canonical answer on reopening',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final defaults = DrawingSettings.read(prefs);
      expect(
        [
          defaults.shuffleSections,
          defaults.shuffleQuestions,
          defaults.shuffleOptions,
        ],
        [false, false, false],
      );
      final v = Memory();
      await t.pumpWidget(HealthCapital(vault: v));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Settings'));
      await t.pumpAndSettle();
      Future<void> tap(String text) async {
        final f = find.text(text);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await tap('Randomize answers within questions');
      await tap('Save');
      expect(DrawingSettings.read(prefs).shuffleOptions, true);
      await tap('Start questionnaire');
      final order = HcqOrder.restore(v.saved.single);
      expect(order.custom, true);
      final index = order.choices['1.2']!.first;
      await tap(hcqQuestions['1.2']!.options[index]);
      expect(v.saved.single['answers']['1.2']['selected'], [index]);
      await DrawingSettings().save();
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(HealthCapital(vault: v));
      await t.pumpAndSettle();
      await tap('Resume questionnaire');
      expect(HcqOrder.restore(v.saved.single).metadata, order.metadata);
      expect(
        t
            .widget<RadioListTile<int>>(find.byType(RadioListTile<int>).first)
            .value,
        index,
      );
    },
  );
}
