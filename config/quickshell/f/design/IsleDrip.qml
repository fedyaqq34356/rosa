import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import "root:/design"
import "root:/services"

Item {
    id: drip

    property bool open: false
    property real cardW: 520
    property real cardH: 300
    property color glow: Colors.accent
    Behavior on glow { ColorAnimation { duration: 1100; easing.type: Easing.InOutCubic } }
    property real radius: 28
    property real gap: 12
    property real response: 0.72

    default property alias content: face.data
    readonly property Item card: card
    readonly property Item face: face
    readonly property real g: Math.max(0, life.value)
    readonly property bool living: life.value > 0.005 || drip.open
    readonly property real shown: card.opacity

    readonly property bool known: IslandBus.isleW > 0
    readonly property real cx: drip.known ? IslandBus.isleX + IslandBus.isleW / 2 : drip.width / 2
    readonly property real base: drip.known ? IslandBus.isleY + IslandBus.isleH : 47
    readonly property real isleW: drip.known ? IslandBus.isleW : 110

    readonly property bool watching: drip.living
    onWatchingChanged: IslandBus.watch += drip.watching ? 1 : -1
    Component.onDestruction: {
        if (drip.watching) IslandBus.watch -= 1;
        IslandBus.letGo(drip);
        IslandBus.hold(drip, 0, 0, 0, 0);
    }

    readonly property bool isle: drip.known
    readonly property real pillH: IslandConfig.s("pillHeight")
    readonly property real holdH: drip.pillH + drip.gap + drip.shownH + 6
    function pushHold() {
        if (!drip.isle) {
            IslandBus.hold(drip, 0, 0, 0, drip.radius, 0);
        } else if (drip.open || !drip.liquid) {
            IslandBus.hold(drip, drip.cardW, drip.holdH, drip.g, drip.radius, drip.g);
        } else {
            const tuck = 1 - 0.12 * drip.sstep(0.02, 0.25, drip.dt);
            const w = Math.max(IslandBus.restW, Math.min(drip.cardW, 2 * drip.fNeck * tuck));
            const h = Math.max(drip.pillH, Math.min(drip.holdH, (drip.fBottom - drip.fBow) * tuck));
            IslandBus.hold(drip, w, h, Math.min(1, drip.g / 0.08), Math.min(drip.radius, drip.fRound),
                           Math.min(1, drip.g / 0.15), drip.holdH);
        }
    }
    onShownHChanged: drip.pushHold()
    Connections {
        target: IslandBus
        function onHoldFreed() { if (drip.open) Qt.callLater(drip.pushHold); }
    }

    property bool warm: false
    Timer { id: warmT; interval: 60; onTriggered: { drip.warm = true; drip.pushHold(); } }
    property bool liquid: false
    readonly property real liveW: Motion.mix(IslandBus.restW, drip.cardW, drip.g)
    readonly property real liveH: Motion.mix(drip.pillH, drip.holdH, drip.g)
    readonly property bool draining: drip.liquid && drip.isle && !drip.open && drip.g > 0.004
    readonly property real dt: drip.draining ? 1 - Math.max(0, Math.min(1, drip.g)) : 0
    function sstep(a, b, x) { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); }
    function ease(x) { return x < 0.5 ? 4 * x * x * x : 1 - Math.pow(-2 * x + 2, 3) / 2; }
    readonly property real fx: drip.cx - drip.cardW / 2 - 40
    readonly property real fy: IslandBus.isleY
    readonly property real fH: drip.pillH + drip.gap / 2 + drip.shownH
    readonly property real fBottom: Motion.mix(drip.fH, drip.pillH + 6, drip.ease(drip.sstep(0.12, 1, drip.dt)))
    readonly property real fBow: Math.min((drip.fBottom - drip.pillH) * 0.14, drip.fHalf * 0.2)
                                 * drip.sstep(0, 0.45, drip.dt) * (1 - drip.sstep(0.85, 1, drip.dt))
    readonly property real fHalf: Motion.mix(drip.cardW / 2, IslandBus.restW * 0.4, drip.ease(drip.sstep(0.08, 1, drip.dt)))
    readonly property real fNeck: Motion.mix(drip.cardW / 2, IslandBus.restW * 0.25, drip.ease(drip.sstep(0, 0.55, drip.dt)))
    readonly property real fRound: Motion.mix(drip.radius, 64, drip.sstep(0, 0.5, drip.dt))
    readonly property real liqSx: Math.min(1, drip.fHalf * 2 / drip.cardW)
    readonly property real liqSy: Math.max(0.02, Math.min(1,
        (drip.fBottom - drip.fBow - (drip.pillH + drip.gap / 2)) / Math.max(1, drip.shownH)))
    readonly property real liqBlur: 1 - drip.sstep(0, 0.34, drip.g)

    MorphSpring {
        id: leanSpring
        springBack: true
        response: 0.42
        damping: 0.9
        epsilon: 0.002
        target: 0
    }
    Timer { id: leanBack; interval: 110; onTriggered: leanSpring.target = 0 }

    function lean(dir) {
        leanSpring.target = dir;
        leanBack.restart();
    }

    readonly property bool mineHeld: IslandBus.holdOwner === drip
    readonly property bool handIn: drip.open && drip.mineHeld && palm.hovered
    onHandInChanged: {
        if (!drip.handIn) {
            IslandBus.letGo(drip);
            return;
        }
        IslandBus.handOwner = drip;
        IslandBus.handDown = false;
        drip.pushHand();
        IslandBus.handOn = true;
    }
    function pushHand() {
        if (!drip.handIn) return;
        IslandBus.handX = drip.bx + palm.point.position.x;
        IslandBus.handY = drip.by + palm.point.position.y;
    }
    Binding { target: IslandBus; property: "holdLean"; value: drip.stretch; when: drip.mineHeld }
    Binding { target: IslandBus; property: "holdGlow"; value: drip.glow; when: drip.mineHeld }

    property bool gulped: true
    onOpenChanged: {
        if (drip.open) drip.gulped = false;
        drip.warm = false;
        if (!drip.open) warmT.restart();
        drip.pushHold();
    }
    onGChanged: {
        drip.pushHold();
        if (!drip.open && !drip.gulped && drip.g < 0.1) {
            drip.gulped = true;
            Emergence.swallow();
        }
    }

    MorphSpring {
        id: life
        response: drip.response
        damping: 0.96
        closeMs: !drip.isle ? 720 : drip.liquid ? 1050 : 300
        softClose: true
        target: drip.open ? 1 : 0
    }

    property real shownH: drip.cardH
    Behavior on shownH { NumberAnimation { duration: 520; easing.type: Easing.InOutCubic } }

    readonly property real stretch: leanSpring.value
    readonly property real bw: drip.isle ? (!drip.draining ? drip.liveW : drip.cardW) : Motion.mix(drip.isleW * 0.42, drip.cardW, Math.pow(drip.g, 1.7))
                               * (1 + 0.04 * Math.abs(drip.stretch))
    readonly property real bh: drip.isle ? (!drip.draining ? Math.max(1, drip.liveH - drip.pillH - drip.gap) : drip.shownH) : Motion.mix(6, drip.shownH, Math.pow(drip.g, 1.35))
                               * (1 - 0.025 * Math.abs(drip.stretch))
    readonly property real by: drip.isle ? IslandBus.isleY + drip.pillH + drip.gap / 2 : Motion.mix(drip.base - 14, drip.base + drip.gap, drip.g)
    readonly property real bx: drip.isle ? (!drip.draining ? drip.cx - drip.liveW / 2 : drip.cx - drip.cardW / 2) : drip.cx - drip.bw / 2 + 22 * drip.stretch

    RectangularShadow {
        x: drip.bx
        y: drip.by + 12
        width: drip.bw
        height: drip.bh
        radius: drip.radius + 6
        blur: 80
        spread: -6
        color: Colors.alpha(drip.glow, 0.30)
        opacity: drip.g
        visible: opacity > 0.01 && !drip.isle
    }

    Item {
        id: host
        x: drip.cx - drip.cardW / 2 - 80
        y: drip.base - 24
        width: drip.cardW + 160
        height: drip.cardH + 120

        Item {
            id: twin
            property bool isBlob: true
            width: Math.max(24, Math.min(drip.isleW - 44, 260))
            height: 10
            x: drip.cx - width / 2 - host.x
            y: drip.base - 11 - host.y
            visible: drip.g > 0.02 && !drip.isle
        }

        Item {
            id: body
            property bool isBlob: true
            width: drip.bw
            height: drip.bh
            x: drip.bx - host.x
            y: drip.by - host.y
            visible: drip.g > 0.02 && !drip.isle
        }
    }

    onBxChanged: { goo.applySync(); drip.pushHand(); }
    onByChanged: { goo.applySync(); drip.pushHand(); }
    onBwChanged: goo.applySync()
    onBhChanged: goo.applySync()
    onCxChanged: goo.applySync()

    Blobs {
        id: goo
        host: host
        ghost: true
        fuse: 26
        corner: drip.radius
        stroke: 0
        shadow: false
        fillColor: "black"
        fillAlpha: 1
        hoverColor: "black"
        hoverAlpha: 1
        strokeAlpha: 0
        visible: count > 0 && drip.g > 0.02 && !drip.isle
    }

    LiquidBody {
        blobs: goo
        visible: goo.visible
        lampK: 0.5 * Math.min(1, drip.g)
        lamp: Qt.vector4d(r0.z, 0, 0, 1)
        tint: drip.glow
    }

    ShaderEffect {
        id: funnel
        x: drip.fx
        y: drip.fy
        width: drip.cardW + 80
        height: drip.fH + 12
        visible: drip.liquid && drip.isle && drip.living
        property vector2d size: Qt.vector2d(width, height)
        property vector2d origin: Qt.vector2d(0, 0)
        property color fill: drip.draining ? "black" : "transparent"
        property vector4d pill: Qt.vector4d(drip.cx - drip.fx, drip.pillH / 2,
                                            IslandBus.restW / 2, drip.pillH / 2)
        property real cx: drip.cardW / 2 + 40
        property real halfW: drip.fHalf
        property real neck: drip.fNeck
        property real base_: drip.fBottom
        property real bow: drip.fBow
        property real round_: drip.fRound
        property real fuse: 26
        property real cut: 1
        fragmentShader: "root:/design/shaders/funnel.frag.qsb"
    }

    ShaderEffect {
        id: liqMask
        x: card.x
        y: card.y
        width: card.width
        height: card.height
        visible: false
        layer.enabled: drip.liquid && drip.isle && drip.living
        property vector2d size: Qt.vector2d(width, height)
        property vector2d origin: Qt.vector2d(card.x - drip.fx, card.y - drip.fy)
        property color fill: "white"
        property vector4d pill: funnel.pill
        property real cx: funnel.cx
        property real halfW: funnel.halfW
        property real neck: funnel.neck
        property real base_: funnel.base_
        property real bow: funnel.bow
        property real round_: funnel.round_
        property real fuse: funnel.fuse
        property real cut: 0
        fragmentShader: "root:/design/shaders/funnel.frag.qsb"
    }

    ClippingRectangle {
        id: card

        layer.enabled: drip.liquid && drip.isle && card.visible
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: liqMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 0.4
        }

        x: drip.bx
        y: drip.by
        width: drip.bw
        height: drip.bh
        radius: Math.min(drip.radius, height / 2)
        color: "transparent"

        HoverHandler {
            id: palm
            onPointChanged: drip.pushHand()
        }

        opacity: drip.open ? Math.max(0, Math.min(1, (drip.g - 0.55) / 0.45))
                           : drip.draining ? drip.sstep(0.03, 0.25, drip.g)
                           : drip.isle ? Math.max(0, Math.min(1, (drip.g - 0.82) / 0.16))
                           : Math.max(0, Math.min(1, (drip.g - 0.06) / 0.34))
        visible: opacity > 0.01

        Rectangle {
            anchors.top: parent.top
            anchors.topMargin: 1
            visible: !drip.isle
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 90
            height: 1
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.16) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }

        Item {
            id: face
            x: (card.width - drip.cardW) / 2
            y: 0
            width: drip.cardW
            height: drip.shownH
            transformOrigin: Item.Top
            scale: drip.draining ? 1 : Math.min(1, drip.bw / drip.cardW, drip.bh / drip.shownH)
                   * (drip.isle ? 0.93 + 0.07 * card.opacity : 1)
            transform: Scale {
                origin.x: drip.cardW / 2
                origin.y: 0
                xScale: drip.draining ? drip.liqSx : 1
                yScale: drip.draining ? drip.liqSy : 1
            }
            layer.enabled: drip.draining && card.visible && drip.liqBlur > 0.01
            layer.effect: MultiEffect {
                blurEnabled: true
                blurMax: 40
                blur: drip.draining ? drip.liqBlur : 1 - card.opacity
                saturation: -0.3 * (1 - card.opacity)
            }
        }

        Item {
            anchors.fill: parent
            PointHandler {
                acceptedButtons: Qt.LeftButton
                onActiveChanged: if (IslandBus.handOwner === drip) IslandBus.handDown = active && drip.handIn
            }
        }
    }
}
