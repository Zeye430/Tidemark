# Tidemark

[English](../../README.md) · [简体中文](README.zh-CN.md) · **繁體中文** · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt.md) · [Русский](README.ru.md)

> 本文譯自英文 [README](../../README.md)。如有出入，以英文版為準。

Tidemark 是一個 macOS 選單列 App，用來查看 AI 程式設計助理的用量：用了多少 token、按 API 價格大約值多少錢、訂閱額度還剩多少，以及哪些對話正在執行、在等你核准或已經回覆完成。支援 **Claude Code**、**Codex** 和 **Antigravity**，所有資料都從你 Mac 上既有的檔案和工具讀取。

名稱取自「潮痕」，也就是水位線。

<p align="center">
  <img src="../screenshots/zh-Hant-light.png" width="360" alt="Tidemark 淺色外觀，今日檢視">
  &nbsp;
  <img src="../screenshots/zh-Hant-dark.png" width="360" alt="Tidemark 深色外觀，7 天檢視">
</p>

## 功能

- **Token 用量**：可查看今日、最近 7 天或最近 30 天，拆成輸入、輸出、快取寫入和快取讀取，並按 API 牌價估算費用。「今日」顯示三家當天各佔多少，「7 天」和「30 天」顯示按工具分色的每日長條圖。
- **訂閱額度**：Claude Code、Codex 和 Antigravity 的 5 小時與每週額度，顯示剩餘百分比和重置倒數。剩餘不到 20% 時會變成橘色。
- **對話**：Claude Code 和 Codex 的並行對話。等你核准或執行失敗的排在最前面，並顯示每個對話今天用了多少 token。點 Codex 對話會直接開啟；點 Claude Code 對話會複製對應的 `claude --resume` 指令。
- **提示音和通知**：回覆完成時播放提示音，有玻璃、叮、啵、號角、潛艇五種可選，也可以關閉。也可以選擇傳送系統通知。
- **淺色和深色**外觀，可以跟隨系統，也可以固定其中一種。
- **十種介面語言**：English、简体中文、繁體中文、日本語、한국어、Español、Français、Deutsch、Português、Русский。
- **只在本機執行**：Tidemark 沒有伺服器，也不會把任何資料傳出去。

## 系統需求

- macOS 14 Sonoma 或更新版本，Apple 晶片和 Intel 處理器皆可
- Xcode 命令列工具，Swift 5.10 或更新版本（執行 `xcode-select --install` 安裝）。不需要完整的 Xcode。
- 至少安裝 Claude Code、Codex、Antigravity 其中之一

