pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property string tool: (Quickshell.env("ROSA_TOOLS") || Quickshell.env("HOME") + "/.config/hypr/scripts/tools") + "/rosa-portal"
    property string phase: "idle"
    property bool shown: false
    property real atX: -1
    property real atY: -1
    property var inputs: []
    property string kind: ""
    property var acts: []
    property int pick: -1
    property real share: 0
    property var out: []
    property string said: ""
    readonly property bool loaded: root.inputs.length > 0
    readonly property var act: root.pick >= 0 && root.pick < root.acts.length ? root.acts[root.pick] : null
    readonly property bool isText: root.inputs.length === 2 && root.inputs[0] === "-text"

    signal swallowed()

    function toggle() {
        if (root.phase === "idle") root.open([], -1, -1); else root.close();
    }
    function open(list, x, y) {
        if (IslandBus.locked || !Focus.screen) return;
        if (job.running) { root.phase = "work"; return; }
        root.inputs = [];
        root.acts = [];
        root.kind = "";
        root.pick = -1;
        root.out = [];
        root.said = "";
        root.share = 0;
        root.atX = x;
        root.atY = y;
        if (x < 0) where.running = true; else root.phase = "open";
        if (list.length > 0) root.take(list);
        else held.running = true;
    }
    function close() { if (root.phase !== "idle") root.phase = "idle"; }

    function take(list) {
        root.inputs = list;
        root.acts = [];
        root.pick = -1;
        root.out = [];
        root.said = "";
        if (root.phase === "done") root.phase = "open";
        ask.running = false;
        ask.heard = false;
        ask.command = [root.tool, "list"].concat(list);
        ask.running = true;
    }
    function drop(urls) {
        if (job.running) return;
        const l = [];
        for (const u of urls || []) {
            const s = u.toString();
            if (s.startsWith("file://")) l.push(decodeURIComponent(s.slice(7)));
            else if (/^https?:/.test(s) && l.length === 0) { root.take([s]); return; }
        }
        if (l.length) { root.take(l.slice(0, 200)); root.swallowed(); }
    }

    Process {
        id: where
        command: ["hyprctl", "cursorpos"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = /(-?\d+), *(-?\d+)/.exec(this.text), s = Focus.screen;
                if (m && s) { root.atX = Number(m[1]) - s.x; root.atY = Number(m[2]) - s.y; }
                root.phase = "open";
            }
        }
    }
    Process {
        id: held
        command: ["sh", "-c", "t=$(wl-paste -l 2>/dev/null); case $t in *x-kde-passwordManagerHint*) exit;; *text/uri-list*) wl-paste -n -t text/uri-list;; *text/plain*) wl-paste -n -t text/plain | head -c 4000;; esac"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = this.text.trim();
                if (t === "" || root.loaded || root.phase === "idle" && !where.running) return;
                const rows = t.split(/\r?\n/);
                if (rows.every(r => /^file:\/\//.test(r))) root.take(rows.map(r => decodeURIComponent(r.slice(7))));
                else if (rows.length === 1 && /^https?:\/\/\S+$/.test(t)) root.take([t]);
                else if (rows.length === 1 && /^\/[^\0]+\.[a-z0-9]{2,5}$/i.test(t)) root.take([t]);
                else root.take(["-text", t]);
            }
        }
    }
    Process {
        id: ask
        property bool heard: false
        onStarted: ask.heard = false
        onExited: code => { if (code === 15) ask.heard = true; }
        onRunningChanged: if (!running && !ask.heard && root.phase === "open" && root.inputs.length) root.fail()
        stdout: SplitParser {
            onRead: line => {
                let o;
                try { o = JSON.parse(line); } catch (e) { return; }
                ask.heard = true;
                if (o.error) { root.inputs = []; IslandBus.failed("󰅖", I18n.t("portal.none")); return; }
                root.kind = o.kind;
                root.acts = o.acts.filter(a => a.ready);
            }
        }
    }

    function run() {
        if (!root.act || job.running || root.phase !== "open") return;
        root.share = 0;
        root.phase = "work";
        job.name = root.act.id;
        job.ok = false;
        job.command = [root.tool, "run", root.act.id].concat(root.inputs);
        job.running = true;
        root.swallowed();
        Sfx.tap();
    }
    function stop() { job.running = false; root.phase = "idle"; }

    Process {
        id: job
        property string name: ""
        property bool ok: false
        stdout: SplitParser {
            onRead: line => {
                let o;
                try { o = JSON.parse(line); } catch (e) { return; }
                if (o.p !== undefined) { root.share = Math.max(root.share, Math.min(1, o.p)); return; }
                job.ok = true;
                if (o.error) { root.fail(); return; }
                root.finish(o);
            }
        }
        onExited: if (!job.ok && root.phase === "work") root.fail()
    }
    function fail() {
        IslandBus.failed("󰅖", I18n.t("portal.broken"));
        Sfx.isleFail();
        root.phase = "idle";
    }
    function finish(o) {
        root.share = 1;
        if (!(o.out || []).length && !o.text) { IslandBus.failed("󰘕", I18n.t(job.name === "smaller" ? "portal.same" : "portal.broken")); root.phase = "idle"; return; }
        root.out = o.out || [];
        root.said = o.text || "";
        if (root.said !== "") Quickshell.execDetached(["wl-copy", "--", root.said]);
        else if (root.out.length) {
            Pocket.add(root.out.map(p => Pocket.uri(p)));
            Quickshell.execDetached(["sh", "-c", 'printf "%s\\r\\n" "$@" | wl-copy -t text/uri-list', "sh"].concat(root.out.map(p => Pocket.uri(p))));
        }
        Sfx.isleOk();
        if (root.phase === "work") { root.phase = "done"; bye.restart(); }
        else IslandBus.finished("󰄬", I18n.t("portal.ready"));
    }
    property bool hand: false
    onHandChanged: if (!root.hand && root.phase === "done") bye.restart()
    Timer { id: bye; interval: 6000; onTriggered: if (root.phase === "done") { if (root.hand) bye.restart(); else root.close(); } }

    Connections {
        target: IslandBus
        function onLockedChanged() { if (IslandBus.locked) root.close(); }
    }
}
