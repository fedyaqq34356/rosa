import QtQuick

ShaderEffect {
    id: c

    property bool checked: true
    property color color: "white"
    property real thickness: Math.max(1.6, Math.min(width, height) * 0.11)
    property int duration: 380

    implicitWidth: 18
    implicitHeight: 18

    property real shown: c.checked ? 1 : 0
    Behavior on shown {
        NumberAnimation { duration: c.checked ? c.duration : c.duration * 0.6; easing.type: Easing.InOutCubic }
    }
    visible: c.shown > 0.001
    property bool animateIn: false
    Component.onCompleted: {
        if (c.animateIn && c.checked) {
            c.shown = 0;
            Qt.callLater(() => c.shown = Qt.binding(() => c.checked ? 1 : 0));
        }
    }

    fragmentShader: Qt.resolvedUrl("../design/shaders/check.frag.qsb")
    blending: true
    property vector2d size: Qt.vector2d(c.width, c.height)
    property real prog: c.shown
    property real thick: c.thickness
}