## 安裝

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/tidemark.git
cd tidemark
./scripts/install.sh
```

這個腳本會從原始碼編譯 App，安裝到 `/Applications`（沒有寫入權限時改裝到 `~/Applications`），接上 Claude Code 和 Codex 的 hooks，然後開啟 Tidemark。裝好後在選單列找水波圖示。

可選參數：

| 參數 | 作用 |
| --- | --- |
| `--dest 目錄` | 安裝到 `/Applications` 以外的位置 |
| `--no-hooks` | 不修改 Claude Code 和 Codex 的設定。token 統計和 Antigravity 照常可用，但沒有對話列表，也收不到 Claude 狀態列推送的額度。 |

之後要更新時，先 `git pull`，再執行一次 `./scripts/install.sh`。

### 安裝之後

1. **重新啟動 Claude Code 和 Codex**，讓它們載入 hooks。Codex 會提示你在 `/hooks` 裡檢視並信任 Tidemark 的指令。
2. **開啟通知**（可選）：點面板右上角的鈴鐺，在 macOS 跳出的提示中允許。
3. **選擇語言、外觀和提示音**：都在齒輪選單裡。

Tidemark 第一次啟動時會把自己加入登入項目，開機自動執行。不需要的話可以在齒輪選單裡關閉。

## 讀取哪些資料

| | Token | 訂閱額度 | 對話 |
| --- | --- | --- | --- |
| **Claude Code** | `~/.claude/projects/**/*.jsonl` | 狀態列推送的 `rate_limits`，讀不到時執行 `claude` 的 `/usage` 補讀 | hooks |
| **Codex** | `~/.codex/sessions/**/*.jsonl` | `codex app-server` 的 `account/rateLimits/read` | hooks |
| **Antigravity** | `~/.gemini/antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl` | `agy usage --json` | — |

- Antigravity 的桌面 App、IDE 和 VS Code 延伸模組共用同一個 `agy` 後台，三種用法都能統計。每個對話依開啟時所在的資料夾歸入對應專案，這項資訊來自 Antigravity 的 `conversation_summaries.db`。`~/.gemini/tmp` 下舊版 Gemini CLI 的對話也會計入。
- 每 30 秒增量讀取一次對話紀錄，彙總結果存在 `usage-index.json`。第一次掃描之後只讀新增內容。資料保留最近 62 天。
- 同一則回覆在紀錄中出現多次時只算一次。
- hooks 只記錄對話 ID、專案目錄、事件名稱、狀態和時間，不會記錄你的提問或模型的回覆。
- 讀取額度不會消耗額度：`agy usage` 和 `/usage` 都只是查詢。

Tidemark 自己的資料都在 `~/Library/Application Support/Tidemark`，可從齒輪選單直接開啟。

## 設定

**價格**：費用按 Anthropic 和 Google Gemini 的 API 牌價估算，和訂閱的實際扣款不同。Codex 的模型沒有內建價格，顯示為「未計價」。若要補充或覆寫價格，在資料夾中放一個 `pricing.json`，單位是每百萬 token 多少美元：

```json
{
  "gpt-6.1-sol": { "input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125 }
}
```

**只在一個專案裡試用**：

```sh
python3 scripts/configure.py connect --project /path/to/project
```

`configure.py` 的其他參數：

- `--provider claude` 或 `--provider codex`：只接其中一家。
- `--app 路徑`：App 安裝在其他位置時指定。
- `disconnect`：取消連接。

每次變更前都會先備份原檔，並保留你既有的其他 hooks 和狀態列。如果你原本的狀態列是一條指令，Tidemark 會把它包起來，原本的輸出照常顯示。

**命令列工具的位置**：Tidemark 會在常見的安裝位置和 `PATH` 中尋找 `codex`、`claude` 和 `agy`。選單列 App 拿不到你在終端機設定的 `PATH`，所以如果某個工具裝在不常見的位置，用下面的指令告訴 Tidemark，然後重新開啟 App：

```sh
launchctl setenv TIDEMARK_CODEX /path/to/codex    # also TIDEMARK_CLAUDE, TIDEMARK_AGY
```

如果你移動過 `CLAUDE_CONFIG_DIR`、`CODEX_HOME` 或 `GEMINI_HOME`，Tidemark 會使用你設定的位置。

## 解除安裝

```sh
./scripts/uninstall.sh          # 移除 hooks 和 App
./scripts/uninstall.sh --purge  # 同時刪除 Tidemark 的資料和設定
```

## 已知限制

- 只支援 macOS。
- 訂閱額度是透過各家用戶端自己的工具讀取。用戶端改變輸出格式時，讀取可能失效，直到 Tidemark 更新。失效期間面板會保留最後一次有效讀數，並顯示錯誤原因。
- Antigravity 沒有 hooks，所以它的對話會計入 token 和額度，但不會出現在對話列表中。
- 費用只是方便比較的估算，不是帳單。

## 開發

```
Sources/Tidemark/   Swift app: panel, hooks entry point, token scanner, quota readers, translations
Resources/          Info.plist and the Claude /usage helper bundled into the app
scripts/            build, install, uninstall, hook configuration, icon, tests
Tests/              test programs run by scripts/test.sh
docs/               screenshots and translated READMEs
```

```sh
./scripts/build-app.sh                       # 產生 build/Tidemark.app，本機臨時簽署
./scripts/test.sh                            # 執行全部測試
open -n build/Tidemark.app --args --demo     # 示範資料，不讀取本機任何內容
build/Tidemark.app/Contents/MacOS/Tidemark --usage-report week   # 在終端機輸出 token 彙總
build/Tidemark.app/Contents/MacOS/Tidemark --render out.png dark today zh-Hant   # 產生面板截圖
```

主要檔案：

- `Panel.swift`：介面
- `Dashboard.swift`：狀態、通知和提示音
- `TokenUsage.swift`：讀取對話紀錄並計價
- `Events.swift`：對話事件和額度模型
- `Hook.swift`：無介面的 hook 進入點
- `CodexQuota.swift`、`ClaudeQuota.swift`、`AntigravityQuota.swift`：讀取三家的訂閱額度
- `Localization.swift`：十種語言的介面文字

## 參與貢獻

歡迎提出 issue 和 pull request。送出前請執行 `./scripts/test.sh`。

介面文字一律透過 `L("…")` 呼叫，以英文原文作為鍵。新增文字時，要在 `Localization.swift` 補上其餘九種語言的翻譯，`Tests/strings_test.py` 會檢查是否有遺漏。

## 授權

[MIT](../../LICENSE)

Tidemark 是獨立專案，與 Anthropic、OpenAI、Google 沒有關聯，也未獲得其認可。Claude、Codex、Antigravity 和 Gemini 是各自所有者的商標。
