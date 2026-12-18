import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property bool shown: false
    property var screenOverride: null
    property bool autopilot: false

    readonly property int cw: 10
    readonly property int ch: 20
    readonly property int b: 5
    readonly property int gw: root.cw * root.b
    readonly property int gh: root.ch * root.b

    readonly property var shapes: [
        [[0, 1], [1, 1], [2, 1], [3, 1]],
        [[0, 0], [1, 0], [0, 1], [1, 1]],
        [[1, 0], [0, 1], [1, 1], [2, 1]],
        [[1, 0], [2, 0], [0, 1], [1, 1]],
        [[0, 0], [1, 0], [1, 1], [2, 1]],
        [[0, 0], [0, 1], [1, 1], [2, 1]],
        [[2, 0], [0, 1], [1, 1], [2, 1]]
    ]
    readonly property var tints: ["#f2c46d", "#ec8a6c", "#6fb7e0", "#9fd18c"]

    property string phase: "ready"
    property int score: 0
    property real shownScore: 0
    property int level: 1
    property int combo: 0
    property bool newBest: false
    property real clock: 0
    property real dead: 0
    property real danger: 0

    property var col: new Uint8Array(0)
    property var shd: new Uint8Array(0)
    property var burnAt: new Float32Array(0)
    property int burning: 0
    property real simAcc: 0
    property int simCount: 0
    property real drainT: 0

    property var piece: null
    property var next: null
    property real lockT: 0
    property real spawnWait: 0
    property bool soft: false
    property bool hard: false
    property real ghostY: 0
    property real aiT: 0
    property var aiGoal: null

    property real beatPer: 0
    property bool burnHold: false
    property bool waitBeat: false
    property real hardSpeed: 900

    function beat() {
        const p = root.piece;
        if (!root.waitBeat || !p || root.phase !== "play")
            return;
        root.waitBeat = false;
        const dist = Math.max(1, root.ghostY - Math.floor(p.gy));
        root.hardSpeed = Math.max(120, dist / Math.max(0.2, root.beatPer));
        root.hard = true;
    }

    function seed(rows) {
        const W = root.gw, H = root.gh;
        let color = 1 + Math.floor(Math.random() * 4);
        let y = H - 1;
        while (y > H - 1 - rows) {
            const band = 4 + Math.floor(Math.random() * 3);
            const gap = Math.floor(Math.random() * (W - 8)) + 4;
            for (let k = 0; k < band && y > H - 1 - rows; k++, y--) {
                for (let x = 0; x < W; x++) {
                    const wob = Math.sin(x * 0.35 + y) > 0.92;
                    let c = wob ? 1 + ((color + 1) % 4) : color;
                    if (y === H - rows && Math.abs(x - gap) < 3)
                        c = 0;
                    const i = y * W + x;
                    root.col[i] = c;
                    root.shd[i] = 40 + Math.floor(Math.random() * 215);
                }
            }
            color = 1 + (color % 4);
        }
    }

    function toggle() {
        root.shown ? root.close() : root.open();
    }

    function open() {
        if (root.shown)
            return;
        root.reset(false);
        root.shown = true;
        Sfx.panel(true);
    }

    function close() {
        if (!root.shown)
            return;
        root.shown = false;
        root.soft = false;
        Sfx.panelOut();
    }

    function reset(drain) {
        const n = root.gw * root.gh;
        if (!drain || root.col.length !== n) {
            root.col = new Uint8Array(n);
            root.shd = new Uint8Array(n);
            root.burnAt = new Float32Array(n).fill(-1);
        } else {
            root.burnAt.fill(-1);
        }
        root.burning = 0;
        root.score = 0;
        root.shownScore = 0;
        root.level = 1;
        root.combo = 0;
        root.newBest = false;
        root.piece = null;
        root.next = root.makePiece();
        root.dead = 0;
        root.drainT = drain ? 1.3 : 0;
        root.spawnWait = drain ? 1.3 : 0.2;
        root.phase = drain || root.autopilot ? "play" : "ready";
    }

    function makePiece() {
        const s = Math.floor(Math.random() * root.shapes.length);
        return { cells: root.shapes[s].map(c => [c[0], c[1]]), color: 1 + Math.floor(Math.random() * 4) };
    }

    function spawn() {
        const p = root.next;
        root.next = root.makePiece();
        let w = 0, h = 0;
        for (const c of p.cells) {
            w = Math.max(w, c[0] + 1);
            h = Math.max(h, c[1] + 1);
        }
        p.gx = Math.floor((root.cw - w) / 2) * root.b;
        p.tx = p.gx;
        p.gy = -h * root.b;
        p.fx = p.gx;
        root.lockT = 0;
        root.hard = false;
        if (!root.fits(p.cells, p.gx, Math.floor(p.gy) + root.b)) {
            root.gameOver();
            return;
        }
        root.piece = p;
        root.aiGoal = null;
        root.aiT = 0.25;
    }

    function fits(cells, gx, gy) {
        const B = root.b, W = root.gw, H = root.gh, C = root.col;
        for (const c of cells) {
            const x0 = gx + c[0] * B;
            const y0 = gy + c[1] * B;
            if (x0 < 0 || x0 + B > W || y0 + B > H)
                return false;
            for (let y = Math.max(0, y0); y < y0 + B; y++) {
                const row = y * W;
                for (let x = x0; x < x0 + B; x++)
                    if (C[row + x] !== 0)
                        return false;
            }
        }
        return true;
    }

    function shift(d) {
        const p = root.piece;
        if (!p || root.phase !== "play")
            return;
        const t = p.tx + d * root.b;
        if (root.fits(p.cells, t, Math.floor(p.gy))) {
            p.tx = t;
            Sfx.tick();
        }
    }

    function rotate() {
        const p = root.piece;
        if (!p || root.phase !== "play")
            return;
        let cells = p.cells.map(c => [-c[1], c[0]]);
        let mx = 99, my = 99, ox = 0, oy = 0;
        for (const c of cells) {
            mx = Math.min(mx, c[0]);
            my = Math.min(my, c[1]);
        }
        cells = cells.map(c => [c[0] - mx, c[1] - my]);
        for (const c of p.cells) {
            ox = Math.max(ox, c[0]);
            oy = Math.max(oy, c[1]);
        }
        let nx = 0, ny = 0;
        for (const c of cells) {
            nx = Math.max(nx, c[0]);
            ny = Math.max(ny, c[1]);
        }
        const base = p.tx + Math.round((ox - nx) / 2) * root.b;
        const gy = Math.floor(p.gy) + Math.round((oy - ny) / 2) * root.b;
        for (const k of [0, -1, 1, -2, 2]) {
            const x = base + k * root.b;
            if (root.fits(cells, x, gy)) {
                p.cells = cells;
                p.gx = x;
                p.tx = x;
                p.fx = x;
                p.gy = gy + (p.gy - Math.floor(p.gy));
                Sfx.tap();
                return;
            }
        }
    }

    function drop() {
        if (!root.piece || root.phase !== "play")
            return;
        root.hardSpeed = 900;
        root.hard = true;
        Sfx.swoosh();
    }

    function land() {
        const p = root.piece;
        const B = root.b, W = root.gw;
        const gy = Math.floor(p.gy);
        let top = 9999;
        for (const c of p.cells) {
            const x0 = p.gx + c[0] * B;
            const y0 = gy + c[1] * B;
            top = Math.min(top, y0);
            for (let y = 0; y < B; y++)
                for (let x = 0; x < B; x++) {
                    const yy = y0 + y;
                    if (yy < 0)
                        continue;
                    const i = yy * W + x0 + x;
                    root.col[i] = p.color;
                    root.shd[i] = 40 + Math.floor(Math.random() * 215);
                }
        }
        root.piece = null;
        root.waitBeat = false;
        if (root.autopilot)
            root.soft = false;
        root.score += 4;
        root.combo = 0;
        root.spawnWait = 0.16;
        Sfx.pick();
        if (top < B) {
            root.gameOver();
        }
    }

    function gameOver() {
        root.phase = "over";
        root.piece = null;
        if (root.score > store.best) {
            store.best = root.score;
            root.newBest = true;
            file.writeAdapter();
        }
        deadAnim.restart();
        Sfx.toggleOff();
        if (root.autopilot)
            againLater.restart();
    }

    Timer {
        id: againLater
        interval: 2600
        onTriggered: if (root.shown && root.autopilot) root.restart()
    }

    function restart() {
        root.reset(true);
        deadAnim.stop();
        undeadAnim.restart();
    }

    function simStep() {
        const W = root.gw, H = root.gh, C = root.col, S = root.shd, BA = root.burnAt;
        const draining = root.drainT > 0;
        if (draining) {
            const row = (H - 1) * W;
            for (let x = 0; x < W; x++)
                if (BA[row + x] < 0) {
                    C[row + x] = 0;
                }
        }
        let moved = 0;
        for (let y = H - 2; y >= 0; y--) {
            const flip = Math.random() < 0.5;
            const row = y * W;
            for (let k = 0; k < W; k++) {
                const x = flip ? k : W - 1 - k;
                const i = row + x;
                const c = C[i];
                if (c === 0 || BA[i] >= 0)
                    continue;
                const below = i + W;
                if (C[below] === 0) {
                    C[below] = c; S[below] = S[i]; C[i] = 0;
                    moved++;
                    continue;
                }
                const first = Math.random() < 0.5 ? -1 : 1;
                for (const d of [first, -first]) {
                    const nx = x + d;
                    if (nx < 0 || nx >= W)
                        continue;
                    const j = below + d;
                    if (C[j] === 0 && C[i + d] === 0) {
                        C[j] = c; S[j] = S[i]; C[i] = 0;
                        moved++;
                        break;
                    }
                }
            }
        }
        return moved;
    }

    property var dist: new Int16Array(0)
    property var queue: new Int32Array(0)

    function findBridges() {
        const W = root.gw, H = root.gh, C = root.col, BA = root.burnAt;
        const n = W * H;
        if (root.dist.length !== n) {
            root.dist = new Int16Array(n);
            root.queue = new Int32Array(n);
        }
        const D = root.dist, Q = root.queue;
        let found = 0;
        for (let color = 1; color <= 4; color++) {
            D.fill(-1);
            let qh = 0, qt = 0;
            for (let y = 0; y < H; y++) {
                const i = y * W;
                if (C[i] === color && BA[i] < 0) {
                    D[i] = 0;
                    Q[qt++] = i;
                }
            }
            if (!qt)
                continue;
            let reached = false;
            while (qh < qt) {
                const i = Q[qh++];
                const x = i % W;
                if (x === W - 1)
                    reached = true;
                const y = (i - x) / W;
                for (let dy = -1; dy <= 1; dy++) {
                    const yy = y + dy;
                    if (yy < 0 || yy >= H)
                        continue;
                    for (let dx = -1; dx <= 1; dx++) {
                        const xx = x + dx;
                        if (xx < 0 || xx >= W || (dx === 0 && dy === 0))
                            continue;
                        const j = yy * W + xx;
                        if (D[j] < 0 && C[j] === color && BA[j] < 0) {
                            D[j] = D[i] + 1;
                            Q[qt++] = j;
                        }
                    }
                }
            }
            if (!reached)
                continue;
            const keep = new Uint8Array(n);
            let kh = 0, kt = 0;
            const K = new Int32Array(qt);
            for (let y = 0; y < H; y++) {
                const i = y * W + W - 1;
                if (D[i] >= 0) {
                    keep[i] = 1;
                    K[kt++] = i;
                }
            }
            while (kh < kt) {
                const i = K[kh++];
                const x = i % W;
                const y = (i - x) / W;
                for (let dy = -1; dy <= 1; dy++)
                    for (let dx = -1; dx <= 1; dx++) {
                        const xx = x + dx, yy = y + dy;
                        if (xx < 0 || yy < 0 || xx >= W || yy >= H)
                            continue;
                        const j = yy * W + xx;
                        if (!keep[j] && D[j] >= 0) {
                            keep[j] = 1;
                            K[kt++] = j;
                        }
                    }
            }
            let sx = 0, sy = 0;
            for (let q = 0; q < kt; q++) {
                const i = K[q];
                const x = i % W;
                BA[i] = root.clock + x * 0.0075 + Math.random() * 0.05;
                sx += x;
                sy += (i - x) / W;
            }
            root.burning += kt;
            found += kt;
            root.combo++;
            const gain = kt * root.combo;
            root.score += gain;
            root.popup("+" + gain + (root.combo > 1 ? "  ×" + root.combo : ""),
                       sx / kt, sy / kt);
        }
        if (found) {
            Sfx.isleOk();
            root.level = 1 + Math.floor(root.score / 1800);
        }
    }

    function popup(text, gx, gy) {
        pop.text = text;
        pop.px = gx * board.grain;
        pop.py = gy * board.grain;
        popAnim.restart();
    }

    function sweepBurn() {
        const BA = root.burnAt, C = root.col;
        let left = 0;
        for (let i = 0; i < BA.length; i++) {
            if (BA[i] < 0)
                continue;
            if (root.clock - BA[i] > 0.6) {
                BA[i] = -1;
                C[i] = 0;
            } else {
                left++;
            }
        }
        root.burning = left;
    }

    function dropY(p) {
        let y = Math.floor(p.gy);
        while (root.fits(p.cells, p.tx, y + 1))
            y++;
        return y;
    }

    function aiPlan() {
        const p = root.piece;
        let best = null;
        let cells = p.cells;
        for (let r = 0; r < 4; r++) {
            let w = 0;
            for (const c of cells)
                w = Math.max(w, c[0] + 1);
            for (let cx = 0; cx + w <= root.cw; cx++) {
                const gx = cx * root.b;
                let y = Math.max(0, Math.floor(p.gy));
                if (!root.fits(cells, gx, y))
                    continue;
                while (root.fits(cells, gx, y + 1))
                    y++;
                let sc = y * 1.0;
                for (const c of cells) {
                    const x0 = gx + c[0] * root.b;
                    const y1 = y + c[1] * root.b + root.b;
                    if (y1 < root.gh)
                        for (let x = x0; x < x0 + root.b; x++)
                            if (root.col[y1 * root.gw + x] === p.color)
                                sc += 1.2;
                }
                sc += Math.random() * 3;
                if (!best || sc > best.sc)
                    best = { sc: sc, gx: gx, rot: r };
            }
            cells = cells.map(c => [-c[1], c[0]]);
            let mx = 99, my = 99;
            for (const c of cells) {
                mx = Math.min(mx, c[0]);
                my = Math.min(my, c[1]);
            }
            cells = cells.map(c => [c[0] - mx, c[1] - my]);
        }
        root.aiGoal = best;
    }

    function frame(dt) {
        dt = Math.min(dt, 1 / 30);
        root.clock += dt;
        root.shownScore += (root.score - root.shownScore) * Math.min(1, dt * 8);

        if (root.phase === "play" || root.phase === "over" || root.drainT > 0) {
            root.drainT = Math.max(0, root.drainT - dt);
            root.simAcc += dt * (root.drainT > 0 ? 240 : 115);
            let guard = 0;
            while (root.simAcc >= 1 && guard++ < 8) {
                root.simAcc -= 1;
                root.simStep();
                root.simCount++;
                if (root.simCount % 6 === 0 && root.phase === "play" && root.drainT <= 0 && !root.burnHold)
                    root.findBridges();
            }
            if (root.burning > 0)
                root.sweepBurn();
        }

        if (root.phase === "play") {
            if (!root.piece) {
                root.spawnWait -= dt;
                if (root.spawnWait <= 0 && root.drainT <= 0)
                    root.spawn();
            }
            const p = root.piece;
            if (p) {
                if (root.autopilot) {
                    root.aiT -= dt;
                    if (!root.aiGoal && root.aiT <= 0 && p.gy > -root.b)
                        root.aiPlan();
                    if (root.aiGoal && root.aiT <= 0) {
                        root.aiT = 0.11;
                        if (root.aiGoal.rot > 0) {
                            root.rotate();
                            root.aiGoal.rot--;
                        } else if (p.tx < root.aiGoal.gx) {
                            root.shift(1);
                        } else if (p.tx > root.aiGoal.gx) {
                            root.shift(-1);
                        } else if (!root.hard) {
                            if (root.beatPer > 0)
                                root.waitBeat = true;
                            else
                                root.soft = true;
                        }
                    }
                }

                p.fx += (p.tx - p.fx) * Math.min(1, dt * 22);
                while (p.gx !== p.tx) {
                    const d = p.tx > p.gx ? 1 : -1;
                    if (Math.abs(p.fx - p.gx) < 0.5)
                        break;
                    if (!root.fits(p.cells, p.gx + d, Math.floor(p.gy))) {
                        p.tx = p.gx;
                        p.fx = p.gx;
                        break;
                    }
                    p.gx += d;
                }

                const speed = root.hard ? root.hardSpeed : root.soft ? 130 : 16 + root.level * 5;
                if (!root.fits(p.cells, p.gx, Math.floor(p.gy) + 1)) {
                    p.gy = Math.floor(p.gy);
                    root.lockT += dt;
                    if (root.hard || root.lockT > 0.25)
                        root.land();
                } else {
                    root.lockT = 0;
                    const ny = p.gy + speed * dt;
                    let y = Math.floor(p.gy);
                    const target = Math.floor(ny);
                    let blocked = false;
                    while (y < target) {
                        if (root.fits(p.cells, p.gx, y + 1)) {
                            y++;
                        } else {
                            blocked = true;
                            break;
                        }
                    }
                    p.gy = blocked ? y : ny;
                }
                if (root.piece)
                    root.ghostY = root.dropY(root.piece);
            }
        }

        let top = root.gh;
        const C = root.col;
        for (let y = 0; y < root.gh && top === root.gh; y += 2) {
            const row = y * root.gw;
            for (let x = 0; x < root.gw; x++)
                if (C[row + x] !== 0) {
                    top = y;
                    break;
                }
        }
        const want = Math.max(0, 1 - top / (root.b * 5));
        root.danger += (want - root.danger) * Math.min(1, dt * 3);

        const n3 = root.gw * root.gh * 3;
        if (root.buf.length !== n3)
            root.buf = new Uint8Array(n3);
        if (root.col.length === root.gw * root.gh) {
            root.paintInto(root.buf);
            grid.push(root.buf);
        }
        field.time = root.clock;
    }

    property var buf: new Uint8Array(0)

    function paintInto(d) {
        const W = root.gw, H = root.gh, C = root.col, S = root.shd, BA = root.burnAt;
        const now = root.clock;
        for (let i = 0, o = 0; i < W * H; i++, o += 3) {
            const c = C[i];
            d[o] = c ? c * 40 + 5 : 0;
            d[o + 1] = c ? S[i] : 0;
            const ba = BA[i];
            d[o + 2] = ba >= 0 ? 1 + Math.round((((ba % 1.25) + 1.25) % 1.25) / 1.25 * 254) : 0;
        }
        const p = root.piece;
        if (!p)
            return;
        const B = root.b;
        const put = (gx, gy, flag, skipBusy) => {
            for (const c of p.cells) {
                const x0 = gx + c[0] * B;
                const y0 = gy + c[1] * B;
                for (let ly = 0; ly < B; ly++) {
                    const y = y0 + ly;
                    if (y < 0 || y >= H)
                        continue;
                    for (let lx = 0; lx < B; lx++) {
                        const x = x0 + lx;
                        if (x < 0 || x >= W)
                            continue;
                        const o = (y * W + x) * 3;
                        if (skipBusy && d[o] !== 0)
                            continue;
                        d[o] = p.color * 40 + flag * 10 + 5;
                        d[o + 1] = (ly * B + lx) * 7;
                        d[o + 2] = 0;
                    }
                }
            }
        };
        if (root.ghostY > Math.floor(p.gy) + B)
            put(p.tx, root.ghostY, 2, true);
        put(Math.round(p.fx), Math.floor(p.gy), 1, false);
    }

    FileView {
        id: file
        path: Quickshell.statePath("sand.json")
        printErrors: false
        JsonAdapter {
            id: store
            property int best: 0
        }
    }

    NumberAnimation {
        id: deadAnim
        target: root
        property: "dead"
        to: 1
        duration: 1600
        easing.type: Easing.InOutCubic
    }

    NumberAnimation {
        id: undeadAnim
        target: root
        property: "dead"
        to: 0
        duration: 900
        easing.type: Easing.OutCubic
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-sand"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.screenOverride || !root.shown
                                     ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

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

            readonly property real pad: 26

            anchors.centerIn: parent
            width: board.width + side.width + card.pad * 3
            height: board.height + hint.height + card.pad * 2 + 18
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
                id: board

                readonly property int grain: Math.max(3, Math.floor(win.height * 0.72 / root.gh))

                x: card.pad
                y: card.pad
                width: root.gw * board.grain
                height: root.gh * board.grain

                RectangularShadow {
                    anchors.fill: parent
                    radius: 14
                    blur: 30
                    color: Colors.accentGlow
                    opacity: 0.06 + 0.35 * Math.min(1, root.burning / 300)
                    Behavior on opacity { NumberAnimation { duration: 260 } }
                }

                DataGrid {
                    id: grid
                    cols: root.gw
                    rows: root.gh
                    active: win.visible
                }

                ShaderEffect {
                    id: field
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: boardMask
                    }

                    property var source: grid.tex
                    property vector2d grid: Qt.vector2d(root.gw, root.gh)
                    property vector2d size: Qt.vector2d(width, height)
                    property real time: 0
                    property real dead: root.dead
                    property real block: root.b
                    property real danger: root.danger
                    property color c1: root.tints[0]
                    property color c2: root.tints[1]
                    property color c3: root.tints[2]
                    property color c4: root.tints[3]
                    property color back: Qt.darker(Colors.bg, 1.35)
                    property color hot: Colors.accentGlow

                    fragmentShader: Qt.resolvedUrl("../design/shaders/sandfield.frag.qsb")
                }

                Item {
                    id: boardMask
                    anchors.fill: parent
                    layer.enabled: true
                    visible: false
                    Rectangle {
                        anchors.fill: parent
                        radius: 14
                        color: "black"
                    }
                }

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: "transparent"
                    border.width: 1
                    border.color: Colors.alpha(Colors.outline, 0.22)
                }

                Text {
                    id: pop

                    property real px: 0
                    property real py: 0
                    property real t: 1

                    x: Math.max(4, Math.min(board.width - width - 4, px - width / 2))
                    y: py - height / 2 - 46 * t
                    opacity: Math.sin(Math.min(1, t) * Math.PI) * 1.2
                    scale: 0.9 + 0.2 * (1 - Math.pow(1 - Math.min(1, t * 3), 3))
                    visible: t < 1
                    color: Colors.fg
                    font.family: Fonts.display
                    font.pixelSize: 26
                    font.weight: Font.Bold
                    style: Text.Raised
                    styleColor: Qt.rgba(0, 0, 0, 0.45)

                    NumberAnimation on t {
                        id: popAnim
                        running: false
                        from: 0
                        to: 1
                        duration: 1300
                        easing.type: Easing.OutSine
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 8
                    opacity: root.phase === "play" ? 0 : 1
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.phase === "over"
                              ? (root.newBest ? I18n.t("sand.newBest") : I18n.t("sand.over"))
                              : root.phase === "pause" ? I18n.t("sand.paused") : I18n.t("sand.title")
                        color: root.newBest ? Colors.accent : Colors.fg
                        font.family: Fonts.display
                        font.pixelSize: 34
                        font.weight: Font.Bold
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.45)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: board.width - 40
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        text: root.phase === "over" ? I18n.t("sand.again") : I18n.t("sand.start")
                        color: Colors.fg
                        opacity: 0.8
                        font.family: Fonts.display
                        font.pixelSize: 15
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.45)
                    }
                }
            }

            Column {
                id: side

                x: board.x + board.width + card.pad
                y: card.pad
                width: 150
                spacing: 6

                Text {
                    text: I18n.t("sand.score")
                    color: Colors.fgDim
                    font.family: Fonts.display
                    font.pixelSize: 14
                }
                Text {
                    text: String(Math.round(root.shownScore))
                    color: Colors.fg
                    font.family: Fonts.display
                    font.pixelSize: 40
                    font.weight: Font.Bold
                    font.features: { "tnum": 1 }
                }

                Item { width: 1; height: 8 }

                Text {
                    text: I18n.t("sand.best")
                    color: Colors.fgDim
                    font.family: Fonts.display
                    font.pixelSize: 14
                }
                Text {
                    text: String(Math.max(store.best, root.score))
                    color: root.newBest ? Colors.accent : Colors.fg
                    font.family: Fonts.display
                    font.pixelSize: 22
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                    Behavior on color { ColorAnimation { duration: Motion.slow } }
                }

                Item { width: 1; height: 18 }

                Text {
                    text: I18n.t("sand.next")
                    color: Colors.fgDim
                    font.family: Fonts.display
                    font.pixelSize: 14
                }

                Item {
                    id: preview
                    width: 150
                    height: 80

                    property var p: root.next
                    property var shownP: null
                    property real k: 1

                    onPChanged: {
                        if (!preview.shownP) {
                            preview.shownP = preview.p;
                            return;
                        }
                        swap.restart();
                    }

                    SequentialAnimation {
                        id: swap
                        NumberAnimation { target: preview; property: "k"; to: 0; duration: 150; easing.type: Easing.InCubic }
                        ScriptAction { script: preview.shownP = preview.p }
                        NumberAnimation { target: preview; property: "k"; to: 1; duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.glide }
                    }

                    Item {
                        id: mini

                        readonly property int s: 26
                        readonly property var cells: preview.shownP ? preview.shownP.cells : []
                        readonly property int w: mini.cells.reduce((m, c) => Math.max(m, c[0] + 1), 0)
                        readonly property int h: mini.cells.reduce((m, c) => Math.max(m, c[1] + 1), 0)

                        x: (preview.width - mini.w * mini.s) / 2 - 30
                        y: (preview.height - mini.h * mini.s) / 2 + (1 - preview.k) * 10
                        opacity: preview.k
                        scale: 0.85 + 0.15 * preview.k

                        Repeater {
                            model: mini.cells

                            Rectangle {
                                x: modelData[0] * mini.s
                                y: modelData[1] * mini.s
                                width: mini.s - 3
                                height: mini.s - 3
                                radius: 5
                                color: preview.shownP ? root.tints[preview.shownP.color - 1] : "transparent"
                                gradient: Gradient {
                                    GradientStop { position: 0; color: Qt.lighter(preview.shownP ? root.tints[preview.shownP.color - 1] : "#000", 1.18) }
                                    GradientStop { position: 1; color: Qt.darker(preview.shownP ? root.tints[preview.shownP.color - 1] : "#000", 1.12) }
                                }
                            }
                        }
                    }
                }

                Item { width: 1; height: 10 }

                Row {
                    spacing: 6
                    Repeater {
                        model: 8
                        Rectangle {
                            width: 12
                            height: 4
                            radius: 2
                            color: index < Math.min(8, root.level) ? Colors.accent : Colors.alpha(Colors.outline, 0.3)
                            Behavior on color { ColorAnimation { duration: Motion.slow } }
                        }
                    }
                }
            }

            Text {
                id: hint
                anchors.horizontalCenter: parent.horizontalCenter
                y: board.y + board.height + 14
                width: card.width - card.pad * 2
                horizontalAlignment: Text.AlignHCenter
                text: I18n.t("sand.hint")
                color: Colors.fgDim
                opacity: 0.7
                wrapMode: Text.WordWrap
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
                    event.accepted = true;
                    return;
                }
                if (root.phase === "ready" && k !== Qt.Key_P) {
                    root.phase = "play";
                }
                if (k === Qt.Key_Left || k === Qt.Key_A || k === Qt.Key_H) {
                    root.shift(-1);
                } else if (k === Qt.Key_Right || k === Qt.Key_D || k === Qt.Key_L) {
                    root.shift(1);
                } else if (k === Qt.Key_Up || k === Qt.Key_W || k === Qt.Key_K) {
                    if (!event.isAutoRepeat)
                        root.rotate();
                } else if (k === Qt.Key_Down || k === Qt.Key_S || k === Qt.Key_J) {
                    root.soft = true;
                } else if (k === Qt.Key_Space) {
                    if (!event.isAutoRepeat)
                        root.drop();
                } else if (k === Qt.Key_P) {
                    if (root.phase === "play")
                        root.phase = "pause";
                    else if (root.phase === "pause")
                        root.phase = "play";
                } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                    if (root.phase === "over")
                        root.restart();
                } else {
                    return;
                }
                event.accepted = true;
            }

            Keys.onReleased: (event) => {
                if (event.isAutoRepeat)
                    return;
                const k = event.key;
                if (k === Qt.Key_Down || k === Qt.Key_S || k === Qt.Key_J)
                    root.soft = false;
            }
        }
    }
}
