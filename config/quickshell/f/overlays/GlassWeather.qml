import Quickshell
import QtQuick
import "root:/design"
import "root:/reusables"
import "root:/services"

Item {
    id: root
    property real radius: 14
    property real k: 1
    property int kind: Weather.kind
    property real amount: Weather.amount
    property bool known: Weather.ready
    readonly property bool on: Prefs.glassWeather && Prefs.weatherEnabled && Glow.lit
    readonly property bool wet: root.kind === 4 || root.kind === 5 || root.kind === 7

    WeatherHold { active: root.on }

    property real rain: root.on && root.known && root.wet ? (root.kind === 4 ? 0.35 : root.amount) : 0
    property real frost: root.on && root.known && root.kind === 6 ? 0.55 + 0.45 * root.amount : 0
    property real mist: root.on && root.known && root.kind === 3 ? 1 : 0
    property real bolt: 0
    Behavior on rain { NumberAnimation { duration: 2400; easing.type: Easing.InOutSine } }
    Behavior on frost { NumberAnimation { duration: 5200; easing.type: Easing.InOutSine } }
    Behavior on mist { NumberAnimation { duration: 3000; easing.type: Easing.InOutSine } }

    SequentialAnimation {
        id: strike
        NumberAnimation { target: root; property: "bolt"; to: 0.9; duration: 110; easing.type: Easing.OutSine }
        NumberAnimation { target: root; property: "bolt"; to: 0; duration: 1100; easing.type: Easing.OutCubic }
    }
    Timer {
        running: fx.visible && root.kind === 7 && Glow.moving
        repeat: true; interval: 14000
        onTriggered: { interval = 14000 + Math.random() * 26000; strike.restart(); }
    }

    ShaderEffect {
        id: fx
        anchors.fill: parent
        blending: true
        opacity: root.k
        visible: root.on && root.k > 0.01 && (root.rain > 0.01 || root.frost > 0.01 || root.mist > 0.01)
        property real rad: Math.min(root.radius, root.height / 2)
        property real clock: 0
        NumberAnimation on clock { running: fx.visible && Glow.moving && root.rain < 0.01; loops: Animation.Infinite; from: 0; to: 2 * Math.PI; duration: 9000 }
        property real fall: 0
        NumberAnimation on fall { running: fx.visible && Glow.moving && root.rain >= 0.01; loops: Animation.Infinite; from: 0; to: 1; duration: 16000 }
        property real t: root.rain >= 0.01 ? fall : clock
        property real rain: root.rain
        property real frost: root.frost
        property real mist: root.mist
        property real bolt: root.bolt
        property vector2d view: Qt.vector2d(width, height)
        fragmentShader: Quickshell.shellPath("design/shaders/glassweather.frag.qsb")
    }
}
