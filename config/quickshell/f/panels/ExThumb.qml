import Quickshell.Widgets
import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: th
    property var ctl: null
    property string path: ""
    property string kind: "file"
    property int size: 22
    property int glyphSize: Fonts.medium
    property real round: 6
    readonly property bool wants: th.kind === "img" || th.kind === "vid" || th.kind === "doc"
    property bool fallback: false
    onPathChanged: th.fallback = false

    Text {
        anchors.centerIn: parent
        visible: !th.wants || img.status !== Image.Ready
        text: th.ctl.glyphOf(th.kind)
        color: th.ctl.hueOf(th.kind)
        font.family: Fonts.glyph
        font.pixelSize: th.glyphSize
    }

    ClippingRectangle {
        anchors.centerIn: parent
        width: Math.min(th.size, img.paintedWidth || th.size)
        height: Math.min(th.size, img.paintedHeight || th.size)
        radius: th.round
        color: "transparent"
        visible: th.wants && img.status === Image.Ready
        opacity: img.status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 220 } }

        Image {
            id: img
            anchors.centerIn: parent
            width: th.size
            height: th.size
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            cache: true
            smooth: true
            sourceSize.width: th.size * 2
            sourceSize.height: th.size * 2
            source: !th.wants || th.path === "" ? ""
                  : th.fallback ? (th.kind === "img" ? th.ctl.url(th.path) : "")
                  : "file://" + th.ctl.thumbOf(th.path)
            onStatusChanged: if (img.status === Image.Error && !th.fallback) th.fallback = true
        }
    }
}
