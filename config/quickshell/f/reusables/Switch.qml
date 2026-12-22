import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"

Rectangle {
    id: control

    property bool checked: false
    property bool enabled: true
    property color tint: Colors.accent
    readonly property color on: Prefs.apple ? Colors.good : control.tint

    signal toggled(bool value)

    width: 46
    height: 26
    radius: height / 2
    antialiasing: true

    opacity: control.enabled ? 1 : 0.4
    Behavior on opacity { NumberAnimation { duration: Motion.fast } }

    color: !Prefs.liquid
        ? (control.checked ? Colors.good : Colors.alpha(Colors.fg, 0.16))
        : "transparent"
    Behavior on color { ColorAnimation { duration: Motion.base } }

    scale: !Prefs.liquid ? 1 : tap.pressed ? 0.94 : (hover.hovered ? 1.04 : 1)
    Behavior on scale { Spring {} }

    HoverHandler { id: hover; enabled: control.enabled }

    readonly property real r: (control.height - 6) / 2
    readonly property real offX: 3 + control.r
    readonly property real onX: control.width - 3 - control.r
    property real headX: control.checked ? control.onX : control.offX
    property real tailX: control.checked ? control.onX : control.offX
    Behavior on headX { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    Behavior on tailX { NumberAnimation { duration: 440; easing.type: Easing.InOutCubic } }

    BlackGlass {
        anchors.fill: parent
        visible: Prefs.liquid
        readonly property real on: Math.max(0, Math.min(1, (control.tailX - control.offX) / Math.max(1, control.onX - control.offX)))
        readonly property real mid: (control.headX + control.tailX) / 2
        rad: height / 2
        tint: control.checked ? control.on : Colors.fgDim
        lampK: 0.7 + 0.7 * on
        lamp: Qt.vector4d(mid, height * 0.75, 0, 0.35 + 0.15 * on)
        bead: Qt.vector4d(mid, height / 2, Math.abs(control.headX - control.tailX) / 2 + control.r - 2, control.r - 2)
        Behavior on tint { ColorAnimation { duration: 300 } }

        Rectangle {
            readonly property real h: control.height - 12
            x: parent.mid - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: h + Math.abs(control.headX - control.tailX)
            height: h - 0.22 * Math.abs(control.headX - control.tailX)
            radius: height / 2
            antialiasing: true
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.lighter(core.ink, 1.25) }
                GradientStop { position: 1; color: Qt.darker(core.ink, 1.35) }
            }
        }
    }

    QtObject {
        id: core
        property color ink: control.checked ? control.on : Colors.alpha(Colors.fgDim, 0.45)
        Behavior on ink { ColorAnimation { duration: 300 } }
    }

    Rectangle {
        id: handle
        visible: !Prefs.liquid

        readonly property int inset: !Prefs.liquid ? 2 : 3
        height: parent.height - handle.inset * 2
        width: !Prefs.liquid && tap.pressed ? handle.height + 7 : handle.height
        radius: height / 2
        anchors.verticalCenter: parent.verticalCenter
        x: control.checked ? parent.width - width - handle.inset : handle.inset
        color: !Prefs.liquid ? "white" : control.checked ? Colors.accentText : Colors.fgDim
        Behavior on width { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }

        RectangularShadow {
            z: -1
            anchors.fill: parent
            visible: !Prefs.liquid
            radius: parent.radius
            blur: 5
            offset.y: 1.5
            color: Qt.rgba(0, 0, 0, 0.35)
        }

        Behavior on x {
            NumberAnimation {
                duration: Motion.base
                easing.type: Easing.Bezier
                easing.bezierCurve: Motion.snap
            }
        }
        Behavior on color { ColorAnimation { duration: Motion.fast } }
    }

    TapHandler {
        id: tap
        enabled: control.enabled
        onTapped: {
            control.checked = !control.checked;
            Sfx.flip(control.checked);
            control.toggled(control.checked);
        }
    }
}
