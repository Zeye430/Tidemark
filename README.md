# Tidemark

Tidemark 是一个 macOS 菜单栏面板，用来看 AI 编程助手的 token 用量、订阅额度和正在跑的会话。名字取自「潮痕」，也就是水位线。

- **Token 用量**：从本机会话记录统计 Claude Code、Codex 和 Antigravity（独立应用、IDE 与 VS Code 插件，以及旧版 Gemini CLI）的 token，按今日、7 天和 30 天拆成输入、输出、缓存写入和缓存读取，并按 API 列表价估算费用。选「今日」时显示三家当天的用量占比，选 7 天或 30 天时显示每天的用量柱状图。
- **订阅额度**：Claude Code、Codex 和 Antigravity 的 5 小时与每周额度，显示剩余百分比和重置倒计时。剩余不到 20% 时标成橙色。
- **会话**：Claude Code 和 Codex 的并行会话，等你审批和运行失败的排在最前，并显示每个会话今天用了多少 token。回复完成时播放提示音（玻璃、叮、啵、号角、潜艇五种可选，也可关闭），开启铃铛后还会发系统通知。

面板有浅色和深色两种外观，界面支持简体中文、繁體中文、English、日本語、한국어、Español、Français、Deutsch、Português 和 Русский。两者默认跟随系统，也可以在右上角齿轮菜单里固定，提示音也在这个菜单里选。

## 先看演示

需要 macOS 14 或更新版本。随工作区附带的应用是本机 Apple silicon 构建。按以下命令可以直接打开演示，顶部带有「演示数据」标记，开关和会话筛选可以操作。

```sh
open -n -a "$(cd .. && pwd -P)/Tidemark.app" --args --demo
```

以上命令从本目录 `Tidemark/` 运行。用完可以从齿轮菜单退出。演示模式不会读取客户端额度、配置或会话记录。

## 连接自己的会话

从本目录运行。默认接入两家，支持重复调用，也可加 `--provider codex` 或 `--provider claude` 逐个启用。Antigravity 的 token 统计直接读取会话记录，不需要接入 hooks。

```sh
python3 Support/configure.py connect
open -a "$(cd .. && pwd -P)/Tidemark.app" --args --show
```

1. 重新打开客户端会话。Codex 提示时，在 `/hooks` 查看并信任 Tidemark 的命令。
2. 在菜单栏点水波图标，再点面板右上角的铃铛开启通知，在 macOS 授权横幅和声音。
3. 同时开两个会话各跑一项短任务。面板应显示两条会话，完成一轮回复时每个会话各发一条通知。中断和关闭不会当成完成。
4. Codex 自动尝试读取订阅额度。Claude Code 的额度可由交互式终端状态栏推送，Tidemark 也会调用本机登录的 Claude Code CLI 读取 `/usage`，因此 Claude Desktop 或 VS Code 会话也能搭配显示账户额度。点订阅额度右侧的刷新按钮可以手动读取。

Claude 一栏显示「会话已接通」和两道横线时，说明 hooks 已送达，额度读数仍待客户端提供。若 CLI 无法加载 `/usage`，面板保留最近的有效读数并提示错误。会话显示「已达额度上限」时，可在 Claude Code 里运行 `/usage` 查看重置时间，额度重置后再发一条短任务。

只想试某一个项目时，使用 `python3 Support/configure.py connect --project /绝对路径` 安装项目级 hooks。该模式只接入会话事件，Claude 额度读取由用户级的 status line 配置提供。Codex 项目需启用其项目配置。

移除接入时用 `python3 Support/configure.py disconnect`，或带上安装时相同的 `--provider`、`--project`。首次连接可合并现有 JSON 设置，并为实际改动的文件创建备份。用户级 Claude 接入会包装现有命令型 status line，保留原输出。先断开接入再移动应用，或移动后重新运行 `connect --app /路径/Tidemark.app`。

## 从源码构建

需要 Swift 和 macOS Command Line Tools。没有第三方 Swift 依赖。

```sh
./Support/build-app.sh
```

生成同级目录的 `Tidemark.app`，并在本机做临时签名。可以用 `TIDEMARK_CODEX` 指定 Codex CLI 路径。默认先尝试桌面应用自带的 CLI，再找 PATH 中的 CLI。

