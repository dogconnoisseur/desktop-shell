#!/usr/bin/env python3
"""Claude Code status line: show plan usage, and share it with the island.

Set as "statusLine" in ~/.claude/settings.json. Claude Code pipes session JSON on stdin;
for Pro/Max subscribers it includes rate_limits (5-hour and weekly windows). This prints a
short status line for the terminal and, when the numbers change, writes them to
~/.cache/deskshell/claude-usage.json, which the island watches.
"""
import json, os, sys, time

CACHE = os.path.join(os.path.expanduser("~"), ".cache/deskshell/claude-usage.json")


def window(limits, key):
    w = (limits or {}).get(key) or {}
    pct, reset = w.get("used_percentage"), w.get("resets_at")
    if pct is None or (reset and reset < time.time()):
        return None
    return {"pct": round(float(pct), 1), "reset": reset}


def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        data = {}
    model = (data.get("model") or {}).get("display_name", "Claude")
    limits = data.get("rate_limits")
    session, week = window(limits, "five_hour"), window(limits, "seven_day")

    parts = [model]
    if session:
        parts.append(f"session {session['pct']:.0f}%")
    if week:
        parts.append(f"week {week['pct']:.0f}%")
    print(" · ".join(parts))

    if not (session or week):
        return
    usage = {"session": session, "week": week}
    try:
        with open(CACHE) as f:
            old = json.load(f)
        if {k: old.get(k) for k in usage} == usage:
            return                      # unchanged: don't wake the island
    except Exception:
        pass
    usage["updated"] = int(time.time())
    os.makedirs(os.path.dirname(CACHE), exist_ok=True)
    tmp = CACHE + ".tmp"
    with open(tmp, "w") as f:
        json.dump(usage, f)
    os.replace(tmp, CACHE)


if __name__ == "__main__":
    main()
