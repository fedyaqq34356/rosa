pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    property string mode: "idle"
    property string aim: "mouse"
    property bool shown: false
    property string last: "light"
    property string output: ""
    property real x: 0
    property real y: 0
    property bool placed: false
    property var pane: null
    readonly property string shot: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/rosa-ink.png"
    property bool dry: false
    signal again()

    function start(mode, aim) {
        if (IslandBus.locked || !Focus.screen) return;
        if (root.output !== Focus.screen.name || root.mode !== "find" && root.mode !== "stage") root.placed = false;
        root.output = Focus.screen.name;
        root.pane = null;
        root.aim = aim;
        root.last = mode === "pick" ? "pick" : "light";
        root.mode = mode;
        if (aim === "window") root.look();
    }
    function find() {
        if (root.mode === "find") {
            root.aim = root.aim === "mouse" ? "window" : "mouse";
            if (root.aim === "window") root.look();
            root.again();
            return;
        }
        if (root.mode === "idle") root.start("find", "mouse");
    }
    function stage() {
        if (root.mode !== "stage") { if (root.mode === "idle" || root.mode === "find") root.start("stage", "mouse"); return; }
        if (root.aim === "mouse") { root.aim = "window"; root.look(true); }
        else root.stop();
    }
    function pick() {
        if (root.mode === "pick") { root.stop(); return; }
        if (root.mode !== "idle" || IslandBus.locked || !Focus.screen || snap.running) return;
        root.output = Focus.screen.name;
        snap.command = ["sh", "-c", 'umask 077; exec grim -l 1 -o "$1" "$2"', "sh", root.output, root.shot];
        snap.running = true;
    }
    function stop() {
        const was = root.mode;
        root.mode = "idle";
        if (was === "pick") Quickshell.execDetached(["rm", "-f", root.shot]);
    }
    function took(hex) {
        root.stop();
        Quickshell.execDetached(["wl-copy", "--", hex]);
        IslandBus.finished("󰈊", hex);
    }

    function look(byKey) {
        Wins.fetch(list => {
            const t = Hyprland.activeToplevel, s = Quickshell.screens.find(o => o.name === root.output);
            const a = t ? ("" + t.address).replace(/^0x/, "") : "";
            const w = list.find(o => ("" + o.address).replace(/^0x/, "") === a);
            if (w && s && "" + w.workspace.id === Wins.activeWs) root.pane = Qt.rect(w.at[0] - s.x, w.at[1] - s.y, w.size[0], w.size[1]);
            else {
                root.pane = null;
                if (root.aim !== "window") return;
                if (byKey === true && root.mode === "stage") root.stop();
                else root.aim = "mouse";
            }
        });
    }
    Connections {
        target: Hyprland
        enabled: root.aim === "window" && root.mode !== "idle"
        function onRawEvent(e) { if (/^(workspacev2|movewindowv2|openwindow|closewindow|changefloatingmode|fullscreen|activewindowv2)$/.test(e.name)) settle.restart(); }
    }
    Timer { id: settle; interval: 80; onTriggered: if (root.mode !== "idle") root.look() }

    Process {
        id: snap
        onExited: code => { if (code === 0) root.start("pick", "mouse"); else IslandBus.failed("󰈊", I18n.t("beam.broken")); }
    }

    Process {
        id: eye
        running: !root.dry && (root.mode === "find" || root.mode === "stage")
        command: ["python3", "-uc", "import os,socket,time\np=os.environ['XDG_RUNTIME_DIR']+'/hypr/'+os.environ['HYPRLAND_INSTANCE_SIGNATURE']+'/.socket.sock'\nl=b'';n=0\nwhile 1:\n  s=socket.socket(socket.AF_UNIX);s.connect(p);s.sendall(b'cursorpos');r=s.recv(64);s.close()\n  n+=1\n  if r!=l or n>20: print(r.decode(),flush=True);l=r;n=0\n  time.sleep(1/90)"]
        stdout: SplitParser {
            onRead: line => {
                const m = /(-?\d+), *(-?\d+)/.exec(line), s = Quickshell.screens.find(o => o.name === root.output);
                if (!m || !s) return;
                root.x = Number(m[1]) - s.x;
                root.y = Number(m[2]) - s.y;
                root.placed = true;
            }
        }
        onExited: code => { if (code !== 15 && (root.mode === "find" || root.mode === "stage")) { root.stop(); IslandBus.failed("󰈊", I18n.t("beam.broken")); } }
    }
    Connections { target: IslandBus; function onLockedChanged() { if (IslandBus.locked) root.stop(); } }
}
