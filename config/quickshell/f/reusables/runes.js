.pragma library

const N = 32;

function pathLen(pts) {
    let d = 0;
    for (let i = 1; i < pts.length; i++)
        if (pts[i].id === pts[i - 1].id)
            d += Math.hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y);
    return d;
}

function flatten(strokes) {
    const out = [];
    for (let s = 0; s < strokes.length; s++)
        for (const p of strokes[s])
            out.push({ x: p.x, y: p.y, id: s });
    return out;
}

function resample(pts, n) {
    const I = pathLen(pts) / (n - 1);
    if (!(I > 0))
        return null;
    let D = 0;
    const src = pts.slice();
    const out = [src[0]];
    for (let i = 1; i < src.length; i++) {
        if (src[i].id !== src[i - 1].id)
            continue;
        const d = Math.hypot(src[i].x - src[i - 1].x, src[i].y - src[i - 1].y);
        if (D + d >= I && d > 0) {
            const t = (I - D) / d;
            const q = {
                x: src[i - 1].x + t * (src[i].x - src[i - 1].x),
                y: src[i - 1].y + t * (src[i].y - src[i - 1].y),
                id: src[i].id
            };
            out.push(q);
            src.splice(i, 0, q);
            D = 0;
        } else {
            D += d;
        }
    }
    while (out.length < n)
        out.push(src[src.length - 1]);
    return out.slice(0, n);
}

function normalize(pts) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const p of pts) {
        x0 = Math.min(x0, p.x); y0 = Math.min(y0, p.y);
        x1 = Math.max(x1, p.x); y1 = Math.max(y1, p.y);
    }
    const s = Math.max(x1 - x0, y1 - y0) || 1;
    let cx = 0, cy = 0;
    const q = pts.map(p => ({ x: (p.x - x0) / s, y: (p.y - y0) / s, id: p.id }));
    for (const p of q) { cx += p.x; cy += p.y; }
    cx /= q.length; cy /= q.length;
    return q.map(p => ({ x: p.x - cx, y: p.y - cy, id: p.id }));
}

function cloud(strokes) {
    const r = resample(flatten(strokes), N);
    return r ? normalize(r) : null;
}

function cloudDist(a, b, start) {
    const used = new Array(a.length).fill(false);
    let sum = 0, i = start;
    do {
        let best = Infinity, idx = -1;
        for (let j = 0; j < b.length; j++) {
            if (used[j]) continue;
            const d = Math.hypot(a[i].x - b[j].x, a[i].y - b[j].y);
            if (d < best) { best = d; idx = j; }
        }
        used[idx] = true;
        const w = 1 - ((i - start + a.length) % a.length) / a.length;
        sum += w * best;
        i = (i + 1) % a.length;
    } while (i !== start);
    return sum;
}

function match(a, b) {
    const step = Math.floor(Math.pow(a.length, 0.5));
    let min = Infinity;
    for (let i = 0; i < a.length; i += step)
        min = Math.min(min, cloudDist(a, b, i), cloudDist(b, a, i));
    return min;
}

function poly(list) {
    const out = [];
    for (let i = 0; i < list.length - 1; i++) {
        const a = list[i], b = list[i + 1];
        for (let t = 0; t < 8; t++)
            out.push({ x: a[0] + (b[0] - a[0]) * t / 8, y: a[1] + (b[1] - a[1]) * t / 8 });
    }
    const l = list[list.length - 1];
    out.push({ x: l[0], y: l[1] });
    return out;
}

function ring(rx, ry, from, turn) {
    const out = [];
    for (let i = 0; i <= 48; i++) {
        const a = from + turn * Math.PI * 2 * i / 48;
        out.push({ x: rx * Math.cos(a), y: ry * Math.sin(a) });
    }
    return out;
}

function curve(f, n) {
    const out = [];
    for (let i = 0; i <= n; i++) {
        const q = f(i / n);
        out.push({ x: q[0], y: q[1] });
    }
    return out;
}

