pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "root:/services"
import "root:/night/plan.js" as Plan

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string reels: root.home + "/.local/share/rosa/night"
    readonly property string marks: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/rosa-night"
    property var have: []
    property var seen: ({})
    property bool stopped: true
    property bool loaded: false
    property bool busy: false
    property real now: Date.now()

    readonly property var facts: ({ loaded: root.loaded, stopped: root.stopped, seen: root.seen, have: root.have, now: root.now })
    readonly property var hooked: Plan.pick("power", root.facts)
    readonly property var back: Plan.pick("back", root.facts)
    readonly property var late: Plan.pick("late", root.facts)

    readonly property var first: Plan.pick("update", root.facts)
    property bool over: false
    readonly property bool ahead: WhatsNew.pending && WhatsNew.chapter === "5.0" && !root.over && (!root.loaded || root.first !== null)
    function open() {
        if (!root.ahead || !root.loaded || root.busy || ask5.running)
            return;
        root.now = Date.now();
        ask5.said = "";
        ask5.running = true;
    }
    Process {
        id: ask5
        property string said: ""
        command: ["timeout", "10", "python3", Quickshell.shellPath("night/guard.py"), "check", "free"]
        stdout: SplitParser { onRead: line => ask5.said = line.trim() }
        onExited: {
            if (ask5.said !== "ok" || !root.first || root.busy) {
                root.over = true;
                return;
            }
            root.entry = root.first;
            root.after = null;
            root.fallback = null;
            root.dark = false;
            root.busy = true;
            root.launch();
        }
    }
    Timer { interval: 90000; running: root.ahead && root.loaded && root.busy; onTriggered: root.over = true }
    Timer { interval: 15000; running: root.ahead && !root.loaded; onTriggered: root.over = true }

    readonly property bool full: {
        const mon = Focus.screen ? Hyprland.monitorFor(Focus.screen) : null;
        const ws = mon ? mon.activeWorkspace : null;
        return ws ? ws.hasFullscreen : false;
    }
    readonly property bool quiet: !root.busy && !IslandBus.locked && !Stage.gaming && !root.full && !Dnd.active
        && !Privacy.mic && !Privacy.camera && !WhatsNew.pending && IslandBus.watch === 0

    function load() { state.running = true; }
    property real bootGone: 0
    Process {
        id: state
        running: true
        command: ["sh", "-c",
            'python3 "$3" restore; mkdir -p "$2"; for f in "$1"/*.mp4; do [ -s "$f" ] && echo "have $(basename "$f" .mp4)"; done;'
            + ' for f in "$2"/*; do [ -e "$f" ] && echo "mark $(basename "$f") $(stat -c %Y "$f")"; done; echo "up $(cut -d. -f1 /proc/uptime)"; echo end',
            "sh", root.reels, root.marks, Quickshell.shellPath("night/guard.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                const have = [], seen = {};
                let stop = false, alive = 0, up = 1e9, whole = false;
                for (const l of text.split("\n")) {
                    const p = l.split(" ");
                    if (p[0] === "have") have.push(p[1]);
                    else if (p[0] === "up") up = Number(p[1]);
                    else if (p[0] === "end") whole = true;
                    else if (p[0] === "mark") {
                        if (p[1] === "stop") stop = true;
                        else if (p[1] === "alive") alive = Number(p[2]) * 1000;
                        else seen[p[1]] = Number(p[2]) * 1000;
                    }
                }
                if (!whole)
                    return;
                const first = !root.loaded;
                root.have = have;
                root.seen = seen;
                root.stopped = stop;
                root.loaded = true;
                if (first && Plan.booted(up, alive, Date.now()))
                    root.came();
            }
        }
    }
    Process { id: alive; command: ["touch", root.marks + "/alive"] }

    property bool fresh: false
    Process {
        id: fetch
        command: ["sh", Quickshell.shellPath("night/fetch.sh"), root.reels, root.marks]
        stdout: SplitParser { onRead: line => { if (line.trim() === "new") root.fresh = true; } }
    }
    Timer {
        interval: 90000
        repeat: true
        running: root.loaded && !root.stopped
        onTriggered: { interval = 3600000; if (!root.busy && !fetch.running) fetch.running = true; }
    }
    Timer {
        interval: 2000
        repeat: true
        running: root.fresh
        onTriggered: if (!root.busy && !state.running) { root.fresh = false; root.load(); }
    }

    property real backAt: 0
    property real backUntil: 0
    function came() {
        root.now = Date.now();
        root.backAt = root.now;
        root.backUntil = root.now + Plan.STAY;
    }
    property real goneAt: 0
    function returned(since) {
        root.now = Date.now();
        if (Plan.returned(root.back, since, root.now))
            root.came();
    }
    IdleMonitor {
        enabled: root.back !== null
        timeout: 600
        respectInhibitors: false
        onIsIdleChanged: {
            if (isIdle)
                root.goneAt = Date.now() - Plan.AWAY;
            else if (root.goneAt > 0) {
                root.returned(root.goneAt);
                root.goneAt = 0;
            }
        }
    }
    property real tickAt: 0
    Timer {
        interval: 60000
        repeat: true
        running: root.loaded && !root.stopped && root.have.length > 0
        triggeredOnStart: true
        onTriggered: {
            const was = root.tickAt;
            root.now = root.tickAt = Date.now();
            if (was > 0 && root.now - was >= Plan.AWAY)
                root.returned(was);
            if (!state.running)
                alive.running = true;
        }
    }

    readonly property bool bare: {
        const mon = Hyprland.focusedMonitor, ws = mon ? mon.activeWorkspace : null;
        return ws ? ws.id > 0 && ws.toplevels.values.length === 0 : false;
    }
    property real bareAt: 0
    onBareChanged: root.bareAt = root.bare ? Date.now() : 0

    IdleMonitor {
        id: away
        enabled: root.back !== null || root.late !== null
        timeout: 45
        respectInhibitors: false
    }
    readonly property real started: Date.now()
    property real retryAt: 0
    property real okAt: 0
    property var asked: null
    Timer {
        interval: 250
        repeat: true
        running: !root.busy && (root.back !== null && root.backUntil > 0 || root.late !== null && root.bare && Plan.night(root.now))
        onTriggered: {
            const now = Date.now();
            if (root.backUntil > 0 && IslandBus.locked)
                root.backUntil = now + Plan.STAY;
            else if (now >= root.backUntil)
                root.backUntil = 0;
            for (const e of [root.backUntil > 0 ? root.back : null, root.late]) {
                if (!e)
                    continue;
                const what = Plan.step(e.when, {
                    now: now, started: root.started, quiet: root.quiet && !away.isIdle, looking: look.running, retryAt: root.retryAt,
                    okAt: root.asked === e.id ? root.okAt : 0, since: e.when === "back" ? root.backAt : root.bareAt
                });
                if (what === "go") {
                    root.okAt = 0;
                    root.entry = e;
                    root.after = null;
                    root.fallback = null;
                    root.dark = false;
                    root.busy = true;
                    root.launch();
                    return;
                }
                if (what === "look") {
                    root.asked = e.id;
                    root.okAt = 0;
                    look.said = "";
                    look.command = ["timeout", "10", "python3", Quickshell.shellPath("night/guard.py"), "check", e.when === "late" ? "desk" : "free"];
                    look.running = true;
                    return;
                }
            }
        }
    }
    Process {
        id: look
        property string said: ""
        stdout: SplitParser { onRead: line => look.said = line.trim() }
        onExited: {
            if (look.said === "ok")
                root.okAt = Date.now();
            else
                root.retryAt = Date.now() + (root.asked === "seat" ? 5000 : 20000);
        }
    }

    property var after: null
    property var fallback: null
    function shutdown(command, otherwise) {
        if (!root.canHook || !command || command.indexOf("poweroff") === -1)
            return false;
        root.fallback = otherwise;
        root.ask(command);
        return true;
    }

    readonly property bool canHook: !root.busy && !root.tried && root.hooked !== null && !Privacy.mic && !Privacy.camera
        && !Stage.gaming && !WhatsNew.pending
    property bool dark: false
    property bool tried: false
    property string armed: ""
    property bool wanted: false
    function arm() {
        root.now = Date.now();
        if (!root.canHook || pre.running)
            return;
        root.armed = "";
        pre.running = true;
    }
    function hook(command) {
        if (!root.canHook || (!pre.running && root.armed !== "ok"))
            return false;
        root.entry = root.hooked;
        root.after = command || null;
        root.fallback = command ? () => { if (root.dark) Quickshell.execDetached(command); } : null;
        root.dark = false;
        root.busy = true;
        if (pre.running)
            root.wanted = true;
        else
            root.launch();
        return true;
    }
    Process {
        id: pre
        command: ["timeout", "3", "python3", Quickshell.shellPath("night/guard.py"), "check", "off"]
        stdout: SplitParser { onRead: line => root.armed = line.trim() }
        onExited: {
            if (!root.wanted)
                return;
            root.wanted = false;
            if (root.armed === "ok")
                root.launch();
            else
                root.giveUp();
        }
    }

    property var entry: null
    function ask(command) {
        root.entry = root.hooked;
        root.dark = false;
        root.after = command;
        root.busy = true;
        gate.command = ["timeout", "10", "python3", Quickshell.shellPath("night/guard.py"), "check", "off"];
        gate.running = true;
    }
    readonly property bool showing: show.running
    function abort() {
        root.fallback = null;
        root.entry = null;
        root.wanted = false;
        if (gate.running)
            gate.running = false;
        else
            root.giveUp();
    }
    function giveUp() {
        const f = root.fallback;
        root.fallback = null;
        root.after = null;
        root.busy = false;
        root.retryAt = Date.now() + 20000;
        if (f)
            f();
    }

    property string verdict: ""
    Process {
        id: gate
        onStarted: root.verdict = ""
        stdout: SplitParser { onRead: line => root.verdict = line.trim() }
        onExited: {
            const e = root.entry;
            if (root.verdict !== "ok" || !e) {
                root.giveUp();
                return;
            }
            root.launch();
        }
    }
    function launch() {
        const e = root.entry;
        if (e.when === "power")
            root.tried = true;
        root.backUntil = 0;
        show.environment = {
            NIGHT_VIDEO: root.reels + "/" + e.id + ".mp4",
            NIGHT_LEAD: e.mode === "torch" ? Quickshell.shellPath("assets/night/hook.wav") : "",
            NIGHT_MODE: e.mode,
            NIGHT_SOFT: String(e.soft || 80),
            NIGHT_TAIL: String(e.tail || 0),
            NIGHT_SPOT: e.when === "power" ? "0.5,0.44" : "",
            NIGHT_DONE: root.marks + "/" + e.id,
            NIGHT_STOP: root.marks + "/stop",
            NIGHT_THEN: root.after ? root.after.join(" ") : ""
        };
        show.running = true;
    }
    Process {
        id: show
        command: ["setsid", "-w", "quickshell", "-p", Quickshell.shellPath("night.qml")]
        stdout: SplitParser { onRead: line => { if (line.indexOf("NIGHT dark") !== -1) root.dark = true; } }
        onExited: { if (root.entry && root.entry.when === "update") root.over = true; root.giveUp(); root.load(); }
    }
}
