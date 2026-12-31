import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sdu_health_capital/main.dart';
import 'package:twelve_cdt/editor.dart' show PriorityEditor;
import 'package:twelve_cdt/priorities.dart';

import 'health_test.dart' show Memory;

void main() {
  final board = find.byKey(const ValueKey('priority-board'));
  final toggle = find.byKey(const ValueKey('auto-advance'));
  const wait = Duration(milliseconds: 750);
  void viewport(WidgetTester t, Size size) {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
  }

  testWidgets(
    'One segment per resource, automatic wrap, correction, slider and last-circle review',
    (t) async {
      viewport(t, const Size(1520, 900));
      final changes = <Map<String, dynamic>>[];
      await t.pumpWidget(
        MaterialApp(
          home: PriorityEditor(
            it: false,
            initialAutoAdvance: true,
            onDraft: changes.add,
          ),
        ),
      );
      final segment = find.byKey(const ValueKey('progress-11'));
      Color? color() =>
          (t.widget<AnimatedContainer>(segment).decoration as BoxDecoration)
              .color;
      final blank = color();
      await t.tap(find.byKey(const ValueKey('resource-name-11')));
      await t.pump();
      await t.drag(board, const Offset(55, 0));
      await t.pump(const Duration(milliseconds: 300));
      expect(changes.last['index'], 11);
      expect(color(), isNot(blank));
      await t.pump(wait);
      expect(changes.last['index'], 0);
      await t.tap(
        find.byTooltip('Edit previous · My ability to handle stress'),
      );
      await t.pump();
      expect(changes.last['index'], 11);
      await t.tap(find.byTooltip('Clear circle'));
      await t.pump();
      expect(color(), blank);
      await t.tap(board);
      await t.pump();
      await t.tap(find.byType(Slider));
      await t.pump(wait);
      expect(changes.last['index'], 11);
      await t.tap(find.text('Next circle'));
      await t.pump(wait);
      expect(changes.last['index'], 0);
      for (int i = 0; i < 11; i++) {
        expect(changes.last['index'], i);
        await t.tap(board);
        await t.pump(wait);
      }
      expect(find.text('Review · 12-CDT'), findsOneWidget);
      expect(changes.last['history']['events'], hasLength(15));
      expect(changes.last['circles'], isNot(contains(null)));
    },
  );
  testWidgets(
    'Phone full screen uses the same switch, keeps overrides per drawing and advances only on a valid loop',
    (t) async {
      viewport(t, const Size(390, 844));
      SharedPreferences.setMockInitialValues({
        'cdt.settings.v1': <String>['true', 'true', 'false', 'false', 'true'],
      });
      final v = Memory();
      Future<void> start() async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(HealthCapital(vault: v));
        await t.pumpAndSettle();
        final button = find.text('Draw my circles');
        await t.ensureVisible(button);
        await t.pumpAndSettle();
        await t.tap(button);
        await t.pumpAndSettle();
      }

      await start();
      expect(t.widget<Switch>(toggle).value, false);
      await t.tap(toggle);
      await t.pumpAndSettle();
      await start();
      expect(t.widget<Switch>(toggle).value, false);
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Full screen'));
      await t.pumpAndSettle();
      expect(t.widget<Switch>(toggle).value, false);
      await t.tap(toggle);
      await t.pumpAndSettle();
      await t.tap(board);
      await t.pump(wait);
      expect(find.text('1 · My relationships with friends'), findsOneWidget);
      expect(find.text('Close the loop and try again.'), findsOneWidget);
      final c = t.getCenter(board);
      final pen = await t.startGesture(c);
      for (final d in [
        const Offset(50, 0),
        const Offset(50, 50),
        const Offset(0, 50),
        Offset.zero,
      ]) {
        await pen.moveTo(c + d);
      }
      await pen.up();
      await t.pump(wait);
      expect(
        find.text('2 · My relationships with family members'),
        findsOneWidget,
      );
      expect(find.text('1 / 12'), findsOneWidget);
      await t.tap(
        find.byTooltip('Edit previous · My relationships with friends'),
      );
      await t.pumpAndSettle();
      expect(find.text('1 · My relationships with friends'), findsOneWidget);
      await t.tap(find.byTooltip('Exit full screen'));
      await t.pumpAndSettle();
      expect(t.widget<Switch>(toggle).value, true);
      expect(v.saved.single['history']['events'], hasLength(1));
    },
  );
  testWidgets(
    'Turning off or choosing a different resource cancels a pending advance',
    (t) async {
      viewport(t, const Size(1520, 900));
      await t.pumpWidget(
        const MaterialApp(
          home: PriorityEditor(it: false, initialAutoAdvance: true),
        ),
      );
      await t.tap(board);
      await t.pump();
      await t.tap(toggle);
      await t.pump(wait);
      expect(find.text(resourceDescriptions[0].$1), findsOneWidget);
      await t.tap(toggle);
      await t.pump();
      await t.tap(board);
      await t.pump();
      await t.tap(find.byKey(const ValueKey('resource-name-8')));
      await t.pump(wait);
      expect(find.text(resourceDescriptions[8].$1), findsOneWidget);
      await t.tap(board);
      await t.pump();
      await t.pumpWidget(const SizedBox());
      await t.pump(wait);
      expect(t.takeException(), isNull);
    },
  );
}
