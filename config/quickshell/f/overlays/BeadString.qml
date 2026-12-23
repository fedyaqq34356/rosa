import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    Component.onCompleted: { Beads.shown = Qt.binding(() => Beads.items.count > 0); IslandBus.watch++; }
    Component.onDestruction: { Beads.shown = false; IslandBus.watch--; }

    PanelWindow {
        id: win
        screen: root.only ?? Quickshell.screens.find(s => s.name === IslandBus.isleScreen) ?? Focus.screen
        WlrLayershell.namespace: "qs-beads"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; left: true; right: true }
        implicitHeight: 340
        mask: Region { item: Beads.count > 0 ? grip : null }

        readonly property real step: 27
        readonly property real cx: IslandBus.isleW > 0 ? IslandBus.isleX + IslandBus.isleW / 2 : win.width / 2
        property real base: IslandBus.isleW > 0 ? IslandBus.isleY + IslandBus.isleH : 40
        Behavior on base { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        property real aside: Droplet.shown ? Beads.count * win.step / 2 + 34 : 0
        Behavior on aside { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }

        property var over: null
        Item {
            id: grip
            x: win.cx + win.aside - width / 2
            y: win.base
            width: Beads.count * win.step + 12
            height: 44
            HoverHandler { onHoveredChanged: Beads.held = hovered }
            Component.onDestruction: Beads.held = false
        }

        Repeater {
            model: Beads.items
            delegate: Item {
                id: bead
                required property int id
                required property string text
                required property int gone
                required property int turn
                required property int index
                readonly property int place: {
                    Beads.count;
                    let n = 0;
                    for (let i = 0; i < bead.index; i++) if (Beads.items.get(i).gone === 0) n++;
                    return n;
                }
                property real kept: 0
                onSlotChanged: if (bead.gone === 0) bead.kept = bead.slot
                property real slot: bead.gone === 2 ? 0 : bead.gone === 1 ? bead.kept : (bead.place - (Beads.count - 1) / 2) * win.step
                property real fly: 0
                property real out: 0
                property int lag: 0

                width: 60
                height: 120
                x: win.cx + win.aside + bead.slot * bead.fly - width / 2
                y: win.base - 2
                opacity: bead.gone === 1 ? 1 - bead.out : 1
                Behavior on slot { enabled: bead.fly > 0.02 && bead.gone !== 1; NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }

                Component.onCompleted: born.start()
                NumberAnimation { id: born; target: bead; property: "fly"; from: 0; to: 1; duration: 980; easing.type: Easing.InOutCubic }
                onGoneChanged: if (bead.gone !== 0) leave.start()
                SequentialAnimation {
                    id: leave
                    PauseAnimation { duration: bead.gone === 2 ? bead.turn * 45 : 0 }
                    NumberAnimation { target: bead; property: "out"; to: 1; duration: 640; easing.type: bead.gone === 1 ? Easing.InQuad : Easing.InOutCubic }
                    ScriptAction { script: Beads.forget(bead.id) }
                }

                ShaderEffect {
                    anchors.fill: parent
                    property vector2d size: Qt.vector2d(width, height)
                    property vector2d drop: Qt.vector2d(width / 2, bead.gone === 1 ? 24 + 70 * bead.out : -10 + 34 * bead.fly * (bead.gone === 2 ? 1 - bead.out : 1))
                    property real rad: 10
                    readonly property real tie: bead.gone === 2 ? Math.max(1 - bead.fly, bead.out) : 1 - bead.fly
                    property real neck: Math.max(0, Math.min(1, (tie - 0.25) / 0.5))
                    property real root: 12
                    property real level: hover.hovered ? 0.8 : 0.46
                    property real sway: 0
                    property real t: 0
                    property real heat: 0
                    property color warm: Qt.tint("#ffc77a", Colors.alpha(Colors.accent, 0.4))
                    fragmentShader: Quickshell.shellPath("design/shaders/timerdrop.frag.qsb")
                    Behavior on level { NumberAnimation { duration: 420; easing.type: Easing.InOutSine } }
                }
                Item {
                    x: 17; y: 8; width: 26; height: 32
                    enabled: bead.gone === 0
                    HoverHandler {
                        id: hover
                        cursorShape: Qt.PointingHandCursor
                        onHoveredChanged: if (hovered) win.over = bead.id; else if (win.over === bead.id) win.over = null
                    }
                    TapHandler { onTapped: { if (win.over === bead.id) win.over = null; Beads.drop(bead.id, 1); } }
                }
            }
        }

        Rectangle {
            id: peek
            property string text: ""
            readonly property int at: win.over === null ? -1 : Beads.at(win.over)
            onAtChanged: if (at >= 0) peek.text = Beads.items.get(at).text.trim().replace(/\s+/g, " ").slice(0, 160)
            x: Math.max(12, Math.min(win.width - width - 12, win.cx + win.aside - width / 2))
            y: win.base + 46
            width: Math.min(460, line.implicitWidth + 32)
            height: 34
            radius: 17
            color: "black"
            opacity: peek.at >= 0 ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.InOutSine } }
            Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            Text {
                id: line
                anchors { left: parent.left; right: parent.right; margins: 16; verticalCenter: parent.verticalCenter }
                text: peek.text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Qt.rgba(1, 1, 1, 0.92)
                font.family: Fonts.display
                font.pixelSize: 13
            }
        }
    }
}
