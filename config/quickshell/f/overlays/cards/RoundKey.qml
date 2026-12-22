import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/overlays"
import "root:/reusables"
import "root:/services"

Item {
    id: rk

    property string glyph: ""
    property color tint: Colors.accent
    property int size: 40
    property bool playPause: false
    property bool playing: false
    signal activated()

    width: rk.size
    height: rk.size

    BlackGlass {
        anchors.fill: parent
        rad: height / 2
        tint: rk.tint
        lampK: rkHover.hovered ? 1 : 0.7
        bead: Qt.vector4d(width / 2, height / 2, width / 2 - 5, height / 2 - 5)
        lamp: Qt.vector4d(width / 2, height * 0.8, 0, 0.7)
        scale: rkTap.pressed ? 0.94 : (rkHover.hovered ? 1.06 : 1)
        Behavior on lampK { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        Behavior on scale { Spring {} }

        PlayGlyph {
            anchors.centerIn: parent
            visible: rk.playPause
            playing: rk.playing
            size: Math.round(rk.size * 0.36)
            ink: Qt.lighter(rk.tint, 1.15)
        }

        Text {
            anchors.centerIn: parent
            visible: !rk.playPause
            text: rk.glyph
            color: Qt.lighter(rk.tint, 1.15)
            font.family: Fonts.glyph
            font.pixelSize: Math.round(rk.size * 0.44)
        }
    }

    HoverHandler { id: rkHover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: rkTap; onTapped: rk.activated() }
}
