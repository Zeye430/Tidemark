# Tidemark

[English](../../README.md) · [简体中文](README.zh-CN.md) · [繁體中文](README.zh-TW.md) · **日本語** · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt.md) · [Русский](README.ru.md)

> この文書は英語版 [README](../../README.md) の翻訳です。内容が異なる場合は英語版が正となります。

Tidemark は、AI コーディングアシスタントの利用状況を表示する macOS のメニューバーアプリです。使ったトークン数と API 価格での概算費用、プランの残り上限、そしてどのセッションが実行中か、承認待ちか、応答済みかがひと目でわかります。**Claude Code**、**Codex**、**Antigravity** に対応し、データはすべて Mac 上にある既存のファイルとツールから読み取ります。

<p align="center">
  <img src="../screenshots/ja-light.png" width="360" alt="ライトモードの Tidemark（今日）">
  &nbsp;
  <img src="../screenshots/ja-dark.png" width="360" alt="ダークモードの Tidemark（7日間）">
</p>

## 機能

- **トークン使用量**：今日・直近 7 日・直近 30 日を、入力・出力・キャッシュ書き込み・キャッシュ読み取りに分けて表示し、API の定価で費用を概算します。「今日」ではツールごとの割合、「7日」「30日」ではツール別に色分けした日別グラフを表示します。
- **プラン上限**：Claude Code、Codex、Antigravity の 5 時間枠と週間枠の残り割合と、リセットまでの時間。残りが 20% を切るとオレンジになります。
- **セッション**：Claude Code と Codex の並行セッション。承認待ちと失敗したものが先頭に並び、各セッションの今日のトークン数も表示します。Codex のセッションはクリックで開き、Claude Code のセッションはクリックで `claude --resume` コマンドをコピーします。
- **完了サウンドと通知**：応答が終わるとサウンドが鳴ります（ガラス、ピン、ポップ、ヒーロー、潜水艦、またはオフ）。macOS の通知も送れます。
- **ライトとダーク**：システムに合わせるか、どちらかに固定できます。
- **10 言語**：English、简体中文、繁體中文、日本語、한국어、Español、Français、Deutsch、Português、Русский。
- **ローカルのみ**：サーバーはなく、どこにもデータを送信しません。

## 動作環境

- macOS 14 Sonoma 以降（Apple シリコン・Intel どちらも可）
- Swift 5.10 以降を含む Xcode Command Line Tools（`xcode-select --install`）。Xcode 本体は不要です。
- Claude Code、Codex、Antigravity のいずれか 1 つ以上

