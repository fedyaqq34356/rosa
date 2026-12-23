pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import "root:/services"

Singleton {
    id: root

    property bool on: false
    property bool shown: false
    property string feed: ""
    property bool ready: false
    property string trouble: ""

    readonly property int span: 120000
    property var log: []
    function keep(id, text) {
        if (text === "") return;
        const now = Date.now();
        root.log = root.log.filter(o => now - o.at < root.span).concat([{ at: now, text: text }]);
    }
    Timer {
        interval: 5000
        repeat: true
        running: root.log.length > 0 && !root.recall
        onTriggered: {
            const now = Date.now(), left = root.log.filter(o => now - o.at < root.span);
            if (left.length !== root.log.length) root.log = left;
        }
    }
    property bool recall: false
    property bool recallShown: false

    readonly property string home: Quickshell.env("HOME") + "/.cache/rosa-speech"
    readonly property string sink: Pipewire.defaultAudioSink && Pipewire.defaultAudioSink.name ? Pipewire.defaultAudioSink.name : ""

    property string step: ""
    property string arg: ""
    readonly property string stage: root.step === "" ? "" : I18n.t(root.step).replace("%1", root.arg)
    readonly property string setup: Quickshell.env("HOME") + "/.config/hypr/scripts/hear/rosa-hear-setup"

    signal part(int id, string sure, string tail)
    signal done(int id, string text)

    function toggle() { root.on = !root.on; }

    readonly property var cmd: ["bash", "-c",
        'if [ -n "$3" ]; then exec setpriv --pdeathsig TERM python3 "$1/feed.py" "$3"; '
        + 'else exec setpriv --pdeathsig TERM pw-record --target "$2" -P "{ stream.capture.sink=true node.name=rosa-hear media.name=rosa-hear }" '
        + '--rate 16000 --channels 1 --format s16 --raw -; fi 2>/dev/null '
        + '| exec setpriv --pdeathsig TERM "$1/rosa-hear" --model "$1/models/ggml-parakeet-tdt-0.6b-v3-q8_0.bin" --vad "$1/models/ggml-silero-v6.2.0.bin"',
        "sh", root.home, root.sink, root.feed]

    onOnChanged: {
        root.trouble = "";
        root.step = "";
        root.ready = false;
        if (!root.on) { proc.running = false; inst.running = false; return; }
        if (root.feed !== "") proc.running = true;
        else inst.running = true;
    }

    Process {
        id: inst
        command: [root.setup]
        stdout: SplitParser {
            onRead: line => {
                if (line.startsWith("load ")) { root.arg = line.slice(5); root.step = "hear.load"; }
                else if (line === "build") root.step = "hear.build";
                else if (line.startsWith("fail ")) { root.trouble = line.slice(5); root.arg = root.trouble; root.step = "hear.fail"; }
            }
        }
        onExited: code => {
            if (!root.on) return;
            if (code === 0) { root.step = ""; proc.running = true; return; }
            if (root.trouble === "") { root.trouble = "setup"; root.arg = "rosa-hear-setup"; root.step = "hear.fail"; }
            root.on = false;
        }
    }
    onSinkChanged: if (proc.running && root.feed === "") { proc.running = false; again.restart(); }

    Timer {
        id: again
        interval: 400
        onTriggered: proc.running = root.on
    }

    Process {
        id: proc
        command: root.cmd
        stdout: SplitParser {
            onRead: line => {
                let o;
                try { o = JSON.parse(line); } catch (e) { return; }
                if (o.t === "part") root.part(o.id, o.sure, o.tail);
                else if (o.t === "final") { root.keep(o.id, o.text); root.done(o.id, o.text); }
                else if (o.t === "ready") root.ready = true;
                else if (o.t === "error") root.trouble = o.what;
            }
        }
        onExited: if (root.on && root.feed === "" && !again.running && root.trouble === "") again.restart();
    }
}
