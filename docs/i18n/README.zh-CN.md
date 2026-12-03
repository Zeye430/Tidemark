# Tidemark

[English](../../README.md) · **简体中文** · [繁體中文](README.zh-TW.md) · [日本語](README.ja.md) · [한국어](README.ko.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Português](README.pt.md) · [Русский](README.ru.md)

> 本文由英文 [README](../../README.md) 翻译而来。如有出入，以英文版为准。

Tidemark 是一个 macOS 菜单栏应用，用来查看 AI 编程助手的用量：用了多少 token、按 API 价格大约值多少钱、订阅额度还剩多少，以及哪些会话正在运行、在等你审批或已经回复完。支持 **Claude Code**、**Codex** 和 **Antigravity**，所有数据都从你 Mac 上已有的文件和工具中读取。

名字取自「潮痕」，也就是水位线。

<p align="center">
  <img src="../screenshots/zh-Hans-light.png" width="360" alt="Tidemark 浅色外观，今日视图">
  &nbsp;
  <img src="../screenshots/zh-Hans-dark.png" width="360" alt="Tidemark 深色外观，7 天视图">
</p>

## 功能

- **Token 用量**：可以看今日、最近 7 天或最近 30 天，拆成输入、输出、缓存写入和缓存读取，并按 API 列表价估算费用。「今日」显示三家当天各占多少，「7 天」和「30 天」显示按工具分色的每日柱状图。
- **订阅额度**：Claude Code、Codex 和 Antigravity 的 5 小时与每周额度，显示剩余百分比和重置倒计时。剩余不到 20% 时变成橙色。
- **会话**：Claude Code 和 Codex 的并行会话。等你审批或运行失败的排在最前，并显示每个会话今天用了多少 token。点 Codex 会话会直接打开它；点 Claude Code 会话会复制对应的 `claude --resume` 命令。
- **提示音和通知**：回复完成时播放提示音，有玻璃、叮、啵、号角、潜艇五种可选，也可以关闭。还可以选择发送系统通知。
- **浅色和深色**外观，可以跟随系统，也可以固定一种。
- **十种界面语言**：English、简体中文、繁體中文、日本語、한국어、Español、Français、Deutsch、Português、Русский。
- **只在本机运行**：Tidemark 没有服务器，也不会把任何数据发出去。

## 环境要求

- macOS 14 Sonoma 或更新版本，Apple 芯片和 Intel 芯片都可以
- Xcode 命令行工具，Swift 5.10 或更新版本（运行 `xcode-select --install` 安装）。不需要完整的 Xcode。
- 至少装了 Claude Code、Codex、Antigravity 中的一个

## 安装

```sh
git clone https://github.com/YOUR_GITHUB_USERNAME/tidemark.git
cd tidemark
./scripts/install.sh
```

这个脚本会从源码编译应用，装到 `/Applications`（如果没有写入权限就装到 `~/Applications`），接入 Claude Code 和 Codex 的 hooks，然后打开 Tidemark。装好后在菜单栏找水波图标。

可选参数：

| 参数 | 作用 |
| --- | --- |
| `--dest 目录` | 装到 `/Applications` 以外的位置 |
| `--no-hooks` | 不修改 Claude Code 和 Codex 的设置。token 统计和 Antigravity 照常可用，但没有会话列表，也收不到 Claude 状态栏推送的额度。 |

以后更新时，先 `git pull`，再运行一次 `./scripts/install.sh`。

### 装好之后

1. **重启 Claude Code 和 Codex**，让它们加载 hooks。Codex 会提示你在 `/hooks` 里查看并信任 Tidemark 的命令。
2. **开启通知**（可选）：点面板右上角的铃铛，在 macOS 弹出的提示里允许。
3. **选择语言、外观和提示音**：都在齿轮菜单里。

Tidemark 第一次启动时会把自己加入登录项，开机自动运行。不需要的话可以在齿轮菜单里关掉。

## 读取哪些数据

| | Token | 订阅额度 | 会话 |
| --- | --- | --- | --- |
| **Claude Code** | `~/.claude/projects/**/*.jsonl` | 状态栏推送的 `rate_limits`，读不到时运行 `claude` 的 `/usage` 补读 | hooks |
| **Codex** | `~/.codex/sessions/**/*.jsonl` | `codex app-server` 的 `account/rateLimits/read` | hooks |
| **Antigravity** | `~/.gemini/antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl` | `agy usage --json` | — |

