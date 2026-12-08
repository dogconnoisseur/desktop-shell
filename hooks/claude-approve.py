#!/usr/bin/env python3
"""Claude Code PermissionRequest hook: answer permission prompts from the island.

If you're looking at Claude's terminal, this steps aside at once and the normal prompt
shows. Otherwise the island shows the request with Allow / Deny / Terminal buttons and
this waits for your answer. It gives up (and the normal prompt shows) if you switch to
the terminal, choose Terminal, or don't answer within two minutes.

Answers come back through a file named with a random id, so a stale or stray file can't
approve anything.
"""
import json, os, secrets, signal, subprocess, sys, time

SHELL_DIR = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))   # this repository, wherever it is
CACHE = os.path.join(os.path.expanduser("~"), ".cache/islet")
WAIT = 120  # seconds


def ancestors(limit=12):
    pids, pid = [], os.getppid()
    while pid > 1 and len(pids) < limit:
        pids.append(pid)
        try:
            with open(f"/proc/{pid}/stat") as f:
                pid = int(f.read().rsplit(")", 1)[1].split()[1])
        except Exception:
            break
    return pids


PIDS = ancestors()
ZELLIJ = os.environ.get("ZELLIJ_SESSION_NAME", "")


def terminal_focused():
    """Is the focused window the terminal Claude runs in?"""
    if os.environ.get("ISLET_FORCE_APPROVAL"):   # for testing from inside that terminal
        return False
    try:
        win = json.loads(subprocess.run(["hyprctl", "activewindow", "-j"], capture_output=True,
                                        text=True, timeout=2).stdout or "{}")
    except Exception:
        return True    # can't tell: don't get in the way
    return win.get("pid") in PIDS or (ZELLIJ and str(win.get("title", "")).startswith(ZELLIJ + " "))


def ipc(*args):
    try:
        return subprocess.run(["qs", "ipc", "-p", SHELL_DIR, "call", "claude", *args],
                              capture_output=True, timeout=3).returncode == 0
    except Exception:
        return False


def short(text, n):
    text = str(text).strip()
    return text if len(text) <= n else text[: n - 1] + "…"


def summary(tool, inp):
    """(title, body) for the island: what Claude wants to do."""
    inp = inp if isinstance(inp, dict) else {}
    path = inp.get("file_path") or inp.get("notebook_path") or ""
    if tool == "Bash":
        return "Run a command", short(inp.get("command", ""), 300)
    if tool in ("Edit", "MultiEdit", "NotebookEdit"):
        return "Edit a file", path
    if tool == "Write":
        return "Write a file", path
    if tool == "WebFetch":
        return "Open a web page", short(inp.get("url", ""), 200)
    if tool.startswith("mcp__"):
        return "Use " + tool.split("__")[1].replace("-", " "), short(json.dumps(inp), 200)
    return "Use " + tool, short(json.dumps(inp), 200) if inp else ""


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        return
    if data.get("hook_event_name") != "PermissionRequest" or terminal_focused():
        return

    rid = secrets.token_hex(8)
    answer_file = os.path.join(CACHE, f"claude-approval-{rid}")
    title, body = summary(data.get("tool_name", ""), data.get("tool_input"))
    request = {"id": rid, "title": title, "body": body,
               "project": os.path.basename(os.path.normpath(data.get("cwd", "") or ""))}
    if not ipc("approval", json.dumps(request)):
        return    # island not running: normal prompt

    def give_up(*_):
        ipc("approvalDone", rid)
        sys.exit(0)
    signal.signal(signal.SIGTERM, give_up)
    signal.signal(signal.SIGINT, give_up)

    decision, deadline, checked = None, time.time() + WAIT, 0
    while time.time() < deadline:
        if os.path.exists(answer_file):
            with open(answer_file) as f:
                decision = f.read().strip()
            os.remove(answer_file)
            break
        if time.time() - checked > 0.75:          # you went back to the terminal
            checked = time.time()
            if terminal_focused():
                break
        time.sleep(0.2)
    ipc("approvalDone", rid)

    if decision == "allow":
        print(json.dumps({"hookSpecificOutput": {"hookEventName": "PermissionRequest",
                                                 "decision": {"behavior": "allow"}}}))
    elif decision == "deny":
        print(json.dumps({"hookSpecificOutput": {"hookEventName": "PermissionRequest",
                                                 "decision": {"behavior": "deny",
                                                              "message": "Denied from the desktop island."}}}))
    # "terminal", timeout, or you switched back: no answer, so Claude Code asks in the terminal


if __name__ == "__main__":
    main()
