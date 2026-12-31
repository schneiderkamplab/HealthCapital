import 'package:shared_preferences/shared_preferences.dart';

import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sdu_health_capital/vault.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdu_health_capital/drawing_chat.dart';
import 'package:sdu_health_capital/inference.dart';
import 'package:sdu_health_capital/types.dart';
import 'package:twelve_cdt/editor.dart' show PriorityEditor;

class Fixture extends Inference {
  Fixture() : super.api(Uri.parse('https://example.invalid'), 'fixture', '');
  final replies = <Completer<String>>[];
  final requests = <List<Data>>[];
  @override
  Future<String> reply(List<Data> messages) {
    requests.add(messages);
    replies.add(Completer<String>());
    return replies.last.future;
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  final board = find.byKey(const ValueKey('priority-board'));
  Future<Fixture> open(
    WidgetTester t,
    Size size, {
    Data? draft,
    ValueChanged<Data>? save,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = size;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final model = Fixture();
    await t.pumpWidget(
      MaterialApp(
        home: GuidedDrawing(
          model: (engine: model, label: 'Fixture'),
          builder: (panel) => PriorityEditor(
            it: false,
            allowPartial: true,
            draft: draft,
            onDraft: save,
            initialAutoAdvance: true,
            guideBuilder: panel,
          ),
        ),
      ),
    );
    await t.tap(
      size.width >= 720
          ? find.text('Guided chat')
          : find.byTooltip('Guided chat'),
    );
    await t.pumpAndSettle();
    expect(board, findsOneWidget);
    expect(
      find.textContaining('your relationships with friends'),
      findsOneWidget,
    );
    return model;
  }

  testWidgets(
    'Guided chat accepts zero, advances, and respects it when revisited',
    (t) async {
      Data? last;
      final model = await open(
        t,
        const Size(1350, 850),
        save: (data) => last = data,
      );
      await t.tap(find.text('Not important to me'));
      await t.pump(const Duration(milliseconds: 750));
      await t.pumpAndSettle();
      expect(last!['circles'][0]['area'], 0);
      expect(
        find.text('2 · My relationships with family members'),
        findsWidgets,
      );
      await t.tap(
        find.byTooltip('Edit previous · My relationships with friends'),
      );
      await t.pumpAndSettle();
      expect(find.text('Skip'), findsNothing);
      expect(find.textContaining('You marked this'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'How do I move on?');
      await t.tap(find.byTooltip('Send message'));
      await t.pump();
      expect(
        model.requests.single.first['content'],
        contains('answered with zero area'),
      );
      model.replies.single.complete('Tap the arrow.');
      await t.pumpAndSettle();
    },
  );
  testWidgets(
    'A late reply stays with the circle discussed, even after advancing',
    (t) async {
      final model = await open(t, const Size(1350, 850));
      await t.enterText(find.byType(TextField), 'We go walking');
      await t.tap(find.byTooltip('Send message'));
      await t.pump();
      await t.tap(board);
      await t.pump(const Duration(milliseconds: 800));
      expect(
        find.text('2 · My relationships with family members'),
        findsWidgets,
      );
      model.replies.single.complete('How does walking together help?');
      await t.pumpAndSettle();
      expect(find.textContaining('walking'), findsNothing);
      await t.enterText(find.byType(TextField), 'Some relatives');
      await t.tap(find.byTooltip('Send message'));
      await t.pump();
      expect(model.requests.last.toString(), isNot(contains('walking')));
      model.replies.last.complete('Which ones?');
      await t.pumpAndSettle();
      await t.tap(
        find.byTooltip('Edit previous · My relationships with friends'),
      );
      await t.pumpAndSettle();
      expect(find.text('How does walking together help?'), findsOneWidget);
      expect(find.text('Which ones?'), findsNothing);
    },
  );
  testWidgets(
    'Phone, keyboard, skipping, hiding and revisiting preserve the draft',
    (t) async {
      final model = await open(t, const Size(375, 750));
      t.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(t.view.resetViewInsets);
      await t.enterText(find.byType(TextField), 'unfinished');
      await t.pumpAndSettle();
      expect(board, findsOneWidget);
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      await t.tap(find.text('Skip'));
      await t.pumpAndSettle();
      expect(find.text('unfinished'), findsNothing);
      await t.tap(
        find.byTooltip('Edit previous · My relationships with friends'),
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Hide chat'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Full screen'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Guided chat'));
      await t.pumpAndSettle();
      expect(find.text('unfinished'), findsOneWidget);
      expect(model.requests, isEmpty);
      await t.tap(board);
      await t.pump(const Duration(milliseconds: 800));
      expect(
        find.text('2 · My relationships with family members'),
        findsOneWidget,
      );
    },
  );

  testWidgets('Cancel model choice and keep a private unsent message', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'chat.remote': true});
    await t.pumpWidget(
      MaterialApp(
        home: GuidedDrawing(
          builder: (panel) => PriorityEditor(
            it: false,
            initialAutoAdvance: true,
            guideBuilder: panel,
          ),
        ),
      ),
    );
    await t.tap(find.text('Guided chat'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Maybe walking');
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Open chat settings'));
    await t.pumpAndSettle();
    expect(find.text('Where should chat run?'), findsOneWidget);
    expect(find.text('What should we discuss?'), findsNothing);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.text('Maybe walking'), findsOneWidget);
    expect(board, findsOneWidget);
  });

  testWidgets(
    'Encrypted drawing restores chat before the first circle and carries context forward',
    (t) async {
      FlutterSecureStorage.setMockInitialValues({});
      final changes = <Data>[];
      const size = Size(1350, 850);
      final first = await open(t, size, save: changes.add);
      await t.enterText(find.byType(TextField), 'We walk by the lake');
      await t.tap(find.byTooltip('Send message'));
      await t.pump();
      expect(
        changes.single['guidedChats'].single['message'],
        'We walk by the lake',
      );
      first.replies.single.complete('What helps most?');
      await t.pumpAndSettle();
      expect(changes.last['guidedChats'].single['repliedAt'], isNotNull);
      await t.pumpWidget(const SizedBox());
      final restored = await t.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp();
        try {
          final vault = Vault(directory: dir);
          await vault.save([changes.last]);
          expect(
            latin1.decode(await (await vault.file()).readAsBytes()),
            isNot(contains('by the lake')),
          );
          return (await Vault(directory: dir).load()).single;
        } finally {
          await dir.delete(recursive: true);
        }
      });
      expect(restored, isNotNull);
      final second = await open(t, size, draft: restored, save: changes.add);
      expect(find.text('What helps most?'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'The company');
      await t.tap(find.byTooltip('Send message'));
      await t.pump();
      expect(second.requests.single[1]['content'], 'We walk by the lake');
      second.replies.single.complete('Thank you');
      await t.pumpAndSettle();
      await t.tap(board);
      await t.pumpAndSettle();
      expect(changes.last['guidedChats'], hasLength(2));
    },
  );
}
