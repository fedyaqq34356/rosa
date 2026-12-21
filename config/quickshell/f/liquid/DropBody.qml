import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"

Item {
    id: d

    required property var host
    required property var entry

    readonly property bool peep: d.entry.kind === "peep"
    readonly property var crop: d.entry.crop
    readonly property var win: d.entry.win
    readonly property string addr: d.win.address
    readonly property var handle: d.entry.handle

    property string phase: "wait"
    property real life: 1
    property real gone: 0
    property real t: 0
    property bool hovered: false
    property bool alarmed: false
    readonly property bool wide: d.peep && d.phase === "rest" && (d.alarmed || d.hovered)

    readonly property real ratio: d.crop.width / Math.max(1, d.crop.height)
    readonly property real miniH: 34
    readonly property real miniW: d.peep ? Math.max(34, Math.min(104, d.miniH * d.ratio)) : 38
    readonly property real bigK: Math.min(2.2, Math.min(d.host.width * 0.42, 720) / d.crop.width, 380 / d.crop.height)
    readonly property real bigW: Math.max(120, d.crop.width * d.bigK)
    readonly property real bigH: Math.max(60, d.crop.height * d.bigK)
    readonly property real slotW: Motion.mix(d.miniW, d.bigW, Math.max(0, swell.value))

    MorphSpring {
        id: swell
        response: 0.5
        damping: 0.92
        closeMs: 340
        softClose: true
        target: d.wide ? 1 : 0
    }
    readonly property real sw: Math.max(0, swell.value)

    property real slotX: d.host.cx
    Behavior on slotX {
        enabled: d.phase === "rest"
        NumberAnimation { duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo }
    }

    readonly property real melt: d.peep ? 1 : 0.45 + 0.55 * d.life
    readonly property real restHW: Motion.mix(d.miniW / 2, d.bigW / 2, d.sw) * d.melt
    readonly property real restHH: Motion.mix(d.miniH / 2, d.bigH / 2, d.sw) * d.melt * (d.peep ? 1 : 1.12)
    readonly property real restY: d.host.base + 9 + d.restHH + 3 * d.sw

    GooPath {
        id: flow
        home: Qt.rect(d.win.at[0] + d.crop.x - d.host.ox, d.win.at[1] + d.crop.y - d.host.oy, d.crop.width, d.crop.height)
        sx: d.slotX
        sy: d.restY
        shw: d.restHW
        shh: d.restHH
        slotR: Motion.mix(Math.min(d.restHW, d.restHH), 20, Math.min(1, d.sw))
        homeR: d.peep ? 6 : 12
    }

    NumberAnimation {
        id: goIn
        target: flow; property: "p"; from: 0; to: 1
        duration: 900
        onFinished: { if (d.phase !== "in") return; d.phase = "rest"; Emergence.swallow(); if (d.peep) Sfx.isleOk(); }
    }
    SequentialAnimation {
        id: goBack
        PauseAnimation { duration: 30 }
        NumberAnimation { target: flow; property: "p"; from: 1; to: 0; duration: 760 }
        ScriptAction { script: { Wins.solid(d.addr); Wins.focus(d.addr); } }
        NumberAnimation { target: d; property: "opacity"; to: 0; duration: 130 }
        ScriptAction { script: d.host.drop(d.entry.id) }
    }
    NumberAnimation {
        id: goOut
        target: d; property: "gone"; from: 0; to: 1; duration: 420; easing.type: Easing.InOutCubic
        onFinished: d.finishOut()
    }

    function finishOut() {
        Emergence.swallow();
        d.host.drop(d.entry.id);
    }

    FrameAnimation {
        running: goIn.running || goBack.running || goOut.running || ripple.running
        onTriggered: d.t += frameTime
    }

    property bool began: false
    function begin() {
        if (d.began)
            return;
        d.began = true;
        lateStart.restart();
    }
    Timer {
        id: lateStart
        interval: 24
        onTriggered: {
            if (d.phase !== "wait")
                return;
            d.phase = "in";
            if (!d.peep)
                Wins.hide(d.addr, "undo");
            Sfx.swoosh();
            goIn.restart();
        }
    }
    Timer { interval: 260; running: d.phase === "wait"; onTriggered: d.begin() }

    function restore() {
        if (d.phase === "back" || d.phase === "out")
            return;
        if (d.phase === "wait") {
            lateStart.stop();
            d.began = true;
            d.phase = "out";
            d.host.drop(d.entry.id);
            return;
        }
        d.phase = "back";
        melting.stop();
        goIn.stop();
        Sfx.swoosh();
        Wins.ghostly(d.addr, 1400);
        Wins.bring(d.addr, Wins.activeWs);
        placed.restart();
    }
    Timer {
        id: placed
        interval: 60
        onTriggered: Wins.fetch(list => {
            const w = list.find(c => c.address === d.addr);
            if (!w) {
                d.host.drop(d.entry.id);
                return;
            }
            flow.home = Qt.rect(w.at[0] - d.host.ox, w.at[1] - d.host.oy, w.size[0], w.size[1]);
            goBack.restart();
        })
    }

    function leave(quiet) {
        if (d.phase === "out" || d.phase === "back")
            return;
        if (!d.peep && !quiet)
            d.host.bury(d.addr);
        d.phase = "out";
        goOut.restart();
    }

    Timer {
        id: melting
        interval: 100
        repeat: true
        running: !d.peep && d.phase === "rest" && !d.hovered
        onTriggered: {
            d.life = Math.max(0, d.life - interval / 10000);
            if (d.life <= 0)
                d.leave(false);
        }
    }

    Connections {
        target: d.handle
        function onClosed() { d.leave(true); }
    }

    Item {
        id: stageBox
        width: Math.max(1, d.win.size[0])
        height: Math.max(1, d.win.size[1])
        visible: false
        ScreencopyView {
            id: shot
            anchors.fill: parent
            captureSource: d.handle
            live: d.peep && d.sw > 0.02
            onHasContentChanged: if (hasContent) d.begin()
        }
    }
    ShaderEffectSource {
        id: tex
        visible: false
        sourceItem: stageBox
        sourceRect: Qt.rect(d.crop.x, d.crop.y, d.crop.width, d.crop.height)
        textureSize: Qt.size(Math.min(1920, Math.round(d.crop.width)), Math.min(1080, Math.round(d.crop.height)))
        mipmap: true
        smooth: true
        live: true
        hideSource: false
    }

    readonly property bool settled: d.phase === "rest" || d.phase === "out"
    readonly property real outK: d.gone
    readonly property real shownY: Motion.mix(flow.y, d.host.base - 10, d.outK)

    RectangularShadow {
        x: flow.x - width / 2
        y: d.shownY - height / 2 + 8
        width: flow.hw * 2
        height: flow.hh * 2
        radius: flow.r
        blur: 34
        color: Qt.rgba(0, 0, 0, 0.42 * Math.max(1 - flow.p, d.sw) * (1 - d.gone))
        visible: color.a > 0.01
    }

    AquaView {
        id: view
        src: tex
        bx: flow.x
        by: d.shownY
        hw: Math.max(1, flow.hw * (1 - 0.86 * d.outK))
        hh: Math.max(1, flow.hh * (1 - 0.80 * d.outK))
        corner: flow.r
        tx: flow.tx
        ty: flow.ty
        tr: flow.tr
        tfuse: Math.max(8, flow.tr)
        wob: flow.wob
        lens: flow.lens
        t: d.t
        rooted: d.host.base > 20 && flow.p > 0.5
        ix: d.host.ix
        iy: d.host.iy
        iw: d.host.iw
        ih: d.host.ih
        isleR: d.host.ir
        fuse: Motion.mix(24, 13, d.sw) * flow.ease(flow.p, 0.72, 1)
        ink: d.outK
        rimColor: d.alarmed ? Colors.accent : Colors.fg
        rimK: d.alarmed ? 0.5 * (1 - 0.4 * d.sw) : d.hovered ? 0.14 : 0.05
        ring: ripple.ring
        ringK: ripple.k
    }

    ProgressDrop {
        visible: !d.peep && d.phase === "rest"
        cx: flow.x
        cy: d.shownY
        r: Math.max(flow.hw, flow.hh) + 5
        value: d.life
        gone: d.gone
    }

    IconImage {
        visible: !d.peep && opacity > 0.01
        implicitSize: 20 * d.melt
        x: flow.x - width / 2
        y: d.shownY - height / 2
        opacity: flow.ease(flow.p, 0.82, 1) * (1 - d.gone)
        source: Quickshell.iconPath(d.win.class, "application-x-executable")
    }

    SequentialAnimation {
        id: ripple
        property real ring: 0
        property real k: 0
        loops: 2
        ParallelAnimation {
            NumberAnimation { target: ripple; property: "ring"; from: 0; to: Math.max(140, d.bigW * 0.75); duration: 1150; easing.type: Easing.OutSine }
            SequentialAnimation {
                NumberAnimation { target: ripple; property: "k"; from: 0; to: 1; duration: 180 }
                NumberAnimation { target: ripple; property: "k"; to: 0; duration: 960; easing.type: Easing.InOutSine }
            }
        }
    }

    function alarm() {
        if (d.phase !== "rest")
            return;
        d.alarmed = true;
        ripple.restart();
        d.host.rings();
        Sfx.isleOk();
        calm.restart();
    }
    Timer { id: calm; interval: 4600; onTriggered: if (d.hovered) calm.restart(); else d.alarmed = false }

    Eye {
        anchors.fill: parent
        source: d.peep ? stageBox : null
        crop: d.crop
        addr: d.peep ? d.addr : ""
        watching: d.peep && d.phase === "rest"
        onPulse: shot.captureFrame()
        onNoticed: d.alarm()
    }

    MouseArea {
        id: hit
        x: flow.x - width / 2
        y: d.shownY - height / 2
        width: flow.hw * 2 + 8
        height: flow.hh * 2 + 8
        enabled: d.phase === "rest"
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onEntered: { d.hovered = true; }
        onExited: d.hovered = false
        onClicked: event => {
            if (event.button !== Qt.LeftButton) {
                d.leave(false);
                return;
            }
            if (d.peep) {
                d.host.visit(d.addr);
                d.leave(true);
            } else {
                d.restore();
            }
        }
    }
    readonly property alias hitItem: hit
}
