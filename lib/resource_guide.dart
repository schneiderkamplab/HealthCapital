import 'package:twelve_cdt/priorities.dart';

import 'reflection.dart';
import 'types.dart';

const guidePrompt =
    'Help me think through my remaining priorities, one at a time.';

const _questions = [
  'When does support from a friend make a difference to your health, if at all?',
  'How do your relationships with family affect how you look after yourself?',
  'How much does knowing about illnesses in your family matter to the decisions you make about your health?',
  'Think of a visit with a care provider. How important is it to you to have time to ask questions and understand the answers?',
  'What difference, if any, does publicly funded care make to how you look after your health?',
  'When you have a health question, how important is it to be able to find information you trust?',
  'When do skills you learned at school or through training help you look after your health?',
  'How much does being able to understand health information in another language matter to you?',
  'How important is access to a phone, computer or the internet for managing your health?',
  'How much does being able to pay for appointments or medicines matter to your health?',
  'What difference does the cost of nutritious food make to how you eat?',
  'How important is having time and ways to recover from stress in your daily life?',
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

  int? revisitTarget(String text) {
    final s = text.toLowerCase();
    if (!RegExp(r'\b(revisit|go back to|return to|back to)\b').hasMatch(s)) {
      return null;
    }
    if (s.contains('skipped')) {
      return previous.where(skipped.contains).firstOrNull;
    }
    return previous.where((i) => s.contains(name(i).toLowerCase())).firstOrNull;
  }

  GuideAction? intent(String message) {
    if (!available) return null;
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
      return 'Guide paused. You can resume here whenever you like.';
    }
    if (action == GuideAction.revisit) {
      final i = target ?? previous.firstOrNull;
      if (i == null || !previous.contains(i)) {
        return 'There’s no earlier resource to revisit yet.';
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
          ? 'You’ve reached the end. You can revisit a resource or return to your drawing.'
          : 'You’ve reached the end. You skipped ${skipped.length}. Use Revisit to return to any of them.';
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
  String opening(int i) => _questions[i];
  List<Data> messages(int i, String text, {List<Data>? history}) {
    final turns = history ?? _turns[i] ?? [];
    final context = conversation([], turns, text);
    context.first['content'] =
        '''$instructions
This is a guided 12-CDT discussion. The ONLY topic for this turn is "${healthResources[i].$1}". ${resourceDescriptions[i].$1}
Opening question asked by the guide: ${_questions[i]}
Respond to the person's latest message about this topic. Answer a direct question if asked. Ask ONE short, specific follow-up about a detail they mentioned. Never infer importance from what they use, its cost or how often they use it. Avoid putting words in their mouth or repeating the last question. If they are unsure, offer one everyday example. Avoid lists, other topics, comparing priorities, or asking them to pick a topic. Do not prescribe a circle size. The app handles navigation. Respect a wish not to elaborate. Use plain language.''';
    return context;
  }

  void remember(int i, String text, String response) {
    (_turns[i] ??= []).addAll([
      {'role': 'user', 'content': text},
      {'role': 'assistant', 'content': response},
    ]);
  }
}
