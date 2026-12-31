import 'package:twelve_cdt/language.dart';

import 'languages.dart';
import 'chat_settings.dart';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DrawingSettings {
  DrawingSettings({
    this.shuffleActivities = true,
    this.shuffleSections = false,
    this.shuffleQuestions = false,
    this.shuffleOptions = false,
    this.freehand = true,
    this.allowMode = true,
    this.randomize = true,
    this.advance = false,
    this.allowAdvance = true,
  });
  bool shuffleSections,
      shuffleQuestions,
      shuffleOptions,
      shuffleActivities,
      freehand,
      allowMode,
      randomize,
      advance,
      allowAdvance;
  static const key = 'cdt.settings.v1';
  static DrawingSettings read(SharedPreferences prefs) {
    final flags = prefs.getStringList(key);
    if (flags == null || flags.length < 5) {
      return DrawingSettings(
        advance: prefs.getBool('cdt.autoAdvance') ?? false,
      );
    }
    return DrawingSettings(
      shuffleSections: flags.length > 6 && flags[6] == 'true',
      shuffleQuestions: flags.length > 7 && flags[7] == 'true',
      shuffleOptions: flags.length > 8 && flags[8] == 'true',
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
          shuffleSections,
          shuffleQuestions,
          shuffleOptions,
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
    shuffleSections: widget.initial.shuffleSections,
    shuffleQuestions: widget.initial.shuffleQuestions,
    shuffleOptions: widget.initial.shuffleOptions,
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
      SnackBar(content: Text(tr('Could not save settings. Please try again.'))),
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
      title: Text(tr('Settings')),
      actions: [
        TextButton(onPressed: busy ? null : save, child: Text(tr('Save'))),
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
                    leading: LanguageFlag(Language.current.code),
                    title: Text(tr('Language')),
                    subtitle: Text(languages[Language.current.code]!),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LanguagePicker(settings: true),
                        ),
                      );
                      if (mounted) setState(() {});
                    },
                  ),
                ),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.forum_outlined),
                    title: Text(tr('Chat settings')),
                    subtitle: FutureBuilder<ChatProfile>(
                      future: profile,
                      builder: (_, snapshot) =>
                          Text(snapshot.data?.status ?? tr('Checking model…')),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await openChatSettings(context);
                      if (mounted) setState(() => profile = ChatProfile.load());
                    },
                  ),
                ),
                const SizedBox(height: 16),
                group(tr('Checklist'), [
                  option(
                    tr('Randomize activity order'),
                    options.shuffleActivities,
                    (v) => options.shuffleActivities = v,
                    tr(
                      'Shuffle the three activities for each new response. Submission always comes last.',
                    ),
                  ),
                ]),
                group(tr('Questionnaire order'), [
                  option(
                    tr('Randomize sections'),
                    options.shuffleSections,
                    (v) => options.shuffleSections = v,
                  ),
                  option(
                    tr('Randomize questions within sections'),
                    options.shuffleQuestions,
                    (v) => options.shuffleQuestions = v,
                  ),
                  option(
                    tr('Randomize answers within questions'),
                    options.shuffleOptions,
                    (v) => options.shuffleOptions = v,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      tr(
                        'Only new questionnaires change. Each response keeps its order.',
                      ),
                    ),
                  ),
                ]),
                Text(
                  tr('12-CDT drawing'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  tr(
                    'Choose how new drawings start on this device. Turning off a choice also hides it when resuming a drawing.',
                  ),
                ),
                const SizedBox(height: 12),
                group(tr('Default drawing mode'), [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(value: true, label: Text(tr('Freehand'))),
                        ButtonSegment(value: false, label: Text(tr('Circle'))),
                      ],
                      selected: {options.freehand},
                      onSelectionChanged: (v) =>
                          setState(() => options.freehand = v.single),
                    ),
                  ),
                  option(
                    tr('Allow switching modes'),
                    options.allowMode,
                    (v) => options.allowMode = v,
                  ),
                ]),
                group(tr('Resource order'), [
                  option(
                    tr('Randomize for each new drawing'),
                    options.randomize,
                    (v) => options.randomize = v,
                    tr(
                      'Guided chat follows the same order. Saved drawings keep their order.',
                    ),
                  ),
                ]),
                group(tr('Moving between resources'), [
                  option(
                    tr('Auto-advance by default'),
                    options.advance,
                    (v) => options.advance = v,
                    tr(
                      'Move to the next unanswered resource after drawing or choosing “Not important to me”.',
                    ),
                  ),
                  option(
                    tr('Allow changing auto-advance'),
                    options.allowAdvance,
                    (v) => options.allowAdvance = v,
                    tr('Changes in the editor apply to that drawing only.'),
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
