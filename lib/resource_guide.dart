import 'package:twelve_cdt/language.dart';
import 'package:twelve_cdt/resource_examples.dart';
import 'package:twelve_cdt/priorities.dart';

import 'reflection.dart';
import 'types.dart';

String get guidePrompt =>
    tr('Help me think through my remaining priorities, one at a time.');

List<String> get _questions => [
  tr('How much do your relationships with friends matter to your health?'),
  tr(
    'How important to your health are your relationships with family members?',
  ),
  tr(
    'How much does your family’s history of illness matter to your own health?',
  ),
  tr(
    'How important to your health is the way you and health professionals communicate with each other?',
  ),
  tr(
    'How much do government attention and support for the health care system matter to your health?',
  ),
  tr(
    'How important is it to you that information about health and illness is available when you need it?',
  ),
  tr('What difference, if any, has your education made to your health?'),
  tr('How much does understanding another language matter to your health?'),
  tr(
    'How important to your health is having digital technology available when you need it?',
  ),
  tr(
    'How much does being able to afford medicines and health care matter to your health?',
  ),
  tr(
    'How important to your health is being able to afford healthy food of good quality?',
  ),
  tr('How much does your ability to handle stress matter to your health?'),
];

enum GuideAction { start, next, skip, revisit, pause }

/// A temporary discussion order, independent of the drawing and its rankings.
/// Only resources explicitly included in the chat are eligible.
class ResourceGuide {
  ResourceGuide(List<String> facts) {
    final names = facts
        .where((s) => s.startsWith(openPrefix))
        .expand((s) => s.substring(openPrefix.length).split(' · '))
        .toSet();
    for (final name in names) {
      final i = healthResources.indexWhere((r) => r.$1 == name);
      if (i >= 0) topics.add(i);
    }
    queue.addAll(topics);
  }
  final topics = <int>[];
  final queue = <int>[];
  final skipped = <int>{};
  final visited = <int>[];
  final discussion = ResourceDiscussion();
  bool active = false;
  bool get available => topics.isNotEmpty;
  bool get finished => queue.isEmpty;
  int? get current => active ? queue.firstOrNull : null;
  String name(int i) => healthResources[i].$1;
  int get covered => topics.length - queue.length - skipped.length;
  Iterable<int> get previous => visited.reversed.where((i) => i != current);

  Map<String, Set<int>> get _topicsByWord => _indexTopics();
  static Map<String, Set<int>> _indexTopics() {
    final index = <String, Set<int>>{};
    for (final (i, label) in healthResources.indexed) {
      for (final word in label.$1.toLowerCase().split(RegExp(r'[^a-z]+'))) {
        if (const {
          'about',
          'with',
          'other',
          'able',
          'understand',
        }.contains(word)) {
          continue;
        }
        (index[word] ??= <int>{}).add(i);
      }
    }
    return index;
  }

  int? revisitTarget(String text) {
    final s = text.toLowerCase();
    if (!RegExp(r'\b(revisit|go back to|return to|back to)\b').hasMatch(s)) {
      return null;
    }
    if (s.contains('skipped')) {
      return previous.where(skipped.contains).firstOrNull;
    }
    final exact = previous
        .where((i) => s.contains(name(i).toLowerCase()))
        .firstOrNull;
    if (exact != null) return exact;
    // Allow a short topic name only when it identifies a single resource.
    final matches = <int>{};
    for (final word
        in s.split(RegExp(r'[^a-z]+')).where((w) => w.length >= 4)) {
      final ids = _topicsByWord[word];
      if (ids != null && ids.length == 1) matches.add(ids.single);
    }
    return matches.length == 1 && previous.contains(matches.single)
        ? matches.single
        : null;
  }

