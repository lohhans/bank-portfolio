#!/usr/bin/env bash
# Gera o código que não fica no Git (l10n e drift).
set -euo pipefail
if [ -f l10n.yaml ]; then flutter gen-l10n; fi
dart run build_runner build --delete-conflicting-outputs
