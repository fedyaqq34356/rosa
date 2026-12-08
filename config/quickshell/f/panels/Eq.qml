import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property bool shown: false
    property var screenOverride: null
    readonly property var reapWindows: [win]

    function toggle() { root.shown = !root.shown; }
    function close()  { root.shown = false; }

    readonly property string mono: Fonts.mono
    readonly property color glint: Colors.step(Qt.rgba(1, 1, 1, 1), Colors.accentGlow, 0.3)
    readonly property int n: Equalizer.bands

    property var disp: root.zeros()
    property var vel: root.zeros()
    property var goal: root.zeros()
    property var startAt: root.zeros()
    property bool moving: false
    property real fill: 0
    property real time: 0
    property real music: Media.playing ? 1 : 0
    Behavior on music { NumberAnimation { duration: 1200; easing.type: Easing.InOutSine } }
    property vector4d ripA: Qt.vector4d(0, 0, -10, 0)
    property vector4d ripB: Qt.vector4d(0, 0, -10, 0)
    property bool ripFlip: false
    property real lastRip: -10
    readonly property var lv: {
        const src = Cava.smooth;
        const out = [];
        for (let i = 0; i < 12; i++) out.push(Math.min(1, (src[i] || 0) * 1.2) * root.music);
        return out;
    }
    readonly property real energy: {
        let e = 0;
        for (let i = 0; i < 12; i++) e += root.lv[i];
        return Math.min(1, e / 12 * 1.6);
    }

    function splash(x, strength) {
        if (strength < 5 && root.time - root.lastRip < 0.14) return;
        root.lastRip = root.time;
        const r = Qt.vector4d(x, 0, root.time, strength);
        if (root.ripFlip) root.ripA = r; else root.ripB = r;
        root.ripFlip = !root.ripFlip;
    }

    function ripAt(r, x) {
        const age = root.time - r.z;
        if (age < 0 || age > 3 || r.w <= 0) return 0;
        const d = Math.abs(x - r.x);
        const front = age * 380;
        const t = Math.max(0, Math.min(1, (d - (front + 2)) / (front - 50 - (front + 2))));
        const behind = t * t * (3 - 2 * t);
        return r.w * Math.exp(-age * 1.5) * Math.exp(-d * 0.0035) * behind * Math.sin(d * 0.065 - age * 15);
    }

    function surfAt(x, gx, w, h, padX, padY) {
        const plotW = w - 2 * padX;
        const f = (x - padX) / plotW;
        const hz = 20 * Math.pow(1000, f);
        const mid = h / 2;
        let s = mid - root.response(root.disp, hz) / Equalizer.range * (mid - padY);
        const t = Math.max(0, Math.min(1, f)) * 11;
        const i = Math.floor(t), j = Math.min(i + 1, 11);
        const fr = t - i, sm = fr * fr * (3 - 2 * fr);
        const lv = root.lv[i] + (root.lv[j] - root.lv[i]) * sm;
        s += (Math.sin(x * 0.035 - root.time * 4.2) * 0.6 + Math.sin(x * 0.071 + root.time * 6.1) * 0.4) * lv * 14;
        s += Math.sin(x * 0.021 + root.time * 1.3) * 1.4;
        s += root.ripAt(root.ripA, x) + root.ripAt(root.ripB, x);
        s += Math.sin(x * 0.028 - root.time * 5) * 9 * Math.sin(Math.PI * root.fill);
        return h + 40 + (s - h - 40) * root.fill;
    }
    property bool dragging: false

    property int hoverBand: -1
    property int dragBand: -1
    property int keyBand: -1
    readonly property int focusBand: root.dragBand >= 0 ? root.dragBand
                                   : root.hoverBand >= 0 ? root.hoverBand
                                   : root.keyBand
    property string ghost: ""

    property bool holdingCava: false
    readonly property bool wantCava: root.shown && Media.playing
    onWantCavaChanged: {
        if (root.wantCava && !root.holdingCava) { Cava.hold(); root.holdingCava = true; }
        else if (!root.wantCava && root.holdingCava) { Cava.release(); root.holdingCava = false; }
    }

    function zeros() {
        const out = [];
        for (let i = 0; i < Equalizer.bands; i++) out.push(0);
        return out;
    }

    function pour(stagger, delay) {
        const now = Date.now();
        const s = root.startAt.slice();
        const g = Equalizer.gains;
        const goal = root.goal.slice();
        for (let i = 0; i < root.n; i++) {
            if (Math.abs(goal[i] - g[i]) > 0.001 || stagger === 0)
                s[i] = now + delay + i * stagger;
            goal[i] = g[i];
        }
        root.goal = goal;
        root.startAt = s;
        root.moving = true;
    }

    function step(dt) {
        const now = Date.now();
        const resp = root.dragging ? 0.14 : 0.52;
        const w = 2 * Math.PI / resp;
        const z = 0.9;
        const x = root.disp.slice();
        const v = root.vel.slice();
        let busy = false;
        for (let i = 0; i < root.n; i++) {
            if (now < root.startAt[i]) { busy = true; continue; }
            const a = w * w * (root.goal[i] - x[i]) - 2 * z * w * v[i];
            v[i] += a * dt;
            x[i] += v[i] * dt;
            if (Math.abs(root.goal[i] - x[i]) < 0.004 && Math.abs(v[i]) < 0.02) {
                x[i] = root.goal[i];
                v[i] = 0;
            } else {
                busy = true;
            }
        }
        root.vel = v;
        root.disp = x;
        if (!busy)
            root.moving = false;
    }

    function response(gains, hz) {
        let db = 0;
        for (let i = 0; i < root.n; i++) {
            const o = Math.log(hz / Equalizer.freqs[i]) / Math.LN2;
            db += gains[i] * Math.exp(-(o * o) / 0.72);
        }
        return Math.max(-Equalizer.range * 1.2, Math.min(Equalizer.range * 1.2, db));
    }

    function nudge(i, d) {
        if (i < 0) return;
        const next = Math.round((Equalizer.gains[i] + d) * 2) / 2;
        if (Math.abs(next - Equalizer.gains[i]) < 0.01) return;
        Equalizer.setGain(i, next);
        Sfx.tick();
    }

    function fmt(db) {
        return (db > 0.04 ? "+" : db < -0.04 ? "−" : "") + Math.abs(db).toFixed(1);
    }

    onShownChanged: {
        Sfx.panel(root.shown);
        if (root.shown) {
            Equalizer.rescan();
            root.disp = root.zeros();
            root.vel = root.zeros();
            root.goal = root.zeros();
            root.hoverBand = -1;
            root.dragBand = -1;
            root.keyBand = -1;
            root.ghost = "";
            root.pour(55, 160);
            root.time = 0;
            root.ripA = Qt.vector4d(0, 0, -10, 0);
            root.ripB = Qt.vector4d(0, 0, -10, 0);
            fillAnim.restart();
            keys.forceActiveFocus();
        }
    }

    Connections {
        target: Equalizer
        enabled: root.shown
        function onGainsChanged() {
            root.pour(root.dragging ? 0 : 38, 0);
            if (root.dragging && root.dragBand >= 0)
                root.splash(graph.xOf(Equalizer.freqs[root.dragBand]), 4);
            else if (!root.dragging && root.keyBand >= 0)
                root.splash(graph.xOf(Equalizer.freqs[root.keyBand]), 4);
            else
                root.splash(graph.width / 2, 7);
        }
    }

    FrameAnimation {
        running: root.shown && root.moving
        onTriggered: {
            root.step(Math.min(0.033, frameTime));
        }
    }

    NumberAnimation {
        id: fillAnim
        target: root
        property: "fill"
        from: 0
        to: 1
        duration: 1500
        easing.type: Easing.Bezier
        easing.bezierCurve: Motion.expo
    }

    NumberAnimation on time {
        running: root.shown
        from: 0
        to: 3600
        duration: 3600000
        loops: Animation.Infinite
    }

    HyprlandFocusGrab {
        active: root.shown && !root.screenOverride
        windows: [win]
        onCleared: root.close()
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-eq"
        WlrLayershell.layer: WlrLayer.Overlay

        screen: root.screenOverride || Focus.screen
        visible: root.shown
        focusable: !root.screenOverride

        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.5)
            opacity: root.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.slow } }

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        Bloom { target: card; amount: 0.26 }

        Emerge {
            id: emerge
            card: card
            win: win
            open: root.shown
            cache: false
        }

        Glass {
            id: card

            anchors.centerIn: parent
            width: 880
            height: 510
            radius: Shape.modal
            elevation: 3
            edge: Colors.alpha(Colors.accent, 0.55)

            opacity: emerge.on ? emerge.cardOpacity : (root.shown ? 1 : 0)
            scale: emerge.on ? 1 : (root.shown ? 1 : 0.96)
            transform: Translate { x: emerge.dx; y: emerge.dy }
            Behavior on opacity { enabled: !emerge.on; NumberAnimation { duration: Motion.slow } }
            Behavior on scale {
                enabled: !emerge.on
                NumberAnimation {
                    duration: Motion.lazy
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Motion.expo
                }
            }

            MouseArea { anchors.fill: parent; onClicked: keys.forceActiveFocus() }

            Item {
                id: keys
                anchors.fill: parent
                focus: true

                Keys.onEscapePressed: root.close()
                Keys.onPressed: (event) => {
                    const big = (event.modifiers & Qt.ShiftModifier) ? 2 : 0.5;
                    const cur = root.focusBand >= 0 ? root.focusBand : 5;
                    if (event.key === Qt.Key_Left || event.key === Qt.Key_H) {
                        root.keyBand = Math.max(0, (root.keyBand < 0 ? cur : root.keyBand) - 1);
                        root.hoverBand = -1;
                        Sfx.tick();
                    } else if (event.key === Qt.Key_Right || event.key === Qt.Key_L) {
                        root.keyBand = Math.min(root.n - 1, (root.keyBand < 0 ? cur - 1 : root.keyBand) + 1);
                        root.hoverBand = -1;
                        Sfx.tick();
                    } else if (event.key === Qt.Key_Up || event.key === Qt.Key_K) {
                        if (root.keyBand < 0) root.keyBand = cur;
                        root.nudge(root.keyBand, big);
                    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_J) {
                        if (root.keyBand < 0) root.keyBand = cur;
                        root.nudge(root.keyBand, -big);
                    } else if (event.key === Qt.Key_0 || event.key === Qt.Key_Backspace) {
                        if (root.keyBand >= 0) { Equalizer.setGain(root.keyBand, 0); Sfx.toggleOff(); }
                    } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                        const name = Equalizer.presetNames[event.key - Qt.Key_1];
                        if (name) { Equalizer.apply(name); Sfx.pick(); }
                    } else {
                        return;
                    }
                    event.accepted = true;
                }
            }

            Item {
                id: header

                x: 36
                y: 28
                width: card.width - 72
                height: 72

                Text {
                    id: caption
                    text: I18n.t("eq.title").toUpperCase()
                    color: Colors.fgDim
                    opacity: 0.55
                    font.family: root.mono
                    font.pixelSize: Fonts.tiny
                    font.letterSpacing: 3
                }

                Item {
                    id: title

                    y: caption.height + 6
                    width: 420
                    height: 48
                    clip: true

                    readonly property string value: Equalizer.available
                        ? (I18n.t("eq." + Equalizer.preset) || Equalizer.preset)
                        : I18n.t("eq.inactive")
                    property bool flip: false

                    onValueChanged: {
                        if (title.flip) { ta.text = title.value; swapToA.restart(); }
                        else { tb.text = title.value; swapToB.restart(); }
                        title.flip = !title.flip;
                    }

                    Text {
                        id: ta
                        text: title.value
                        color: Equalizer.available ? Colors.fg : Colors.warn
                        font.family: Fonts.display
                        font.pixelSize: Equalizer.available ? Fonts.huge : Fonts.large
                        font.weight: Font.Medium
                        anchors.bottom: parent.bottom
                        Behavior on color { ColorAnimation { duration: Motion.slow } }
                    }

                    Text {
                        id: tb
                        opacity: 0
                        color: ta.color
                        font: ta.font
                        anchors.bottom: parent.bottom
                    }

                    ParallelAnimation {
                        id: swapToB
                        NumberAnimation { target: ta; property: "opacity"; to: 0; duration: 260; easing.type: Easing.OutCubic }
                        NumberAnimation { target: ta; property: "anchors.bottomMargin"; to: 18; duration: 380; easing.type: Easing.OutCubic }
                        NumberAnimation { target: tb; property: "opacity"; from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic }
                        NumberAnimation { target: tb; property: "anchors.bottomMargin"; from: -22; to: 0; duration: 520; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo }
                    }

                    ParallelAnimation {
                        id: swapToA
                        NumberAnimation { target: tb; property: "opacity"; to: 0; duration: 260; easing.type: Easing.OutCubic }
                        NumberAnimation { target: tb; property: "anchors.bottomMargin"; to: 18; duration: 380; easing.type: Easing.OutCubic }
                        NumberAnimation { target: ta; property: "opacity"; from: 0; to: 1; duration: 420; easing.type: Easing.OutCubic }
                        NumberAnimation { target: ta; property: "anchors.bottomMargin"; from: -22; to: 0; duration: 520; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo }
                    }
                }

                Item {
                    id: readout

                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    width: 260
                    height: 44

                    readonly property bool showBand: root.focusBand >= 0
                    property int last: 0
                    Connections {
                        target: root
                        function onFocusBandChanged() { if (root.focusBand >= 0) readout.last = root.focusBand; }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        spacing: 10
                        opacity: readout.showBand ? 1 : 0
                        transform: Translate {
                            y: readout.showBand ? 0 : 8
                            Behavior on y { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } }
                        }
                        Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }

                        Text {
                            anchors.baseline: gainRoll.baseline
                            text: Equalizer.labels[readout.last] + (readout.last >= 5 ? "Hz" : " Hz")
                            color: Colors.fgDim
                            opacity: 0.7
                            font.family: root.mono
                            font.pixelSize: Fonts.small
                            font.letterSpacing: 1
                        }

                        Text {
                            id: gainRoll
                            text: root.fmt(Equalizer.gains[readout.last]) + " dB"
                            color: Colors.accent
                            font.family: root.mono
                            font.features: { "tnum": 1 }
                            font.pixelSize: Fonts.bigger
                            font.weight: Font.DemiBold
                        }
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 9
                        opacity: readout.showBand ? 0 : 1
                        Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }

                        Item {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 10
                            height: 10

                            readonly property color tone: Equalizer.available ? Colors.good : Colors.warn

                            Rectangle {
                                anchors.centerIn: parent
                                width: 10; height: 10; radius: 5
                                color: parent.tone
                                opacity: 0.35
                                scale: 1
                                SequentialAnimation on scale {
                                    running: root.shown
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 1; to: 2.4; duration: 2200; easing.type: Easing.OutCubic }
                                    PauseAnimation { duration: 600 }
                                }
                                SequentialAnimation on opacity {
                                    running: root.shown
                                    loops: Animation.Infinite
                                    NumberAnimation { from: 0.45; to: 0; duration: 2200; easing.type: Easing.OutCubic }
                                    PauseAnimation { duration: 600 }
                                }
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: 6; height: 6; radius: 3
                                color: parent.tone
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Equalizer.available ? "PipeWire · 10" : "offline"
                            color: Colors.fgDim
                            opacity: 0.6
                            font.family: root.mono
                            font.pixelSize: Fonts.tiny
                            font.letterSpacing: 1.5
                        }
                    }
                }
            }

            Item {
                id: graph

                x: 24
                y: header.y + header.height + 18
                width: card.width - 48
                height: 300

                readonly property real padX: 30
                readonly property real padY: 26
                readonly property real plotW: width - padX * 2
                readonly property real mid: height / 2
                readonly property real amp: height / 2 - padY

                function xOf(hz) {
                    return graph.padX + graph.plotW * (Math.log(hz / 20) / Math.log(1000));
                }
                function yOf(db) { return graph.mid - db / Equalizer.range * graph.amp; }
                function nearest(px) {
                    let best = 0, bd = 1e9;
                    for (let i = 0; i < root.n; i++) {
                        const d = Math.abs(graph.xOf(Equalizer.freqs[i]) - px);
                        if (d < bd) { bd = d; best = i; }
                    }
                    return best;
                }

                Rectangle {
                    id: well
                    anchors.fill: parent
                    radius: Shape.card
                    antialiasing: true
                    color: Colors.alpha(Colors.bg, 0.42)
                    border.width: 1
                    border.color: Colors.alpha(Colors.outline, 0.12)
                }

                Item {
                    id: ambient
                    anchors.fill: parent
                    anchors.margins: 1
                    clip: true
                    opacity: root.shown ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 1400; easing.type: Easing.OutCubic } }

                    Repeater {
                        model: [
                            { c: Colors.accent,    size: 420, ax: 0.22, ay: 0.55, dx: 0.20, dy: 0.18, t: 9000 },
                            { c: Colors.accentAlt, size: 360, ax: 0.74, ay: 0.45, dx: 0.18, dy: 0.22, t: 11500 }
                        ]

                        Canvas {
                            id: blob
                            required property var modelData
                            width: modelData.size
                            height: modelData.size
                            opacity: 0.17
                            property real phase: 0
                            x: ambient.width * (modelData.ax + modelData.dx * Math.sin(phase * 2 * Math.PI)) - width / 2
                            y: ambient.height * (modelData.ay + modelData.dy * Math.cos(phase * 2 * Math.PI)) - height / 2
                            NumberAnimation on phase {
                                running: root.shown
                                from: 0; to: 1
                                duration: blob.modelData.t
                                loops: Animation.Infinite
                            }
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.reset();
                                const r = width / 2;
                                const g = ctx.createRadialGradient(r, r, 0, r, r, r);
                                const c = blob.modelData.c;
                                g.addColorStop(0, Qt.rgba(c.r, c.g, c.b, 1));
                                g.addColorStop(0.45, Qt.rgba(c.r, c.g, c.b, 0.35));
                                g.addColorStop(1, Qt.rgba(c.r, c.g, c.b, 0));
                                ctx.fillStyle = g;
                                ctx.fillRect(0, 0, width, height);
                            }
                            Connections {
                                target: Colors
                                function onAccentChanged() { blob.requestPaint(); }
                            }
                        }
                    }
                }

                Repeater {
                    model: Equalizer.bands
                    Rectangle {
                        required property int index
                        x: graph.xOf(Equalizer.freqs[index])
                        y: graph.padY - 8
                        width: 1
                        height: graph.height - graph.padY * 2 + 16
                        color: Colors.outline
                        opacity: root.focusBand === index ? 0.22 : 0.06
                        Behavior on opacity { NumberAnimation { duration: Motion.slow } }
                    }
                }

                Repeater {
                    model: [-12, -6, 0, 6, 12]

                    Item {
                        required property int modelData
                        x: 14
                        y: graph.yOf(modelData)
                        width: graph.width - 28
                        height: 1

                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: 20
                            color: Colors.outline
                            opacity: parent.modelData === 0 ? 0.28 : 0.07
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData > 0 ? "+" + parent.modelData : String(parent.modelData).replace("-", "−")
                            color: Colors.fgDim
                            opacity: parent.modelData === 0 ? 0.5 : 0.28
                            font.family: root.mono
                            font.pixelSize: 9
                        }
                    }
                }

                ShaderEffect {
                    id: liquid

                    anchors.fill: parent
                    fragmentShader: "root:/design/shaders/eqliquid.frag.qsb"
                    blending: true

                    property real time: root.time
                    property real fill: root.fill
                    property real range: Equalizer.range
                    property real padX: graph.padX
                    property real padY: graph.padY
                    property real focusX: root.focusBand >= 0 ? graph.xOf(Equalizer.freqs[root.focusBand]) : -1
                    property real energy: root.energy
                    property size size: Qt.size(width, height)
                    property vector4d g0: Qt.vector4d(root.disp[0], root.disp[1], root.disp[2], root.disp[3])
                    property vector4d g1: Qt.vector4d(root.disp[4], root.disp[5], root.disp[6], root.disp[7])
                    property vector4d g2: Qt.vector4d(root.disp[8], root.disp[9], 0, 0)
                    property vector4d m0: Qt.vector4d(root.lv[0], root.lv[1], root.lv[2], root.lv[3])
                    property vector4d m1: Qt.vector4d(root.lv[4], root.lv[5], root.lv[6], root.lv[7])
                    property vector4d m2: Qt.vector4d(root.lv[8], root.lv[9], root.lv[10], root.lv[11])
                    property vector4d ripA: root.ripA
                    property vector4d ripB: root.ripB
                    property color accent: Colors.accent
                    property color accent2: Colors.accentAlt
                    property color light: root.glint
                    property color deep: Colors.step(Colors.bg, Colors.accentAlt, 0.55)
                }

                Canvas {
                    id: ghostCurve

                    anchors.fill: parent
                    renderStrategy: Canvas.Cooperative
                    antialiasing: true
                    opacity: root.ghost !== "" ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } }

                    property string drawn: ""
                    Connections {
                        target: root
                        function onGhostChanged() {
                            if (root.ghost !== "") { ghostCurve.drawn = root.ghost; ghostCurve.requestPaint(); }
                        }
                    }

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.reset();
                        const p = Equalizer.presets[ghostCurve.drawn];
                        if (!p) return;
                        ctx.beginPath();
                        for (let px = graph.padX - 6; px <= width - graph.padX + 6; px += 3) {
                            const f = (px - graph.padX) / graph.plotW;
                            const hz = 20 * Math.pow(1000, f);
                            const y = graph.yOf(root.response(p, hz));
                            if (px === graph.padX - 6) ctx.moveTo(px, y); else ctx.lineTo(px, y);
                        }
                        const c = Colors.fg;
                        ctx.strokeStyle = Qt.rgba(c.r, c.g, c.b, 0.45);
                        ctx.lineWidth = 1.5;
                        ctx.setLineDash([4, 5]);
                        ctx.stroke();
                    }
                }

                Repeater {
                    model: Equalizer.bands

                    Item {
                        id: band

                        required property int index

                        readonly property bool hot: root.focusBand === index
                        readonly property bool held: root.dragBand === index
                        readonly property real cx: graph.xOf(Equalizer.freqs[index])
                        readonly property real cy: root.surfAt(band.cx, 0, graph.width, graph.height, graph.padX, graph.padY)
                        readonly property real arrive: Math.max(0, Math.min(1, (root.fill - 0.45 - band.index * 0.035) / 0.22))

                        x: band.cx
                        y: 0
                        width: 0
                        height: graph.height
                        opacity: band.arrive

                        Rectangle {
                            x: -width / 2
                            y: band.cy - height / 2
                            width: 56; height: 56; radius: 28
                            color: Colors.alpha(root.glint, 0.07)
                            opacity: band.hot ? 1 : 0
                            scale: band.hot ? (band.held ? 1.2 : 1) : 0.3
                            Behavior on opacity { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: Motion.lazy; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }
                        }

                        Rectangle {
                            x: -width / 2
                            y: band.cy - height / 2
                            width: 28; height: 28; radius: 14
                            color: Colors.alpha(root.glint, 0.16)
                            opacity: band.hot ? 1 : 0.0
                            scale: band.hot ? 1 : 0.4
                            Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: Motion.slow; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }
                        }

                        Rectangle {
                            id: knob
                            x: -width / 2
                            y: band.cy - height / 2 - (1 - band.arrive) * 46
                            width: band.hot ? 15 : 9
                            height: width
                            radius: width / 2
                            antialiasing: true
                            color: root.glint
                            border.width: band.hot ? 3 : 0
                            border.color: Colors.alpha(Colors.accent, 0.9)
                            Behavior on width { NumberAnimation { duration: Motion.slow; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }
                        }

                        Text {
                            x: -width / 2
                            y: graph.height - graph.padY + 6
                            text: Equalizer.labels[band.index]
                            color: band.hot ? root.glint : Colors.fgDim
                            opacity: band.hot ? 1 : 0.5
                            font.family: root.mono
                            font.pixelSize: Fonts.tiny
                            Behavior on opacity { NumberAnimation { duration: Motion.base } }
                            Behavior on color { ColorAnimation { duration: Motion.base } }
                        }
                    }
                }

                MouseArea {
                    id: pad

                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton
                    cursorShape: root.dragBand >= 0 ? Qt.ClosedHandCursor
                               : root.hoverBand >= 0 ? Qt.OpenHandCursor : Qt.ArrowCursor

                    property real startY: 0
                    property real startGain: 0

                    onPositionChanged: (mouse) => {
                        if (root.dragBand < 0) {
                            const i = graph.nearest(mouse.x);
                            root.hoverBand = Math.abs(graph.xOf(Equalizer.freqs[i]) - mouse.x) < 34 ? i : -1;
                            if (root.hoverBand >= 0) root.keyBand = -1;
                            return;
                        }
                        const db = pad.startGain + (pad.startY - mouse.y) / graph.amp * Equalizer.range;
                        const snapped = Math.max(-Equalizer.range, Math.min(Equalizer.range, Math.round(db * 2) / 2));
                        if (Math.abs(snapped - Equalizer.gains[root.dragBand]) < 0.25) return;
                        Equalizer.setGain(root.dragBand, snapped);
                        Sfx.tick();
                    }
                    onPressed: (mouse) => {
                        keys.forceActiveFocus();
                        const i = graph.nearest(mouse.x);
                        root.splash(graph.xOf(Equalizer.freqs[i]), 5);
                        root.dragBand = i;
                        root.keyBand = -1;
                        root.dragging = true;
                        pad.startY = mouse.y;
                        pad.startGain = Equalizer.gains[i];
                    }
                    onReleased: {
                        if (root.dragBand >= 0) Sfx.tap();
                        root.hoverBand = root.dragBand;
                        root.dragBand = -1;
                        root.dragging = false;
                    }
                    onExited: if (root.dragBand < 0) root.hoverBand = -1
                    onDoubleClicked: (mouse) => {
                        const i = graph.nearest(mouse.x);
                        Equalizer.setGain(i, 0);
                        root.splash(graph.xOf(Equalizer.freqs[i]), 9);
                        Sfx.toggleOff();
                    }
                    onWheel: (wheel) => {
                        const i = root.hoverBand >= 0 ? root.hoverBand : graph.nearest(wheel.x);
                        root.hoverBand = i;
                        root.nudge(i, wheel.angleDelta.y > 0 ? 0.5 : -0.5);
                    }
                }
            }

            Item {
                id: presets

                x: 36
                y: graph.y + graph.height + 24
                width: card.width - 72
                height: 40

                readonly property Item activePill: {
                    for (let i = 0; i < pills.count; i++) {
                        const p = pills.itemAt(i);
                        if (p && p.active) return p;
                    }
                    return null;
                }
                property Item lastPill: null
                onActivePillChanged: if (activePill) lastPill = activePill
                readonly property real puckX: lastPill ? row.x + lastPill.x : 0
                readonly property real puckW: lastPill ? lastPill.width : 0

                Rectangle {
                    anchors.fill: row
                    anchors.margins: -4
                    radius: height / 2
                    color: Colors.alpha(Colors.bg, 0.35)
                    border.width: 1
                    border.color: Colors.alpha(Colors.outline, 0.10)
                }

                Rectangle {
                    id: puck
                    x: presets.puckX
                    y: row.y
                    width: presets.puckW
                    height: row.height
                    radius: height / 2
                    antialiasing: true
                    color: Colors.alpha(Colors.accent, 0.20)
                    border.width: 1
                    border.color: Colors.alpha(Colors.accent, 0.55)
                    opacity: presets.activePill ? 1 : 0
                    Behavior on x { NumberAnimation { duration: 480; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }
                    Behavior on width { NumberAnimation { duration: 480; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }
                    Behavior on opacity { NumberAnimation { duration: Motion.slow } }
                }

                Row {
                    id: row
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Repeater {
                        id: pills
                        model: Equalizer.presetNames

                        Item {
                            id: pill
                            required property string modelData
                            required property int index
                            readonly property bool active: Equalizer.preset === modelData

                            width: pillText.implicitWidth + 30
                            height: 32

                            Text {
                                id: pillText
                                anchors.centerIn: parent
                                text: I18n.t("eq." + pill.modelData) || pill.modelData
                                color: pill.active ? Colors.accent : Colors.fg
                                opacity: pill.active ? 1 : (pillHover.hovered ? 0.95 : 0.5)
                                font.family: root.mono
                                font.pixelSize: Fonts.small
                                Behavior on opacity { NumberAnimation { duration: Motion.base } }
                                Behavior on color { ColorAnimation { duration: Motion.base } }
                            }

                            HoverHandler {
                                id: pillHover
                                onHoveredChanged: {
                                    if (hovered && !pill.active) root.ghost = pill.modelData;
                                    else if (!hovered && root.ghost === pill.modelData) root.ghost = "";
                                }
                            }

                            TapHandler {
                                onTapped: {
                                    root.ghost = "";
                                    Equalizer.apply(pill.modelData);
                                    Sfx.pick();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
