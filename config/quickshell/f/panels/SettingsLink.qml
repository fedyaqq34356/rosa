import QtQuick
import "root:/design"

Item {
    id: link

    property string glyph: ""
    property string title: ""
    property string hint: ""
    property string value: ""
    property color tint: Colors.accent

    signal activated()

    implicitHeight: 48
    height: implicitHeight

    Rectangle {
        anchors.fill: parent
        anchors.margins: -8
        radius: Shape.chip
        color: Colors.alpha(link.tint, hover.hovered ? (tap.pressed ? 0.16 : 0.09) : 0)
        Behavior on color { ColorAnimation { duration: Motion.fast } }
    }

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { id: tap; onTapped: link.activated() }

    Rectangle {
        id: badge
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        height: 36
        radius: 12
        color: Colors.alpha(link.tint, 0.14)
        scale: tap.pressed ? 0.9 : (hover.hovered ? 1.06 : 1)
        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.2 } }

        Text {
            anchors.centerIn: parent
            text: link.glyph
            color: link.tint
            font.family: Fonts.glyph
            font.pixelSize: Fonts.large
        }
    }

    Column {
        anchors.left: badge.right
        anchors.leftMargin: 14
        anchors.right: tail.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Text {
            width: parent.width
            text: link.title
            color: Colors.fg
            elide: Text.ElideRight
            font.family: Fonts.display
            font.features: Fonts.nums
            font.pixelSize: Fonts.headingSize
        }

        Text {
            width: parent.width
            visible: text !== ""
            text: link.hint
            color: Colors.fgDim
            opacity: 0.5
            elide: Text.ElideRight
            font.family: Fonts.mono
            font.pixelSize: Fonts.tiny
        }
    }

    Row {
        id: tail
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: link.value
            color: link.tint
            opacity: 0.85
            font.family: Fonts.mono
            font.features: Fonts.nums
            font.pixelSize: Fonts.small
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰅂"
            color: Colors.fgDim
            opacity: hover.hovered ? 0.9 : 0.35
            font.family: Fonts.glyph
            font.pixelSize: Fonts.medium
            transform: Translate { x: hover.hovered ? 3 : 0; Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } } }
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        }
    }
}
