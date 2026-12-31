import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';

import 'types.dart';

/// The credential store holds only a random encryption key. Even a long
/// response history fits on systems with short credential length limits.
class Vault {
  Vault({
    this.directory,
    this.credentials = const FlutterSecureStorage(
      mOptions: MacOsOptions(usesDataProtectionKeychain: false),
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.unlocked_this_device,
      ),
    ),
  });
  final Directory? directory;
  final FlutterSecureStorage credentials;
  final _cipher = AesGcm.with256bits();
  static const _id = 'dk.sdu.healthcapital.responses.v1';
  Future<File> file() async => File(
    '${(directory ?? await getApplicationSupportDirectory()).path}/reflections.v1',
  );
  Future<SecretKey> _key(bool create) async {
    final stored = await credentials.read(key: _id);
    if (stored != null) return SecretKey(base64Decode(stored));
    if (!create) throw const Problem('Device key unavailable.');
    final key = await _cipher.newSecretKey();
    final value = base64Encode(await key.extractBytes());
    await credentials.write(key: _id, value: value);
    if (await credentials.read(key: _id) != value) {
      throw const Problem('Cannot save a secure key on this device.');
    }
    return key;
  }

  Future<List<Data>> load() async {
    final target = await file();
    if (!await target.exists()) return [];
    final box = SecretBox.fromConcatenation(
      await target.readAsBytes(),
      nonceLength: 12,
      macLength: 16,
    );
    final bytes = await _cipher.decrypt(box, secretKey: await _key(false));
    return (jsonDecode(utf8.decode(bytes)) as List).cast<Data>();
  }

  Future<void> save(List<Data> entries) async {
    final target = await file();
    if (entries.isEmpty) {
      if (await target.exists()) await target.delete();
      return;
    }
    final key = await _key(!await target.exists());
    final box = await _cipher.encrypt(
      utf8.encode(jsonEncode(entries)),
      secretKey: key,
    );
    final tmp = File('${target.path}.new');
    await tmp.writeAsBytes(box.concatenation(), flush: true);
    await tmp.rename(target.path);
  }
}
