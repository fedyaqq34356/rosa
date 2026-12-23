pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland
import QtQuick
import "root:/services"

Singleton {
    id: root

    property string phase: "idle"
    property string feed: ""
    property bool dry: false
    property string mode: "text"
    property var made: null
    signal reminded(var item)
    signal asked(string text)
    property bool drop: false
    property real level: 0
    property string note: ""
    property bool preparing: false
    property bool got: false
    property bool shown: false
    property string lastText: ""
    property string lastWindow: ""
    property double lastAt: 0
    property double quietUntil: 0

    readonly property bool busy: root.phase !== "idle"
    function hushed() { return root.busy || Date.now() < root.quietUntil; }

    readonly property string dir: Quickshell.env("HOME") + "/.config/hypr/scripts/hear"
    readonly property var mic: Pipewire.defaultAudioSource
    PwObjectTracker { objects: root.mic ? [root.mic] : [] }

    signal part(string sure, string tail)
    signal done(string text)

    function tell(key) { root.note = ""; root.note = I18n.t(key); fadeNote.restart(); }

    function remind() { if (root.phase === "listen") root.finish(); else root.begin("remind"); }

    function begin(mode) {
        if (root.busy || root.preparing || IslandBus.locked)
            return;
        root.mode = mode === "remind" || mode === "ask" ? mode : "text";
        if (root.feed === "" && root.mic && root.mic.audio && root.mic.audio.muted) {
            root.tell("dict.muted");
            return;
        }
        root.note = "";
        root.drop = false;
        root.got = false;
        root.level = 0;
        root.phase = "listen";
        proc.stdinEnabled = true;
        proc.running = true;
    }

    function finish() {
        if (root.phase !== "listen")
            return;
        root.phase = "think";
        root.level = 0;
        proc.stdinEnabled = false;
        stuck.restart();
    }

    function cancel() {
        if (!root.busy)
            return;
        root.drop = true;
        root.level = 0;
        root.phase = "idle";
        proc.running = false;
    }

    Connections {
        target: IslandBus
        function onLockedChanged() { if (IslandBus.locked) root.cancel(); }
    }

    function toggle() { if (root.phase === "listen") root.finish(); else root.begin(); }

    function deliver(text) {
        if (IslandBus.locked) { root.cancel(); return; }
        root.got = true;
        if (root.mode === "ask") {
            root.phase = "sent";
            rest.restart();
            root.asked(text);
            return;
        }
        if (root.mode === "remind") {
            root.made = root.dry ? { title: text, at: Date.now() + 86400000 } : Reminders.hear(text);
            root.phase = "sent";
            rest.restart();
            root.reminded(root.made);
            return;
        }
        root.lastText = text;
        root.done(text);
        if (root.dry) { root.phase = "sent"; rest.restart(); return; }
        put.text = text;
        put.running = true;
    }

    Timer { id: fadeNote; interval: 2600; onTriggered: root.note = "" }
    Timer { id: rest; interval: root.mode === "remind" ? 1500 : 420; onTriggered: root.phase = "idle" }
    Timer { id: stuck; interval: 9000; onTriggered: if (root.phase === "think") { root.cancel(); root.tell("dict.none"); } }

    Process {
        id: proc
        stdinEnabled: true
        command: ["bash", "-c",
            'H=$HOME/.cache/rosa-speech; M=$H/models; [ -x "$H/rosa-hear" ] && [ -s "$M/ggml-parakeet-tdt-0.6b-v3-q8_0.bin" ] && [ -s "$M/ggml-silero-v6.2.0.bin" ] || exit 9; '
            + 'F=$1; { if [ -n "$F" ]; then python3 "$H/feed.py" "$F" & else pw-record -P "{ node.name=rosa-dictate media.name=rosa-dictate }" --rate 16000 --channels 1 --format s16 --raw - & fi; r=$!; '
            + 'read -r _; sleep 0.18; kill -TERM $r 2>/dev/null; wait $r; } 2>/dev/null | "$H/rosa-hear" --hold --levels --every 0.35 --model "$M/ggml-parakeet-tdt-0.6b-v3-q8_0.bin" --vad "$M/ggml-silero-v6.2.0.bin" 2>/dev/null',
            "sh", root.feed]
        stdout: SplitParser {
            onRead: line => {
                if (root.drop || !root.busy)
                    return;
                let o;
                try { o = JSON.parse(line); } catch (e) { return; }
                if (o.t === "lvl") { if (root.phase === "listen") root.level = o.v; }
                else if (o.t === "part") root.part(o.sure, o.tail);
                else if (o.t === "final" && o.text !== "") root.deliver(o.text);
            }
        }
        onExited: code => {
            stuck.stop();
            if (root.drop || !root.busy || root.got)
                return;
            root.phase = "idle";
            if (code === 9) { root.preparing = true; inst.running = true; }
            else root.tell("dict.none");
        }
    }

    Process {
        id: put
        property string text: ""
        property string answer: ""
        command: [root.dir + "/rosa-paste"]
        stdinEnabled: true
        onStarted: {
            put.answer = "";
            const now = Date.now(), here = ToplevelManager.activeToplevel?.appId ?? "";
            const glue = now - root.lastAt < 60000 && here === root.lastWindow ? " " : "";
            root.lastAt = now;
            root.lastWindow = here;
            put.write(glue + put.text);
            put.stdinEnabled = false;
        }
        stdout: SplitParser {
            onRead: line => {
                put.answer = line;
                root.quietUntil = Date.now() + 2500;
                root.phase = "sent";
                rest.restart();
                if (line === "keep") root.tell("dict.keep");
            }
        }
        onExited: {
            put.stdinEnabled = true;
            if (put.answer === "") { root.phase = "idle"; root.tell("dict.keep"); }
        }
    }

    Process {
        id: inst
        property bool failed: false
        command: [Hear.setup]
        onStarted: inst.failed = false
        stdout: SplitParser {
            onRead: line => {
                fadeNote.stop();
                if (line.startsWith("load ")) root.note = I18n.t("hear.load").replace("%1", line.slice(5));
                else if (line === "build") root.note = I18n.t("hear.build");
                else if (line.startsWith("fail ")) { inst.failed = true; root.note = I18n.t("hear.fail").replace("%1", line.slice(5)); fadeNote.restart(); }
            }
        }
        onExited: code => {
            root.preparing = false;
            if (code === 0) root.tell("dict.ready");
            else if (!inst.failed) { root.note = I18n.t("hear.fail").replace("%1", "rosa-hear-setup"); fadeNote.restart(); }
        }
    }
}
