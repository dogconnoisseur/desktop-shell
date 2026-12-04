pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// A LÖVE game started with scripts/love-run (Neovim's <leader>lg): whether it's running,
// what it printed, and its last Lua error. "Go to line" opens the error in the Neovim that
// started the game and focuses its terminal.
//   qs ipc -p <shell dir> call love <event <json>|jump|dismiss|stop|restart>
Singleton {
    id: root

    property string run: ""            // id of the current run; events from older runs are ignored
    property string game: ""
    property string dir: ""
    property int pid: 0
    property bool running: false
    property var lines: []             // last print() lines
    property var error: null           // { message, file, rel, line, trace }
    property bool errorShown: false    // the island pops up until you dismiss or go to it

    // Where to jump: the Neovim that started it, and its terminal window
    property string nvim: ""
    property string zellij: ""
    property var pids: []

    function handle(ev) {
        if (ev.event === "start") {
            run = ev.run; game = ev.game; dir = ev.dir; pid = ev.pid
            running = true; lines = []; error = null; errorShown = false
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
        if (!error?.file) return
        if (nvim) {
            const path = error.file.replace(/'/g, "''")
            Quickshell.execDetached(["nvim", "--server", nvim, "--remote-send",
                `<C-\\><C-N><Cmd>execute 'edit +${error.line} ' . fnameescape('${path}')<CR>`])
        }
        Hypr.focusTerminal(pids, zellij)
    }
    function dismiss() { errorShown = false }
    function stop() { if (running && pid) Quickshell.execDetached(["kill", String(pid)]) }
    function restart() {
        if (!dir) return
        errorShown = false
        // Keep jumping to the same Neovim, since this run isn't started from it
        Quickshell.execDetached({
            command: [Quickshell.shellDir + "/scripts/love-run", dir],
            environment: { DESKSHELL_KEEP_TARGET: "1" }
        })
    }

    IpcHandler {
        target: "love"
        function event(json: string): void {
            try { root.handle(JSON.parse(json)) } catch (e) { console.warn("love event:", e) }
        }
        function jump(): void { root.jump() }
        function dismiss(): void { root.dismiss() }
        function stop(): void { root.stop() }
        function restart(): void { root.restart() }
    }
}
