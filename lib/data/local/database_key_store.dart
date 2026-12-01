import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Chave do banco cifrado, gerada no primeiro uso e guardada no Keystore.
class DatabaseKeyStore {
  new(this._storage);

  static const storageKey = 'db_key_v1';

  final FlutterSecureStorage _storage;

  Future<String> readOrCreateHexKey() async {
    final existing = await _storage.read(key: storageKey);
    if (existing != null && existing.isNotEmpty) return existing;
    final random = Random.secure();
    final key = List.generate(
      32,
      (_) => random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    await _storage.write(key: storageKey, value: key);
    return key;
  }

  /// Descarta a chave atual; a próxima leitura gera outra.
  Future<void> reset() => _storage.delete(key: storageKey);
}
