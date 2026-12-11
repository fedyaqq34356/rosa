import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property var screenOverride: null
    property string phase: "idle"
    property real k: 0
    property real freed: 0
    readonly property bool want: Trash.shown

    Timer { id: closeDelay; interval: 1300 }
    onWantChanged: {
        if (root.want) {
            closeDelay.stop();
            root.phase = "idle";
            root.k = 0;
        } else {
            closeDelay.restart();
        }
        Sfx.panel(root.want);
    }

    function close() { Trash.shown = false; }

    function go() {
        if (root.phase !== "idle" || (!Trash.demo && Trash.count === 0))
            return;
        if (!Trash.empty())
            return;
        Sfx.swoosh();
        root.freed = Trash.bytes;
        root.phase = "drain";
        drainAnim.restart();
    }

    SequentialAnimation {
        id: drainAnim
        NumberAnimation { target: root; property: "k"; from: 0; to: 0.86; duration: 1500; easing.type: Easing.OutSine }
        ScriptAction { script: { root.phase = "done"; Sfx.isleOk(); } }
        NumberAnimation { target: root; property: "k"; to: 1; duration: 300; easing.type: Easing.OutSine }
        PauseAnimation { duration: 1300 }
        ScriptAction { script: root.close() }
    }

    IpcHandler {
        target: "trash"
        function toggle(): void { Trash.shown = !Trash.shown; }
        function open(): void { Trash.shown = true; }
        function close(): void { root.close(); }
        function empty(): void { if (Trash.shown) root.go(); else Trash.quick(); }
        function quick(): void { Trash.quick(); }
        function refresh(): void { Trash.refresh(); }
        function demo(on: int): void { Trash.demo = on !== 0; }
    }

    Loader {
        active: root.want || closeDelay.running

        sourceComponent: Component {
            PanelWindow {
                id: win
                WlrLayershell.namespace: "qs-trash"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: root.want ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                screen: root.screenOverride || Focus.screen

                anchors { top: true; bottom: true; left: true; right: true }
                exclusiveZone: -1
                color: "transparent"
                mask: Region { item: root.want ? all : none }
                Item { id: none; width: 0; height: 0 }
                Item { id: all; anchors.fill: parent }

                MouseArea {
                    anchors.fill: parent
                    enabled: root.want && root.phase === "idle"
                    onClicked: root.close()
                }

                IsleScrim {
                    anchors.fill: parent
                    opacity: 0
                    Component.onCompleted: opacity = Qt.binding(() => root.want ? 0.18 : 0)
                    Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
                }

                IsleDrip {
                    id: drip
                    anchors.fill: parent
                    open: root.want
                    cardW: 600
                    cardH: 236
                    radius: 34
                    glow: root.phase === "idle" ? Colors.accentAlt : Colors.accent

                    MouseArea { anchors.fill: parent }

                    Item {
                        focus: true
                        Component.onCompleted: forceActiveFocus()
                        Keys.onEscapePressed: if (root.phase === "idle") root.close()
                        Keys.onReturnPressed: root.go()
                        Keys.onDeletePressed: root.go()
                    }

                    FrameAnimation {
                        id: clock
                        running: drip.living
                        paused: running && Stage.gaming
                    }
                    readonly property real t: clock.elapsedTime

                    Item {
                        id: body
                        anchors.fill: parent
                        visible: root.phase === "idle" || root.k < 0.999

                        Row {
                            x: 28
                            y: 24
                            spacing: 10
                            Text {
                                text: "󰩹"
                                color: Colors.accentAlt
                                font.family: Fonts.glyph
                                font.pixelSize: Fonts.large
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: I18n.t("trash.title")
                                color: Colors.fg
                                font.family: Fonts.display
                                font.pixelSize: Fonts.large
                                font.weight: Font.DemiBold
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Column {
                            anchors.right: parent.right
                            anchors.rightMargin: 30
                            y: 18
                            spacing: 0
                            visible: Trash.count > 0 || root.phase !== "idle"
                            Text {
                                anchors.right: parent.right
                                text: (root.phase === "idle" ? Trash.count : Trash.lastCount)
                                      + " " + I18n.t("trash.files")
                                color: Colors.fg
                                font.family: Fonts.display
                                font.pixelSize: Fonts.medium
                                font.weight: Font.DemiBold
                                font.features: Fonts.nums
                            }
                            Text {
                                anchors.right: parent.right
                                text: Trash.size(root.phase === "idle" ? Trash.bytes : Trash.lastBytes)
                                color: Colors.alpha(Colors.fgDim, 0.65)
                                font.family: Fonts.mono
                                font.pixelSize: Fonts.small
                                font.features: Fonts.nums
                            }
                        }

                        Row {
                            id: tiles
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 70
                            spacing: 14
                            visible: Trash.recent.length > 0

                            Repeater {
                                model: Trash.recent

                                Item {
                                    id: tile
                                    required property var modelData
                                    required property int index
                                    width: 78
                                    height: 100
                                    transform: Translate {
                                        y: 2.5 * Math.sin(drip.t * 1.1 + tile.index * 0.9)
                                    }

                                    ClippingRectangle {
                                        width: 78
                                        height: 78
                                        radius: 20
                                        color: Colors.alpha(Colors.fg, 0.06)
                                        border.width: 1
                                        border.color: Colors.alpha(Colors.fg, 0.08)

                                        Image {
                                            anchors.fill: parent
                                            visible: tile.modelData.kind === "img"
                                            source: visible ? "file://" + tile.modelData.path : ""
                                            sourceSize.width: 160
                                            sourceSize.height: 160
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                            cache: false
                                        }
                                        Text {
                                            anchors.centerIn: parent
                                            visible: tile.modelData.kind !== "img"
                                            text: ({ vid: "󰈫", aud: "󰎈", zip: "󰗄", doc: "󰈙",
                                                     code: "󰅩", dir: "󰉋", file: "󰈔" })[tile.modelData.kind] || "󰈔"
                                            color: Colors.alpha(tile.index % 2 ? Colors.accent : Colors.accentAlt, 0.85)
                                            font.family: Fonts.glyph
                                            font.pixelSize: 30
                                        }
                                    }
                                    Text {
                                        y: 84
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        elide: Text.ElideMiddle
                                        text: tile.modelData.name
                                        color: Colors.alpha(Colors.fgDim, 0.7)
                                        font.family: Fonts.display
                                        font.pixelSize: Fonts.tiny
                                    }
                                }
                            }
                        }

                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 78
                            spacing: 6
                            visible: Trash.loaded && Trash.count === 0 && root.phase === "idle"
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "󰩹"
                                color: Colors.alpha(Colors.accentAlt, 0.5)
                                font.family: Fonts.glyph
                                font.pixelSize: 44
                                transform: Translate { y: 3 * Math.sin(drip.t * 1.3) }
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: I18n.t("trash.empty")
                                color: Colors.fg
                                font.family: Fonts.display
                                font.pixelSize: Fonts.medium
                            }
                        }

                        Rectangle {
                            id: btn
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 18
                            visible: Trash.count > 0 || root.phase !== "idle"
                            height: 34
                            width: btnText.implicitWidth + 44
                            radius: 17
                            readonly property bool hot: btnHover.hovered
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: Colors.alpha(Colors.accentAlt, btn.hot ? 0.5 : 0.28) }
                                GradientStop { position: 1; color: Colors.alpha(Colors.accent, btn.hot ? 0.5 : 0.28) }
                            }
                            border.width: 1
                            border.color: Colors.alpha(Colors.fg, btn.hot ? 0.22 : 0.1)
                            scale: btnTap.pressed ? 0.96 : 1
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                opacity: 0.35
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: Math.max(0, (drip.t * 0.25 % 1.6) - 0.5); color: "transparent" }
                                    GradientStop { position: Math.max(0.01, Math.min(1, (drip.t * 0.25 % 1.6) - 0.3)); color: Colors.alpha("white", 0.35) }
                                    GradientStop { position: Math.min(1, Math.max(0.02, (drip.t * 0.25 % 1.6) - 0.1)); color: "transparent" }
                                }
                            }

                            Text {
                                id: btnText
                                anchors.centerIn: parent
                                text: "󰆴  " + I18n.t("trash.clear")
                                color: "white"
                                font.family: Fonts.display
                                font.pixelSize: Fonts.text
                                font.weight: Font.DemiBold
                            }
                            HoverHandler { id: btnHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler { id: btnTap; onTapped: root.go() }
                        }
                    }

                    ShaderEffectSource {
                        id: bodyTex
                        sourceItem: body
                        hideSource: root.phase !== "idle"
                        live: true
                        visible: false
                    }

                    ShaderEffect {
                        anchors.fill: parent
                        visible: root.phase !== "idle" && root.k < 0.999
                        opacity: root.phase === "done" ? 1 - (root.k - 0.86) / 0.14 : 1
                        fragmentShader: Qt.resolvedUrl("../design/shaders/drain.frag.qsb")
                        blending: true
                        property var source: bodyTex
                        property vector2d size: Qt.vector2d(width, height)
                        property vector2d center: Qt.vector2d(width / 2, height / 2 + 6)
                        property real k: root.k
                        property real time: drip.t
                        property color color: Colors.accent
                        property color color2: Colors.accentAlt
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 10
                        opacity: root.phase === "done" ? 1 : 0
                        scale: root.phase === "done" ? 1 : 0.92
                        Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                        Behavior on scale { NumberAnimation { duration: 520; easing.type: Easing.OutCubic } }

                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 56
                            height: 56
                            Rectangle {
                                anchors.fill: parent
                                radius: 28
                                color: Colors.alpha(Colors.accent, 0.18)
                                border.width: 1.5
                                border.color: Colors.alpha(Colors.accent, 0.6)
                            }
                            CheckMark {
                                anchors.centerIn: parent
                                width: 26
                                height: 26
                                checked: root.phase === "done"
                                color: "white"
                                duration: 520
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: I18n.t("trash.done")
                            color: Colors.fg
                            font.family: Fonts.display
                            font.pixelSize: Fonts.medium
                            font.weight: Font.DemiBold
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: I18n.t("trash.freed") + " " + Trash.size(Trash.lastBytes)
                            color: Colors.alpha(Colors.fgDim, 0.7)
                            font.family: Fonts.display
                            font.pixelSize: Fonts.small
                        }
                    }
                }
            }
        }
    }
}
