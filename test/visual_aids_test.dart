import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdu_health_capital/hcq.dart';
import 'package:twelve_cdt/editor.dart' show PriorityEditor;
import 'package:twelve_cdt/hcq_art.dart';
import 'package:twelve_cdt/priorities.dart';

void main() {
  testWidgets(
    'Each HCQ section has an illustrated heading at large text sizes',
    (t) async {
      for (final (i, section) in hcqSections.indexed) {
        await t.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(2)),
                child: SizedBox(
                  width: 288,
                  child: SingleChildScrollView(
                    child: HcqHeading(
                      section: i,
                      title: section.title,
                      style: const TextStyle(fontSize: 24),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await t.ensureVisible(find.text(section.title));
        expect(find.text(section.title), findsOneWidget);
        expect(t.widget<HcqArt>(find.byType(HcqArt)).section, i);
        expect(t.takeException(), isNull);
      }
    },
  );
  testWidgets(
    'All 12 examples can be opened from the list without changing the drawing',
    (t) async {
      t.view.physicalSize = const Size(360, 780);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const MaterialApp(home: PriorityEditor(it: false)));
      await t.tap(find.byType(Slider));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('All 12 resources'));
      await t.pumpAndSettle();
      for (final (i, r) in healthResources.indexed) {
        final b = find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byTooltip('Explain ${r.$1}'),
        );
        await t.scrollUntilVisible(
          b,
          120,
          scrollable: find
              .descendant(
                of: find.byType(BottomSheet),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await t.pumpAndSettle();
        await t.tap(b);
        await t.pumpAndSettle();
        expect(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text(r.$1),
          ),
          findsOneWidget,
          reason: 'resource ${i + 1}',
        );
        for (int j = 0; j < 3; j++) {
          expect(find.byKey(ValueKey('example-$i-$j')), findsOneWidget);
        }
        await t.tap(find.text('Close'));
        await t.pumpAndSettle();
        expect(t.takeException(), isNull);
      }
      Navigator.of(t.element(find.byType(BottomSheet))).pop();
      await t.pumpAndSettle();
      expect(find.text('12-CDT · 1 / 12'), findsOneWidget);
      expect(find.text('1 · My relationships with friends'), findsOneWidget);
    },
  );
  testWidgets('Italian help and dismissal retain the selected resource', (
    t,
  ) async {
    await t.pumpWidget(const MaterialApp(home: PriorityEditor(it: true)));
    await t.tap(find.byTooltip('Spiegazione di I miei rapporti con gli amici'));
    await t.pumpAndSettle();
    expect(find.textContaining('persona amica'), findsOneWidget);
    await t.tap(find.text('Chiudi'));
    await t.pumpAndSettle();
    expect(find.text('1 · I miei rapporti con gli amici'), findsOneWidget);
  });
}
