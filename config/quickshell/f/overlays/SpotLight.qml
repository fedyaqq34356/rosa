import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    readonly property bool wanted: (Beam.mode === "find" || Beam.mode === "stage") && (Beam.placed || Beam.pane !== null)
    Component.onCompleted: { Beam.shown = true; IslandBus.watch++; win.ready = true; }
    Component.onDestruction: { if (Beam.last === "light") Beam.shown = false; IslandBus.watch--; }

    PanelWindow {
        id: win
        screen: root.only ?? Quickshell.screens.find(s => s.name === Beam.output) ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-beam"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        mask: Region {}

        property bool ready: false
        readonly property bool on: win.ready && root.wanted
        readonly property bool find: Beam.mode === "find"
        readonly property bool pane: Beam.aim === "window" && Beam.pane !== null
        property bool lamp: false

        readonly property real toX: win.pane ? Beam.pane.x + Beam.pane.width / 2 : Beam.x
        readonly property real toY: win.pane ? Beam.pane.y + Beam.pane.height / 2 : Beam.y
        readonly property real toW: win.pane ? Beam.pane.width / 2 : win.lamp ? 54 : 190
        readonly property real toH: win.pane ? Beam.pane.height / 2 : win.lamp ? 54 : 190

        property real glide: 1
        property real fromX: 0; property real fromY: 0
        property real cx: 0; property real cy: 0
        property real hw: 54; property real hh: 54
        Behavior on hw { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }
        Behavior on hh { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }
        onToWChanged: win.hw = win.toW
        onToHChanged: win.hh = win.toH
        onPaneChanged: { win.fromX = win.cx; win.fromY = win.cy; slide.restart(); }
        NumberAnimation { id: slide; target: win; property: "glide"; from: 0; to: 1; duration: 620; easing.type: Easing.InOutCubic }
        FrameAnimation {
            running: win.on || win.k > 0
            onTriggered: {
                const e = 1 - Math.exp(-Math.min(0.05, frameTime) / 0.045);
                if (slide.running) {
                    win.cx = win.fromX + (win.toX - win.fromX) * win.glide;
                    win.cy = win.fromY + (win.toY - win.fromY) * win.glide;
                    return;
                }
                if (Math.abs(win.toX - win.cx) > 0.05) win.cx += (win.toX - win.cx) * e;
                if (Math.abs(win.toY - win.cy) > 0.05) win.cy += (win.toY - win.cy) * e;
            }
        }

        property real k: 0
        Behavior on k { NumberAnimation { duration: 520; easing.type: Easing.InOutSine; onRunningChanged: if (!running && win.k === 0) win.gone() } }
        property real beam: 0
        Behavior on beam { NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }
        property real reach: 0
        NumberAnimation { id: shoot; target: win; property: "reach"; from: 0; to: 1; duration: 520; easing.type: Easing.InOutCubic }

        function gone() { if (!win.on) Beam.shown = false; }
        onOnChanged: {
            if (win.on) {
                win.lamp = win.find;
                win.cx = win.toX; win.cy = win.toY; win.hw = win.toW; win.hh = win.toH;
                shoot.restart();
                win.beam = win.find ? 1 : 0;
                win.k = 1;
                if (win.find) rest.restart();
            } else { win.k = 0; win.beam = 0; }
        }
        onFindChanged: if (win.on) {
            win.lamp = win.find;
            win.beam = win.find ? 1 : 0;
            if (win.find) rest.restart(); else rest.stop();
        }
        Connections {
            target: Beam
            function onAgain() { rest.restart(); }
            function onModeChanged() { if (Beam.mode === "idle" && win.k === 0) win.gone(); }
        }
        Timer { id: rest; interval: 2200; onTriggered: if (Beam.mode === "find") Beam.stop() }

        ShaderEffect {
            id: fx
            anchors.fill: parent
            blending: true
            visible: win.k > 0.002
            property real t: 0
            NumberAnimation on t { running: fx.visible && win.beam > 0; loops: Animation.Infinite; from: 0; to: 2 * Math.PI; duration: 7000 }
            property real dark: win.k * (win.lamp ? 0.42 : 0.66)
            property real beam: win.beam * win.k
            property real rad: win.pane ? 14 : 400
            property real soft: win.pane ? 26 : win.lamp ? 34 : 110
            property real reach: win.reach
            property vector2d view: Qt.vector2d(width, height)
            property vector2d src: Qt.vector2d(width / 2, 34)
            property vector2d at: Qt.vector2d(win.cx, win.cy)
            property vector2d half_: Qt.vector2d(win.hw, win.hh)
            property vector4d tint: Qt.vector4d(1.0, 0.93, 0.80, 1)
            Behavior on soft { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }
            fragmentShader: Quickshell.shellPath("design/shaders/spot.frag.qsb")
        }
    }
}
