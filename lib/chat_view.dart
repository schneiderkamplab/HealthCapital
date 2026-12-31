import 'package:twelve_cdt/language.dart';

import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'inference.dart';
import 'types.dart';
import 'reflection.dart';
import 'resource_guide.dart';
import 'guide_bar.dart';
import 'study_view.dart';

class ChatView extends StatefulWidget {
  const ChatView({
    super.key,
    required this.engine,
    required this.label,
    required this.facts,
    this.entries = const [],
    this.previous = const [],
    this.onExchange,
  });
  final Inference engine;
  final String label;
  final List<String> facts;
  final List<Data> entries, previous;
  final ValueChanged<List<Data>>? onExchange;
  @override
  State<ChatView> createState() => _ChatViewState();
}

class _ChatViewState extends State<ChatView> {
  late final history = List<Data>.of(widget.previous);
  final input = TextEditingController();
  final scroll = ScrollController();
  bool busy = false;
  String? error;
  @override
  void dispose() {
    unawaited(widget.engine.close());
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  void bottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && scroll.hasClients) {
      scroll.jumpTo(scroll.position.maxScrollExtent);
    }
  });
  Future<void> review() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Included in this chat')),
        content: SizedBox(
          width: 510,
          child: ListView(
            shrinkWrap: true,
            children: [
              if (widget.engine.uri != null)
                SelectableText(widget.engine.uri.toString()),
              for (final f in widget.facts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(f),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(tr('Close')),
          ),
        ],
      ),
    );
  }

  void share() {
    if (busy || widget.engine.local == null || history.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => StudyView(
          entries: widget.entries,
          transcript: List.unmodifiable(history),
        ),
      ),
    );
  }

  late final guide = ResourceGuide(widget.facts);

  void navigate(GuideAction action, {int? target, String? typed}) {
    if (busy) return;
    final request =
        typed ??
        switch (action) {
          GuideAction.start => tr('Resume guide'),
          GuideAction.next => tr('Next'),
          GuideAction.skip => tr('Skip'),
          GuideAction.revisit => tr("Revisit {0}", [guide.name(target!)]),
          GuideAction.pause => tr('Pause guide'),
        };
    setState(() {
      error = null;
      history.add({'role': 'user', 'content': request});
      history.add({
        'role': 'assistant',
        'content': guide.navigate(action, target: target),
      });
      if (typed != null) input.clear();
    });
    widget.onExchange?.call(history.sublist(history.length - 2));
    bottom();
  }

  Future<void> send() async {
    final s = input.text.trim();
    if (s.isEmpty || busy) return;
    final action = guide.intent(s);
    if (action != null) {
      navigate(action, typed: s, target: guide.revisitTarget(s));
      return;
    }
    final messages = guide.active
        ? guide.messages(s)
        : conversation(widget.facts, history, s);
    setState(() {
      busy = true;
      error = null;
      history.add(messages.last);
      input.clear();
    });
    bottom();
    try {
      final text = await widget.engine.reply(messages);
      if (mounted) {
        if (guide.active) guide.remember(s, text);
        setState(() => history.add({'role': 'assistant', 'content': text}));
        widget.onExchange?.call(history.sublist(history.length - 2));
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          history.removeLast();
          input.text = s;
          error = e is Problem ? e.message : tr('Could not answer. Try again.');
        });
      }
    } finally {
      if (mounted) {
        setState(() => busy = false);
        bottom();
      }
    }
  }

  Widget bubble(Data m) {
    final mine = m['role'] == 'user';
    final pieces = (m['content'] as String).split('**');
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 580),
        padding: const EdgeInsets.all(14),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: mine ? const Color(0xffd9eee2) : Colors.white,
          borderRadius: BorderRadius.circular(18),
        ),
        child: SelectableText.rich(
          TextSpan(
            style: const TextStyle(fontSize: 16, height: 1.45),
            children: [
              for (final (i, p) in pieces.indexed)
                TextSpan(
                  text: p,
                  style: i.isOdd
                      ? const TextStyle(fontWeight: FontWeight.bold)
                      : null,
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(tr('Reflection')),
      actions: [
        if (widget.onExchange == null &&
            widget.engine.local != null &&
            history.isNotEmpty)
          IconButton(
            tooltip: tr('Share with study'),
            onPressed: busy ? null : share,
            icon: const Icon(Icons.cloud_upload_outlined),
          ),
        IconButton(
          onPressed: busy ? null : review,
          tooltip: tr('Review included items'),
          icon: const Icon(Icons.fact_check_outlined),
        ),
      ],
    ),
    body: SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 780),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr("{0} · {1} · {2} items", [
                    widget.engine.uri == null ? tr('On device') : 'UCloud AI',
                    widget.label,
                    widget.facts.length,
                  ]),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.onExchange == null
                      ? tr(
                          'Temporary chat · AI can make mistakes. For reflection only.',
                        )
                      : tr('Saved with this response · AI can make mistakes.'),
                ),
                Expanded(
                  child: ListView(
                    controller: scroll,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    children: [
                      if (history.isEmpty) ...[
                        Text(
                          tr('Where would you like to begin?'),
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 14),
                        for (final suggestion in [
                          if (guide.available) guidePrompt,
                          if (widget.facts.isNotEmpty)
                            tr('What stands out in my answers?')
                          else
                            tr('Help me explore my health priorities.'),
                          tr(
                            'What resources could help me with what matters most?',
                          ),
                          tr('Help me choose one small step for this week.'),
                        ])
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: OutlinedButton(
                              onPressed: () => input.text = suggestion,
                              child: Text(suggestion),
                            ),
                          ),
                      ],
                      for (final m in history) bubble(m),
                      if (!busy &&
                          history.isNotEmpty &&
                          widget.engine.local != null)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: share,
                            icon: const Icon(Icons.cloud_upload_outlined),
                            label: Text(tr('Share with study')),
                          ),
                        ),
                      if (busy) const LinearProgressIndicator(),
                      if (error != null)
                        Text(
                          error!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                    ],
                  ),
                ),
                if (guide.visited.isNotEmpty)
                  GuideBar(guide: guide, navigate: navigate, enabled: !busy),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: CallbackShortcuts(
                        bindings: {
                          if (defaultTargetPlatform == TargetPlatform.windows ||
                              defaultTargetPlatform == TargetPlatform.linux ||
                              defaultTargetPlatform == TargetPlatform.macOS)
                            const SingleActivator(LogicalKeyboardKey.enter):
                                send,
                        },
                        child: TextField(
                          controller: input,
                          readOnly: busy,
                          minLines: 1,
                          maxLines: 4,
                          maxLength: 1300,
                          decoration: InputDecoration(
                            hintText: guide.active
                                ? tr('Reply or ask a question')
                                : tr('Write a message'),
                            counterText: '',
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: busy ? widget.engine.stop : send,
                      tooltip: busy ? tr('Stop') : tr('Send'),
                      icon: Icon(busy ? Icons.stop : Icons.arrow_upward),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
