import QtQuick
import "root:/design"

ShaderEffect {
    property real rad: 24
    property real bevel: Math.max(1, Math.min(rad, height / 2, 20))
    property real t: 0
    property real wave: 0
    property real lampK: 0
    property vector4d lamp: Qt.vector4d(0, 0, 0, 1)
    property vector4d bead: Qt.vector4d(0, 0, 0, 0)
    property color tint: Colors.accent
    property real body: 1
    property vector4d dent: Qt.vector4d(0, 0, 0, 0)
    readonly property vector2d size: Qt.vector2d(width, height)

    fragmentShader: "root:/design/shaders/blackglass.frag.qsb"

    Window.onContentItemChanged: Dents.watch(Window.contentItem)
    Component.onCompleted: Dents.watch(Window.contentItem)
}
