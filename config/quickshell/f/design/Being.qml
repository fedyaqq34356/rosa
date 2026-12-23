import QtQuick
import "root:/design"

ShaderEffect {
    property string who: "thea"
    property real t: 0
    property vector2d look: Qt.vector2d(0, 0)
    property vector2d pull: Qt.vector2d(0, 0)
    property real gaze: 1
    property real shut: 0
    property real voice: 0
    property real joy: 0
    property real water: 0
    property real drowse: 0
    property real pen: 0
    property real stride: 0
    property vector2d lift: Qt.vector2d(0, 0)
    property color tint: who === "crab" ? "#f07a2a" : Colors.accent
    property color tint2: who === "crab" ? "#ffc061" : Colors.accentAlt
    property vector4d sun: Sun.key
    property color sunTint: Sun.tint
    readonly property vector2d size: Qt.vector2d(width, height)
    fragmentShader: who === "crab" ? "root:/design/shaders/crab.frag.qsb" : "root:/design/shaders/thea.frag.qsb"
}
