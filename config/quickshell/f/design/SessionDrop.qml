import QtQuick
import "root:/design"

ShaderEffect {
    id: drop

    property real cx: width / 2
    property real cy: height / 2
    property real hw: 0
    property real hh: 0
    property vector2d size: Qt.vector2d(width, height)
    property vector4d body: Qt.vector4d(drop.cx, drop.cy, drop.hw, drop.hh)
    property vector4d s0: Qt.vector4d(0, 0, 0, 0)
    property vector4d s1: Qt.vector4d(0, 0, 0, 0)
    property vector4d s2: Qt.vector4d(0, 0, 0, 0)
    property color tint: Colors.accent
    property color tint2: Colors.accentAlt
    property vector4d hole: Qt.vector4d(0, 0, 0, 0)
    property real rad: 0
    property real fuse: 60
    property real wob: 0
    property real lens: 1
    property real shotK: 0
    property real ink: 0
    property real glow: 1
    property real cover: 1
    property real bodyA: 1
    property real t: 0
    property var src: blank

    Item {
        id: blankItem
        width: 2
        height: 2
        visible: false
    }
    ShaderEffectSource {
        id: blank
        sourceItem: blankItem
        width: 2
        height: 2
        live: false
        visible: false
    }

    property vector4d sun: Sun.key
    property color sunTint: Sun.tint
    fragmentShader: "root:/design/shaders/sesliquid.frag.qsb"
}
