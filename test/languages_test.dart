import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sdu_health_capital/hcq.dart';
import 'package:sdu_health_capital/hcq_order.dart';
import 'package:sdu_health_capital/languages.dart';
import 'package:sdu_health_capital/main.dart';
import 'package:sdu_health_capital/reflection.dart';
import 'package:sdu_health_capital/resource_guide.dart';
import 'package:twelve_cdt/language.dart';
import 'package:twelve_cdt/priorities.dart';
import 'package:twelve_cdt/resource_examples.dart';

import 'health_test.dart' show Memory;
import 'study_test.dart' show drawing, link;

import 'package:twelve_cdt/editor.dart' show PriorityEditor;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final catalogs = <String, Language>{};
  setUpAll(() async {
    for (final code in languages.keys) {
      catalogs[code] = await loadLanguage(code);
    }
  });
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    participantLanguage.value = null;
    Language.current = catalogs['en']!;
  });
  tearDown(() {
    participantLanguage.value = null;
    Language.current = catalogs['en']!;
  });

  test(
    'Every catalog has matching fields, answer positions and placeholders',
    () {
      final base = catalogs['en']!.strings;
      final slots = RegExp(r'\{\d+\}');
      for (final entry in catalogs.entries) {
        final strings = entry.value.strings;
        Language.current = entry.value;
        expect(strings.length, base.length);
        expect(strings.keys.toSet().difference(base.keys.toSet()), isEmpty);
        for (final key in base.keys) {
          final text = strings[key]!;
          if (base[key]!.contains('12-CDT')) {
            expect(text, contains('12-CDT'), reason: '${entry.key} $key');
          }
          if (key.startsWith('o.') && RegExp(r'^\d').hasMatch(base[key]!)) {
            final numbers = RegExp(r'\d+');
            expect(
              numbers.allMatches(text).map((m) => m[0]),
              orderedEquals(numbers.allMatches(base[key]!).map((m) => m[0])),
              reason: '${entry.key} $key',
            );
          }
          expect(text.trim(), isNotEmpty, reason: '${entry.key} $key');
          expect(
            slots.allMatches(text).map((m) => m[0]),
            unorderedEquals(slots.allMatches(base[key]!).map((m) => m[0])),
            reason: '${entry.key} $key',
          );
        }
        for (final q in hcqQuestions.values) {
          expect(
            q.options.toSet(),
            hasLength(q.options.length),
            reason: '${entry.key} ${q.id}',
          );
          expect(q.label, strings['q.${q.id}']);
          for (final (i, opt) in q.options.indexed) {
            expect(opt, strings['o.${q.id}.$i']);
            expect(
              q.valid({
                'selected': [i],
              }),
              isTrue,
            );
          }
        }
        expect(healthResources.map((r) => r.$1).toSet().length, 12);
        for (var i = 0; i < 12; i++) {
          expect(healthResources[i].$1, strings['resource.${i + 1}']);
          expect(resourceDescriptions[i].$1, strings['description.${i + 1}']);
          for (var j = 0; j < 3; j++) {
            expect(resourceExamples[i][j].$1, strings['example.${i + 1}.$j']);
          }
        }
        final guide = ResourceGuide(
          summaries({'circles': List.filled(12, null)}),
        );
        expect(guide.topics.length, 12);
        expect(guide.intent(guidePrompt), GuideAction.start);
      }
    },
  );

  test(
    'Every locale retains both workplace questions and common answer IDs',
    () {
      for (final catalog in catalogs.values) {
        Language.current = catalog;
        expect(hcqSections.expand((s) => s.items).length, 57);
        expect(hcqQuestions['5.12']!.options, hasLength(5));
        expect(hcqQuestions['5.14']!.options, hasLength(5));
        expect(
          hcqQuestions['5.1']!.options,
          isNot(hcqQuestions['5.2']!.options.take(3).toList()),
        );
        expect(hcqQuestions['1.6']!.other, 6);
      }
      Language.current = catalogs['it']!;
      expect(hcqQuestions['1.6']!.options[5], startsWith('Bianco'));
      expect(hcqQuestions['1.8']!.options[4], startsWith('Preferisco'));
    },
  );

  testWidgets('Only a confirmed submission starts a fresh language choice', (
    t,
  ) async {
    await t.binding.setSurfaceSize(const Size(1100, 1350));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final v = Memory()..saved = [drawing];
    var sent = 0;
    await t.pumpWidget(
      HealthCapital(
        vault: v,
        chooseLanguage: true,
        send: (upload, password) async {
          sent++;
        },
      ),
    );
    Future<void> tap(String label) async {
      final f = find.text(label);
      await t.ensureVisible(f);
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await t.pumpAndSettle();
    await tap('English');
    await tap('Review partial submission');
    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(participantLanguage.value, 'en');
    await tap('Review partial submission');
    await t.enterText(find.byType(TextField).first, link);
    await tap('Review upload');
    await tap('Confirm upload to SDU Nextcloud');
    await tap('Done');
    expect(sent, 1);
    expect(find.byType(LanguagePicker), findsOneWidget);
    expect(find.byType(LanguageFlag), findsNWidgets(6));
    expect(v.saved.single['snapshot'], isNotNull);
    await tap('Dansk');
    expect(find.text(tr('Start questionnaire')), findsOneWidget);
  });

  for (final code in languages.keys) {
    testWidgets('$code drawing and questionnaire prompt fit on a phone', (
      t,
    ) async {
      await t.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => t.binding.setSurfaceSize(null));
      Language.current = catalogs[code]!;
      await t.pumpWidget(const MaterialApp(home: PriorityEditor(it: false)));
      await t.pumpAndSettle();
      expect(find.textContaining(healthResources.first.$1), findsWidgets);
      await t.pumpWidget(const MaterialApp(home: HcqEditor()));
      await t.pumpAndSettle();
      await t.tap(find.text(tr('Next section')));
      await t.pumpAndSettle();
      expect(find.text(tr('Skip remaining questions')), findsOneWidget);
      await t.tap(find.text(tr('Answer questions')));
      await t.pumpAndSettle();
      expect(find.textContaining('1.2 ·').hitTestable(), findsOneWidget);
    });
    testWidgets('$code on a small phone retains answers on language change', (
      t,
    ) async {
      await t.binding.setSurfaceSize(const Size(360, 780));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final order = HcqOrder.create(shuffleOptions: true);
      final v = Memory()
        ..saved = [
          {
            ...order.metadata,
            'inProgress': true,
            'page': 0,
            'reviewing': false,
            'answers': {
              '1.2': {
                'selected': [0],
              },
            },
            'activityOrder': [0, 1, 2],
          },
        ];
      await t.pumpWidget(HealthCapital(vault: v, chooseLanguage: true));
      await t.pumpAndSettle();
      expect(find.byType(Home), findsNothing);
      Future<void> choose(String lang) async {
        final button = find.byKey(ValueKey('language-$lang'));
        final flag = t.widget<Image>(
          find.descendant(of: button, matching: find.byType(Image)),
        );
        final country = const {
          'en': 'gb',
          'da': 'dk',
          'it': 'it',
          'ro': 'ro',
          'sk': 'sk',
          'es': 'es',
        }[lang];
        expect(flag.image, ExactAssetImage('assets/flags/$country.png'));
        expect(flag.excludeFromSemantics, isTrue);
        await t.ensureVisible(button);
        await t.tap(button);
        await t.pumpAndSettle();
        expect(Language.current.code, lang);
      }

      await choose(code);
      expect(find.text(tr('What matters for your health?')), findsOneWidget);
      await t.tap(find.byTooltip(tr('Settings')));
      await t.pumpAndSettle();
      expect(t.widget<LanguageFlag>(find.byType(LanguageFlag)).code, code);
      await t.tap(find.text(tr('Language')));
      await t.pumpAndSettle();
      await choose(code == 'en' ? 'da' : 'en');
      await t.tap(find.byType(BackButton));
      await t.pumpAndSettle();
      final resume = find.text(tr('Resume questionnaire'));
      await t.ensureVisible(resume);
      await t.tap(resume);
      await t.pumpAndSettle();
      expect(find.text(hcqQuestions['1.2']!.options.first), findsOneWidget);
      expect(HcqOrder.restore(v.saved.single).metadata, order.metadata);
      expect(
        t
            .widget<RadioListTile<int>>(find.byType(RadioListTile<int>).first)
            .value,
        order.choices['1.2']!.first,
      );
      expect(v.saved.single['answers']['1.2']['selected'], [0]);
    });
  }
}
