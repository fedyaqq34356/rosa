import QtQuick

Item {
    id: ring

    property real level: 0
    property string state: "idle"
    property real size: 48
    property color tintA: "white"
    property color tintB: "white"
    property real tintMix: 0
    property bool running: visible

    implicitWidth: ring.size
    implicitHeight: ring.size
    width: ring.size
    height: ring.size

    readonly property bool live: ring.running && ring.visible && ring.width > 0
    readonly property real lvl: (ring.state === "listening" || ring.state === "speaking")
        ? (isFinite(ring.level) ? Math.max(0, Math.min(1, ring.level)) : 0) : 0
    readonly property bool proc: ring.state === "processing"

    readonly property real softTau: 0.24
    readonly property real procIn: 0.36
    readonly property real procOut: 0.56

    property real t: 0
    property real drive: 0
    property real soft: 0
    property real procK: 0
    property real spin: 0

    FrameAnimation {
        running: ring.live
        onTriggered: {
            const dt = Math.min(frameTime, 0.05);
            ring.t += dt * 1.6;
            ring.soft += (ring.lvl - ring.soft) * (1 - Math.exp(-dt / ring.softTau));
            const tp = ring.proc ? 1 : 0;
            ring.procK += (tp - ring.procK) * (1 - Math.exp(-dt / (tp ? ring.procIn : ring.procOut)));
            ring.drive += dt * 1.6 * (1 + 2 * ring.soft);
            ring.spin += dt * 1.05 * ring.procK;
        }
    }

    ShaderEffect {
        anchors.centerIn: parent
        width: ring.size * 1.8
        height: ring.size * 1.8
        visible: ring.live || ring.opacity > 0
        property real time: ring.t + 4
        property real drive: ring.drive + 2
        property real level: ring.lvl
        property real soft: ring.soft
        property real proc: ring.procK
        property real spin: ring.spin
        property real size: ring.size * 1.8
        property vector3d tintA: Qt.vector3d(ring.tintA.r, ring.tintA.g, ring.tintA.b)
        property vector3d tintB: Qt.vector3d(ring.tintB.r, ring.tintB.g, ring.tintB.b)
        property real tintMix: ring.tintMix
        fragmentShader: Qt.resolvedUrl("../design/shaders/voicering.frag.qsb")
    }
}
