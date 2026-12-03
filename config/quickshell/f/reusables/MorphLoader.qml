import QtQuick
import "root:/services"

ShaderEffect {
    id: l

    property bool running: true
    property color color: "white"
    property real glow: 1
    property real period: 1.6

    implicitWidth: 28
    implicitHeight: 28

    opacity: l.running ? 1 : 0
    scale: l.running ? 1 : 0.6
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

    property real t: 0
    NumberAnimation on t {
        from: 0
        to: l.period * 50
        duration: l.period * 50 * 1000
        loops: Animation.Infinite
        running: l.visible && !Stage.gaming
    }

    fragmentShader: Qt.resolvedUrl("../design/shaders/morphload.frag.qsb")
    blending: true
    property vector2d size: Qt.vector2d(l.width, l.height)
}
