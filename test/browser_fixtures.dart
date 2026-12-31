import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sdu_health_capital/inference.dart';
import 'package:sdu_health_capital/model_files.dart';
import 'package:sdu_health_capital/study.dart';
import 'package:sdu_health_capital/types.dart';
import 'package:web/web.dart' as web;

import 'study_test.dart' show form, link;

void main() {
  late List<web.RequestInit> requests;
  late web.Response response;
  setUp(() {
    requests = [];
    final original = globalContext['fetch'];
    globalContext['fetch'] = ((JSString url, web.RequestInit init) {
      requests.add(init);
      return Future.value(response).toJS;
    }).toJS;
    addTearDown(() => globalContext['fetch'] = original);
  });

  test(
    'Browser chat sends only the configured request and decodes UTF-8',
    () async {
      response = web.Response(
        '{"choices":[{"message":{"content":"Hjælp"}}]}'.toJS,
      );
      final engine = Inference.api(endpoint(studyApi), 'fixture', 'fictional');
      addTearDown(engine.close);
      expect(
        await engine.reply([
          {'role': 'user', 'content': 'hello'},
        ]),
        'Hjælp',
      );
      final request = requests.single;
      expect(request.method, 'POST');
      expect(request.credentials, 'omit');
      expect(request.redirect, 'error');
      expect(request.cache, 'no-store');
      expect(jsonDecode((request.body as JSString).toDart)['model'], 'fixture');
    },
  );

  test(
    'File Drop only accepts created, refuses redirects and omits cookies',
    () async {
      final upload = Submission.prepare(link, [form]);
      expect(requests, isEmpty);
      response = web.Response(null, web.ResponseInit(status: 201));
      await sendStudy(upload, '');
      final request = requests.single;
      expect(request.method, 'PUT');
      expect(request.credentials, 'omit');
      expect(request.redirect, 'error');
      expect((request.body as JSString).toDart, upload.json);
      response = web.Response(null, web.ResponseInit(status: 200));
      await expectLater(sendStudy(upload, ''), throwsA(isA<Problem>()));
    },
  );

  test(
    'Browser model storage verifies and removes a tiny synthetic file',
    () async {
      const payload = 'GGUFfixture';
      final digest = sha256.convert(utf8.encode(payload)).toString();
      final file = ModelFile(
        'fixture/model',
        'fixture.gguf',
        'a' * 40,
        digest,
        payload.length,
      );
      final root = await web.window.navigator.storage.getDirectory().toDart;
      final dir = await root
          .getDirectoryHandle(
            'hc-models',
            web.FileSystemGetDirectoryOptions(create: true),
          )
          .toDart;
      final handle = await dir
          .getFileHandle(
            '$digest.gguf',
            web.FileSystemGetFileOptions(create: true),
          )
          .toDart;
      final writer = await handle.createWritable().toDart;
      await writer.write(payload.toJS).toDart;
      await writer.close().toDart;
      web.window.localStorage.setItem(
        'hc.model.$digest',
        jsonEncode(file.json),
      );
      expect((await ModelFile.installed()).single.digest, digest);
      await file.verifiedSource();
      final edit = await handle.createWritable().toDart;
      await edit.write('GGUFchanged'.toJS).toDart;
      await edit.close().toDart;
      await expectLater(file.verifiedSource(), throwsA(isA<Problem>()));
      await file.remove();
      expect(await ModelFile.installed(), isEmpty);
    },
  );
}
