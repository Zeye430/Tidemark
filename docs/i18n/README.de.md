# Tidemark

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · **Deutsch** · [Português](README.pt.md) · [Русский](README.ru.md)

> Dies ist eine Übersetzung der englischen [README](../../README.md). Bei Abweichungen gilt die englische Fassung.

Tidemark ist eine App für die macOS-Menüleiste, die zeigt, wie stark du deine KI-Programmierassistenten nutzt: Tokens und geschätzte Kosten, das verbleibende Kontingent deines Abos und welche Sitzungen laufen, auf deine Freigabe warten oder fertig sind. Sie funktioniert mit **Claude Code**, **Codex** und **Antigravity** und liest alles aus Dateien und Werkzeugen, die bereits auf deinem Mac liegen.

<p align="center">
  <img src="../screenshots/de-light.png" width="360" alt="Tidemark im hellen Modus, Ansicht Heute">
  &nbsp;
  <img src="../screenshots/de-dark.png" width="360" alt="Tidemark im dunklen Modus, 7-Tage-Ansicht">
</p>

## Funktionen

- **Token-Verbrauch.** Heute, die letzten 7 oder die letzten 30 Tage, aufgeteilt in Eingabe, Ausgabe, Cache-Schreiben und Cache-Lesen, mit geschätzten Kosten nach API-Listenpreis. *Heute* zeigt den Anteil jedes Werkzeugs am Tag; *7 T* und *30 T* zeigen ein tägliches Diagramm, gestapelt nach Werkzeug.
- **Kontingente.** Das 5-Stunden- und das Wochenfenster von Claude Code, Codex und Antigravity: verbleibender Anteil und Zeit bis zum Zurücksetzen. Unter 20 % wird ein Fenster orange.
- **Sitzungen.** Parallele Sitzungen von Claude Code und Codex; Sitzungen, die eine Freigabe brauchen oder fehlgeschlagen sind, stehen oben, dazu die heute je Sitzung verbrauchten Tokens. Ein Klick auf eine Codex-Sitzung öffnet sie, ein Klick auf eine Claude-Code-Sitzung kopiert ihren `claude --resume`-Befehl.
- **Ton und Mitteilungen.** Ein Ton, wenn eine Antwort fertig ist (Glas, Ping, Pop, Held oder U-Boot, oder aus), und optionale macOS-Mitteilungen.
- **Hell und dunkel**, wie im System oder fest eingestellt.
- **Zehn Sprachen:** English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский.
- **Nur lokal.** Tidemark hat keinen Server und sendet nichts irgendwohin.

## Voraussetzungen

- macOS 14 Sonoma oder neuer, Apple Silicon oder Intel
- Xcode Command Line Tools mit Swift 5.10 oder neuer (`xcode-select --install`). Das vollständige Xcode ist nicht nötig.
- Mindestens eines davon: Claude Code, Codex oder Antigravity

