#!/usr/bin/env python3
"""Antigravity hook: forward what its agent is doing to the island.

Registered in ~/.gemini/config/hooks.json (Antigravity's global hooks, read by its app, IDE
and CLI) for PreInvocation, PostInvocation, PostToolUse and Stop. Reads the hook's JSON from
stdin, keeps only a short summary (never file contents or full commands), hands it to the
shell with `qs ipc` as the same events Claude Code's hook sends, and exits at once.

It only ever reports: it answers every event with an empty JSON object (Stop: no "continue"),
so it can't change what the agent does. It isn't registered for PreToolUse, whose answers
decide whether a tool may run.

  thinking  before each model call (PreInvocation; the first of a turn starts the turn)
  working   once the model has answered and its tool calls run (PostInvocation)
  recent    each finished tool call (PostToolUse)
  done      the turn ends (Stop; cancelled or failed ones end quietly)
"""
import json, os, subprocess, sys

SHELL_DIR = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))   # this repository, wherever it is


def short(text, n=48):
    text = " ".join(str(text).split())
    return text if len(text) <= n else text[: n - 1] + "…"


def path_arg(args):
    """The base name of the first argument that looks like a file path."""
    for key, value in args.items():
        if isinstance(value, str) and any(w in key.lower() for w in ("path", "file", "uri")):
            return os.path.basename(value.rstrip("/"))
    return ""


def describe(name, args):
    """One short line for a tool call: Antigravity's tool names are like run_command, view_file."""
    args = args if isinstance(args, dict) else {}
    n = name.lower()
    base = path_arg(args)
    if n == "run_command":
        return short(args.get("CommandLine") or "Running a command")
    if any(w in n for w in ("write", "replace", "edit", "create_file")):
        return f"Editing {base}" if base else "Editing"
    if any(w in n for w in ("view", "read_file", "list_dir")):
        return f"Reading {base}" if base else "Reading"
    if any(w in n for w in ("grep", "search", "find")):
        return "Browsing the web" if "web" in n else "Searching"
    if any(w in n for w in ("browser", "url", "web")):
        return "Browsing the web"
    return short(name.replace("_", " ").capitalize())


def ancestors(limit=12):
    """Process ids from this hook up through the agent to the terminal or app that runs it."""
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
        data = {}
    hook = data.get("hookEventName", "")
    # Antigravity reads the answer strictly: always give one it accepts, and change nothing
    print(json.dumps({"decision": "stop"} if hook == "Stop" else {}), flush=True)

    if hook == "PreInvocation":
        event = "UserPromptSubmit" if data.get("invocationNum", 0) == 0 else "PostToolUse"
    elif hook == "PostInvocation":
        event = "PreToolUse"                       # the model answered: its tools run now
    elif hook == "PostToolUse":
        event = "Step"
    elif hook == "Stop":
        normal = data.get("terminationReason", "") in ("NO_TOOL_CALL", "TERMINAL_STEP_TYPE", "")
        event = "Stop" if normal else "SessionEnd"  # cancelled or failed: no "done" pop-up
    else:
        return

    cwd = data.get("cwd") or (data.get("workspacePaths") or [""])[0]
    out = {
        "agent": "antigravity",
        "event": event,
        "session": data.get("conversationId", ""),
        "project": os.path.basename(os.path.normpath(cwd)) if cwd else "",
        "pids": ancestors(),
        "zellij": os.environ.get("ZELLIJ_SESSION_NAME", ""),
    }
    if hook == "PostToolUse":
        call = data.get("toolCall") or {}
        out["detail"] = describe(call.get("name", ""), call.get("args"))
        if data.get("error"):
            out["failed"] = True
    subprocess.Popen(
        ["qs", "ipc", "-p", SHELL_DIR, "call", "claude", "event", json.dumps(out)],
        stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


if __name__ == "__main__":
    main()
