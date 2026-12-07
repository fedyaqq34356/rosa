import QtQuick
import "root:/services"

Item {
    id: scrim

    readonly property bool cut: IslandBus.isleW > 0 && IslandBus.holdOwner !== null
    readonly property real hx: scrim.cut ? Math.round(IslandBus.isleX) : 0
    readonly property real hy: scrim.cut ? Math.round(IslandBus.isleY) : 0
    readonly property real hw: scrim.cut ? Math.round(IslandBus.isleW) : 0
    readonly property real hh: scrim.cut ? Math.round(IslandConfig.s("pillHeight") + 2) : 0
    readonly property real hr: scrim.cut ? Math.min(Math.round(IslandBus.isleR), scrim.hh, scrim.hw / 2) : 0

    Rectangle { color: "black"; width: scrim.width; height: scrim.hy }
    Rectangle { color: "black"; y: scrim.hy; width: scrim.hx; height: scrim.hh }
    Rectangle {
        color: "black"
        x: scrim.hx + scrim.hw
        y: scrim.hy
        width: Math.max(0, scrim.width - x)
        height: scrim.hh
    }
    Rectangle {
        color: "black"
        y: scrim.hy + scrim.hh
        width: scrim.width
        height: Math.max(0, scrim.height - y)
    }

    Item {
        x: scrim.hx
        y: scrim.hy
        width: scrim.hr
        height: scrim.hr
        visible: scrim.hr > 0.5
        clip: true
        Rectangle {
            x: -scrim.hr
            y: -scrim.hr
            width: scrim.hr * 4
            height: scrim.hr * 4
            radius: scrim.hr * 2
            color: "transparent"
            border.width: scrim.hr + 1.5
            border.color: "black"
        }
    }
    Item {
        x: scrim.hx + scrim.hw - scrim.hr
        y: scrim.hy
        width: scrim.hr
        height: scrim.hr
        visible: scrim.hr > 0.5
        clip: true
        Rectangle {
            x: -2 * scrim.hr
            y: -scrim.hr
            width: scrim.hr * 4
            height: scrim.hr * 4
            radius: scrim.hr * 2
            color: "transparent"
            border.width: scrim.hr + 1.5
            border.color: "black"
        }
    }
}