## 设计与边界

- **会话流**。本地 hook 进程只摘录会话 ID、项目目录、事件、状态和时间。前台每两秒读取事件，按会话归并。保留最近一天的会话状态，启动前已有的事件只进列表。提示音和通知对应「本轮回复结束」，适合判断哪个窗口可以回去查看。Claude 后台仍有任务时，回复结束照样提示，列表里显示为后台运行中。
- **Token 流**。前台每 30 秒增量读取 `~/.claude/projects/**/*.jsonl` 中每条回复的 `usage`，`~/.codex/sessions` 中的 `token_usage_record`（旧版会话退回到累计的 `token_count`），以及 `~/.gemini` 下 Antigravity 的 `antigravity*/brain/*/.system_generated/logs/transcript_full.jsonl`（`-backup` 目录除外）和 Gemini CLI 的 `tmp/*/chats/session-*`。Antigravity 独立应用、IDE 和 VS Code 插件共用同一个 agy 后台，对话都写在这里。同一条回复的多行记录按消息 ID 去重；同一个 Antigravity 对话出现在多个安装目录时只算一份。Antigravity 对话的项目取自同目录 `conversation_summaries.db` 里记录的工作区，和 Claude Code、Codex 在同一文件夹的用量合并成一个项目；查不到工作区的归在「Antigravity」下。Gemini CLI 的记录只有项目哈希，归在「Gemini CLI」下。读到的位置和每个文件的汇总缓存在 `usage-index.json`，首次扫描几秒，之后只读新增内容。保留最近 62 天。费用按 Anthropic 和 Google Gemini API 的列表价估算（2026-12-03 读取），订阅实际不按此计费。Codex 模型没有内置价格，显示为未计价。可以在数据目录放一个 `pricing.json` 补充或覆盖价格，单位是每百万 token 美元，例如 `{"gpt-6.1-sol": {"input": 1.25, "output": 10, "cacheWrite5m": 0, "cacheWrite1h": 0, "cacheRead": 0.125}}`。
- **后台运行**。首次启动会把 Tidemark 加入登录项，之后可在面板里关掉。hook 把同一会话的工具调用事件写进同一个文件，并每隔几小时清理一天前的事件，所以面板没开时数据目录也不会持续增长。
- **额度流**。Codex 用本地 App Server 的 `account/rateLimits/read`，通常每五分钟或在完成后按间隔刷新。Claude 接收 status line 中的 `rate_limits`，读数缺失或过期时用本机 CLI 的 `/usage` 补读。`/usage` 只读到一个窗口时保留上次另一个窗口的读数，并在一分钟后重试。面板提供读数时间，已过重置点的旧窗口显示等待刷新。Antigravity 运行 `agy usage --json` 读取，不消耗额度，每五分钟一次。它的 Gemini 模型与 Claude/GPT 模型各有一组额度，后一组用过之后才显示。本机装有 agy（默认 `~/.gemini/bin/agy`，可用 `TIDEMARK_AGY` 指定）时才显示这一栏。账户只使用 API 计费或客户端没有提供订阅额度时，对应位置显示空值。
- **回到会话**。Codex 优先使用桌面会话深链接。Claude 提供复制 `claude --resume` 命令。
- **模块**。SwiftUI/AppKit 面板在 `Panel.swift` 和 `Tidemark.swift`。`Events.swift` 处理事件和额度模型，`TokenUsage.swift` 扫描会话记录并汇总 token，`Hook.swift` 是无界面的输入入口，`CodexQuota.swift` 处理 JSON-RPC，`AntigravityQuota.swift` 读取 agy 额度，`Dashboard.swift` 归并状态并发通知，`Localization.swift` 是十种语言的界面文字。本机数据位于 `~/Library/Application Support/Tidemark`。

参考文档：[Codex Hooks](https://learn.chatgpt.com/docs/hooks) · [Codex App Server](https://learn.chatgpt.com/docs/app-server#6-rate-limits-chatgpt) · [Claude Code status line](https://code.claude.com/docs/en/statusline#rate-limit-usage)
