# Tidemark

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt.md) · **Русский**

> Это перевод английского [README](../../README.md). При расхождениях верной считается английская версия.

Tidemark — приложение для строки меню macOS, которое показывает, сколько вы используете ИИ-помощников для программирования: токены и примерную стоимость, остаток лимита по подписке и какие сеансы работают, ждут вашего подтверждения или уже ответили. Поддерживаются **Claude Code**, **Codex** и **Antigravity**; все данные читаются из файлов и инструментов, которые уже есть на вашем Mac.

<p align="center">
  <img src="../screenshots/ru-light.png" width="360" alt="Tidemark в светлой теме, вид за сегодня">
  &nbsp;
  <img src="../screenshots/ru-dark.png" width="360" alt="Tidemark в тёмной теме, вид за 7 дней">
</p>

## Возможности

- **Расход токенов.** За сегодня, последние 7 или последние 30 дней, с разбивкой на ввод, вывод, запись в кэш и чтение из кэша, и примерной стоимостью по прайс-листу API. *Сегодня* показывает долю каждого инструмента за день; *7 д* и *30 д* — дневной график с разбивкой по инструментам.
- **Лимиты подписки.** 5-часовое и недельное окно Claude Code, Codex и Antigravity: сколько процентов осталось и когда лимит сбросится. Ниже 20 % окно становится оранжевым.
- **Сеансы.** Параллельные сеансы Claude Code и Codex; те, что ждут подтверждения или завершились ошибкой, — наверху, рядом с токенами, потраченными каждым сеансом сегодня. Щелчок по сеансу Codex открывает его, по сеансу Claude Code — копирует команду `claude --resume`.
- **Звук и уведомления.** Звук по завершении ответа (Стекло, Пинг, Поп, Герой или Субмарина, либо без звука) и уведомления macOS по желанию.
- **Светлая и тёмная тема** — как в системе или фиксированная.
- **Десять языков:** English, 简体中文, 繁體中文, 日本語, 한국어, Español, Français, Deutsch, Português, Русский.
- **Только локально.** У Tidemark нет сервера, и он ничего никуда не отправляет.

## Требования

- macOS 14 Sonoma или новее, Apple silicon или Intel
- Xcode Command Line Tools со Swift 5.10 или новее (`xcode-select --install`). Полный Xcode не нужен.
- Хотя бы одно из: Claude Code, Codex или Antigravity

