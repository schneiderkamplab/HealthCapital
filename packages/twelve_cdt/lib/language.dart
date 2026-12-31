/// The current participant's catalog. Only app-owned keys are translated.
/// Raw answers, free text, model output and persisted identifiers never pass
/// through the catalog as keys.
class Language {
  Language(this.code, this.strings);
  final String code;
  final Map<String, String> strings;
  static Language current = Language('en', const {});
}

String wordingFor(String id, String fallback) =>
    Language.current.strings[id] ?? fallback;

String tr(String key, [List<Object?> args = const []]) {
  final template = Language.current.strings[key] ?? key;
  if (args.isEmpty) return template;
  return template.replaceAllMapped(RegExp(r'\{(\d+)\}'), (match) {
    final index = int.parse(match[1]!);
    return index < args.length ? args[index].toString() : match[0]!;
  });
}
