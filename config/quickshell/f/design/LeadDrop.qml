import QtQuick
import "root:/design"

Item {
    id: ld

    property string icon: ""
    property bool shown: true
    property real rest: 31
    property real dir: 1
    property real cx: width / 2
    property real cy: height / 2
    property color tint: Colors.accent
    property color tint2: Qt.lighter(ld.tint, 1.35)
    property real t: 0
    property bool running: visible

    property string key: ""
    property bool flip: false
    property real flow: 1
    property var from: ({ x: 0, y: 0, r: 0 })
    property var aim: ({ x: 0, y: 0, r: 0 })
    property real live: ld.shown ? 1 : 0
    Behavior on live { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }

    function smooth(a, b, v) {
        const k = Math.max(0, Math.min(1, (v - a) / (b - a)));
        return k * k * k * (k * (k * 6 - 15) + 10);
    }

    readonly property var older: {
        const k = ld.flow;
        const go = ld.smooth(0.05, 0.85, k);
        return { x: ld.from.x - 5 * go, y: ld.from.y - 20 * ld.dir * go,
                 r: ld.from.r * Math.sqrt(Math.max(0, 1 - ld.smooth(0.05, 0.92, k))) };
    }
    readonly property var newer: {
        const k = ld.flow;
        const out = ld.smooth(0, 0.45, k) * (1 - ld.smooth(0.40, 1, k));
        return { x: ld.from.x * (1 - ld.smooth(0, 1, k)) + 6 * out,
                 y: ld.from.y * (1 - ld.smooth(0, 1, k)) + 27 * ld.dir * out,
                 r: ld.rest * Math.sqrt(ld.smooth(0.0, 0.95, k)) };
    }

    property string held: ""
    onKeyChanged: Qt.callLater(ld.sync)
    onIconChanged: Qt.callLater(ld.sync)

    function sync() {
        if (ld.key === "")
            return;
        if (ld.key === ld.held) {
            ld.put();
            return;
        }
        ld.held = ld.key;
        if (ld.live < 0.02 || !ld.visible) {
            ld.flip = !ld.flip;
            ld.put();
            pour.stop();
            ld.flow = 1;
            ld.from = { x: 0, y: 0, r: 0 };
            return;
        }
        const n = ld.newer, o = ld.older;
        const big = n.r >= o.r ? n : o;
        if (n.r >= o.r)
            ld.flip = !ld.flip;
        ld.from = { x: big.x, y: big.y, r: big.r };
        ld.put();
        pour.restart();
    }
    function put() { if (ld.flip) one.source = ld.icon; else two.source = ld.icon; }
    Component.onCompleted: ld.sync()

    NumberAnimation { id: pour; target: ld; property: "flow"; from: 0; to: 1; duration: 680 }

    FrameAnimation { running: ld.running && ld.visible; onTriggered: ld.t += Math.min(frameTime, 0.034) }

    Image { id: one; width: 96; height: 96; sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectFit; mipmap: true; asynchronous: true; visible: false }
    Image { id: two; width: 96; height: 96; sourceSize: Qt.size(128, 128); fillMode: Image.PreserveAspectFit; mipmap: true; asynchronous: true; visible: false }

    ShaderEffect {
        anchors.fill: parent
        visible: ld.live > 0.01
        property vector2d size: Qt.vector2d(width, height)
        property var srcA: ld.flip ? two : one
        property var srcB: ld.flip ? one : two
        property vector4d a: Qt.vector4d(ld.cx + ld.older.x, ld.cy + ld.older.y, ld.older.r * ld.live, srcA.status === Image.Ready ? 1 : 0)
        property vector4d b: Qt.vector4d(ld.cx + ld.newer.x, ld.cy + ld.newer.y, ld.newer.r * ld.live, srcB.status === Image.Ready ? 1 : 0)
        property color tint: ld.tint
        property color tint2: ld.tint2
        property real t: ld.t
        property real fuse: 16
        property real wob: 0.030 + 0.07 * Math.sin(Math.PI * Math.min(1, ld.flow))
        property vector4d sun: Sun.key
        property color sunTint: Sun.tint
        fragmentShader: "root:/design/shaders/leaddrop.frag.qsb"
    }
}
