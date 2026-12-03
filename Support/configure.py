#!/usr/bin/env python3
"""Connect or disconnect Tidemark hooks while preserving other handlers."""
import argparse
import json
import os
from pathlib import Path
import shlex
import stat
import tempfile

EVENTS = {
    "codex": ("SessionStart", "UserPromptSubmit", "PermissionRequest",
              "PostToolUse", "Stop", "Interrupt", "SessionEnd"),
    "claude": ("SessionStart", "UserPromptSubmit", "PermissionRequest",
               "PostToolUse", "Stop", "StopFailure", "SessionEnd"),
}


def read_object(path):
    if not path.exists():
        return {}
    data = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(data, dict):
        raise ValueError(f"{path} 顶层必须是 JSON 对象")
    return data


def write_object(path, data, before):
    path.parent.mkdir(parents=True, exist_ok=True)
    mode = stat.S_IMODE(path.stat().st_mode) if path.exists() else 0o600
    if path.exists():
        with tempfile.NamedTemporaryFile(prefix=path.name + ".tidemark-backup-",
                                         dir=path.parent, delete=False) as backup:
            backup.write(before)
        print(f"备份 {backup.name}")

    with tempfile.NamedTemporaryFile(prefix="." + path.name, dir=path.parent,
                                     mode="w", encoding="utf-8", delete=False) as draft:
        draft_path = Path(draft.name)
        try:
            os.fchmod(draft.fileno(), mode)
            json.dump(data, draft, indent=2, ensure_ascii=False)
            draft.write("\n")
            draft.flush()
            os.fsync(draft.fileno())
            current = path.read_bytes() if path.exists() else None
            if current != before:
                raise ValueError(f"{path} 在读取后发生了变化，请重试")
            os.replace(draft_path, path)
        finally:
            draft_path.unlink(missing_ok=True)


def owned_command(command, flag):
    if not isinstance(command, str):
        return False
    try:
        words = shlex.split(command)
    except ValueError:
        return False
    return (
        len(words) >= 2
        and words[0].endswith("/Tidemark.app/Contents/MacOS/Tidemark")
        and words[1] == flag
    )


def prepare(path, provider, binary, install, include_status):
    before = path.read_bytes() if path.exists() else None
    data = read_object(path)
    original = json.loads(json.dumps(data))
    hooks = data.get("hooks", {})
    if not isinstance(hooks, dict):
        raise ValueError(f"{path} 的 hooks 必须是对象")
    command = f"{shlex.quote(str(binary))} --hook {provider}"
    for event in EVENTS[provider]:
        groups = hooks.get(event, [])
        if not isinstance(groups, list):
            raise ValueError(f"{path} 的 hooks.{event} 必须是数组")
        remaining = []
        for group in groups:
            if not isinstance(group, dict) or not isinstance(group.get("hooks"), list):
                raise ValueError(f"{path} 的 hooks.{event} 包含未知结构")
            handlers = group["hooks"]
            kept = [handler for handler in handlers if not (
                isinstance(handler, dict) and owned_command(handler.get("command"), "--hook")
            )]
            if len(kept) == len(handlers):
                remaining.append(group)
            elif kept:
                remaining.append({**group, "hooks": kept})
        if install:
            remaining.append({"hooks": [{"type": "command", "command": command, "timeout": 5}]})
        if remaining:
            hooks[event] = remaining
        else:
            hooks.pop(event, None)
    if hooks:
        data["hooks"] = hooks
    elif not install and any(event in original.get("hooks", {}) for event in EVENTS[provider]):
        data.pop("hooks", None)

    if provider == "claude" and include_status:
        previous = data.get("statusLine")
        if previous is not None and (
            not isinstance(previous, dict) or previous.get("type") != "command"
            or not isinstance(previous.get("command"), str)
        ):
            raise ValueError(f"{path} 的 statusLine 有未知结构")
        if previous and owned_command(previous["command"], "--claude-status"):
            wrapped = shlex.split(previous["command"])
            previous = {**previous, "command": wrapped[2]} if len(wrapped) == 3 else None
        if install:
            status_command = f"{shlex.quote(str(binary))} --claude-status"
            status_line = dict(previous or {"type": "command"})
            if previous:
                status_command += " " + shlex.quote(previous["command"])
            data["statusLine"] = {**status_line, "command": status_command}
        elif previous:
            data["statusLine"] = previous
        else:
            data.pop("statusLine", None)

    return path, data, before, data != original


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("action", choices=("connect", "disconnect"))
    parser.add_argument("--app", type=Path)
    parser.add_argument("--provider", choices=tuple(EVENTS), action="append")
    parser.add_argument("--project", type=Path, help="只为指定目录配置 hooks，默认使用用户级配置")
    args = parser.parse_args()
    install = args.action == "connect"
    package = Path(__file__).resolve().parents[1]
    app = args.app or package.parent / "Tidemark.app"
    binary = app.absolute() / "Contents/MacOS/Tidemark"
    if install and (app.name != "Tidemark.app" or not os.access(binary, os.X_OK)):
        parser.error(f"找不到可执行文件 {binary}。请先编译 Tidemark.app 或指定 --app。")

    if args.project:
        project = args.project.resolve(strict=True)
        targets = {
            "codex": project / ".codex/hooks.json",
            "claude": project / ".claude/settings.local.json",
        }
    else:
        targets = {
            "codex": Path(os.environ.get("CODEX_HOME", Path.home() / ".codex")) / "hooks.json",
            "claude": Path(os.environ.get("CLAUDE_CONFIG_DIR", Path.home() / ".claude")) / "settings.json",
        }
    providers = list(dict.fromkeys(args.provider or EVENTS))
    plans = [
        prepare(targets[provider].resolve(), provider, binary, install, args.project is None)
        for provider in providers
    ]
    for path, data, before, changed in plans:
        if changed:
            write_object(path, data, before)
            print(f"已更新 {path}")
        else:
            print(f"无需更新 {path}")
    if install and "codex" in providers:
        print("重新打开 Codex，在 /hooks 查看并信任 Tidemark handlers。")
    if install and "claude" in providers:
        print("重新打开 Claude Code，完成一轮请求后检查会话。")
        if args.project is None:
            print("Claude Code 返回状态栏额度后，面板会显示最新读数。")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError) as error:
        raise SystemExit(str(error))
