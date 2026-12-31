import 'dart:io';

import 'package:twelve_cdt/priorities.dart';

import 'package:flutter/material.dart';
import 'package:sdu_health_capital/inference.dart';
import 'package:sdu_health_capital/model_files.dart';
import 'package:sdu_health_capital/reflection.dart';
import 'package:sdu_health_capital/resource_guide.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const MaterialApp(
      home: Scaffold(body: Center(child: Text('Offline Gemma 4 E4B fixture'))),
    ),
  );
  final engine = Inference.local(ModelPreset.gemma.file!);
  try {
    final guide = ResourceGuide(
      summaries({
        'circles': [
          for (int i = 0; i < 12; i++)
            if (i < 3) {'x': 0, 'y': 0, 'r': 100 + i} else null,
        ],
      }),
    );
    const replies = [
      'I often forget what I meant to ask when I get there.',
      'It helps if the cost of a visit is covered.',
      'How can I weigh this if I rarely look things up?',
      'I learned how to read charts in school.',
      'I read instructions in two languages.',
      'I book appointments on my phone.',
      'I am unsure how much this matters.',
      'Prices affect my shopping choices.',
      'A short walk after work helps me unwind.',
    ];
    Future<void> check(String input) async {
      final messages = guide.messages(input);
      if (healthResources
          .take(3)
          .any((pair) => messages.toString().contains(pair.$1))) {
        throw StateError('Excluded topic');
      }
      final reply = await engine.reply(messages);
      debugPrint('TOPIC ${guide.current}: $reply');
      if ([
        for (final pair in healthResources.take(3)) pair.$1.toLowerCase(),
        'which resource',
        'which priority',
      ].any(reply.toLowerCase().contains)) {
        throw StateError('Off topic');
      }
      guide.remember(input, reply);
    }

    debugPrint(
      guide.navigate(guide.intent('Help me with the remaining priorities')!),
    );
    for (var i = 3; i < 12; i++) {
      if (guide.current != i) throw StateError('Wrong order');
      if (i != 4) await check(replies[i - 3]);
      if (i == 3) await check('Making notes beforehand could help.');
      debugPrint(guide.navigate(i == 4 ? GuideAction.skip : GuideAction.next));
    }
    guide.navigate(GuideAction.revisit, target: 4);
    await check(replies[1]);
    guide.navigate(GuideAction.next);
    if (guide.covered != 9 || !guide.finished) throw StateError('Incomplete');
    debugPrint('E4B FIXTURE PASSED');
    await engine.close();
    exit(0);
  } catch (e, st) {
    debugPrint('FAILED $e $st');
    exit(1);
  }
}
