.pragma library

function pathLength(pts) {
    let len = 0;
    for (let i = 1; i < pts.length; i++)
        len += Math.hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y);
    return len;
}

function chaikin(pts, iters) {
    let cur = pts;
    for (let k = 0; k < iters; k++) {
        if (cur.length < 3)
            return cur;
        const next = [cur[0]];
        for (let i = 0; i < cur.length - 1; i++) {
            const a = cur[i];
            const b = cur[i + 1];
            next.push({ x: a.x * 0.75 + b.x * 0.25, y: a.y * 0.75 + b.y * 0.25 });
            next.push({ x: a.x * 0.25 + b.x * 0.75, y: a.y * 0.25 + b.y * 0.75 });
        }
        next.push(cur[cur.length - 1]);
        cur = next;
    }
    return cur;
}

function resample(pts, n) {
    if (pts.length < 2 || n < 2)
        return pts.slice(0, n);
    const total = pathLength(pts);
    if (total <= 0)
        return [pts[0], pts[0]];
    const step = total / (n - 1);
    const out = [{ x: pts[0].x, y: pts[0].y }];
    let seg = 0;
    let segStart = 0;
    let segLen = Math.hypot(pts[1].x - pts[0].x, pts[1].y - pts[0].y);
    for (let k = 1; k < n - 1; k++) {
        const want = step * k;
        while (segStart + segLen < want && seg < pts.length - 2) {
            segStart += segLen;
            seg++;
            segLen = Math.hypot(pts[seg + 1].x - pts[seg].x, pts[seg + 1].y - pts[seg].y);
        }
        const t = segLen > 0 ? (want - segStart) / segLen : 0;
        const a = pts[seg];
        const b = pts[seg + 1];
        out.push({ x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t });
    }
    const last = pts[pts.length - 1];
    out.push({ x: last.x, y: last.y });
    return out;
}

function angleDiff(a, b) {
    let d = a - b;
    while (d > Math.PI)
        d -= Math.PI * 2;
    while (d < -Math.PI)
        d += Math.PI * 2;
    return d;
}
