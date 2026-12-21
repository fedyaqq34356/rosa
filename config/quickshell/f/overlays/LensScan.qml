import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property string screenName: ""
    property bool dryRun: false
    property string phase: ""
    property string shot: ""
    property string full: ""
    readonly property color violet: "#bc82f3"
    readonly property color violet2: "#ff6778"
    property string url: ""
    property real gx: 0
    property real gy: 0
    property real gw: 0
    property real gh: 0

    property real enter: 0
    property real go: 0
    property real fail: 0
    property real clock: 0
    property real band: 0

    readonly property bool showing: root.phase !== ""

    function ease(v, a, b) {
        const x = Math.max(0, Math.min(1, (v - a) / (b - a)));
        return x * x * x * (x * (x * 6 - 15) + 10);
    }
    function mix(a, b, t) { return a + (b - a) * t; }

    function start(path, geom, full) {
        const m = /^(-?\d+),(-?\d+) (\d+)x(\d+)$/.exec(String(geom).trim());
        if (!m)
            return false;
        const s = win.screen;
        root.gx = Number(m[1]) - (s ? s.x : 0);
        root.gy = Number(m[2]) - (s ? s.y : 0);
        root.gw = Number(m[3]);
        root.gh = Number(m[4]);
        root.shot = path;
        root.full = full || "";
        root.url = "";
        root.go = 0;
        root.fail = 0;
        root.enter = 0;
        root.phase = "scan";
        IslandBus.watch += 1;
        Sfx.swoosh();
        enterRun.restart();
        minScan.restart();
        guard.restart();
        return true;
    }

    function done(u) {
        if (root.phase !== "scan")
            return;
        root.url = u;
        if (minScan.running)
            return;
        root.launch();
    }

    function launch() {
        root.phase = "go";
        guard.stop();
        Sfx.isleOk();
        goRun.restart();
    }

    function failed() {
        if (root.phase !== "scan")
            return;
        root.phase = "fail";
        guard.stop();
        Sfx.isleFail();
        failRun.restart();
    }

    function finish() {
        root.phase = "";
        IslandBus.watch = Math.max(0, IslandBus.watch - 1);
        Quickshell.execDetached(["rm", "-f", root.shot, root.full]);
    }

    Timer {
        id: minScan
        interval: 2000
        onTriggered: if (root.phase === "scan" && root.url !== "") root.launch()
    }
    Timer { id: guard; interval: 45000; onTriggered: root.failed() }

    NumberAnimation { id: enterRun; target: root; property: "enter"; from: 0; to: 1; duration: 750; easing.type: Easing.OutCubic }

    NumberAnimation on clock {
        from: 0; to: 600; duration: 600000
        loops: Animation.Infinite
        running: root.showing
    }
    SequentialAnimation on band {
        running: root.phase === "scan"
        loops: Animation.Infinite
        NumberAnimation { from: -0.15; to: 1.15; duration: 1800; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 120 }
    }

    SequentialAnimation {
        id: goRun
        NumberAnimation { target: root; property: "go"; from: 0; to: 0.62; duration: 2150; easing.type: Easing.Linear }
        ScriptAction {
            script: if (!root.dryRun) Quickshell.execDetached(["chromium", "--app=" + root.url])
        }
        NumberAnimation { target: root; property: "go"; to: 1; duration: 1750; easing.type: Easing.Linear }
        ScriptAction { script: root.finish() }
    }

    SequentialAnimation {
        id: failRun
        NumberAnimation { target: root; property: "fail"; from: 0; to: 1; duration: 1600; easing.type: Easing.Linear }
        ScriptAction { script: root.finish() }
    }

    IpcHandler {
        target: "lens"
        function start(path: string, geom: string, full: string): string { return root.start(path, geom, full) ? "ok" : "bad"; }
        function done(url: string): void { root.done(url); }
        function fail(): void { root.failed(); }
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-lens"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        screen: {
            if (root.screenName !== "")
                for (const s of Quickshell.screens)
                    if (s.name === root.screenName) return s;
            return Focus.screen;
        }
        visible: root.showing
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"
        mask: Region {}

        readonly property real gather: root.ease(root.go, 0.00, 0.26)
        readonly property real fly: root.ease(root.go, 0.18, 0.50)
        readonly property real bloom: root.ease(root.go, 0.46, 0.66)
        readonly property real fadeOut: root.ease(root.go, 0.80, 1.00)
        readonly property real dripK: root.ease(root.fail, 0.0, 0.75)
        readonly property real failOut: root.ease(root.fail, 0.6, 1.0)

        readonly property real cx0: root.gx + root.gw / 2
        readonly property real cy0: root.gy + root.gh / 2
        readonly property real cardW: Math.min(1120, win.width - 120)
        readonly property real cardH: Math.min(780, win.height - 120)

        readonly property real dropX: root.mix(win.cx0, win.width / 2, win.fly)
        readonly property real dropY: root.mix(win.cy0, win.height / 2, win.fly) - 60 * Math.sin(Math.PI * win.fly)
        readonly property real speed: Math.sin(Math.PI * win.fly)

        Image {
            id: fullImg
            source: root.full !== "" ? "file://" + root.full : ""
            cache: false
            visible: false
        }
        ShaderEffect {
            id: wave
            anchors.fill: parent
            readonly property real k: root.ease(root.go, 0.06, 0.66)
            readonly property real kh: root.ease(root.go, 0.20, 0.84)
            readonly property real reach: {
                const dx = Math.max(win.cx0, win.width - win.cx0);
                const dy = Math.max(win.cy0, win.height - win.cy0);
                return Math.sqrt(dx * dx + dy * dy) + 200;
            }
            visible: root.phase === "go" && fullImg.status === Image.Ready && fade > 0.001
            fragmentShader: Qt.resolvedUrl("../design/shaders/lenswave.frag.qsb")
            property var src: fullImg
            property vector2d size: Qt.vector2d(width, height)
            property vector2d center: Qt.vector2d(win.cx0, win.cy0)
            property real radius: wave.k * wave.reach
            property real hole: wave.kh * wave.reach - 160
            property real t: root.clock
            property real spread: 95 + 90 * wave.k
            property real amp: 18 * (1 - 0.6 * wave.k)
            property real fade: 1 - root.ease(root.go, 0.72, 0.86)
        }

        ShaderEffect {
            anchors.fill: parent
            readonly property real lv: root.ease(root.go, 0.26, 0.54) * (1 - root.ease(root.go, 0.80, 1.0))
            visible: root.phase === "go" && lv > 0.001
            fragmentShader: Qt.resolvedUrl("../design/shaders/aiedge.frag.qsb")
            blending: true
            property vector2d size: Qt.vector2d(width, height)
            property real t: root.clock
            property real level: lv
        }

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: 0.5 * root.enter * (1 - root.ease(root.go, 0.08, 0.40)) * (1 - win.failOut)
        }

        RectangularShadow {
            x: root.gx - 6
            y: root.gy - 6
            width: root.gw + 12
            height: root.gh + 12
            radius: 22
            blur: 46
            spread: 2
            color: Colors.alpha(win.dripK > 0 ? Colors.bad : root.violet,
                                0.55 * root.enter * (1 - win.gather) * (1 - win.failOut))
        }

        ClippingRectangle {
            id: crop
            x: root.gx
            y: root.gy + 70 * win.dripK * win.dripK
            width: root.gw
            height: root.gh
            radius: root.mix(0, 18, root.enter) + Math.min(root.gw, root.gh) / 2 * win.gather
            color: "transparent"
            scale: (1 + 0.025 * root.enter) * (1 - 0.85 * win.gather)
            opacity: (1 - root.ease(root.go, 0.12, 0.28)) * (1 - win.failOut)
            visible: opacity > 0.01

            Image {
                anchors.fill: parent
                source: root.shot !== "" ? "file://" + root.shot : ""
                cache: false
                asynchronous: false
                fillMode: Image.Stretch
                layer.enabled: win.dripK > 0
                layer.effect: MultiEffect { saturation: -win.dripK; brightness: -0.25 * win.dripK }
            }

            Rectangle {
                width: parent.width
                height: Math.max(40, parent.height * 0.35)
                y: root.band * parent.height - height / 2
                visible: root.phase === "scan"
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Colors.alpha(root.violet, 0) }
                    GradientStop { position: 0.85; color: Colors.alpha(root.violet, 0.18) }
                    GradientStop { position: 0.97; color: Colors.alpha(Qt.lighter(root.violet2, 1.2), 0.6) }
                    GradientStop { position: 1.0; color: Colors.alpha(root.violet, 0) }
                }
            }

            ShaderEffect {
                anchors.fill: parent
                fragmentShader: Qt.resolvedUrl("../design/shaders/lensdots.frag.qsb")
                blending: true
                opacity: root.enter * (1 - win.dripK)
                property vector2d size: Qt.vector2d(width, height)
                property real t: root.clock
                property real band: root.band
                property real gather: win.gather
                property real step_: 18
                property color color: Qt.lighter(root.violet, 1.3)
            }
        }

        Repeater {
            model: 4
            Item {
                required property int index
                readonly property bool isRight: index % 2 === 1
                readonly property bool isBottom: index >= 2
                readonly property real pad: 10 + 4 * (0.5 + 0.5 * Math.sin(root.clock * 3.2)) + 30 * (1 - root.enter)
                readonly property real len: Math.min(26, Math.min(root.gw, root.gh) / 3)
                width: len
                height: len
                x: (isRight ? root.gx + root.gw + pad - len : root.gx - pad)
                y: (isBottom ? root.gy + root.gh + pad - len : root.gy - pad)
                opacity: root.enter * (1 - root.ease(root.go, 0, 0.15)) * (1 - win.dripK)
                visible: opacity > 0.01
                Rectangle {
                    width: parent.width; height: 3; radius: 1.5
                    y: parent.isBottom ? parent.height - 3 : 0
                    color: "white"
                }
                Rectangle {
                    width: 3; height: parent.height; radius: 1.5
                    x: parent.isRight ? parent.width - 3 : 0
                    color: "white"
                }
            }
        }

        Item {
            readonly property real d: 26
            readonly property real k: win.bloom
            readonly property real w: root.mix(d * (1 - 0.25 * win.speed), win.cardW, k)
            readonly property real h: root.mix(d * (1 + 0.6 * win.speed), win.cardH, k)
            x: win.dropX - w / 2
            y: win.dropY - h / 2
            width: w
            height: h
            opacity: root.ease(root.go, 0.16, 0.24) * (1 - win.fadeOut)
            visible: root.phase === "go" && opacity > 0.01

            RectangularShadow {
                anchors.fill: parent
                radius: Math.min(width, height) / 2 * (1 - parent.k) + 28 * parent.k
                blur: 40 + 40 * parent.k
                spread: 2
                color: Colors.alpha(root.violet, 0.65 - 0.25 * parent.k)
            }
            Rectangle {
                anchors.fill: parent
                radius: Math.min(width, height) / 2 * (1 - parent.k) + 28 * parent.k
                color: Qt.tint(root.violet, Qt.rgba(0.05, 0.04, 0.07, 0.9 * parent.k))
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.18 * parent.k)

                MorphLoader {
                    anchors.centerIn: parent
                    width: 56
                    height: 56
                    running: parent.parent.k > 0.6 && !IslandConfig.s("thinkOrbs")
                    color: root.violet
                }

                ThinkOrb {
                    anchors.centerIn: parent
                    size: 56
                    mode: "searching"
                    tint: Qt.lighter(root.violet, 1.5)
                    running: parent.parent.k > 0.6
                    opacity: Math.max(0, Math.min(1, (parent.parent.k - 0.6) / 0.4))
                    visible: IslandConfig.s("thinkOrbs") && opacity > 0.01
                }
            }
        }

        Text {
            anchors.horizontalCenter: crop.horizontalCenter
            y: root.gy + root.gh + 26
            text: I18n.t("lens.fail")
            visible: root.phase === "fail"
            opacity: root.ease(root.fail, 0.1, 0.3) * (1 - win.failOut)
            color: Colors.alpha(Colors.bad, 0.95)
            font.family: Fonts.display
            font.pixelSize: Fonts.medium
        }
    }
}
