import QtQuick
import "root:/design"

ShaderEffect {
    id: aqua

    property var src: null
    property real bx: 0
    property real by: 0
    property real hw: 10
    property real hh: 10
    property real tx: 0
    property real ty: 0
    property real tr: 0
    property real tfuse: 14

    property bool rooted: false
    property real ix: 0
    property real iy: 0
    property real iw: 0
    property real ih: 0
    property real isleR: 18

    property real corner: 12
    property real fuse: 20
    property real wob: 0
    property real lens: 0
    property real t: 0
    property real ring: 0
    property real ringK: 0
    property real ink: 0
    property real gloss: 1
    property vector4d crop: Qt.vector4d(0, 0, 1, 1)
    property color rimColor: Colors.accent
    property real rimK: 0

    readonly property real pad: 14 + aqua.wob
    readonly property real x0: Math.floor(Math.min(aqua.bx - aqua.hw, aqua.tr > 0.5 ? aqua.tx - aqua.tr : 1e6, aqua.rooted ? aqua.ix : 1e6) - aqua.pad)
    readonly property real y0: Math.floor(Math.min(aqua.by - aqua.hh, aqua.tr > 0.5 ? aqua.ty - aqua.tr : 1e6, aqua.rooted ? aqua.iy : 1e6) - aqua.pad)
    readonly property real x1: Math.ceil(Math.max(aqua.bx + aqua.hw, aqua.tr > 0.5 ? aqua.tx + aqua.tr : -1e6, aqua.rooted ? aqua.ix + aqua.iw : -1e6) + aqua.pad)
    readonly property real y1: Math.ceil(Math.max(aqua.by + aqua.hh, aqua.tr > 0.5 ? aqua.ty + aqua.tr : -1e6, aqua.rooted ? aqua.iy + aqua.ih : -1e6) + aqua.pad)

    x: aqua.x0
    y: aqua.y0
    width: aqua.x1 - aqua.x0
    height: aqua.y1 - aqua.y0

    blending: true
    fragmentShader: "root:/design/shaders/aqua.frag.qsb"

    property vector2d size: Qt.vector2d(width, height)
    property vector2d origin: Qt.vector2d(x, y)
    property vector4d body: Qt.vector4d(aqua.bx, aqua.by, aqua.hw, aqua.hh)
    property vector4d tail: Qt.vector4d(aqua.tx, aqua.ty, aqua.tr, aqua.tfuse)
    property vector4d isle: aqua.rooted ? Qt.vector4d(aqua.ix + aqua.iw / 2, aqua.iy + aqua.ih / 2, aqua.iw / 2, aqua.ih / 2)
                                        : Qt.vector4d(0, 0, 0, 0)
    property vector4d rim: Qt.vector4d(aqua.rimColor.r, aqua.rimColor.g, aqua.rimColor.b, aqua.rimK)
}
