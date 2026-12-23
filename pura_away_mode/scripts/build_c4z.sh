#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SRC_DIR="$ROOT_DIR/src"
DIST_DIR="$ROOT_DIR/dist"
OUT_FILE="$DIST_DIR/pura_away_mode.c4z"

mkdir -p "$DIST_DIR"
rm -f "$OUT_FILE"

python3 - "$SRC_DIR" "$OUT_FILE" <<'EOF'
import os, sys, zipfile
src_dir, out_file = sys.argv[1], sys.argv[2]
with zipfile.ZipFile(out_file, "w", zipfile.ZIP_DEFLATED) as zf:
    for name in ("driver.xml", "driver.lua", "pura_client.lua", "cognito_srp.lua"):
        zf.write(os.path.join(src_dir, name), name)
    www_dir = os.path.join(src_dir, "www")
    for root, _, files in os.walk(www_dir):
        for fn in files:
            full = os.path.join(root, fn)
            rel = os.path.relpath(full, src_dir)
            zf.write(full, rel)
print("Packaged:", out_file)
EOF
