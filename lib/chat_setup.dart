import 'package:twelve_cdt/language.dart';
import 'package:flutter/material.dart';

import 'chat_settings.dart';
import 'chat_view.dart';
import 'reflection.dart';
import 'types.dart';

class ChatTopics extends StatefulWidget {
  const ChatTopics({
    super.key,
    required this.entries,
    this.focus,
    this.exchanges = const [],
    this.onExchange,
  });
  final List<Data> entries;
  final Data? focus;
  final List<Data> exchanges;
  final void Function(bool, List<Data>)? onExchange;
  @override
  State<ChatTopics> createState() => _TopicsState();
}

typedef _Source = ({Data entry, List<String> facts, bool written});

class _TopicsState extends State<ChatTopics> {
  final selected = <String>{};
  final sources = <_Source>[];
  ChatProfile? profile;
  @override
  void initState() {
    super.initState();
    for (final draw in [true, false]) {
      final list = widget.entries.where(
        (e) => e.containsKey('circles') == draw,
      );
      if (list.isEmpty) continue;
      final item = list.contains(widget.focus) ? widget.focus! : list.first;
      final facts = summaries(item);
      sources.add((entry: item, facts: facts, written: false));
      final text = writtenResponses(item);
      if (text.isNotEmpty) {
        sources.add((entry: item, facts: text, written: true));
        if (widget.focus == null || widget.focus == item) selected.addAll(text);
      }
      if (widget.focus == null || widget.focus == item) selected.addAll(facts);
    }

    refresh();
  }

  Future<void> refresh() async {
    final next = await ChatProfile.load();
    if (mounted) setState(() => profile = next);
  }

  Future<void> configure() async {
    await openChatSettings(context);
    if (mounted) await refresh();
  }

  void start() {
    final choice = profile!;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ChatView(
          previous: [
            for (final e in widget.exchanges)
              if (e['local'] == !choice.remote)
                ...(e['pair'] as List).cast<Data>(),
          ],
          onExchange: widget.onExchange == null
              ? null
              : (pair) => widget.onExchange!(!choice.remote, pair),
          engine: choice.create(),
          label: choice.label,
          facts: selected.toList(),
          entries: widget.entries,
        ),
      ),
    );
  }

  Widget source(_Source group) {
    final e = group.entry, facts = group.facts;
    final picked = facts.where(selected.contains).length;
    return Card(
      elevation: 0,
      child: ExpansionTile(
        leading: Checkbox(
          tristate: true,
          value: picked == 0
              ? false
              : picked == facts.length
              ? true
              : null,
          onChanged: facts.isEmpty
              ? null
              : (_) => setState(() {
                  if (picked == facts.length) {
                    selected.removeAll(facts);
                  } else {
                    selected.addAll(facts);
                  }
                }),
        ),
        title: Text(
          group.written
              ? (e.containsKey('circles')
                    ? tr('Drawing note')
                    : tr('HCQ write-ins'))
              : e.containsKey('circles')
              ? tr('12-CDT priorities')
              : tr('HCQ responses'),
        ),
        subtitle: Text(
          facts.isEmpty
              ? tr('No shareable answers in this entry')
              : '${e['inProgress'] == true ? "${tr('In progress')} · " : ""}${e['date']} · ${tr('{0} of {1} selected', [picked, facts.length])}',
        ),
        children: [
          for (final f in facts)
            CheckboxListTile(
              value: selected.contains(f),
              title: Text(f),
              onChanged: (v) => setState(() {
                if (v == true) {
                  selected.add(f);
                } else {
                  selected.remove(f);
                }
              }),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready = profile?.ready == true;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Talk it through'))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: FilledButton(
            onPressed: profile == null
                ? null
                : !ready
                ? configure
                : start,
            child: Text(
              !ready
                  ? tr('Open chat settings')
                  : profile!.remote
                  ? tr('Start UCloud AI chat')
                  : tr('Start private chat'),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                ListTile(
                  leading: Icon(
                    profile?.remote == true
                        ? Icons.cloud_outlined
                        : Icons.devices,
                  ),
                  title: Text(profile?.status ?? tr('Checking chat settings…')),
                  trailing: const Icon(Icons.settings_outlined),
                  onTap: configure,
                ),
                if (sources.isNotEmpty)
                  Text(
                    tr('What should we discuss?'),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                const SizedBox(height: 8),
                if (sources.isNotEmpty)
                  Text(
                    profile?.remote == true
                        ? tr(
                            'UCloud AI receives selected items, including any selected notes and write-ins, when you send a message.',
                          )
                        : tr(
                            'Expand a section to choose individual answers. Notes and write-ins can be selected separately.',
                          ),
                  ),
                for (final group in sources) source(group),
                if (selected.isEmpty)
                  Text(
                    tr(
                      'Start without sharing assessment answers. You can add them later.',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
