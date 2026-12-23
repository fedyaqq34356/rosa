import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    property var fake: null
    PanelWindow {
        id: win
        screen: root.only ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-work"
        WlrLayershell.layer: WlrLayer.Top
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        mask: Region {}
        property var spots: ({})
        function look() {
            if (root.fake) { win.spots = root.fake; return; }
            Wins.fetch(list => {
                const out = {};
                for (const w of list)
                    if (w.mapped && !w.hidden && "" + w.workspace.id === Wins.activeWs && !w.fullscreen)
                        out[Glow.bare(w.address)] = Qt.rect(w.at[0] - win.screen.x, w.at[1] - win.screen.y, w.size[0], w.size[1]);
                win.spots = out;
            });
        }
        Component.onCompleted: win.look()
        Connections {
            target: Hyprland
            function onRawEvent(e) { if (/^(workspacev2|movewindowv2|openwindow|closewindow|changefloatingmode|fullscreen|activewindowv2)$/.test(e.name)) again.restart(); }
        }
        Timer { id: again; interval: 90; onTriggered: win.look() }
        Timer { interval: 1500; repeat: true; running: true; onTriggered: win.look() }

        Repeater {
            model: ScriptModel { values: Glow.works; objectProp: "id" }
            delegate: Item {
                id: it
                required property var modelData
                readonly property var spot: win.spots[it.modelData.addr] ?? null
                readonly property string end: it.modelData.end
                property real run: 0
                property real x0: 0
                property real flash: 0
                visible: it.spot !== null
                x: it.spot ? it.spot.x - 24 : 0
                y: it.spot ? it.spot.y - 24 : 0
                width: it.spot ? it.spot.width + 48 : 0
                height: it.spot ? it.spot.height + 48 : 0
                Timer { interval: 4000; running: it.end === ""; onTriggered: it.run = 1 }
                Behavior on run { NumberAnimation { duration: 900; easing.type: Easing.InOutSine } }
                NumberAnimation on x0 { running: it.run > 0 && it.end === "" && Glow.moving && it.visible; loops: Animation.Infinite; from: 0; to: 1; duration: 6400; easing.type: Easing.InOutSine }
                onEndChanged: if (it.end !== "") bye.start()
                Component.onCompleted: if (it.end !== "") bye.start()
                SequentialAnimation {
                    id: bye
                    ScriptAction { script: it.run = 0 }
                    NumberAnimation { target: it; property: "flash"; from: 0; to: 1; duration: 320; easing.type: Easing.OutCubic }
                    NumberAnimation { target: it; property: "flash"; to: 0; duration: 1300; easing.type: Easing.InOutSine }
                    ScriptAction { script: Glow.workGone(it.modelData) }
                }
                Repeater {
                    model: 4
                    ShaderEffect {
                        required property int index
                        readonly property int band: 44
                        x: index === 3 ? it.width - band : 0
                        y: index === 0 ? it.height - band : index === 1 ? 0 : band
                        width: index < 2 ? it.width : band
                        height: index < 2 ? band : Math.max(1, it.height - band * 2)
                        visible: index === 0 ? it.run > 0.004 || it.flash > 0.004 : it.flash > 0.004
                        property real rad: 14
                        property real t: 0
                        property real amb: 0
                        property vector2d half_: Qt.vector2d(it.width / 2 - 24, it.height / 2 - 24)
                        property vector2d view: Qt.vector2d(width, height)
                        property vector2d at: Qt.vector2d(x - it.width / 2, y - it.height / 2)
                        property vector2d pad: Qt.vector2d(20, 0)
                        property vector4d hue: Qt.vector4d(0, 0, 0, 0)
                        property vector4d burn: hue
                        property vector4d dawn: hue
                        property vector4d run: Qt.vector4d(Glow.moving ? it.x0 : 0.5, it.run * (it.end === "" ? 1 : 0.6), it.flash, 0)
                        readonly property color tone: it.end === "ok" ? Colors.good : it.end === "bad" ? Colors.bad : "#ffd9a8"
                        property vector4d runHue: Qt.vector4d(tone.r, tone.g, tone.b, 1)
                        property vector4d e0: hue
                        property vector4d e1: hue
                        property vector4d e2: hue
                        property vector4d e3: hue
                        property vector4d c0: hue
                        property vector4d c1: hue
                        property vector4d c2: hue
                        property vector4d c3: hue
                        fragmentShader: Quickshell.shellPath("design/shaders/rimlight.frag.qsb")
                    }
                }
            }
        }
    }
}
