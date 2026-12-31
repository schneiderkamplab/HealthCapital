import 'chat_settings.dart';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DrawingSettings {
  DrawingSettings({
    this.shuffleActivities = true,
    this.freehand = true,
    this.allowMode = true,
    this.randomize = true,
    this.advance = false,
    this.allowAdvance = true,
  });
  bool shuffleActivities, freehand, allowMode, randomize, advance, allowAdvance;
  static const key = 'cdt.settings.v1';
  static DrawingSettings read(SharedPreferences prefs) {
    final flags = prefs.getStringList(key);
    if (flags == null || flags.length < 5) {
      return DrawingSettings(
        advance: prefs.getBool('cdt.autoAdvance') ?? false,
      );
    }
    return DrawingSettings(
      shuffleActivities: flags.length < 6 || flags[5] == 'true',
      freehand: flags[0] == 'true',
      allowMode: flags[1] == 'true',
      randomize: flags[2] == 'true',
      advance: flags[3] == 'true',
      allowAdvance: flags[4] == 'true',
    );
  }

  Future<bool> save() async =>
      (await SharedPreferences.getInstance()).setStringList(key, [
        for (final flag in [
          freehand,
          allowMode,
          randomize,
          advance,
          allowAdvance,
          shuffleActivities,
        ])
          flag.toString(),
      ]);
}

class DrawingSettingsPage extends StatefulWidget {
  const DrawingSettingsPage(this.initial, {super.key});
  final DrawingSettings initial;
  @override
  State<DrawingSettingsPage> createState() => _SettingsState();
}

class _SettingsState extends State<DrawingSettingsPage> {
  late final options = DrawingSettings(
    shuffleActivities: widget.initial.shuffleActivities,
    freehand: widget.initial.freehand,
    allowMode: widget.initial.allowMode,
    randomize: widget.initial.randomize,
    advance: widget.initial.advance,
    allowAdvance: widget.initial.allowAdvance,
  );
  late Future<ChatProfile> profile = ChatProfile.load();
  bool busy = false;
  Future<void> save() async {
    setState(() => busy = true);
    try {
      if (await options.save()) {
        if (mounted) Navigator.pop(context, options);
        return;
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() => busy = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Could not save settings. Please try again.'),
      ),
    );
  }

  Widget group(String title, List<Widget> children) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          ...children,
        ],
      ),
    ),
  );
  Widget option(
    String name,
    bool value,
    ValueChanged<bool> change, [
    String? hint,
  ]) => SwitchListTile.adaptive(
    title: Text(name),
    subtitle: hint == null ? null : Text(hint),
    value: value,
    onChanged: (v) => setState(() => change(v)),
  );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Settings'),
      actions: [
        TextButton(onPressed: busy ? null : save, child: const Text('Save')),
      ],
    ),
    body: SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.forum_outlined),
                    title: const Text('Chat settings'),
                    subtitle: FutureBuilder<ChatProfile>(
                      future: profile,
                      builder: (_, snapshot) =>
                          Text(snapshot.data?.status ?? 'Checking model…'),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await openChatSettings(context);
                      if (mounted) setState(() => profile = ChatProfile.load());
                    },
                  ),
                ),
                const SizedBox(height: 16),
                group('Checklist', [
                  option(
                    'Randomize activity order',
                    options.shuffleActivities,
                    (v) => options.shuffleActivities = v,
                    'Shuffle the three activities for each new response. Submission always comes last.',
                  ),
                ]),
                Text(
                  '12-CDT drawing',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Choose how new drawings start on this device. Turning off a choice also hides it when resuming a drawing.',
                ),
                const SizedBox(height: 12),
                group('Default drawing mode', [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('Freehand')),
                        ButtonSegment(value: false, label: Text('Circle')),
                      ],
                      selected: {options.freehand},
                      onSelectionChanged: (v) =>
                          setState(() => options.freehand = v.single),
                    ),
                  ),
                  option(
                    'Allow switching modes',
                    options.allowMode,
                    (v) => options.allowMode = v,
                  ),
                ]),
                group('Resource order', [
                  option(
                    'Randomize for each new drawing',
                    options.randomize,
                    (v) => options.randomize = v,
                    'Guided chat follows the same order. Saved drawings keep their order.',
                  ),
                ]),
                group('Moving between resources', [
                  option(
                    'Auto-advance by default',
                    options.advance,
                    (v) => options.advance = v,
                    'Move to the next unanswered resource after drawing or choosing “Not important to me”.',
                  ),
                  option(
                    'Allow changing auto-advance',
                    options.allowAdvance,
                    (v) => options.allowAdvance = v,
                    'Changes in the editor apply to that drawing only.',
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
