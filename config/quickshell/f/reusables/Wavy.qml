import QtQuick
import "root:/services"

ShaderEffect {
    id: w

    property real value: 0
    property bool wavy: true
    property bool round: false
    property color color: "white"
    property color trackColor: Qt.rgba(1, 1, 1, 0.16)
    property real thickness: 3
    property real trackThickness: thickness
    property real margin: 1
    property real waveAmp: 2.5
    property real waveLength: 22
    property real gapSize: round ? 6 : 5
    property real period: 1600
    property int animationDuration: 400
    property bool animate: true
    property int easingType: Easing.OutCubic

    property real shown: 0
    Component.onCompleted: shown = Math.max(0, Math.min(1, value))
    onValueChanged: shown = Math.max(0, Math.min(1, value))
    Behavior on shown {
        enabled: w.animate && w.visible
        NumberAnimation { duration: w.animationDuration; easing.type: w.easingType }
    }

    property real strength: w.wavy ? 1 : 0
    Behavior on strength { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }

    property real ph: 0
    NumberAnimation on ph {
        from: 0
        to: Math.PI * 2
        duration: w.period
        loops: Animation.Infinite
        running: w.visible && w.strength > 0.001 && w.opacity > 0 && !Stage.gaming
    }

    fragmentShader: Qt.resolvedUrl("../design/shaders/wavy.frag.qsb")
    blending: true

    property vector2d size: Qt.vector2d(w.width, w.height)
    property real ring: w.round ? 1 : 0
    property real amp: w.waveAmp * w.strength
    property real wavelength: w.waveLength
    property real phase: w.ph
    property real thick: w.thickness
    property real trackThick: w.trackThickness
    property real gap: w.gapSize * (w.shown < 0.999 ? 1 : 0)
    property color fillColor: w.color
    property real prog: w.shown
    property real inset: w.margin + (w.round ? w.waveAmp : 0)
}