function heart(u) {
    const t = Math.PI * 2 * u - Math.PI;
    const s = Math.sin(t);
    return [16 * s * s * s / 17, -(13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t)) / 17];
}

function sCurve(wide) {
    return u => {
        const D = Math.PI / 180;
        if (u < 0.5) {
            const a = (-20 - 250 * u * 2) * D;
            return [0.5 + 0.25 * wide * Math.cos(a), 0.25 + 0.25 * Math.sin(a)];
        }
        const a = (-90 + 250 * (u - 0.5) * 2) * D;
        return [0.5 + 0.25 * wide * Math.cos(a), 0.75 + 0.25 * Math.sin(a)];
    };
}

var SHAPES = [
    { rune: "circle", strokes: [ring(1, 1, 0, 1)] },
    { rune: "circle", strokes: [ring(1, 0.7, 0, 1)] },
    { rune: "circle", strokes: [ring(0.7, 1, 0, 1)] },
    { rune: "circle", strokes: [ring(1, 0.9, -1.5, 1.12)] },
    { rune: "bolt", strokes: [poly([[0.65, 0], [0.15, 0.55], [0.75, 0.45], [0.25, 1]])] },
    { rune: "bolt", strokes: [poly([[0.55, 0], [0.1, 0.5], [0.6, 0.5], [0.15, 1]])] },
    { rune: "bolt", strokes: [poly([[0, 0], [1, 0], [0, 1], [1, 1]])] },
    { rune: "cross", strokes: [poly([[0, 0], [1, 1]]), poly([[1, 0], [0, 1]])] },
    { rune: "cross", strokes: [poly([[0, 0], [1, 1], [1, 0], [0, 1]])] },
    { rune: "cross", strokes: [poly([[0, 0], [1, 1], [0, 1], [1, 0]])] },
    { rune: "check", strokes: [poly([[0, 0.55], [0.35, 1], [1, 0]])] },
    { rune: "check", strokes: [poly([[0, 0.6], [0.3, 1], [1, 0.1]])] },
    { rune: "check", strokes: [poly([[0, 0.4], [0.4, 1], [0.9, 0]])] },
    { rune: "triangle", strokes: [poly([[0.5, 0], [1, 0.9], [0, 0.9], [0.5, 0]])] },
    { rune: "triangle", strokes: [poly([[0, 0.9], [0.5, 0], [1, 0.9], [0, 0.9]])] },
    { rune: "square", strokes: [poly([[0, 0], [1, 0], [1, 1], [0, 1], [0, 0]])] },
    { rune: "square", strokes: [poly([[0, 0], [0, 1], [1, 1], [1, 0], [0, 0]])] },
    { rune: "heart", strokes: [curve(heart, 60)] },
    { rune: "w", strokes: [poly([[0, 0], [0.25, 1], [0.5, 0.35], [0.75, 1], [1, 0]])] },
    { rune: "w", strokes: [poly([[0, 0], [0.2, 1], [0.5, 0.2], [0.8, 1], [1, 0]])] },
    { rune: "m", strokes: [poly([[0, 1], [0.25, 0], [0.5, 0.65], [0.75, 0], [1, 1]])] },
    { rune: "m", strokes: [poly([[0, 1], [0.2, 0], [0.5, 0.8], [0.8, 0], [1, 1]])] },
    { rune: "s", strokes: [curve(sCurve(1), 60)] },
    { rune: "s", strokes: [curve(sCurve(0.7), 60)] },
    { rune: "s", strokes: [curve(sCurve(1.4), 60)] }
];

var base = null;

function shape(rune) {
    for (const s of SHAPES)
        if (s.rune === rune)
            return s.strokes;
    if (rune === "right") return [poly([[0, 0.5], [1, 0.5]]), poly([[0.72, 0.28], [1, 0.5], [0.72, 0.72]])];
    if (rune === "left") return [poly([[1, 0.5], [0, 0.5]])];
    if (rune === "up") return [poly([[0.5, 1], [0.5, 0]]), poly([[0.28, 0.28], [0.5, 0], [0.72, 0.28]])];
    if (rune === "down") return [poly([[0.5, 0], [0.5, 1]]), poly([[0.28, 0.72], [0.5, 1], [0.72, 0.72]])];
    return [];
}

