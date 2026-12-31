import 'dart:io';
import 'dart:convert';

import 'types.dart';

class JsonRequest {
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  void cancel() => _client.close(force: true);
  Future<({int statusCode, String body})> send(
    String method,
    Uri uri,
    Map<String, String> headers,
    String data,
  ) async {
    final req = await _client.openUrl(method, uri);
    req.followRedirects = false;
    req.headers.contentType = ContentType.json;
    headers.forEach(req.headers.set);
    final bytes = utf8.encode(data);
    req.contentLength = bytes.length;
    req.add(bytes);
    final res = await req.close();
    final body = <int>[];
    if (method == 'POST' && res.statusCode == 200) {
      await for (final chunk in res) {
        if (body.length + chunk.length > 2000000) {
          throw const Problem('The response was too large.');
        }
        body.addAll(chunk);
      }
    }
    return (statusCode: res.statusCode, body: utf8.decode(body));
  }
}
