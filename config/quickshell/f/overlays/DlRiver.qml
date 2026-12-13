import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root

    property bool demo: false
    readonly property bool busy: Islandd.downloading > 0 || root.demo
    readonly property bool want: root.busy && !Stage.gaming

    property real bytes: 0
    property real rate: 0
    property double lastAt: 0
    property real lastBytes: -1
    property bool finishing: false

    readonly property string dir: Quickshell.env("HOME") + "/Downloads"

    property bool fake: false
    onBusyChanged: {
        if (root.busy) {
            root.fake = root.demo;
            root.finishing = false;
            root.bytes = 0;
            root.rate = 0;
            root.lastBytes = -1;
        } else {
            root.finishing = true;
            finish.restart();
            slotHold.restart();
            textHold.restart();
        }
    }

    Timer { id: finish; interval: 2100; onTriggered: root.finishing = false }
    Timer { id: slotHold; interval: 1500 }

    readonly property string isleText: root.bytes > 0
        ? root.human(root.bytes) + (root.rate > 1024 ? "  ·  " + root.human(root.rate) + "/s" : "")
        : I18n.t("river.title")
    readonly property bool showText: !Stage.gaming && root.busy
    Timer { id: textHold; interval: 640 }
    onShowTextChanged: IslandBus.dlText = root.showText ? root.isleText : ""
    onIsleTextChanged: if (root.showText) IslandBus.dlText = root.isleText
    Component.onDestruction: IslandBus.dlText = ""

    Connections {
        target: Islandd
        function onDownloadDone(path) {
            root.finishing = true;
            finish.restart();
        }
    }

    function human(b) {
        if (b >= 1073741824) return (b / 1073741824).toFixed(2) + " GB";
        if (b >= 1048576) return (b / 1048576).toFixed(b >= 104857600 ? 0 : 1) + " MB";
        if (b >= 1024) return Math.round(b / 1024) + " KB";
        return Math.round(b) + " B";
    }

    Process {
        id: sizer
        command: ["sh", "-c", "find \"$1\" -name '.?*' -type d -prune -o -type f \\( -name '*.part' -o -name '*.crdownload' -o -name '*.download' -o -name '*.wkdownload' -o -name '*.partial' -o -name '*.opdownload' -o -name '.com.*' -o -name '.org.*' -o -name '.net.*' -o -name '.io.*' -o -name '.ru.*' -o -name '.app.*' -o \\( ! -name '.*' -newermt '3 seconds ago' \\) \\) -printf '%s\\n' 2>/dev/null; echo end", "sh", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                let sum = 0;
                for (const l of text.split("\n")) {
                    const n = parseInt(l);
                    if (!isNaN(n))
                        sum += n;
                }
                const now = Date.now();
                if (root.lastBytes >= 0 && sum >= root.lastBytes && root.lastAt > 0) {
                    const r = (sum - root.lastBytes) / Math.max(0.2, (now - root.lastAt) / 1000);
                    root.rate = root.rate <= 0 ? r : root.rate * 0.6 + r * 0.4;
                }
                root.lastBytes = sum;
                root.lastAt = now;
                root.bytes = sum;
            }
        }
    }

    Timer {
        interval: 800
        repeat: true
        running: root.busy && !root.demo
        triggeredOnStart: true
        onTriggered: if (!sizer.running) sizer.running = true
    }

    Timer {
        interval: 120
        repeat: true
        running: root.demo
        property real ph: 0
        onTriggered: {
            ph += 0.12;
            root.rate = 4.2e6 * (0.75 + 0.25 * Math.sin(ph));
            root.bytes += root.rate * 0.12;
        }
    }

    IpcHandler {
        target: "river"
        function demo(): void { root.demo = true; demoEnd.restart(); }
        function stop(): void { root.demo = false; }
    }
    Timer { id: demoEnd; interval: 9000; onTriggered: root.demo = false }

    Loader {
        active: root.alive || fade.running

        sourceComponent: Component {
            PanelWindow {
                id: win
                WlrLayershell.namespace: "qs-river"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                screen: Focus.screen

                anchors {
                    top: Prefs.barAtTop
                    bottom: !Prefs.barAtTop
                    left: true
                    right: true
                }
                implicitHeight: BarConfig.s("barHeight", win.screen ? win.screen.name : "") + 8
                exclusiveZone: -1
                color: "transparent"
                mask: Region {}

                Component.onDestruction: IslandBus.watch -= 1

                readonly property bool isleHere: IslandBus.isleW > 0
                    && (IslandBus.isleScreen === "" || (win.screen && IslandBus.isleScreen === win.screen.name))
                readonly property real pillH: IslandConfig.s("pillHeight")
                readonly property real gap: IslandConfig.s("minimalGap")
                readonly property real yOff: Prefs.barAtTop ? 0 : (win.screen ? win.screen.height : 1080) - win.height
                readonly property real px0: win.isleHere ? IslandBus.isleX : win.width / 2 - 50
                readonly property real px1: win.isleHere ? IslandBus.isleX + IslandBus.isleW : win.width / 2 + 50
                readonly property real cy: win.isleHere ? IslandBus.isleY - win.yOff + win.pillH / 2 : win.height / 2
                readonly property bool hasSlot: IslandConfig.s("leftSlot")
                    && (Pocket.count > 0 || (!root.fake && (root.busy || slotHold.running)))
                property real slotK: win.hasSlot ? 1 : 0
                Behavior on slotK { NumberAnimation { duration: 450; easing.type: Easing.InOutCubic } }

                property real life: 0
                Behavior on life { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                property real grow: 0
                Component.onCompleted: {
                    IslandBus.watch += 1;
                    win.life = Qt.binding(() => root.want && !root.finishing ? 1 : 0);
                    win.grow = Qt.binding(() => root.want && !root.finishing ? 1 : 0);
                }
                Behavior on grow { NumberAnimation { duration: 2200; easing.type: Easing.InOutSine } }
                function sstep(a, b, x) { const k = Math.max(0, Math.min(1, (x - a) / (b - a))); return k * k * (3 - 2 * k); }
                readonly property real reach: root.finishing || win.rush > 0
                    ? 1.08 * (1 - win.sstep(0.25, 1, win.rush))
                    : 1.08 * win.grow
                property real rush: 0
                property real flowK: Math.max(0.12, Math.min(1, Math.log(1 + root.rate / 65536) / Math.log(1 + 300)))
                Behavior on flowK { NumberAnimation { duration: 1200; easing.type: Easing.InOutCubic } }
                readonly property real sizeK: Math.max(0, Math.min(1, Math.log(1 + root.bytes / 1048576) / Math.log(1 + 2048)))
                property real lit: 0.05 + 0.95 * win.sizeK
                Behavior on lit { NumberAnimation { duration: 900; easing.type: Easing.InOutCubic } }

                Connections {
                    target: root
                    function onFinishingChanged() {
                        if (root.finishing)
                            rushAnim.restart();
                        else if (root.want)
                            win.rush = 0;
                    }
                }
                NumberAnimation { id: rushAnim; target: win; property: "rush"; from: 0; to: 1; duration: 2000; easing.type: Easing.InOutSine }

                property real t: 0
                property real phase: 0
                property real lastW: -1
                property real wv: 0
                readonly property real steady: 1 - win.sstep(15, 120, win.wv)
                readonly property real prate: 0.55 + 0.6 * win.flowK + 2.2 * win.rush
                FrameAnimation {
                    running: win.reach > 0.001 || (win.rush > 0 && win.rush < 1)
                    paused: running && Stage.gaming
                    onTriggered: {
                        const dt = Math.min(0.05, frameTime);
                        win.t += dt;
                        win.phase += dt * win.prate;
                        const w = win.px1 - win.px0;
                        const v = win.lastW < 0 ? 0 : Math.abs(w - win.lastW) / Math.max(dt, 0.001);
                        win.lastW = w;
                        const k = 1 - Math.exp(-dt * (v > win.wv ? 30 : 6));
                        win.wv += (v - win.wv) * k;
                    }
                }

                ShaderEffect {
                    anchors.fill: parent
                    visible: win.reach > 0.002
                    property vector2d size: Qt.vector2d(width, height)
                    property vector4d slot: Qt.vector4d(win.px0 - win.gap - win.pillH / 2, win.cy, win.pillH / 2, win.slotK)
                    property vector4d pill: Qt.vector4d(win.px0, win.px1, win.cy, win.pillH)
                    property vector4d gapx: Qt.vector4d(-10, -20, 0, 0)
                    property real t: win.t
                    property real phase: win.phase
                    property real prate: win.prate
                    property real flow: win.flowK
                    property real lit: win.lit * (1 - win.rush)
                    property real reach: win.reach
                    property real rush: win.rush
                    property real life: Math.min(1, win.reach * 3) * (1 - 0.45 * win.rush)
                    property real steady: win.steady
                    property color tone: Colors.accent
                    property color tone2: Colors.accentAlt
                    fragmentShader: "root:/design/shaders/silk8.frag.qsb"
                }

            }
        }
    }

    readonly property bool alive: root.want || root.finishing
    onAliveChanged: if (!root.alive) fade.restart()
    Timer { id: fade; interval: 600 }
}
