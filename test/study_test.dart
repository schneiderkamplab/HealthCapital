import 'package:twelve_cdt/response_history.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdu_health_capital/study.dart';
import 'package:sdu_health_capital/study_view.dart';
import 'package:sdu_health_capital/hcq.dart';
import 'package:sdu_health_capital/types.dart';

const link = 'https://nextcloud.sdu.dk/nextcloud/index.php/s/FixtureOnly';
final form = <String, dynamic>{
  'date': '2030-01-01',
  'instrument': hcqVersion,
  'answers': {
    '1.1': 'PRIVATE_ID',
    '1.6': {
      'selected': [6],
      'other': 'PRIVATE_TEXT',
    },
    '2.5': '2',
  },
};
final drawing = <String, dynamic>{
  'date': '2030-01-02',
  'circles': [
    for (int i = 1; i <= 12; i++) {'x': 0, 'y': 0, 'r': i},
  ],
  'note': 'PRIVATE_NOTE',
};
void main() {
  test('Guided chat selection exports only local messages and excludes hidden fields', () {
    final record = {
      ...drawing,
      'guidedChats': [
        {
          'local': true,
          'resource': 1,
          'message': 'LOCAL_CHAT',
          'reply': 'LOCAL_REPLY',
          'hidden': 'HIDDEN',
        },
        {'local': false, 'resource': 2, 'message': 'REMOTE_CHAT'},
      ],
    };
    expect(
      Submission.prepare(
        link,
        [record],
        includeHistory: true,
        includeText: true,
      ).json,
      isNot(contains('CHAT')),
    );
    final json = Submission.prepare(link, [
      record,
    ], includeGuidedChats: true).json;
    expect(json, contains('LOCAL_CHAT'));
    expect(json, contains('LOCAL_REPLY'));
    expect(json, isNot(contains('REMOTE_CHAT')));
    expect(json, isNot(contains('HIDDEN')));
  });
  test(
    'Partial submissions preserve resource IDs. Empty drawings are invalid',
    () {
      final circles = List<Data?>.filled(12, null);
      final partial = {...drawing, 'circles': circles};
      expect(canShare(partial), false);
      circles[8] = {'x': 0, 'y': 0, 'r': 150};
      expect(canShare(partial), true);
      final record = jsonDecode(
        Submission.prepare(link, [partial]).json,
      )['records'].single;
      expect(record['instrument'], '12-CDT-digital-3');
      expect(record['circles'], circles);
    },
  );
  test('SDU HTTPS File Drop only, no redirector or arbitrary destination', () {
    expect(
      fileDrop(link, 'test.json').path,
      '/nextcloud/public.php/dav/files/FixtureOnly/test.json',
    );
    for (final url in [
      'http://nextcloud.sdu.dk/s/example',
      'https://nextcloud.sdu.dk.example.org/s/example',
      'https://user@nextcloud.sdu.dk/s/example',
      '$link?x=3',
      '$link/other',
      'https://nextcloud.sdu.dk:8080/s/x',
    ]) {
      expect(() => fileDrop(url, 'test.json'), throwsA(isA<Problem>()));
    }
  });
  test('Only selected assessments, ID and free text excluded by default', () {
    final s = Submission.prepare(link, [form, drawing]);
    expect(s.json, isNot(contains('PRIVATE')));
    expect(jsonDecode(s.json)['records'].length, 2);
    expect(s.json, isNot(contains('2030-')));
    final full = Submission.prepare(
      link,
      [drawing, form],
      includeId: true,
      includeText: true,
    );
    expect(full.json, contains('PRIVATE_ID'));
    expect(full.json, contains('PRIVATE_TEXT'));
    expect(full.json, contains('PRIVATE_NOTE'));
    expect(full.filename, isNot(s.filename));
  });
  testWidgets(
    'No transfer during selection, preview or cancellation. Explicit confirmation sends one frozen record.',
    (t) async {
      final sent = <Submission>[];
      await t.pumpWidget(
        MaterialApp(
          home: StudyView(
            entries: [
              {
                ...form,
                'history': (ResponseHistory()..answer('1.1', 'EARLIER-ID'))
                    .finish(),
              },
              drawing,
            ],
            send: (s, _) async {
              sent.add(s);
            },
          ),
        ),
      );
      Future<void> tap(String title) async {
        final f = find.text(title);
        if (f.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            f,
            180,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      expect(
        t
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
            .every((c) => c.value == true),
        isTrue,
      );
      await tap('12-CDT drawing');
      await t.enterText(find.byType(TextField).first, link);
      await tap('Review upload');
      await tap('Back to selection');
      expect(sent, isEmpty);
      await tap('Include response history');
      await tap('Review upload');
      await tap('Exact file contents');
      expect(sent, isEmpty);
      await tap('Confirm upload to SDU Nextcloud');
      expect(sent, hasLength(1));
      expect(sent.single.json, contains('PRIVATE_ID'));
      expect(sent.single.json, isNot(contains('EARLIER-ID')));
      expect(sent.single.json, isNot(contains('history')));
      expect(sent.single.json, isNot(contains('PRIVATE_NOTE')));
      expect(jsonDecode(sent.first.json)['records'].length, 1);
      expect(find.text('File created on SDU Nextcloud'), findsOneWidget);
    },
  );

  test(
    'Transcript alone and combined with assessments uses only visible messages',
    () {
      const turns = [
        {'role': 'user', 'content': 'Example', 'internal': 'HIDDEN'},
        {'role': 'assistant', 'content': 'Reply'},
      ];
      final one = Submission.prepare(link, [], transcript: turns);
      expect(one.json, isNot(contains('HIDDEN')));
      expect(jsonDecode(one.json)['records'].single['messages'].length, 2);
      final all = Submission.prepare(link, [form, drawing], transcript: turns);
      expect(jsonDecode(all.json)['records'].length, 3);
      expect(
        () => Submission.prepare(
          link,
          [],
          transcript: [
            {'role': 'system', 'content': 's'},
            {'role': 'assistant', 'content': 'a'},
          ],
        ),
        throwsA(isA<Problem>()),
      );
    },
  );
  testWidgets(
    'Local transcript selected initially and can be excluded before confirmation',
    (t) async {
      final sent = <Submission>[];
      await t.pumpWidget(
        MaterialApp(
          home: StudyView(
            entries: [drawing],
            transcript: const [
              {'role': 'user', 'content': 'Example'},
              {'role': 'assistant', 'content': 'Reply'},
            ],
            send: (s, _) async {
              sent.add(s);
            },
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        t
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, 'This on-device chat'),
            )
            .value,
        isTrue,
      );
      await t.tap(find.text('This on-device chat'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField).first, link);
      for (final title in [
        'Review upload',
        'Confirm upload to SDU Nextcloud',
      ]) {
        final f = find.text(title);
        if (f.evaluate().isEmpty) {
          await t.scrollUntilVisible(
            f,
            150,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }
      expect(sent.single.json, isNot(contains('local-chat')));
      expect(sent.single.json, contains('PRIVATE_NOTE'));
    },
  );
}
