import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';

import 'types.dart';

import 'model_files.dart' show ModelFile;

import 'package:llamadart/llamadart.dart' show ModelSource;

Future<List<ModelFile>> lookup(String repo) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  try {
    final req = await client.getUrl(
      Uri.https('huggingface.co', '/api/models/$repo', {'blobs': 'true'}),
    );
    req.followRedirects = false;
    final res = await req.close().timeout(const Duration(seconds: 30));
    if (res.statusCode != 200) {
      throw const Problem('Cannot find this public model.');
    }
    final body = await utf8.decoder
        .bind(res)
        .join()
        .timeout(const Duration(seconds: 30));
    return ModelFile.parse(repo, jsonDecode(body));
  } finally {
    client.close(force: true);
  }
}

Future<Directory> directory() async =>
    Directory('${(await getApplicationSupportDirectory()).path}/gguf')
        .create(recursive: true);
Future<File> file(String digest) async {
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(digest)) {
    throw Problem('Invalid model identifier.');
  }
  return File('${(await directory()).path}/$digest.gguf');
}

Future<List<ModelFile>> installed() async {
  final files = <ModelFile>[];
  await for (final f in (await directory()).list(followLinks: false)) {
    if (f is! File || !f.path.endsWith('.gguf.json')) continue;
    try {
      final v = jsonDecode(await f.readAsString());
      final item = ModelFile.fromJson(v);
      if (item.valid && await (await file(item.digest)).length() == item.size) {
        files.add(item);
      }
    } catch (_) {
      continue;
    }
  }
  return files;
}

extension ModelStorage on ModelFile {
  Future<ModelSource> verifiedSource() async {
    final dest = await file(digest);
    await verify(dest);
    return ModelSource.path(dest.path);
  }

  Future<void> remove() async {
    final dest = await file(digest);
    await dest.delete();
    await File('${dest.path}.json').delete();
  }

  Future<void> verify(File tmp) async {
    if (await tmp.length() != size ||
        ascii.decode(await tmp.openRead(0, 4).first, allowInvalid: true) !=
            'GGUF' ||
        await Isolate.run(
              () async => (await sha256.bind(tmp.openRead()).first).toString(),
            ) !=
            digest) {
      throw Problem('GGUF verification failed. Download discarded.');
    }
  }
}

class ModelDownload {
  HttpClient? _http;
  bool _cancelled = false;
  void cancel() {
    _cancelled = true;
    _http?.close(force: true);
  }

  void check() {
    if (_cancelled) throw Problem('Download cancelled.');
  }

  Future<void> install(ModelFile model, void Function(double) progress) async {
    if (!model.valid) throw Problem('Invalid GGUF metadata.');
    final dest = await file(model.digest);
    final tmp = File('${dest.path}.part');
    check();
    if (await tmp.exists()) await tmp.delete();
    check();
    try {
      {
        final http = _http = HttpClient()
          ..connectionTimeout = const Duration(seconds: 25);
        var uri = model.url;
        for (var i = 0; i < 6; i++) {
          check();
          final req = await http.getUrl(uri);
          req.followRedirects = false;
          final res = await req.close();
          if (res.isRedirect) {
            uri = uri.resolve(res.headers.value('location')!);
            if (uri.scheme != 'https' ||
                uri.userInfo.isNotEmpty ||
                ![
                  'huggingface.co',
                  'hf.co',
                ].any((h) => uri.host == h || uri.host.endsWith('.$h'))) {
              throw Problem('Unexpected download address.');
            }
            await res.drain<void>();
            continue;
          }
          if (res.statusCode != 200) {
            throw Problem('Download failed (HTTP ${res.statusCode}).');
          }
          var count = 0;
          final sink = tmp.openWrite();
          try {
            await sink.addStream(
              res.timeout(const Duration(seconds: 60)).map((bytes) {
                check();
                count += bytes.length;
                if (count > model.size) {
                  throw Problem('Unexpected download size.');
                }
                progress(count / model.size);
                return bytes;
              }),
            );
          } finally {
            await sink.close();
          }
          break;
        }
      }
      check();
      await model.verify(tmp);
      check();
      await tmp.rename(dest.path);
      await File('${dest.path}.json')
          .writeAsString(jsonEncode(model.json), flush: true);
    } finally {
      _http?.close(force: true);
      if (await tmp.exists()) await tmp.delete();
    }
  }
}