## インストール

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/tidemark.git
cd tidemark
./scripts/install.sh
```

スクリプトはソースからアプリをビルドし、`/Applications`（書き込めない場合は `~/Applications`）にコピーして、Claude Code と Codex の hooks を接続し、Tidemark を起動します。メニューバーの波のアイコンを探してください。

オプション：

| オプション | 内容 |
| --- | --- |
| `--dest DIR` | `/Applications` 以外にインストールする |
| `--no-hooks` | Claude Code と Codex の設定を変更しない。トークン使用量と Antigravity は使えますが、セッション一覧と Claude のステータスラインからの上限は表示されません。 |

更新するときは `git pull` してから `./scripts/install.sh` をもう一度実行します。

### インストール後

1. **Claude Code と Codex を再起動**して hooks を読み込ませます。Codex では `/hooks` を開き、確認が出たら Tidemark のハンドラを信頼してください。
2. **通知をオンにする**（任意）：パネル右上のベルを押し、macOS の確認で許可します。
3. **言語・外観・完了サウンドを選ぶ**：歯車メニューから設定できます。

Tidemark は初回起動時にログイン項目に追加されます。歯車メニューからオフにできます。

## 読み取るデータ

| | トークン | プラン上限 | セッション |
| --- | --- | --- | --- |
| **Claude Code** | `~/.claude/projects/**/*.jsonl` | ステータスラインの `rate_limits`、なければ `claude` の `/usage` | hooks |
| **Codex** | `~/.codex/sessions/**/*.jsonl` | `codex app-server` の `account/rateLimits/read` | hooks |
| **Antigravity** | `~/.gemini/antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl` | `agy usage --json` | — |

- Antigravity のデスクトップアプリ、IDE、VS Code 拡張機能は同じ `agy` バックエンドを使うので、3 つとも集計されます。各会話は開いたフォルダのプロジェクトに分類されます（Antigravity の `conversation_summaries.db` から取得）。`~/.gemini/tmp` にある旧 Gemini CLI の会話も集計します。
- 会話記録は 30 秒ごとに差分だけを読み、集計結果を `usage-index.json` に保存します。初回スキャン以降は新しい行だけを読みます。保持期間は直近 62 日です。
- 同じ応答が記録に複数回現れても 1 回として数えます。
- hooks が保存するのはセッション ID、プロジェクトフォルダ、イベント名、状態、時刻だけで、プロンプトや応答は保存しません。
- 上限の取得で上限を消費することはありません。`agy usage` と `/usage` は照会のみです。

Tidemark のデータはすべて `~/Library/Application Support/Tidemark` にあり、歯車メニューから開けます。

## 設定

**価格**：費用は Anthropic と Google Gemini の API 定価による概算で、サブスクリプションの実際の請求額ではありません。Codex のモデルには組み込みの価格がなく「価格なし」と表示されます。価格を追加・上書きするには、データフォルダに `pricing.json` を置きます（100 万トークンあたりの米ドル）：

```json
{
  "gpt-6.1-sol": { "input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125 }
}
```

**プロジェクト単位の hooks**：1 つのプロジェクトだけで試す場合：

```sh
python3 scripts/configure.py connect --project /path/to/project
```

`configure.py` のその他のオプション：

- `--provider claude` または `--provider codex`：片方だけ接続する。
- `--app PATH`：別の場所にあるアプリを指定する。
- `disconnect`：接続を解除する。

変更の前には必ずファイルをバックアップし、ほかの hooks とステータスラインはそのまま残します。既存のコマンド型ステータスラインはラップされ、その出力も引き続き表示されます。

**CLI の場所**：Tidemark は `codex`、`claude`、`agy` を一般的なインストール先と `PATH` から探します。メニューバーアプリはシェルの `PATH` を引き継がないため、CLI が特殊な場所にある場合は次のように指定し、アプリを再起動してください：

```sh
launchctl setenv TIDEMARK_CODEX /path/to/codex    # also TIDEMARK_CLAUDE, TIDEMARK_AGY
```

`CLAUDE_CONFIG_DIR`、`CODEX_HOME`、`GEMINI_HOME` を変更している場合はその場所を使います。

## アンインストール

```sh
./scripts/uninstall.sh          # hooks とアプリを削除
./scripts/uninstall.sh --purge  # Tidemark のデータと設定も削除
```

## 制限事項

- macOS 専用です。
- プラン上限は各クライアント自身のツールから取得します。クライアントの出力形式が変わると、Tidemark が対応するまで取得できなくなることがあります。その間は最後に取得できた値とエラーを表示します。
- Antigravity には hooks がないため、会話はトークンと上限には反映されますが、セッション一覧には表示されません。
- 費用は比較用の概算で、請求額ではありません。

## 開発

```
Sources/Tidemark/   Swift app: panel, hooks entry point, token scanner, quota readers, translations
Resources/          Info.plist and the Claude /usage helper bundled into the app
scripts/            build, install, uninstall, hook configuration, icon, tests
Tests/              test programs run by scripts/test.sh
docs/               screenshots and translated READMEs
```

```sh
./scripts/build-app.sh                       # build/Tidemark.app を生成（アドホック署名）
./scripts/test.sh                            # すべてのテストを実行
open -n build/Tidemark.app --args --demo     # デモデータ（Mac のデータは読み取りません）
build/Tidemark.app/Contents/MacOS/Tidemark --usage-report week   # ターミナルにトークン集計を表示
build/Tidemark.app/Contents/MacOS/Tidemark --render out.png dark today ja   # パネルのスクリーンショット
```

主なファイル：`Panel.swift`（UI）、`Dashboard.swift`（状態・通知・サウンド）、`TokenUsage.swift`（会話記録の読み取りと価格計算）、`Events.swift`（セッションイベントと上限）、`Hook.swift`（UI のない hook の入口）、`CodexQuota.swift`、`ClaudeQuota.swift`、`AntigravityQuota.swift`、`Localization.swift`。

## コントリビュート

Issue と Pull Request を歓迎します。Pull Request の前に `./scripts/test.sh` を実行してください。

UI の文字列は英語の原文をキーとして `L("…")` で呼び出します。新しい文字列を追加したら、`Localization.swift` にほかの 9 言語の翻訳を加えてください。`Tests/strings_test.py` が漏れを確認します。

## ライセンス

[MIT](../../LICENSE)

Tidemark は独立したプロジェクトであり、Anthropic、OpenAI、Google とは関係がなく、承認も受けていません。Claude、Codex、Antigravity、Gemini は各所有者の商標です。
