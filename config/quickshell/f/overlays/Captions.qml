import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    readonly property bool alive: pane.k > 0 || pane.open
    onAliveChanged: Hear.shown = root.alive
    Component.onDestruction: Hear.shown = false

    PanelWindow {
        id: win
        screen: root.only ?? Focus.screen
        visible: Hear.on || root.alive
        WlrLayershell.namespace: "qs-captions"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        anchors.bottom: true
        margins.bottom: Math.round((win.screen ? win.screen.height : 1080) * 0.075)
        implicitWidth: pane.room + 80
        implicitHeight: pane.height + 60

        CaptionPane {
            id: pane
            pinned: Hear.on && Hear.stage !== ""
            anchors.centerIn: parent
            room: Math.round(Math.min(980, (win.screen ? win.screen.width : 1920) * 0.46))
            pixelSize: Math.round((win.screen ? win.screen.height : 1080) * 0.0275)
        }

        Component.onCompleted: if (Hear.stage !== "") pane.done(-7, Hear.stage)

        Connections {
            target: Hear
            function onPart(id, sure, tail) { pane.part(id, sure, tail); }
            function onDone(id, text) { pane.done(id, text); }
            function onStageChanged() { if (Hear.stage !== "") pane.done(-7, Hear.stage); }
            function onOnChanged() { if (!Hear.on && Hear.trouble === "") pane.open = false; }
        }
    }
}
