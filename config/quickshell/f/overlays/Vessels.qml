import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    readonly property var f: Islandd.flow
    Component.onCompleted: IslandBus.watch++
    Component.onDestruction: { Islandd.flowShown = false; IslandBus.watch--; }

    function human(b) {
        const u = I18n.t("flow.units").split(" ");
        let i = 0;
        while (b >= 1000 && i < u.length - 1) { b /= 1024; i++; }
        return (b < 10 && i > 1 ? b.toFixed(1) : Math.round(b)) + " " + u[i];
    }
    function time(s) {
        return s < 60 ? Math.max(1, Math.round(s)) + " " + I18n.t("flow.s") : s < 3600 ? Math.round(s / 60) + " " + I18n.t("flow.m")
            : Math.floor(s / 3600) + " " + I18n.t("flow.h") + " " + Math.round(s % 3600 / 60) + " " + I18n.t("flow.m");
    }

    PanelWindow {
        id: win
        screen: root.only ?? Quickshell.screens.find(s => s.name === IslandBus.isleScreen) ?? Focus.screen
        WlrLayershell.namespace: "qs-vessels"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; left: true; right: true }
        implicitHeight: 360
        mask: Region {}

        readonly property real cx: IslandBus.isleW > 0 ? IslandBus.isleX + IslandBus.isleW / 2 : win.width / 2
        property real base: (IslandBus.isleW > 0 ? IslandBus.isleY + IslandBus.isleH : 40) + (Droplet.shown ? 62 : Beads.shown ? 40 : 0)
        Behavior on base { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }

        Item {
            id: pair
            width: 210
            height: 128
            x: win.cx - width / 2
            y: win.base + 10 - 26 * (1 - pair.k)
            property real k: 0
            opacity: pair.k
            property bool ready: false
            Component.onCompleted: pair.ready = true
            states: State { when: pair.ready && root.f !== null; PropertyChanges { pair.k: 1 } }
            transitions: Transition { NumberAnimation { property: "k"; duration: 700; easing.type: Easing.InOutCubic } }
            onKChanged: Islandd.flowShown = pair.k > 0 || root.f !== null

            ShaderEffect {
                id: shade
                width: parent.width
                height: 74
                property vector2d size: Qt.vector2d(width, height)
                readonly property real gap: 34 + 38 * pair.k
                property vector2d a: Qt.vector2d(width / 2 - gap, 28)
                property vector2d b: Qt.vector2d(width / 2 + gap, 28)
                property real rad: 23
                property real sag: 28 * pair.k
                property real level: 0
                property real flow: 0
                property real sway: 1
                property real full: root.f && root.f.end && root.f.ok ? 1 : 0
                property real t: 0
                property color warm: Qt.tint("#ffc77a", Colors.alpha(Colors.accent, 0.4))
                fragmentShader: Quickshell.shellPath("design/shaders/vessels.frag.qsb")
                Behavior on level { NumberAnimation { duration: 900; easing.type: Easing.OutSine } }
                Behavior on flow { NumberAnimation { duration: 900; easing.type: Easing.InOutSine } }
                Behavior on full { NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }
                NumberAnimation on t { running: pair.k > 0; from: 0; to: 3600; duration: 3600000 }
            }

            Text {
                id: name
                anchors.horizontalCenter: parent.horizontalCenter
                y: 80
                width: Math.min(implicitWidth, 260)
                elide: Text.ElideMiddle
                textFormat: Text.PlainText
                color: "#ffffff"
                font.family: Fonts.display
                font.pixelSize: 13
                font.weight: Font.DemiBold
                style: Text.Outline
                styleColor: "#59000000"
            }
            Text {
                id: rest
                anchors.horizontalCenter: parent.horizontalCenter
                y: 99
                textFormat: Text.PlainText
                color: Qt.rgba(1, 1, 1, 0.82)
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: 12
                style: Text.Outline
                styleColor: "#59000000"
            }
        }

        Connections {
            target: root
            function onFChanged() { win.take(); }
        }
        Component.onCompleted: win.take()
        function take() {
            const f = root.f;
            if (!f) return;
            if (f.end) {
                shade.flow = 0;
                if (f.ok) { shade.level = 1; rest.text = I18n.t("flow.done"); }
                else rest.text = I18n.t("flow.cut");
                return;
            }
            shade.level = f.total > 0 ? f.done / f.total : 0;
            shade.flow = Math.max(0.12, Math.min(1, Math.log10(Math.max(1, f.rate / 1048576)) / 3));
            name.text = f.name + (f.n > 1 ? "  +" + (f.n - 1) : "");
            rest.text = f.rate < 20000 ? I18n.t("flow.wait") : root.human(f.rate) + "/" + I18n.t("flow.s") + "  ·  " + root.time((f.total - f.done) / f.rate);
        }
    }
}
