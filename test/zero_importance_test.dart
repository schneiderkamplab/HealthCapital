import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twelve_cdt/editor.dart' show DrawingReport, PriorityEditor;
import 'package:twelve_cdt/outlines.dart' show shapeArea;
import 'package:twelve_cdt/priorities.dart';
import 'package:sdu_health_capital/reflection.dart';
import 'package:sdu_health_capital/resource_guide.dart';
import 'package:sdu_health_capital/study.dart';
import 'package:sdu_health_capital/types.dart';

import 'study_test.dart' show link, drawing;

void main() {
  final chip = find.byKey(const ValueKey('not-important'));
  test(
    'Partial export and remaining topics distinguish explicit 0 from blank',
    () {
      final answers = List<Data?>.filled(12, null)..[0] = noImportance;
      final record = {...drawing, 'circles': answers};
      expect(canShare(record), isTrue);
      final out = jsonDecode(
        Submission.prepare(link, [record]).json,
      )['records'].single;
      expect(out['instrument'], explicitZeroVersion);
      expect(out['circles'][0], noImportance);
      expect(out['circles'][1], isNull);
      expect(shapeArea(out['circles'][0]), 0);
      expect(validShape({'notImportant': true, 'area': 1}), isFalse);
      expect(validShape({...noImportance, 'r': 5}), isFalse);
      answers[2] = {'x': 0, 'y': 0, 'r': 5};
      expect(rankResources(answers).single.share, 1);
      final facts = summaries(record);
      expect(facts.first, contains('0% area'));
      expect(ResourceGuide(facts).topics, [1, 3, 4, 5, 6, 7, 8, 9, 10, 11]);
    },
  );
  testWidgets('All zero is complete and has no invented top priority', (
    t,
  ) async {
    final answers = List<Data>.filled(12, noImportance);
    expect(validDrawing({'circles': answers, 'note': ''}), isTrue);
    expect(rankResources(answers), isEmpty);
    final facts = summaries({...drawing, 'circles': answers});
    expect(facts, hasLength(12));
    expect(ResourceGuide(facts).available, isFalse);
    await t.pumpWidget(
      MaterialApp(home: Scaffold(body: DrawingReport(answers, false))),
    );
    expect(find.text('Not important to me · 0%'), findsOneWidget);
    expect(find.textContaining('Partial drawing'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
  testWidgets(
    'Zero is reversible, recorded, resumable and replaceable by a circle',
    (t) async {
      Data? last;
      Future<void> start(Data? d) async {
        await t.pumpWidget(
          MaterialApp(
            home: PriorityEditor(
              key: UniqueKey(),
              it: false,
              draft: d,
              onDraft: (v) => last = v,
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      await start(null);
      await t.tap(chip);
      await t.pumpAndSettle();
      expect(last!['circles'][0], noImportance);
      await start(jsonDecode(jsonEncode(last)));
      expect(t.widget<FilterChip>(chip).selected, isTrue);
      await t.tap(chip);
      await t.pumpAndSettle();
      expect(last!['circles'][0], isNull);
      await t.tap(chip);
      await t.pumpAndSettle();
      await t.tap(find.byType(Slider));
      await t.pumpAndSettle();
      expect(shapeArea(last!['circles'][0]), greaterThan(0));
      await t.tap(chip);
      await t.pumpAndSettle();
      expect(last!['history']['events'].map((e) => e['action']), [
        'notImportant',
        'clear',
        'notImportant',
        'draw',
        'notImportant',
      ]);
      expect(find.text('12-CDT · 1 / 12'), findsOneWidget);
    },
  );
  testWidgets('Italian full screen supports 12 zero answers and auto-review', (
    t,
  ) async {
    await t.pumpWidget(
      const MaterialApp(
        home: PriorityEditor(
          it: true,
          initialAutoAdvance: true,
          initialFreehand: true,
        ),
      ),
    );
    await t.tap(find.byTooltip('Schermo intero'));
    await t.pumpAndSettle();
    for (var i = 0; i < 12; i++) {
      expect(find.text('Non è importante per me'), findsOneWidget);
      await t.tap(chip);
      await t.pump(const Duration(milliseconds: 750));
      await t.pumpAndSettle();
    }
    expect(find.text('Non è importante per me · 0%'), findsOneWidget);
  });
}
