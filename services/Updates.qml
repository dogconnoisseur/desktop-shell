pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Pending package updates: the repos (checkupdates, which syncs its own copy of the package
// lists, not pacman's) and the AUR (yay -Qua, when yay is there). Checked a minute after
// the shell starts, then hourly. Settings → Apps shows them (Update, Check again), and
// "updates" in the launcher upgrades: yay (or pacman) in a terminal, then a fresh check.
Singleton {
    id: root

    property int repo: 0
    property int aur: 0
    readonly property int count: repo + aur
    property bool checking: false
    property bool checked: false     // a check has finished (till then the counts mean nothing)
    property bool upgrading: false

    function check() {
        if (checkProc.running || upgrading) return
        checking = true
        checkProc.running = true
    }
    Process {
        id: checkProc
        // Repo updates, a separator line, then AUR ones. checkupdates exits 2 when there are
        // none; yay -Qua exits 1 the same way.
        command: ["sh", "-c", "checkupdates 2>/dev/null; echo ---; command -v yay >/dev/null && yay -Qua 2>/dev/null; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const [repo, aur] = text.split("---\n")
                const lines = s => (s ?? "").split("\n").filter(l => / -> /.test(l)).length
                root.repo = lines(repo)
                root.aur = lines(aur)
            }
        }
        onExited: { root.checking = false; root.checked = true }
    }
    Timer { interval: 60 * 1000; running: true; onTriggered: root.check() }
    Timer { interval: 60 * 60 * 1000; running: true; repeat: true; onTriggered: root.check() }

    // Upgrade in a terminal; it waits for Enter at the end so you can read what happened
    function upgrade() {
        if (upgrading) return
        upgrading = true
        upgradeProc.running = true
    }
    Process {
        id: upgradeProc
        command: Config.term({ title: "Updates", cmd: ["sh", "-c",
            "if command -v yay >/dev/null; then yay -Syu; else sudo pacman -Syu; fi; "
            + "echo; printf 'Done. Press Enter to close.'; read _"] })
        onExited: { root.upgrading = false; root.check() }
    }

    IpcHandler {
        target: "updates"
        function check(): void { root.check() }
        function upgrade(): void { root.upgrade() }
        function count(): int { return root.count }
    }
}
