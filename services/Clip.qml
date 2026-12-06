pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Shows what you just copied, briefly, in the island: the text, a thumbnail of an image,
// or the files. Passwords from a password manager show as "Copied (hidden)", never the
// text. A screenshot's own copy is left to the screenshot preview.
Singleton {
    id: root

    // wl-paste runs the command on every change, with the new contents on stdin (drained;
    // what's copied is read below, only as far as needed) and what kind of change it is in
    // CLIPBOARD_STATE: data, nil (emptied) or sensitive (a password manager's hint)
    Process {
        running: true
        command: ["wl-paste", "--watch", "sh", "-c", 'cat >/dev/null; printf "%s\\n" "${CLIPBOARD_STATE:-data}"']
        stdout: SplitParser { onRead: state => root.changed(state) }
    }

    // A screenshot copies itself: its preview is enough
    property real lastShot: 0
    Connections {
        target: Screenshot
        function onCaptured() { root.lastShot = Date.now() }
    }

    function changed(state) {
        if (state === "nil" || state === "clear") return
        if (state === "sensitive") { show({ title: "Copied", subtitle: "hidden (password)" }); return }
        if (!inspect.running) inspect.running = true
        else inspect.again = true
    }

    // What's on the clipboard now: kind, then details
    Process {
        id: inspect
        property bool again: false
        command: ["sh", "-c",
            'types=$(wl-paste --list-types 2>/dev/null)\n'
          + 'case "$types" in *x-kde-passwordManagerHint*) echo sensitive; exit;; esac\n'
          + 'img=$(printf "%s\\n" "$types" | grep -m1 "^image/")\n'
          + 'if [ -n "$img" ]; then\n'
          + '  rm -f "$XDG_RUNTIME_DIR"/deskshell-clip-*\n'
          + '  f="$XDG_RUNTIME_DIR/deskshell-clip-$(date +%s%N)"\n'
          + '  wl-paste --type "$img" > "$f" && printf "image\\n%s\\n%s\\n" "$img" "$f"; exit\n'
          + 'fi\n'
          + 'if printf "%s\\n" "$types" | grep -qx "text/uri-list"; then\n'
          + '  echo files; wl-paste --no-newline --type text/uri-list | head -c 8000; exit\n'
          + 'fi\n'
          + 'echo text; wl-paste --no-newline --type text 2>/dev/null | head -c 2000']
        stdout: StdioCollector { onStreamFinished: root.report(text) }
        onExited: if (again) { again = false; running = true }
    }

    function report(out) {
        const nl = out.indexOf("\n")
        const kind = nl < 0 ? out.trim() : out.slice(0, nl)
        const rest = nl < 0 ? "" : out.slice(nl + 1)
        if (kind === "sensitive") {
            show({ title: "Copied", subtitle: "hidden (password)" })
        } else if (kind === "image") {
            if (Date.now() - lastShot < 3000) return
            const [type, path] = rest.trim().split("\n")
            show({ key: "clip", image: "file://" + path, title: "Copied image",
                   subtitle: type.replace("image/", "").toUpperCase(), timeout: Config.shotTimeout })
        } else if (kind === "files") {
            const files = rest.split(/\r?\n/).filter(l => l.startsWith("file://"))
                .map(u => decodeURIComponent(u.replace(/\/+$/, "").split("/").pop()))
            if (!files.length) return
            show({ title: files.length > 1 ? `Copied ${files.length} files` : "Copied",
                   subtitle: files.length > 1 ? files[0] + ", …" : files[0] })
        } else if (kind === "text") {
            const t = rest.trim()
            if (!t) return
            const lines = t.split("\n").length
            const flat = t.replace(/\s+/g, " ")
            show({ title: "Copied", subtitle: (lines > 1 ? `${lines} lines · ` : "") + flat })
        }
    }

    function show(ev) {
        IslandState.pushStatus(Object.assign({ key: "clip", icon: Theme.icons.clipboard, color: Theme.fgDim }, ev))
    }
}
