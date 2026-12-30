import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twelve_cdt/editor.dart' show PriorityEditor;
import 'package:twelve_cdt/response_history.dart';
import 'package:sdu_health_capital/study.dart';
import 'package:sdu_health_capital/hcq.dart';
import 'package:sdu_health_capital/reflection.dart';

void main() {
  testWidgets(
    'Only committed text changes are retained. Earlier IDs and write-ins follow export controls',
    (t) async {
      final h = ResponseHistory();
      h.answer('1.1', 'F', typing: true);
      h.answer('1.1', 'FIXTURE-ID', typing: true);
      await t.pump(const Duration(seconds: 2));
      h.answer('1.1', null, typing: true);
      h.answer('1.6', {
        'selected': [6],
        'other': 'PRIVATE-WRITE-IN',
      }, typing: true);
      h.answer('1.6', {
        'selected': [0],
      });
      final history = h.finish();
      final entry = {
        'instrument': hcqVersion,
        'answers': {
          '1.6': {
            'selected': [0],
          },
        },
        'history': history,
      };
      expect(validHcq(entry), isTrue);
      expect(history['events'], hasLength(4));
      expect(summaries(entry), isEmpty);
      String export({
        bool metrics = true,
        bool id = false,
        bool text = false,
      }) => Submission.prepare(
        'https://nextcloud.sdu.dk/s/FixtureOnly',
        [entry],
        includeHistory: metrics,
        includeId: id,
        includeText: text,
      ).json;
      expect(export(metrics: false), isNot(contains('history')));
      expect(export(), isNot(contains('FIXTURE-ID')));
      expect(export(), isNot(contains('PRIVATE-WRITE-IN')));
      expect(export(text: true), contains('PRIVATE-WRITE-IN'));
      expect(export(id: true), contains('FIXTURE-ID'));
      final events = jsonDecode(
        export(),
      )['records'].single['history']['events'];
      expect(events, hasLength(2));
      for (final e in events) {
        expect(DateTime.parse(e['at']).isUtc, isTrue);
      }
      h.dispose();
    },
  );
  for (final freehand in [false, true]) {
    testWidgets(
      'Full screen pinch and pan never submit a shape, tool freehand=$freehand',
      (t) async {
        t.view.physicalSize = const Size(390, 844);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        await t.pumpWidget(const MaterialApp(home: PriorityEditor(it: false)));
        if (freehand) {
          await t.tap(find.text('Freehand'));
          await t.pumpAndSettle();
        }
        await t.tap(find.byTooltip('Full screen'));
        await t.pumpAndSettle();
        final board = find.byKey(const ValueKey('priority-board'));
        final c = t.getCenter(board);
        final a = await t.startGesture(c - const Offset(40, 0), pointer: 5);
        await a.moveBy(const Offset(-10, 0));
        final b = await t.startGesture(c + const Offset(50, 0), pointer: 6);
        await a.moveBy(const Offset(-50, 0));
        await b.moveBy(const Offset(50, 0));
        await a.moveBy(const Offset(20, 0));
        await b.moveBy(const Offset(20, 0));
        await a.up();
        await b.up();
        await t.pumpAndSettle();
        expect(find.text('200% · Fit'), findsOneWidget);
        expect(
          t
              .widget<IconButton>(
                find.byWidgetPredicate(
                  (w) => w is IconButton && w.tooltip == 'Next circle',
                ),
              )
              .onPressed,
          isNull,
        );
        await t.tap(find.byTooltip('Pan'));
        await t.pumpAndSettle();
        await t.drag(board, const Offset(40, 0));
        await t.pumpAndSettle();
        expect(
          t
              .widget<IconButton>(
                find.byWidgetPredicate(
                  (w) => w is IconButton && w.tooltip == 'Next circle',
                ),
              )
              .onPressed,
          isNull,
        );
        await t.tap(find.byTooltip('Draw'));
        await t.pumpAndSettle();
        final pen = await t.startGesture(c);
        await pen.moveBy(const Offset(65, 0));
        if (freehand) {
          await pen.moveBy(const Offset(0, 60));
          await pen.moveBy(const Offset(-65, 0));
          await pen.moveTo(c);
        }
        await pen.up();
        await t.pumpAndSettle();
        expect(
          t
              .widget<IconButton>(
                find.byWidgetPredicate(
                  (w) => w is IconButton && w.tooltip == 'Next circle',
                ),
              )
              .onPressed,
          isNotNull,
        );
        await t.tap(find.text('200% · Fit'));
        await t.pumpAndSettle();
        expect(find.text('100% · Fit'), findsOneWidget);
        await t.tap(find.byTooltip('Exit full screen'));
        await t.pumpAndSettle();
        expect(find.text('12-CDT · 1 / 12'), findsOneWidget);
        if (!freehand) {
          expect(t.widget<Slider>(find.byType(Slider)).value, closeTo(170, 1));
        }
        expect(t.takeException(), isNull);
      },
    );
  }
}
