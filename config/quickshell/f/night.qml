import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtMultimedia

ShellRoot {
    id: root

    readonly property string video: Quickshell.env("NIGHT_VIDEO") || ""
    readonly property string lead: Quickshell.env("NIGHT_LEAD") || ""
    readonly property string done: Quickshell.env("NIGHT_DONE") || ""
    readonly property string stop: Quickshell.env("NIGHT_STOP") || ""
    readonly property var then: (Quickshell.env("NIGHT_THEN") || "").split(" ").filter(v => v !== "")
    readonly property bool torch: Quickshell.env("NIGHT_MODE") !== "plain"
    readonly property string only: Quickshell.env("NIGHT_SCREEN") || ""
    readonly property bool test: only !== ""
    readonly property var spot: (Quickshell.env("NIGHT_SPOT") || "").split(",").filter(v => v !== "").map(Number)
    readonly property real from: Number(Quickshell.env("NIGHT_FROM") || 0)

    readonly property real tail: Number(Quickshell.env("NIGHT_TAIL") || 0)
    property bool tailing: false
    property bool ended: false
    onEndedChanged: if (root.ended && root.tailing && root.veil === 0) quit.start()
    Timer { interval: root.tail + 4000; running: root.tailing; onTriggered: Qt.quit() }

    property real t: root.from
    property bool ready: root.test
    property string sink: ""
    property bool ears: Quickshell.env("NIGHT_EARS") === "1"
    property bool rolling: false
    property bool leaving: false
    property real veil: 1
    property real open: 0
    property real hold: 0
    property bool held: false
    property string stage: root.only || ""

    readonly property var lamp: [
        [0, 0], [3.2, 0], [4.8, 1], [8.7, 1], [8.75, 0.10], [8.95, 0.12], [9.02, 0.95],
        [10.3, 0.90], [10.34, 0], [10.62, 0], [10.68, 0.80], [10.86, 0.76], [10.90, 0.05],
        [11.30, 0.05], [11.38, 0.62], [12.2, 0.50], [12.9, 0.22], [13.0, 0.40], [13.25, 0.34],
        [13.9, 0.03], [14.3, 0]
    ]
    readonly property var lines: root.torch ? [[0.3, 3.0, "Ты всегда был животным."], [14.1, 15.15, "Беги."]] : []
    readonly property real leadEnd: root.torch ? 15.2 : 2.6

    function power(t) {
        if (!root.torch)
            return 0;
        const l = root.lamp;
        for (let i = 1; i < l.length; i++)
            if (t < l[i][0])
                return l[i - 1][1] + (l[i][1] - l[i - 1][1]) * (t - l[i - 1][0]) / (l[i][0] - l[i - 1][0]);
        return 0;
    }
    function ease(v, a, b) {
        const x = Math.max(0, Math.min(1, (v - a) / (b - a)));
        return x * x * x * (x * (x * 6 - 15) + 10);
    }
    function leave() {
        if (root.leaving)
            return;
        root.leaving = true;
        if (root.then.length)
            root.off();
        else
            away.start();
    }
    function wake() {
        if (root.leaving)
            return;
        root.leaving = true;
        if (root.then.length)
            root.off();
        else
            eye.start();
    }
    property bool ending: false
    function off() {
        root.ending = true;
        if (guard.running)
            guard.stdinEnabled = false;
        else
            die.start();
        lastly.start();
    }
    Timer { id: die; interval: 700; onTriggered: { lastly.stop(); Quickshell.execDetached(root.then); gone.start(); } }
    Timer { id: lastly; interval: 4000; onTriggered: die.start() }
    Timer { id: gone; interval: 15000; onTriggered: Qt.quit() }
    Timer { interval: 8000; running: !root.ready; onTriggered: Qt.quit() }
    function mark(path) {
        if (path !== "")
            Quickshell.execDetached(["sh", "-c", 'mkdir -p "$(dirname "$1")" && touch "$1"', "sh", path]);
    }
    function roll() {
        root.rolling = true;
        console.info("NIGHT dark");
        root.mark(root.done);
    }

    Component.onCompleted: {
        if (root.video === "")
            Qt.quit();
        else
            where.running = true;
    }

    SequentialAnimation {
        id: eye
        PauseAnimation { duration: 500 }
        NumberAnimation { target: root; property: "open"; to: 0.16; duration: 700; easing.type: Easing.OutCubic }
        NumberAnimation { target: root; property: "open"; to: 0.07; duration: 420; easing.type: Easing.InOutSine }
        NumberAnimation { target: root; property: "open"; to: 1; duration: 2600; easing.type: Easing.InOutCubic }
        ScriptAction { script: { root.veil = 0; if (!root.tailing || root.ended) quit.start(); } }
    }
    NumberAnimation {
        id: away
        target: root
        property: "veil"
        to: 0
        duration: 2200
        easing.type: Easing.InOutSine
        onFinished: quit.start()
    }
    Timer { id: quit; interval: 150; onTriggered: { if (guard.running) { guard.stdinEnabled = false; bail.start(); } else Qt.quit(); } }
    Timer { id: bail; interval: 2500; onTriggered: Qt.quit() }

    Process {
        id: guard
        command: ["python3", Quickshell.shellPath("night/guard.py"), "hold", String(Quickshell.processId)]
        running: !root.test && root.video !== ""
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                const p = line.split(" ");
                if (p[0] === "ready") {
                    root.sink = p[1];
                    root.ears = p[3] === "ears";
                    root.ready = true;
                }
            }
        }
        onExited: { if (root.ending) die.start(); else if (!root.ready || root.veil === 0) Qt.quit(); }
    }

    property point at: Qt.point(-1, -1)
    Process {
        id: where
        command: ["sh", "-c", "hyprctl cursorpos; hyprctl monitors | awk '/^Monitor/{m=$2} /focused: yes/{print m}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.trim().split("\n");
                const p = (l[0] || "").split(",").map(Number);
                if (p.length === 2 && !p.some(isNaN))
                    root.at = Qt.point(p[0], p[1]);
                if (!root.test)
                    root.stage = l[1] || Quickshell.screens[0].name;
            }
        }
    }

    FrameAnimation {
        running: root.ready && !root.leaving
        onTriggered: {
            const dt = Math.min(frameTime, 0.05);
            root.t += dt;
            if (root.held) {
                root.hold = Math.min(1, root.hold + dt / 5);
                if (root.hold >= 1) {
                    root.mark(root.done);
                    root.mark(root.stop);
                    root.leave();
                }
            } else if (root.hold > 0) {
                root.hold = Math.max(0, root.hold - dt * 1.6);
            }
            if (!root.rolling && root.t >= root.leadEnd)
                root.roll();
        }
    }

    readonly property var names: Quickshell.screens.map(s => s.name)
    onNamesChanged: {
        if (!root.test && root.stage !== "" && root.names.length && root.names.indexOf(root.stage) === -1)
            root.stage = root.names[0];
    }
    property real reel: 0
    property real reelWas: -1
    property int stuck: 0
    Timer {
        interval: 1000
        repeat: true
        running: root.rolling && !root.leaving
        onTriggered: {
            root.stuck = root.reel === root.reelWas ? root.stuck + 1 : 0;
            root.reelWas = root.reel;
            if (root.stuck >= 10)
                root.leave();
        }
    }

    MediaDevices { id: devices }
    readonly property var device: {
        const l = devices.audioOutputs;
        for (const d of l)
            if (root.sink !== "" && String(d.id) === root.sink)
                return d;
        return devices.defaultAudioOutput;
    }

    MediaPlayer {
        source: root.ready && root.lead !== "" ? "file://" + root.lead : ""
        audioOutput: AudioOutput { device: root.device; volume: root.ending ? 0 : root.veil; muted: root.test }
        onSourceChanged: if (String(source) !== "") play()
    }

    Variants {
        model: Quickshell.screens.filter(s => !root.test || s.name === root.only)

        PanelWindow {
            id: win

            required property var modelData
            readonly property bool main: root.stage === modelData.name
            readonly property bool fixed: root.spot.length === 2 && win.main
            property point first: Qt.point(-1, -1)
            property bool moved: false
            property real sx: win.fixed ? root.spot[0] * modelData.width : root.at.x - modelData.x
            property real sy: win.fixed ? root.spot[1] * modelData.height : root.at.y - modelData.y
            property real lx: sx
            property real ly: sy
            property bool over: sx >= 0 && sy >= 0 && sx < modelData.width && sy < modelData.height

            screen: modelData
            WlrLayershell.namespace: "qs-night"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: win.main && !root.test && !root.leaving ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: -1
            mask: root.leaving && root.tailing ? empty : null
            Region { id: empty }
            color: "transparent"

            IdleInhibitor { window: win; enabled: !root.leaving }

            Item {
                anchors.fill: parent
                opacity: root.veil
                focus: true
                Keys.onPressed: ev => {
                    ev.accepted = true;
                    if (ev.key === Qt.Key_Escape && !ev.isAutoRepeat)
                        root.held = true;
                }
                Keys.onReleased: ev => {
                    ev.accepted = true;
                    if (ev.key === Qt.Key_Escape && !ev.isAutoRepeat)
                        root.held = false;
                }

                Image {
                    anchors.fill: parent
                    visible: root.test
                    source: root.test && Quickshell.env("NIGHT_BACK") ? "file://" + Quickshell.env("NIGHT_BACK") : ""
                    fillMode: Image.PreserveAspectCrop
                }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.AllButtons
                    cursorShape: root.t > 2.6 && !root.leaving ? Qt.BlankCursor : Qt.ArrowCursor
                    onPositionChanged: ev => {
                        if (win.fixed && !win.moved) {
                            if (win.first.x < 0)
                                win.first = Qt.point(ev.x, ev.y);
                            if (Math.abs(ev.x - win.first.x) + Math.abs(ev.y - win.first.y) < 12)
                                return;
                            win.moved = true;
                        }
                        win.sx = ev.x;
                        win.sy = ev.y;
                    }
                    onEntered: win.over = true
                    onExited: win.over = false
                    onWheel: ev => { ev.accepted = true; }
                }

                FrameAnimation {
                    running: root.ready && !root.rolling
                    onTriggered: {
                        const k = 1 - Math.exp(-Math.min(frameTime, 0.05) * 11);
                        win.lx += (win.sx - win.lx) * k;
                        win.ly += (win.sy - win.ly) * k;
                    }
                }

                ShaderEffect {
                    anchors.fill: parent
                    property vector2d size: Qt.vector2d(width, height)
                    property vector2d spot: Qt.vector2d(win.lx, win.ly)
                    property real radius: win.height * 0.23
                    property real power: win.over ? root.power(root.t) : 0
                    property real dark: root.ease(root.t, 0, root.torch ? 4.6 : 1.8)
                    property real grain: root.torch ? root.ease(root.t, 3, 14) : root.ease(root.t, 0.5, 2.4)
                    property real t: root.t
                    property real open: root.open
                    fragmentShader: "night/torch.frag.qsb"
                }

                Loader {
                    anchors.fill: parent
                    active: win.main && (root.t > 6 || !root.torch)
                    sourceComponent: Item {
                        VideoOutput {
                            id: out
                            anchors.fill: parent
                            fillMode: VideoOutput.PreserveAspectFit
                            opacity: player.position > 0 && !eye.running && !root.ending ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.InOutSine } }
                        }
                        MediaPlayer {
                            id: player
                            source: "file://" + root.video
                            videoOutput: out
                            audioOutput: AudioOutput { device: root.device; volume: root.ending ? 0 : root.tailing ? 1 : root.veil; muted: root.test }
                            function tune() {
                                const n = root.ears ? 1 : 0;
                                if (audioTracks.length > 1 && activeAudioTrack !== n)
                                    activeAudioTrack = n;
                            }
                            onTracksChanged: tune()
                            onMediaStatusChanged: {
                                if (mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia)
                                    tune();
                                if (mediaStatus === MediaPlayer.EndOfMedia) {
                                    root.ended = true;
                                    root.wake();
                                }
                                else if (mediaStatus === MediaPlayer.InvalidMedia)
                                    root.leave();
                            }
                            onErrorOccurred: root.leave()
                            onPositionChanged: {
                                root.reel = position;
                                if (root.tail > 0 && !root.leaving && duration > root.tail && position >= duration - root.tail) {
                                    root.tailing = true;
                                    root.wake();
                                }
                            }
                            Component.onCompleted: if (root.rolling) { tune(); play(); }
                        }
                        Connections {
                            target: root
                            function onEarsChanged() { player.tune(); }
                            function onRollingChanged() { if (root.rolling) { player.tune(); player.play(); } }
                        }
                    }
                }

                Repeater {
                    model: win.main ? root.lines : []
                    Text {
                        required property var modelData
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: win.height * 994 / 1080 - height / 2
                        text: modelData[2]
                        color: "white"
                        opacity: 0.6 * root.ease(root.t, modelData[0], modelData[0] + 0.3) * (1 - root.ease(root.t, modelData[1] - 0.3, modelData[1]))
                        font.family: "Adwaita Sans"
                        font.weight: Font.Thin
                        font.pixelSize: win.height * 28 / 1080
                    }
                }

                Canvas {
                    id: ring
                    visible: win.main && root.hold > 0.02
                    opacity: Math.min(1, root.hold * 8) * 0.55
                    width: 34
                    height: 34
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 54
                    readonly property real v: root.hold
                    onVChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d");
                        c.reset();
                        c.lineWidth = 1.6;
                        c.lineCap = "round";
                        c.strokeStyle = "rgba(255,255,255,0.18)";
                        c.beginPath(); c.arc(17, 17, 15, 0, Math.PI * 2); c.stroke();
                        c.strokeStyle = "#ffffff";
                        c.beginPath(); c.arc(17, 17, 15, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * ring.v); c.stroke();
                    }
                }
            }
        }
    }
}
