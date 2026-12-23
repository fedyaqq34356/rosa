pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property string tools: Quickshell.env("ROSA_TOOLS") || Quickshell.env("HOME") + "/.config/hypr/scripts/tools"
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property string full: root.dir + "/rosa-gaze-full.png"
    readonly property string cut: root.dir + "/rosa-gaze.png"

    property string phase: "idle"
    property string kind: "look"
    property bool shown: false
    property string output: ""
    property real scale: 1
    property rect area: Qt.rect(0, 0, 0, 0)
    property string text: ""
    property string lang: ""
    property var fact: null
    property string note: ""
    property var blocks: []
    property bool taught: true
    property string under: ""

    signal watchAt(var area)

    property string queued: ""
    onShownChanged: if (!root.shown && root.queued !== "") clear.restart()
    Timer { id: clear; interval: 60; onTriggered: { const k = root.queued; root.queued = ""; if (k !== "") root.begin(k); } }
    function begin(kind) {
        if (IslandBus.locked || !Focus.screen) return;
        if (root.phase !== "idle") {
            const same = root.kind === kind;
            root.cancel();
            if (same) return;
        }
        if (root.shown) { root.queued = root.queued === kind ? "" : kind; return; }
        root.kind = kind;
        root.output = Focus.screen.name;
        const mon = Hyprland.monitorFor(Focus.screen), top = Hyprland.activeToplevel;
        root.scale = mon && mon.scale > 0 ? mon.scale : Focus.screen.devicePixelRatio;
        root.under = top ? ("" + top.address).replace(/^0x/, "") : "";
        root.text = ""; root.lang = ""; root.note = "";
        root.fact = null;
        root.blocks = [];
        shoot.command = ["sh", "-c", 'umask 077; exec grim -l 1 -o "$1" "$2"', "sh", root.output, root.full];
        shoot.running = true;
    }

    function take(x, y, w, h) {
        if (root.phase !== "draw") return;
        if (w < 14 || h < 10) { root.cancel(); return; }
        root.area = Qt.rect(x, y, w, h);
        if (root.kind === "watch") {
            root.watchAt(root.area);
            root.cancel();
            return;
        }
        root.phase = "read";
        const k = root.scale;
        read.command = ["sh", "-c", 'umask 077; magick "$1" -crop "$2" +repage "$3" && rm -f "$1" && exec "$4" "$3"', "sh", root.full,
            Math.round(w * k) + "x" + Math.round(h * k) + "+" + Math.round(x * k) + "+" + Math.round(y * k), root.cut, root.tools + "/rosa-glance"];
        read.running = true;
        late.restart();
    }

    function cancel() {
        shoot.running = false;
        read.running = false;
        weave.running = false;
        late.stop(); rest.stop();
        root.phase = "idle";
        root.wipe();
    }
    function wipe() { Quickshell.execDetached(["rm", "-f", root.full, root.cut]); }
    function fail(key) {
        root.cancel();
        IslandBus.failed("󰈈", I18n.t(key));
    }

    Process {
        id: shoot
        onExited: code => {
            if (code === 15) { root.wipe(); return; }
            if (code !== 0) { root.fail("gaze.broken"); return; }
            root.phase = "draw";
        }
    }

    Process {
        id: read
        stdout: SplitParser {
            onRead: line => {
                if (root.phase !== "read") return;
                let o;
                try { o = JSON.parse(line); } catch (e) { return; }
                if (o.error) { root.fail("gaze.broken"); return; }
                root.text = (o.text || "").trim();
                root.lang = o.lang || "other";
                if (root.text === "") { root.fail("lt.none"); return; }
                if (root.kind === "tongue") { root.weaveNow(o.lines); return; }
                root.fact = o.best >= 0 ? o.facts[o.best] : null;
                if (root.fact && root.fact.kind === "price") rate.ask();
                root.show();
            }
        }
        onExited: code => { if (root.phase === "read" && code !== 15 && root.text === "") root.fail("gaze.broken"); }
    }

    function show() {
        late.stop();
        root.phase = "show";
        rest.restart();
    }
    property bool held: false
    onHeldChanged: if (root.phase === "show") { if (root.held) rest.stop(); else rest.restart(); }
    Timer { id: rest; interval: root.kind === "tongue" ? 90000 : 9000; onTriggered: if (!root.held) root.cancel() }
    Timer { id: late; interval: 40000; onTriggered: root.fail("gaze.broken") }

    readonly property string home: root.lang === "en" && I18n.lang === "en" ? "USD" : "UAH"
    Process {
        id: rate
        function ask() {
            const f = root.fact;
            const to = f.currency === root.home ? "USD" : root.home;
            rate.command = ["python3", root.tools + "/convert.py", f.amount + " " + f.currency.toLowerCase() + " to " + to.toLowerCase()];
            rate.running = true;
        }
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const o = JSON.parse(this.text);
                    if (o.result) root.note = o.result + " " + (o.toSym || o.to || "");
                } catch (e) {}
            }
        }
    }

    readonly property string into: root.lang === I18n.lang ? (I18n.lang === "ru" ? "en" : "ru") : I18n.lang
    function weaveNow(lines) {
        weave.heard = false;
        weave.input = JSON.stringify(lines);
        weave.command = [root.tools + "/rosa-weave", root.cut];
        weave.stdinEnabled = true;
        weave.running = true;
    }
    Process {
        id: weave
        property string input: ""
        stdinEnabled: true
        property bool heard: false
        onRunningChanged: if (!running && !weave.heard && root.phase === "read" && root.kind === "tongue") root.fail("gaze.broken")
        onStarted: { weave.write(weave.input); weave.stdinEnabled = false; }
        stdout: SplitParser {
            onRead: line => {
                let o;
                try { o = JSON.parse(line); } catch (e) { return; }
                weave.heard = true;
                if (root.phase !== "read") return;
                if (o.error || !o.blocks.length) { root.fail("gaze.broken"); return; }
                root.blocks = o.blocks;
                root.translate();
            }
        }
    }

    property int ticket: 0
    function translate() {
        root.ticket++;
        const ask = { id: root.ticket, to: root.into, lines: root.blocks.map(b => b.text) };
        if (["ru", "uk", "en"].indexOf(root.lang) >= 0) ask.from = root.lang;
        tongue.pending = JSON.stringify(ask) + "\n";
        if (tongue.ready) tongue.push(); else tongue.running = true;
        sleep.restart();
    }
    Process {
        id: tongue
        property bool ready: false
        property string pending: ""
        function push() { if (tongue.pending !== "") { tongue.write(tongue.pending); tongue.pending = ""; } }
        command: ["nice", "-n", "5", root.tools + "/rosa-tongue"]
        stdinEnabled: true
        onRunningChanged: if (!tongue.running) tongue.ready = false
        stdout: SplitParser {
            onRead: line => {
                let o;
                try { o = JSON.parse(line); } catch (e) { return; }
                if (o.ready) { tongue.ready = true; tongue.push(); return; }
                if (o.error) {
                    if (root.phase !== "read") return;
                    if (o.need || /setup|model|missing/.test(o.error)) { root.taught = false; root.cancel(); root.learn(); }
                    else root.fail("gaze.broken");
                    return;
                }
                if (o.id !== root.ticket || root.phase !== "read") return;
                root.blocks = root.blocks.map((b, i) => Object.assign({}, b, { said: o.lines[i] || b.text }));
                root.show();
            }
        }
        onExited: if (root.phase === "read" && root.kind === "tongue" && root.taught) root.fail("gaze.broken")
    }
    Timer { id: sleep; interval: 120000; onTriggered: tongue.running = false }

    property bool learning: false
    property int loaded: 0
    function learn() {
        if (root.learning) return;
        root.learning = true;
        root.loaded = 0;
        IslandBus.finished("󰗊", I18n.t("tongue.load"));
        setup.running = true;
    }
    Process {
        id: setup
        command: [root.tools + "/rosa-tongue-setup"]
        stdout: SplitParser {
            onRead: line => {
                const m = /^load (\d+)/.exec(line);
                if (m) root.loaded = Number(m[1]);
                else if (line.trim() === "ok") { root.taught = true; IslandBus.finished("󰗊", I18n.t("tongue.ready")); }
                else if (/^fail/.test(line)) IslandBus.failed("󰗊", I18n.t("tongue.fail"));
            }
        }
        onExited: root.learning = false
    }

    function copy(t) {
        Quickshell.execDetached(["wl-copy", "--", t]);
        IslandBus.finished("󰆏", I18n.t("lt.copied"));
        Sfx.isleOk();
    }
    function open(u) { Quickshell.execDetached(["xdg-open", u]); }

    function act() {
        const f = root.fact;
        if (!f) root.copy(root.text);
        else if (f.kind === "date" && !f.past) {
            Reminders.put(f.title || root.text.split("\n")[0], f.at);
            IslandBus.finished("󰃰", I18n.t("gaze.kept"));
            Sfx.isleOk();
        }
        else if (f.kind === "address") root.open("https://www.google.com/maps/search/?api=1&query=" + encodeURIComponent(f.text));
        else if (f.kind === "error") root.open("https://www.google.com/search?q=" + encodeURIComponent(f.query || f.text));
        else if (f.kind === "url") root.open(/^[a-z]+:\/\//i.test(f.text) ? f.text : "https://" + f.text);
        else if (f.kind === "email") root.open("mailto:" + f.text);
        else if (f.kind === "track") root.open("https://t.17track.net/en#nums=" + encodeURIComponent(f.text.replace(/\s/g, "")));
        else if (f.kind === "math") root.copy(String(f.value));
        else if (f.kind === "price" && root.note !== "") root.copy(root.note);
        else root.copy(f.text);
        root.cancel();
    }

    function toTongue() {
        if (root.phase !== "show") return;
        root.kind = "tongue";
        root.text = "";
        root.phase = "read";
        late.restart();
        read.command = [root.tools + "/rosa-glance", root.cut];
        read.running = true;
    }

    Connections {
        target: IslandBus
        function onLockedChanged() { if (IslandBus.locked) root.cancel(); }
    }
    Connections {
        target: Hyprland
        enabled: root.phase === "show"
        function onRawEvent(e) { if (e.name === "workspace" || e.name === "activewindowv2" && root.kind === "tongue" && e.data !== "" && e.data !== root.under) root.cancel(); }
    }
}
