import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root

    property var screenOverride: null
    readonly property bool want: Phone.ringing
    property bool up: false
    property string who: ""

    onWantChanged: {
        if (root.want) {
            win.held = Focus.screen;
            root.who = Phone.who;
            root.up = true;
        }
        body.target = root.want ? 1 : 0;
    }
    Connections {
        target: Phone
        function onWhoChanged() { if (Phone.who !== "") root.who = Phone.who; }
    }
    onUpChanged: IslandBus.watch = Math.max(0, IslandBus.watch + (root.up ? 1 : -1))
    Component.onDestruction: if (root.up) IslandBus.watch = Math.max(0, IslandBus.watch - 1)

    PanelWindow {
        id: win

        property var held: null
        WlrLayershell.namespace: "qs-call"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        screen: root.screenOverride || win.held || Focus.screen
        visible: root.up
        anchors { top: true; left: true; right: true }
        implicitHeight: 250
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: root.want ? catcher : null }

        IsleSpot { id: isle; span: win.width }

        function ease(v, a, b) {
            const x = Math.max(0, Math.min(1, (v - a) / (b - a)));
            return x * x * x * (x * (x * 6 - 15) + 10);
        }

        MorphSpring {
            id: body
            response: 0.62
            damping: 0.9
            closeMs: 620
            onRunningChanged: if (!body.running && !root.want && body.value < 0.01) root.up = false
        }

        readonly property real g: Math.max(0, Math.min(1.05, body.value))
        readonly property real wide: win.ease(win.g, 0, 0.7)
        readonly property real cups: win.ease(win.g, 0.32, 1)
        readonly property real leak: win.ease(win.g, 0.6, 1)
        property real t: 0
        property real beat: 0

        readonly property real shake: {
            const s = win.beat;
            const k = Math.exp(-Math.pow((s - 0.28) / 0.17, 2)) + Math.exp(-Math.pow((s - 0.86) / 0.17, 2));
            return k * Math.sin(win.t * 46) * 0.026 * win.cups;
        }

        FrameAnimation {
            running: root.up
            onTriggered: {
                const dt = Math.min(0.05, frameTime);
                win.t += dt;
                win.beat = (win.beat + dt) % 2.4;
            }
        }
        Connections {
            target: root
            function onUpChanged() { win.beat = 0; win.t = 0; }
        }

        ShaderEffect {
            id: ink
            width: 520
            height: win.height
            x: Math.round(isle.cx - ink.width / 2)
            blending: true
            fragmentShader: "root:/design/shaders/handset.frag.qsb"

            readonly property real cy: isle.cy + 6 * win.wide
            property vector2d size: Qt.vector2d(ink.width, ink.height)
            property vector4d isle: Qt.vector4d(ink.width / 2, ink.cy, isleW / 2, isleH / 2)
            readonly property real isleW: win.spotW
            readonly property real isleH: win.spotH
            property real isleR: win.spotR
            property real g: win.wide
            property real cups: win.cups
            property real tilt: win.shake
            property real t: win.t
            property real wave: Math.max(0, Math.min(1, (win.beat - 0.2) / 1.5))
            property vector4d no: Qt.vector4d(ink.width / 2 + 113, ink.cy + 40 + 62 * no1.value, 19 * no1.value * hot.k, 15)
            property vector4d hush: Qt.vector4d(ink.width / 2 - 113, ink.cy + 40 + 62 * no2.value, 19 * no2.value * calm.k, 15)
            property vector4d rim: Qt.vector4d(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.35 * win.cups)
            property vector4d red: Qt.vector4d(0.90, 0.22, 0.20, no1.value)
        }

        readonly property real spotW: isle.w
        readonly property real spotH: isle.h
        readonly property real spotR: isle.r

        component Leak: QtObject {
            property real value: 0
        }
        Leak {
            id: no1
            value: Phone.refuse || win.keepNo ? win.leak : 0
            Behavior on value { enabled: root.want; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        }
        Leak {
            id: no2
            value: win.leak
            Behavior on value { enabled: root.want; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
        }
        property bool keepNo: false
        Connections {
            target: root
            function onWantChanged() {
                win.keepNo = !root.want && no1.value > 0.3;
            }
        }

        Column {
            x: Math.round(isle.cx - width / 2)
            y: Math.round(ink.cy + 24)
            width: 140
            spacing: 1
            opacity: win.ease(win.g, 0.72, 1)
            transform: Translate { y: 8 * (1 - win.ease(win.g, 0.6, 1)) }

            Item {
                width: parent.width
                height: 56
                Text {
                    anchors.centerIn: parent
                    width: parent.width
                    text: root.who
                    color: Colors.fg
                    font.family: Fonts.display
                    font.pixelSize: 17
                    font.weight: Font.DemiBold
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    style: Text.Outline
                    styleColor: Colors.alpha("#000000", 0.55)
                }
            }
        }

        component Glyph: Text {
            color: "#ffffff"
            font.family: Fonts.glyph
            font.pixelSize: 17
        }
        Glyph {
            x: Math.round(isle.cx + 113 - width / 2)
            y: Math.round(ink.no.y - height / 2)
            text: "\u{f03f5}"
            opacity: win.ease(no1.value, 0.6, 1)
        }
        Glyph {
            x: Math.round(isle.cx - 113 - width / 2)
            y: Math.round(ink.hush.y - height / 2)
            text: "\u{f009b}"
            opacity: win.ease(no2.value, 0.6, 1)
        }

        Item {
            id: catcher
            x: ink.x + 90
            width: ink.width - 180
            height: 170
        }
        component Tap: MouseArea {
            property real k: containsMouse ? 1.16 : 1
            Behavior on k { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            width: 52
            height: 52
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
        }
        Tap {
            id: hot
            x: isle.cx + 113 - 26
            y: ink.no.y - 26
            enabled: root.want && no1.value > 0.8
            onClicked: Phone.hangUp()
        }
        Tap {
            id: calm
            x: isle.cx - 113 - 26
            y: ink.hush.y - 26
            enabled: root.want && no2.value > 0.8
            onClicked: Phone.hush()
        }
    }
}