## Установка

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/tidemark.git
cd tidemark
./scripts/install.sh
```

Скрипт собирает приложение из исходников, копирует его в `/Applications` (или в `~/Applications`, если в первую папку нельзя писать), подключает хуки Claude Code и Codex и запускает Tidemark. Ищите значок волн в строке меню.

Параметры:

| Параметр | Действие |
| --- | --- |
| `--dest DIR` | Установить не в `/Applications`, а в другое место |
| `--no-hooks` | Не трогать настройки Claude Code и Codex. Расход токенов и Antigravity продолжат работать, а список сеансов и лимит из строки состояния Claude — нет. |

Чтобы обновиться, выполните `git pull` и снова запустите `./scripts/install.sh`.

### После установки

1. **Перезапустите Claude Code и Codex**, чтобы они загрузили хуки. В Codex откройте `/hooks` и, когда спросят, доверьте обработчики Tidemark.
2. **Включите уведомления** (по желанию) колокольчиком в правом верхнем углу панели и разрешите их в запросе macOS.
3. **Выберите язык, тему и звук** в меню с шестерёнкой.

При первом запуске Tidemark добавляет себя в объекты входа. Это можно отключить в меню с шестерёнкой.

## Что читается

| | Токены | Лимиты подписки | Сеансы |
| --- | --- | --- | --- |
| **Claude Code** | `~/.claude/projects/**/*.jsonl` | `rate_limits` из строки состояния, иначе `/usage` у `claude` | Хуки |
| **Codex** | `~/.codex/sessions/**/*.jsonl` | `codex app-server` → `account/rateLimits/read` | Хуки |
| **Antigravity** | `~/.gemini/antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl` | `agy usage --json` | — |

- Настольное приложение, IDE и расширение VS Code для Antigravity используют один бэкенд `agy`, поэтому учитываются все три. Каждый разговор относится к папке, в которой он был открыт, по данным `conversation_summaries.db` из Antigravity. Старые чаты Gemini CLI в `~/.gemini/tmp` тоже учитываются.
- Журналы читаются инкрементально каждые 30 секунд, итоги сохраняются в `usage-index.json`; после первого прохода читаются только новые строки. Хранятся последние 62 дня.
- Если один и тот же ответ встречается в журнале несколько раз, он считается один раз.
- Хуки сохраняют только id сеанса, папку проекта, имя события, состояние и время — никогда не промпты и не ответы.
- Проверка лимитов не расходует лимит: `agy usage` и `/usage` только сообщают остаток.

Все данные Tidemark лежат в `~/Library/Application Support/Tidemark`; папку можно открыть из меню с шестерёнкой.

## Настройка

**Цены.** Стоимость — это оценка по прайс-листу API Anthropic и Google Gemini, а не сумма, которую списывают по подписке. У моделей Codex нет встроенных цен, и они показываются без цены. Чтобы добавить или изменить цены, положите `pricing.json` в папку данных, в долларах США за миллион токенов:

```json
{
  "gpt-6.1-sol": { "input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125 }
}
```

**Хуки для одного проекта.** Чтобы попробовать Tidemark только в одном проекте:

```sh
python3 scripts/configure.py connect --project /path/to/project
```

Другие параметры `configure.py`:

- `--provider claude` или `--provider codex`: подключить только один клиент.
- `--app PATH`: использовать приложение из другого места.
- `disconnect`: отменить подключение.

Перед каждым изменением файл копируется в резервную копию, а ваши остальные хуки и строка состояния сохраняются. Существующая строка состояния на основе команды оборачивается, и её вывод по-прежнему виден.

**Где лежат CLI.** Tidemark ищет `codex`, `claude` и `agy` в обычных местах установки и в `PATH`. Приложение строки меню не наследует `PATH` вашей оболочки, поэтому если CLI лежит в необычном месте, укажите его и перезапустите приложение:

```sh
launchctl setenv TIDEMARK_CODEX /path/to/codex    # also TIDEMARK_CLAUDE, TIDEMARK_AGY
```

Если вы перенесли эти папки, учитываются `CLAUDE_CONFIG_DIR`, `CODEX_HOME` и `GEMINI_HOME`.

## Удаление

```sh
./scripts/uninstall.sh          # удаляет хуки и приложение
./scripts/uninstall.sh --purge  # также стирает данные и настройки Tidemark
```

## Ограничения

- Только macOS.
- Лимиты подписки читаются собственными инструментами каждого клиента. Если клиент изменит формат вывода, чтение может перестать работать до обновления Tidemark. До тех пор панель показывает последнее верное значение и ошибку.
- У Antigravity нет хуков, поэтому его разговоры учитываются в токенах и лимитах, но не появляются в списке сеансов.
- Стоимость — оценка для сравнения, а не счёт.

## Разработка

```
Sources/Tidemark/   Swift app: panel, hooks entry point, token scanner, quota readers, translations
Resources/          Info.plist and the Claude /usage helper bundled into the app
scripts/            build, install, uninstall, hook configuration, icon, tests
Tests/              test programs run by scripts/test.sh
docs/               screenshots and translated READMEs
```

```sh
./scripts/build-app.sh                       # → build/Tidemark.app, ad hoc подпись
./scripts/test.sh                            # все тесты
open -n build/Tidemark.app --args --demo     # демо-данные, ничего не читает с вашего Mac
build/Tidemark.app/Contents/MacOS/Tidemark --usage-report week   # итоги по токенам в терминале
build/Tidemark.app/Contents/MacOS/Tidemark --render out.png dark today ru   # снимок панели
```

Основные файлы: `Panel.swift` (интерфейс), `Dashboard.swift` (состояние, уведомления, звуки), `TokenUsage.swift` (чтение журналов и цены), `Events.swift` (события сеансов и лимиты), `Hook.swift` (точка входа хуков без интерфейса), `CodexQuota.swift`, `ClaudeQuota.swift`, `AntigravityQuota.swift` и `Localization.swift`.

## Участие

Issues и pull requests приветствуются. Перед pull request запустите `./scripts/test.sh`.

Строки интерфейса проходят через `L("…")`, где ключ — английский текст. Добавьте строку в `Localization.swift` с переводами на остальные девять языков; `Tests/strings_test.py` проверит, что всё переведено.

## Лицензия

[MIT](../../LICENSE)

Tidemark — независимый проект, не связанный с Anthropic, OpenAI или Google и не одобренный ими. Claude, Codex, Antigravity и Gemini — товарные знаки соответствующих владельцев.
