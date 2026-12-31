import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:twelve_cdt/language.dart';

const languages = {
  'en': 'English',
  'da': 'Dansk',
  'it': 'Italiano',
  'ro': 'Română',
  'sk': 'Slovenčina',
  'es': 'Español',
};

class LanguageFlag extends StatelessWidget {
  const LanguageFlag(this.code, {super.key});

  final String code;

  @override
  Widget build(BuildContext context) {
    final country = switch (code) {
      'en' => 'gb',
      'da' => 'dk',
      _ => code,
    };
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: Image(
        image: ExactAssetImage('assets/flags/$country.png'),
        width: 28,
        height: 21,
        excludeFromSemantics: true,
      ),
    );
  }
}

final participantLanguage = ValueNotifier<String?>(null);

final _catalogs = <String, Language>{};

Future<Language> loadLanguage(String code) async {
  if (!languages.containsKey(code)) throw ArgumentError.value(code);
  final cached = _catalogs[code];
  if (cached != null) return cached;
  final data = jsonDecode(
    await rootBundle.loadString('assets/languages/$code.json'),
  ) as Map;
  return _catalogs[code] = Language(code, {
    for (final section in data.values) ...Map<String, String>.from(section),
  });
}

class LanguagePicker extends StatefulWidget {
  const LanguagePicker({super.key, this.settings = false});
  final bool settings;

  @override
  State<LanguagePicker> createState() => _PickerState();
}

class _PickerState extends State<LanguagePicker> {
  bool busy = false;
  bool failed = false;

  Future<void> choose(String code) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final next = await loadLanguage(code);
      if (!mounted) return;
      Language.current = next;
      participantLanguage.value = code;
      if (widget.settings) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final current = participantLanguage.value;
    return Scaffold(
      appBar: AppBar(title: const Text('SDU Health Capital')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                children: [
                  Icon(
                    Icons.language,
                    color: Theme.of(context).colorScheme.primary,
                    size: 46,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tr('Choose your language'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  for (final entry in languages.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: OutlinedButton(
                        key: ValueKey('language-${entry.key}'),
                        onPressed: busy ? null : () => choose(entry.key),
                        child: Row(
                          children: [
                            LanguageFlag(entry.key),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                entry.value,
                                style: const TextStyle(fontSize: 18),
                              ),
                            ),
                            Icon(
                              current == entry.key
                                  ? Icons.check_circle
                                  : Icons.chevron_right,
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (busy) const LinearProgressIndicator(),
                  if (failed) Text(tr('Retry')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
