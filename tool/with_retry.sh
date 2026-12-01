#!/usr/bin/env bash
# Repete um comando que baixa binários nativos (SQLite3MultipleCiphers) dos
# releases do GitHub. O download falha de forma intermitente
# ("618 jwt:expired"); depois de uma tentativa bem-sucedida o binário fica
# em cache no .dart_tool e as etapas seguintes não baixam de novo.
#
# Uso: bash tool/with_retry.sh <tentativas> <comando...>
set -uo pipefail
attempts="$1"
shift
for i in $(seq 1 "$attempts"); do
  "$@" && exit 0
  if [ "$i" -lt "$attempts" ]; then
    echo "Tentativa $i de $attempts falhou; repetindo em 20 s..."
    sleep 20
  fi
done
echo "Falhou depois de $attempts tentativas."
exit 1