- Antigravity 的桌面应用、IDE 和 VS Code 插件共用同一个 `agy` 后台，三种用法都能统计到。每个对话按它打开时所在的文件夹归到对应项目，这个信息来自 Antigravity 的 `conversation_summaries.db`。`~/.gemini/tmp` 下旧版 Gemini CLI 的对话也会计入。
- 每 30 秒增量读取一次会话记录，汇总结果存在 `usage-index.json` 里。第一次扫描之后只读新增的内容。数据保留最近 62 天。
- 同一条回复在记录里出现多次时只算一次。
- hooks 只记录会话 ID、项目目录、事件名、状态和时间，不会记录你的提问或模型的回复。
- 读取额度不会消耗额度：`agy usage` 和 `/usage` 都只是查询。

Tidemark 自己的数据都在 `~/Library/Application Support/Tidemark`，可以从齿轮菜单直接打开。

## 配置

**价格**：费用按 Anthropic 和 Google Gemini 的 API 列表价估算，和订阅的实际扣费不是一回事。Codex 的模型没有内置价格，显示为「未计价」。如果想补充或覆盖价格，在数据目录里放一个 `pricing.json`，单位是每百万 token 多少美元：

```json
{
  "gpt-6.1-sol": { "input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125 }
}
```

**只在一个项目里试用**：

```sh
python3 scripts/configure.py connect --project /path/to/project
```

`configure.py` 的其他参数：

- `--provider claude` 或 `--provider codex`：只接入其中一家。
- `--app 路径`：应用装在其他位置时用来指定。
- `disconnect`：撤销接入。

每次改动前都会先备份原文件，保留你已有的其他 hooks 和状态栏。如果你原来的状态栏是一条命令，Tidemark 会把它包起来，原来的输出照常显示。

**命令行工具的位置**：Tidemark 会在常见的安装位置和 `PATH` 里找 `codex`、`claude` 和 `agy`。菜单栏应用拿不到你在终端里设置的 `PATH`，所以如果某个工具装在不常见的位置，用下面的命令告诉 Tidemark，然后重新打开应用：

```sh
launchctl setenv TIDEMARK_CODEX /path/to/codex    # also TIDEMARK_CLAUDE, TIDEMARK_AGY
```

如果你移动过 `CLAUDE_CONFIG_DIR`、`CODEX_HOME` 或 `GEMINI_HOME`，Tidemark 会使用你设置的位置。

## 卸载

```sh
./scripts/uninstall.sh          # 移除 hooks 和应用
./scripts/uninstall.sh --purge  # 同时删除 Tidemark 的数据和设置
```

## 已知限制

- 只支持 macOS。
- 订阅额度是通过各家客户端自己的工具读取的。客户端改了输出格式时，读取可能会失效，直到 Tidemark 更新适配。失效期间面板会保留最后一次有效读数，并显示错误原因。
- Antigravity 没有 hooks，所以它的对话会计入 token 和额度，但不会出现在会话列表里。
- 费用只是方便比较的估算，不是账单。

## 开发

```
Sources/Tidemark/   Swift app: panel, hooks entry point, token scanner, quota readers, translations
Resources/          Info.plist and the Claude /usage helper bundled into the app
scripts/            build, install, uninstall, hook configuration, icon, tests
Tests/              test programs run by scripts/test.sh
docs/               screenshots and translated READMEs
```

```sh
./scripts/build-app.sh                       # 生成 build/Tidemark.app，本机临时签名
./scripts/test.sh                            # 运行全部测试
open -n build/Tidemark.app --args --demo     # 演示数据，不读取本机任何内容
build/Tidemark.app/Contents/MacOS/Tidemark --usage-report week   # 在终端输出 token 汇总
build/Tidemark.app/Contents/MacOS/Tidemark --render out.png dark today zh-Hans   # 生成面板截图
```

主要文件：

- `Panel.swift`：界面
- `Dashboard.swift`：状态、通知和提示音
- `TokenUsage.swift`：读取会话记录并计价
- `Events.swift`：会话事件和额度模型
- `Hook.swift`：无界面的 hook 入口
- `CodexQuota.swift`、`ClaudeQuota.swift`、`AntigravityQuota.swift`：读取三家的订阅额度
- `Localization.swift`：十种语言的界面文字

## 参与贡献

欢迎提 issue 和 pull request。提交前请运行 `./scripts/test.sh`。

界面文字统一通过 `L("…")` 调用，用英文原文作为键。新增文字时，要在 `Localization.swift` 里补上其余九种语言的翻译，`Tests/strings_test.py` 会检查有没有遗漏。

## 许可证

[MIT](../../LICENSE)

Tidemark 是独立项目，与 Anthropic、OpenAI、Google 没有关联，也未获得它们的认可。Claude、Codex、Antigravity 和 Gemini 是各自所有者的商标。
