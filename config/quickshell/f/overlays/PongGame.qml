import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"

Scope {
    id: root

    property bool shown: false
    property var screenOverride: null
    property bool autopilot: false

    readonly property int target: 7

    property string phase: "ready"
    property int me: 0
    property int foe: 0
    property real clock: 0
    property real born: 0

    readonly property real sw: win.width
    readonly property real sh: win.height
    readonly property real k: Math.max(0.6, root.sh / 1080)
    readonly property real pw: Math.max(170, Math.min(290, root.sw * 0.12))
    readonly property real ph: Math.max(28, IslandConfig.s("pillHeight") + 4)
    readonly property real br: 10 * root.k

    property real topY: 20
    property real isleX0: 0
    property real isleW0: 0
    property real isleH0: 0
    readonly property real botY: root.sh - 24 - root.ph / 2
    readonly property real topSurf: root.topY + root.ph / 2
    readonly property real botSurf: root.botY - root.ph / 2

    property real px: 0
    property real pv: 0
    property real ptx: 0
    property int keyL: 0
    property int keyR: 0
    property real pDent: 0
    property real pDentX: 0
    property real pFlash: 0

    property real ax: 0
    property real av: 0
    property real atx: 0
    property real aDent: 0
    property real aDentX: 0
    property real aFlash: 0
    property real aiWait: -1
    property bool pPending: false
    property real aiPlanX: 0
    property real aiHappy: 0
    property real aiSad: 0
    property real aiBlink: -1
    property real aiNextBlink: 2

    property real bx: 0
    property real by: 0
    property real vx: 0
    property real vy: 0
    property real speed: 0
    property real spin: 0
    property real bAlpha: 0
    property real bScale: 0
    property real serveT: 0
    property int serveDir: 1
    property int rally: 0
    property var trail: []

    property var ripples: [{ x: 0, y: 0, t: 1, w: 0 }, { x: 0, y: 0, t: 1, w: 0 },
                           { x: 0, y: 0, t: 1, w: 0 }, { x: 0, y: 0, t: 1, w: 0 }]
    property int rippleNext: 0
    property real goalX: 0
    property real goalY: 0
    property real goalT: 1
    property int goalSide: 0
    property real pointT: 0
    property bool won: false

    property real beatPer: 0
    property real lastBeat: -1

    function beat() {
        root.lastBeat = root.clock;
    }

    function fitBeat(ang, fromY, toY) {
        if (root.beatPer <= 0 || root.lastBeat < 0)
            return;
        const L = Math.abs(toY - fromY) / Math.max(0.3, Math.cos(ang));
        const want = L / Math.max(1, root.speed);
        let best = -1, bd = 1e9;
        for (let n = 1; n < 12; n++) {
            const tb = root.lastBeat + n * root.beatPer - root.clock;
            if (tb < 0.3)
                continue;
            const d = Math.abs(tb - want);
            if (d < bd) {
                bd = d;
                best = tb;
            }
        }
        if (best <= 0)
            return;
        root.speed = Math.max(380 * root.k, Math.min(2000 * root.k, L / best));
        root.vx = Math.sin(ang) * root.speed;
        root.vy = Math.cos(ang) * root.speed * (root.vy < 0 ? -1 : 1);
        root.spin = 0;
    }

    function toggle() {
        root.shown ? root.close() : root.open();
    }

    function open() {
        if (root.shown)
            return;
        root.shown = true;
        root.isleW0 = 0;
        root.topY = 8 + root.ph / 2;
        root.newMatch();
        IslandBus.watch++;
        grabIsle.restart();
        Sfx.panel(true);
    }

    Timer {
        id: grabIsle
        interval: 70
        onTriggered: {
            const scr = win.screen;
            const name = scr ? scr.name : "";
            if (IslandBus.isleScreen === name && IslandBus.isleW > 0) {
                root.isleX0 = IslandBus.isleX + IslandBus.isleW / 2;
                root.isleW0 = IslandBus.isleW;
                root.isleH0 = IslandBus.isleH;
                root.topY = Math.max(16, IslandBus.isleY + IslandBus.isleH / 2);
            }
            IslandBus.watch = Math.max(0, IslandBus.watch - 1);
            if (!root.shown)
                return;
            IslandBus.gameScreen = name;
            root.newMatch();
            bornAnim.to = 1;
            bornAnim.duration = 900;
            bornAnim.restart();
        }
    }

    function close() {
        if (!root.shown)
            return;
        root.shown = false;
        root.keyL = 0;
        root.keyR = 0;
        bornAnim.to = 0;
        bornAnim.duration = 620;
        bornAnim.restart();
        IslandBus.gameScreen = "";
        Sfx.panelOut();
    }

    function newMatch() {
        root.me = 0;
        root.foe = 0;
        root.won = false;
        root.px = root.sw / 2;
        root.ptx = root.sw / 2;
        root.pv = 0;
        root.ax = root.sw / 2;
        root.atx = root.sw / 2;
        root.av = 0;
        root.serveDir = Math.random() < 0.5 ? 1 : -1;
        root.goalT = 1;
        root.goalSide = 0;
        root.serve();
        root.phase = root.autopilot ? "serve" : "ready";
    }

    function serve() {
        root.bx = root.sw / 2;
        root.by = root.sh / 2;
        root.vx = 0;
        root.vy = 0;
        root.spin = 0;
        root.speed = 0;
        root.bAlpha = 0;
        root.bScale = 0;
        root.serveT = 0;
        root.rally = 0;
        root.trail = [];
        root.phase = "serve";
    }

    function launch() {
        const ang = (Math.random() * 2 - 1) * 0.42;
        root.speed = 600 * root.k;
        root.vx = Math.sin(ang) * root.speed;
        root.vy = Math.cos(ang) * root.speed * root.serveDir;
        root.fitBeat(ang, root.by, root.serveDir > 0 ? root.botSurf - root.br : root.topSurf + root.br);
        root.phase = "play";
        if (root.vy > 0)
            root.planAi();
        else
            root.pPending = true;
    }

    function addRipple(x, y, w) {
        const r = root.ripples.slice();
        r[root.rippleNext] = { x: x, y: y, t: 0, w: w };
        root.rippleNext = (root.rippleNext + 1) % 4;
        root.ripples = r;
    }

    function predict(yLine) {
        let x = root.bx, y = root.by, vx = root.vx, vy = root.vy, s = root.spin;
        const sp = Math.hypot(vx, vy) || 1;
        const dt = 1 / 120;
        for (let i = 0; i < 600; i++) {
            vx += s * 560 * root.k * dt;
            s *= Math.exp(-dt * 1.4);
            const n = Math.hypot(vx, vy) || 1;
            vx = vx / n * sp;
            vy = vy / n * sp;
            x += vx * dt;
            y += vy * dt;
            if (x < root.br) { x = 2 * root.br - x; vx = Math.abs(vx); s *= -0.5; }
            if (x > root.sw - root.br) { x = 2 * (root.sw - root.br) - x; vx = -Math.abs(vx); s *= -0.5; }
            if ((vy > 0 && y >= yLine) || (vy < 0 && y <= yLine))
                return x;
        }
        return x;
    }

    function planAi() {
        root.aiWait = 0.09 + Math.random() * 0.08 + (root.speed > 1200 * root.k ? 0.04 : 0);
    }

    function aiThink(isTop) {
        const lineY = isTop ? root.topSurf + root.br : root.botSurf - root.br;
        const hit = root.predict(lineY);
        const other = isTop ? root.ax : root.px;
        const half = root.pw / 2;

        const sf = Math.min(1, root.speed / (1700 * root.k));
        let err = half * (0.10 + 0.95 * sf * sf);
        const lead = isTop ? root.me - root.foe : root.foe - root.me;
        if (lead >= 2)
            err *= 1.7;
        else if (lead <= -2)
            err *= 0.55;
        const g = (Math.random() + Math.random() + Math.random()) / 3 * 2 - 1;

        const away = other < root.sw / 2 ? 1 : -1;
        const u = away * (0.35 + Math.random() * 0.45);
        let aim = hit - u * half * 0.9 + g * err;
        aim = Math.max(half, Math.min(root.sw - half, aim));
        if (isTop)
            root.ptx = aim;
        else
            root.aiPlanX = aim;
    }

    function hitPaddle(isTop) {
        const pxx = isTop ? root.px : root.ax;
        const pvv = isTop ? root.pv : root.av;
        const half = root.pw / 2 + root.br;
        const u = Math.max(-1, Math.min(1, (root.bx - pxx) / half));
        root.rally++;
        root.speed = Math.min(1750 * root.k, root.speed * 1.05 + 14 * root.k);
        const ang = u * 1.06;
        root.vx = Math.sin(ang) * root.speed;
        root.vy = Math.cos(ang) * root.speed * (isTop ? 1 : -1);
        root.spin = Math.max(-1.3, Math.min(1.3, pvv / (root.k * 1400)));
        const surf = isTop ? root.topSurf : root.botSurf;
        root.by = isTop ? surf + root.br : surf - root.br;
        root.fitBeat(ang, root.by, isTop ? root.botSurf - root.br : root.topSurf + root.br);
        const sk = root.speed / (1750 * root.k);
        root.addRipple(root.bx, surf, 0.8 + sk * 0.9);
        if (isTop) {
            root.pDent = 1;
            root.pDentX = root.bx - pxx;
            root.pFlash = 1;
        } else {
            root.aDent = 1;
            root.aDentX = root.bx - pxx;
            root.aFlash = 1;
        }
        Sfx.tap();
        if (isTop)
            root.planAi();
        else
            root.pPending = true;
    }

    function point(playerScored) {
        root.goalX = root.bx;
        root.goalY = playerScored ? root.sh : 0;
        root.goalT = 0;
        root.goalSide = playerScored ? 1 : -1;
        root.pointT = 0;
        root.phase = "point";
        if (playerScored) {
            root.me++;
            root.aiSad = 1.4;
            Sfx.pick();
        } else {
            root.foe++;
            root.aiHappy = 1.4;
            Sfx.toggleOff();
        }
        root.serveDir = playerScored ? 1 : -1;
        meDigit.bump();
        foeDigit.bump();
    }

    function finish() {
        root.won = root.me > root.foe;
        root.phase = "over";
        if (root.won) {
            store.wins++;
            Sfx.isleOk();
        } else {
            store.losses++;
        }
        file.writeAdapter();
        root.addRipple(root.sw / 2, root.won ? root.topSurf : root.botSurf, 2.2);
        if (root.autopilot)
            againLater.restart();
    }

    Timer {
        id: againLater
        interval: 3000
        onTriggered: if (root.shown && root.autopilot) root.newMatch()
    }

    function stepBall(dt) {
        const n = Math.max(1, Math.ceil(root.speed * dt / (root.br * 0.6)));
        const h = dt / n;
        for (let i = 0; i < n; i++) {
            root.vx += root.spin * 560 * root.k * h;
            const sp = Math.hypot(root.vx, root.vy) || 1;
            root.vx = root.vx / sp * root.speed;
            root.vy = root.vy / sp * root.speed;
            const minVy = root.speed * 0.42;
            if (Math.abs(root.vy) < minVy) {
                root.vy = minVy * (root.vy < 0 ? -1 : 1);
                const rest = Math.sqrt(Math.max(0, root.speed * root.speed - minVy * minVy));
                root.vx = rest * (root.vx < 0 ? -1 : 1);
            }
            root.bx += root.vx * h;
            root.by += root.vy * h;

            if (root.bx < root.br) {
                root.bx = root.br;
                root.vx = Math.abs(root.vx);
                root.spin *= -0.5;
                root.addRipple(0, root.by, 0.55);
                Sfx.tick();
            } else if (root.bx > root.sw - root.br) {
                root.bx = root.sw - root.br;
                root.vx = -Math.abs(root.vx);
                root.spin *= -0.5;
                root.addRipple(root.sw, root.by, 0.55);
                Sfx.tick();
            }

            const half = root.pw / 2 + root.br;
            if (root.vy < 0 && root.by - root.br <= root.topSurf && root.by > root.topY - root.ph * 0.2
                    && Math.abs(root.bx - root.px) <= half) {
                root.hitPaddle(true);
            } else if (root.vy > 0 && root.by + root.br >= root.botSurf && root.by < root.botY + root.ph * 0.2
                       && Math.abs(root.bx - root.ax) <= half) {
                root.hitPaddle(false);
            }

            if (root.by > root.sh + root.br * 4) {
                root.point(true);
                return;
            }
            if (root.by < -root.br * 4) {
                root.point(false);
                return;
            }
        }
        root.spin *= Math.exp(-dt * 1.4);
    }

    function spring(x, v, to, w, dt, vmax) {
        const a = w * w * (to - x) - 2 * w * v;
        let nv = v + a * dt;
        if (vmax)
            nv = Math.max(-vmax, Math.min(vmax, nv));
        return [x + nv * dt, nv];
    }

    function frame(dt) {
        dt = Math.min(dt, 1 / 30);
        root.clock += dt;
        const half = root.pw / 2;

        const live = root.phase !== "pause" && root.phase !== "ready";

        if (root.phase === "serve") {
            root.serveT += dt / 1.1;
            const e = Math.min(1, root.serveT);
            root.bAlpha = e;
            root.bScale = 1 - Math.pow(1 - e, 3);
            if (root.serveT >= 1)
                root.launch();
        } else if (root.phase === "play") {
            root.stepBall(dt);
        } else if (root.phase === "point") {
            root.pointT += dt;
            root.bAlpha = Math.max(0, root.bAlpha - dt * 2.5);
            root.bx += root.vx * dt * 0.4;
            root.by += root.vy * dt * 0.4;
            if (root.pointT > 1.2) {
                if (root.me >= root.target || root.foe >= root.target)
                    root.finish();
                else
                    root.serve();
            }
        }

        if (root.phase === "play" || root.phase === "point") {
            const t = root.trail.slice();
            t.unshift({ x: root.bx, y: root.by });
            if (t.length > 16)
                t.length = 16;
            root.trail = t;
        } else if (root.trail.length) {
            root.trail = root.trail.slice(0, Math.max(0, root.trail.length - 2));
        }

        if (root.autopilot) {
            if (root.phase === "play" && root.vy < 0 && root.pPending) {
                root.pPending = false;
                root.aiThink(true);
            }
            else if (root.vy > 0)
                root.ptx += (root.sw / 2 - root.ptx) * Math.min(1, dt * 1.2);
        } else {
            const kd = root.keyR - root.keyL;
            if (kd !== 0)
                root.ptx += kd * 1500 * root.k * dt;
        }
        root.ptx = Math.max(half, Math.min(root.sw - half, root.ptx));
        const p = root.spring(root.px, root.pv, root.ptx, 24, dt, 2600 * root.k);
        root.px = Math.max(half, Math.min(root.sw - half, p[0]));
        root.pv = p[1];

        if (root.aiWait >= 0) {
            root.aiWait -= dt;
            if (root.aiWait < 0 && root.phase === "play") {
                if (root.vy > 0)
                    root.aiThink(false);
            }
        }
        if (live && root.phase === "play" && root.vy > 0)
            root.atx = root.aiPlanX;
        else
            root.atx += ((root.sw / 2 + (root.px - root.sw / 2) * 0.35) - root.atx) * Math.min(1, dt * 1.5);
        root.atx = Math.max(half, Math.min(root.sw - half, root.atx));
        const a = root.spring(root.ax, root.av, root.atx, 15, dt, 1500 * root.k);
        root.ax = Math.max(half, Math.min(root.sw - half, a[0]));
        root.av = a[1];

        root.pDent *= Math.exp(-dt * 5.5);
        root.aDent *= Math.exp(-dt * 5.5);
        root.pFlash *= Math.exp(-dt * 3.2);
        root.aFlash *= Math.exp(-dt * 3.2);
        root.aiHappy = Math.max(0, root.aiHappy - dt);
        root.aiSad = Math.max(0, root.aiSad - dt);

        root.aiNextBlink -= dt;
        if (root.aiNextBlink <= 0 && root.aiBlink < 0) {
            root.aiBlink = 0;
            root.aiNextBlink = 2.2 + Math.random() * 3.5;
        }
        if (root.aiBlink >= 0) {
            root.aiBlink += dt / 0.2;
            if (root.aiBlink >= 1)
                root.aiBlink = -1;
        }

        const r = root.ripples;
        let moved = false;
        for (const q of r)
            if (q.t < 1) {
                q.t = Math.min(1, q.t + dt * 0.75);
                moved = true;
            }
        if (moved)
            root.ripples = r;
        if (root.goalT < 1)
            root.goalT = Math.min(1, root.goalT + dt * 0.6);

        root.push();
    }

    function push() {
        const t = root.trail;
        const pt = (i) => {
            const q = t.length ? t[Math.min(i, t.length - 1)] : { x: root.bx, y: root.by };
            return q;
        };
        const v4 = (i) => {
            const a = pt(i);
            const b = pt(i + 1);
            return Qt.vector4d(a.x, a.y, b.x, b.y);
        };
        field.t0 = v4(0);
        field.t1 = v4(2);
        field.t2 = v4(4);
        field.t3 = v4(6);
        field.t4 = v4(8);
        field.t5 = v4(10);
        field.t6 = v4(12);
        field.t7 = v4(14);
        const r = root.ripples;
        field.r0 = Qt.vector4d(r[0].x, r[0].y, r[0].t, r[0].w);
        field.r1 = Qt.vector4d(r[1].x, r[1].y, r[1].t, r[1].w);
        field.r2 = Qt.vector4d(r[2].x, r[2].y, r[2].t, r[2].w);
        field.r3 = Qt.vector4d(r[3].x, r[3].y, r[3].t, r[3].w);
        field.ball = Qt.vector4d(root.bx, root.by, root.br * (0.2 + 0.8 * root.bScale), root.bAlpha);
        field.vel = Qt.vector4d(root.vx, root.vy, root.speed / (1750 * root.k), 0);
        field.goal = Qt.vector4d(root.goalX, root.goalY, root.goalT, root.goalSide);
        field.time = root.clock;
    }

    FileView {
        id: file
        path: Quickshell.statePath("pong.json")
        printErrors: false
        JsonAdapter {
            id: store
            property int wins: 0
            property int losses: 0
        }
    }

    NumberAnimation {
        id: bornAnim
        target: root
        property: "born"
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.glide
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-pong"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.screenOverride || !root.shown
                                     ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

        screen: root.screenOverride ? root.screenOverride : Focus.screen
        visible: root.shown || root.born > 0.002

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        exclusiveZone: -1
        color: "transparent"

        FrameAnimation {
            running: win.visible
            onTriggered: root.frame(frameTime)
        }

        Rectangle {
            anchors.fill: parent
            opacity: root.born
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.42) }
                GradientStop { position: 0.5; color: Qt.rgba(0, 0, 0, 0.22) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.42) }
            }
        }

        ShaderEffect {
            id: field
            anchors.fill: parent

            property vector2d size: Qt.vector2d(width, height)
            property real time: 0
            property real fade: root.born
            property vector4d ball: Qt.vector4d(0, 0, 0, 0)
            property vector4d vel: Qt.vector4d(0, 0, 0, 0)
            property vector4d t0
            property vector4d t1
            property vector4d t2
            property vector4d t3
            property vector4d t4
            property vector4d t5
            property vector4d t6
            property vector4d t7
            property vector4d r0: Qt.vector4d(0, 0, 1, 0)
            property vector4d r1: Qt.vector4d(0, 0, 1, 0)
            property vector4d r2: Qt.vector4d(0, 0, 1, 0)
            property vector4d r3: Qt.vector4d(0, 0, 1, 0)
            property vector4d goal: Qt.vector4d(0, 0, 1, 0)
            property color hot: Colors.accentGlow
            property color foe: Colors.accentAlt
            property color dotColor: Colors.fgDim

            blending: true
            fragmentShader: Qt.resolvedUrl("../design/shaders/pongfield.frag.qsb")
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.BlankCursor
            onPositionChanged: (m) => {
                if (!root.autopilot)
                    root.ptx = m.x;
            }
            onClicked: (m) => {
                if (m.button === Qt.RightButton)
                    root.close();
                else
                    root.primary();
            }
        }

        Item {
            id: isle

            readonly property real sv: Math.min(1, Math.abs(root.pv) / (2400 * root.k))
            readonly property real fw: root.pw * (1 + 0.10 * isle.sv) * (1 + 0.05 * root.pDent)
            readonly property real fh: root.ph * (1 - 0.10 * isle.sv - 0.16 * root.pDent)
            readonly property bool fromIsle: root.isleW0 > 0
            readonly property real e: root.born

            width: isle.fromIsle ? Motion.mix(root.isleW0, isle.fw, isle.e) : isle.fw * (0.6 + 0.4 * isle.e)
            height: isle.fromIsle ? Motion.mix(root.isleH0, isle.fh, isle.e) : isle.fh
            x: (isle.fromIsle ? Motion.mix(root.isleX0, root.px, isle.e) : root.px) - width / 2
            y: root.topY - height / 2 + root.pDent * 3
            opacity: isle.fromIsle ? 1 : isle.e
            visible: root.born > 0.002

            RectangularShadow {
                anchors.fill: parent
                radius: height / 2
                blur: 26
                spread: 2
                color: Colors.accentGlow
                opacity: (0.18 + 0.7 * root.pFlash) * root.born
            }

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: "#000000"
                border.width: 1
                border.color: Colors.alpha(Colors.accentGlow, 0.10 + 0.55 * root.pFlash)
                antialiasing: true
            }

            RectangularShadow {
                x: parent.width / 2 + root.pDentX - 22
                y: parent.height - 4
                width: 44
                height: 4
                radius: 2
                blur: 14
                color: Colors.lightTone
                opacity: root.pFlash * 0.9
            }

            Row {
                anchors.centerIn: parent
                spacing: 10
                opacity: root.born

                FlipDigit { id: meDigit; value: root.me; color: Colors.fg; strong: true }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 4
                    height: 4
                    radius: 2
                    color: Colors.fgDim
                    opacity: 0.5
                }
                FlipDigit { id: foeDigit; value: root.foe; color: Colors.fgDim; strong: false }
            }
        }

        Item {
            id: bot

            readonly property real sv: Math.min(1, Math.abs(root.av) / (1500 * root.k))
            width: root.pw * (1 + 0.08 * bot.sv) * (1 + 0.05 * root.aDent)
            height: root.ph * (1 - 0.08 * bot.sv - 0.16 * root.aDent)
            x: root.ax - width / 2
            y: Motion.mix(root.sh + 30, root.botY, root.born) - height / 2 - root.aDent * 3
            visible: root.born > 0.002

            RectangularShadow {
                anchors.fill: parent
                radius: height / 2
                blur: 26
                spread: 2
                color: Colors.accentAlt
                opacity: (0.14 + 0.7 * root.aFlash) * root.born
            }

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: "#000000"
                border.width: 1
                border.color: Colors.alpha(Colors.accentAlt, 0.10 + 0.55 * root.aFlash)
                antialiasing: true
            }

            RectangularShadow {
                x: parent.width / 2 + root.aDentX - 22
                y: 0
                width: 44
                height: 4
                radius: 2
                blur: 14
                color: Colors.lightTone
                opacity: root.aFlash * 0.9
            }

            Row {
                id: eyes
                anchors.centerIn: parent
                spacing: 12

                readonly property real lookX: Math.max(-1, Math.min(1, (root.bx - root.ax) / 300))
                readonly property real lookY: Math.max(-1, Math.min(1, (root.by - root.botY) / 300))
                readonly property real lid: root.aiBlink >= 0 ? Math.abs(1 - 2 * root.aiBlink) : 1
                readonly property real happy: Math.min(1, root.aiHappy * 2)
                readonly property real sad: Math.min(1, root.aiSad * 2)

                Repeater {
                    model: 2

                    Item {
                        width: 9
                        height: 11

                        Rectangle {
                            anchors.centerIn: parent
                            anchors.horizontalCenterOffset: eyes.lookX * 1.6
                            anchors.verticalCenterOffset: eyes.lookY * 1.4 + eyes.sad * 1.5
                            width: 8 - eyes.happy * 1
                            height: Math.max(1.6, 10 * eyes.lid * (1 - 0.72 * eyes.happy) * (1 - 0.35 * eyes.sad))
                            radius: Math.min(width, height) / 2
                            color: Colors.fg
                            antialiasing: true
                        }
                    }
                }
            }
        }

        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -root.sh * 0.16
            spacing: 10
            opacity: (root.phase === "ready" || root.phase === "pause" || root.phase === "over") ? root.born : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.phase === "over"
                      ? (root.won ? I18n.t("pong.win") : I18n.t("pong.lose"))
                      : root.phase === "pause" ? I18n.t("pong.paused") : I18n.t("pong.title")
                color: root.phase === "over" && root.won ? Colors.accentGlow : Colors.fg
                font.family: Fonts.display
                font.pixelSize: 44
                font.weight: Font.Bold
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.4)
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.phase === "over"
                      ? root.me + " : " + root.foe + "   ·   " + I18n.t("pong.again")
                      : I18n.t("pong.start")
                color: Colors.fg
                opacity: 0.8
                font.family: Fonts.display
                font.pixelSize: 17
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.4)
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: I18n.t("pong.record").replace("%1", store.wins).replace("%2", store.losses)
                color: Colors.fgDim
                opacity: 0.7
                font.family: Fonts.display
                font.pixelSize: 13
            }
        }

        Item {
            anchors.fill: parent
            focus: true

            Keys.onPressed: (event) => {
                const k = event.key;
                if (k === Qt.Key_Escape) {
                    root.close();
                } else if (k === Qt.Key_Left || k === Qt.Key_A || k === Qt.Key_H) {
                    root.keyL = 1;
                    root.primaryKey();
                } else if (k === Qt.Key_Right || k === Qt.Key_D || k === Qt.Key_L) {
                    root.keyR = 1;
                    root.primaryKey();
                } else if (k === Qt.Key_Space || k === Qt.Key_P) {
                    if (!event.isAutoRepeat)
                        root.togglePause();
                } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                    root.primary();
                } else {
                    return;
                }
                event.accepted = true;
            }

            Keys.onReleased: (event) => {
                if (event.isAutoRepeat)
                    return;
                const k = event.key;
                if (k === Qt.Key_Left || k === Qt.Key_A || k === Qt.Key_H)
                    root.keyL = 0;
                else if (k === Qt.Key_Right || k === Qt.Key_D || k === Qt.Key_L)
                    root.keyR = 0;
            }
        }
    }

    property string pausedFrom: "play"

    function togglePause() {
        if (root.phase === "pause") {
            root.phase = root.pausedFrom;
        } else if (root.phase === "play" || root.phase === "serve") {
            root.pausedFrom = root.phase;
            root.phase = "pause";
        } else {
            root.primary();
        }
    }

    function primaryKey() {
        if (root.phase === "ready")
            root.phase = "serve";
    }

    function primary() {
        if (root.phase === "ready")
            root.phase = "serve";
        else if (root.phase === "pause")
            root.phase = root.pausedFrom;
        else if (root.phase === "over") {
            root.newMatch();
            root.phase = "serve";
        }
    }

    component FlipDigit: Item {
        id: fd

        property int value: 0
        property color color: Colors.fg
        property bool strong: false
        property int cur: 0
        property real lift: 0

        implicitWidth: Math.max(t.implicitWidth, 12)
        implicitHeight: t.implicitHeight

        function bump() {
            if (fd.value === fd.cur)
                return;
            flip.restart();
        }

        Component.onCompleted: fd.cur = fd.value
        onValueChanged: if (!flip.running && fd.value < fd.cur) fd.cur = fd.value

        Text {
            id: t
            anchors.horizontalCenter: parent.horizontalCenter
            y: fd.lift
            text: String(fd.cur)
            color: fd.color
            font.family: Fonts.display
            font.pixelSize: Math.round(root.ph * 0.56)
            font.weight: fd.strong ? Font.Bold : Font.DemiBold
            font.features: { "tnum": 1 }
            opacity: 1 - Math.min(1, Math.abs(fd.lift) / 9)
        }

        SequentialAnimation {
            id: flip
            NumberAnimation { target: fd; property: "lift"; to: -9; duration: 170; easing.type: Easing.InCubic }
            ScriptAction { script: { fd.cur = fd.value; fd.lift = 9; } }
            NumberAnimation { target: fd; property: "lift"; to: 0; duration: 320; easing.type: Easing.OutCubic }
        }
    }
}
