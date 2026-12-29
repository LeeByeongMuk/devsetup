#!/usr/bin/env bash
set -euo pipefail
unset CDPATH GREP_OPTIONS NODE_OPTIONS NODE_PATH
SCRIPT_DIR="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && /bin/pwd -P)"
if ! command -v node >/dev/null 2>&1; then
  echo 'skip: web version checks require Node'
  exit 0
fi
exec node --test "$SCRIPT_DIR/web.test.mjs"
