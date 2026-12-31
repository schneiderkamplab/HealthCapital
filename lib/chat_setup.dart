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

class _TopicsState extends State<ChatTopics> {
  final selected = <String>{};
  final sources = <MapEntry<Data, List<String>>>[];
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
      sources.add(MapEntry(item, facts));
      final text = writtenResponses(item);
      if (text.isNotEmpty) {
        sources.add(MapEntry(item, text));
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

  Widget source(MapEntry<Data, List<String>> group) {
    final e = group.key, facts = group.value;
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
          facts.isNotEmpty && isWritten(facts.first)
              ? (e.containsKey('circles') ? 'Drawing note' : 'HCQ write-ins')
              : e.containsKey('circles')
              ? '12-CDT priorities'
              : 'HCQ responses',
        ),
        subtitle: Text(
          facts.isEmpty
              ? 'No shareable answers in this entry'
              : '${e['inProgress'] == true ? "In progress · " : ""}${e['date']} · $picked of ${facts.length} selected',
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
      appBar: AppBar(title: const Text('Talk it through')),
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
                  ? 'Open chat settings'
                  : profile!.remote
                  ? 'Start UCloud AI chat'
                  : 'Start private chat',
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
                  title: Text(profile?.status ?? 'Checking chat settings…'),
                  trailing: const Icon(Icons.settings_outlined),
                  onTap: configure,
                ),
                if (sources.isNotEmpty)
                  Text(
                    'What should we discuss?',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                const SizedBox(height: 8),
                if (sources.isNotEmpty)
                  Text(
                    profile?.remote == true
                        ? 'UCloud AI receives selected items, including any selected notes and write-ins, when you send a message.'
                        : 'Expand a section to choose individual answers. Notes and write-ins can be selected separately.',
                  ),
                for (final group in sources) source(group),
                if (selected.isEmpty)
                  const Text(
                    'Start without sharing assessment answers. You can add them later.',
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
