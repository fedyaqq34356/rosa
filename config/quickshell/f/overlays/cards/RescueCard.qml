import Quickshell
import Quickshell.Widgets
import QtQuick
import "root:/design"
import "root:/overlays"
import "root:/reusables"
import "root:/services"

Item {
    id: card
    property color tint: Colors.warn
    readonly property bool ice: Rescue.phase === "frozen"
    readonly property Item hero: pet

    Mascot {
        id: pet
        anchors.left: parent.left
        anchors.leftMargin: 2
        anchors.verticalCenter: parent.verticalCenter
        side: isCrab ? 74 : 64
        running: card.visible
        water: Rescue.water
    }

    Column {
        anchors.left: pet.right
        anchors.leftMargin: 14
        anchors.right: acts.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 3

        Text {
            width: parent.width
            text: card.ice ? Rescue.appName + " " + I18n.t("rescue.frozen") : I18n.t("rescue.low")
            color: Colors.fg
            font.family: Fonts.display
            font.pixelSize: 16
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Row {
            width: parent.width
            spacing: 7
            IconImage {
                id: icon
                visible: Rescue.appIcon !== "" && !card.ice
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 16
                source: Rescue.appIcon
            }
            Text {
                width: parent.width - (icon.visible ? 23 : 0)
                text: card.ice ? I18n.t(Rescue.owner(Rescue.active) === null ? "rescue.wake" : "rescue.tap") : Rescue.appName + "  " + Rescue.weight
                color: Colors.alpha(card.ice ? Colors.fg : card.tint, 0.85)
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: 12
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
        }
    }

    Row {
        id: acts
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 10

        RoundKey {
            visible: !card.ice
            glyph: "\u{f0156}"
            tint: Colors.bad
            onActivated: Rescue.close()
        }
        RoundKey {
            visible: card.ice || Rescue.canFreeze
            glyph: card.ice ? "\u{f040a}" : "\u{f0717}"
            tint: card.ice ? Colors.good : "#8fd0ff"
            onActivated: card.ice ? Rescue.thaw() : Rescue.freeze()
        }
    }
}