function templates(learned) {
    if (!base) {
        base = [];
        for (const sh of SHAPES)
            for (const v of [[0, 1], [-0.22, 1], [0.22, 1], [0, 0.62], [0, 1.6]])
                base.push({ rune: sh.rune, pts: cloud(sh.strokes.map(st => st.map(p => ({ x: (p.x + v[0] * p.y) * v[1], y: p.y })))) });
    }
    const extra = [];
    for (const k in (learned || {}))
        for (const pts of learned[k])
            extra.push({ rune: k, pts: pts });
    return base.concat(extra);
}

function line(strokes) {
    if (strokes.length !== 1)
        return null;
    const s = strokes[0];
    const a = s[0], b = s[s.length - 1];
    const span = Math.hypot(b.x - a.x, b.y - a.y);
    const len = pathLen(flatten(strokes));
    if (span < 120 || len > span * 1.18)
        return null;
    const dx = b.x - a.x, dy = b.y - a.y;
    if (Math.abs(dx) > Math.abs(dy) * 2.2)
        return dx > 0 ? "right" : "left";
    if (Math.abs(dy) > Math.abs(dx) * 2.2)
        return dy > 0 ? "down" : "up";
    return null;
}

function shapeInfo(strokes) {
    const b = bounds(strokes);
    const size = Math.max(b.w, b.h) || 1;
    const s = strokes[0];
    const closed = strokes.length === 1
        && Math.hypot(s[0].x - s[s.length - 1].x, s[0].y - s[s.length - 1].y) < size * 0.36;
    const r = resample(flatten([s]), 40);
    let corners = 0;
    if (r) {
        const K = 3;
        const ang = [];
        for (let i = 0; i < r.length; i++) {
            const a = r[Math.max(0, i - K)], o = r[i], c = r[Math.min(r.length - 1, i + K)];
            const a1 = Math.atan2(o.y - a.y, o.x - a.x), a2 = Math.atan2(c.y - o.y, c.x - o.x);
            let d = Math.abs(a2 - a1);
            if (d > Math.PI) d = 2 * Math.PI - d;
            ang.push(i < K || i >= r.length - K ? 0 : d);
        }
        let i = 0;
        while (i < ang.length) {
            if (ang[i] > 0.95) {
                corners++;
                while (i < ang.length && ang[i] > 0.5) i++;
            }
            i++;
        }
    }
    return { closed: closed, corners: corners };
}

const CLOSED = { circle: 1, square: 1, triangle: 1, heart: 1 };

function allowed(rune, strokes, info) {
    if (strokes.length === 2)
        return rune === "cross";
    if (strokes.length !== 1 || rune === "cross")
        return false;
    if (!!CLOSED[rune] !== info.closed)
        return false;
    if (rune === "circle") return info.corners <= 1;
    if (rune === "square") return info.corners >= 3;
    if (rune === "triangle") return info.corners >= 2 && info.corners <= 4;
    return true;
}

function bounds(strokes) {
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (const s of strokes)
        for (const p of s) {
            x0 = Math.min(x0, p.x); y0 = Math.min(y0, p.y);
            x1 = Math.max(x1, p.x); y1 = Math.max(y1, p.y);
        }
    return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
}

