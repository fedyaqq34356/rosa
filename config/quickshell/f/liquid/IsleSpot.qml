import QtQuick
import "root:/services"

QtObject {
    id: spot
    property real span: 1920
    readonly property bool known: IslandBus.isleW > 0
    readonly property real x: spot.known ? IslandBus.isleX : spot.span / 2 - 55
    readonly property real y: spot.known ? IslandBus.isleY : 4
    readonly property real w: spot.known ? IslandBus.isleW : 110
    readonly property real h: spot.known ? IslandBus.isleH : 34
    readonly property real r: spot.known ? IslandBus.isleR : 17
    readonly property real cx: spot.x + spot.w / 2
    readonly property real cy: spot.y + spot.h / 2
    readonly property real base: spot.y + spot.h
}
