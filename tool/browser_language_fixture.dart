// The Flutter Chrome test harness does not serve the application's root bundle.
// Feed its asset channel the same translations and flags as a native test. The browser
// smoke test separately exercises the packaged files through HTTP.
import 'dart:convert';
import 'dart:io';

void main() {
  final assets = {
    for (final folder in ['assets/languages', 'assets/flags'])
      for (final file in Directory(folder).listSync().whereType<File>())
        if (file.path.endsWith('.json') || file.path.endsWith('.png'))
          file.uri.pathSegments.last: base64Encode(file.readAsBytesSync()),
  };
  stdout.write("""
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter_test/flutter_test.dart';
import 'languages_test.dart' as suite;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final files = <String,String>${jsonEncode(assets)};
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
    .setMockMessageHandler('flutter/assets', (message) async {
      final name = utf8.decode(Uint8List.sublistView(message!));
      final data = files[name.split('/').last];
      return data == null ? null : ByteData.sublistView(base64Decode(data));
    });
  suite.main();
}
""");
}
