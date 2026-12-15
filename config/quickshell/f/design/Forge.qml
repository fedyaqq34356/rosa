import QtQuick

ShaderEffect {
    fragmentShader: "root:/design/shaders/forge2.frag.qsb"
    blending: true

    property vector2d size: Qt.vector2d(width, height)
    property vector2d center: Qt.vector2d(width / 2, height / 2)
    property real time: 0
    property real prog: 0
    property real energy: 0
    property real burst: 0
    property real tileR: 120
    property real rush: 0
    property color colA: "#8f7cff"
    property color colB: "#ffffff"
    property color colC: "#47e5c8"
}
