#!/usr/bin/env bash
# Gera, no diretório recebido, certificados SOMENTE PARA TESTE:
# duas CAs (A e B) e um certificado de servidor para "localhost" assinado
# pela CA A. Chamado por test/data/network/pinning_test.dart num diretório
# temporário; nada disso é versionado.
set -euo pipefail
cd "$1"
for ca in a b; do
  openssl req -x509 -newkey rsa:2048 -nodes -days 3650 -subj "/CN=Lastro Test CA ${ca^^}" \
    -keyout "ca_${ca}.key" -out "ca_${ca}.pem" >/dev/null 2>&1
done
openssl req -newkey rsa:2048 -nodes -subj "/CN=localhost" \
  -keyout server.key -out server.csr >/dev/null 2>&1
printf 'subjectAltName=DNS:localhost,IP:127.0.0.1\n' > san.ext
openssl x509 -req -in server.csr -CA ca_a.pem -CAkey ca_a.key -CAcreateserial \
  -days 3650 -extfile san.ext -out server.pem >/dev/null 2>&1
rm -f server.csr san.ext ca_a.srl ca_a.key ca_b.key
