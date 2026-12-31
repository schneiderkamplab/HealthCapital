import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twelve_cdt/editor.dart' show PriorityEditor;
import 'package:twelve_cdt/priorities.dart';

void main() {
  testWidgets('Each row contains the same number of buttons across sizes', (
    t,
  ) async {
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    for (final (width, scale, columns) in [
      (390.0, 1.0, 6),
      (310.0, 1.0, 4),
      (280.0, 2.0, 3),
      (610.0, 1.0, 12),
    ]) {
      t.view.physicalSize = Size(width, 1050);
      await t.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(
              size: t.view.physicalSize,
              textScaler: TextScaler.linear(scale),
            ),
            child: const PriorityEditor(it: false),
          ),
        ),
      );
      await t.pumpAndSettle();
      final scroll = t
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      scroll.jumpTo(scroll.maxScrollExtent);
      await t.pumpAndSettle();
      final rows = <double, int>{};
      for (int i = 0; i < 12; i++) {
        final key = find.byKey(ValueKey('resource-number-$i'));
        final y = t.getCenter(key).dy;
        rows[y] = (rows[y] ?? 0) + 1;
      }
      expect(rows.values, List.filled(12 ~/ columns, columns));
      expect(t.takeException(), isNull);
    }
  });
  testWidgets(
    'Named picker shows all resources and preserves progress across resizing',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1600, 900);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const MaterialApp(home: PriorityEditor(it: false)));
      for (final (i, r) in healthResources.indexed) {
        expect(find.text(r.$1), findsOneWidget);
        expect(
          find.byKey(ValueKey('resource-name-$i')).hitTestable(),
          findsOneWidget,
        );
      }
      expect(
        t.getSize(find.byKey(const ValueKey('priority-board'))).width,
        832,
      );
      await t.tap(find.text('My ability to handle stress'));
      await t.pumpAndSettle();
      expect(find.text('12 · My ability to handle stress'), findsOneWidget);
      await t.tap(find.byType(Slider));
      await t.pumpAndSettle();
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      t.view.physicalSize = const Size(800, 600);
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('resource-number-11')), findsOneWidget);
      expect(find.text('12-CDT · 1 / 12'), findsOneWidget);
      t.view.physicalSize = const Size(1280, 900);
      await t.pumpAndSettle();
      expect(find.text('My ability to handle stress'), findsOneWidget);
      expect(t.widget<Slider>(find.byType(Slider)).value, greaterThan(0));
      expect(t.takeException(), isNull);
    },
  );
}
