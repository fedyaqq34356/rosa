import QtQuick

Item {
    id: orb

    property string mode: "searching"
    property real size: 24
    property color tint: "white"
    property bool running: visible

    implicitWidth: orb.size
    implicitHeight: orb.size
    width: orb.size
    height: orb.size

    readonly property bool live: orb.running && orb.visible && orb.width > 0

    readonly property var p: orb.mode === "listening" ? [0, 4.388, 9, 23, 0.6, 1.7, 1, 1, 1]
        : orb.mode === "breathing" ? [2, 3.24, 11, 44, 1.0516, 1.6252, 1, 1, 0.368]
        : [1, 2.015, 11, 29, 0.69, 1.955, 4.08, 0.45, 1]

    property real t: 4
    FrameAnimation {
        running: orb.live
        onTriggered: orb.t += Math.min(frameTime, 0.05) * orb.p[1]
    }

    ShaderEffect {
        anchors.fill: parent
        property real time: orb.t
        property real mode: orb.p[0]
        property real pxScale: Math.max(0.25, orb.size / 64)
        property real rings: orb.p[2]
        property real lonDens: orb.p[3]
        property real rBase: orb.p[4]
        property real rDepth: orb.p[5]
        property real scanMul: orb.p[6]
        property real dimBase: orb.p[7]
        property real wobMul: orb.p[8]
        property vector3d tint: Qt.vector3d(orb.tint.r, orb.tint.g, orb.tint.b)
        fragmentShader: Qt.resolvedUrl("../design/shaders/thinkorb.frag.qsb")
    }
}
