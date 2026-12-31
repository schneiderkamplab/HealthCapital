import 'package:twelve_cdt/hcq_art.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sdu_health_capital/main.dart';
import 'package:sdu_health_capital/response_book.dart';
import 'package:sdu_health_capital/study.dart';
import 'package:sdu_health_capital/study_view.dart';
import 'package:sdu_health_capital/types.dart';

import 'health_test.dart' show Memory;
import 'study_test.dart' show link, drawing;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  for (final width in [320.0, 1040.0]) {
    testWidgets('Illustrated checklist at width $width', (t) async {
      await t.binding.setSurfaceSize(Size(width, 1600));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(HealthCapital(vault: Memory()));
      await t.pumpAndSettle();
      expect(find.text('What matters for your health?'), findsOneWidget);
      expect(find.text('My everyday life'), findsOneWidget);
      expect(find.text('My health priorities'), findsOneWidget);
      expect(find.text('Talk it through'), findsOneWidget);
      expect(find.textContaining(RegExp(r'HCQ|12-CDT')), findsNothing);
      expect(find.text('0 of 3 complete'), findsOneWidget);
      expect(
        t.widgetList<HcqArt>(find.byType(HcqArt)).map((art) => art.section),
        unorderedEquals([5, 0, 6, 2]),
      );
      expect(find.text('Review partial submission'), findsOneWidget);
    });
  }
  testWidgets('Each activity is reachable in every order on a small phone', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => t.binding.setSurfaceSize(null));
    const actions = ['Start questionnaire', 'Draw my circles', 'Open chat'];
    for (final order in const [
      [0, 1, 2],
      [0, 2, 1],
      [1, 0, 2],
      [1, 2, 0],
      [2, 0, 1],
      [2, 1, 0],
    ]) {
      final vault = Memory()
        ..saved = [
          {'activityOrder': order, 'exchanges': <Data>[]},
        ];
      await t.pumpWidget(HealthCapital(key: UniqueKey(), vault: vault));
      await t.pumpAndSettle();
      double previous = -1;
      for (final id in order) {
        final action = find.text(actions[id]);
        final top = t.getTopLeft(action).dy;
        expect(top, greaterThan(previous));
        previous = top;
      }
      for (final id in order) {
        final action = find.text(actions[id]);
        await t.ensureVisible(action);
        await t.pumpAndSettle();
        expect(action.hitTestable(), findsOneWidget);
      }
    }
  });
  test(
    'Archive revisions and current response remain isolated over restart',
    () async {
      final v = Memory();
      final first = ResponseBook(v);
      await first.load(true);
      final order = List.of(first.order);
      await first.save([drawing]);
      final book = ResponseBook(v);
      await book.load(true);
      expect(book.order, order);
      final submission = Submission.prepare(link, [drawing]);
      await book.finish(book.current, submission, true);
      expect(book.current, isEmpty);
      await book.save([
        {...drawing, 'note': 'new entry'},
      ]);
      final original = book.archive.single;
      final draft = book.switchTo(original, true);
      draft.single['note'] = 'amended';
      await book.save(draft);
      final resumed = ResponseBook(v);
      await resumed.load(true);
      expect(resumed.current.single['note'], 'new entry');
      final edit = resumed.switchTo(resumed.archive.single, true);
      expect(edit.single['note'], 'amended');
      final revision = Submission.prepare(
        link,
        edit,
        amends: submission.receipt,
        includeText: true,
      );
      expect(revision.json, contains(submission.receipt));
      await resumed.finish(edit, revision, true);
      expect(resumed.archive.length, 2);
      expect(resumed.current.single['note'], 'new entry');
      expect(resumed.archive.last['snapshot'].single['note'], drawing['note']);
      expect(resumed.archive.last.containsKey('draft'), false);
    },
  );
  test(
    'Older attempts are visible without mixing them into new submissions',
    () async {
      final v = Memory()
        ..saved = [
          drawing,
          {...drawing, 'note': 'previous'},
        ];
      final book = ResponseBook(v);
      await book.load(false);
      expect(book.current, hasLength(1));
      expect(book.order, [0, 1, 2]);
      expect(book.archive.single['snapshot'].single['note'], 'previous');
      await book.save(book.current);
      await book.load(true);
      expect(book.order, [0, 1, 2]);
      expect(book.archive, hasLength(1));
    },
  );
  testWidgets(
    'Fresh checklist starts with chat, failure retains responses, success resets and archives',
    (t) async {
      t.view.physicalSize = const Size(1100, 1350);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final v = Memory();
      int sent = 0;
      Future<void> start() async {
        await t.pumpWidget(const SizedBox());
        await t.pumpWidget(
          MaterialApp(
            home: Home(
              vault: v,
              send: (s, _) async {
                if (++sent == 1) throw const Problem('Fixture failure');
              },
            ),
          ),
        );
        await t.pumpAndSettle();
      }

      Future<void> tap(String label) async {
        final f = find.text(label);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await start();
      await tap('Open chat');
      expect(find.textContaining('Start without sharing'), findsOneWidget);
      v.saved = [drawing];
      await start();
      await tap('Review partial submission');
      await t.enterText(find.byType(TextField).first, link);
      await tap('Review upload');
      await tap('Confirm upload to SDU Nextcloud');
      expect(v.saved.single['circles'], isNotNull);
      await tap('Confirm upload to SDU Nextcloud');
      await tap('Done');
      expect(find.text('Draw my circles'), findsOneWidget);
      expect(v.saved.single['snapshot'], isNotNull);
      await t.tap(find.byTooltip('Archive'));
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Submitted ·'));
      await t.pumpAndSettle();
      await tap('Amend response');
      expect(find.text('Edit drawing'), findsOneWidget);
      await tap('Save & return');
      expect(find.text('Draw my circles'), findsOneWidget);
    },
  );

  testWidgets('Retry after a local storage failure never repeats the upload', (
    t,
  ) async {
    t.view.physicalSize = const Size(1100, 1450);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    int uploads = 0, archives = 0;
    await t.pumpWidget(
      MaterialApp(
        home: StudyView(
          entries: [drawing],
          send: (_, _) async {
            uploads++;
          },
          afterUpload: (_) async {
            if (++archives == 1) throw const Problem('Fixture locked');
          },
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, link);
    for (final label in [
      'Review upload',
      'Confirm upload to SDU Nextcloud',
      'Retry archiving',
    ]) {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }
    expect(archives, 2);
    expect(uploads, 1);
    expect(find.text('File created on SDU Nextcloud'), findsOneWidget);
  });
}
