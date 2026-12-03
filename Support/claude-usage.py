"""Read the official Claude Code /usage screen through a local pseudo-terminal."""
import datetime as dt
import errno
import fcntl
import json
import os
from pathlib import Path
import pty
import re
import select
import shutil
import signal
import struct
import subprocess
import sys
import termios
import time
from zoneinfo import ZoneInfo, available_timezones

OSC = re.compile(r"\x1b\][^\a]*(?:\a|\x1b\\)")
CSI = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]")
HEADERS = {
    "currentsession": "five_hour",
    "currentweek(allmodels)": "seven_day",
}
OTHER_SECTION = re.compile(r"^(?:currentweek|extrausage|usagecredits|what'scontributing)")
RESET = re.compile(
    r"^resets(?:([a-z]{3})(\d{1,2})at)?(\d{1,2})(?::(\d{2}))?([ap]m)(?:\(([^)]+)\))?$"
)


def reset_timestamp(line, now):
    match = RESET.fullmatch(line)
    if not match:
        return None
    month, day, hour, minute, period, zone = match.groups()
    # The line has already been lowercased, so recover IANA zone casing.
    if zone:
        zone_name = next((name for name in available_timezones() if name.lower() == zone), None)
        if not zone_name:
            return None
        now = now.astimezone(ZoneInfo(zone_name))
    hour = int(hour)
    if not 1 <= hour <= 12 or int(minute or 0) >= 60:
        return None
    hour = hour % 12 + (12 if period == "pm" else 0)
    try:
        if month and day:
            month_number = dt.datetime.strptime(month, "%b").month
            year = now.year + (now.month == 12 and month_number == 1)
            date = now.replace(year=year, month=month_number, day=int(day))
        else:
            date = now
        reset = date.replace(hour=hour, minute=int(minute or 0), second=59, microsecond=0)
    except ValueError:
        return None
    # An elapsed reading stays elapsed. Only infer tomorrow for a 5-hour window near midnight.
    if not month and reset < now and now - reset > dt.timedelta(hours=19):
        reset += dt.timedelta(days=1)
    return reset.timestamp()


def parse_screen(text, now):
    text = CSI.sub("", OSC.sub("", text))
    active = None
    percent = None
    limits = {}
    for line in text.splitlines():
        compact = "".join(line.lower().split())
        if compact in HEADERS:
            active = HEADERS[compact]
            percent = None
        elif OTHER_SECTION.match(compact):
            active = None
        elif active:
            used = re.search(r"([0-9]{1,3}(?:\.[0-9]+)?)%used$", compact)
            if used:
                percent = float(used[1])
                if percent == 0 and active not in limits:
                    limits[active] = {"used_percentage": 0}
            elif percent is not None and 0 <= percent <= 100 and compact.startswith("resets"):
                reset = reset_timestamp(compact, now)
                if reset is not None:
                    limits[active] = {"used_percentage": percent, "resets_at": reset}
                    active = None
    return limits


def read_cli(executable):
    env = dict(os.environ, TERM="xterm-256color", LANG="en_US.UTF-8", LC_ALL="en_US.UTF-8")
    env.pop("CLAUDECODE", None)
    master, slave = pty.openpty()
    process = None
    try:
        fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 48, 120, 0, 0))
        process = subprocess.Popen(
            [executable, "--safe-mode", "--tools", "", "--", "/usage"],
            env=env, stdin=slave, stdout=slave, stderr=slave, start_new_session=True,
        )
        os.close(slave)
        slave = None
        # The first run after login can take a while to draw the weekly section.
        deadline = time.monotonic() + 20
        response = bytearray()
        limits = {}
        while time.monotonic() < deadline and len(response) < 256_000:
            if not select.select([master], [], [], 0.2)[0]:
                continue
            try:
                chunk = os.read(master, 32_768)
            except OSError as error:
                if error.errno == errno.EIO:
                    break
                raise
            if not chunk:
                break
            response.extend(chunk)
            screen = response.decode(errors="replace")
            limits = parse_screen(screen, dt.datetime.now().astimezone())
            if len(limits) == len(HEADERS):
                break
            plain = "".join(CSI.sub("", OSC.sub("", screen)).lower().split())
            if "itrustthisfolder" in plain:
                return 3, {}
            if "failedtoloadusagedata" in plain:
                break
        return 0 if limits else 1, limits
    finally:
        os.close(master)
        if slave is not None:
            os.close(slave)
        if process is not None and process.poll() is None:
            try:
                os.killpg(process.pid, signal.SIGTERM)
                process.wait(timeout=1)
            except ProcessLookupError:
                pass
            except subprocess.TimeoutExpired:
                try:
                    os.killpg(process.pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
                process.wait()


def main():
    paths = [os.environ.get("TIDEMARK_CLAUDE"), str(Path.home() / ".local/bin/claude"),
             shutil.which("claude"), "/opt/homebrew/bin/claude", "/usr/local/bin/claude"]
    executable = next((path for path in paths if path and os.access(path, os.X_OK)), None)
    if executable is None:
        return 2
    status, limits = read_cli(executable)
    if status == 0:
        print(json.dumps({"rate_limits": limits}))
    return status


if __name__ == "__main__":
    try:
        sys.exit(main())
    except OSError:
        sys.exit(1)
