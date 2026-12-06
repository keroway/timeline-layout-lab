#!/usr/bin/env bash
# Run cmd/compare on native and js and require byte-identical output.
#
# Usage: scripts/compare.sh
# Outputs are kept in _build/compare/ for inspection.
set -euo pipefail

OUT=_build/compare
mkdir -p "$OUT"

moon run --target native cmd/compare >"$OUT/native.txt"
moon run --target js cmd/compare >"$OUT/js.txt"

if ! diff -u "$OUT/native.txt" "$OUT/js.txt"; then
  echo "compare: native and js layouts differ (see $OUT/)" >&2
  exit 1
fi
echo "compare: native and js agree ($(wc -l <"$OUT/native.txt" | tr -d ' ') lines)"
