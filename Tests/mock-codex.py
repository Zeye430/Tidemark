#!/usr/bin/env python3
import json
import sys
import time

assert sys.argv[1:] == ["app-server", "--listen", "stdio://"]
init = json.loads(sys.stdin.readline())
assert init["method"] == "initialize"
print(json.dumps({"id": init["id"], "result": {"userAgent": "fixture"}}), flush=True)
assert json.loads(sys.stdin.readline())["method"] == "initialized"
query = json.loads(sys.stdin.readline())
assert query["method"] == "account/rateLimits/read"
result = {"rateLimitsByLimitId": {"codex": {
    "primary": {"usedPercent": 25.5, "windowDurationMins": 300, "resetsAt": int(time.time()) + 60},
    "secondary": {"usedPercent": 40, "windowDurationMins": 10080, "resetsAt": int(time.time()) + 180},
}}}
print(json.dumps({"method": "noise", "params": {}}), flush=True)
print(json.dumps({"id": query["id"], "result": result}), flush=True)
