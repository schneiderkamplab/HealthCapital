import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'types.dart';

class JsonRequest {
  final _abort = web.AbortController();
  void cancel() => _abort.abort();
  Future<({int statusCode, String body})> send(
    String method,
    Uri uri,
    Map<String, String> headers,
    String data,
  ) async {
    final response = await web.window
        .fetch(
          uri.toString().toJS,
          web.RequestInit(
            method: method,
            redirect: 'error',
            cache: 'no-store',
            credentials: 'omit',
            referrerPolicy: 'no-referrer',
            signal: _abort.signal,
            body: data.toJS,
            headers:
                {'Content-Type': 'application/json', ...headers}.jsify()!
                    as JSObject,
          ),
        )
        .toDart;
    var body = '';
    if (method == 'POST' && response.status == 200) {
      final reader =
          response.body!.getReader() as web.ReadableStreamDefaultReader;
      final decoder = web.TextDecoder();
      var length = 0;
      while (true) {
        final part = await reader.read().toDart;
        if (part.done) break;
        final chunk = part.value! as JSUint8Array;
        length += chunk.toDart.length;
        if (length > 2000000) {
          throw const Problem('The response was too large.');
        }
        body += decoder.decode(chunk, web.TextDecodeOptions(stream: true));
      }
      body += decoder.decode();
    }
    return (statusCode: response.status, body: body);
  }
}
