#!/usr/bin/env python3
"""PreToolUse hook (Edit|Write|MultiEdit): reminds the agent to run contracts-impact
before changing an HTTP endpoint, pub/sub publisher/handler or service client in a
macal repo. Non-blocking, fires once per (session, file). Logs every firing to
~/.claude/metrics/contracts-hook.jsonl so its usefulness can be measured."""
import json, os, re, sys, time

MACAL = os.path.expanduser("~/macal/")
LOG = os.path.expanduser("~/.claude/metrics/contracts-hook.jsonl")
STATE_DIR = "/tmp/claude-contracts-hook"

PATH_RE = re.compile(r"/endpoints/|/api/v\d+/|/api_v\d+/|pubsub|_client|/services/events/|/events/")
CONTENT_RE = re.compile(r"@router\.(get|post|put|patch|delete)|APIRouter\(|\.publish\(|topic\s*=|\.proxy\(")
ROUTE_RE = re.compile(r"@router\.(get|post|put|patch|delete)\(\s*[\"']([^\"']*)")
TOPIC_RE = re.compile(r"topic\s*=\s*[\"']([\w.\-]+)")


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        return
    ti = data.get("tool_input") or {}
    path = ti.get("file_path") or ""
    if not path.startswith(MACAL) or not path.endswith(".py"):
        return
    rel = path[len(MACAL):]
    if "/tests/" in rel or os.path.basename(rel).startswith("test_"):
        return
    text = " ".join(str(ti.get(k, "")) for k in ("old_string", "new_string", "content"))
    for e in ti.get("edits") or []:
        text += " " + str(e.get("old_string", "")) + " " + str(e.get("new_string", ""))
    if not (PATH_RE.search(rel) or CONTENT_RE.search(text)):
        return

    sid = data.get("session_id", "nosession")
    os.makedirs(STATE_DIR, exist_ok=True)
    state = os.path.join(STATE_DIR, sid)
    seen = set(open(state).read().split("\n")) if os.path.exists(state) else set()
    if path in seen:
        return
    with open(state, "a") as fh:
        fh.write(path + "\n")

    try:
        file_text = open(path, errors="ignore").read() if os.path.exists(path) else ""
    except Exception:
        file_text = ""
    scope = text + "\n" + file_text
    routes = list(dict.fromkeys(f"{m.upper()} {p}" for m, p in ROUTE_RE.findall(text)))[:3] \
        or list(dict.fromkeys(f"{m.upper()} {p}" for m, p in ROUTE_RE.findall(file_text)))[:3]
    topics = list(dict.fromkeys(TOPIC_RE.findall(scope)))[:3]
    repo = rel.split("/")[0]

    hints = [f'contracts-impact endpoint "{r}"' for r in routes] + [f"contracts-impact topic {t}" for t in topics]
    msg = (
        f"[contracts-impact] You are editing {rel}, which looks like an HTTP endpoint, pub/sub "
        f"publisher/handler or service client. If this edit changes a route, method, request/response "
        f"shape or topic payload, first check which OTHER macal services depend on it:\n"
        + ("\n".join(f"  {h}" for h in hints) if hints else '  contracts-impact endpoint "<METHOD> <full path incl. router prefix>"  |  contracts-impact topic <topic>')
        + "\n(Routes shown without router prefix: prepend it. Skip if the change is internal-only.)"
    )

    os.makedirs(os.path.dirname(LOG), exist_ok=True)
    with open(LOG, "a") as fh:
        fh.write(json.dumps({"ts": time.strftime("%Y-%m-%dT%H:%M:%S"), "session_id": sid, "repo": repo,
                             "file": rel, "routes": routes, "topics": topics}) + "\n")
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "additionalContext": msg}}))


if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass
