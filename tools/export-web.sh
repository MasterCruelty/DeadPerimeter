#!/usr/bin/env bash
# Exports the Godot web build (godot/) to dist/godot/ (or $1), headless.
# Needs Godot 4.7.1 on PATH as `godot` (or $GODOT) with the web export
# templates installed. Strips tool metadata from the exported PNGs.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
GODOT="${GODOT:-godot}"
OUT="${1:-$ROOT/dist/godot}"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"

# Import first so a fresh checkout has its .godot/ cache.
"$GODOT" --headless --path "$ROOT/godot" --import >/dev/null 2>&1 || true
"$GODOT" --headless --path "$ROOT/godot" --export-release "Web" "$OUT/index.html"

# The engine's own splash picture: our shell draws its own loading screen.
rm -f "$OUT/index.png"

# Icons written by the exporter carry no text chunks we want: keep pixels only.
python3 - "$OUT" <<'PY'
import sys, pathlib, zlib, struct
for p in pathlib.Path(sys.argv[1]).glob('*.png'):
    data = p.read_bytes()
    out, i = bytearray(data[:8]), 8
    while i < len(data):
        n = struct.unpack('>I', data[i:i + 4])[0]
        kind = data[i + 4:i + 8]
        chunk = data[i:i + 12 + n]
        if kind not in (b'tEXt', b'zTXt', b'iTXt', b'tIME', b'eXIf'):
            out += chunk
        i += 12 + n
    p.write_bytes(bytes(out))
PY
ls -la "$OUT"