function recognize(strokes, learned) {
    const b = bounds(strokes);
    if (!(Math.max(b.w, b.h) >= 40))
        return { rune: "", score: 0, pts: null };
    const l = line(strokes);
    if (l)
        return { rune: l, score: 1, pts: null };
    const c = cloud(strokes);
    if (!c)
        return { rune: "", score: 0, pts: null };
    let best = Infinity, second = Infinity, rune = "";
    const bestBy = {};
    const info = shapeInfo(strokes);
    for (const t of templates(learned)) {
        if (!allowed(t.rune, strokes, info))
            continue;
        const d = match(c, t.pts);
        if (!(t.rune in bestBy) || d < bestBy[t.rune])
            bestBy[t.rune] = d;
    }
    for (const k in bestBy) {
        const d = bestBy[k];
        if (d < best) { second = best; best = d; rune = k; }
        else if (d < second) second = d;
    }
    const score = Math.max(0, 1 - best / 6);
    const margin = second === Infinity ? 1 : (second - best) / second;
    if (score < 0.77 || margin < 0.15)
        return { rune: "", score: score, pts: c, guess: rune };
    return { rune: rune, score: score, margin: margin, pts: c, info: info };
}

function hash(a, b) {
    const v = Math.sin(a * 12.9898 + b * 78.233) * 43758.5453;
    return v - Math.floor(v);
}

function widths(pts, ended, scale) {
    const k = scale || 1;
    const out = [];
    let w = 20 * k;
    for (let i = 0; i < pts.length; i++) {
        if (i > 0) {
            const sp = Math.hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y) / k;
            const target = Math.max(7, Math.min(26, 28 - sp * 0.5)) * k;
            w += (target - w) * 0.2;
        }
        out.push(w);
    }
    if (ended) {
        const T = Math.min(12, Math.floor(pts.length / 3));
        for (let j = 0; j < T; j++) {
            const i = pts.length - 1 - j;
            out[i] *= 0.1 + 0.9 * Math.pow(j / T, 0.8);
        }
    }
    return out;
}

function seg(ctx, a, b, w, color) {
    ctx.strokeStyle = color;
    ctx.lineWidth = w;
    ctx.beginPath();
    ctx.moveTo(a.x, a.y);
    ctx.lineTo(b.x, b.y);
    ctx.stroke();
}

function brush(ctx, pts, ws, from, to, alpha, seed) {
    ctx.lineCap = "round";
    ctx.lineJoin = "round";
    const white = a => "rgba(255,255,255," + (a * alpha) + ")";
    if (from === 0 && pts.length > 0) {
        const p = pts[0];
        const r = ws[0] * 0.6;
        ctx.fillStyle = white(0.9);
        for (let j = 0; j < 5; j++) {
            ctx.beginPath();
            ctx.arc(p.x + (hash(seed, j) - 0.5) * r * 0.7, p.y + (hash(j, seed) - 0.5) * r * 0.7,
                    r * (0.6 + 0.4 * hash(seed + j, 3)), 0, Math.PI * 2);
            ctx.fill();
        }
    }
    const B = 9;
    for (let i = Math.max(1, from); i <= to && i < pts.length; i++) {
        const a = pts[i - 1], b = pts[i];
        const dx = b.x - a.x, dy = b.y - a.y;
        const len = Math.hypot(dx, dy) || 1;
        const w = ws[i];
        const unit = Math.max(0.3, ws[0] / 20);
        const sp = len / unit;
        const dry = Math.max(0, Math.min(0.8, (sp - 12) / 22));
        seg(ctx, a, b, w * 1.22, white(0.16 * (1 - dry)));
        if (dry < 0.06) {
            seg(ctx, a, b, w, white(0.95));
            continue;
        }
        const nx = -dy / len, ny = dx / len;
        seg(ctx, a, b, w * (0.75 - 0.45 * dry), white(0.92));
        const bw = Math.max(0.9, w / B * 1.3);
        for (let k = 0; k < B; k++) {
            if (hash(k * 3.1 + seed, Math.floor(i / 3)) < dry * 0.9)
                continue;
            const o = (k - (B - 1) / 2) * (w / B);
            seg(ctx, { x: a.x + nx * o, y: a.y + ny * o }, { x: b.x + nx * o, y: b.y + ny * o }, bw, white(0.8));
        }
    }
}
