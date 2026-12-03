#!/bin/bash
# Builds Tidemark from source, installs it, connects the Claude Code and Codex hooks, and opens it.
# Usage: scripts/install.sh [--dest DIR] [--no-hooks]
set -euo pipefail

project="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
dest="/Applications"
hooks=1
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dest) dest="$2"; shift 2 ;;
        --no-hooks) hooks=0; shift ;;
        -h|--help) sed -n '2,3p' "$0"; exit 0 ;;
        *) echo "Unknown option: $1" >&2; exit 64 ;;
    esac
done

if ! command -v swift >/dev/null 2>&1; then
    echo "Swift was not found. Install the Xcode Command Line Tools first: xcode-select --install" >&2
    exit 1
fi
if [[ "$dest" == "/Applications" && ! -w "$dest" ]]; then
    dest="$HOME/Applications"
fi
mkdir -p "$dest"
app="$(cd -- "$dest" && pwd)/Tidemark.app"

echo "Building Tidemark…"
staged="$project/build/Tidemark.app"
"$project/scripts/build-app.sh" "$staged" >/dev/null

pkill -x Tidemark 2>/dev/null || true
rm -rf "$app"
ditto "$staged" "$app"
echo "Installed $app"

if [[ $hooks -eq 1 ]]; then
    /usr/bin/python3 "$project/scripts/configure.py" connect --app "$app"
fi
open "$app" --args --show
echo "Tidemark is running: look for the waves icon in the menu bar."
