import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lastro/core/failure.dart';
import 'package:lastro/data/network/failure_mapper.dart';
import 'package:lastro/data/network/pinning.dart';

void main() {
  late Directory dir;
  late HttpServer server;

  setUpAll(() async {
    dir = await Directory.systemTemp.createTemp('lastro_certs');
    final gen = await Process.run('bash', [
      'test/fixtures/certs/generate.sh',
      dir.path,
    ]);
    if (gen.exitCode != 0) fail('openssl indisponível: ${gen.stderr}');
    final context = SecurityContext()
      ..useCertificateChain('${dir.path}/server.pem')
      ..usePrivateKey('${dir.path}/server.key');
    server =
        await HttpServer.bindSecure(InternetAddress.loopbackIPv4, 0, context)
          ..listen((r) async {
            r.response
              ..statusCode = 200
              ..write('{"ok":true}');
            await r.response.close();
          });
  });

  tearDownAll(() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  Dio pinnedTo(String caFile) =>
      Dio(BaseOptions(baseUrl: 'https://localhost:${server.port}'))
        ..httpClientAdapter = createPinnedAdapter([
          File('${dir.path}/$caFile').readAsBytesSync(),
        ]);

  test('pinned client accepts a server signed by a trusted CA', () async {
    final response = await pinnedTo('ca_a.pem').get<Object?>('/');
    expect(response.statusCode, 200);
  });

  test('pinned client rejects a server from another CA', () async {
    final error = await pinnedTo('ca_b.pem')
        .get<Object?>('/')
        .then<Object?>((_) => null, onError: (Object e) => e);
    expect(error, isA<DioException>());
    expect(FailureMapper.fromError(error!), const PinningFailure());
  });

  test('requires at least one pin', () {
    expect(() => createPinnedAdapter(const []), throwsArgumentError);
  });
}
