import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/reusables"
import "root:/services"

Item {
    id: tile

    required property string theme
    property bool rotate: true
    readonly property bool picked: tile.rotate ? LoginTheme.inPool(tile.theme)
                                               : LoginTheme.single === tile.theme
    readonly property bool now: LoginTheme.current === tile.theme

    implicitHeight: shot.height + caption.implicitHeight + 8

    Item {
        id: shot

        width: parent.width
        height: Math.round(width * 9 / 16)
        scale: tap.pressed ? 0.97 : hover.hovered ? 1.015 : 1
        Behavior on scale { NumberAnimation { duration: Motion.fast; easing.type: Easing.OutCubic } }

        Rectangle {
            anchors.fill: parent
            radius: Shape.chip
            color: Qt.rgba(Colors.bgAlt.r, Colors.bgAlt.g, Colors.bgAlt.b, 0.6)

            Text {
                anchors.centerIn: parent
                visible: img.status !== Image.Ready
                text: "󰍹"
                color: Colors.fgDim
                opacity: 0.4
                font.family: Fonts.glyph
                font.pixelSize: Fonts.larger
            }
        }

        Image {
            id: img

            anchors.fill: parent
            source: LoginTheme.preview(tile.theme)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 420
            opacity: tile.picked ? 1 : 0.38
            Behavior on opacity { NumberAnimation { duration: Motion.base } }
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: mask
                saturation: tile.picked ? 0 : -0.7
                Behavior on saturation { NumberAnimation { duration: Motion.base } }
            }
        }

        Rectangle {
            id: mask
            anchors.fill: parent
            radius: Shape.chip
            visible: false
            layer.enabled: true
        }

        Rectangle {
            anchors.fill: parent
            radius: Shape.chip
            color: "transparent"
            border.width: tile.picked ? 2 : 1
            border.color: tile.picked
                ? Colors.accent
                : Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.18)
            Behavior on border.color { ColorAnimation { duration: Motion.base } }
        }

        Rectangle {
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.margins: 7
            visible: tile.now
            width: nowText.implicitWidth + 14
            height: 20
            radius: 10
            color: Qt.rgba(0, 0, 0, 0.55)

            Text {
                id: nowText
                anchors.centerIn: parent
                text: I18n.t("set.loginNow")
                color: "white"
                font.family: Fonts.mono
                font.pixelSize: Fonts.tiny
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 7
            width: 22
            height: 22
            radius: 11
            color: Colors.accent
            scale: tile.picked ? 1 : 0
            Behavior on scale { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }

            CheckMark {
                anchors.centerIn: parent
                width: 12
                height: 12
                checked: tile.picked
                color: Colors.bg
            }
        }

        Rectangle {
            id: eye

            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 7
            width: 26
            height: 26
            radius: 13
            color: eyeHover.hovered ? Qt.rgba(0, 0, 0, 0.75) : Qt.rgba(0, 0, 0, 0.5)
            opacity: hover.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }

            Text {
                anchors.centerIn: parent
                text: "󰈈"
                color: "white"
                font.family: Fonts.glyph
                font.pixelSize: Fonts.medium
            }

            HoverHandler { id: eyeHover; cursorShape: Qt.PointingHandCursor }
            TapHandler {
                onTapped: {
                    Sfx.tapAlt();
                    LoginTheme.show(tile.theme);
                }
            }
        }

        HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
        TapHandler {
            id: tap
            onTapped: (point) => {
                if (eye.contains(eye.mapFromItem(shot, point.position)))
                    return;
                Sfx.tapAlt();
                if (tile.rotate)
                    LoginTheme.togglePool(tile.theme);
                else
                    LoginTheme.choose(tile.theme);
            }
        }
    }

    Text {
        id: caption

        anchors.top: shot.bottom
        anchors.topMargin: 8
        width: parent.width
        text: LoginTheme.label(tile.theme)
        color: Colors.fg
        opacity: tile.picked ? 0.95 : 0.5
        elide: Text.ElideRight
        font.family: Fonts.mono
        font.pixelSize: Fonts.small
        Behavior on opacity { NumberAnimation { duration: Motion.base } }
    }
}
