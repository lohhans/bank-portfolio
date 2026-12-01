#!/usr/bin/env bash
# Confere se a tag da release (vX.Y.Z) bate com o `version` do pubspec.yaml.
# Uso: tool/check_release_version.sh <tag> [pubspec]
set -euo pipefail

tag="${1:?uso: check_release_version.sh <tag> [pubspec]}"
pubspec="${2:-pubspec.yaml}"

version_line="$(grep -E '^version:' "$pubspec" | head -n1 || true)"
if [ -z "$version_line" ]; then
  echo "::error::Campo 'version' não encontrado em $pubspec." >&2
  exit 1
fi
full="$(echo "${version_line#version:}" | sed "s/#.*//" | tr -d '[:space:]')"
name="${full%%+*}"
build="${full#*+}"
[ "$build" = "$full" ] && build=""

if [ "$tag" != "v$name" ]; then
  echo "::error::A tag '$tag' não bate com a versão do pubspec ($full). Esperado: 'v$name'. Atualize o pubspec.yaml num PR antes de criar a tag." >&2
  exit 1
fi
if ! [[ "$build" =~ ^[0-9]+$ ]]; then
  echo "::error::O pubspec precisa do número de build depois do '+' (ex.: $name+3), que vira o versionCode do Android." >&2
  exit 1
fi
echo "Versão conferida: $tag = $full (versionCode $build)."
