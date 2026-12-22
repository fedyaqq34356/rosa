.pragma library

const W = 500, H = 620;
const R = [17, 24, 33, 42, 53, 65, 79, 95, 113, 134];
const BEND = 58;
const TOP = R.length - 1;
const STEP = 1 / 240;
const MERGE = 0.46;
const GRACE = 1.6;

function make() {
    return { balls: [], id: 1, score: 0, best: 0, over: false, danger: 0, acc: 0,
             chain: 0, chainT: 9, events: [] };
}

function pick(game) {
    let top = 0;
    for (const b of game.balls)
        top = Math.max(top, b.lv);
    const n = Math.min(5, Math.max(2, top + 1));
    let u = Math.random() * n * (n + 1) / 2;
    for (let i = 0; i < n; i++) {
        u -= n - i;
        if (u < 0)
            return i;
    }
    return 0;
}

function add(game, lv, x, y, vy) {
    const r = R[lv];
    const b = { id: game.id++, lv: lv, from: lv, x: Math.max(r, Math.min(W - r, x)), y: y, vx: 0, vy: vy || 0,
                px: 0, py: 0, r: r, age: 0, hit: false, m: 1, sx: 0, sy: 0, r0: r, r1: r,
                flash: 0, gone: 0, slx: 0, sly: 0, svx: 0, svy: 0, sq: 0 };
    game.balls.push(b);
    return b;
}

function ease(t) {
    return t * t * t * (t * (t * 6 - 15) + 10);
}

function fuse(game, a, b) {
    const lv = a.lv;
    const fresh = game.chainT < 1.1;
    game.chain = fresh ? game.chain + 1 : 1;
    game.chainT = 0;
    const gain = (lv + 1) * (lv + 2) / 2 * game.chain;
    game.score += gain;
    b.dead = true;
    a.sx = (a.x - b.x) / 2;
    a.sy = (a.y - b.y) / 2;
    a.x = (a.x + b.x) / 2;
    a.y = (a.y + b.y) / 2;
    a.vx = (a.vx + b.vx) / 2;
    a.vy = (a.vy + b.vy) / 2;
    a.from = lv;
    a.r0 = R[lv];
    a.m = 0;
    a.hit = true;
    if (lv === TOP) {
        a.gone = 0.001;
        a.r1 = R[lv];
    } else {
        a.lv = lv + 1;
        a.r1 = R[a.lv];
    }
    game.events.push({ kind: "merge", lv: a.lv, x: a.x, y: a.y, gain: gain, chain: game.chain });
}

function wall(b) {
    if (b.x < b.r) b.x = b.r;
    else if (b.x > W - b.r) b.x = W - b.r;
    if (b.y > H - b.r) {
        b.y = H - b.r;
        b.vx *= 0.985;
        touch(b);
    }
    const c = corner(b);
    if (c && c.d > BEND - b.r) {
        const q = (BEND - b.r) / c.d;
        b.x = c.x + (b.x - c.x) * q;
        b.y = c.y + (b.y - c.y) * q;
        touch(b);
    }
}

function corner(b) {
    if (b.r >= BEND)
        return null;
    const x = b.x < W / 2 ? BEND : W - BEND, y = H - BEND;
    if (b.y <= y || (b.x < W / 2 ? b.x >= x : b.x <= x))
        return null;
    return { x: x, y: y, d: Math.hypot(b.x - x, b.y - y) };
}

function touch(b) {
    if (b.hit)
        return;
    b.hit = true;
    b.sq = Math.min(1, Math.abs(b.vy) / 1500);
}