  GuideAction? intent(String message) {
    if (!available) return null;
    final text = message.trim().toLowerCase();
    if (text == guidePrompt.toLowerCase()) return GuideAction.start;
    if (active && text == tr('Next').toLowerCase()) return GuideAction.next;
    if (active && text == tr('Skip').toLowerCase()) return GuideAction.skip;
    if (active && text == tr('Pause guide').toLowerCase()) {
      return GuideAction.pause;
    }
    if (text == tr('Resume').toLowerCase()) return GuideAction.start;
    if (revisitTarget(message) != null) return GuideAction.revisit;
    final s = message
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim();
    if (RegExp(
          r'\b(remaining|remainder|undrawn|unranked|unfilled|not drawn|left to draw|still open|other [0-9]+|other (ones|priorities|resources)|rest of (my|the)|the rest|haven t drawn|left blank)\b',
        ).hasMatch(s) &&
        RegExp(
          r'\b(help|discuss|walk|guide|think|explore|reflect|talk|go through|work through|one at a time|one by one|start|take me through|ask me|pick one)\b',
        ).hasMatch(s)) {
      return GuideAction.start;
    }
    if (visited.isEmpty) return null;
    if (RegExp(
      r'^(please )?(go back|previous|revisit|back)( one| resource)?( please)?$',
    ).hasMatch(s)) {
      return GuideAction.revisit;
    }
    if (s == 'resume' || s == 'resume guide') return GuideAction.start;
    if (!active) return null;
    if (RegExp(
      r'^(please )?(skip|pass)( this| this one| this resource| it)?( for now)?( please)?$',
    ).hasMatch(s)) {
      return GuideAction.skip;
    }
    if (RegExp(
      r'^(please )?(next|continue|move on|let s move on|go on|go to the next|next one)( resource| priority| one| question)?( please)?$',
    ).hasMatch(s)) {
      return GuideAction.next;
    }
    if ([
      'pause',
      'pause guide',
      'stop',
      'stop guide',
      'end guide',
      'exit guide',
      'free chat',
    ].contains(s)) {
      return GuideAction.pause;
    }
    return null;
  }

  String navigate(GuideAction action, {int? target}) {
    if (action == GuideAction.pause) {
      active = false;
      return tr('Guide paused. You can resume here whenever you like.');
    }
    if (action == GuideAction.revisit) {
      final i = target ?? previous.firstOrNull;
      if (i == null || !previous.contains(i)) {
        return tr('There’s no earlier resource to revisit yet.');
      }
      queue.remove(i);
      skipped.remove(i);
      queue.insert(0, i);
    } else if (current != null &&
        (action == GuideAction.next || action == GuideAction.skip)) {
      final i = queue.removeAt(0);
      if (action == GuideAction.skip) skipped.add(i);
    }
    active = queue.isNotEmpty;
    if (!active) {
      return skipped.isEmpty
          ? tr(
              'You’ve reached the end. You can revisit a resource or return to your drawing.',
            )
          : tr(
              "You’ve reached the end. You skipped {0}. Use Revisit to return to any of them.",
              [skipped.length],
            );
    }
    final i = current!;
    visited.remove(i);
    visited.add(i);
    final turns = discussion.turns(i);
    final question = turns.isEmpty ? _questions[i] : turns.last['content'];
    return '**${name(i)}**\n\n$question';
  }

  List<Data> messages(String text) => discussion.messages(current!, text);
  void remember(String text, String response) =>
      discussion.remember(current!, text, response);
}

class ResourceDiscussion {
  final _turns = <int, List<Data>>{};
  List<Data> turns(int i) => List.unmodifiable(_turns[i] ?? const <Data>[]);
  String opening(int i, {bool notImportant = false}) => notImportant
      ? tr(
          'You marked this as “Not important to me”. You can move on or change your answer.',
        )
      : _questions[i];
  List<Data> messages(
    int i,
    String text, {
    List<Data>? history,
    bool notImportant = false,
  }) {
    final turns = history ?? _turns[i] ?? [];
    final context = conversation([], turns, text);
    final examples = resourceExamples[i].map((pair) => pair.$1).join(' ');
    context.first['content'] =
        '''$instructions
This is a guided 12-CDT discussion. The ONLY topic for this turn is "${healthResources[i].$1}". ${resourceDescriptions[i].$1}
Guide: ${opening(i, notImportant: notImportant)}
${notImportant ? 'This resource is answered with zero area. Accept the answer. Respond only to what the person asks. Do not ask for a reason, a follow-up or a circle.' : 'Ask ONE short, specific follow-up about a detail they mentioned.'}
Respond to the person's latest message about this topic. Answer a direct question if asked. Explore how much this matters to their health. Never infer importance from how much they have, what they use, its cost or how often they use it. Avoid putting words in their mouth or repeating the last question. ${notImportant ? '' : 'If they are unsure, offer one of these optional examples in their language. Never assume an example describes them. $examples'} Avoid lists, other topics, comparing priorities, or asking them to pick a topic. Do not prescribe a circle size. The app handles navigation. Respect a wish not to elaborate. Use plain language.''';
    return context;
  }

  void remember(int i, String text, String response) {
    (_turns[i] ??= []).addAll([
      {'role': 'user', 'content': text},
      {'role': 'assistant', 'content': response},
    ]);
  }
}
