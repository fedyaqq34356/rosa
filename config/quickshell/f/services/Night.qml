pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string reels: root.home + "/.local/share/rosa/night"
    readonly property string marks: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/rosa-night"
    readonly property var plan: [
        { id: "fall",  from: "2026-12-22", when: "power",  mode: "torch" },
        { id: "chair", from: "2026-12-24", when: "back",   mode: "plain" },
        { id: "blind", from: "2026-12-26", when: "late",   mode: "plain" }
    ]

    property var have: []
    property var seen: ({})
    property bool stopped: true
    property bool loaded: false
    property bool busy: false
    property real now: Date.now()

    function day(ms) { return Qt.formatDate(new Date(ms), "yyyy-MM-dd"); }
    readonly property var next: root.pick(false)
    readonly property var hooked: root.pick(true)
    function pick(power) {
        if (!root.loaded || root.stopped)
            return null;
        const today = root.day(root.now);
        for (const k in root.seen)
            if (root.day(root.seen[k]) === today)
                return null;
        for (const e of root.plan)
            if ((e.when === "power") === power && root.have.indexOf(e.id) !== -1 && !root.seen[e.id] && today >= e.from)
                return e;
        return null;
    }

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
                if (first && up < 600 && alive > 0 && Date.now() - alive > 600000)
                    root.came(alive);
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

    property real backUntil: 0
    function daylight(a, b) {
        if (b - a > 86400000)
            return true;
        for (let t = a; t <= b; t += 300000) {
            const d = new Date(t), h = d.getHours() + d.getMinutes() / 60;
            if (h >= 9 && h <= 15.5)
                return true;
        }
        return false;
    }
    function came(since) {
        if (root.daylight(since, Date.now()))
            root.backUntil = Date.now() + 300000;
    }
    property real goneAt: 0
    IdleMonitor {
        enabled: root.next !== null && root.next.when === "back"
        timeout: 600
        respectInhibitors: false
        onIsIdleChanged: {
            if (isIdle)
                root.goneAt = Date.now() - 600000;
            else if (root.goneAt > 0) {
                root.came(root.goneAt);
                root.goneAt = 0;
            }
        }
    }

    property int present: 0
    readonly property int need: 200
    IdleMonitor {
        enabled: root.next !== null
        timeout: 45
        respectInhibitors: false
        onIsIdleChanged: if (isIdle) root.present = 0
    }
    IdleMonitor {
        id: breath
        enabled: root.next !== null
        timeout: 3
        respectInhibitors: false
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.loaded && !root.stopped && root.have.length > 0
        triggeredOnStart: true
        onTriggered: { root.now = Date.now(); if (!state.running) alive.running = true; }
    }

    property bool due: false
    Timer {
        interval: 1000
        repeat: true
        running: root.next !== null && !root.busy
        onTriggered: {
            const e = root.next;
            if (e.when === "back") {
                if (Date.now() < root.backUntil && root.quiet && !gate.running)
                    root.ask(null);
                return;
            }
            if (!root.quiet) {
                root.present = Math.min(root.present, root.need - 30);
                return;
            }
            root.present++;
            if (root.present < root.need)
                return;
            if (e.when === "late" && new Date().getHours() < 21)
                return;
            if (!root.due && root.present % 60 === 0)
                root.due = Math.random() < 1 / 40;
            if (root.due && breath.isIdle && !gate.running)
                root.ask(null);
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
    function ask(command, power) {
        root.entry = command || power ? root.hooked : root.next;
        root.dark = false;
        root.after = command;
        root.busy = true;
        gate.command = ["timeout", "10", "python3", Quickshell.shellPath("night/guard.py"), "check", command || power ? "off" : "free"];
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
        root.present = root.need - 20;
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
        root.due = false;
        root.backUntil = 0;
        show.environment = {
            NIGHT_VIDEO: root.reels + "/" + e.id + ".mp4",
            NIGHT_LEAD: e.mode === "torch" ? Quickshell.shellPath("assets/night/hook.wav") : "",
            NIGHT_MODE: e.mode,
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
        onExited: { root.giveUp(); root.load(); }
    }
}
