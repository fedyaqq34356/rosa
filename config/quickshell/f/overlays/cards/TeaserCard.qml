import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: card
    property color tint: Colors.accentAlt
    readonly property Item hero: play

    Item {
        anchors.left: parent.left
        anchors.right: shut.left
        anchors.rightMargin: 12
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        HoverHandler { cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: Teaser.open() }

        RoundKey {
            id: play
            anchors.left: parent.left
            anchors.leftMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            size: 50
            playPause: true
            tint: card.tint
            onActivated: Teaser.open()
        }

        Column {
            anchors.left: play.right
            anchors.leftMargin: 16
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                width: parent.width
                text: I18n.t("teaser.new")
                color: Colors.fg
                font.family: Fonts.display
                font.pixelSize: 17
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Text {
                width: parent.width
                text: I18n.t("teaser.tap")
                color: Colors.alpha(card.tint, 0.85)
                font.family: Fonts.display
                font.pixelSize: 12
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
        }
    }

    RoundKey {
        id: shut
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        glyph: "\u{f0156}"
        tint: Colors.fgDim
        onActivated: Teaser.dismiss()
    }
}
