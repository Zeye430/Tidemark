# Tidemark

**English** · [简体中文](docs/i18n/README.zh-CN.md) · [繁體中文](docs/i18n/README.zh-TW.md) · [日本語](docs/i18n/README.ja.md) · [한국어](docs/i18n/README.ko.md) · [Español](docs/i18n/README.es.md) · [Français](docs/i18n/README.fr.md) · [Deutsch](docs/i18n/README.de.md) · [Português](docs/i18n/README.pt.md) · [Русский](docs/i18n/README.ru.md)

Tidemark is a macOS menu bar app that shows how much your AI coding assistants are being used: tokens and estimated cost, the plan limits you have left, and which sessions are running, waiting for you or done. It works with **Claude Code**, **Codex** and **Antigravity**, and everything is read from files and tools already on your Mac.

<p align="center">
  <img src="docs/screenshots/en-light.png" width="360" alt="Tidemark in light mode, Today view">
  &nbsp;
  <img src="docs/screenshots/en-dark.png" width="360" alt="Tidemark in dark mode, 7-day view">
</p>

## Features

- **Token usage.** Today, the last 7 days or the last 30 days, split into input, output, cache writes and cache reads, with an estimated cost at API list prices. *Today* shows each tool's share of the day; *7d* and *30d* show a daily chart stacked by tool.
- **Plan limits.** The 5-hour and weekly windows for Claude Code, Codex and Antigravity: percent remaining and time until reset. A window turns orange below 20%.
- **Sessions.** Parallel Claude Code and Codex sessions, with the ones that need your approval or failed listed first, plus tokens each session used today. Click a Codex session to open it; click a Claude Code session to copy its `claude --resume` command.
- **Reply sound and notifications.** A sound when a reply finishes (Glass, Ping, Pop, Hero or Submarine, or off), and optional macOS notifications.
- **Light and dark**, following the system or fixed.
- **Ten languages:** English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский.
- **Local only.** Tidemark has no server and sends nothing anywhere.

## Requirements

- macOS 14 Sonoma or later, Apple silicon or Intel
- Xcode Command Line Tools with Swift 5.10 or later (`xcode-select --install`). Full Xcode is not needed.
- At least one of Claude Code, Codex or Antigravity

