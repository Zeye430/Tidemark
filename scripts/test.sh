#!/bin/bash
# Runs every test. Builds build/Tidemark.app first if it is missing (or set TIDEMARK_APP).
set -euo pipefail

project="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$project"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
src=Sources/Tidemark

swiftc -parse-as-library -o "$work/usage" \
    "$src/Events.swift" "$src/Hook.swift" "$src/TokenUsage.swift" "$src/AntigravityQuota.swift" \
    "$src/Localization.swift" "$src/SessionTitle.swift" Tests/UsageTests.swift
"$work/usage" "$work/usage-data"

swiftc -parse-as-library -o "$work/history" "$src/Events.swift" "$src/Localization.swift" Tests/HistoryTests.swift
"$work/history"

/usr/bin/python3 Tests/strings_test.py

app="${TIDEMARK_APP:-$project/build/Tidemark.app}"
if [[ ! -x "$app/Contents/MacOS/Tidemark" ]]; then
    scripts/build-app.sh "$app" >/dev/null
fi
/usr/bin/python3 Tests/hooks_test.py "$app"
