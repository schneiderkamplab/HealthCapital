import 'package:twelve_cdt/resource_examples.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdu_health_capital/chat_view.dart';
import 'package:sdu_health_capital/inference.dart';
import 'package:sdu_health_capital/reflection.dart';
import 'package:sdu_health_capital/resource_guide.dart';
import 'package:sdu_health_capital/types.dart';
import 'package:twelve_cdt/priorities.dart';

class FixtureModel extends Inference {
  FixtureModel()
    : super.api(Uri.parse('https://example.invalid'), 'fixture', '');
  final calls = <List<Data>>[];
  @override
  Future<String> reply(List<Data> messages) async {
    calls.add(messages);
    return 'How much would it help to prepare notes?';
  }
}

List<String> selection(Set<int> drawn) => summaries({
  'circles': [
    for (int i = 0; i < 12; i++)
      if (drawn.contains(i)) {'x': 0, 'y': 0, 'r': 95} else null,
  ],
});
void main() {
  test('Every guided topic uses its own label, explanation and three help examples', () {
    final guide = ResourceDiscussion();
    expect(resourceExamples, hasLength(healthResources.length));
    for (final (i, label) in healthResources.indexed) {
      final prompt =
          guide.messages(i, 'Can you give an example?').first['content']
              as String;
      expect(prompt, contains(label.$1));
      expect(prompt, contains(resourceDescriptions[i].$1));
      expect(prompt, contains(guide.opening(i)));
      expect(resourceExamples[i], hasLength(3));
      final zero =
          guide.messages(i, 'What next?', notImportant: true).first['content']
              as String;
      for (final (j, examples) in resourceExamples.indexed) {
        for (final example in examples) {
          expect(example.$2, isNotEmpty);
          expect(prompt.contains(example.$1), i == j);
          expect(zero, isNot(contains(example.$1)));
        }
      }
    }
  });

  test(
    'Only remaining resources, retaining topic history across skip and revisit',
    () {
      final g = ResourceGuide(selection({0, 1, 2}));
      for (final s in [
        guidePrompt,
        'Help me with the remaining',
        'You should help me to think through the other 9 remaining ones.',
        'Can we discuss the rest one by one?',
      ]) {
        expect(g.intent(s), GuideAction.start);
      }
      expect(g.intent('What stands out in my answers?'), isNull);
      expect(g.navigate(GuideAction.start), contains(g.name(3)));
      g.remember('Synthetic answer', 'Follow-up?');
      g.navigate(g.intent('skip this one')!);
      expect(g.current, 4);
      expect(
        g.messages('Why?').toString(),
        isNot(contains('Synthetic answer')),
      );
      expect(g.revisitTarget('Can we revisit the skipped one?'), 3);
      expect(
        g.navigate(GuideAction.revisit, target: 3),
        contains('Follow-up?'),
      );
      expect(
        g.messages('Tell me more').toString(),
        contains('Synthetic answer'),
      );
      for (int i = 3; i < 12; i++) {
        expect(g.current, i);
        g.navigate(GuideAction.next);
      }
      expect(g.covered, 9);
      expect(g.finished, true);
      expect(g.active, false);
      expect(g.revisitTarget('Go back to managing stress'), 11);
      expect(g.revisitTarget('Go back to my ability to handle stress'), 11);
      expect(g.revisitTarget('Revisit digital technology'), 8);
      expect(g.revisitTarget('Revisit health'), isNull);
      expect(g.revisitTarget('Revisit food and stress'), isNull);
      expect(g.revisitTarget('Revisit friends'), isNull);
    },
  );
  test('Never offer or infer excluded resources', () {
    expect(
      ResourceGuide(['Priority 1 · My relationships with friends'])
          .intent(guidePrompt),
      isNull,
    );
    final guide = ResourceGuide(selection({1, 3, 5, 7, 9, 11}));
    expect(guide.topics, [0, 2, 4, 6, 8, 10]);
    guide.navigate(GuideAction.start);
    guide.navigate(GuideAction.pause);
    expect(guide.current, isNull);
    guide.navigate(GuideAction.start);
    expect(guide.current, 0);
  });
  testWidgets('Typed request, scoped follow-up and controls on a phone', (
    t,
  ) async {
    t.view.physicalSize = const Size(375, 780);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final model = FixtureModel();
    await t.pumpWidget(
      MaterialApp(
        home: ChatView(
          engine: model,
          label: 'Fixture',
          facts: selection({0, 1, 2}),
        ),
      ),
    );
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pumpAndSettle();
    }

    Future<void> send(String s) async {
      await t.enterText(find.byType(TextField), s);
      await tap(find.byTooltip('Send'));
    }

    await send('Help me with my remaining priorities');
    expect(model.calls, isEmpty);
    expect(find.text(healthResources[3].$1), findsOneWidget);
    await send('I forget my questions.');
    expect(
      model.calls.single.toString(),
      isNot(contains('My relationships with friends')),
    );
    expect(
      model.calls.single.toString(),
      isNot(contains(healthResources[4].$1)),
    );
    await tap(find.text('Next'));
    await tap(find.text('Skip'));
    expect(find.text(healthResources[5].$1), findsOneWidget);
    await tap(find.byTooltip('Revisit a resource'));
    await tap(find.text('${healthResources[4].$1} · Skipped'));
    expect(find.text(healthResources[4].$1), findsOneWidget);
    await send('Next');
    expect(find.text(healthResources[5].$1), findsOneWidget);
    await tap(find.byTooltip('Pause guide'));
    await tap(find.text('Resume'));
    expect(find.text(healthResources[5].$1), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
