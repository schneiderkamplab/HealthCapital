import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sdu_health_capital/inference.dart';
import 'package:sdu_health_capital/reflection.dart';
import 'package:sdu_health_capital/types.dart';

void main() {
  test(
    'Only selected fixture context goes to the compatible endpoint',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final api = Inference.api(
        endpoint('http://127.0.0.1:${server.port}/prefix/v1'),
        'sample',
        '',
      );
      addTearDown(api.close);
      final received = server.first.then((req) async {
        expect(req.uri.path, '/prefix/v1/chat/completions');
        expect(req.method, 'POST');
        final data = jsonDecode(await utf8.decoder.bind(req).join());
        expect(data.keys, unorderedEquals(['messages', 'model', 'stream']));
        expect(data['messages'][0]['content'], contains('Priority 1 · Family'));
        expect(data['messages'][1]['content'], 'Hello');
        req.response.headers.contentType = ContentType.json;
        req.response.write(
          jsonEncode({
            'choices': [
              {
                'message': {'content': 'Fixture answer'},
              },
            ],
          }),
        );
        await req.response.close();
      });
      expect(
        await api.reply(conversation(['Priority 1 · Family'], [], 'Hello')),
        'Fixture answer',
      );
      await received;
    },
  );
  test('Never follow an API redirect', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final api = Inference.api(
      endpoint('http://127.0.0.1:${server.port}'),
      'sample',
      '',
    );
    addTearDown(api.close);
    final result = server.first.then((r) async {
      await r.drain<void>();
      r.response.statusCode = 307;
      r.response.headers.set('location', '/other');
      await r.response.close();
    });
    await expectLater(
      api.reply([]),
      throwsA(
        isA<Problem>().having((e) => e.message, 'status', contains('307')),
      ),
    );
    await result;
  });
}
