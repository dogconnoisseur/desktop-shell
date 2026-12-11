pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pam
import qs.config

// The lock screen: islet's own, for SUPER+L, the launcher's Lock, and hypridle (after idle, and
// before sleep through `loginctl lock-session`). The lock itself is the compositor's
// (ext-session-lock, in shell.qml): if the shell dies while locked, the screen stays locked.
// The password goes through PAM with hyprlock's config (/etc/pam.d/hyprlock: login's rules).
//   qs ipc -p <shell dir> call lock lock      (there is no unlock but the password)
Singleton {
    id: root

    // Kept across hot reloads: the shell reloads on any file change, and a plain property would
    // come back false, unlocking the screen while you're away
    PersistentProperties {
        id: kept
        reloadableId: "islet-lock"
        property bool locked: false
    }
    readonly property bool locked: kept.locked
    // The right password was typed: the screen fades out, then the lock lets go
    property bool unlocking: false
    property bool checking: false      // PAM is looking at a password
    property string message: ""        // why the last try failed, or what PAM says
    signal failed()                    // the field shakes
    // Why it failed clears after a while: the field goes back to waiting, not scolding
    Timer { interval: Theme.wrongFor; running: root.message !== "" && !root.checking; onTriggered: root.message = "" }

    function lock() {
        if (kept.locked) return
        for (const p of IslandState.popups) if (p.open) p.close()
        IslandState.collapse()
        message = ""
        unlocking = false
        kept.locked = true
        windows(0)
    }

    // Your windows: hidden under the lock, so that unlocking fades them back in (Hyprland's own
    // fade, on their opacity) instead of them appearing at once. 1 is their usual opacity: the
    // config has no opacity rules (decoration.active_opacity and inactive_opacity are 1).
    function windows(opacity) {
        for (const t of Hyprland.toplevels.values) {
            const a = String(t.address ?? "")
            Hypr.dispatch(`hl.dsp.window.set_prop({ prop = "opacity", value = "${opacity}", window = "address:${a.startsWith("0x") ? a : "0x" + a}" })`)
        }
    }
    // A shell that starts unlocked shows every window: if it died while locked and hyprlock
    // unlocked instead, restarting it (SUPER+Shift+B) brings them back
    Timer { running: !kept.locked; interval: 1500; onTriggered: root.windows(1) }

    // ---- the password ----
    property string pending: ""
    function submit(text) {
        if (!kept.locked || checking || unlocking || text === "") return
        pending = text
        message = ""
        checking = true
        if (!pam.start()) { checking = false; pending = ""; message = "Couldn't check the password"; failed() }
    }
    PamContext {
        id: pam
        config: "hyprlock"
        configDirectory: "/etc/pam.d"
        // PAM asks for the password: answer with what was typed, once
        onResponseRequiredChanged: {
            if (!responseRequired) return
            if (root.pending === "") { abort(); return }
            respond(root.pending)
            root.pending = ""
        }
        // Anything said besides the prompt (faillock: "account locked for N minutes")
        onPamMessage: if (!responseRequired && message) root.message = message
        onCompleted: result => {
            root.checking = false
            root.pending = ""
            if (result === PamResult.Success) {
                root.message = ""
                root.unlocking = true
                letGo.restart()
            } else {
                if (result === PamResult.MaxTries) root.message = root.message || "Too many tries: wait a moment"
                else if (!root.message) root.message = "Wrong password"
                root.failed()
            }
        }
        onError: {
            root.checking = false
            root.pending = ""
            root.message = "Couldn't check the password"
            root.failed()
        }
    }
    // Let go the moment the lock has cleared into the desktop (LockContent), and fade the windows
    // in straight away: one motion, no pause on the bare wallpaper
    Timer {
        id: letGo
        interval: Theme.motionMedium
        onTriggered: {
            kept.locked = false
            root.unlocking = false
            root.windows(1)
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { root.lock() }
    }
}