## Install

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/tidemark.git
cd tidemark
./scripts/install.sh
```

The script builds the app from source, copies it to `/Applications` (or `~/Applications` if that folder isn't writable), connects the Claude Code and Codex hooks, and opens Tidemark. Look for the waves icon in the menu bar.

Options:

| Option | Effect |
| --- | --- |
| `--dest DIR` | Install somewhere other than `/Applications` |
| `--no-hooks` | Don't touch Claude Code or Codex settings. Token usage and Antigravity still work; sessions and the Claude status-line quota won't. |

To update later, `git pull` and run `./scripts/install.sh` again.

### After installing

1. **Restart Claude Code and Codex** so they load the hooks. In Codex, open `/hooks` and trust the Tidemark handlers when asked.
2. **Turn on notifications** (optional) with the bell in the panel's top right and allow them in the macOS prompt.
3. **Pick a language, appearance and reply sound** from the gear menu.

Tidemark adds itself to Login Items on first launch. You can turn that off in the gear menu.

## What it reads

| | Tokens | Plan limits | Sessions |
| --- | --- | --- | --- |
| **Claude Code** | `~/.claude/projects/**/*.jsonl` | The status line's `rate_limits`, or `claude` `/usage` as a fallback | Hooks |
| **Codex** | `~/.codex/sessions/**/*.jsonl` | `codex app-server` → `account/rateLimits/read` | Hooks |
| **Antigravity** | `~/.gemini/antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl` | `agy usage --json` | — |

- Antigravity's desktop app, IDE and VS Code extension share one `agy` backend, so all three are covered. Each conversation is filed under the folder it was opened in, read from Antigravity's `conversation_summaries.db`. Older Gemini CLI chats in `~/.gemini/tmp` are counted too.
- Transcripts are read incrementally every 30 seconds and summarized in `usage-index.json`, so after the first scan only new lines are read. The last 62 days are kept.
- Repeated log lines for the same reply are counted once.
- Hooks store only the session id, project folder, event name, status and time, never prompts or replies.
- Reading limits doesn't use up any quota: `agy usage` and `/usage` only report.

All of Tidemark's data lives in `~/Library/Application Support/Tidemark`. Open it from the gear menu.

## Configuration

**Prices.** Costs are estimates at Anthropic and Google Gemini API list prices, which is not what a subscription is billed. Codex models have no built-in price and show as unpriced. To add or override prices, put a `pricing.json` in the data folder. Prices are in USD per million tokens:

```json
{
  "gpt-6.1-sol": { "input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125 }
}
```

**Project-level hooks.** To try Tidemark in one project only:

```sh
python3 scripts/configure.py connect --project /path/to/project
```

Other `configure.py` options: `--provider claude` or `--provider codex` to connect one client, `--app PATH` for an app in a custom location, and `disconnect` to undo. Every change backs up the file first and keeps your other hooks and status line. An existing command status line is wrapped, so its output still shows.

**Client locations.** Tidemark looks for `codex`, `claude` and `agy` in their usual install folders and on `PATH`. A menu bar app doesn't inherit your shell's `PATH`, so if a CLI lives somewhere unusual, point Tidemark at it and relaunch the app:

```sh
launchctl setenv TIDEMARK_CODEX /path/to/codex    # also TIDEMARK_CLAUDE, TIDEMARK_AGY
```

`CLAUDE_CONFIG_DIR`, `CODEX_HOME` and `GEMINI_HOME` are honored if you've moved those folders.

## Uninstall

```sh
./scripts/uninstall.sh          # remove hooks and the app
./scripts/uninstall.sh --purge  # also delete Tidemark's data and settings
```

## Limitations

- macOS only.
- Plan limits come from the clients' own tools. If a client changes its output, the reading can stop until Tidemark is updated. The panel keeps the last good reading and shows the error.
- Antigravity conversations count toward tokens and limits but don't appear in the session list, because Antigravity has no hooks.
- Cost is an estimate for comparison, not a bill.

## Development

```
Sources/Tidemark/   Swift app: panel, hooks entry point, token scanner, quota readers, translations
Resources/          Info.plist and the Claude /usage helper bundled into the app
scripts/            build, install, uninstall, hook configuration, icon, tests
Tests/              test programs run by scripts/test.sh
docs/               screenshots and translated READMEs
```

```sh
./scripts/build-app.sh                       # → build/Tidemark.app, signed ad hoc
./scripts/test.sh                            # all tests
open -n build/Tidemark.app --args --demo     # demo data, reads nothing from your Mac
build/Tidemark.app/Contents/MacOS/Tidemark --usage-report week   # token totals in the terminal
build/Tidemark.app/Contents/MacOS/Tidemark --render out.png dark today en   # panel snapshot
```

Main files: `Panel.swift` (UI), `Dashboard.swift` (state, notifications, sounds), `TokenUsage.swift` (transcript scanning and pricing), `Events.swift` (session events and quotas), `Hook.swift` (the headless hook entry point), `CodexQuota.swift`, `ClaudeQuota.swift`, `AntigravityQuota.swift`, and `Localization.swift`.

## Contributing

Issues and pull requests are welcome. Please run `./scripts/test.sh` before opening a pull request.

Interface text goes through `L("…")` with the English text as the key. Add a row for it in `Localization.swift` with the nine other languages; `Tests/strings_test.py` checks that every string is translated. This README is the reference version: translations in `docs/i18n/` follow it, and if they disagree, this one is correct.

## License

[MIT](LICENSE)

Tidemark is an independent project and is not affiliated with or endorsed by Anthropic, OpenAI or Google. Claude, Codex, Antigravity and Gemini are trademarks of their respective owners.
