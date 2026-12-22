import QtQuick
import "root:/design"

Item {
    id: card

    property real radius: Shape.modal
    property color glow: Colors.accent
    property color fill: "black"
    property real fillAlpha: 1
    property Item sense: card.parent
    property bool alive: true
    property real light: 0.6

    Item {
        id: form
        readonly property real pad: 8
        anchors.fill: parent
        anchors.margins: -form.pad

        readonly property real count: card.width > 1 && card.height > 1 ? 1 : 0
        readonly property real fuse: 0.001
        readonly property real corner: card.radius
        readonly property vector4d r0: Qt.vector4d(width / 2, height / 2, card.width / 2, card.height / 2)
        readonly property vector4d r1: Qt.vector4d(0, 0, 0, 0)
        readonly property vector4d r2: form.r1
        readonly property vector4d r3: form.r1
        readonly property color fillColor: card.fill
        readonly property real fillAlpha: card.fillAlpha
        readonly property color strokeColor: "black"
        readonly property real strokeAlpha: 0
        readonly property real stroke: 0
    }

    readonly property point at: card.sense
        ? form.mapFromItem(card.sense, palm.point.position.x, palm.point.position.y) : Qt.point(0, 0)

    LiquidSea {
        blobs: form
        glow: card.glow
        lampK: card.light
        touching: card.alive && palm.hovered
        touchX: card.at.x
        touchY: card.at.y
        pressed: thumb.active
    }

    HoverHandler { id: palm; parent: card.sense; enabled: card.alive }
    PointHandler { id: thumb; parent: card.sense; enabled: card.alive; acceptedButtons: Qt.LeftButton }
}
