import QtQuick
import "root:/design"

ShaderEffect {
    property Item blobs: null
    property real gloss: 1
    property real swell: 1
    property real t: 0
    property real lampK: 0
    property vector4d lamp: Qt.vector4d(0, 0, 0, 1)
    property vector4d bead: Qt.vector4d(0, 0, 0, 0)
    property color tint: Colors.accent
    property matrix4x4 modes: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)

    property vector4d hand: Qt.vector4d(0, 0, 0, 0)
    property matrix4x4 near: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    property matrix4x4 far: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    property real live: 0

    property real corner: blobs ? blobs.corner : 12
    readonly property real bevel: Math.max(1, Math.min(corner, r0.w, 20))
    readonly property real fuse: blobs ? Math.max(0.001, blobs.fuse) : 6
    readonly property real count: blobs ? blobs.count : 0
    readonly property vector4d r0: blobs ? blobs.r0 : Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d r1: blobs ? blobs.r1 : Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d r2: blobs ? blobs.r2 : Qt.vector4d(0, 0, 0, 0)
    readonly property vector4d r3: blobs ? blobs.r3 : Qt.vector4d(0, 0, 0, 0)
    readonly property color fillColor: blobs ? blobs.fillColor : "black"
    readonly property real fillAlpha: blobs ? blobs.fillAlpha : 1
    readonly property color strokeColor: blobs ? blobs.strokeColor : "black"
    readonly property real strokeAlpha: blobs ? blobs.strokeAlpha : 0
    readonly property real stroke: blobs ? blobs.stroke : 0
    readonly property vector2d size: Qt.vector2d(width, height)

    anchors.fill: blobs
    visible: blobs !== null && count > 0
    property vector4d sun: Sun.key
    property color sunTint: Sun.tint
    property vector4d torch: Qt.vector4d(0, 0, 0, 0)
    readonly property Item home: Window.contentItem
    fragmentShader: "root:/design/shaders/liquid.frag.qsb"

    Window.onContentItemChanged: Dents.watch(Window.contentItem)
    Component.onCompleted: { Torch.join(this); Dents.watch(Window.contentItem); }
    Component.onDestruction: Torch.leave(this)
}
