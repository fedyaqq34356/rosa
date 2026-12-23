import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    Component.onCompleted: { Slice.shown = true; IslandBus.watch++; if (Slice.phase === "open") arm.start(); }
    Component.onDestruction: { Slice.shown = false; IslandBus.watch--; }
    Timer { id: arm; interval: 90; onTriggered: play.start() }

    PanelWindow {
        id: win
        screen: Slice.scr ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-cut"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        mask: Region {}

        property real cut: 0
        property real gap: 0
        property real fade: 1

        SequentialAnimation {
            id: play
            NumberAnimation { target: win; property: "cut"; from: 0; to: 1; duration: 300; easing.type: Easing.InOutSine }
            NumberAnimation { target: win; property: "gap"; to: 1; duration: 420; easing.type: Easing.OutCubic }
            ScriptAction { script: Slice.cut() }
            PauseAnimation { duration: 140 }
            ParallelAnimation {
                NumberAnimation { target: win; property: "fade"; to: 0; duration: 380; easing.type: Easing.InOutSine }
                NumberAnimation { target: win; property: "gap"; to: 0; duration: 420; easing.type: Easing.InOutCubic }
            }
            ScriptAction { script: { Slice.phase = "idle"; Slice.shown = false; } }
        }

        Item {
            id: pane
            readonly property var w: Slice.win
            readonly property bool up: Slice.upright
            x: w ? w.at[0] - win.screen.x : 0
            y: w ? w.at[1] - win.screen.y : 0
            width: w ? w.size[0] : 1
            height: w ? w.size[1] : 1
            readonly property real line: (up ? width : height) * Slice.at
            readonly property real wide: 46 * win.gap

            ScreencopyView {
                id: shot
                anchors.fill: parent
                captureSource: Slice.win ? Wins.handleOf(Slice.win.address) : null
                visible: false
            }
            ShaderEffectSource { id: tex; sourceItem: shot; hideSource: true; visible: false; live: true }

            Repeater {
                model: 2
                delegate: Item {
                    id: half
                    required property int index
                    readonly property real push: (index ? 1 : -1) * pane.wide / 2
                    visible: shot.hasContent && win.gap > 0
                    opacity: Slice.phase === "close" ? win.fade : 1
                    clip: true
                    x: pane.up ? (index ? pane.line + push : 0) : 0
                    y: pane.up ? 0 : (index ? pane.line + push : 0)
                    width: pane.up ? (index ? pane.width - pane.line - push : pane.line + push) : pane.width
                    height: pane.up ? pane.height : (index ? pane.height - pane.line - push : pane.line + push)
                    ShaderEffectSource {
                        sourceItem: shot
                        width: pane.width; height: pane.height
                        x: pane.up ? (half.index ? -pane.line : half.push) : 0
                        y: pane.up ? 0 : (half.index ? -pane.line : half.push)
                    }
                }
            }

            BlackGlass {
                readonly property real long: pane.up ? pane.height : pane.width
                width: pane.up ? pane.wide + 6 : long
                height: pane.up ? long : pane.wide + 6
                x: pane.up ? pane.line - width / 2 : 0
                y: pane.up ? 0 : pane.line - height / 2
                rad: Math.min(width, height) / 2
                lampK: 0.5 * win.gap
                lamp: Qt.vector4d(width / 2, height / 2, 0, 1)
                visible: win.gap > 0.01
                opacity: win.fade
            }
            Rectangle {
                id: blade
                readonly property real long: (pane.up ? pane.height : pane.width) * win.cut
                width: pane.up ? 3 : long
                height: pane.up ? long : 3
                radius: 1.5
                x: pane.up ? pane.line - 1.5 : Slice.backwards ? pane.width - long : 0
                y: pane.up ? (Slice.backwards ? pane.height - long : 0) : pane.line - 1.5
                color: Qt.lighter(Colors.accent, 1.5)
                opacity: (1 - 0.55 * win.gap) * win.fade
            }
            Rectangle {
                width: pane.up ? 13 : blade.long
                height: pane.up ? blade.long : 13
                radius: 6.5
                x: blade.x - (pane.up ? 5 : 0); y: blade.y - (pane.up ? 0 : 5)
                color: Colors.accent
                opacity: 0.28 * (1 - 0.6 * win.gap) * win.fade
            }
        }
    }
}
