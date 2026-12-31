import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdu_health_capital/hcq.dart';
import 'package:sdu_health_capital/main.dart';
import 'package:sdu_health_capital/types.dart';

Future<void> tap(WidgetTester t, String label) async {
  await t.tap(find.text(label));
  await t.pumpAndSettle();
}

Widget editor(
  Data answers, {
  int page = 0,
  bool reviewing = false,
  ValueChanged<Data>? save,
}) => MaterialApp(
  home: HcqEditor(
    onDraft: save,
    draft: {'page': page, 'reviewing': reviewing, 'answers': answers},
  ),
);

void main() {
  final complete = <String, dynamic>{
    for (final q in hcqSections.first.items)
      if (q.id != '1.1')
        q.id: q.numeric
            ? '42'
            : {
                'selected': [0],
              },
  };

  testWidgets(
    'Return or dismiss finds the first blank, skip leaves blanks untouched',
    (t) async {
      await t.binding.setSurfaceSize(const Size(320, 568));
      addTearDown(() => t.binding.setSurfaceSize(null));
      Data? saved;
      await t.pumpWidget(
        editor(
          {...complete}
            ..remove('1.3')
            ..remove('1.6'),
          save: (v) => saved = v,
        ),
      );
      await t.ensureVisible(find.textContaining('1.9 ·'));
      await t.pumpAndSettle();
      await tap(t, 'Next section');
      expect(find.text('2 unanswered questions'), findsOneWidget);
      await tap(t, 'Answer questions');
      expect(find.textContaining('1.3 ·').hitTestable(), findsOneWidget);
      await tap(t, '25-34');
      await tap(t, 'Next section');
      expect(find.text('One unanswered question'), findsOneWidget);
      await t.tapAt(const Offset(4, 4));
      await t.pumpAndSettle();
      expect(find.textContaining('1.6 ·').hitTestable(), findsOneWidget);
      await tap(t, 'Next section');
      await tap(t, 'Skip this question');
      expect(saved!['page'], 1);
      expect(saved!['answers']['1.6'], isNull);
      expect(saved!['answers']['1.3']['selected'], [1]);
      await tap(t, 'Back');
      expect(find.byType(AlertDialog), findsNothing);
      expect(saved!['page'], 0);
    },
  );

  testWidgets('Optional ID alone does not prompt', (t) async {
    await t.pumpWidget(editor(complete));
    await tap(t, 'Next section');
    expect(find.textContaining('2/6 ·'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  for (final page in [0, hcqSections.length - 1]) {
    testWidgets('Review from section ${page + 1} requires an explicit skip', (
      t,
    ) async {
      await t.pumpWidget(editor({}, page: page, reviewing: page == 0));
      await tap(t, 'Review answers');
      expect(find.byType(AlertDialog), findsOneWidget);
      await tap(t, 'Skip remaining questions');
      expect(find.text('Review your responses'), findsOneWidget);
    });
  }
}
