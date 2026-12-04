pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Live status of Claude Code sessions, fed by hooks/claude-island.py
// (registered in ~/.claude/settings.json). The latest event from any session wins.
Singleton {
    id: root

    property string state: ""        // "" | "thinking" | "working" | "waiting"
    property string label: ""        // "Editing Island.qml", "Needs permission · Bash", …
    property string project: ""      // folder name of the session
    property real since: 0           // when this turn started
    property real lastEvent: 0
    property int elapsed: 0          // seconds into the turn
    property var recent: []          // last few finished actions, newest first ("Edited Island.qml")
    property var pids: []            // hook → Claude Code → … → terminal, for jumping to its window
    property string zellij: ""       // zellij session name, if Claude runs inside zellij

    // Claude Code's own spinner characters, shared by the pill and the dashboard card
    readonly property var frames: ["·", "✢", "✳", "✶", "✻", "✽", "✻", "✶", "✳", "✢"]
    property int frame: 0
    readonly property string spark: state === "waiting" ? "✻" : frames[frame]
    Timer {
        running: root.state !== "" && root.state !== "waiting"
        interval: 120
        repeat: true
        onTriggered: root.frame = (root.frame + 1) % root.frames.length
    }

    signal finished(string project, int seconds)
    signal needsYou(string project, string what)

    function set(s, text) {
        if (state === "") since = Date.now()
        state = s
        label = text
    }

    function handle(ev) {
        lastEvent = Date.now()
        if (ev.project) project = ev.project
        if (ev.pids?.length) pids = ev.pids
        if (ev.zellij !== undefined) zellij = ev.zellij
        switch (ev.event) {
        case "UserPromptSubmit":
            since = Date.now()
            recent = []
            set("thinking", "Thinking…")
            break
        case "PreToolUse":
            if (ev.tool === "AskUserQuestion") wait("Has a question for you")
            else set("working", ev.detail || ev.tool)
            break
        case "PostToolUse":
        case "PostToolUseFailure":
            if (ev.detail) remember((ev.event === "PostToolUseFailure" ? "Failed: " : "") + past(ev.detail))
            if (state !== "") set("thinking", "Thinking…")
            break
        case "PermissionRequest":
            wait("Needs permission · " + (ev.detail || ev.tool))
            break
        case "Notification":
            if (ev.kind === "permission_prompt" || /permission/i.test(ev.message ?? ""))
                wait(state === "waiting" ? label : "Needs your permission")
            break
        case "Stop": {
            const secs = state !== "" ? Math.round((Date.now() - since) / 1000) : 0
            state = ""
            if (secs > 0) finished(project, secs)
            break
        }
        case "SessionEnd":
            state = ""
            break
        }
    }
    // "Editing Island.qml" → "Edited Island.qml"
    function past(d) {
        return d.replace(/^Editing/, "Edited").replace(/^Writing/, "Wrote").replace(/^Reading/, "Read")
                .replace(/^Searching/, "Searched").replace(/^Browsing/, "Browsed")
                .replace(/^Delegating/, "Delegated").replace(/^Using/, "Used")
    }
    function remember(text) {
        if (recent[0] === text) return
        recent = [text].concat(recent).slice(0, 3)
    }

    // Focus the terminal window this session runs in (switching workspace if needed).
    function jump() { findWindow.running = true }
    Process {
        id: findWindow
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const clients = JSON.parse(text)
                    // The terminal is an ancestor of Claude Code, unless zellij sits in between:
                    // its windows are titled "<session> | …"
                    const win = clients.find(c => root.pids.includes(c.pid))
                             ?? (root.zellij ? clients.find(c => c.title.startsWith(root.zellij + " ")) : undefined)
                    if (win) Hypr.dispatch(`hl.dsp.focus({ window = "address:${win.address}" })`)
                } catch (e) {}
            }
        }
    }

    function wait(what) {
        const fresh = state !== "waiting"
        set("waiting", what)
        if (fresh) needsYou(project, what)
    }

    Timer {
        running: root.state !== ""
        interval: 1000
        repeat: true
        onTriggered: {
            root.elapsed = Math.floor((Date.now() - root.since) / 1000)
            // A session that crashed or was killed never sends Stop: let it go quietly.
            if (Date.now() - root.lastEvent > 15 * 60 * 1000) root.state = ""
        }
    }

    function fmt(s) {
        const m = Math.floor(s / 60)
        return m > 0 ? `${m}m ${s % 60}s` : `${s}s`
    }

    IpcHandler {
        target: "claude"
        function jump(): void { root.jump() }
        function event(json: string): void {
            try { root.handle(JSON.parse(json)) } catch (e) { console.warn("claude event:", e) }
        }
    }
}
