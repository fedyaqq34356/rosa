pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property string tool: Quickshell.env("HOME") + "/.config/hypr/scripts/tools/rosa-lead"
    property string phase: "idle"
    property bool typed: false
    property string question: ""
    property string output: ""
    property var answer: null
    property bool shown: false
    readonly property var spot: root.phase === "show" && root.answer && root.answer.t === "spot" ? root.answer : null

    signal wantSettings(string page)
    signal said(string text)

    property var cover: [0, 0, 0, 0]

    function begin(typed) {
        if (IslandBus.locked || Dictate.busy)
            return;
        if (root.phase !== "idle") {
            const was = root.phase;
            root.cancel();
            if (was !== "show") return;
        }
        if (!Focus.screen) return;
        root.typed = typed;
        if (root.shown) clear.restart(); else root.start();
    }
    Timer { id: clear; interval: 660; onTriggered: root.start() }
    function start() {
        if (IslandBus.locked || !Focus.screen) return;
        root.output = Focus.screen.name;
        root.answer = null;
        root.question = "";
        look.command = [root.tool, "ask", root.output, Quickshell.shellDir, I18n.lang];
        look.stdinEnabled = true;
        look.running = true;
        opening.restart();
    }
    Timer {
        id: opening
        interval: 140
        onTriggered: {
            root.phase = "ask";
            if (!root.typed) {
                Dictate.begin("ask");
                if (!Dictate.busy) { root.cancel(); root.pass(Dictate.note); }
            }
        }
    }

    function pass(text) {
        if (text === "" || root.phase === "ask" || root.phase === "look") return;
        root.answer = { t: "note" };
        root.phase = "show";
        root.said(text);
        rest.interval = 2600;
        rest.restart();
    }

    function release() {
        if (clear.running || opening.running) root.typed = true;
        else if (root.phase === "ask" && !root.typed) Dictate.finish();
    }

    function ask(text) {
        const q = text.trim();
        if (root.phase !== "ask") return;
        if (q === "" || !look.running) { root.cancel(); return; }
        root.question = q;
        root.phase = "look";
        look.write(JSON.stringify({ q: q }) + "\n");
        late.restart();
    }

    function cancel() {
        clear.stop(); opening.stop(); late.stop(); rest.stop(); turn.stop();
        if (root.phase === "ask" && !root.typed) Dictate.cancel();
        look.running = false;
        find.running = false;
        root.phase = "idle";
    }

    function tell(o) {
        late.stop();
        root.answer = o;
        root.phase = "show";
        if (o.t === "none") root.said(I18n.t("lead.none"));
        else if (o.t === "keys") root.said(o.keys + "  " + o.label);
        else root.said(o.label);
        rest.interval = o.t === "none" ? 2600 : 6500;
        rest.restart();
        if (o.t === "set") {
            root.wantSettings(o.page);
            turn.restart();
        }
    }

    Process {
        id: look
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (root.phase !== "look") return;
                try { root.tell(JSON.parse(line)); } catch (e) { root.tell({ t: "none" }); }
            }
        }
        onExited: if (root.phase === "look") root.tell({ t: "none" })
    }

    Timer {
        id: turn
        interval: 900
        onTriggered: {
            find.command = [root.tool, "find", root.output, root.answer.label].concat(root.cover.map(v => v.toFixed(4)));
            find.running = true;
        }
    }
    Process {
        id: find
        stdout: SplitParser {
            onRead: line => {
                let o;
                try { o = JSON.parse(line); } catch (e) { return; }
                if (root.phase !== "show" || o.t !== "spot") return;
                root.answer = o;
                rest.interval = 6500;
                rest.restart();
            }
        }
    }

    Timer { id: rest; onTriggered: root.phase = "idle" }
    Timer { id: late; interval: 15000; onTriggered: { look.running = false; if (root.phase === "look") root.tell({ t: "none" }); } }

    Connections {
        target: Dictate
        function onAsked(text) { root.ask(text); }
        function onNoteChanged() { if (Dictate.mode === "ask") root.pass(Dictate.note); }
        function onPhaseChanged() {
            if (Dictate.phase === "idle" && root.phase === "ask" && !root.typed) root.cancel();
        }
    }
    Connections {
        target: IslandBus
        function onLockedChanged() { if (IslandBus.locked) root.cancel(); }
    }
}
