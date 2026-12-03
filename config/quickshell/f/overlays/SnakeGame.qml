import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/reusables"
import "root:/services"
import "root:/reusables/snake.js" as Lib

Scope {
    id: root

    property bool shown: false
    property var screenOverride: null
    property bool autopilot: false

    readonly property int cols: 26
    readonly property int rows: 16

    property string phase: "ready"
    property int score: 0
    property bool newBest: false

    property var cells: []
    property var prevCells: []
    property var dir: ({ x: 1, y: 0 })
    property var queue: []
    property var food: ({ x: 18, y: 8 })

    property real stepMs: 125
    property real acc: 0
    property real clock: 0
    property real foodA: 0
    property real foodPop: 0
    property real eatenX: 0
    property real eatenY: 0
    property real gulpT: -1
    property real rippleT: 1
    property real rippleX: 0
    property real rippleY: 0
    property real rippleW: 0
    property real blinkT: -1
    property real nextBlink: 2
    property real tongueT: -1
    property real nextTongue: 1
    property real happyT: 0

    function toggle() {
        root.shown ? root.close() : root.open();
    }

    function open() {
        if (root.shown)
            return;
        root.reset();
        root.shown = true;
        Sfx.panel(true);
    }

    function close() {
        if (!root.shown)
            return;
        root.shown = false;
        Sfx.panelOut();
    }

    function reset() {
        const y = Math.floor(root.rows / 2);
        const c = [];
        for (let i = 0; i < 5; i++)
            c.push({ x: 7 - i, y: y });
        root.cells = c;
        root.prevCells = c.slice();
        root.dir = { x: 1, y: 0 };
        root.queue = [];
        root.score = 0;
        root.newBest = false;
        root.stepMs = 125;
        root.acc = 0;
        root.gulpT = -1;
        death.stop();
        board.dissolve = 0;
        root.spawnFood();
        root.phase = "ready";
    }

    function spawnFood() {
        const busy = {};
        for (const c of root.cells)
            busy[c.x + "," + c.y] = true;
        const free = [];
        for (let x = 1; x < root.cols - 1; x++)
            for (let y = 1; y < root.rows - 1; y++)
                if (!busy[x + "," + y])
                    free.push({ x: x, y: y });
        root.food = free.length ? free[Math.floor(Math.random() * free.length)] : { x: -5, y: -5 };
        root.foodA = 0;
    }

    function turn(dx, dy) {
        if (root.phase === "dead")
            return;
        const last = root.queue.length ? root.queue[root.queue.length - 1] : root.dir;
        if ((dx === -last.x && dy === -last.y) || (dx === last.x && dy === last.y)) {
            if (root.phase === "ready" || root.phase === "pause")
                root.phase = "play";
            return;
        }
        if (root.queue.length < 3) {
            const q = root.queue.slice();
            q.push({ x: dx, y: dy });
            root.queue = q;
        }
        if (root.phase === "ready" || root.phase === "pause")
            root.phase = "play";
    }

    function blocked(x, y, grow) {
        if (x < 0 || y < 0 || x >= root.cols || y >= root.rows)
            return true;
        const n = root.cells.length - (grow ? 0 : 1);
        for (let i = 0; i < n; i++)
            if (root.cells[i].x === x && root.cells[i].y === y)
                return true;
        return false;
    }

    function think() {
        const h = root.cells[0];
        const opts = [{ x: 1, y: 0 }, { x: -1, y: 0 }, { x: 0, y: 1 }, { x: 0, y: -1 }];
        let best = null;
        let bestScore = -1e9;
        for (const o of opts) {
            if (o.x === -root.dir.x && o.y === -root.dir.y)
                continue;
            const nx = h.x + o.x;
            const ny = h.y + o.y;
            if (root.blocked(nx, ny, false))
                continue;
            let room = 0;
            for (const o2 of opts)
                if (!root.blocked(nx + o2.x, ny + o2.y, false))
                    room++;
            const dist = Math.abs(root.food.x - nx) + Math.abs(root.food.y - ny);
            const sc = -dist + room * 1.5 + (o.x === root.dir.x && o.y === root.dir.y ? 0.4 : 0);
            if (sc > bestScore) {
                bestScore = sc;
                best = o;
            }
        }
        if (best && (best.x !== root.dir.x || best.y !== root.dir.y))
            root.queue = [best];
    }

    function tick() {
        if (root.autopilot)
            root.think();
        if (root.queue.length) {
            root.dir = root.queue[0];
            root.queue = root.queue.slice(1);
        }
        const h = root.cells[0];
        const nx = h.x + root.dir.x;
        const ny = h.y + root.dir.y;
        const eat = nx === root.food.x && ny === root.food.y;

        if (root.blocked(nx, ny, eat)) {
            root.die();
            return;
        }

        root.prevCells = root.cells;
        const next = [{ x: nx, y: ny }].concat(eat ? root.cells : root.cells.slice(0, -1));
        root.cells = next;

        if (eat) {
            root.score++;
            root.stepMs = Math.max(66, 125 - root.score * 2.4);
            root.eatenX = (root.food.x + 0.5) * board.cell;
            root.eatenY = (root.food.y + 0.5) * board.cell;
            root.foodPop = 1;
            root.rippleT = 0;
            root.rippleX = root.eatenX;
            root.rippleY = root.eatenY;
            root.rippleW = 1;
            root.gulpT = 0;
            root.happyT = 0.7;
            root.spawnFood();
            Sfx.pick();
            scorePulse.restart();
        }
    }

    function die() {
        root.phase = "dead";
        root.prevCells = root.cells;
        root.acc = 0;
        if (root.score > store.best) {
            store.best = root.score;
            root.newBest = true;
            file.writeAdapter();
        }
        const h = root.cells[0];
        root.rippleT = 0;
        root.rippleX = (h.x + 0.5) * board.cell;
        root.rippleY = (h.y + 0.5) * board.cell;
        root.rippleW = 1.4;
        Sfx.toggleOff();
        death.restart();
        if (root.autopilot)
            restartLater.restart();
    }

    Timer {
        id: restartLater
        interval: 2200
        onTriggered: if (root.shown && root.autopilot) { root.reset(); root.phase = "play"; }
    }

    function frame(dt) {
        dt = Math.min(dt, 0.05);
        root.clock += dt;

        if (root.phase === "play") {
            root.acc += dt * 1000;
            while (root.acc >= root.stepMs && root.phase === "play") {
                root.acc -= root.stepMs;
                root.tick();
            }
        }
        const f = root.phase === "play" ? Math.min(1, root.acc / root.stepMs) : 1;
        const e = f * f * (3 - 2 * f);
        const t = 0.35 * f + 0.65 * e;

        const cs = board.cell;
        const pts = [];
        const cur = root.cells;
        const prev = root.prevCells;
        for (let i = 0; i < cur.length; i++) {
            const a = prev[Math.min(i, prev.length - 1)];
            const b = cur[i];
            pts.push({ x: (a.x + (b.x - a.x) * t + 0.5) * cs,
                       y: (a.y + (b.y - a.y) * t + 0.5) * cs });
        }
        const smooth = Lib.chaikin(pts, 3);

        root.foodA = Math.min(1, root.foodA + dt * 2.2);
        root.foodPop = Math.max(0, root.foodPop - dt * 3.5);
        root.rippleT = Math.min(1, root.rippleT + dt * 0.9);
        if (root.gulpT >= 0) {
            root.gulpT += dt / Math.max(0.6, cur.length * root.stepMs / 1000 * 0.9);
            if (root.gulpT > 1)
                root.gulpT = -1;
        }

        root.nextBlink -= dt;
        if (root.nextBlink <= 0 && root.blinkT < 0) {
            root.blinkT = 0;
            root.nextBlink = 2.5 + Math.random() * 4;
        }
        let blink = 1;
        if (root.blinkT >= 0) {
            root.blinkT += dt / 0.22;
            blink = Math.abs(1 - 2 * Math.min(1, root.blinkT));
            if (root.blinkT >= 1) {
                root.blinkT = -1;
                blink = 1;
            }
        }

        root.nextTongue -= dt;
        if (root.nextTongue <= 0 && root.tongueT < 0 && root.phase !== "dead") {
            root.tongueT = 0;
            root.nextTongue = 1.8 + Math.random() * 3.5;
        }
        let tongue = 0;
        if (root.tongueT >= 0) {
            root.tongueT += dt / 0.6;
            const k = root.tongueT;
            tongue = Math.max(0, Math.sin(Math.min(1, k) * Math.PI) * (0.75 + 0.25 * Math.sin(k * 40)));
            if (k >= 1)
                root.tongueT = -1;
        }

        root.happyT = Math.max(0, root.happyT - dt);
        snake.mood = root.phase === "dead" ? 2 : (root.happyT > 0 ? 1 : 0);

        if (root.phase === "play" && smooth.length > 4) {
            let along = 0;
            const total = Lib.pathLength(smooth);
            const amp = cs * 0.10;
            const out = [smooth[0]];
            for (let i = 1; i < smooth.length; i++) {
                const a = smooth[i - 1];
                const b = smooth[i];
                along += Math.hypot(b.x - a.x, b.y - a.y);
                const dx = b.x - a.x;
                const dy = b.y - a.y;
                const l = Math.hypot(dx, dy) || 1;
                const u = along / total;
                const env = Math.min(1, u * 5) * (1 - u * 0.4);
                const w = Math.sin(along / (cs * 1.6) - root.clock * 7) * amp * env;
                out.push({ x: b.x - dy / l * w, y: b.y + dx / l * w });
            }
            smooth.splice(0, smooth.length, ...out);
        }

        const ease = 1 - Math.pow(1 - root.foodA, 3);
        snake.time = root.clock;
        snake.blink = blink;
        snake.tongue = tongue;
        snake.gulp = root.gulpT;
        snake.food = Qt.vector4d((root.food.x + 0.5) * cs, (root.food.y + 0.5) * cs,
                                 cs * 0.30 * (0.4 + 0.6 * ease), ease);
        snake.push(smooth);

        dots.time = root.clock;
        dots.headPos = Qt.vector2d(smooth[0].x, smooth[0].y);
        dots.foodPos = Qt.vector2d((root.food.x + 0.5) * cs, (root.food.y + 0.5) * cs);
        dots.ripple = Qt.vector4d(root.rippleX, root.rippleY, root.rippleT, root.rippleW);
    }

    FileView {
        id: file
        path: Quickshell.statePath("snake.json")
        JsonAdapter {
            id: store
            property int best: 0
        }
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-snake"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.screenOverride ? WlrKeyboardFocus.None
                                                         : WlrKeyboardFocus.Exclusive

        screen: root.screenOverride ? root.screenOverride : Focus.screen
        visible: root.shown || card.opacity > 0.01

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        exclusiveZone: 0
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.50)
            opacity: root.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        FrameAnimation {
            running: win.visible
            onTriggered: root.frame(frameTime)
        }

        Rectangle {
            id: card

            readonly property real pad: Math.round(board.cell * 0.7)

            anchors.centerIn: parent
            width: board.width + card.pad * 2
            height: hud.height + board.height + hint.height + card.pad * 2 + 28
            radius: Shape.modal
            color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.88)
            antialiasing: true

            opacity: root.shown ? 1 : 0
            scale: root.shown ? 1 : 0.94
            Behavior on opacity { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } }
            Behavior on scale {
                NumberAnimation {
                    duration: Motion.lazy
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Motion.glide
                }
            }

            MouseArea { anchors.fill: parent }

            Sheen {
                anchors.fill: parent
                radius: parent.radius
                edgeOpacity: 0.22
            }

            Item {
                id: hud

                x: card.pad
                y: card.pad * 0.7
                width: board.width
                height: 46

                Row {
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    spacing: 10

                    Text {
                        id: scoreText
                        text: String(root.score)
                        color: Colors.fg
                        font.family: Fonts.display
                        font.pixelSize: 38
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }

                        Text {
                            anchors.fill: parent
                            text: parent.text
                            font: parent.font
                            color: Colors.accentGlow
                            opacity: 0
                            id: scoreFlash
                        }
                    }

                    Text {
                        anchors.baseline: scoreText.baseline
                        text: I18n.t("snake.score")
                        color: Colors.fgDim
                        font.family: Fonts.display
                        font.pixelSize: 14
                    }
                }

                SequentialAnimation {
                    id: scorePulse
                    NumberAnimation { target: scoreFlash; property: "opacity"; to: 1; duration: 70 }
                    NumberAnimation { target: scoreFlash; property: "opacity"; to: 0; duration: 650; easing.type: Easing.OutCubic }
                }

                Row {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 6
                    spacing: 8

                    Text {
                        text: I18n.t("snake.best")
                        color: Colors.fgDim
                        font.family: Fonts.display
                        font.pixelSize: 14
                    }
                    Text {
                        text: String(Math.max(store.best, root.score))
                        color: root.newBest ? Colors.accent : Colors.fg
                        font.family: Fonts.display
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        font.features: { "tnum": 1 }
                        Behavior on color { ColorAnimation { duration: Motion.slow } }
                    }
                }
            }

            Item {
                id: board

                readonly property real cell: Math.floor(Math.min(
                    win.width * 0.62 / root.cols, win.height * 0.6 / root.rows))
                property real dissolve: 0

                x: card.pad
                y: hud.y + hud.height + 14
                width: root.cols * board.cell
                height: root.rows * board.cell

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: -board.cell * 0.25
                    radius: Shape.card
                    color: Qt.rgba(0, 0, 0, 0.18)
                    border.width: 1
                    border.color: Colors.alpha(Colors.outline, 0.22)
                }

                ShaderEffect {
                    id: dots
                    anchors.fill: parent

                    property vector2d size: Qt.vector2d(width, height)
                    property real cell: board.cell
                    property real time: 0
                    property vector2d headPos: Qt.vector2d(0, 0)
                    property vector2d foodPos: Qt.vector2d(0, 0)
                    property vector4d ripple: Qt.vector4d(0, 0, 1, 0)
                    property color dotColor: Colors.fgDim
                    property color hotColor: Colors.accentGlow
                    property color foodColor: Colors.bad

                    blending: true
                    fragmentShader: Qt.resolvedUrl("../design/shaders/snakeboard.frag.qsb")
                }

                SnakeBody {
                    id: snake
                    anchors.fill: parent
                    anchors.margins: 0
                    radius: board.cell * 0.40
                    dissolve: board.dissolve
                    glow: 0.5
                }

                Rectangle {
                    readonly property real s: board.cell * 0.30 * (1 + (1 - root.foodPop) * 1.6)
                    x: root.eatenX - s
                    y: root.eatenY - s
                    width: s * 2
                    height: s * 2
                    radius: s
                    color: "transparent"
                    border.width: 2
                    border.color: Colors.bad
                    opacity: root.foodPop
                    visible: root.foodPop > 0.01
                }

                NumberAnimation {
                    id: death
                    target: board
                    property: "dissolve"
                    from: 0
                    to: 1
                    duration: 1400
                    easing.type: Easing.InOutCubic
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    opacity: root.phase === "play" ? 0 : 1
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.phase === "dead"
                              ? (root.newBest ? I18n.t("snake.newBest") : String(root.score))
                              : root.phase === "pause" ? I18n.t("snake.paused") : ""
                        visible: text !== ""
                        color: root.newBest ? Colors.accent : Colors.fg
                        font.family: Fonts.display
                        font.pixelSize: 34
                        font.weight: Font.Bold
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.35)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.phase === "dead" ? I18n.t("snake.again") : I18n.t("snake.start")
                        color: Colors.fg
                        opacity: 0.78
                        font.family: Fonts.display
                        font.pixelSize: 17
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.35)
                    }
                }
            }

            Text {
                id: hint
                anchors.horizontalCenter: parent.horizontalCenter
                y: board.y + board.height + 16
                text: I18n.t("snake.hint")
                color: Colors.fgDim
                opacity: 0.7
                font.family: Fonts.display
                font.pixelSize: 13
            }
        }

        FocusScope {
            anchors.fill: parent
            focus: true

            Item {
                anchors.fill: parent
                focus: true

                Keys.onPressed: (event) => {
                    const k = event.key;
                    if (k === Qt.Key_Escape) {
                        root.close();
                    } else if (k === Qt.Key_Left || k === Qt.Key_A || k === Qt.Key_H) {
                        root.turn(-1, 0);
                    } else if (k === Qt.Key_Right || k === Qt.Key_D || k === Qt.Key_L) {
                        root.turn(1, 0);
                    } else if (k === Qt.Key_Up || k === Qt.Key_W || k === Qt.Key_K) {
                        root.turn(0, -1);
                    } else if (k === Qt.Key_Down || k === Qt.Key_S || k === Qt.Key_J) {
                        root.turn(0, 1);
                    } else if (k === Qt.Key_Space || k === Qt.Key_P) {
                        if (root.phase === "play")
                            root.phase = "pause";
                        else if (root.phase === "pause")
                            root.phase = "play";
                        else if (root.phase === "dead")
                            root.reset();
                    } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                        if (root.phase === "dead")
                            root.reset();
                    } else {
                        return;
                    }
                    event.accepted = true;
                }
            }
        }
    }
}
