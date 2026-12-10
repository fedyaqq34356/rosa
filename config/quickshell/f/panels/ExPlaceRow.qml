import Quickshell.Widgets
import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: pr
    property string path: ""
    property string glyph: ""
    property string label: ""
    property string extra: ""
    property var ctl: null
    property color hue: Colors.accent
    readonly property bool on: pr.ctl.dir === pr.path || (pr.path !== "/" && pr.path !== pr.ctl.home && pr.ctl.dir.startsWith(pr.path + "/"))
    width: parent ? parent.width : 0
    height: 36

    Rectangle {
        anchors.fill: parent
        radius: 12
        color: drop.containsDrag ? Colors.alpha(pr.path === pr.ctl.trashDir ? Colors.bad : Colors.good, 0.16) : pr.on ? Colors.alpha(pr.hue, 0.14) : Colors.alpha(Colors.fgDim, ph.hovered ? 0.06 : 0)
        border.width: pr.on || drop.containsDrag ? 1 : 0
        border.color: Colors.alpha(drop.containsDrag ? Colors.good : pr.hue, 0.32)
        Behavior on color { ColorAnimation { duration: 260 } }
    }
    HoverHandler { id: ph; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: pr.ctl.cd(pr.path) }
    DropArea {
        id: drop
        anchors.fill: parent
        onEntered: (d) => {
            pr.ctl.hoverDrop(pr.path, d);
            if (pr.path !== pr.ctl.trashDir && pr.path !== pr.ctl.dir) pr.ctl.springOver("place:" + pr.path, () => pr.ctl.cd(pr.path));
        }
        onPositionChanged: (d) => pr.ctl.hoverDrop(pr.path, d)
        onExited: { pr.ctl.leaveDrop(pr.path); pr.ctl.springOver("", null); }
        onDropped: (d) => pr.ctl.dropEvent(pr.path, d)
    }
    Rectangle {
        visible: pr.ctl.springKey === "place:" + pr.path
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 5
        width: (parent.width - 10) * pr.ctl.springT
        height: 3
        radius: 2
        color: Colors.good
        opacity: 0.8
    }
    Text {
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        text: pr.glyph
        color: pr.on ? pr.hue : Colors.fgDim
        opacity: pr.on ? 1 : 0.7
        font.family: Fonts.glyph
        font.pixelSize: Fonts.medium
    }
    Text {
        x: 40
        width: parent.width - 40 - (ex.visible ? ex.implicitWidth + 16 : 10)
        anchors.verticalCenter: parent.verticalCenter
        text: pr.label
        elide: Text.ElideRight
        color: pr.on ? Colors.fg : Colors.fgDim
        opacity: pr.on ? 1 : 0.8
        font.family: Fonts.display
        font.pixelSize: Fonts.headingSize
        font.weight: pr.on ? Font.DemiBold : Font.Normal
    }
    Text {
        id: ex
        visible: pr.extra !== ""
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        text: pr.extra
        color: Colors.fgDim
        opacity: 0.45
        font.family: Fonts.mono
        font.pixelSize: Fonts.tiny
    }
}
