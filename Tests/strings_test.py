#!/usr/bin/env python3
"""Checks Tidemark's translation table against the strings the sources use.

Usage: python3 Tests/strings_test.py
"""
import pathlib
import re
import sys

SOURCES = pathlib.Path(__file__).resolve().parent.parent / "Sources/Tidemark"
LANGUAGES = ["zh-Hans", "zh-Hant", "ja", "ko", "es", "fr", "de", "pt", "ru"]
CJK_SCRIPTS = {"zh-Hans", "zh-Hant", "ja", "ko"}
NON_LATIN = re.compile(r"[\u0400-\u04ff\u3040-\u30ff\u3400-\u9fff\uac00-\ud7af]")
PLACEHOLDER = re.compile(r"%[@d]")

table_source = (SOURCES / "Localization.swift").read_text()
body = table_source[table_source.index("static let table"):]
rows = {}
for key, values in re.findall(r'^\s*"((?:[^"\\]|\\.)*)": \[(.*)\],\s*$', body, re.M):
    rows[key] = re.findall(r'"((?:[^"\\]|\\.)*)"', values)

problems = []
used = set()
for path in sorted(SOURCES.glob("*.swift")):
    for number, line in enumerate(path.read_text().splitlines(), 1):
        used.update(re.findall(r'\bL\("((?:[^"\\]|\\.)*)"', line))
        # Only the translation table may contain non-English text, plus each language's own name.
        if path.name == "Localization.swift" and (line.strip().startswith('"') or "case ." in line):
            continue
        if NON_LATIN.search(line):
            problems.append(f"{path.name}:{number}: non-English text outside the translation table")

for key in sorted(used - rows.keys()):
    problems.append(f"missing row: {key!r}")
for key in sorted(rows.keys() - used):
    problems.append(f"unused row: {key!r}")
for key, values in rows.items():
    if NON_LATIN.search(key):
        problems.append(f"{key!r}: keys must be English")
    if len(values) != len(LANGUAGES):
        problems.append(f"{key!r}: {len(values)} translations, expected {len(LANGUAGES)}")
        continue
    wanted = PLACEHOLDER.findall(key)
    for language, value in zip(LANGUAGES, values):
        if PLACEHOLDER.findall(value) != wanted:
            problems.append(f"{key!r} [{language}]: placeholders {PLACEHOLDER.findall(value)} != {wanted}")
        if language not in CJK_SCRIPTS and language != "ru" and NON_LATIN.search(value):
            problems.append(f"{key!r} [{language}]: unexpected script")

if problems:
    print("\n".join(problems))
    sys.exit(1)
print(f"PASS: {len(rows)} strings x {len(LANGUAGES) + 1} languages, all used, placeholders match")