function tick(game, dt) {
    const bs = game.balls;
    const n = bs.length;
    for (let i = 0; i < n; i++) {
        const b = bs[i];
        b.age += dt;
        if (b.m < 1) {
            b.m = Math.min(1, b.m + dt / MERGE);
            b.r = b.r0 * 1.04 + (b.r1 - b.r0 * 1.04) * ease(b.m);
        }
        b.vy += 2300 * dt;
        const f = b.hit ? 0.9965 : 1;
        b.vx *= f;
        b.vy *= f;
        const s = Math.hypot(b.vx, b.vy);
        if (s > 1700) {
            b.vx *= 1700 / s;
            b.vy *= 1700 / s;
        }
        b.px = b.x;
        b.py = b.y;
        b.x += b.vx * dt;
        b.y += b.vy * dt;
    }
    for (let it = 0; it < 4; it++) {
        for (let i = 0; i < n; i++) {
            const a = bs[i];
            if (a.dead)
                continue;
            for (let j = i + 1; j < n; j++) {
                const b = bs[j];
                if (b.dead)
                    continue;
                const rr = a.r + b.r;
                let dx = b.x - a.x;
                if (dx > rr || dx < -rr)
                    continue;
                let dy = b.y - a.y;
                if (dy > rr || dy < -rr)
                    continue;
                let d2 = dx * dx + dy * dy;
                if (d2 >= rr * rr)
                    continue;
                if (a.lv === b.lv && a.m >= 0.85 && b.m >= 0.85 && !a.gone && !b.gone && !game.over) {
                    fuse(game, a, b);
                    continue;
                }
                if (d2 < 0.01) {
                    dx = 0.1 * (a.id % 2 ? 1 : -1);
                    dy = 0.05;
                    d2 = dx * dx + dy * dy;
                }
                touch(a);
                touch(b);
                const d = Math.sqrt(d2);
                const ma = a.r * a.r, mb = b.r * b.r;
                const c = (rr - d) * 0.55 / d / (ma + mb);
                a.x -= dx * c * mb;
                a.y -= dy * c * mb;
                b.x += dx * c * ma;
                b.y += dy * c * ma;
            }
            wall(a);
        }
    }
    let high = false;
    let live = 0;
    for (let i = 0; i < n; i++) {
        const b = bs[i];
        if (b.dead)
            continue;
        const ox = b.vx, oy = b.vy;
        b.vx = (b.x - b.px) / dt;
        b.vy = (b.y - b.py) / dt;
        if (b.hit) {
            const cap = 900;
            b.vx = Math.max(-cap, Math.min(cap, b.vx));
            b.vy = Math.max(-420, Math.min(1700, b.vy));
        }
        b.svx += (b.vx - ox) * 0.0011 + (-b.slx * 130 - b.svx * 13) * dt;
        b.svy += (b.vy - oy + 2300 * dt * (b.hit ? 0 : 1)) * 0.0011 + (-b.sly * 130 - b.svy * 13) * dt;
        b.slx = Math.max(-0.7, Math.min(0.7, b.slx + b.svx * dt));
        b.sly = Math.max(-0.7, Math.min(0.7, b.sly + b.svy * dt));
        b.sq *= 1 - dt * 5;
        b.flash = b.m < 1 ? Math.sin(Math.PI * Math.min(1, b.m * 1.05)) : b.flash * (1 - dt * 5);
        if (b.gone) {
            b.gone = Math.min(1, b.gone + dt / 0.9);
            b.r = b.r0 * (1 - ease(b.gone)) + 0.5;
            b.flash = 1 - b.gone;
            if (b.gone >= 1)
                b.dead = true;
        }
        if (b.age > 0.9 && b.hit && b.m >= 1 && !b.gone && b.y - b.r < 0)
            high = true;
        if (!b.dead)
            bs[live++] = b;
    }
    bs.length = live;
    game.chainT += dt;
    if (!game.over) {
        game.danger = Math.max(0, Math.min(1, game.danger + (high ? dt / GRACE : -dt * 1.2)));
        if (game.danger >= 1) {
            game.over = true;
            game.events.push({ kind: "over" });
        }
    }
}

function advance(game, dt) {
    game.acc = Math.min(0.05, game.acc + dt);
    while (game.acc >= STEP) {
        tick(game, STEP);
        game.acc -= STEP;
    }
}

function landing(game, lv, x) {
    const r = R[lv];
    let y = H - r;
    for (const b of game.balls) {
        if (!b.hit)
            continue;
        const dx = Math.abs(b.x - x), rr = r + b.r;
        if (dx < rr)
            y = Math.min(y, b.y - Math.sqrt(rr * rr - dx * dx));
    }
    return y;
}

function landsOn(game, lv, x) {
    const y = landing(game, lv, x);
    let hit = null, gap = 6;
    for (const b of game.balls) {
        const d = Math.hypot(b.x - x, b.y - y) - R[lv] - b.r;
        if (d < gap) {
            gap = d;
            hit = b;
        }
    }
    return { y: y, ball: hit };
}

function plan(game, lv) {
    const r = R[lv];
    let best = W / 2, bs = -1e9;
    for (let i = 0; i <= 48; i++) {
        const x = r + (W - 2 * r) * i / 48;
        const l = landsOn(game, lv, x);
        let s = l.y;
        if (l.ball && l.ball.lv === lv)
            s += 900 - Math.abs(l.ball.x - x);
        else if (l.ball)
            s -= Math.abs(l.ball.lv - lv) * 26;
        s -= x * 0.12;
        if (s > bs) {
            bs = s;
            best = x;
        }
    }
    return best;
}

function contacts(ball, balls, skin, gap, out) {
    const r = ball.r * skin;
    out.length = 0;
    for (const b of balls) {
        if (b === ball)
            continue;
        const q = b.r * skin, dx = b.x - ball.x, dy = b.y - ball.y;
        const d2 = dx * dx + dy * dy, rr = r + q;
        if (d2 >= rr * rr || d2 < 1)
            continue;
        const d = Math.sqrt(d2);
        const p = Math.max(r * 0.4, (d2 + r * r - q * q) / (2 * d) - gap);
        if (p < r)
            out.push([dx / d, dy / d, p]);
    }
    if (ball.x < r)
        out.push([-1, 0, Math.max(r * 0.4, ball.x - gap)]);
    if (W - ball.x < r)
        out.push([1, 0, Math.max(r * 0.4, W - ball.x - gap)]);
    const c = corner(ball);
    if (c && c.d > 1 && BEND - c.d < r)
        out.push([(ball.x - c.x) / c.d, (ball.y - c.y) / c.d, Math.max(r * 0.4, BEND - c.d - gap)]);
    if (H - ball.y < r)
        out.push([0, 1, Math.max(r * 0.4, H - ball.y - gap)]);
    out.sort((a, b) => a[2] - b[2]);
    return out;
}
