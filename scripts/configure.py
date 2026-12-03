#!/usr/bin/env python3
"""Connect or disconnect Tidemark hooks for Claude Code and Codex, keeping other handlers intact."""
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
        raise ValueError(f"{path}: the top level must be a JSON object")
    return data


def write_object(path, data, before):
    path.parent.mkdir(parents=True, exist_ok=True)
    mode = stat.S_IMODE(path.stat().st_mode) if path.exists() else 0o600
    if path.exists():
        with tempfile.NamedTemporaryFile(prefix=path.name + ".tidemark-backup-",
                                         dir=path.parent, delete=False) as backup:
            backup.write(before)
        print(f"Backed up {backup.name}")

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
                raise ValueError(f"{path} changed while it was being updated; try again")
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
        raise ValueError(f"{path}: hooks must be an object")
    command = f"{shlex.quote(str(binary))} --hook {provider}"
    for event in EVENTS[provider]:
        groups = hooks.get(event, [])
        if not isinstance(groups, list):
            raise ValueError(f"{path}: hooks.{event} must be an array")
        remaining = []
        for group in groups:
            if not isinstance(group, dict) or not isinstance(group.get("hooks"), list):
                raise ValueError(f"{path}: hooks.{event} has an unexpected shape")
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
            raise ValueError(f"{path}: statusLine has an unexpected shape")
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


def default_app():
    """The installed app, else the one scripts/build-app.sh produced."""
    candidates = [Path("/Applications/Tidemark.app"), Path.home() / "Applications/Tidemark.app",
                  Path(__file__).resolve().parents[1] / "build/Tidemark.app"]
    return next((path for path in candidates if path.exists()), candidates[0])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("connect", "disconnect"))
    parser.add_argument("--app", type=Path, help="path to Tidemark.app (default: the installed copy)")
    parser.add_argument("--provider", choices=tuple(EVENTS), action="append",
                        help="only this client; repeat for both (default: both)")
    parser.add_argument("--project", type=Path,
                        help="write project-level hooks for this folder instead of user-level ones")
    args = parser.parse_args()
    install = args.action == "connect"
    app = args.app or default_app()
    binary = app.absolute() / "Contents/MacOS/Tidemark"
    if install and (app.name != "Tidemark.app" or not os.access(binary, os.X_OK)):
        parser.error(f"{binary} not found. Build or install Tidemark.app first, or pass --app.")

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
            print(f"Updated {path}")
        else:
            print(f"Already up to date: {path}")
    if install and "codex" in providers:
        print("Restart Codex, then review and trust the Tidemark handlers in /hooks.")
    if install and "claude" in providers:
        print("Restart Claude Code; sessions appear in the panel after the next message.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError) as error:
        raise SystemExit(str(error))
