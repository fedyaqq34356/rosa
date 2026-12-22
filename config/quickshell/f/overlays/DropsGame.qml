import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"
import "drops.js" as Drops

Scope {
    id: root

    property bool shown: false
    property var screenOverride: null
    property bool autopilot: false

    readonly property int pool: 64
    readonly property real skin: 1.05
    readonly property real sw: win.width
    readonly property real sh: win.height
    readonly property real k: Math.max(0.4, root.sh / 1080) * 1.22
    readonly property real tankW: Drops.W * root.k
    readonly property real tankH: Drops.H * root.k
    readonly property real tankX: (root.sw - root.tankW) / 2
    readonly property real tankY: root.sh - root.tankH - 62 * root.sh / 1080 + (1 - root.born) * 60
    readonly property real wall: 15 * root.sh / 1080

    readonly property real pw: Math.max(196, IslandConfig.s("pillHeight") * 5)
    readonly property real ph: Math.max(32, IslandConfig.s("pillHeight") + 6)
    property real topY: 8 + root.ph / 2
    property real isleX0: 0
    property real isleW0: 0
    property real isleH0: 0

    property var game: Drops.make()
    property string phase: "ready"
    property real born: 0
    property real clock: 0
    property int score: 0
    property real scoreShown: 0
    property bool newBest: false
    property var home: null

    property real ux: Drops.W / 2
    property real uv: 0
    property real utx: Drops.W / 2
    property int keyL: 0
    property int keyR: 0
    property int held: 0
    property int next: 1
    property real grow: 0
    property real nextGrow: 1
    property real botWait: 0.6
    property real drainT: 0
    property var touching: []

    readonly property var gems: ["#ff9a3c", "#ff5f5a", "#ff4f94", "#d95cff", "#8f6bff",
                                 "#4f7dff", "#35b4ff", "#2fe0e0", "#35e39a", "#ffc24a"]
    readonly property var gems2: ["#ff6a3c", "#ff4a86", "#e052e8", "#9c62ff", "#5f74ff",
                                  "#38a6ff", "#38e0f2", "#38eab0", "#a4ec5c", "#ff8a5a"]
    readonly property int firstGem: root.nearest(Colors.accent)
    readonly property var tones: root.palette(root.gems)
    readonly property var tones2: root.palette(root.gems2)

    function nearest(c) {
        if (c.hslHue < 0)
            return 0;
        let best = 0, bd = 9;
        for (let i = 0; i < root.gems.length; i++) {
            const h = Math.abs(Qt.color(root.gems[i]).hslHue - c.hslHue);
            const d = Math.min(h, 1 - h);
            if (d < bd) {
                bd = d;
                best = i;
            }
        }
        return best;
    }

    function palette(set) {
        return set.map((c, i) => Qt.color(set[(i + root.firstGem) % set.length]));
    }

    function toggle() {
        root.shown ? root.close() : root.open();
    }

    function open() {
        if (root.shown)
            return;
        root.home = Focus.screen;
        root.shown = true;
        root.isleW0 = 0;
        root.topY = 8 + root.ph / 2;
        if (root.phase === "over" || root.phase === "drain")
            root.fresh();
        root.phase = root.autopilot ? "play" : "ready";
        if (!grabIsle.running)
            IslandBus.watch++;
        grabIsle.restart();
        Sfx.panel(true);
    }

    Timer {
        id: grabIsle
        interval: 70
        onTriggered: {
            const name = win.screen ? win.screen.name : "";
            if (IslandBus.isleScreen === name && IslandBus.isleW > 0) {
                root.isleX0 = IslandBus.isleX + IslandBus.isleW / 2;
                root.isleW0 = IslandBus.isleW;
                root.isleH0 = IslandBus.isleH;
                root.topY = Math.max(root.ph / 2 + 2, IslandBus.isleY + IslandBus.isleH / 2);
            }
            IslandBus.watch = Math.max(0, IslandBus.watch - 1);
            if (!root.shown)
                return;
            IslandBus.gameScreen = name;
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
        root.saveBest();
        bornAnim.to = 0;
        bornAnim.duration = 560;
        bornAnim.restart();
        IslandBus.gameScreen = "";
        Sfx.panelOut();
    }

    function fresh() {
        root.game = Drops.make();
        root.score = 0;
        root.newBest = false;
        root.held = Drops.pick(root.game);
        root.next = Drops.pick(root.game);
        root.grow = 0;
        root.nextGrow = 0;
        root.botWait = 0.6;
        root.phase = "play";
    }

    function saveBest() {
        if (root.game.score <= store.best)
            return;
        store.best = root.game.score;
        root.newBest = true;
        file.writeAdapter();
    }

    function heldY() {
        const r = Drops.R[root.held] * root.k * root.skin;
        return root.topY + root.ph / 2 - r + r * 1.72 * root.grow;
    }

    function release() {
        if (root.phase === "over") {
            root.fresh();
            return;
        }
        if (!root.shown || root.phase === "drain" || root.grow < 0.92 || root.game.balls.length >= root.pool)
            return;
        root.phase = "play";
        Drops.add(root.game, root.held, root.ux, (root.heldY() - root.tankY) / root.k, 60);
        root.held = root.next;
        root.next = Drops.pick(root.game);
        root.grow = 0;
        root.nextGrow = 0;
        root.botWait = 0.12 + Math.random() * 0.15;
        Sfx.tick();
    }

    function finish() {
        root.saveBest();
        root.phase = "drain";
        root.drainT = -0.5;
        Sfx.isleFail();
    }

    function drain(dt) {
        root.drainT += dt;
        if (root.drainT < 0.055)
            return;
        root.drainT = 0;
        let low = null;
        for (const b of root.game.balls)
            if (!b.gone && (!low || b.y > low.y))
                low = b;
        if (low) {
            low.m = 1;
            low.r0 = low.r;
            low.gone = 0.001;
        } else if (!root.game.balls.length) {
            root.phase = "over";
            if (root.newBest)
                Sfx.isleOk();
        }
    }

    function frame(dt) {
        dt = Math.min(dt, 1 / 30);
        root.clock += dt;

        root.grow = Math.min(1, root.grow + dt / 0.42);
        root.nextGrow = Math.min(1, root.nextGrow + dt / 0.5);

        if (root.autopilot && root.phase === "play" && root.grow >= 1) {
            root.botWait -= dt;
            if (root.botWait <= 0 && root.botWait > -9) {
                root.utx = Drops.plan(root.game, root.held);
                root.botWait = -10;
            } else if (root.botWait <= -10 && Math.abs(root.ux - root.utx) < 1.5) {
                root.release();
            }
        }
        const kd = root.keyR - root.keyL;
        if (kd !== 0)
            root.utx += kd * 560 * dt;
        const hr = Drops.R[root.held] * root.skin;
        root.utx = Math.max(hr, Math.min(Drops.W - hr, root.utx));
        const w = 26;
        root.uv += (w * w * (root.utx - root.ux) - 2 * w * root.uv) * dt;
        root.ux = Math.max(hr, Math.min(Drops.W - hr, root.ux + root.uv * dt));

        Drops.advance(root.game, dt);
        const ev = root.game.events;
        for (const e of ev) {
            if (e.kind === "over") {
                root.finish();
            } else {
                if (e.lv >= 6)
                    Sfx.pick();
                else
                    Sfx.tap();
            }
        }
        ev.length = 0;
        if (root.phase === "drain")
            root.drain(dt);

        root.score = root.game.score;
        root.scoreShown += (root.score - root.scoreShown) * Math.min(1, dt * 9);
        if (Math.abs(root.score - root.scoreShown) < 0.5)
            root.scoreShown = root.score;
        root.push();
    }

    function push() {
        const bs = root.game.balls;
        const k = root.k;
        const lit = [];
        for (const b of bs)
            if (b.flash > 0.02)
                lit.push(b);
        for (let i = 0; i < root.pool; i++) {
            const it = balls.itemAt(i);
            if (!it)
                continue;
            const b = bs[i];
            if (!b) {
                it.visible = false;
                continue;
            }
            const e = Drops.ease(Math.min(1, b.m * 1.2));
            const sx = b.m < 1 ? b.sx * (1 - e) * k : 0;
            const sy = b.m < 1 ? b.sy * (1 - e) * k : 0;
            const r = b.r * k * root.skin;
            const half = Math.ceil(r * 1.3 + Math.hypot(sx, sy) + 3);
            it.width = half * 2;
            it.height = half * 2;
            it.x = root.tankX + b.x * k - half;
            it.y = root.tankY + b.y * k - half;
            it.r = r;
            it.sep = Qt.vector2d(sx, sy);
            it.neck = b.m < 1 ? 3.2 * e * (1 - e) : 0;
            it.flash = b.flash * (b.gone ? 0.9 : 0.62);
            it.slosh = Qt.vector2d(-b.slx, -b.sly);
            it.tint = root.mixTone(root.tones, b, e);
            it.tint2 = root.mixTone(root.tones2, b, e);

            const v = Math.hypot(b.vx, b.vy);
            if (!b.hit && v > 40)
                it.pull = Qt.vector2d(b.vx / v * v / 1700 * 0.20, b.vy / v * v / 1700 * 0.20);
            else
                it.pull = Qt.vector2d(b.sq * 0.16, 0);

            const c = Drops.contacts(b, bs, root.skin, 0.7, root.touching);
            it.c0 = root.pair(c, 0);
            it.c1 = root.pair(c, 2);
            it.c2 = root.pair(c, 4);
            it.c3 = root.pair(c, 6);
            it.c4 = root.pair(c, 8);
            it.c5 = root.pair(c, 10);

            let best = null, bw = 0.01;
            for (const l of lit) {
                if (l === b)
                    continue;
                const d = Math.max(1, Math.hypot(l.x - b.x, l.y - b.y) - b.r);
                const w = l.flash * Math.min(1, Math.exp(-(d - l.r) / (l.r + 30)));
                if (w > bw) {
                    bw = w;
                    best = l;
                }
            }
            if (best) {
                const dx = best.x - b.x, dy = best.y - b.y, d = Math.hypot(dx, dy) || 1;
                it.lamp = Qt.vector4d(dx / d, dy / d, bw, 0);
                it.lampTint = root.tones[best.lv];
            } else {
                it.lamp = Qt.vector4d(0, 0, 0, 0);
            }
            it.visible = true;
        }
    }

    function mixTone(set, b, e) {
        const a = set[b.from], c = set[b.lv];
        return b.m >= 1 ? c : Qt.rgba(a.r + (c.r - a.r) * e, a.g + (c.g - a.g) * e, a.b + (c.b - a.b) * e, 1);
    }

    function pair(c, i) {
        const a = c[i], b = c[i + 1];
        const k = root.k;
        return Qt.vector4d(a ? Math.atan2(a[1], a[0]) : 0, a ? a[2] * k : 0,
                           b ? Math.atan2(b[1], b[0]) : 0, b ? b[2] * k : 0);
    }

    Component.onCompleted: root.fresh()

    FileView {
        id: file
        path: Quickshell.statePath("dropsgame.json")
        printErrors: false
        JsonAdapter {
            id: store
            property int best: 0
        }
    }

    NumberAnimation {
        id: bornAnim
        target: root
        property: "born"
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.glide
    }

    component GlassDrop: ShaderEffect {
        property real r: 10
        readonly property vector2d size: Qt.vector2d(width, height)
        property vector4d c0: Qt.vector4d(0, 0, 0, 0)
        property vector4d c1: Qt.vector4d(0, 0, 0, 0)
        property vector4d c2: Qt.vector4d(0, 0, 0, 0)
        property vector4d c3: Qt.vector4d(0, 0, 0, 0)
        property vector4d c4: Qt.vector4d(0, 0, 0, 0)
        property vector4d c5: Qt.vector4d(0, 0, 0, 0)
        property color tint: Colors.accent
        property color tint2: Colors.accentAlt
        property vector4d lamp: Qt.vector4d(0, 0, 0, 0)
        property color lampTint: Colors.accent
        property vector2d sep: Qt.vector2d(0, 0)
        property vector2d slosh: Qt.vector2d(0, 0)
        property vector2d pull: Qt.vector2d(0, 0)
        property real neck: 0
        property real flash: 0

        fragmentShader: "root:/design/shaders/dropglass.frag.qsb"
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-drops"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.screenOverride || !root.shown
                                     ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

        screen: root.screenOverride || root.home || Focus.screen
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
            running: win.visible && !IslandBus.locked
            onTriggered: root.frame(frameTime)
        }

        Rectangle {
            anchors.fill: parent
            opacity: root.born
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.40) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.62) }
            }
        }

        ShaderEffectSource {
            id: glowMap
            sourceItem: pile
            sourceRect: Qt.rect(root.tankX, root.tankY, root.tankW, root.tankH)
            textureSize: Qt.size(80, 100)
            smooth: true
            live: win.visible
            visible: false
            width: 80
            height: 100
        }

        ShaderEffect {
            readonly property real pad: 90
            x: root.tankX - pad
            y: root.tankY - pad
            width: root.tankW + pad * 2
            height: root.tankH + pad * 2
            opacity: root.born

            property var src: glowMap
            property real t: root.clock
            readonly property vector2d size: Qt.vector2d(width, height)
            property vector4d inner: Qt.vector4d(pad, pad, root.tankW, root.tankH)
            property color warn: Colors.warn
            property real aimK: root.phase === "play" && root.shown ? root.grow : 0
            property vector4d aim: Qt.vector4d(pad + root.ux * root.k,
                                               pad + Drops.landing(root.game, root.held, root.ux) * root.k + root.clock * 0,
                                               Drops.R[root.held] * root.k, aimK)
            property color aimTint: root.tones[root.held]
            property real wall: root.wall
            property real rad: Drops.BEND * root.k
            property real danger: root.phase === "over" ? 0 : root.game.danger + root.clock * 0

            fragmentShader: "root:/design/shaders/dropvessel.frag.qsb"
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.BlankCursor
            onPositionChanged: (m) => {
                if (!root.autopilot)
                    root.utx = (m.x - root.tankX) / root.k;
            }
            onPressed: (m) => {
                if (m.button === Qt.RightButton)
                    root.close();
                else
                    root.release();
            }
        }

        GlassDrop {
            id: hang
            readonly property real half: Math.ceil(r * 1.3 + 3)
            r: Drops.R[root.held] * root.k * root.skin * (0.35 + 0.65 * root.grow)
            width: half * 2
            height: half * 2
            x: isle.x + isle.width / 2 - half
            y: root.heldY() - half
            tint: root.tones[root.held]
            tint2: root.tones2[root.held]
            pull: Qt.vector2d(0, 0.10 * Math.sin(Math.PI * root.grow))
            slosh: Qt.vector2d(Math.max(-0.6, Math.min(0.6, root.uv * 0.0007)), 0)
            opacity: root.born * Math.min(1, root.grow * 4)
            visible: root.phase === "play" || root.phase === "ready"
        }

        Item {
            id: pile
            anchors.fill: parent
            opacity: root.born

            Repeater {
                id: balls
                model: root.pool
                GlassDrop { visible: false }
            }
        }

        Item {
            id: isle

            readonly property bool fromIsle: root.isleW0 > 0
            readonly property real e: root.born
            readonly property real cx: root.tankX + root.ux * root.k

            width: isle.fromIsle ? Motion.mix(root.isleW0, root.pw, isle.e) : root.pw * (0.6 + 0.4 * isle.e)
            height: isle.fromIsle ? Motion.mix(root.isleH0, root.ph, isle.e) : root.ph
            x: (isle.fromIsle ? Motion.mix(root.isleX0, isle.cx, isle.e) : isle.cx) - width / 2
            y: root.topY - height / 2
            opacity: isle.fromIsle ? 1 : isle.e
            visible: root.born > 0.002

            BlackGlass {
                anchors.fill: parent
                rad: height / 2
                t: root.clock * 0.6
                tint: root.tones[root.held]
                lamp: Qt.vector4d(width / 2, height + 6, 18, 1)
                lampK: 0.55 * root.grow * root.born
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                x: 22
                opacity: root.born
                text: Math.round(root.scoreShown)
                color: Colors.fg
                font.family: Fonts.display
                font.pixelSize: 18
                font.weight: Font.DemiBold
                font.features: ({ "tnum": 1 })
            }

            GlassDrop {
                readonly property real half: Math.ceil(r * 1.3 + 3)
                r: (6 + root.next * 1.3) * (0.3 + 0.7 * Drops.ease(root.nextGrow))
                width: half * 2
                height: half * 2
                x: parent.width - 26 - half
                y: parent.height / 2 - half
                tint: root.tones[root.next]
                tint2: root.tones2[root.next]
                opacity: root.born * root.nextGrow
            }
        }

        Column {
            readonly property bool on: root.phase === "over" || (root.phase === "ready" && root.game.balls.length === 0)
            x: root.tankX
            width: root.tankW
            y: root.tankY + root.tankH * 0.40
            spacing: 12
            opacity: on ? root.born : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: Motion.lazy; easing.type: Easing.OutCubic } }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.phase === "ready" ? I18n.t("drops.title") : root.score
                color: Colors.fg
                font.family: Fonts.display
                font.pixelSize: 52
                font.weight: Font.Bold
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.phase === "ready" ? I18n.t("drops.start")
                      : I18n.t(root.newBest ? "drops.newBest" : "drops.over")
                color: root.newBest && root.phase !== "ready" ? Colors.accentGlow : Colors.fg
                opacity: 0.85
                font.family: Fonts.display
                font.pixelSize: 16
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.phase === "ready" ? I18n.t("drops.best").replace("%1", store.best) : I18n.t("drops.again")
                visible: root.phase !== "ready" || store.best > 0
                color: Colors.fgDim
                font.family: Fonts.display
                font.pixelSize: 14
            }
        }

        Item {
            anchors.fill: parent
            focus: true
            onActiveFocusChanged: if (!activeFocus) { root.keyL = 0; root.keyR = 0; }

            Keys.onPressed: (event) => {
                const q = event.key;
                if (q === Qt.Key_Escape) {
                    root.close();
                } else if (q === Qt.Key_Left || q === Qt.Key_A || q === Qt.Key_H) {
                    root.keyL = 1;
                } else if (q === Qt.Key_Right || q === Qt.Key_D || q === Qt.Key_L) {
                    root.keyR = 1;
                } else if (q === Qt.Key_Space || q === Qt.Key_Down || q === Qt.Key_S
                           || q === Qt.Key_Return || q === Qt.Key_Enter) {
                    if (!event.isAutoRepeat)
                        root.release();
                } else {
                    return;
                }
                event.accepted = true;
            }

            Keys.onReleased: (event) => {
                if (event.isAutoRepeat)
                    return;
                const q = event.key;
                if (q === Qt.Key_Left || q === Qt.Key_A || q === Qt.Key_H)
                    root.keyL = 0;
                else if (q === Qt.Key_Right || q === Qt.Key_D || q === Qt.Key_L)
                    root.keyR = 0;
            }
        }
    }
}
