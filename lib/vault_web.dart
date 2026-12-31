import 'dart:convert';
import 'dart:js_interop';

import 'types.dart';

@JS('healthVault')
extension type _Store._(JSObject _) implements JSObject {
  external _Store();
  external JSPromise<JSString> read();
  external JSPromise<JSAny?> write(String json);
}

class Vault {
  static final _session = _SessionCredentials();
  final credentials = _session;
  late final _store = _Store();

  Future<List<Data>> load() async =>
      (jsonDecode((await _store.read().toDart).toDart) as List).cast<Data>();

  Future<void> save(List<Data> entries) async {
    await _store.write(jsonEncode(entries)).toDart;
  }
}

// Browser links last only until reload. Never persist a File Drop capability.
class _SessionCredentials {
  final _values = <String, String>{};
  Future<String?> read({required String key}) async => _values[key];
  Future<void> write({required String key, required String value}) async {
    _values[key] = value;
  }

  Future<void> delete({required String key}) async {
    _values.remove(key);
  }
}
