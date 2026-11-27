#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SRC_DIR="$ROOT_DIR/src"
DIST_DIR="$ROOT_DIR/dist"
OUT_FILE="$DIST_DIR/holiday_lights_button.c4z"

mkdir -p "$DIST_DIR"
rm -f "$OUT_FILE"

(
  cd "$SRC_DIR"
  zip -r "$OUT_FILE" driver.xml driver.lua holiday_matcher.lua www/
)

echo "Built Control4 driver package: $OUT_FILE"
unzip -l "$OUT_FILE"
