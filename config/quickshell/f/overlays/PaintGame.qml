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

    readonly property int fw: 64
    readonly property int fh: 40
    property real roundSecs: 60
    readonly property real brushR: 1.7
    readonly property real baseSpeed: 9.5

    property string phase: "ready"
    property real clock: 0
    property real left: root.roundSecs
    property real fracP: 0
    property real fracA: 0
    property real showP: 0
    property real showA: 0
    property real flood: 0
    property int floodOwner: 0
    property real dead: 0
    property int result: 0

    property var own: new Uint8Array(0)
    property var amP: new Float32Array(0)
    property var amA: new Float32Array(0)
    property var wet: new Float32Array(0)
    property var pendOwner: new Uint8Array(0)
    property var pending: []
    property real encloseT: 0

    property var me: ({ x: 10, y: 20, vx: 0, vy: 0 })
    property var bot: ({ x: 54, y: 20, vx: 0, vy: 0 })
    property int keyU: 0
    property int keyD: 0
    property int keyL: 0
    property int keyR: 0
    property real born: 0

    property real pulse: 0
    property real beatPer: 0

    function beat(i) {
        if (root.phase !== "play")
            return;
        root.pulse = 1;
        if (i % 4 === 0) {
            root.splash(root.me.x, root.me.y, 1, 2.8);
            root.splash(root.bot.x, root.bot.y, 2, 2.8);
        }
    }

    property var bomb: null
    property real bombT: 6
    property var splashes: [{ x: 0, y: 0, t: 1, o: 0 }, { x: 0, y: 0, t: 1, o: 0 }]
    property int splashNext: 0

    property var plan: []
    property real thinkT: 0
    property real planAge: 0
    property var mePlan: []
    property real meThinkT: 0
    property real mePlanAge: 0

    readonly property color colP: Colors.accent
    readonly property color colA: Qt.hsla((Colors.accent.hslHue + 0.5) % 1, Math.max(0.55, Colors.accent.hslSaturation), 0.64, 1)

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
        root.keyU = 0;
        root.keyD = 0;
        root.keyL = 0;
        root.keyR = 0;
        Sfx.panelOut();
    }

    function reset() {
        const n = root.fw * root.fh;
        root.own = new Uint8Array(n);
        root.amP = new Float32Array(n);
        root.amA = new Float32Array(n);
        root.wet = new Float32Array(n);
        root.pendOwner = new Uint8Array(n);
        root.pending = [];
        root.me = { x: 9, y: root.fh / 2, vx: 0, vy: 0 };
        root.bot = { x: root.fw - 9, y: root.fh / 2, vx: 0, vy: 0 };
        root.left = root.roundSecs;
        root.bomb = null;
        root.bombT = 5;
        root.plan = [];
        root.mePlan = [];
        root.flood = 0;
        root.floodOwner = 0;
        root.dead = 0;
        root.result = 0;
        root.fracP = 0;
        root.fracA = 0;
        root.splash(root.me.x, root.me.y, 1, 3.2);
        root.splash(root.bot.x, root.bot.y, 2, 3.2);
        root.phase = root.autopilot ? "play" : "ready";
    }

    function idx(x, y) {
        return y * root.fw + x;
    }

    function ownerAt(x, y) {
        const cx = Math.floor(x), cy = Math.floor(y);
        if (cx < 0 || cy < 0 || cx >= root.fw || cy >= root.fh)
            return 0;
        return root.own[root.idx(cx, cy)];
    }

    function paint(o, x, y, r) {
        const x0 = Math.max(0, Math.floor(x - r)), x1 = Math.min(root.fw - 1, Math.floor(x + r));
        const y0 = Math.max(0, Math.floor(y - r)), y1 = Math.min(root.fh - 1, Math.floor(y + r));
        for (let cy = y0; cy <= y1; cy++)
            for (let cx = x0; cx <= x1; cx++) {
                const dx = cx + 0.5 - x, dy = cy + 0.5 - y;
                if (dx * dx + dy * dy <= r * r) {
                    const i = cy * root.fw + cx;
                    root.own[i] = o;
                    root.wet[i] = 1;
                }
            }
    }

    function splash(x, y, o, r) {
        const x0 = Math.max(0, Math.floor(x - r)), x1 = Math.min(root.fw - 1, Math.floor(x + r));
        const y0 = Math.max(0, Math.floor(y - r)), y1 = Math.min(root.fh - 1, Math.floor(y + r));
        const list = root.pending;
        for (let cy = y0; cy <= y1; cy++)
            for (let cx = x0; cx <= x1; cx++) {
                const dx = cx + 0.5 - x, dy = cy + 0.5 - y;
                const wob = r * (0.85 + 0.25 * Math.sin(Math.atan2(dy, dx) * 5 + x));
                const d = Math.sqrt(dx * dx + dy * dy);
                if (d <= wob)
                    list.push({ i: cy * root.fw + cx, o: o, at: root.clock + d * 0.035 });
            }
        const s = root.splashes.slice();
        s[root.splashNext] = { x: x, y: y, t: 0, o: o };
        root.splashNext = (root.splashNext + 1) % 2;
        root.splashes = s;
    }

    function enclose(o) {
        const W = root.fw, H = root.fh, O = root.own;
        const n = W * H;
        const out = new Uint8Array(n);
        const q = new Int32Array(n);
        let qh = 0, qt = 0;
        const seed = (i) => {
            if (!out[i] && O[i] !== o) {
                out[i] = 1;
                q[qt++] = i;
            }
        };
        for (let x = 0; x < W; x++) {
            seed(x);
            seed((H - 1) * W + x);
        }
        for (let y = 0; y < H; y++) {
            seed(y * W);
            seed(y * W + W - 1);
        }
        while (qh < qt) {
            const i = q[qh++];
            const x = i % W, y = (i - x) / W;
            if (x > 0) seed(i - 1);
            if (x < W - 1) seed(i + 1);
            if (y > 0) seed(i - W);
            if (y < H - 1) seed(i + W);
        }
        const foe = o === 1 ? root.bot : root.me;
        const foeI = root.idx(Math.floor(foe.x), Math.floor(foe.y));
        const seen = new Uint8Array(n);
        let gained = 0;
        for (let s = 0; s < n; s++) {
            if (out[s] || seen[s] || O[s] === o || root.pendOwner[s] === o)
                continue;
            const comp = [];
            let h = 0;
            seen[s] = 1;
            comp.push(s);
            let foeIn = false;
            while (h < comp.length) {
                const i = comp[h++];
                if (i === foeI)
                    foeIn = true;
                const x = i % W, y = (i - x) / W;
                const nb = [x > 0 ? i - 1 : -1, x < W - 1 ? i + 1 : -1, y > 0 ? i - W : -1, y < H - 1 ? i + W : -1];
                for (const j of nb)
                    if (j >= 0 && !seen[j] && !out[j] && O[j] !== o) {
                        seen[j] = 1;
                        comp.push(j);
                    }
            }
            if (foeIn || comp.length > n * 0.22)
                continue;
            const dist = new Map();
            const fq = [];
            for (const i of comp) {
                const x = i % W, y = (i - x) / W;
                if ((x > 0 && O[i - 1] === o) || (x < W - 1 && O[i + 1] === o)
                        || (y > 0 && O[i - W] === o) || (y < H - 1 && O[i + W] === o)) {
                    dist.set(i, 0);
                    fq.push(i);
                }
            }
            const inComp = new Set(comp);
            for (let k = 0; k < fq.length; k++) {
                const i = fq[k];
                const x = i % W, y = (i - x) / W;
                const d = dist.get(i);
                for (const j of [x > 0 ? i - 1 : -1, x < W - 1 ? i + 1 : -1, y > 0 ? i - W : -1, y < H - 1 ? i + W : -1])
                    if (j >= 0 && inComp.has(j) && !dist.has(j)) {
                        dist.set(j, d + 1);
                        fq.push(j);
                    }
            }
            for (const i of comp) {
                root.pendOwner[i] = o;
                root.pending.push({ i: i, o: o, at: root.clock + (dist.get(i) || 0) * 0.045 });
            }
            gained += comp.length;
        }
        if (gained > 0)
            Sfx.fill();
        return gained;
    }

    function speedAt(o, x, y) {
        const c = root.ownerAt(x, y);
        return root.baseSpeed * (c === o ? 1.22 : c === 0 ? 1.0 : 0.72);
    }

    function pathValue(o, pts) {
        const W = root.fw, H = root.fh, O = root.own;
        const seen = {};
        let gain = 0, time = 0;
        for (let k = 0; k + 1 < pts.length; k++) {
            const a = pts[k], b = pts[k + 1];
            const len = Math.hypot(b.x - a.x, b.y - a.y);
            const steps = Math.max(1, Math.ceil(len / 0.6));
            for (let s = 1; s <= steps; s++) {
                const x = a.x + (b.x - a.x) * s / steps;
                const y = a.y + (b.y - a.y) * s / steps;
                time += len / steps / root.speedAt(o, x, y);
                for (let dy = -1; dy <= 1; dy++)
                    for (let dx = -1; dx <= 1; dx++) {
                        const cx = Math.floor(x) + dx, cy = Math.floor(y) + dy;
                        if (cx < 0 || cy < 0 || cx >= W || cy >= H)
                            continue;
                        const i = cy * W + cx;
                        if (seen[i])
                            continue;
                        seen[i] = 1;
                        const c = O[i];
                        if (c === 0)
                            gain += 1;
                        else if (c !== o)
                            gain += 1.9;
                    }
            }
        }
        return { gain: gain, time: time };
    }

    function inPoly(x, y, poly) {
        let inside = false;
        for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
            const a = poly[i], b = poly[j];
            if ((a.y > y) !== (b.y > y) && x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x)
                inside = !inside;
        }
        return inside;
    }

    function loopArea(o, poly) {
        let x0 = 1e9, x1 = -1e9, y0 = 1e9, y1 = -1e9;
        for (const p of poly) {
            x0 = Math.min(x0, p.x); x1 = Math.max(x1, p.x);
            y0 = Math.min(y0, p.y); y1 = Math.max(y1, p.y);
        }
        const foe = o === 1 ? root.bot : root.me;
        if (root.inPoly(foe.x, foe.y, poly))
            return 0;
        let v = 0;
        for (let y = Math.max(0, Math.floor(y0)); y <= Math.min(root.fh - 1, Math.floor(y1)); y++)
            for (let x = Math.max(0, Math.floor(x0)); x <= Math.min(root.fw - 1, Math.floor(x1)); x++)
                if (root.inPoly(x + 0.5, y + 0.5, poly)) {
                    const c = root.own[y * root.fw + x];
                    v += c === 0 ? 1 : c !== o ? 1.9 : 0;
                }
        return v;
    }

    property var ownList: []

    function nearestOwn(o, x, y, avoidX, avoidY) {
        let best = null, bd = 1e9;
        for (const c of root.ownList) {
            const cx = c[0], cy = c[1];
            {
                const d = Math.hypot(cx + 0.5 - x, cy + 0.5 - y);
                const away = Math.hypot(cx + 0.5 - avoidX, cy + 0.5 - avoidY);
                if (away < 2.5)
                    continue;
                if (d < bd) {
                    bd = d;
                    best = { x: cx + 0.5, y: cy + 0.5 };
                }
            }
        }
        return best;
    }

    function clampPt(p) {
        const m = 1.2;
        return { x: Math.max(m, Math.min(root.fw - m, p.x)), y: Math.max(m, Math.min(root.fh - m, p.y)) };
    }

    function think(o) {
        const b = o === 1 ? root.me : root.bot;
        const foe = o === 1 ? root.bot : root.me;
        const pos = { x: b.x, y: b.y };
        const cands = [];
        const list = [];
        for (let cy = 0; cy < root.fh; cy++)
            for (let cx = 0; cx < root.fw; cx++)
                if (root.own[cy * root.fw + cx] === o && ((cx + cy) & 1) === 0)
                    list.push([cx, cy]);
        root.ownList = list;

        for (let k = 0; k < 26; k++) {
            const t = root.clampPt({ x: Math.random() * root.fw, y: Math.random() * root.fh });
            cands.push({ pts: [pos, t], bonus: 0, loop: false });
        }
        cands.push({ pts: [pos, root.clampPt({ x: foe.x + (Math.random() - 0.5) * 6, y: foe.y + (Math.random() - 0.5) * 6 })], bonus: 0, loop: false });

        if (root.bomb) {
            const bd = Math.hypot(root.bomb.x - pos.x, root.bomb.y - pos.y);
            const fd = Math.hypot(root.bomb.x - foe.x, root.bomb.y - foe.y);
            const race = bd < fd * 1.15 ? 1 : 0.35;
            cands.push({ pts: [pos, { x: root.bomb.x, y: root.bomb.y }], bonus: 70 * race, loop: false });
        }

        const home = root.ownerAt(pos.x, pos.y) === o
                     || root.nearestOwn(o, pos.x, pos.y, -99, -99) !== null;
        if (home) {
            for (let a = 0; a < 8; a++) {
                const ang = a / 8 * Math.PI * 2 + Math.random() * 0.3;
                const dx = Math.cos(ang), dy = Math.sin(ang);
                for (const d of [5, 8, 12]) {
                    for (const s of [-1, 1]) {
                        const side = d * (0.6 + Math.random() * 0.5);
                        const A = root.clampPt({ x: pos.x + dx * d, y: pos.y + dy * d });
                        const B = root.clampPt({ x: A.x - dy * side * s, y: A.y + dx * side * s });
                        const R = root.nearestOwn(o, B.x, B.y, A.x, A.y);
                        if (!R)
                            continue;
                        const poly = [pos, A, B, R];
                        const area = Math.min(root.loopArea(o, poly), root.fw * root.fh * 0.2);
                        cands.push({ pts: [pos, A, B, R], bonus: area * 0.85, loop: true });
                    }
                }
            }
        }

        let best = null, bestS = -1;
        for (const c of cands) {
            const v = root.pathValue(o, c.pts);
            const mid = c.pts[Math.floor(c.pts.length / 2)];
            const risk = Math.max(0, 1 - Math.hypot(mid.x - foe.x, mid.y - foe.y) / 10) * 0.15;
            const sc = (v.gain + c.bonus) * (1 - risk) / (v.time + 0.35);
            if (sc > bestS) {
                bestS = sc;
                best = c;
            }
        }
        const cur = o === 1 ? root.mePlan : root.plan;
        if (cur.length) {
            const v = root.pathValue(o, [pos].concat(cur));
            const curS = v.gain / (v.time + 0.35) * 1.25;
            if (curS >= bestS)
                return;
        }
        const next = best ? best.pts.slice(1) : [];
        if (o === 1) {
            root.mePlan = next;
            root.mePlanAge = 0;
        } else {
            root.plan = next;
            root.planAge = 0;
        }
    }

    function steer(o, dt) {
        const b = o === 1 ? root.me : root.bot;
        const plan = o === 1 ? root.mePlan : root.plan;
        if (o === 1) {
            root.meThinkT -= dt;
            root.mePlanAge += dt;
            if (!plan.length || root.meThinkT <= 0) {
                root.meThinkT = 0.45;
                root.think(1);
            }
        } else {
            root.thinkT -= dt;
            root.planAge += dt;
            if (!plan.length || root.thinkT <= 0) {
                root.thinkT = 0.35;
                root.think(2);
            }
        }
        const pl = o === 1 ? root.mePlan : root.plan;
        if (!pl.length)
            return { x: 0, y: 0 };
        const t = pl[0];
        const dx = t.x - b.x, dy = t.y - b.y;
        const d = Math.hypot(dx, dy);
        if (d < 0.7) {
            pl.shift();
            return root.steerNoThink(o);
        }
        return { x: dx / d, y: dy / d };
    }

    function steerNoThink(o) {
        const b = o === 1 ? root.me : root.bot;
        const pl = o === 1 ? root.mePlan : root.plan;
        if (!pl.length)
            return { x: 0, y: 0 };
        const dx = pl[0].x - b.x, dy = pl[0].y - b.y;
        const d = Math.hypot(dx, dy) || 1;
        return { x: dx / d, y: dy / d };
    }

    function move(o, dir, dt) {
        const b = o === 1 ? root.me : root.bot;
        const sp = root.speedAt(o, b.x, b.y);
        const tx = dir.x * sp, ty = dir.y * sp;
        const acc = Math.min(1, dt * 9);
        b.vx += (tx - b.vx) * acc;
        b.vy += (ty - b.vy) * acc;
        b.x = Math.max(0.6, Math.min(root.fw - 0.6, b.x + b.vx * dt));
        b.y = Math.max(0.6, Math.min(root.fh - 0.6, b.y + b.vy * dt));
        root.paint(o, b.x, b.y, root.brushR);
        if (root.bomb && Math.hypot(root.bomb.x - b.x, root.bomb.y - b.y) < 1.6) {
            root.splash(root.bomb.x, root.bomb.y, o, 5.5);
            root.bomb = null;
            root.bombT = 6 + Math.random() * 4;
            Sfx.isleOk();
            if (o === 1) root.plan = []; else root.mePlan = [];
        }
    }

    function finish() {
        root.phase = "over";
        root.result = root.fracP > root.fracA + 0.002 ? 1 : root.fracA > root.fracP + 0.002 ? 2 : 0;
        root.floodOwner = root.result;
        floodAnim.restart();
        deadAnim.restart();
        if (root.result === 1) {
            store.wins++;
            Sfx.isleOk();
        } else if (root.result === 2) {
            store.losses++;
            Sfx.toggleOff();
        }
        file.writeAdapter();
        if (root.autopilot)
            againLater.restart();
    }

    Timer {
        id: againLater
        interval: 3500
        onTriggered: if (root.shown && root.autopilot) root.reset()
    }

    function frame(dt) {
        dt = Math.min(dt, 1 / 30);
        root.clock += dt;
        const n = root.fw * root.fh;
        if (root.own.length !== n)
            return;

        if (root.phase === "play") {
            root.left = Math.max(0, root.left - dt);

            let dir;
            if (root.autopilot) {
                dir = root.steer(1, dt);
            } else {
                const ix = root.keyR - root.keyL, iy = root.keyD - root.keyU;
                const l = Math.hypot(ix, iy) || 1;
                dir = { x: ix / l, y: iy / l };
            }
            root.move(1, dir, dt);
            root.move(2, root.steer(2, dt), dt);

            root.bombT -= dt;
            if (!root.bomb && root.bombT <= 0) {
                for (let k = 0; k < 20; k++) {
                    const x = 3 + Math.random() * (root.fw - 6), y = 3 + Math.random() * (root.fh - 6);
                    if (Math.hypot(x - root.me.x, y - root.me.y) > 8 && Math.hypot(x - root.bot.x, y - root.bot.y) > 8) {
                        root.bomb = { x: x, y: y, born: root.clock };
                        break;
                    }
                }
                root.bombT = 1;
            }

            root.encloseT -= dt;
            if (root.encloseT <= 0) {
                root.encloseT = 0.22;
                root.enclose(1);
                root.enclose(2);
            }

            if (root.left <= 0)
                root.finish();
        } else {
            const damp = Math.exp(-dt * 6);
            root.me.vx *= damp; root.me.vy *= damp;
            root.bot.vx *= damp; root.bot.vy *= damp;
        }

        if (root.pending.length) {
            const keep = [];
            for (const p of root.pending) {
                if (p.at <= root.clock) {
                    root.own[p.i] = p.o;
                    root.wet[p.i] = 1;
                    if (root.pendOwner[p.i] === p.o)
                        root.pendOwner[p.i] = 0;
                } else {
                    keep.push(p);
                }
            }
            root.pending = keep;
        }

        const O = root.own, P = root.amP, A = root.amA, Wt = root.wet;
        const k = Math.min(1, dt * 7);
        const dry = Math.exp(-dt * 0.55);
        let cp = 0, ca = 0;
        for (let i = 0; i < n; i++) {
            const o = O[i];
            P[i] += ((o === 1 ? 1 : 0) - P[i]) * k;
            A[i] += ((o === 2 ? 1 : 0) - A[i]) * k;
            Wt[i] *= dry;
            if (o === 1) cp++;
            else if (o === 2) ca++;
        }
        root.fracP = cp / n;
        root.fracA = ca / n;
        root.showP += (root.fracP - root.showP) * Math.min(1, dt * 5);
        root.showA += (root.fracA - root.showA) * Math.min(1, dt * 5);

        root.pulse *= Math.exp(-dt * 7);
        const s = root.splashes;
        for (const q of s)
            if (q.t < 1)
                q.t = Math.min(1, q.t + dt * 1.4);

        if (root.buf.length !== n * 3)
            root.buf = new Uint8Array(n * 3);
        root.paintInto(root.buf);
        grid.push(root.buf);
        const c = board.cell;
        field.time = root.clock;
        field.brushP = Qt.vector4d(root.me.x * c, root.me.y * c, c * 1.45 * (1 + 0.22 * root.pulse), root.born);
        field.brushA = Qt.vector4d(root.bot.x * c, root.bot.y * c, c * 1.45 * (1 + 0.22 * root.pulse), root.born);
        field.velP = Qt.vector4d(root.me.vx * c, root.me.vy * c, 0, 0);
        field.velA = Qt.vector4d(root.bot.vx * c, root.bot.vy * c, 0, 0);
        field.bomb = root.bomb
            ? Qt.vector4d(root.bomb.x * c, root.bomb.y * c, (root.clock - root.bomb.born) * 0.8,
                          Math.min(1, (root.clock - root.bomb.born) * 2.5))
            : Qt.vector4d(0, 0, 0, 0);
        field.splash0 = Qt.vector4d(s[0].x * c, s[0].y * c, s[0].t, s[0].o);
        field.splash1 = Qt.vector4d(s[1].x * c, s[1].y * c, s[1].t, s[1].o);
        meEyes.sync(root.me, c);
        botEyes.sync(root.bot, c);
    }

    property var buf: new Uint8Array(0)

    function paintInto(d) {
        const n = root.fw * root.fh, P = root.amP, A = root.amA, Wt = root.wet;
        for (let i = 0, o = 0; i < n; i++, o += 3) {
            d[o] = Math.round(P[i] * 255);
            d[o + 1] = Math.round(A[i] * 255);
            d[o + 2] = Math.round(Wt[i] * 15) * 17;
        }
    }

    FileView {
        id: file
        path: Quickshell.statePath("paint.json")
        JsonAdapter {
            id: store
            property int wins: 0
            property int losses: 0
        }
    }

    NumberAnimation {
        id: floodAnim
        target: root
        property: "flood"
        from: 0.001
        to: 1
        duration: 1800
        easing.type: Easing.OutCubic
    }

    NumberAnimation {
        id: deadAnim
        target: root
        property: "dead"
        from: 0
        to: 1
        duration: 1400
        easing.type: Easing.InOutCubic
    }

    onShownChanged: {
        bornAnim.to = root.shown ? 1 : 0;
        bornAnim.restart();
    }

    NumberAnimation {
        id: bornAnim
        target: root
        property: "born"
        duration: 700
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Motion.glide
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-paint"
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

            readonly property real pad: 24

            anchors.centerIn: parent
            width: board.width + card.pad * 2
            height: hud.height + board.height + hint.height + card.pad * 2 + 30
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
                height: 58

                Row {
                    anchors.left: parent.left
                    anchors.top: parent.top
                    spacing: 8

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 10; height: 10; radius: 5
                        color: root.colP
                    }
                    Text {
                        text: Math.round(root.showP * 100) + "%"
                        color: Colors.fg
                        font.family: Fonts.display
                        font.pixelSize: 26
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: 3
                        text: I18n.t("paint.you")
                        color: Colors.fgDim
                        font.family: Fonts.display
                        font.pixelSize: 13
                    }
                }

                Text {
                    id: clockText
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: parent.top
                    readonly property int secs: Math.ceil(root.left)
                    readonly property bool hurry: secs <= 10 && root.phase === "play"
                    text: Math.floor(secs / 60) + ":" + String(secs % 60).padStart(2, "0")
                    color: clockText.hurry ? Colors.accentGlow : Colors.fg
                    opacity: clockText.hurry ? 0.75 + 0.25 * Math.cos((root.left % 1) * Math.PI * 2) : 1
                    font.family: Fonts.display
                    font.pixelSize: 26
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                    Behavior on color { ColorAnimation { duration: Motion.slow } }
                }

                Row {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    spacing: 8
                    layoutDirection: Qt.RightToLeft

                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 10; height: 10; radius: 5
                        color: root.colA
                    }
                    Text {
                        text: Math.round(root.showA * 100) + "%"
                        color: Colors.fg
                        font.family: Fonts.display
                        font.pixelSize: 26
                        font.weight: Font.Bold
                        font.features: { "tnum": 1 }
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: 3
                        text: I18n.t("paint.bot")
                        color: Colors.fgDim
                        font.family: Fonts.display
                        font.pixelSize: 13
                    }
                }

                Item {
                    id: bar
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 6
                    height: 6

                    Rectangle {
                        anchors.fill: parent
                        radius: 3
                        color: Colors.alpha(Colors.outline, 0.16)
                    }
                    Rectangle {
                        height: parent.height
                        radius: 3
                        width: Math.max(parent.height, parent.width * root.showP)
                        color: root.colP
                        opacity: root.showP > 0.001 ? 1 : 0
                    }
                    Rectangle {
                        anchors.right: parent.right
                        height: parent.height
                        radius: 3
                        width: Math.max(parent.height, parent.width * root.showA)
                        color: root.colA
                        opacity: root.showA > 0.001 ? 1 : 0
                    }
                    Rectangle {
                        x: parent.width * (1 - root.left / root.roundSecs) - 1
                        y: -3
                        width: 2
                        height: parent.height + 6
                        radius: 1
                        color: Colors.fg
                        opacity: 0.35
                    }
                }
            }

            Item {
                id: board

                readonly property real cell: Math.floor(Math.min(win.width * 0.78 / root.fw,
                                                                 win.height * 0.64 / root.fh))

                x: card.pad
                y: hud.y + hud.height + 12
                width: root.fw * board.cell
                height: root.fh * board.cell

                DataGrid {
                    id: grid
                    cols: root.fw
                    rows: root.fh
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
                    property vector2d grid: Qt.vector2d(root.fw, root.fh)
                    property vector2d size: Qt.vector2d(width, height)
                    property real time: 0
                    property real dead: root.dead
                    property vector4d brushP
                    property vector4d brushA
                    property vector4d velP
                    property vector4d velA
                    property vector4d bomb
                    property vector4d splash0: Qt.vector4d(0, 0, 1, 0)
                    property vector4d splash1: Qt.vector4d(0, 0, 1, 0)
                    property vector4d flood: Qt.vector4d(root.flood, root.floodOwner, 0, 0)
                    property color colP: root.colP
                    property color colA: root.colA
                    property color back: Qt.darker(Colors.bg, 1.3)

                    fragmentShader: Qt.resolvedUrl("../design/shaders/paintfield.frag.qsb")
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

                DropEyes { id: meEyes }
                DropEyes { id: botEyes }

                Rectangle {
                    anchors.centerIn: parent
                    width: msg.width + 56
                    height: msg.height + 36
                    radius: 22
                    color: Qt.rgba(Colors.bg.r, Colors.bg.g, Colors.bg.b, 0.78)
                    border.width: 1
                    border.color: Colors.alpha(Colors.outline, 0.2)
                    opacity: msg.opacity
                    visible: msg.visible
                    scale: 0.96 + 0.04 * msg.opacity
                }

                Column {
                    id: msg
                    anchors.centerIn: parent
                    spacing: 8
                    opacity: root.phase === "play" ? 0 : 1
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: Motion.slow; easing.type: Easing.OutCubic } }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.phase === "over"
                              ? (root.result === 1 ? I18n.t("paint.win")
                                 : root.result === 2 ? I18n.t("paint.lose") : I18n.t("paint.draw"))
                              : root.phase === "pause" ? I18n.t("paint.paused") : I18n.t("paint.title")
                        color: root.phase === "over" && root.result === 1 ? Colors.accentGlow : Colors.fg
                        font.family: Fonts.display
                        font.pixelSize: 36
                        font.weight: Font.Bold
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.5)
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.phase === "over"
                              ? Math.round(root.fracP * 100) + "% : " + Math.round(root.fracA * 100) + "%   ·   " + I18n.t("paint.again")
                              : I18n.t("paint.start")
                        color: Colors.fg
                        opacity: 0.85
                        font.family: Fonts.display
                        font.pixelSize: 16
                        style: Text.Raised
                        styleColor: Qt.rgba(0, 0, 0, 0.5)
                    }
                }
            }

            Text {
                id: hint
                anchors.horizontalCenter: parent.horizontalCenter
                y: board.y + board.height + 14
                text: I18n.t("paint.hint")
                color: Colors.fgDim
                opacity: 0.7
                font.family: Fonts.display
                font.pixelSize: 13
            }
        }

        Item {
            anchors.fill: parent
            focus: true

            function setKey(k, v) {
                if (k === Qt.Key_Left || k === Qt.Key_A || k === Qt.Key_H) root.keyL = v;
                else if (k === Qt.Key_Right || k === Qt.Key_D || k === Qt.Key_L) root.keyR = v;
                else if (k === Qt.Key_Up || k === Qt.Key_W || k === Qt.Key_K) root.keyU = v;
                else if (k === Qt.Key_Down || k === Qt.Key_S || k === Qt.Key_J) root.keyD = v;
                else return false;
                return true;
            }

            Keys.onPressed: (event) => {
                const k = event.key;
                if (k === Qt.Key_Escape) {
                    root.close();
                } else if (setKey(k, 1)) {
                    if (root.phase === "ready")
                        root.phase = "play";
                } else if (k === Qt.Key_Space || k === Qt.Key_P) {
                    if (event.isAutoRepeat) { event.accepted = true; return; }
                    if (root.phase === "play") root.phase = "pause";
                    else if (root.phase === "pause" || root.phase === "ready") root.phase = "play";
                    else if (root.phase === "over") root.reset();
                } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                    if (root.phase === "over") root.reset();
                    else if (root.phase === "ready") root.phase = "play";
                } else {
                    return;
                }
                event.accepted = true;
            }

            Keys.onReleased: (event) => {
                if (!event.isAutoRepeat && setKey(event.key, 0))
                    event.accepted = true;
            }
        }
    }

    component DropEyes: Item {
        id: de

        property real lx: 0
        property real ly: 0
        property real blinkT: -1
        property real nextBlink: 1.5 + Math.random() * 3

        width: 1
        height: 1
        opacity: root.born

        function sync(b, c) {
            de.x = b.x * c;
            de.y = b.y * c;
            const sp = Math.hypot(b.vx, b.vy);
            const tx = sp > 0.3 ? b.vx / sp : 0, ty = sp > 0.3 ? b.vy / sp : 0;
            de.lx += (tx - de.lx) * 0.15;
            de.ly += (ty - de.ly) * 0.15;
            de.nextBlink -= 1 / 60;
            if (de.nextBlink <= 0 && de.blinkT < 0) {
                de.blinkT = 0;
                de.nextBlink = 2 + Math.random() * 4;
            }
            if (de.blinkT >= 0) {
                de.blinkT += 1 / 60 / 0.2;
                if (de.blinkT >= 1)
                    de.blinkT = -1;
            }
        }

        readonly property real lid: de.blinkT >= 0 ? Math.abs(1 - 2 * de.blinkT) : 1

        Repeater {
            model: 2
            Rectangle {
                readonly property real s: board.cell * 0.56
                x: (index === 0 ? -1 : 1) * board.cell * 0.40 + de.lx * board.cell * 0.32 - s / 2
                y: -board.cell * 0.12 + de.ly * board.cell * 0.28 - s * de.lid / 2
                width: s
                height: Math.max(1.5, s * de.lid)
                radius: Math.min(width, height) / 2
                color: "#ffffff"
                antialiasing: true

                Rectangle {
                    readonly property real ps: parent.s * 0.5
                    x: parent.width / 2 - ps / 2 + de.lx * parent.s * 0.18
                    y: parent.height / 2 - ps * de.lid / 2 + de.ly * parent.s * 0.18
                    width: ps
                    height: Math.max(1, ps * de.lid)
                    radius: Math.min(width, height) / 2
                    color: "#15110e"
                }
            }
        }
    }
}
