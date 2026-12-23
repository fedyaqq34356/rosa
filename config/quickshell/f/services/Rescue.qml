pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property string tool: Quickshell.env("HOME") + "/.config/hypr/scripts/tools/rosa-rescue"
    property bool armed: false
    property bool watching: root.armed && Prefs.rescue

    property real spare: 1
    property real swapSpare: 1
    property real totalGb: 0
    property real squeeze: 0
    readonly property bool danger: root.spare < 0.10 && (root.swapSpare < 0.35 || root.squeeze > 12)
    readonly property bool calm: root.spare > 0.16 && root.squeeze < 4

    readonly property real water: root.shown ? (root.phase === "ask" ? 0.86 : 0.45)
        : !root.watching ? 0 : Math.max(0, Math.min(0.8, (0.22 - root.spare) / 0.2))

    property var culprit: null
    property string phase: ""
    readonly property bool shown: root.phase !== "" && root.culprit !== null
    property var frozen: []
    property double quietUntil: 0
    readonly property bool canFreeze: root.culprit !== null && root.culprit.windows.length > 0

    readonly property string appName: {
        if (!root.culprit) return "";
        const e = DesktopEntries.heuristicLookup(root.culprit.app);
        return e && e.name ? e.name : root.culprit.app;
    }
    readonly property string appIcon: {
        if (!root.culprit) return "";
        const e = DesktopEntries.heuristicLookup(root.culprit.app);
        return Quickshell.iconPath(e && e.icon ? e.icon : root.culprit.app, true);
    }
    readonly property string weight: root.gb((root.culprit ? root.culprit.kb : 0) / 1048576)
    function gb(v) {
        const s = v >= 10 ? v.toFixed(0) : v.toFixed(1);
        return (I18n.lang === "en" ? s : s.replace(".", ",")) + " " + I18n.t("rescue.gb");
    }

    function read(text) {
        const row = k => { const m = text.match(new RegExp("^" + k + ":\\s+(\\d+)", "m")); return m ? Number(m[1]) : 0; };
        const all = row("MemTotal");
        if (all <= 0) return;
        root.totalGb = all / 1048576;
        root.spare = row("MemAvailable") / all;
        const swap = row("SwapTotal");
        root.swapSpare = swap > 0 ? row("SwapFree") / swap : 0;
        root.judge();
    }

    function judge() {
        if (root.danger && Date.now() > root.quietUntil && !ask.running && !stop.running && !(root.phase === "frozen" && fold.running))
            ask.running = true;
        else if (root.phase === "ask" && root.calm)
            root.rest();
    }

    FileView { id: mem; path: "/proc/meminfo"; onLoaded: root.read(mem.text()) }
    FileView {
        id: psi
        path: "/proc/pressure/memory"
        printErrors: false
        onLoaded: { const m = psi.text().match(/some avg10=([\d.]+)/); root.squeeze = m ? Number(m[1]) : 0; }
    }
    Timer {
        interval: root.spare < 0.2 ? 2000 : 6000
        running: root.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: { psi.reload(); mem.reload(); }
    }
    onWatchingChanged: if (!root.watching && root.phase === "ask") root.rest()

    Process {
        id: ask
        command: [root.tool, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = [];
                try { list = JSON.parse(this.text); } catch (e) { return; }
                if (stop.running || (root.phase === "frozen" && fold.running))
                    return;
                if (list.length === 0 || list[0].kb < 1048576) {
                    if (root.phase === "ask") root.rest();
                    return;
                }
                const same = root.phase === "ask" ? list.find(x => x.pid === root.culprit.pid) : null;
                root.culprit = same ?? list[0];
                root.phase = "ask";
            }
        }
    }

    readonly property string active: Wins.active
    function owner(addr) { return addr === "" ? null : (root.frozen.find(f => f.windows.some(w => Wins.clean(w) === addr)) ?? null); }
    function rest() {
        const f = root.owner(root.active);
        if (f) { root.culprit = f; root.phase = "frozen"; }
        else root.phase = "";
    }
    onActiveChanged: if (root.phase === "frozen" && !fold.running) root.rest()

    function later() { root.rest(); root.quietUntil = Date.now() + 180000; }

    function freeze() {
        if (root.phase !== "ask" || !root.canFreeze || stop.running) return;
        stop.who = root.culprit;
        stop.command = [root.tool, "freeze", String(root.culprit.pid)];
        stop.running = true;
    }
    Process {
        id: stop
        property var who: null
        stdout: StdioCollector {
            onStreamFinished: {
                if (this.text.trim() !== "ok") { root.later(); return; }
                const f = { pid: stop.who.pid, app: stop.who.app, windows: stop.who.windows, kb: stop.who.kb, at: Date.now() };
                root.frozen = root.frozen.concat([f]);
                root.culprit = f;
                root.phase = "frozen";
                root.quietUntil = Date.now() + 60000;
                fold.restart();
                let code = 'ROSA_ICE = ' + root.frozen.length + ' if ROSA_ANR == nil then ROSA_ANR = hl.get_config("misc.enable_anr_dialog") end hl.config({ misc = { enable_anr_dialog = false } }) ';
                for (const a of f.windows)
                    code += ';' + Wins.fade(a, 0.45) + '() ';
                Wins.run(code);
            }
        }
    }
    Timer { id: fold; interval: 6000; onTriggered: if (root.phase === "frozen") root.rest() }

    function thaw(who) {
        const f = who ?? root.culprit;
        if (!f || !root.frozen.some(x => x.pid === f.pid)) return;
        Quickshell.execDetached([root.tool, "thaw", String(f.pid)]);
        root.frozen = root.frozen.filter(x => x.pid !== f.pid);
        root.warm(f.windows);
        if (root.phase === "frozen" && root.culprit && root.culprit.pid === f.pid) { fold.stop(); root.phase = ""; }
        root.quietUntil = Math.max(root.quietUntil, Date.now() + 20000);
    }
    function warm(windows) {
        let code = 'ROSA_ICE = ' + root.frozen.length + ' ';
        for (const a of windows)
            code += ';' + Wins.fade(a, 1) + '() ';
        Wins.run(code + ';hl.timer(function() if ROSA_ICE == 0 and ROSA_ANR ~= nil then hl.config({ misc = { enable_anr_dialog = ROSA_ANR } }) ROSA_ANR = nil end end, { timeout = 4000, type = "oneshot" })');
    }

    function close() {
        const c = root.culprit;
        if (!c) return;
        if (c.windows.length > 0)
            for (const a of c.windows)
                Wins.lua('hl.dsp.window.close({ window = "address:' + Wins.clean(a) + '" })');
        else
            Quickshell.execDetached([root.tool, "quit", String(c.pid)]);
        root.rest();
        root.quietUntil = Date.now() + 15000;
    }

    onArmedChanged: if (root.armed) wake.running = true
    Process {
        id: wake
        command: [root.tool, "thaw"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = [];
                try { list = JSON.parse(this.text); } catch (e) { return; }
                if (list.length > 0) root.warm(list);
            }
        }
    }

    Connections {
        target: Hyprland
        enabled: root.frozen.length > 0
        function onRawEvent(e) {
            if (e.name !== "activewindowv2" && e.name !== "closewindow") return;
            const f = root.owner(Wins.clean(e.data));
            if (f && (e.name === "closewindow" || Date.now() - f.at > 1200))
                root.thaw(f);
        }
    }
}
