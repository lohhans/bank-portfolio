import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';

/// Adapter HTTP que só confia nas autoridades certificadoras informadas
/// (pinning de CA). Pinar a raiz, e não o certificado folha, evita quebrar a
/// cada renovação do certificado do servidor; as CAs extras são reserva para
/// uma troca de emissora.
HttpClientAdapter createPinnedAdapter(List<List<int>> trustedCaPems) {
  if (trustedCaPems.isEmpty) {
    throw ArgumentError.value(trustedCaPems, 'trustedCaPems', 'sem pins');
  }
  return IOHttpClientAdapter(
    createHttpClient: () {
      // Sem as raízes do sistema: só as CAs pinadas são aceitas.
      final context = SecurityContext();
      trustedCaPems.forEach(context.setTrustedCertificatesBytes);
      return HttpClient(context: context);
    },
  );
}
