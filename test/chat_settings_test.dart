import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sdu_health_capital/chat_settings.dart';
import 'package:sdu_health_capital/chat_setup.dart';
import 'package:sdu_health_capital/chat_view.dart';
import 'package:sdu_health_capital/drawing_chat.dart';
import 'package:twelve_cdt/editor.dart' show PriorityEditor;

void main() {
  testWidgets(
    'Both chats use the settings choice. Free text can be deselected independently.',
    (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(1240, 950);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => openChatSettings(context),
                child: const Text('configure'),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(String s) async {
        await t.tap(find.text(s));
        await t.pumpAndSettle();
      }

      await tap('configure');
      await tap('UCloud AI');
      await t.enterText(find.byType(TextField).first, 'fixture-model');
      await t.enterText(find.byType(TextField).last, 'fixture-only');
      await tap('Save chat settings');
      expect((await ChatProfile.load()).ready, true);
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getKeys().map(prefs.get).toList(),
        isNot(contains('fixture-only')),
      );
      await t.pumpWidget(
        MaterialApp(
          home: ChatTopics(
            entries: [
              {
                'answers': {
                  '1.1': 'excluded-id',
                  '1.6': {
                    'selected': [6],
                    'other': 'written response',
                  },
                },
                'date': 'fixture',
              },
              {
                'circles': List.filled(12, null),
                'note': 'drawing text',
                'date': 'fixture',
              },
            ],
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('HCQ write-ins'), findsOneWidget);
      expect(find.text('Drawing note'), findsOneWidget);
      expect(find.text('Where should chat run?'), findsNothing);
      await t.tap(
        find.descendant(
          of: find.widgetWithText(ExpansionTile, 'HCQ write-ins'),
          matching: find.byType(Checkbox),
        ),
      );
      await t.pumpAndSettle();
      await tap('Start UCloud AI chat');
      final facts = t.widget<ChatView>(find.byType(ChatView)).facts.join();
      expect(facts, contains('drawing text'));
      expect(facts, isNot(contains('written response')));
      expect(facts, isNot(contains('excluded-id')));
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        MaterialApp(
          home: GuidedDrawing(
            builder: (panel) => PriorityEditor(
              it: false,
              guideBuilder: panel,
              initialAutoAdvance: false,
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      await tap('Guided chat');
      expect(find.byTooltip('Send message'), findsOneWidget);
      expect(find.textContaining('UCloud AI'), findsWidgets);
    },
  );
}
