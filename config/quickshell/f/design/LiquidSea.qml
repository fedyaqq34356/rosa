import QtQuick
import "root:/services"

LiquidBody {
    id: sea

    property color glow: Colors.accent
    property bool poured: visible
    property bool touching: false
    property real touchX: 0
    property real touchY: 0
    property bool pressed: false
    property real lean: 0

    readonly property real spanX: Math.max(20, sea.r0.z * 2)
    readonly property real spanY: Math.max(8, sea.r0.w * 2)
    readonly property bool running: sea.visible && !Stage.gaming

    tint: sea.glow
    lampK: 0.6
    lamp: Qt.vector4d(sea.r0.z, 0, 0, 1)
    modes: sim.field
    hand: rings.hand
    near: rings.near
    far: rings.far
    live: rings.live

    function splashAt(x, y, amp) { rings.drop(x, y, amp); }

    onPouredChanged: if (sea.poured) splash.restart()
    Component.onCompleted: if (sea.poured) splash.restart()

    Timer {
        id: splash
        interval: 90
        onTriggered: if (sea.poured) rings.drop(sea.spanX / 2, 14, 3.4)
    }

    LiquidSim {
        id: sim
        allowed: sea.running
        spanX: sea.spanX
        spanY: sea.spanY
        depth: Math.min(46, 5 + sea.spanY * 0.18)
        driftX: sea.lean * 14
    }

    LiquidRings {
        id: rings
        allowed: sea.running
        spanX: sea.spanX
        spanY: sea.spanY
        touching: sea.touching
        touchX: sea.touchX - sea.r0.x + sea.r0.z
        touchY: sea.touchY - sea.r0.y + sea.r0.w
        pressed: sea.pressed
    }
}
