import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/local/database_key_store.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

final _hexKey = RegExp(r'^[0-9a-f]{64}$');

/// Executor do SQLite3MultipleCiphers com a chave aplicada antes de qualquer
/// leitura. Falha se a biblioteca carregada não suportar criptografia.
QueryExecutor encryptedExecutor(File file, String hexKey) {
  if (!_hexKey.hasMatch(hexKey)) {
    throw ArgumentError.value('***', 'hexKey', 'chave hexadecimal inválida');
  }
  return NativeDatabase.createInBackground(
    file,
    setup: (db) {
      db.execute("PRAGMA hexkey = '$hexKey';");
      if (db.select('PRAGMA cipher;').isEmpty) {
        throw StateError('Banco sem criptografia');
      }
    },
  );
}

Future<AppDatabase> openEncryptedDatabase({
  required DatabaseKeyStore keyStore,
  String fileName = 'lastro.sqlite',
}) async {
  final dir = await getApplicationSupportDirectory();
  final key = await keyStore.readOrCreateHexKey();
  return AppDatabase(encryptedExecutor(File(p.join(dir.path, fileName)), key));
}
