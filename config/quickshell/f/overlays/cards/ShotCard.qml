import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import "root:/design"
import "root:/overlays"
import "root:/reusables"
import "root:/services"

Item {
    id: sc
    readonly property Item hero: thumb

    property color tint: Colors.accent
    property string path: ""

    signal dismissed()

    readonly property string url: sc.path !== "" ? "file://" + sc.path : ""

    readonly property int keySize: 15

    property string dims: ""
    Process {
        running: sc.path !== ""
        command: ["sh", "-c", "od -An -tu1 -j16 -N8 -- \"$1\"", "sh", sc.path]
        stdout: StdioCollector {
            onStreamFinished: {
                const b = text.trim().split(/\s+/).map(Number);
                if (b.length === 8)
                    sc.dims = ((b[0] << 24) + (b[1] << 16) + (b[2] << 8) + b[3]) + " × "
                            + ((b[4] << 24) + (b[5] << 16) + (b[6] << 8) + b[7]);
            }
        }
    }

    function run(argv) {
        Quickshell.execDetached(argv);
    }

    function act(name) {
        sc.run([Quickshell.env("HOME") + "/.config/hypr/scripts/capture/shot-act.sh", name, sc.path]);
        sc.dismissed();
    }

    ClippingRectangle {
        id: thumb

        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        height: parent.height
        width: Math.min(parent.width * 0.42,
                        shot.implicitHeight > 0
                            ? height * shot.implicitWidth / shot.implicitHeight
                            : height * 16 / 9)
        radius: 14
        color: Colors.alpha(sc.tint, 0.12)
        border.width: 1
        border.color: Colors.alpha(Colors.fg, 0.16)

        property real rise: -34
        scale: 0.3
        rotation: -9
        transform: Translate { y: thumb.rise }
        Component.onCompleted: {
            thumb.rise = 0;
            thumb.scale = 1;
            thumb.rotation = 0;
        }
        Behavior on rise { Spring {} }
        Behavior on scale { Spring {} }
        Behavior on rotation { Spring {} }

        Image {
            id: shot
            anchors.fill: parent
            source: sc.url
            sourceSize: Qt.size(Math.ceil(width * 2), Math.ceil(height * 2))
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            mipmap: true
            smooth: true
        }

        Rectangle {
            id: flashOver
            anchors.fill: parent
            color: "white"
            opacity: 0.85
            Component.onCompleted: flashOver.opacity = 0
            Behavior on opacity { NumberAnimation { duration: 480; easing.type: Easing.OutCubic } }
        }

        HoverHandler {
            id: thumbHover
            cursorShape: grab.drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        }

        Rectangle {
            anchors.fill: parent
            radius: thumb.radius
            color: "transparent"
            border.width: 2
            border.color: Colors.alpha(sc.tint, 0.6)
            opacity: thumbHover.hovered ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.fast } }
        }
    }

    Item {
        id: carrier
        width: thumb.width
        height: thumb.height
        visible: false

        Drag.active: grab.drag.active
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.mimeData: ({ "text/uri-list": sc.url + "\r\n" })
        Drag.imageSource: sc.url
        Drag.onDragFinished: {
            carrier.x = 0;
            carrier.y = 0;
        }
    }

    MouseArea {
        id: grab
        anchors.fill: thumb
        drag.target: carrier
        drag.threshold: 6
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                sc.run(["kitty", "--class", "yazi", "-e", "yazi", sc.path]);
                sc.dismissed();
                return;
            }
            sc.run(["xdg-open", sc.path]);
        }
    }

    Column {
        anchors.left: thumb.right
        anchors.leftMargin: 14
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2

        Row {
            spacing: 8

            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: I18n.t("isle.shot.title") + (Prefs.shotSave ? "" : " · " + I18n.t("isle.shot.clip"))
                color: Colors.alpha(Colors.fg, 0.5)
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: 11
                font.capitalization: Font.AllUppercase
                font.letterSpacing: 0.4
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: sc.dims !== ""
                text: sc.dims
                color: Colors.alpha(Colors.fg, 0.75)
                font.family: Fonts.mono
                font.features: { "tnum": 1 }
                font.pixelSize: 11
            }
        }

        Row {
            spacing: 0
            x: -8

            IslandKey {
                glyph: "󱄺"
                size: sc.keySize
                onActivated: sc.act("ocr")
            }

            IslandKey {
                glyph: "󰆞"
                size: sc.keySize
                onActivated: sc.act("crop")
            }

            IslandKey {
                glyph: "󰂵"
                size: sc.keySize
                onActivated: sc.act("blur")
            }

            IslandKey {
                glyph: "󰈉"
                size: sc.keySize
                onActivated: sc.act("hide")
            }

            IslandKey {
                glyph: "󰁨"
                size: sc.keySize
                onActivated: sc.act("pretty")
            }

            IslandKey {
                glyph: "󰧶"
                size: sc.keySize
                onActivated: sc.act("lens")
            }

            IslandKey {
                glyph: "󰐃"
                size: sc.keySize
                onActivated: {
                    sc.run(["qs", "-c", "f", "ipc", "call", "pin", "open", sc.path]);
                    sc.dismissed();
                }
            }

            IslandKey {
                glyph: "󰩺"
                size: sc.keySize
                ink: Colors.bad
                onActivated: {
                    sc.run(["gio", "trash", sc.path]);
                    sc.dismissed();
                }
            }
        }
    }
}
