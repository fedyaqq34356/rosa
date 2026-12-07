import QtQuick
import "root:/services"

Scale {
    id: sink

    property real k: 1
    property real fallbackX: 960
    property real offX: 0
    property real offY: 0

    readonly property real kk: Math.max(0, Math.min(1, sink.k))
    readonly property bool known: IslandBus.isleW > 0

    origin.x: (sink.known ? IslandBus.isleX + IslandBus.isleW / 2 : sink.fallbackX) - sink.offX
    origin.y: (sink.known ? IslandBus.isleY + IslandBus.isleH / 2 : 30) - sink.offY
    xScale: 0.05 + 0.95 * Math.pow(sink.kk, 0.55)
    yScale: 0.01 + 0.99 * Math.pow(sink.kk, 1.7)
}
