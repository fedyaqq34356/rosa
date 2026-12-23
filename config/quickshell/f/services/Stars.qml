pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property string tool: (Quickshell.env("ROSA_TOOLS") || Quickshell.env("HOME") + "/.config/hypr/scripts/tools") + "/rosa-constellation"
    property string phase: "idle"
    property bool shown: false
    property var now: []
    property var kept: []
    property var repos: ({})
    property int at: 0
    readonly property var sets: [{ name: "", windows: root.now }].concat(root.kept)
    readonly property var set: root.sets[Math.min(root.at, root.sets.length - 1)]
    readonly property bool present: root.at === 0

    signal turned()
    signal saved()

    function toggle() { if (root.phase === "idle") root.open(); else root.close(); }
    function open() {
        if (IslandBus.locked || !Focus.screen) return;
        root.now = [];
        root.kept = [];
        root.repos = ({});
        root.at = 0;
        list.fresh = [];
        list.running = false; list.running = true;
        look.running = false; look.running = true;
    }
    function close() { root.phase = "idle"; look.running = false; }
    function step(d) {
        const n = root.sets.length, to = Math.max(root.now.length ? 0 : 1, Math.min(n - 1, root.at + d));
        if (root.phase !== "sky" || to === root.at) return;
        root.at = to;
        root.turned();
        Sfx.tapAlt();
    }

    Process {
        id: look
        command: [root.tool, "now"]
        stdout: SplitParser {
            onRead: line => {
                let o;
                try { o = JSON.parse(line); } catch (e) { return; }
                if (o.now) { root.now = o.windows.slice(0, 12); return; }
                if (o.cwd) { const r = Object.assign({}, root.repos); r[o.cwd] = o; root.repos = r; }
            }
        }
    }
    onNowChanged: root.begin()
    function begin() {
        if (root.phase !== "idle" || list.running || !look.running && !root.now.length && !root.kept.length) return;
        if (!root.now.length && !root.kept.length) return;
        root.at = root.now.length ? 0 : 1;
        root.phase = "sky";
        root.turned();
    }
    Process {
        id: list
        property var fresh: []
        command: [root.tool, "list"]
        stdout: SplitParser {
            onRead: line => { try { const o = JSON.parse(line); if (o.name) list.fresh.push(o); } catch (e) {} }
        }
        onStarted: list.fresh = []
        onExited: code => {
            if (code === 15) return;
            root.kept = list.fresh.sort((a, b) => b.at - a.at);
            if (look.running && !root.now.length) wait.restart(); else root.settle();
        }
    }
    Timer { id: wait; interval: 350; onTriggered: root.settle() }
    function settle() {
        if (root.phase !== "idle") return;
        if (!root.now.length && !root.kept.length) IslandBus.failed("󰫢", I18n.t("stars.none"));
        else root.begin();
    }

    function title() {
        for (const w of root.now) if (w.cwd) return w.cwd.split("/").pop();
        return new Date().toLocaleString(Qt.locale(I18n.lang === "ru" ? "ru_RU" : "en_US"), "ddd HH:mm");
    }
    function enter() {
        if (root.phase !== "sky") return;
        if (root.present) { if (!keep.running) { keep.command = [root.tool, "save", root.title()]; keep.running = true; } return; }
        root.phase = "launch";
        away.ok = 0; away.bad = 0;
        away.command = [root.tool, "open", root.set.name];
        away.running = true;
        Sfx.tap();
    }
    function forget() {
        if (root.phase !== "sky" || root.present) return;
        const name = root.set.name;
        Quickshell.execDetached([root.tool, "forget", name]);
        const left = root.kept.filter(s => s.name !== name);
        root.kept = left;
        Sfx.tapAlt();
        if (!left.length && !root.now.length) { root.close(); return; }
        root.at = Math.max(root.now.length ? 0 : 1, Math.min(root.at, left.length));
        root.turned();
    }
    Process {
        id: keep
        stdout: SplitParser {
            onRead: line => {
                let o;
                try { o = JSON.parse(line); } catch (e) { return; }
                if (o.error) { IslandBus.failed("󰫢", I18n.t("stars.broken")); return; }
                root.kept = [o].concat(root.kept.filter(s => s.name !== o.name));
                root.saved();
                Sfx.isleOk();
            }
        }
        onExited: { list.running = false; list.running = true; }
    }
    Process {
        id: away
        property int ok: 0
        property int bad: 0
        stdout: SplitParser {
            onRead: line => {
                try { const o = JSON.parse(line); if (o.state === "failed" || o.error) away.bad++; else away.ok++; } catch (e) {}
            }
        }
        onExited: if (away.bad) IslandBus.failed("󰫢", I18n.t("stars.some").arg(away.bad))
    }
    Connections {
        target: IslandBus
        function onLockedChanged() { if (IslandBus.locked) root.close(); }
    }
}
