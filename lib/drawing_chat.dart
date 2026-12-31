import 'package:twelve_cdt/language.dart';

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:twelve_cdt/editor.dart' show GuideBuilder;
import 'package:twelve_cdt/priorities.dart';

import 'chat_settings.dart';
import 'inference.dart';
import 'resource_guide.dart';
import 'types.dart';

typedef DrawingModel = ({Inference engine, String label});

/// Keeps the conversation alive across editor layouts, including review.
class GuidedDrawing extends StatefulWidget {
  const GuidedDrawing({super.key, required this.builder, this.model});
  final Widget Function(GuideBuilder) builder;
  final DrawingModel? model;
  @override
  State<GuidedDrawing> createState() => _GuidedDrawingState();
}

class _GuidedDrawingState extends State<GuidedDrawing> {
  final discussion = ResourceDiscussion();
  final drafts = <int, TextEditingController>{};
  final errors = <int, String>{};
  late DrawingModel? model = widget.model;
  List<Data>? records;
  late ValueChanged<List<Data>> persist;
  void publish(List<Data> next) {
    records = List.unmodifiable(next);
    persist(records!);
  }

  int? pending;
  bool cancelled = false;

  @override
  void dispose() {
    for (final draft in drafts.values) {
      draft.dispose();
    }
    unawaited(model?.engine.close());
    super.dispose();
  }

  late final Future<void> initial;
  @override
  void initState() {
    super.initState();
    initial = model == null ? restore() : Future.value();
  }

  Future<void> restore() async {
    final profile = await ChatProfile.load();
    if (!mounted) return;
    setState(
      () => model = profile.ready
          ? (engine: profile.create(), label: profile.label)
          : null,
    );
  }

  Future<void> choose() async {
    await initial;
    if (!mounted || pending != null) return;
    await openChatSettings(context);
    if (!mounted) return;
    await model?.engine.close();
    await restore();
  }

