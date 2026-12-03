#!/bin/bash
# Removes the Tidemark hooks, quits the app and deletes it.
# Usage: scripts/uninstall.sh [--purge]   (--purge also deletes Tidemark's data and settings)
set -euo pipefail

project="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
purge=0
[[ "${1:-}" == "--purge" ]] && purge=1

/usr/bin/python3 "$project/scripts/configure.py" disconnect
pkill -x Tidemark 2>/dev/null || true

for app in "/Applications/Tidemark.app" "$HOME/Applications/Tidemark.app"; do
    if [[ -d "$app" ]]; then
        rm -rf "$app"
        echo "Removed $app"
    fi
done

if [[ $purge -eq 1 ]]; then
    rm -rf "$HOME/Library/Application Support/Tidemark"
    defaults delete local.tidemark.monitor 2>/dev/null || true
    echo "Removed Tidemark's data and settings"
fi
echo "Done. If Tidemark still shows under System Settings → General → Login Items, remove it there."
