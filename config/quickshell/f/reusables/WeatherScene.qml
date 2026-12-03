import QtQuick
import "root:/services"

ShaderEffect {
    id: s

    property bool scene: true
    property int code: Weather.code
    property real cornerRadius: 0
    property bool paused: false
    property real nightOverride: -1

    readonly property bool live: !s.paused && s.visible && s.width > 0
                                 && Window.window !== null && Window.window.visible
                                 && !Stage.gaming

    property vector2d size: Qt.vector2d(s.width, s.height)
    property real time: 0
    property real kind: Weather.kindFor(s.code)
    property real night: s.nightOverride >= 0 ? s.nightOverride : Weather.nightK
    property real warm: s.nightOverride >= 0 ? 0 : Weather.warmK
    property real backdrop: s.scene ? 1 : 0
    property real radius: s.cornerRadius
    property real wind: Math.min(1.5, Weather.wind / 30)
    property real flash: 0
    property real seed: 0.37
    property real amount: Weather.amountFor(s.code)
    property vector4d fade: Qt.vector4d(0, 0, 0, 0)

    blending: true
    fragmentShader: Qt.resolvedUrl("../design/shaders/weather.frag.qsb")

    Behavior on night { NumberAnimation { duration: 1600; easing.type: Easing.InOutSine } }
    Behavior on warm { NumberAnimation { duration: 1600; easing.type: Easing.InOutSine } }

    FrameAnimation {
        running: s.live
        onTriggered: s.time += Math.min(frameTime, 0.05)
    }

    Timer {
        id: storm
        interval: 4000 + Math.random() * 5000
        running: s.live && s.kind === 7
        repeat: true
        onTriggered: {
            storm.interval = 4000 + Math.random() * 5000;
            s.seed = Math.random();
            strike.restart();
        }
    }
    SequentialAnimation {
        id: strike
        NumberAnimation { target: s; property: "flash"; to: 1; duration: 60 }
        NumberAnimation { target: s; property: "flash"; to: 0.25; duration: 120 }
        NumberAnimation { target: s; property: "flash"; to: 0.9; duration: 50 }
        NumberAnimation { target: s; property: "flash"; to: 0; duration: 650; easing.type: Easing.OutCubic }
    }
}
