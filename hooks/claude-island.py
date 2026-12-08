#!/usr/bin/env python3
"""Claude Code hook: forward what Claude is doing to the island.

Registered for several hook events in ~/.claude/settings.json. Reads the hook's JSON
from stdin, keeps only a short summary (never file contents or full commands), hands it
to the shell with `qs ipc`, and exits at once so Claude Code never waits on it.
"""
import json, os, subprocess, sys

SHELL_DIR = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))   # this repository, wherever it is


def short(text, n=48):
    text = " ".join(str(text).split())
    return text if len(text) <= n else text[: n - 1] + "…"


def describe(tool, inp):
    """One short line for what a tool call is doing."""
    inp = inp if isinstance(inp, dict) else {}
    base = os.path.basename(str(inp.get("file_path") or inp.get("notebook_path") or inp.get("path") or ""))
    if tool in ("Edit", "MultiEdit", "NotebookEdit"):
        return f"Editing {base}" if base else "Editing"
    if tool == "Write":
        return f"Writing {base}" if base else "Writing"
    if tool == "Read":
        return f"Reading {base}" if base else "Reading"
    if tool == "Bash":
        return short(inp.get("description") or inp.get("command") or "Running a command")
    if tool in ("Grep", "Glob"):
        return "Searching"
    if tool in ("WebFetch", "WebSearch"):
        return "Browsing the web"
    if tool in ("Agent", "Task"):
        return "Delegating to an agent"
    if tool == "Skill":
        return f"Using {inp.get('skill', 'a skill')}"
    if tool == "AskUserQuestion":
        return "Has a question for you"
    if tool.startswith("mcp__"):
        return f"Using {tool.split('__')[1].replace('-', ' ')}"
    return short(tool)


def ancestors(limit=12):
    """Process ids from this hook up through Claude Code to the terminal that runs it."""
    pids, pid = [], os.getppid()
    while pid > 1 and len(pids) < limit:
        pids.append(pid)
        try:
            with open(f"/proc/{pid}/stat") as f:
                pid = int(f.read().rsplit(")", 1)[1].split()[1])
        except Exception:
            break
    return pids


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        return
    event = data.get("hook_event_name", "")
    tool = data.get("tool_name", "")
    out = {
        "event": event,
        "session": data.get("session_id", ""),
        "project": os.path.basename(os.path.normpath(data.get("cwd", "") or "")),
        "pids": ancestors(),
        # zellij/tmux servers detach from the terminal, so the window is found by title instead
        "zellij": os.environ.get("ZELLIJ_SESSION_NAME", ""),
    }
    if tool:
        out["tool"] = tool
        out["detail"] = describe(tool, data.get("tool_input"))
    if event == "Notification":
        out["message"] = short(data.get("message", ""), 80)
        out["kind"] = data.get("notification_type", "")
    subprocess.Popen(
        ["qs", "ipc", "-p", SHELL_DIR, "call", "claude", "event", json.dumps(out)],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


if __name__ == "__main__":
    main()
