import 'package:twelve_cdt/language.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'languages.dart';
import 'response_book.dart';
import 'study.dart';
import 'drawing_chat.dart';
import 'drawing_settings.dart';

import 'package:twelve_cdt/priorities.dart' show resourceOrder;

import 'package:twelve_cdt/history_view.dart';
import 'package:twelve_cdt/response_history.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, LicenseRegistry, LicenseEntryWithLineBreaks;
import 'package:twelve_cdt/hcq_art.dart';
import 'package:twelve_cdt/editor.dart'
    show DrawingReport, PriorityEditor, geometry;
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'chat_setup.dart';
import 'hcq.dart';
import 'hcq_order.dart';

import 'study_view.dart';
import 'types.dart';
import 'vault.dart';

part "home.dart";
part 'hcq_view.dart';
part 'checklist.dart';

const ink = Color(0xff183c36),
    pine = Color(0xff136854),
    mint = Color(0xffd9eee2),
    paper = Color(0xfff6f7f2),
    muted = Color(0xff506862),
    line = Color(0xffdce5df),
    peach = Color(0xffffe2bf),
    lilac = Color(0xffe6e1fa);
const heading = TextStyle(
  fontSize: 24,
  fontWeight: FontWeight.w700,
  letterSpacing: -.8,
  height: 1.2,
  color: ink,
);
const small = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w500,
  color: muted,
);
const strong = TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: ink);
const gap = SizedBox(height: 16);
Widget panel(List<Widget> children, {Color color = Colors.white}) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(18),
  decoration: BoxDecoration(
    color: color,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: line),
  ),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: children,
  ),
);
Widget stack(List<Widget> children) =>
    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'flag-icons',
    ], await rootBundle.loadString('assets/flags/LICENSE.txt'));
    yield LicenseEntryWithLineBreaks([
      'llama.cpp',
    ], await rootBundle.loadString('tool/llama.cpp.txt'));
  });
  runApp(HealthCapital(vault: Vault(), chooseLanguage: true));
}

class HealthCapital extends StatelessWidget {
  const HealthCapital({
    super.key,
    required this.vault,
    this.chooseLanguage = false,
    this.send = sendStudy,
  });
  final Future<void> Function(Submission, String) send;
  final bool chooseLanguage;
  final Vault vault;
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String?>(
    valueListenable: participantLanguage,
    builder: (_, code, child) => MaterialApp(
      locale: Locale(code ?? 'en'),
      supportedLocales: [for (final code in languages.keys) Locale(code)],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      title: 'SDU Health Capital',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: pine,
          primary: pine,
          surface: Colors.white,
          onSurface: ink,
        ),
        scaffoldBackgroundColor: paper,
        appBarTheme: const AppBarTheme(
          backgroundColor: paper,
          foregroundColor: ink,
          centerTitle: false,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(14)),
          ),
          filled: true,
          fillColor: Colors.white,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 46)),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(minimumSize: const Size(0, 46)),
        ),
      ),
      home: chooseLanguage && code == null
          ? const LanguagePicker()
          : Home(vault: vault, chooseLanguage: chooseLanguage, send: send),
    ),
  );
}
