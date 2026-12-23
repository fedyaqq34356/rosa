import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    property var fake: null
    onFakeChanged: if (root.fake) pad.go(root.fake.x, root.fake.y)
    Component.onCompleted: { Beam.shown = true; IslandBus.watch++; }
    Component.onDestruction: { if (Beam.last === "pick") Beam.shown = false; IslandBus.watch--; }

    PanelWindow {
        id: win
        screen: root.only ?? Quickshell.screens.find(s => s.name === Beam.output) ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-inkdrop"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Beam.mode === "pick" && !root.only ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        mask: Region { item: Beam.mode === "pick" ? pad : null }

        property color ink: "#000000"
        property string hex: ""
        property bool met: false
        property bool taken: false
        property real k: Beam.mode === "pick" && win.met ? 1 : 0
        Behavior on k { NumberAnimation { duration: 460; easing.type: Easing.OutCubic; onRunningChanged: if (!running && win.k === 0 && Beam.mode !== "pick") Beam.shown = false } }
        Connections { target: Beam; function onModeChanged() { if (Beam.mode !== "pick" && win.k === 0) Beam.shown = false; } }

        Canvas {
            id: eye
            width: 1; height: 1
            opacity: 0
            renderStrategy: Canvas.Immediate
            property real sx: 0
            property real sy: 0
            readonly property string src: "file://" + Beam.shot
            Component.onCompleted: { eye.unloadImage(eye.src); eye.loadImage(eye.src); }
            Component.onDestruction: eye.unloadImage(eye.src)
            onImageLoaded: eye.requestPaint()
            onPaint: {
                if (!eye.isImageLoaded(eye.src)) return;
                const c = eye.getContext("2d"), s = win.screen.devicePixelRatio;
                c.drawImage(eye.src, Math.floor(eye.sx * s), Math.floor(eye.sy * s), 1, 1, 0, 0, 1, 1);
                const d = c.getImageData(0, 0, 1, 1).data;
                win.ink = Qt.rgba(d[0] / 255, d[1] / 255, d[2] / 255, 1);
                const h = v => ("0" + v.toString(16)).slice(-2);
                win.hex = "#" + h(d[0]) + h(d[1]) + h(d[2]);
            }
        }

        MouseArea {
            id: pad
            anchors.fill: parent
            focus: true
            hoverEnabled: true
            cursorShape: Qt.CrossCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            Keys.onEscapePressed: Beam.stop()
            function go(x, y) {
                if (!win.met) { drop.cx = x; drop.cy = y; win.met = true; }
                eye.sx = x; eye.sy = y;
                eye.requestPaint();
            }
            onEntered: pad.go(mouseX, mouseY)
            onPositionChanged: m => pad.go(m.x, m.y)
            onClicked: m => {
                if (m.button === Qt.RightButton || win.hex === "") { Beam.stop(); return; }
                win.taken = true;
                Beam.took(win.hex);
            }
        }

        FrameAnimation {
            running: win.met && !win.taken
            onTriggered: {
                const e = 1 - Math.exp(-Math.min(0.05, frameTime) / 0.075);
                drop.cx += (eye.sx - drop.cx) * e;
                drop.cy += (eye.sy - drop.cy) * e;
            }
        }

        Item {
            id: drop
            property real cx: 0
            property real cy: 0
            property real side: eye.sx > win.width - 250 ? -1 : 1
            property real lift: eye.sy < 120 ? 1 : -1
            Behavior on side { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }
            Behavior on lift { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }
            property real fly: win.taken ? 1 : 0
            Behavior on fly { NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }
            width: 84; height: 84
            x: (cx + side * 62) * (1 - fly) + win.width / 2 * fly - 42
            y: (cy + lift * 52) * (1 - fly) + 26 * fly - 42
            opacity: Math.min(1, win.k * 1.6)
            scale: 0.55 + 0.45 * win.k

            ShaderEffect {
                id: fx
                anchors.fill: parent
                blending: true
                property real t: 0
                NumberAnimation on t { running: fx.visible && win.k > 0; loops: Animation.Infinite; from: 0; to: 2 * Math.PI; duration: 6000 }
                property real fill: win.k
                property color tone: win.ink
                Behavior on tone { ColorAnimation { duration: 160 } }
                property vector4d ink: Qt.vector4d(tone.r, tone.g, tone.b, 1)
                fragmentShader: Quickshell.shellPath("design/shaders/inkdrop.frag.qsb")
            }
        }
        Rectangle {
            readonly property real gap: 40
            x: drop.x + 42 + (drop.side > 0 ? gap : -gap - width)
            y: drop.y + 42 - height / 2
            width: code.width + 24; height: 30; radius: 15
            color: "#0a0b0d"
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.12)
            opacity: win.taken ? 0 : Math.max(0, win.k * 2 - 1)
            Text { id: code; anchors.centerIn: parent; text: win.hex; color: "#f2f2f2"; font.family: Fonts.mono; font.pixelSize: 14 }
        }
    }
}
