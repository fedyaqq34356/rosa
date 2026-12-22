import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"

Rectangle {
    id: button

    property string glyph: ""
    property color tint: "#ffffff"
    property string mono: Fonts.glyph
    property string tip: ""
    property bool spinning: false

    signal activated()

    width: 36
    height: 36
    radius: Prefs.apple ? width / 2 : Shape.chip
    antialiasing: true

    color: !Prefs.liquid
        ? Colors.alpha(Colors.fg, hover.hovered ? (tap.pressed ? 0.26 : 0.18) : 0.10)
        : "transparent"
    Behavior on color { ColorAnimation { duration: Motion.fast } }

    BlackGlass {
        anchors.fill: parent
        visible: Prefs.liquid
        rad: Math.min(button.radius, height / 2)
        tint: button.tint
        lampK: hover.hovered ? 1 : 0.4
        bead: Qt.vector4d(width / 2, height / 2, width / 2 - 4, height / 2 - 4)
        lamp: Qt.vector4d(width / 2, height * 0.8, 0, 0.7)
        Behavior on lampK { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }

    scale: tap.pressed ? (Prefs.liquid ? 0.95 : 0.90) : (hover.hovered ? 1.06 : 1)
    Behavior on scale { Spring {} }

    HoverHandler { id: hover }
    TapHandler {
        id: tap
        onTapped: (point) => {
            if (!Prefs.liquid) {
                ripple.x = point.position.x;
                ripple.y = point.position.y;
                rippleAnim.restart();
            }
            Sfx.icon();
            button.activated();
        }
    }

    RectangularShadow {
        z: -1
        anchors.centerIn: parent
        width: parent.width + 14
        height: parent.height + 14
        radius: parent.radius + 7
        color: Qt.rgba(button.tint.r, button.tint.g, button.tint.b, 0.55)
        opacity: !Prefs.liquid ? 0 : hover.hovered ? (tap.pressed ? 0.30 : 0.16) : 0
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: Motion.base } }

        blur: 32
    }

    Rectangle {
        id: rippleMask
        anchors.fill: parent
        radius: button.radius
        color: "black"
        visible: false
        layer.enabled: rippleAnim.running
    }

    Item {
        anchors.fill: parent

        visible: rippleAnim.running
        layer.enabled: visible
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: rippleMask
        }

        Rectangle {
            id: ripple
            width: 0
            height: 0
            radius: width / 2
            color: Qt.rgba(button.tint.r, button.tint.g, button.tint.b, 0.45)
            opacity: 0
            transform: Translate { x: -ripple.width / 2; y: -ripple.height / 2 }

            ParallelAnimation {
                id: rippleAnim

                NumberAnimation {
                    target: ripple
                    properties: "width,height"
                    from: 0
                    to: button.width * 2.2
                    duration: Motion.slow
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Motion.decel
                }
                SequentialAnimation {
                    NumberAnimation {
                        target: ripple; property: "opacity"
                        from: 0; to: 1; duration: Motion.instant
                    }
                    NumberAnimation {
                        target: ripple; property: "opacity"
                        to: 0; duration: Motion.slow
                    }
                }
            }
        }
    }

    Text {
        anchors.centerIn: parent
        text: button.glyph
        color: Prefs.apple ? Colors.fg : hover.hovered ? button.tint : Colors.fgDim
        opacity: (Prefs.apple ? 1 : hover.hovered ? 1 : 0.7) * (button.spinning ? 0 : 1)
        scale: button.spinning ? 0.5 : 1
        font.family: button.mono
        font.pixelSize: Fonts.medium

        Behavior on color { ColorAnimation { duration: Motion.fast } }
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
    }

    MorphLoader {
        anchors.centerIn: parent
        width: 24
        height: 24
        running: button.spinning && !IslandConfig.s("thinkOrbs")
        glow: 0.6
        color: Prefs.apple ? Colors.fg : button.tint
    }

    ThinkOrb {
        anchors.centerIn: parent
        size: 24
        mode: "searching"
        tint: Prefs.apple ? Colors.fg : Qt.lighter(button.tint, 1.4)
        running: button.spinning || opacity > 0.01
        opacity: button.spinning ? 1 : 0
        scale: button.spinning ? 1 : 0.6
        visible: IslandConfig.s("thinkOrbs") && opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
    }

    Rectangle {
        id: tipBox

        readonly property bool active: hover.hovered && button.tip !== ""

        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: 6
        width: tipText.implicitWidth + 16
        height: 22
        radius: 8
        color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.95)
        border.width: 1
        border.color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.2)
        z: 10
        antialiasing: true

        visible: opacity > 0.01
        opacity: active ? 1 : 0
        scale: active ? 1 : 0.88
        transformOrigin: Item.Top

        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        Behavior on scale {
            NumberAnimation {
                duration: Motion.base
                easing.type: Easing.Bezier
                easing.bezierCurve: Motion.snap
            }
        }

        Text {
            id: tipText
            anchors.centerIn: parent
            text: button.tip
            color: Colors.fgDim
            font.family: button.mono
            font.pixelSize: Fonts.tiny
        }
    }
}
