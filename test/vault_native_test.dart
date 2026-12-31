import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sdu_health_capital/types.dart';
import 'package:sdu_health_capital/vault.dart';
import 'package:twelve_cdt/priorities.dart';

void main() {
  test('Encrypted vault survives reopen and detects modification', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final v = Vault(directory: dir);
    final drawing = <String, dynamic>{
      'note': 'PRIVATE',
      'circles': [
        {
          'outline': [
            [0, 0],
            [400, 0],
            [400, 400],
            [200, 200],
            [0, 400],
          ],
        },
        for (int i = 1; i < 12; i++) {'x': 0, 'y': 0, 'r': 100},
      ],
    };
    await v.save([drawing]);
    final f = await v.file();
    final bytes = await f.readAsBytes();
    expect(latin1.decode(bytes), isNot(contains('PRIVATE')));
    final restored = (await Vault(directory: dir).load()).single;
    expect(restored, drawing);
    expect(validDrawing(restored), true);
    expect(
      rankResources((restored['circles'] as List).cast<Data>()).first.index,
      0,
    );
    bytes[10] ^= 1;
    await f.writeAsBytes(bytes);
    await expectLater(v.load(), throwsA(anything));
    await v.save([]);
    expect(await v.load(), isEmpty);
  });
}
