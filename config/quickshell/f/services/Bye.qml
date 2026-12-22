pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Singleton {
    id: root

    property bool shown: false
    property var pending: null
    property bool demo: false
    property string lead: ""
    property var screenOverride: null

    property alias ms: clockRun.ms
    readonly property int total: 3000

    function run(command) {
        if (root.shown || Night.showing)
            return;
        if (Night.busy) {
            Night.abort();
            root.farewell(command);
            return;
        }
        if (Night.shutdown(command, () => root.farewell(command)))
            return;
        root.farewell(command);
    }

    function farewell(command) {
        root.pending = command;
        root.demo = false;
        root.start();
    }

    function start() {
        root.lead = root.screenOverride ? root.screenOverride.name
                  : Focus.screen ? Focus.screen.name : "";
        IslandBus.watch += 1;
        root.ms = 0;
        root.ready = false;
        root.shown = true;
        wait.restart();
    }

    property bool ready: false
    function go() {
        if (!root.shown || root.ready)
            return;
        wait.stop();
        root.ready = true;
        clockRun.start();
        late.restart();
    }

    Timer {
        id: wait
        interval: 300
        onTriggered: root.go()
    }

    function finish() {
        clockRun.stop();
        late.stop();
        wait.stop();
        root.ready = false;
        if (root.shown)
            IslandBus.watch = Math.max(0, IslandBus.watch - 1);
        root.shown = false;
        root.ms = 0;
    }

    function ease(a, b) {
        const x = Math.max(0, Math.min(1, (root.ms - a) / (b - a)));
        return x * x * x * (x * (x * 6 - 15) + 10);
    }
    function mix(a, b, t) { return a + (b - a) * t; }

    function bump(a, b) { return Math.sin(Math.PI * root.ease(a, b)); }

    readonly property real fold:    root.ease(0, 1300)
    readonly property real curl:    root.ease(0, 1050)
    readonly property real shotOut: root.ease(1450, 2250)
    readonly property real textIn:  root.ease(1100, 1700)
    readonly property real textOut: root.ease(2150, 2600)
    readonly property real drop:    root.ease(2150, 2920)

    readonly property string title: {
        const h = new Date().getHours();
        const night = h >= 21 || h < 5;
        if (Prefs.language === "ru")
            return night ? "Спокойной ночи" : "До встречи";
        return night ? "Good night" : "See you soon";
    }

    SteadyRun {
        id: clockRun
        total: root.total
        onFinished: root.fire()
    }

    Process {
        id: runner
        onExited: code => { if (code !== 0) root.finish(); }
    }

    Timer {
        id: late
        interval: 6000
        onTriggered: root.fire()
    }

    function fire() {
        late.stop();
        if (root.demo) {
            root.finish();
            return;
        }
        if (root.pending) {
            runner.command = root.pending;
            runner.running = true;
            root.pending = null;
        }
    }

    IpcHandler {
        target: "bye"
        function demo(): void {
            if (root.shown)
                return;
            root.demo = true;
            root.pending = null;
            root.start();
        }
        function stop(): void { root.finish(); }
    }

    Variants {
        model: root.shown ? (root.screenOverride ? [root.screenOverride] : Quickshell.screens) : []

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            WlrLayershell.namespace: "qs-bye"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.demo || root.screenOverride
                ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: -1
            color: "transparent"
            mask: root.demo ? empty : null
            Region { id: empty }

            readonly property bool isLead: modelData.name === root.lead

            readonly property real ball: 148
            readonly property real midY: win.height / 2 - 50

            Rectangle {
                anchors.fill: parent
                visible: !win.isLead
                color: "black"
                opacity: root.ease(0, 900)
            }

            ScreencopyView {
                id: shot
                width: win.width
                height: win.height
                captureSource: win.isLead ? win.modelData : null
                live: false
                onHasContentChanged: if (hasContent && win.isLead) root.go()
            }

            ShaderEffectSource {
                id: shotTex
                sourceItem: shot
                width: win.width
                height: win.height
                hideSource: true
                mipmap: true
                smooth: true
                visible: false
            }

            SessionDrop {
                id: drop
                anchors.fill: parent
                visible: win.isLead && root.ready
                src: shotTex
                t: root.ms / 1000

                readonly property real stay: 1 - root.drop
                cx: win.width / 2
                cy: root.mix(win.height / 2, win.midY, root.fold) + 46 * root.drop
                hw: root.mix(win.width / 2 + 2, win.ball, root.fold) * drop.stay
                hh: root.mix(win.height / 2 + 2, win.ball, root.fold) * drop.stay
                rad: Math.min(drop.hw, drop.hh, win.ball * 1.6 * root.curl)
                wob: 0.03 * root.fold + 0.07 * root.bump(700, 2300)
                lens: root.curl
                shotK: 1 - root.shotOut
                glow: root.fold * drop.stay
                fuse: 20
            }

            GlassText {
                visible: win.isLead
                anchors.horizontalCenter: parent.horizontalCenter
                y: win.midY + win.ball + 34 + 14 * (1 - root.textIn) - 8 * root.textOut
                text: root.title
                pixelSize: 58
                t: root.ms / 1000
                swell: root.textIn * (1 - root.textOut)
            }
        }
    }
}
