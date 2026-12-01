import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:lastro/data/local/app_database.dart';
import 'package:lastro/data/local/database_key_store.dart';
import 'package:lastro/data/local/database_opener.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('database file is encrypted at rest on the device', (
    tester,
  ) async {
    final name = 'enc_${DateTime.now().microsecondsSinceEpoch}.sqlite';
    final db = await openEncryptedDatabase(
      keyStore: DatabaseKeyStore(const FlutterSecureStorage()),
      fileName: name,
    );
    await db.transactionsDao.upsertAll([
      TransactionsCompanion.insert(
        id: 'tx_secret',
        description: 'PIX para Maria',
        descriptionNormalized: 'pix para maria',
        amountCents: 12000,
        direction: 'out',
        status: 'completed',
        method: 'pix',
        occurredAtMs: 1,
        updatedAtMs: 1,
      ),
    ]);
    await db.close();
    final file = File(
      p.join((await getApplicationSupportDirectory()).path, name),
    );
    final bytes = file.readAsBytesSync();
    expect(
      String.fromCharCodes(bytes.take(16)),
      isNot('SQLite format 3\u0000'),
    );
    expect(String.fromCharCodes(bytes).contains('PIX para Maria'), isFalse);
    file.deleteSync();
  });
}
