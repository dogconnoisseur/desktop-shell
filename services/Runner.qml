pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// A program started with scripts/run (Neovim's <leader>lg): a LÖVE game, Python script, cargo
// project, … Whether it's running, what it printed, and its last error. "Go to line" opens the
// error in the Neovim that started it and focuses its terminal.
//   qs ipc -p <shell dir> call run <event <json>|jump|dismiss|stop|restart>
Singleton {
    id: root

    property string run: ""            // id of the current run; events from older runs are ignored
    property string name: ""           // the project (or file's folder)
    property string kind: ""           // what runs it: LÖVE, Python, Cargo, npm, …
    property string dir: ""
    property var argv: []              // scripts/run's arguments, to restart the same way
    property int pid: 0
    property bool running: false
    property var lines: []             // last output lines
    property var error: null           // { message, file, rel, line, trace, frames }
    property bool errorShown: false    // the island pops up until you dismiss or go to it

    // Where to jump: the Neovim that started it, and its terminal window
    property string nvim: ""
    property string zellij: ""
    property var pids: []

    readonly property bool isGame: kind === "LÖVE"

    function handle(ev) {
        if (ev.event === "start") {
            run = ev.run; name = ev.name; kind = ev.kind ?? ""; dir = ev.dir; pid = ev.pid
            argv = ev.argv ?? [ev.dir]
            running = ev.pid > 0; lines = []; error = null; errorShown = false
            if (!ev.keep) { nvim = ev.nvim; zellij = ev.zellij; pids = ev.pids ?? [] }
            return
        }
        if (ev.run !== run) return
        if (ev.event === "print") lines = lines.concat(ev.lines).slice(-40)
        else if (ev.event === "error") { error = ev; errorShown = true }
        else if (ev.event === "exit") running = false
    }

    function jump() {
        errorShown = false
        // LÖVE stays open on its error screen, in the way of the editor: close it
        if (isGame) stop()
        if (!error?.file) return
        if (nvim) {
            const path = error.file.replace(/'/g, "''")
            Quickshell.execDetached(["nvim", "--server", nvim, "--remote-send",
                `<C-\\><C-N><Cmd>execute 'edit +${error.line} ' . fnameescape('${path}')<CR>`])
        }
        Hypr.focusTerminal(pids, zellij)
    }
    function dismiss() { errorShown = false }
    function stop() { if (running && pid) Quickshell.execDetached(["kill", "--", "-" + pid]) }
    function restart() {
        if (!dir) return
        errorShown = false
        // Keep jumping to the same Neovim, since this run isn't started from it
        Quickshell.execDetached({
            command: [Quickshell.shellDir + "/scripts/run"].concat(argv),
            workingDirectory: dir,
            environment: { DESKSHELL_KEEP_TARGET: "1" }
        })
    }

    IpcHandler {
        target: "run"
        function event(json: string): void {
            try { root.handle(JSON.parse(json)) } catch (e) { console.warn("run event:", e) }
        }
        function jump(): void { root.jump() }
        function dismiss(): void { root.dismiss() }
        function stop(): void { root.stop() }
        function restart(): void { root.restart() }
    }
}
