#!/bin/bash
# Builds Tidemark.app from source and signs it ad hoc for this Mac.
# Usage: scripts/build-app.sh [path/to/Tidemark.app]   (default: build/Tidemark.app)
set -euo pipefail

project="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
app="${1:-$project/build/Tidemark.app}"
scratch="${TIDEMARK_BUILD_DIR:-"$project/.build"}"
mkdir -p "$scratch"
scratch="$(cd -- "$scratch" && pwd)"
flags=(--disable-sandbox --package-path "$project" --scratch-path "$scratch" --manifest-cache local)
build_options=()
if [[ "$(swift build --help)" == *"-debug-info-format"* ]]; then
    build_options=(-debug-info-format none)
fi
swift build "${flags[@]}" "${build_options[@]}" -c release
binary="$(swift build "${flags[@]}" -c release --show-bin-path)/Tidemark"

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
install -m 0755 "$binary" "$app/Contents/MacOS/Tidemark"
install -m 0644 "$project/Resources/Info.plist" "$app/Contents/Info.plist"
install -m 0644 "$project/Resources/claude-usage.py" "$app/Contents/Resources/claude-usage.py"
iconset="$scratch/Tidemark.iconset"
mkdir -p "$iconset"
swift "$project/scripts/make-icon.swift" "$scratch/icon.png"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$scratch/icon.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    twice=$((size * 2))
    sips -z "$twice" "$twice" "$scratch/icon.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
/usr/bin/python3 - "$iconset" "$app/Contents/Resources/Tidemark.icns" <<'PYICON'
import pathlib, struct, sys
folder = pathlib.Path(sys.argv[1])
entries = [
    ("icp4", "icon_16x16.png"), ("icp5", "icon_32x32.png"),
    ("icp6", "icon_32x32@2x.png"), ("ic07", "icon_128x128.png"),
    ("ic08", "icon_256x256.png"), ("ic09", "icon_512x512.png"),
    ("ic10", "icon_512x512@2x.png"),
]
chunks = []
for kind, filename in entries:
    data = (folder / filename).read_bytes()
    chunks.append(kind.encode("ascii") + struct.pack(">I", len(data) + 8) + data)
body = b"".join(chunks)
pathlib.Path(sys.argv[2]).write_bytes(b"icns" + struct.pack(">I", len(body) + 8) + body)
PYICON
codesign --force --sign - "$app"
printf '%s\n' "$app"
