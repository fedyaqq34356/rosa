import QtQuick

ShaderEffect {
    property real t: 0
    property int detail: 440
    layer.enabled: true
    layer.smooth: true
    layer.textureSize: Qt.size(detail, detail)
    property vector2d size: Qt.vector2d(detail, detail)
    property vector4d hands: Qt.vector4d(-0.34, -0.62, 0.34, -0.62)
    property vector4d feet: Qt.vector4d(-0.27, -0.93, 0.27, -0.93)
    property vector4d head: Qt.vector4d(0, 0, 0, 0)
    property vector4d eyes: Qt.vector4d(0, 0, 0, 0)
    property real hue: 0
    property real squash: 0
    blending: true
    fragmentShader: Qt.resolvedUrl("monkey.frag.qsb")
}
