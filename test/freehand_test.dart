import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twelve_cdt/editor.dart' show PriorityEditor;
import 'package:twelve_cdt/outlines.dart';
import 'package:twelve_cdt/priorities.dart';
import 'package:sdu_health_capital/study.dart';
import 'package:sdu_health_capital/reflection.dart';

void main() {
  const concave = [
    Vertex(0, 0),
    Vertex(400, 0),
    Vertex(400, 400),
    Vertex(200, 200),
    Vertex(0, 400),
    Vertex(0, 0),
  ];
  test('Actual area of concave outlines, clockwise and reversed, survives JSON and study preview', () {
    final shape = finishOutline(concave, boardRadius)!;
    final reversed = finishOutline(concave.reversed.toList(), boardRadius)!;
    expect(shapeArea(shape), 120000);
    expect(shapeArea(reversed), 120000);
    final items = <Data>[
      shape,
      reversed,
      for (int i = 2; i < 12; i++) {'x': 0, 'y': 0, 'r': 200},
    ];
    final drawing = {'circles': items, 'note': 'fixture'};
    expect(validDrawing(drawing), isTrue);
    expect(rankResources(items).last.rank, 11);
    expect(summaries(drawing).join(), isNot(contains('outline')));
    final upload = Submission.prepare(
      'https://nextcloud.sdu.dk/s/FixtureOnly',
      [drawing],
    );
    final saved = jsonDecode(upload.json)['records'].first;
    expect(saved['instrument'], '12-CDT-digital-2');
    expect(saved['circles'], items);
    expect(resourceDescriptions.length, 12);
  });
  test('Oval, kidney and irregular contours, open line and crossing', () {
    List<Vertex> trace(double Function(double) radius) => [
      for (int i = 0; i <= 720; i++)
        Vertex(
          400 * math.cos(i * math.pi / 360) * radius(i * math.pi / 360),
          250 * math.sin(i * math.pi / 360) * radius(i * math.pi / 360),
        ),
    ];
    expect(
      shapeArea(finishOutline(trace((a) => 1), 1000)!),
      closeTo(math.pi * 400 * 250, 2300),
    );
    expect(
      shapeArea(finishOutline(trace((a) => 1 + .75 * math.cos(a)), 1000)!),
      closeTo(math.pi * 400 * 250 * (1 + .75 * .75 / 2), 3500),
    );
    expect(finishOutline(concave.take(3).toList(), 1000), isNull);
    expect(
      finishOutline([
        concave[0],
        concave[2],
        concave[1],
        concave[4],
        concave[0],
      ], 1000),
      isNull,
    );
  });
  for (final kind in [
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.stylus,
  ]) {
    testWidgets(
      'Freehand with $kind, redraw and switch without losing the outline',
      (t) async {
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await t.pumpWidget(const MaterialApp(home: PriorityEditor(it: false)));
        expect(find.text(resourceDescriptions.first.$1), findsOneWidget);
        await t.tap(find.text('Freehand'));
        await t.pumpAndSettle();
        final center = t.getCenter(
          find.byKey(const ValueKey('priority-board')),
        );
        final gesture = await t.startGesture(center, kind: kind);
        for (final p in concave.skip(1)) {
          await gesture.moveTo(center + Offset(p.x, p.y) * .18);
          await t.pump();
        }
        await gesture.up();
        await t.pumpAndSettle();
        expect(find.textContaining('% of the board'), findsOneWidget);
        await t.tap(find.text('Circle'));
        await t.pumpAndSettle();
        await t.tap(find.text('Freehand'));
        await t.pumpAndSettle();
        expect(find.textContaining('% of the board'), findsOneWidget);
        await t.tap(find.text('Next circle'));
        await t.pumpAndSettle();
        expect(find.text(resourceDescriptions[1].$1), findsOneWidget);
      },
    );
  }
  testWidgets(
    'Board fills its pane in both modes and retains the drawing across resizes',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(800, 600);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(const MaterialApp(home: PriorityEditor(it: false)));
      final board = find.byKey(const ValueKey('priority-board'));
      expect(t.getSize(board), const Size.square(489));
      expect(
        t.getRect(board).right,
        lessThan(t.getRect(find.byType(Slider)).left),
      );
      await t.drag(board, const Offset(85, 0));
      await t.pumpAndSettle();
      final value = t.widget<Slider>(find.byType(Slider)).value;
      expect(value, greaterThan(0));
      await t.tap(find.text('Freehand'));
      await t.pumpAndSettle();
      expect(t.getSize(board), const Size.square(489));
      t.view.physicalSize = const Size(1280, 900);
      await t.pumpAndSettle();
      expect(t.getSize(board).width, greaterThan(790));
      expect(t.getRect(board).bottom, lessThan(900));
      t.view.physicalSize = const Size(390, 844);
      await t.pumpAndSettle();
      expect(t.getSize(board), const Size.square(382));
      await t.tap(find.text('Circle'));
      await t.pumpAndSettle();
      expect(t.widget<Slider>(find.byType(Slider)).value, value);
      expect(t.takeException(), isNull);
    },
  );
}
