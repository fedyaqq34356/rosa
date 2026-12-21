import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: pick

    property bool on: false
    property real x0: 0
    property real y0: 0
    property real x1: 0
    property real y1: 0
    property bool drawing: false
    signal picked(rect area)
    signal cancelled()

    visible: opacity > 0.01
    opacity: pick.on ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 160 } }
    onOnChanged: if (pick.on) { pick.drawing = false; pick.x0 = pick.x1 = pick.y0 = pick.y1 = 0; }

    readonly property real lx: Math.min(pick.x0, pick.x1)
    readonly property real ly: Math.min(pick.y0, pick.y1)
    readonly property real w: Math.abs(pick.x1 - pick.x0)
    readonly property real h: Math.abs(pick.y1 - pick.y0)
    readonly property color shade: Qt.rgba(0, 0, 0, 0.42)

    Rectangle { x: 0; y: 0; width: parent.width; height: pick.ly; color: pick.shade }
    Rectangle { x: 0; y: pick.ly + pick.h; width: parent.width; height: parent.height - y; color: pick.shade }
    Rectangle { x: 0; y: pick.ly; width: pick.lx; height: pick.h; color: pick.shade }
    Rectangle { x: pick.lx + pick.w; y: pick.ly; width: parent.width - x; height: pick.h; color: pick.shade }

    Rectangle {
        x: pick.lx - 2; y: pick.ly - 2
        width: pick.w + 4; height: pick.h + 4
        visible: pick.drawing
        color: "transparent"
        radius: 8
        border.width: 2
        border.color: Colors.alpha(Colors.fg, 0.9)
    }

    MouseArea {
        anchors.fill: parent
        enabled: pick.on
        cursorShape: Qt.CrossCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: e => {
            if (e.button === Qt.RightButton) { pick.cancelled(); return; }
            pick.x0 = pick.x1 = e.x;
            pick.y0 = pick.y1 = e.y;
            pick.drawing = true;
        }
        onPositionChanged: e => { if (pick.drawing) { pick.x1 = e.x; pick.y1 = e.y; } }
        onReleased: {
            if (!pick.drawing)
                return;
            pick.drawing = false;
            if (pick.w > 14 && pick.h > 10)
                pick.picked(Qt.rect(pick.lx, pick.ly, pick.w, pick.h));
            else
                pick.cancelled();
        }
    }
}