## Installation

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/tidemark.git
cd tidemark
./scripts/install.sh
```

Das Skript baut die App aus dem Quellcode, kopiert sie nach `/Applications` (oder nach `~/Applications`, wenn der Ordner nicht beschreibbar ist), verbindet die Hooks von Claude Code und Codex und öffnet Tidemark. Achte auf das Wellen-Symbol in der Menüleiste.

Optionen:

| Option | Wirkung |
| --- | --- |
| `--dest DIR` | An einem anderen Ort als `/Applications` installieren |
| `--no-hooks` | Die Einstellungen von Claude Code und Codex nicht ändern. Token-Verbrauch und Antigravity funktionieren weiter, Sitzungen und das Kontingent aus der Claude-Statuszeile nicht. |

Zum Aktualisieren `git pull` ausführen und `./scripts/install.sh` erneut starten.

### Nach der Installation

1. **Claude Code und Codex neu starten**, damit sie die Hooks laden. In Codex `/hooks` öffnen und den Tidemark-Handlern vertrauen, wenn danach gefragt wird.
2. **Mitteilungen einschalten** (optional) über die Glocke oben rechts im Panel und in der macOS-Abfrage erlauben.
3. **Sprache, Erscheinungsbild und Ton wählen** im Zahnradmenü.

Tidemark trägt sich beim ersten Start in die Anmeldeobjekte ein. Das lässt sich im Zahnradmenü abschalten.

## Was gelesen wird

| | Tokens | Kontingente | Sitzungen |
| --- | --- | --- | --- |
| **Claude Code** | `~/.claude/projects/**/*.jsonl` | `rate_limits` aus der Statuszeile, ersatzweise `/usage` von `claude` | Hooks |
| **Codex** | `~/.codex/sessions/**/*.jsonl` | `codex app-server` → `account/rateLimits/read` | Hooks |
| **Antigravity** | `~/.gemini/antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl` | `agy usage --json` | — |

- Desktop-App, IDE und VS-Code-Erweiterung von Antigravity nutzen dasselbe `agy`-Backend, daher werden alle drei erfasst. Jede Unterhaltung wird dem Ordner zugeordnet, in dem sie geöffnet wurde, laut Antigravitys `conversation_summaries.db`. Ältere Gemini-CLI-Chats in `~/.gemini/tmp` werden ebenfalls gezählt.
- Die Protokolle werden alle 30 Sekunden inkrementell gelesen und in `usage-index.json` zusammengefasst; nach dem ersten Durchlauf werden nur neue Zeilen gelesen. Die letzten 62 Tage bleiben erhalten.
- Taucht dieselbe Antwort mehrfach im Protokoll auf, wird sie nur einmal gezählt.
- Hooks speichern nur Sitzungs-ID, Projektordner, Ereignisname, Status und Uhrzeit, niemals Prompts oder Antworten.
- Das Abfragen der Kontingente verbraucht kein Kontingent: `agy usage` und `/usage` melden nur.

Alle Daten von Tidemark liegen in `~/Library/Application Support/Tidemark`; der Ordner lässt sich über das Zahnradmenü öffnen.

## Konfiguration

**Preise.** Die Kosten sind Schätzungen nach den Listenpreisen der Anthropic- und Google-Gemini-API; ein Abo wird anders abgerechnet. Codex-Modelle haben keinen eingebauten Preis und erscheinen ohne Preis. Um Preise zu ergänzen oder zu überschreiben, lege eine `pricing.json` in den Datenordner, in USD pro Million Tokens:

```json
{
  "gpt-6.1-sol": { "input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125 }
}
```

**Hooks pro Projekt.** Um Tidemark nur in einem Projekt auszuprobieren:

```sh
python3 scripts/configure.py connect --project /path/to/project
```

Weitere Optionen von `configure.py`:

- `--provider claude` oder `--provider codex`: nur einen Client verbinden.
- `--app PATH`: eine App an einem anderen Ort verwenden.
- `disconnect`: die Verbindung rückgängig machen.

Jede Änderung sichert die Datei vorher und behält deine anderen Hooks und deine Statuszeile bei. Eine bestehende befehlsbasierte Statuszeile wird umschlossen, ihre Ausgabe bleibt sichtbar.

**Speicherort der CLIs.** Tidemark sucht `codex`, `claude` und `agy` an den üblichen Installationsorten und im `PATH`. Eine Menüleisten-App übernimmt den `PATH` deiner Shell nicht. Liegt ein CLI an einem ungewöhnlichen Ort, teile ihn Tidemark mit und starte die App neu:

```sh
launchctl setenv TIDEMARK_CODEX /path/to/codex    # also TIDEMARK_CLAUDE, TIDEMARK_AGY
```

Wenn du diese Ordner verschoben hast, werden `CLAUDE_CONFIG_DIR`, `CODEX_HOME` und `GEMINI_HOME` berücksichtigt.

## Deinstallation

```sh
./scripts/uninstall.sh          # entfernt Hooks und App
./scripts/uninstall.sh --purge  # löscht zusätzlich Daten und Einstellungen von Tidemark
```

## Einschränkungen

- Nur macOS.
- Kontingente werden über die eigenen Werkzeuge der Clients gelesen. Ändert ein Client sein Ausgabeformat, kann das Lesen ausfallen, bis Tidemark angepasst ist. Bis dahin zeigt das Panel den letzten gültigen Wert und den Fehler.
- Antigravity hat keine Hooks. Seine Unterhaltungen zählen zu Tokens und Kontingenten, erscheinen aber nicht in der Sitzungsliste.
- Die Kosten sind eine Schätzung zum Vergleichen, keine Rechnung.

## Entwicklung

```
Sources/Tidemark/   Swift app: panel, hooks entry point, token scanner, quota readers, translations
Resources/          Info.plist and the Claude /usage helper bundled into the app
scripts/            build, install, uninstall, hook configuration, icon, tests
Tests/              test programs run by scripts/test.sh
docs/               screenshots and translated READMEs
```

```sh
./scripts/build-app.sh                       # → build/Tidemark.app, ad hoc signiert
./scripts/test.sh                            # alle Tests
open -n build/Tidemark.app --args --demo     # Demodaten, liest nichts von deinem Mac
build/Tidemark.app/Contents/MacOS/Tidemark --usage-report week   # Token-Summen im Terminal
build/Tidemark.app/Contents/MacOS/Tidemark --render out.png dark today de   # Panel-Screenshot
```

Wichtige Dateien: `Panel.swift` (Oberfläche), `Dashboard.swift` (Zustand, Mitteilungen, Töne), `TokenUsage.swift` (Protokolle lesen und Preise berechnen), `Events.swift` (Sitzungsereignisse und Kontingente), `Hook.swift` (Einstieg für Hooks ohne Oberfläche), `CodexQuota.swift`, `ClaudeQuota.swift`, `AntigravityQuota.swift` und `Localization.swift`.

## Mitwirken

Issues und Pull Requests sind willkommen. Bitte vor einem Pull Request `./scripts/test.sh` ausführen.

Texte der Oberfläche laufen über `L("…")` mit dem englischen Text als Schlüssel. Ergänze in `Localization.swift` eine Zeile mit den neun anderen Sprachen; `Tests/strings_test.py` prüft, dass alles übersetzt ist.

## Lizenz

[MIT](../../LICENSE)

Tidemark ist ein unabhängiges Projekt und steht in keiner Verbindung zu Anthropic, OpenAI oder Google und wird von ihnen nicht unterstützt. Claude, Codex, Antigravity und Gemini sind Marken ihrer jeweiligen Inhaber.
