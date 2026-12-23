import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    readonly property bool alive: Droplet.pulling || Droplet.hanging || Droplet.falling || drop.grown > 0
    onAliveChanged: Droplet.shown = root.alive
    Component.onCompleted: { Droplet.shown = root.alive; IslandBus.watch++; }
    Component.onDestruction: { Droplet.shown = false; IslandBus.watch--; }

    PanelWindow {
        id: win
        screen: root.only ?? Quickshell.screens.find(s => s.name === IslandBus.isleScreen) ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-timerdrop"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; left: true; right: true }
        implicitHeight: 760
        readonly property bool live: Droplet.hanging && !Droplet.pulling
        mask: Region {
            x: Math.round(drop.x + touch.x)
            y: Math.round(drop.y + touch.y)
            width: win.live ? touch.width : 0
            height: win.live ? touch.height : 0
        }

        readonly property real cx: IslandBus.isleW > 0 ? IslandBus.isleX + IslandBus.isleW / 2 : win.width / 2
        readonly property real base: IslandBus.isleW > 0 ? IslandBus.isleY + IslandBus.isleH : 40

        Item {
            id: drop
            readonly property real rad: 23
            readonly property real rest: drop.rad + 15
            property real grown: 0
            property real y1: 0
            property real neck: 1
            readonly property bool on: Droplet.pulling || Droplet.hanging
            readonly property real aim: Droplet.pulling ? Math.max(6, Droplet.pull) : Droplet.hanging ? drop.rest : 0

            x: win.cx - width / 2
            y: win.baseSlow - 2
            width: 150
            height: win.height - y

            onAimChanged: drop.follow()
            function follow() { if (!Droplet.falling) { go.stop(); go.to = drop.aim; go.duration = Droplet.pulling ? 90 : 900; go.start(); } }
            NumberAnimation { id: go; target: drop; property: "y1"; easing.type: Droplet.pulling ? Easing.OutCubic : Easing.InOutCubic }
            onOnChanged: if (drop.on) { drop.opacity = 1; drop.neck = 1; }
            states: State { when: drop.on || Droplet.falling; PropertyChanges { drop.grown: 1 } }
            transitions: Transition { NumberAnimation { property: "grown"; duration: 520; easing.type: Easing.InOutCubic } }

            SequentialAnimation {
                id: fall
                running: Droplet.falling
                NumberAnimation { target: drop; property: "neck"; to: 0; duration: 520; easing.type: Easing.InOutCubic }
                ScriptAction { script: IslandBus.ripple(win.cx, win.base, 1.4) }
                ParallelAnimation {
                    NumberAnimation { target: drop; property: "y1"; to: 640; duration: 820; easing.type: Easing.InQuad }
                    SequentialAnimation {
                        PauseAnimation { duration: 460 }
                        NumberAnimation { target: drop; property: "opacity"; to: 0; duration: 360; easing.type: Easing.InOutSine }
                    }
                }
                PropertyAction { target: drop; property: "y1"; value: 0 }
                ScriptAction {
                    script: {
                        Droplet.falling = false;
                        if (drop.on) { drop.opacity = 1; drop.neck = 1; drop.follow(); }
                    }
                }
            }

            ShaderEffect {
                id: shade
                anchors.fill: parent
                property vector2d size: Qt.vector2d(width, height)
                property vector2d drop: Qt.vector2d(width / 2, parent.y1)
                property real rad: parent.rad * (0.35 + 0.65 * parent.grown)
                property real neck: parent.neck * parent.grown * (1 - 0.55 * Math.min(1, Math.max(0, parent.y1 - parent.rest) / 260))
                property real root: Math.max(6, Math.min(34, IslandBus.isleW / 2 - IslandBus.isleR * 0.6))
                property real level: shade.fill
                property real sway: 0
                property real t: 0
                property real heat: Droplet.hanging && Droplet.left <= 60 ? 1 : Droplet.falling ? 1 : 0
                property color warm: Qt.tint("#ffc77a", Colors.alpha(Colors.accent, 0.4))
                readonly property real fill: Droplet.pulling ? Math.min(1, 0.12 + 0.88 * Math.max(0, Droplet.mark + 1) / Droplet.marks.length)
                    : Droplet.falling ? 0 : 0.06 + 0.94 * Droplet.share
                fragmentShader: Quickshell.shellPath("design/shaders/timerdrop.frag.qsb")
                Behavior on level { NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }
                Behavior on heat { NumberAnimation { duration: 1600; easing.type: Easing.InOutSine } }
                readonly property bool live: Droplet.pulling || Droplet.falling || go.running || hover.hovered || sway > 0.01
                states: State { when: Droplet.pulling || go.running || hover.hovered; PropertyChanges { shade.sway: 1 } }
                transitions: Transition { NumberAnimation { property: "sway"; duration: 1100; easing.type: Easing.InOutSine } }
                NumberAnimation on t { running: shade.live; from: shade.t; to: shade.t + 600; duration: 600000 }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.y1 - height / 2
                opacity: parent.grown * (Droplet.falling ? 0 : 1)
                visible: text !== ""
                text: Droplet.pulling && !Droplet.same ? (Droplet.minutes > 0 ? String(Droplet.minutes) : "")
                    : !Droplet.timer ? "" : Droplet.left >= 60 ? String(Math.ceil(Droplet.left / 60)) : String(Droplet.left)
                color: Droplet.timer && !Droplet.timer.running && !Droplet.pulling ? Qt.rgba(1, 1, 1, 0.5) : "#ffffff"
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: text.length > 2 ? 14 : 17
                font.weight: Font.DemiBold
                style: Text.Raised
                styleColor: "#66000000"
            }

            Item {
                id: touch
                width: 58
                height: 62
                x: (parent.width - width) / 2
                y: parent.y1 - 29
                HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: Droplet.toggle() }
                TapHandler { acceptedButtons: Qt.RightButton; onTapped: Droplet.cancel() }
                DragHandler {
                    target: null
                    xAxis.enabled: false
                    onActiveChanged: if (active) Droplet.grab(drop.rest); else Droplet.release()
                    onActiveTranslationChanged: if (active) {
                        Droplet.move(drop.rest + activeTranslation.y);
                        if (activeTranslation.y < -22) Droplet.cancel();
                    }
                }
            }
        }
        property real baseSlow: win.base
        Behavior on baseSlow { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
    }
}
