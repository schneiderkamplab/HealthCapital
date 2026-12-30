import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdu_health_capital/model_files.dart';
import 'package:sdu_health_capital/types.dart';

void main() {
  test('Only a matching GGUF can be installed from the catalog', () async {
    final dir = await Directory.systemTemp.createTemp();
    addTearDown(() => dir.delete(recursive: true));
    final bytes = 'GGUFfixture'.codeUnits;
    final file = await File('${dir.path}/test.gguf').writeAsBytes(bytes);
    final hash = sha256.convert(bytes).toString();
    final data = {
      'sha': 'a' * 40,
      'siblings': [
        for (final n in [
          'valid.gguf',
          '../skip.gguf',
          'mmproj.gguf',
          'demo-00001-of-00002.gguf',
        ])
          {
            'rfilename': n,
            'size': bytes.length,
            'lfs': {'sha256': hash},
          },
      ],
    };
    final model = ModelFile.parse('local/fixture', data).single;
    expect(model.name, 'valid.gguf');
    await model.verify(file);
    await file.writeAsBytes('GGUFchanged'.codeUnits);
    await expectLater(model.verify(file), throwsA(isA<Problem>()));
  });
}
