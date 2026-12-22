import QtQuick
import "root:/design"

Item {
    id: key
    property string label: ""
    property color tint: Colors.accent
    property bool lead: false

    signal hit()

    scale: tap.pressed ? 0.94 : 1

    Behavior on scale { Spring {} }

    BlackGlass {
        anchors.fill: parent
        rad: height / 2
        tint: key.lead ? key.tint : Colors.fg
        lampK: (key.lead ? 0.85 : 0.35) + (hov.hovered ? 0.25 : 0)
        bead: Qt.vector4d(width / 2, height / 2, width / 2 - 5, height / 2 - 5)
        lamp: Qt.vector4d(width / 2, height * 0.8, 0, 0.7)
        Behavior on lampK { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }

    Text {
        anchors.centerIn: parent
        width: Math.min(implicitWidth, key.width - 16)
        text: key.label
        color: Colors.fg
        elide: Text.ElideRight
        font.family: Fonts.display
        font.features: { "tnum": 1 }
        font.pixelSize: 12
        font.weight: Font.Medium
    }

    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: key.hit() }
}
