import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:llamadart/llamadart.dart';

import 'model_files.dart';
import 'types.dart';

const studyApi = 'https://ai.cloud.sdu.dk/v1';
Uri endpoint(String input) {
  final u = Uri.tryParse(input.trim());
  if (u == null ||
      u.host.isEmpty ||
      u.userInfo.isNotEmpty ||
      u.hasQuery ||
      u.hasFragment ||
      !(u.scheme == 'https' ||
          (u.scheme == 'http' &&
              const ['127.0.0.1', 'localhost', '::1'].contains(u.host)))) {
    throw const Problem(
      'Use an HTTPS base URL. HTTP is allowed only on this device.',
    );
  }
  var path = u.path.replaceFirst(RegExp(r'/+$'), '');
  if (path.isEmpty) path = '/v1';
  if (!path.endsWith('/chat/completions')) path += '/chat/completions';
  return u.replace(path: path);
}

String visibleReply(String raw) {
  final answer = raw
      .split('</think>')
      .last
      .split('<think>')
      .first
      .replaceAll(RegExp(r'</?final_answer>'), '')
      .trim();
  if (answer.isEmpty) {
    throw const Problem(
      'No reply was produced. Try a shorter message or a different model.',
    );
  }
  return answer;
}

class Inference {
  Inference.local(this.local) : uri = null, model = '', _key = '';
  Inference.api(this.uri, this.model, this._key) : local = null;
  final ModelFile? local;
  final Uri? uri;
  final String model, _key;
  LlamaEngine? _engine;
  HttpClient? _http;
  bool _closed = false;
  bool _cancelled = false;
  void stop() {
    _cancelled = true;
    _http?.close(force: true);
    _engine?.cancelGeneration();
  }

  Future<void> close() async {
    _closed = true;
    stop();
    await _engine?.dispose();
    _engine = null;
  }

  Future<String> reply(List<Data> messages) async {
    if (_closed) throw const Problem('Chat closed.');
    _cancelled = false;
    try {
      final text = local == null
          ? await _api(messages).timeout(const Duration(seconds: 100))
          : await _device(messages);
      if (_cancelled) throw const Problem('Stopped.');
      return visibleReply(text);
    } on Problem {
      rethrow;
    } catch (_) {
      throw Problem(
        _cancelled
            ? 'Stopped.'
            : local != null
            ? 'Could not run this model. Try a smaller download or share fewer answers.'
            : 'Cannot reach the model or read its reply. Check the URL, model and access key.',
      );
    } finally {
      _http?.close(force: true);
      _http = null;
    }
  }

  Future<String> _api(List<Data> messages) async {
    final client = _http = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    final request = await client.postUrl(uri!);
    request.followRedirects = false;
    request.headers.contentType = ContentType.json;
    if (_key.isNotEmpty) request.headers.set('Authorization', 'Bearer $_key');
    request.add(
      utf8.encode(
        jsonEncode({'model': model, 'messages': messages, 'stream': false}),
      ),
    );
    final response = await request.close();
    if (response.statusCode != 200) {
      throw Problem(switch (response.statusCode) {
        401 || 403 => 'Access denied. Check the API key.',
        404 => 'Check the server URL and model name.',
        429 => 'The server is busy or out of quota. Try again later.',
        _ =>
          'The server returned HTTP ${response.statusCode}. Check its settings.',
      });
    }
    final bytes = <int>[];
    await for (final chunk in response) {
      if (bytes.length + chunk.length > 2000000) {
        throw const Problem('The response was too large.');
      }
      bytes.addAll(chunk);
    }
    return jsonDecode(utf8.decode(bytes))['choices'][0]['message']['content']
        as String;
  }

  Future<String> _device(List<Data> messages) async {
    if (_engine == null) {
      final file = await ModelFile.file(local!.digest);
      await local!.verify(file);
      if (_closed || _cancelled) throw const Problem('Stopped.');
      final engine = await LlamaEngine.load(
        LlamaModel(ModelSource.path(file.path)),
        params: ModelParams(contextSize: 6144),
      );
      if (_closed || _cancelled) {
        await engine.dispose();
        throw const Problem('Stopped.');
      }
      _engine = engine;
    }
    final result = await _engine!.create(
      [
        for (final m in messages)
          LlamaChatMessage.withContent(
            role: LlamaChatRole.values.byName(m['role']),
            content: [LlamaTextContent(m['content'])],
          ),
      ],
      params: GenerationParams(
        maxTokens: 900,
        temp: 0.45,
        thinkingBudget: const ThinkingBudget(maxTokens: 256),
      ),
    ).collect();
    return result.message.content;
  }
}
