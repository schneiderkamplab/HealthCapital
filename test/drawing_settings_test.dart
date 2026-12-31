import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sdu_health_capital/main.dart';
import 'package:sdu_health_capital/resource_guide.dart';
import 'package:sdu_health_capital/reflection.dart';
import 'package:twelve_cdt/priorities.dart';

import 'health_test.dart' show Memory;

void main() {
  testWidgets(
    'Random order survives restart, progress, skip and both guides agree',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(1400, 850);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final v = Memory();
      Future<void> start(String action) async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(HealthCapital(vault: v));
        await t.pumpAndSettle();
        await t.tap(find.text(action));
        await t.pumpAndSettle();
      }

      await start('Draw my circles');
      expect(find.text('Clear shape'), findsOneWidget);
      await t.tap(find.text('Circle'));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('priority-board')));
      await t.pumpAndSettle();
      final order = resourceOrder(v.saved.single);
      expect(order, unorderedEquals(List.generate(12, (i) => i)));
      expect(v.saved.single['index'], order.first);
      expect(v.saved.single['circles'][order.first], isNotNull);
      expect(
        ResourceGuide(summaries(v.saved.single)).topics,
        order.skip(1).toList(),
      );
      await t.tap(find.byKey(const ValueKey('auto-advance')));
      await t.pumpAndSettle();
      await start('Resume drawing');
      expect(resourceOrder(v.saved.single), order);
      expect(
        t.widget<Switch>(find.byKey(const ValueKey('auto-advance'))).value,
        true,
      );
      await t.tap(find.text('Next circle'));
      await t.pumpAndSettle();
      await t.tap(find.text('Guided chat'));
      await t.pumpAndSettle();
      expect(
        find.text('${order[1] + 1} · ${healthResources[order[1]].$1}'),
        findsWidgets,
      );
      await t.tap(find.text('Skip'));
      await t.pumpAndSettle();
      expect(v.saved.single['index'], order[2]);
      expect(
        find.text('${order[2] + 1} · ${healthResources[order[2]].$1}'),
        findsWidgets,
      );
    },
  );
  testWidgets('Settings persist and hide both choices across drawing layouts', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final v = Memory();
    await t.pumpWidget(HealthCapital(vault: v));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Settings'));
    await t.pumpAndSettle();
    for (final label in [
      'Circle',
      'Allow switching modes',
      'Randomize for each new drawing',
      'Auto-advance by default',
      'Allow changing auto-advance',
      'Save',
    ]) {
      final f = find.text(label);
      if (label != 'Save') {
        await t.scrollUntilVisible(
          f,
          210,
          scrollable: find.byType(Scrollable).first,
        );
      }
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(HealthCapital(vault: v));
    await t.pumpAndSettle();
    await t.tap(find.text('Draw my circles'));
    await t.pumpAndSettle();
    expect(find.text('Freehand'), findsNothing);
    expect(find.byType(Slider), findsOneWidget);
    expect(find.byKey(const ValueKey('auto-advance')), findsNothing);
    await t.tap(find.byTooltip('Full screen'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('auto-advance')), findsNothing);
    await t.tap(find.byKey(const ValueKey('priority-board')));
    await t.pump(const Duration(milliseconds: 800));
    expect(v.saved.single['index'], 1);
  });
}
