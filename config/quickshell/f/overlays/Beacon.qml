import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root
    property var only: null
    PanelWindow {
        id: win
        screen: root.only ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-beacon"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: hit }
        property int side: 1
        property color tone: NotifHistory.appColor(win.cls)
        property string cls: ""
        readonly property var call: Glow.call
        function take() { if (win.call) { win.side = win.call.side; win.cls = win.call.cls; } }
        onCallChanged: win.take()
        Component.onCompleted: { win.take(); k = Qt.binding(() => win.call && !IslandBus.locked ? 1 : 0); Glow.shown = true; }
        Component.onDestruction: Glow.shown = false
        property real k: 0
        Behavior on k { NumberAnimation { duration: 1100; easing.type: Easing.InOutSine; onRunningChanged: if (!running && win.k === 0) Glow.shown = false } }
        anchors { top: true; bottom: true; left: win.side < 0; right: win.side > 0 }
        implicitWidth: 260
        ArtTint {
            id: art
            source: {
                if (win.cls === "") return "";
                const de = DesktopEntries.heuristicLookup(win.cls);
                return Quickshell.iconPath(de && de.icon ? de.icon : win.cls, true);
            }
            fallback: win.tone
        }
        ShaderEffect {
            anchors.fill: parent
            property real t: 0
            NumberAnimation on t { running: win.k > 0 && Glow.moving; loops: Animation.Infinite; from: 0; to: 4 * Math.PI; duration: 14000 }
            property real k: win.k
            property real side: win.side
            property vector2d size: Qt.vector2d(width, height)
            property vector4d tint: { const c = art.found ? art.color : win.tone; return Qt.vector4d(c.r, c.g, c.b, 1); }
            fragmentShader: Quickshell.shellPath("design/shaders/beacon.frag.qsb")
        }
        MouseArea {
            id: hit
            width: 5; height: 320
            anchors.verticalCenter: parent.verticalCenter
            x: win.side > 0 ? parent.width - width : 0
            enabled: win.call !== null
            cursorShape: Qt.PointingHandCursor
            onClicked: if (win.call) Wins.focus("0x" + win.call.addr)
        }
    }
}
