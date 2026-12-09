pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Live status of AI coding agents: Claude Code, fed by hooks/claude-island.py (registered in
// ~/.claude/settings.json), and Antigravity, fed by hooks/antigravity-island.py (registered in
// ~/.gemini/config/hooks.json), which sends the same events. The latest event from any session
// of any agent wins. Usage figures are Claude Code's alone.
Singleton {
    id: root

    property string state: ""        // "" | "thinking" | "working" | "waiting"
    property string label: ""        // the turn's phrase ("Brewing…"), or "Needs permission · Bash", …
    property string project: ""      // folder name of the session
    property real since: 0           // when this turn started
    property real lastEvent: 0
    property int elapsed: 0          // seconds into the turn
    property var recent: []          // last few finished actions, newest first ("Edited Island.qml")
    property var pids: []            // hook → Claude Code → … → terminal, for jumping to its window
    property string zellij: ""       // zellij session name, if the agent runs inside zellij

    // Which agent the events are from: its names, and a spinner of its own so you can tell
    property string agent: "claude"  // "claude" | "antigravity"
    readonly property var agents: ({
        claude: { name: "Claude Code", short: "Claude", glyph: "✻", interval: 200,
                  frames: ["·", "✢", "✳", "✶", "✻", "✽", "✻", "✶", "✳", "✢"] },  // Claude Code's own
        // The Antigravity CLI's own: a braille dot circling, 12 frames a second
        antigravity: { name: "Antigravity", short: "Antigravity", glyph: "◆", interval: 83,
                       frames: ["⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏"] }
    })
    readonly property var agentInfo: agents[agent] ?? agents.claude
    readonly property string agentName: agentInfo.name     // "Claude Code"
    readonly property string agentShort: agentInfo.short   // "Claude": "Claude needs you"
    readonly property string glyph: agentInfo.glyph        // the agent's mark, standing still
    readonly property var frames: agentInfo.frames
    property int frame: 0
    readonly property string spark: state === "waiting" || Power.saving ? glyph : frames[frame % frames.length]
    Timer {
        running: root.state !== "" && root.state !== "waiting" && !Power.saving
        interval: root.agentInfo.interval
        repeat: true
        onTriggered: root.frame = (root.frame + 1) % root.frames.length
    }

    signal finished(string project, int seconds)
    signal needsYou(string project, string what)

    function set(s, text) {
        if (state === "") { since = Date.now(); elapsed = 0 }
        state = s
        label = text
    }

    // While thinking, a whimsical phrase in the spirit of Claude Code's spinner, picked
    // afresh each turn (Claude Code doesn't share which one it shows, so they differ).
    // [present, past]
    readonly property var phrases: [
        ["Brewing", "Brewed"], ["Simmering", "Simmered"], ["Sautéing", "Sautéed"], ["Baking", "Baked"],
        ["Whisking", "Whisked"], ["Marinating", "Marinated"], ["Percolating", "Percolated"],
        ["Crunching", "Crunched"], ["Cooking", "Cooked"], ["Kneading", "Kneaded"], ["Stewing", "Stewed"],
        ["Pondering", "Pondered"], ["Mulling", "Mulled"], ["Noodling", "Noodled"], ["Musing", "Mused"],
        ["Ruminating", "Ruminated"], ["Cogitating", "Cogitated"], ["Contemplating", "Contemplated"],
        ["Tinkering", "Tinkered"], ["Whittling", "Whittled"], ["Puttering", "Puttered"], ["Forging", "Forged"],
        ["Conjuring", "Conjured"], ["Spelunking", "Spelunked"], ["Moseying", "Moseyed"], ["Meandering", "Meandered"],
        ["Bootstrapping", "Bootstrapped"], ["Untangling", "Untangled"], ["Hatching", "Hatched"],
        ["Germinating", "Germinated"], ["Distilling", "Distilled"], ["Fermenting", "Fermented"],
        ["Sculpting", "Sculpted"], ["Weaving", "Wove"], ["Orchestrating", "Orchestrated"], ["Wrangling", "Wrangled"],
        ["Finagling", "Finagled"], ["Schlepping", "Schlepped"], ["Scheming", "Schemed"], ["Clauding", "Clauded"],
        // In the kitchen
        ["Frosting", "Frosted"], ["Glazing", "Glazed"], ["Caramelizing", "Caramelized"],
        ["Toasting", "Toasted"], ["Steeping", "Steeped"], ["Proofing", "Proofed"], ["Folding", "Folded"],
        ["Garnishing", "Garnished"], ["Seasoning", "Seasoned"], ["Braising", "Braised"],
        ["Flambéing", "Flambéed"], ["Julienning", "Julienned"], ["Infusing", "Infused"],
        ["Reducing", "Reduced"], ["Plating", "Plated"], ["Zesting", "Zested"], ["Basting", "Basted"],
        ["Drizzling", "Drizzled"],
        // Thinking
        ["Deliberating", "Deliberated"], ["Wondering", "Wondered"], ["Daydreaming", "Daydreamed"],
        ["Puzzling", "Puzzled"], ["Reckoning", "Reckoned"], ["Brainstorming", "Brainstormed"],
        ["Ideating", "Ideated"], ["Considering", "Considered"], ["Philosophizing", "Philosophized"],
        ["Synthesizing", "Synthesized"], ["Deducing", "Deduced"], ["Inferring", "Inferred"],
        ["Reflecting", "Reflected"], ["Speculating", "Speculated"], ["Theorizing", "Theorized"],
        // Making
        ["Crafting", "Crafted"], ["Assembling", "Assembled"], ["Tailoring", "Tailored"],
        ["Knitting", "Knitted"], ["Crocheting", "Crocheted"], ["Soldering", "Soldered"],
        ["Welding", "Welded"], ["Chiseling", "Chiseled"], ["Polishing", "Polished"], ["Sanding", "Sanded"],
        ["Stitching", "Stitched"], ["Doodling", "Doodled"], ["Sketching", "Sketched"],
        ["Composing", "Composed"], ["Architecting", "Architected"], ["Engineering", "Engineered"],
        ["Tuning", "Tuned"], ["Fiddling", "Fiddled"],
        // Getting about
        ["Wandering", "Wandered"], ["Galloping", "Galloped"], ["Frolicking", "Frolicked"],
        ["Gallivanting", "Gallivanted"], ["Sauntering", "Sauntered"], ["Pootling", "Pootled"],
        ["Scampering", "Scampered"], ["Tiptoeing", "Tiptoed"], ["Zigzagging", "Zigzagged"],
        ["Waltzing", "Waltzed"], ["Shimmying", "Shimmied"], ["Boogieing", "Boogied"],
        ["Jitterbugging", "Jitterbugged"], ["Skedaddling", "Skedaddled"], ["Roaming", "Roamed"],
        ["Trundling", "Trundled"],
        // Magic and science
        ["Transmuting", "Transmuted"], ["Alchemizing", "Alchemized"], ["Enchanting", "Enchanted"],
        ["Divining", "Divined"], ["Incubating", "Incubated"], ["Calibrating", "Calibrated"],
        ["Extrapolating", "Extrapolated"], ["Computing", "Computed"], ["Crystallizing", "Crystallized"],
        ["Hypothesizing", "Hypothesized"], ["Triangulating", "Triangulated"], ["Summoning", "Summoned"],
        ["Bewitching", "Bewitched"], ["Catalyzing", "Catalyzed"],
        // In the garden
        ["Sprouting", "Sprouted"], ["Blossoming", "Blossomed"], ["Pollinating", "Pollinated"],
        ["Burrowing", "Burrowed"], ["Foraging", "Foraged"], ["Nesting", "Nested"],
        ["Composting", "Composted"], ["Pruning", "Pruned"], ["Cultivating", "Cultivated"],
        ["Grafting", "Grafted"], ["Harvesting", "Harvested"], ["Weeding", "Weeded"],
        // Odd old words
        ["Lollygagging", "Lollygagged"], ["Dillydallying", "Dillydallied"], ["Befuddling", "Befuddled"],
        ["Bamboozling", "Bamboozled"], ["Hornswoggling", "Hornswoggled"], ["Futzing", "Futzed"],
        ["Smooshing", "Smooshed"], ["Boondoggling", "Boondoggled"], ["Canoodling", "Canoodled"],
        ["Discombobing", "Discombobed"], ["Flummoxing", "Flummoxed"], ["Gobsmacking", "Gobsmacked"],
        ["Wibbling", "Wibbled"], ["Fandangling", "Fandangled"]
    ]
    // Dealt from a shuffled deck, one per turn: none comes back until all the others have been
    // shown (plain random picks repeated often). A random one to start, not always the first.
    property var phrase: phrases[Math.floor(Math.random() * phrases.length)]
    readonly property string thinkingText: phrase[0] + "…"
    property var deck: []
    function newPhrase() {
        if (deck.length === 0) {
            const d = phrases.filter(p => p !== phrase)          // a fresh deck, shuffled
            for (let i = d.length - 1; i > 0; i--) {
                const j = Math.floor(Math.random() * (i + 1));
                [d[i], d[j]] = [d[j], d[i]]
            }
            deck = d
        }
        phrase = deck[deck.length - 1]
        deck = deck.slice(0, -1)
    }

    function handle(ev) {
        lastEvent = Date.now()
        usageFile.reload()          // the status line has likely just written new numbers
        if (ev.project) project = ev.project
        if (ev.pids?.length) pids = ev.pids
        if (ev.zellij !== undefined) zellij = ev.zellij
        agent = agents[ev.agent] ? ev.agent : "claude"   // Claude Code's hook doesn't say
        switch (ev.event) {
        case "UserPromptSubmit":
            pending = null
            since = Date.now()
            elapsed = 0          // not the last turn's time, till the first tick
            recent = []
            newPhrase()
            set("thinking", thinkingText)
            break
        case "PreToolUse":
            if (ev.tool === "AskUserQuestion") wait("Has a question for you")
            // Just the turn's phrase, not each tool: that changed too often to read
            else set("working", thinkingText)
            break
        case "PostToolUse":
        case "PostToolUseFailure":
            if (ev.detail) remember((ev.event === "PostToolUseFailure" ? "Failed: " : "") + past(ev.detail))
            if (state !== "") set("thinking", thinkingText)
            break
        // A step done, while the agent carries on (Antigravity: one of several tool calls)
        case "Step":
            if (ev.detail) remember((ev.failed ? "Failed: " : "") + past(ev.detail))
            break
        case "PermissionRequest":
            wait("Needs permission · " + (ev.detail || ev.tool))
            break
        case "Notification":
            if (ev.kind === "permission_prompt" || /permission/i.test(ev.message ?? ""))
                wait(state === "waiting" ? label : "Needs your permission")
            break
        case "Stop": {
            pending = null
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
    function jump() { Hypr.focusTerminal(pids, zellij) }

    function wait(what) {
        const fresh = state !== "waiting"
        set("waiting", what)
        if (fresh) needsYou(project, what)
    }

    // Ticks at each whole second since the turn started (a plain 1 s timer drifts against
    // it: one tick lands a hair early and the next skips a second, 0s → 2s)
    function nextTick() {
        clock.interval = 1000 - ((Date.now() - since) % 1000) + 15
        clock.restart()
    }
    onSinceChanged: if (state !== "") nextTick()
    onStateChanged: if (state !== "" && !clock.running) nextTick()
    Timer {
        id: clock
        onTriggered: {
            if (root.state === "") return
            // Qt's timers may fire up to ~5% early to save power: a tick a little before the
            // second still counts as it
            root.elapsed = Math.floor((Date.now() - root.since + 100) / 1000)
            // A session that crashed or was killed never sends Stop: let it go quietly.
            if (Date.now() - root.lastEvent > 15 * 60 * 1000) { root.state = ""; return }
            root.nextTick()
        }
    }

    // ---- permission requests answered from the island (hooks/claude-approve.py) ----
    property var pending: null       // { id, title, body, project } while the hook waits for you
    function answer(decision) {      // "allow" | "deny" | "terminal"
        if (!pending) return
        const id = pending.id
        pending = null
        answerProc.command = ["sh", "-c", 'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1"', "sh",
                              Quickshell.env("HOME") + "/.cache/islet/claude-approval-" + id, decision]
        answerProc.running = true
        if (decision === "terminal") jump()
    }
    Process { id: answerProc }

    // ---- plan usage (from hooks/claude-statusline.py) ----
    // -1 = unknown. Windows whose reset time has passed count as unknown.
    property real now: Date.now()
    // Also re-read the file: it's replaced (not rewritten) on each update, which can end the
    // file watch, and then the island would keep the old numbers.
    Timer { interval: 30000; running: true; repeat: true; onTriggered: { root.now = Date.now(); usageFile.reload() } }
    property var usage: ({})
    readonly property real sessionPct: live(usage.session) ? usage.session.pct : -1
    readonly property real weekPct: live(usage.week) ? usage.week.pct : -1
    readonly property real sessionReset: usage.session?.reset ?? 0
    readonly property real weekReset: usage.week?.reset ?? 0
    readonly property bool hasUsage: sessionPct >= 0 || weekPct >= 0
    function live(w) { return !!w && w.pct !== undefined && (!w.reset || w.reset * 1000 > now) }

    FileView {
        id: usageFile
        path: Quickshell.env("HOME") + "/.cache/islet/claude-usage.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try { root.usage = JSON.parse(text()) } catch (e) {}
            // The status line replaces the file (write a copy, rename it over), which leaves the
            // watch on the old one: watch the new one
            watchChanges = false
            watchChanges = true
        }
    }

    // Heads-up when the session window crosses 80% and 95%
    signal usageHigh(string what, int pct, string resets)
    property int warned: 0
    onSessionPctChanged: {
        const level = sessionPct >= 95 ? 95 : sessionPct >= 80 ? 80 : 0
        if (level > warned) usageHigh("session", Math.round(sessionPct), resetText(sessionReset, false))
        warned = level
    }

    // "3:40 PM" for today, "Mon 9 AM" further out
    function resetText(epoch, long) {
        if (!epoch) return ""
        const d = new Date(epoch * 1000)
        const sameDay = d.toDateString() === new Date(now).toDateString()
        return Qt.formatDateTime(d, sameDay ? Config.timeFormat : Config.clock24 ? "ddd HH:mm" : "ddd h AP")
    }

    function fmt(s) {
        const m = Math.floor(s / 60)
        return m > 0 ? `${m}m ${s % 60}s` : `${s}s`
    }

    IpcHandler {
        target: "claude"
        function jump(): void { root.jump() }
        function approval(json: string): void {
            try { root.pending = JSON.parse(json) } catch (e) {}
        }
        function approvalDone(id: string): void { if (root.pending?.id === id) root.pending = null }
        function answer(decision: string): void { root.answer(decision) }
        function event(json: string): void {
            try { root.handle(JSON.parse(json)) } catch (e) { console.warn("claude event:", e) }
        }
    }
}
