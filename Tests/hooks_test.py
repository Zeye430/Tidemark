#!/usr/bin/env python3
"""Hook and configuration test against a built app, in an isolated home.

Usage: python3 Tests/hooks_test.py path/to/Tidemark.app
"""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile

project = Path(__file__).resolve().parents[1]
app = Path(sys.argv[1]).resolve()
binary = app / "Contents/MacOS/Tidemark"
config = project / "scripts/configure.py"
mock = project / "Tests/mock-codex.py"
ids = ["129dd307-9cde-4869-bd0d-2eb860d20105", "73b46201-b47f-4a6e-b85b-bf4f6728de5b"]

with tempfile.TemporaryDirectory() as staging:
    case = Path(staging)
    env = dict(os.environ, TIDEMARK_DATA_DIR=str(case / "data"),
               CODEX_HOME=str(case / "codex"), CLAUDE_CONFIG_DIR=str(case / "claude"))
    codex = case / "codex/hooks.json"
    claude = case / "claude/settings.json"
    codex.parent.mkdir()
    claude.parent.mkdir()
    original_codex = {
        "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "echo untouched"}]}]}
    }
    original_claude = {
        "statusLine": {"type": "command", "command": "printf 'old line'", "padding": 1},
        "permissions": {"allow": ["Bash(git status)"]},
    }
    codex.write_text(json.dumps(original_codex))
    claude.write_text(json.dumps(original_claude))

    def configure(action):
        subprocess.run(["python3", config, action, "--app", app], env=env, check=True, capture_output=True)
        return codex.read_bytes(), claude.read_bytes()

    connected = configure("connect")
    assert configure("connect") == connected
    assert json.loads(connected[0])["hooks"]["Stop"][0] == original_codex["hooks"]["Stop"][0]
    assert json.loads(connected[1])["permissions"] == original_claude["permissions"]
    command = json.loads(connected[1])["statusLine"]["command"]
    quota = {"session_id": ids[0], "rate_limits": {
        "five_hour": {"used_percentage": 81},
        "seven_day": {"used_percentage": 62},
    }, "messages": "private fixture text"}
    out = subprocess.check_output(["/bin/sh", "-c", command],
                                  input=json.dumps(quota).encode(), env=env)
    assert out == b"old line"
    quota_paths = list((case / "data/quota").glob("*.json"))
    assert len(quota_paths) == 1
    q = json.loads(quota_paths[0].read_text())
    assert q["fiveHour"]["used"] == 81 and q["week"]["used"] == 62
    assert "private fixture text" not in quota_paths[0].read_text()
    snapshot = quota_paths[0].read_bytes()
    subprocess.check_output(["/bin/sh", "-c", command], input=json.dumps(quota).encode(), env=env)
    assert quota_paths[0].read_bytes() == snapshot

    hooks = [("codex", ids[0], "Stop", [], "ready"),
             ("claude", ids[1], "Stop", [{"status": "running"}], "background"),
             ("claude", ids[1], "Stop", [], "ready"),
             ("codex", ids[0], "Interrupt", [], "interrupted")]
    for provider, session, event, tasks, phase in hooks:
        payload = dict(session_id=session, cwd="/tmp/a", hook_event_name=event,
                       background_tasks=tasks, last_assistant_message="private fixture text")
        subprocess.run([binary, "--hook", provider], check=True, env=env,
                       input=json.dumps(payload).encode(), capture_output=True)
    files = list((case / "data/events").glob("*.json"))
    assert len(files) == len(hooks)
    expected = [(p, identifier, event, phase) for p, identifier, event, _, phase in hooks]
    actual = []
    for path in files:
        assert "private fixture text" not in path.read_text()
        entry = json.loads(path.read_text())
        actual.append(tuple(entry[key] for key in ("provider", "id", "event", "phase")))
    assert sorted(actual) == sorted(expected)

    disconnected = configure("disconnect")
    assert [json.loads(config) for config in disconnected] == [original_codex, original_claude]

    response = subprocess.check_output([binary, "--probe-codex"],
                                       env=dict(env, TIDEMARK_CODEX=str(mock)))
    q = json.loads(response)
    assert q["fiveHour"]["used"] == 25.5 and q["week"]["used"] == 40

print("PASS: isolated connection, idempotency, restoration, status forwarding, event privacy, and Codex JSON-RPC")