  Future<void> send(int i, bool notImportant) async {
    final draft = drafts[i]!;
    final text = draft.text.trim();
    if (text.isEmpty || pending != null) return;
    await initial;
    if (!mounted) return;
    if (model == null) {
      await choose();
      return;
    }
    if (!mounted || model == null || pending != null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      pending = i;
      cancelled = false;
      errors.remove(i);
    });
    final local = model!.engine.local != null;
    final history = [
      for (final entry in records!)
        if (entry['resource'] == i + 1 &&
            entry['local'] == local &&
            entry['reply'] != null)
          ..._messagesOf(entry),
    ];
    final sent = <String, dynamic>{
      'resource': i + 1,
      'opening': discussion.opening(i, notImportant: notImportant),
      'local': local,
      'sentAt': DateTime.now().toUtc().toIso8601String(),
      'message': text,
    };
    publish([...records!, sent]);
    draft.clear();
    try {
      final answer = await model!.engine.reply(
        discussion.messages(
          i,
          text,
          history: history,
          notImportant: notImportant,
        ),
      );
      if (!mounted || cancelled) return;
      publish([
        ...records!.take(records!.length - 1),
        {
          ...sent,
          'reply': answer,
          'repliedAt': DateTime.now().toUtc().toIso8601String(),
        },
      ]);
    } catch (e) {
      if (mounted && !cancelled) {
        errors[i] = e is Problem
            ? e.message
            : tr('Could not reply. Try again.');
      }
    } finally {
      if (mounted) {
        if (records!.last['reply'] == null) draft.text = text;
        setState(() => pending = null);
      }
    }
  }

  Widget panel(
    int i,
    bool notImportant,
    VoidCallback? skip,
    List<Data> saved,
    ValueChanged<List<Data>> save,
  ) {
    records ??= saved;
    persist = save;
    final draft = drafts.putIfAbsent(i, TextEditingController.new);
    final turns = records!
        .where((e) => e['resource'] == i + 1)
        .expand(_messagesOf)
        .toList();
    final engine = model?.engine;
    final status = engine == null
        ? tr('Set up chat in Settings')
        : engine.local == null
        ? 'UCloud AI'
        : tr('On device');
    return Material(
      color: const Color(0xfff6f7f2),
      child: LayoutBuilder(
        builder: (context, box) {
          final compact = box.maxHeight < 165;
          return Column(
            key: ValueKey(i),
            children: [
              if (!compact)
                Padding(
                  padding: const EdgeInsets.only(left: 14, right: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${i + 1} · ${healthResources[i].$1}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (skip != null)
                        TextButton(onPressed: skip, child: Text(tr('Skip'))),
                      IconButton(
                        tooltip: tr('Chat settings'),
                        onPressed: pending == null ? choose : null,
                        icon: Icon(
                          engine == null
                              ? Icons.tune
                              : engine.local == null
                              ? Icons.cloud_outlined
                              : Icons.devices,
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: ListView(
                  reverse:
                      turns.isNotEmpty || pending == i || errors.containsKey(i),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  children: [
                    if (errors[i] != null)
                      Text(
                        errors[i]!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (pending == i) const LinearProgressIndicator(),
                    if (pending != null && pending != i)
                      Text(
                        tr("Waiting for a reply about {0}…", [
                          healthResources[pending!].$1,
                        ]),
                      ),
                    for (final turn in turns.reversed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: turn['role'] == 'user'
                            ? Align(
                                alignment: Alignment.centerRight,
                                child: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xffd9eee2),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Text(turn['content'] as String),
                                ),
                              )
                            : Text(turn['content'] as String),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        discussion.opening(i, notImportant: notImportant),
                        style: const TextStyle(fontSize: 16, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
              if (box.maxHeight > 285)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    notImportant
                        ? tr("Answered · 0% area · {0}", [status])
                        : tr("Draw when ready, or talk it through. {0}.", [
                            status,
                          ]),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(6),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: draft,
                        readOnly: pending == i,
                        onTapOutside: (_) =>
                            FocusManager.instance.primaryFocus?.unfocus(),
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => send(i, notImportant),
                        decoration: InputDecoration(
                          isDense: true,
                          border: const OutlineInputBorder(),
                          hintText: pending == i
                              ? tr('Thinking…')
                              : engine == null
                              ? tr('Talk it through…')
                              : tr("Reply · {0}", [status]),
                        ),
                      ),
                    ),
                    if (pending != null)
                      IconButton(
                        tooltip: tr('Stop reply'),
                        icon: const Icon(Icons.stop_circle_outlined),
                        onPressed: () {
                          cancelled = true;
                          engine?.stop();
                        },
                      )
                    else
                      IconButton(
                        tooltip: engine == null
                            ? tr('Open chat settings')
                            : tr('Send message'),
                        icon: Icon(
                          engine == null
                              ? Icons.settings_outlined
                              : Icons.send_rounded,
                        ),
                        onPressed: engine == null
                            ? choose
                            : () => send(i, notImportant),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => widget.builder(panel);
}

Iterable<Data> _messagesOf(Data entry) sync* {
  yield {'role': 'user', 'content': entry['message']};
  if (entry['reply'] != null) {
    yield {'role': 'assistant', 'content': entry['reply']};
  }
}

class SavedDiscussions extends StatelessWidget {
  const SavedDiscussions(this.records, {super.key});
  final List<Data> records;
  @override
  Widget build(BuildContext context) => ExpansionTile(
    title: Text(tr('Guided chats')),
    children: [
      for (final number in records.map((e) => e['resource'] as int).toSet())
        ExpansionTile(
          title: Text('$number · ${healthResources[number - 1].$1}'),
          children: [
            ListTile(
              title: Text(
                records.firstWhere((e) => e['resource'] == number)['opening']
                    as String,
              ),
            ),
            for (final e in records.where((e) => e['resource'] == number)) ...[
              ListTile(
                title: Text(tr('You')),
                subtitle: Text(e['message'] as String),
              ),
              ListTile(
                title: Text(e['local'] == true ? tr('On device') : 'UCloud AI'),
                subtitle: Text(
                  e['reply'] as String? ?? tr('No reply received.'),
                ),
              ),
            ],
          ],
        ),
    ],
  );
}
