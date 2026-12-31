import 'package:shared_preferences/shared_preferences.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sdu_health_capital/main.dart';
import 'package:sdu_health_capital/types.dart';
import 'package:sdu_health_capital/vault.dart';
import 'package:sdu_health_capital/hcq.dart';
import 'package:twelve_cdt/priorities.dart';
import 'package:sdu_health_capital/reflection.dart';
import 'package:sdu_health_capital/inference.dart';
import 'package:sdu_health_capital/chat_view.dart';
import 'package:sdu_health_capital/model_files.dart';

class Memory extends Vault {
  List<Data> saved = [];
  @override
  Future<List<Data>> load() async => saved;
  @override
  Future<void> save(List<Data> next) async {
    saved = next;
  }
}

class Spy extends Inference {
  Spy()
    : super.api(
        Uri.parse('https://example.invalid/v1/chat/completions'),
        'fixture',
        '',
      );
  int calls = 0;
  String context = "";
  @override
  Future<String> reply(List<Data> messages) async {
    calls++;
    context = messages.first['content'];
    return 'Synthetic response';
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets(
    'Partial responses survive Back and restart, with chat and history',
    (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(1520, 900);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final v = Memory();
      Future<void> start() async {
        await t.pumpWidget(const SizedBox());
        v.saved = (jsonDecode(jsonEncode(v.saved)) as List).cast<Data>();
        await t.pumpWidget(HealthCapital(vault: v));
        await t.pumpAndSettle();
      }

      Future<void> tap(String label) async {
        final f = find.text(label).first;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await start();
      await tap('Start questionnaire');
      await tap('Male');
      await tap('Next section');
      await t.pageBack();
      await t.pumpAndSettle();
      await tap('Draw my circles');
      await tap('Circle');
      for (int i = 0; i < 12; i++) {
        expect(
          find.byKey(ValueKey('resource-name-$i')).hitTestable(),
          findsOneWidget,
        );
      }
      await t.tap(find.byKey(const ValueKey('resource-name-5')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('priority-board')));
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      expect(v.saved.every((e) => e['inProgress'] == true), isTrue);
      await start();
      await tap('Resume questionnaire');
      await tap('Back');
      await tap('Female');
      await tap('Close');
      await tap('Resume drawing');
      expect(find.text('12-CDT · 1 / 12'), findsOneWidget);
      await tap('Review');
      expect(find.text('Continue drawing · 11 left'), findsOneWidget);
      await t.scrollUntilVisible(
        find.text('Save partial drawing'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tap('Save partial drawing');
      await start();
      final saved = v.saved.singleWhere((e) => e.containsKey('circles'));
      expect(saved['circles'][5], isNotNull);
      expect(saved['history']['events'].length, 1);
      expect(summaries(saved).last, contains(healthResources[5].$1));
      expect(find.text('Resume drawing'), findsOneWidget);
      expect(find.text('Resume questionnaire'), findsOneWidget);
      final d = v.saved.singleWhere((e) => e.containsKey('answers'));
      expect(d['history']['events'].last['action'], 'change');
      expect(d['answers']['1.2']['selected'], [1]);
      expect(v.saved.length, 2);
      expect(summaries(saved).first, contains(healthResources[0].$1));
      expect(summaries(saved).first, isNot(contains(healthResources[5].$1)));
      await tap('Open chat');
      await tap('12-CDT priorities');
      expect(find.text(summaries(saved).first), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      await tap('View drawing');
      expect(find.text('Partial drawing · 1 of 12'), findsOneWidget);
    },
  );

  testWidgets(
    'Chat can explore undrawn resources with no note or raw geometry',
    (t) async {
      final spy = Spy();
      final facts = summaries({
        'circles': [
          for (int i = 0; i < 12; i++)
            if (i == 2) {'x': 0, 'y': 0, 'r': 495} else null,
        ],
        'note': 'PRIVATE',
      });
      await t.pumpWidget(
        MaterialApp(
          home: ChatView(engine: spy, label: 'Fixture', facts: facts),
        ),
      );
      await t.tap(find.textContaining('Help me think through'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Send'));
      await t.pumpAndSettle();
      expect(spy.calls, 0);
      expect(find.text(healthResources.first.$1), findsOneWidget);
      await t.enterText(find.byType(TextField), 'We meet on Fridays.');
      await t.tap(find.byTooltip('Send'));
      await t.pumpAndSettle();
      expect(spy.context, contains(healthResources.first.$1));
      expect(spy.context, isNot(contains(healthResources[2].$1)));
      expect(spy.context, isNot(contains('Still open ·')));
      expect(spy.context, isNot(contains('PRIVATE')));
      expect(spy.context, isNot(contains('495')));
    },
  );
  test('Only selected structured data can reach the model', () {
    final facts = summaries({
      'answers': {
        '1.1': 'PRIVATE',
        '1.4': '178',
        '2.5': '8',
        '3.7': {
          'selected': [0, 5],
          'other': 'PRIVATE',
        },
      },
    });
    expect(facts, hasLength(1));
    final text = jsonEncode(conversation(facts, [], 'Hello'));
    expect(text, isNot(contains('PRIVATE')));
    expect(text, isNot(contains('178')));
    final circles = [
      for (int i = 0; i < 12; i++) {'x': 0, 'y': 0, 'r': i == 2 ? 140 : 70},
    ];
    expect(validDrawing({'circles': circles, 'note': ''}), isTrue);
    final ranked = summaries({'circles': circles, 'note': 'PRIVATE'});
    expect(ranked, hasLength(12));
    expect(ranked.first, contains('Priority 1'));
    expect(ranked.last, contains('Priority 2'));
    expect(ranked.join(), isNot(contains('PRIVATE')));
    expect(hcqQuestions.length, 57);
    expect(hcqSections.length, 6);
  });
  test('Encrypted vault survives reopen and detects modification', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final v = Vault(directory: dir);
    final drawing = <String, dynamic>{
      'note': 'PRIVATE',
      'circles': [
        {
          'outline': [
            [0, 0],
            [400, 0],
            [400, 400],
            [200, 200],
            [0, 400],
          ],
        },
        for (int i = 1; i < 12; i++) {'x': 0, 'y': 0, 'r': 100},
      ],
    };
    await v.save([drawing]);
    final f = await v.file();
    final bytes = await f.readAsBytes();
    expect(latin1.decode(bytes), isNot(contains('PRIVATE')));
    final restored = (await Vault(directory: dir).load()).single;
    expect(restored, drawing);
    expect(validDrawing(restored), true);
    expect(
      rankResources((restored['circles'] as List).cast<Data>()).first.index,
      0,
    );
    bytes[10] ^= 1;
    await f.writeAsBytes(bytes);
    await expectLater(v.load(), throwsA(anything));
    await v.save([]);
    expect(await v.load(), isEmpty);
  });
  test('HTTPS required except for loopback. Preserve API prefix and never embed keys.', () {
    for (final url in [
      'http://example.org',
      'https://user@host',
      'https://host/?key=a',
      'file:///tmp',
    ]) {
      expect(() => endpoint(url), throwsA(isA<Problem>()));
    }
    expect(endpoint('http://127.0.0.1:8080').path, '/v1/chat/completions');
    expect(
      endpoint('https://example.org/api/v1/').path,
      '/api/v1/chat/completions',
    );
    expect(visibleReply('<think>test</think>Answer'), 'Answer');
    expect(defaultFile.name, 'gemma-4-E4B-it-Q4_K_M.gguf');
    expect(defaultFile.sizeLabel, '4.98 GB');
    expect(ModelPreset.gemmaSmall.file!.name, contains('E2B'));
    for (final preset in ModelPreset.values) {
      if (preset.file != null) expect(preset.file!.valid, true);
    }
  });
  testWidgets(
    'Remote chat sends without another prompt and cannot share its transcript',
    (t) async {
      final spy = Spy();
      await t.pumpWidget(
        MaterialApp(
          home: ChatView(
            engine: spy,
            label: 'Fixture',
            facts: const ['Priority 1 · Family'],
          ),
        ),
      );
      await t.enterText(find.byType(TextField), 'Example');
      await t.tap(find.byTooltip('Send'));
      await t.pumpAndSettle();
      expect(find.byTooltip('Share with study'), findsNothing);
      expect(find.text('Allow and send'), findsNothing);
      expect(spy.calls, 1);
      expect(find.text('Synthetic response'), findsOneWidget);
    },
  );
  testWidgets('Phone: save both activities, reopen responses and delete one', (
    t,
  ) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final vault = Memory();
    await t.pumpWidget(HealthCapital(vault: vault));
    await t.pumpAndSettle();
    Future<void> tap(String s) async {
      final f = find.text(s).first;
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap('Start questionnaire');
    await tap('Male');
    await tap('Female');
    await tap('Next section');
    final choice = find.byType(CheckboxListTile).first;
    await t.ensureVisible(choice);
    await t.pumpAndSettle();
    await t.tap(choice);
    await t.pumpAndSettle();
    for (int i = 0; i < 4; i++) {
      await tap('Next section');
    }
    await tap('Review answers');
    await tap('Save answers');
    expect(vault.saved.length, 1);
    final edits = (vault.saved.single['history']['events'] as List).where(
      (e) => e['item'] == '1.2',
    );
    expect(edits.map((e) => e['value']['selected'].first), [0, 1]);
    await tap('Draw my circles');
    await tap('Circle');
    await t.pumpAndSettle();
    await t.drag(
      find.byKey(const ValueKey('priority-board')),
      const Offset(85, 0),
    );
    await t.pumpAndSettle();
    await t.drag(
      find.byKey(const ValueKey('priority-board')),
      const Offset(42, 0),
    );
    await t.pumpAndSettle();
    await t.tap(find.byType(Slider));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Clear circle'));
    await t.pumpAndSettle();
    await t.tap(find.byType(Slider));
    await t.pumpAndSettle();
    await tap('Next circle');
    for (int i = 1; i < 12; i++) {
      await t.tap(find.byType(Slider));
      await t.pumpAndSettle();
      await tap(i == 11 ? 'Review drawing' : 'Next circle');
    }
    await t.scrollUntilVisible(
      find.byType(TextField),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await t.enterText(find.byType(TextField), 'Fictional note');
    await t.pumpAndSettle();
    await tap('Save drawing');
    expect(vault.saved.length, 2);
    final strokes = (vault.saved.first['history']['events'] as List).where(
      (e) => e['item'] == vault.saved.first['resourceOrder'].first.toString(),
    );
    expect(strokes.map((e) => e['action']), [
      'draw',
      'redraw',
      'resize',
      'clear',
      'draw',
    ]);
    expect(
      strokes.first['value']['r'],
      greaterThan(strokes.elementAt(1)['value']['r']),
    );
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(HealthCapital(vault: vault));
    await t.pumpAndSettle();
    await tap('View answers');
    await tap('1 · About you');
    expect(find.text('Female'), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    await tap('View drawing');
    expect(vault.saved.first['note'], 'Fictional note');
    await t.scrollUntilVisible(
      find.text('Fictional note'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Fictional note'), findsOneWidget);
    await t.tap(find.byTooltip('Delete this entry'));
    await t.pumpAndSettle();
    await tap('Delete');
    expect(vault.saved.length, 1);
  });

  testWidgets('Desktop layout at launch and after one activity', (t) async {
    t.view.physicalSize = const Size(1024, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final v = Memory();
    await t.pumpWidget(HealthCapital(vault: v));
    await t.pumpAndSettle();
    expect(find.text('Start questionnaire'), findsOneWidget);
    expect(find.text('Draw my circles'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    v.saved = [
      {
        'date': '2030-01-01',
        'answers': {
          '1.2': {
            'selected': [0],
          },
        },
      },
    ];
    await t.pumpWidget(HealthCapital(vault: v));
    await t.pumpAndSettle();
    expect(find.text('View answers'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  test('UCloud chat route is fixed', () {
    expect(
      endpoint(studyApi).toString(),
      'https://ai.cloud.sdu.dk/v1/chat/completions',
    );
  });
}
