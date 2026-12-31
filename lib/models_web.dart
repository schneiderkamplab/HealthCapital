import 'dart:typed_data';
import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';

import 'package:crypto/crypto.dart';
import 'package:llamadart/llamadart.dart' show ModelSource, WebModelSource;
import 'package:web/web.dart' as web;

import 'model_files.dart' show ModelFile;
import 'types.dart';

Future<List<ModelFile>> lookup(String repo) async {
  final uri = Uri.https('huggingface.co', '/api/models/$repo', {
    'blobs': 'true',
  });
  final response = await web.window
      .fetch(
        uri.toString().toJS,
        web.RequestInit(credentials: 'omit', redirect: 'error'),
      )
      .toDart
      .timeout(const Duration(seconds: 30));
  if (!response.ok) throw const Problem('Cannot find this public model.');
  return ModelFile.parse(
    repo,
    jsonDecode((await response.text().toDart).toDart),
  );
}

Future<web.FileSystemDirectoryHandle> _directory() async {
  final root = await web.window.navigator.storage.getDirectory().toDart;
  return root
      .getDirectoryHandle(
        'hc-models',
        web.FileSystemGetDirectoryOptions(create: true),
      )
      .toDart;
}

const _prefix = 'hc.model.';
Future<List<ModelFile>> installed() async {
  final store = web.window.localStorage;
  final models = <ModelFile>[];
  for (var i = 0; i < store.length; i++) {
    final key = store.key(i)!;
    if (!key.startsWith(_prefix)) continue;
    try {
      final model = ModelFile.fromJson(jsonDecode(store.getItem(key)!));
      if (model.valid &&
          key == '$_prefix${model.digest}' &&
          (await model._file()).size == model.size) {
        models.add(model);
      }
    } catch (_) {
      continue;
    }
  }
  return models;
}

extension ModelStorage on ModelFile {
  String get _name => '$digest.gguf';
  Future<web.File> _file() async {
    final handle = await (await _directory()).getFileHandle(_name).toDart;
    return handle.getFile().toDart;
  }

  Future<void> remove() async {
    await (await _directory()).removeEntry(_name).toDart;
    web.window.localStorage.removeItem('$_prefix$digest');
  }

  Future<ModelSource> verifiedSource() async {
    final file = await _file();
    if (file.size != size ||
        (await file.slice(0, 4).text().toDart).toDart != 'GGUF' ||
        (await sha256.bind(_chunks(file.stream())).first).toString() !=
            digest) {
      throw const Problem(
        'Model verification failed. Remove it and download it again.',
      );
    }
    return WebModelSource.file(file);
  }
}

Stream<List<int>> _chunks(web.ReadableStream stream) async* {
  final reader = stream.getReader() as web.ReadableStreamDefaultReader;
  try {
    while (true) {
      final part = await reader.read().toDart;
      if (part.done) break;
      yield (part.value! as JSUint8Array).toDart;
    }
  } finally {
    reader.releaseLock();
  }
}

class ModelDownload {
  final _abort = web.AbortController();
  void cancel() => _abort.abort();
  void _check() {
    if (_abort.signal.aborted) throw const Problem('Download cancelled.');
  }

  Future<void> install(ModelFile model, void Function(double) progress) async {
    if (!model.valid) throw const Problem('Invalid GGUF metadata.');
    final dir = await _directory();
    final response = await web.window
        .fetch(
          model.url.toString().toJS,
          web.RequestInit(
            credentials: 'omit',
            signal: _abort.signal,
            cache: 'no-store',
          ),
        )
        .toDart;
    final uri = Uri.parse(response.url);
    if (response.status != 200 ||
        uri.scheme != 'https' ||
        ![
          'huggingface.co',
          'hf.co',
        ].any((h) => uri.host == h || uri.host.endsWith('.$h'))) {
      throw const Problem(
        'Could not download from Hugging Face in this browser.',
      );
    }
    final handle = await dir
        .getFileHandle(model._name, web.FileSystemGetFileOptions(create: true))
        .toDart;
    final writer = await handle.createWritable().toDart;
    var count = 0;
    Stream<List<int>> download() async* {
      await for (final bytes in _chunks(
        response.body!,
      ).timeout(const Duration(seconds: 60))) {
        _check();
        count += bytes.length;
        if (count > model.size) {
          throw const Problem('Unexpected download size.');
        }
        await writer.write((bytes as Uint8List).toJS).toDart;
        progress(count / model.size);
        yield bytes;
      }
    }

    try {
      final digest = await sha256.bind(download()).first;
      _check();
      if (count != model.size || digest.toString() != model.digest) {
        throw const Problem('Model verification failed. Download discarded.');
      }
      await writer.close().toDart;
    } catch (_) {
      cancel();
      try {
        await writer.abort().toDart;
      } catch (_) {}
      rethrow;
    }
    web.window.localStorage.setItem(
      '$_prefix${model.digest}',
      jsonEncode(model.json),
    );
  }
}
