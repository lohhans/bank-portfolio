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

/// Abre o banco e confirma que a chave funciona. Se o arquivo não abrir
/// (chave diferente, por exemplo depois de restaurar dados em outro
/// aparelho sem o Keystore), apaga banco e chave e começa de novo: os dados
/// são apenas uma cópia local e voltam na próxima sincronização.
Future<AppDatabase> openWithRecovery(File file, DatabaseKeyStore keys) async {
  final db = AppDatabase(
    encryptedExecutor(file, await keys.readOrCreateHexKey()),
  );
  try {
    await db.customSelect('SELECT count(*) FROM sqlite_master').get();
    return db;
  } on Object {
    await db.close();
    if (file.existsSync()) file.deleteSync();
    await keys.reset();
    return AppDatabase(
      encryptedExecutor(file, await keys.readOrCreateHexKey()),
    );
  }
}

Future<AppDatabase> openEncryptedDatabase({
  required DatabaseKeyStore keyStore,
  String fileName = 'lastro.sqlite',
}) async {
  final dir = await getApplicationSupportDirectory();
  return await openWithRecovery(File(p.join(dir.path, fileName)), keyStore);
}
