.pragma library
.import "level.js" as Level

var BEAT = 60 / 105.02;
var BAM = 37.30;
var UFO = 60.16;
var GRAB = BAM + 8 * BEAT;
var LIFT = UFO + 4 * BEAT;
var IN = 74.0;
var DROP = 88.4;
var CITY = 90.4;
var HIT = UFO + 112 * BEAT;
var YAWN = 130.2;
var FIN = 134.6;
var END = FIN + 8 * BEAT;
var SAY = [77.6, 79.0];
var LEAD = 12.5;
var HUSH = 19.0;
var SNIFF = [-4.9, -3.6];

function clamp(v) { return Math.max(0, Math.min(1, v)); }
function ease(s, a, b) { var x = clamp((s - a) / (b - a)); return x * x * x * (x * (x * 6 - 15) + 10); }
function out(s, a, b) { var x = 1 - clamp((s - a) / (b - a)); return 1 - x * x * x; }
function mix(a, b, k) { return a + (b - a) * k; }
function rnd(n) { var v = Math.sin(n * 127.1 + 11.7) * 43758.5453; return v - Math.floor(v); }
function level(list, s) {
    var x = Math.max(0, s * 20), i = Math.floor(x);
    return i + 1 < list.length ? mix(list[i], list[i + 1], x - i) / 99 : 0;
}
function low(s) { return level(Level.low, s); }
function high(s) { return level(Level.high, s); }
function beat(s) { return s >= FIN ? (s - FIN) / BEAT : (s - UFO) / BEAT; }
function again(s) { return BAM + 20 * BEAT + s - FIN; }
function hop(s) { return Math.abs(Math.sin(beat(s) * Math.PI)); }
function kick(s) { var b = beat(s); return s < BAM || (s >= HIT && s < FIN) ? 0 : Math.exp(-(b - Math.floor(b)) * 4); }

function world(s) {
    var w;
    if (s >= FIN) {
        w = world(again(s));
        w.shock = (s - FIN) * 1.15; w.swarm = 1;
        return w;
    }
    if (s >= HIT) {
        var d = 1 - out(s, HIT, HIT + 2.2);
        return { breathe: d, color: 0.7 * d, melt: 0.5 * d, smoke: 0, fold: 0, night: 0, shock: (s - HIT) * 1.15, tunnel: 0, eyes: 0, split: d, spin: 0, wave: 0.4 * d, twin: 0.4 * d, whirl: 0, swarm: d };
    }
    if (s >= CITY) {
        var b = beat(s) / 8, dive = ease(s, 114, 121), fo = ease(s, 104.5, 106.5) * (1 - ease(s, 112.5, 114.5));
        return { breathe: 0.5 + 0.5 * dive, color: 0.12 + 0.22 * fo + 0.34 * dive * (1 - ease(s, HIT - 1.6, HIT)), melt: 0.12 + 0.35 * dive, smoke: 0.30 * (1 - ease(s, CITY, CITY + 4)), fold: fo, night: 0,
            shock: s > 97 ? (b - Math.floor(b)) * 8 * BEAT * 1.15 : -1, tunnel: 0, eyes: 0, split: 0.35 + 0.45 * kick(s), spin: 0,
            wave: 0.10 + 0.25 * dive, twin: 0.05 + 0.2 * dive, whirl: 0.4 * dive * (1 - ease(s, HIT - 2, HIT)), swarm: ease(s, CITY + 2, CITY + 5) };
    }
    if (s >= IN) {
        var q = ease(s, DROP - 2, CITY);
        return { breathe: 0, color: 0, melt: 0, smoke: 0, fold: 0, night: 0, shock: -1, tunnel: 0, eyes: 0, split: 0, spin: 0,
            wave: 0.16 + 0.5 * q, twin: 0.22 + 0.15 * Math.sin(s * 0.8) + 0.4 * q, whirl: q * 0.8, swarm: 0 };
    }
    var soft = ease(s, 21, 35), loud = out(s, BAM, BAM + 0.9), night = ease(s, UFO - 0.3, UFO + 2.2);
    return {
        breathe: soft * 0.6 + loud * 0.6,
        color: soft * 0.22 + loud * 0.60 - night * 0.22,
        melt: ease(s, 27, 36.5) * 0.45 + ease(s, 46, 58) * 0.55,
        smoke: ease(s, 21, 27) * (1 - 0.65 * loud),
        fold: ease(s, BAM + 16 * BEAT, BAM + 18 * BEAT) * (1 - ease(s, BAM + 26 * BEAT, BAM + 28 * BEAT)),
        night: night * 0.70,
        shock: s < BAM ? -1 : (s - BAM) * 1.15,
        split: soft * 0.35 + 0.65 * loud * (0.4 + 0.6 * kick(s)),
        tunnel: ease(s, BAM + 28 * BEAT, BAM + 33 * BEAT) * (1 - ease(s, UFO + 1.5, UFO + 5)),
        eyes: (ease(s, 29, 36.5) * 0.35 + loud * 0.65) * (1 - ease(s, BAM + 15 * BEAT, BAM + 16.5 * BEAT) * (1 - ease(s, BAM + 27 * BEAT, BAM + 29 * BEAT))),
        wave: ease(s, 25, 36) * 0.40 * (1 - loud) + loud * (0.15 + 0.06 * Math.sin(s * 0.6)),
        twin: ease(s, 23, 34) * 0.6 * (0.6 + 0.4 * Math.sin(s * 0.8)) * (1 - loud) + loud * 0.05,
        whirl: ease(s, BAM + 28 * BEAT, BAM + 32 * BEAT) * 0.5 * (1 - 0.8 * night),
        swarm: ease(s, 28, 36) * 0.45 + loud * 0.55,
        spin: Math.sin(s * 0.45) * 0.035 * (soft + loud)
    };
}

var IDLE = { hands: [-0.34, -0.62, 0.34, -0.62], feet: [-0.27, -0.93, 0.27, -0.93] };
function dance(i, s, wild) {
    var b = beat(s) * Math.PI + i * 0.9, a = Math.sin(b), c = Math.sin(b * 0.5 + i), k = kick(s);
    return {
        hands: [mix(-0.42, -0.58, wild) + 0.08 * c, mix(-0.35, 0.18, wild) + a * 0.32 * wild, mix(0.42, 0.58, wild) + 0.08 * c, mix(-0.35, 0.18, wild) - a * 0.32 * wild],
        feet: [-0.27 - 0.05 * c, -0.93 + 0.13 * Math.max(0, a), 0.27 - 0.05 * c, -0.93 + 0.13 * Math.max(0, -a)],
        head: [0.20 * a, 0.35 * c, -0.10 * wild * k, clamp(wild * (0.25 + 0.9 * k))],
        squash: 0.07 * Math.cos(b * 2),
        lift: hop(s) * 0.035 * (0.4 + wild)
    };
}
function monkey(i, s, W, H) {
    var m = { on: false, x: 0, y: 0, size: 0, rot: 0, hands: IDLE.hands, feet: IDLE.feet, head: [0, 0, 0, 0], eyes: [0, 0, 0, 0], squash: 0, hue: 0, holds: 0 };
    if (s < BAM) return m;
    if (s >= FIN) {
        m = monkey(i, again(s), W, H);
        m.size *= out(s, FIN + i * 0.07, FIN + 0.35 + i * 0.07);
        return m;
    }
    if (s >= HIT) {
        if (i !== 2 || s < YAWN) return m;
        var o = out(s, YAWN, YAWN + 0.9), y = ease(s, YAWN + 1.2, YAWN + 1.9) * (1 - ease(s, YAWN + 2.7, YAWN + 3.1)), up = ease(s, YAWN + 3.3, YAWN + 4.1), sg = Math.sin(s * 1.6) * 0.10;
        m.on = up < 0.99; m.size = 0.30; m.rot = sg; m.x = 0.5 - Math.sin(sg) * 0.36 * 0.30 * H / W; m.y = mix(mix(-0.2, 0.138, o), -0.2, up);
        m.hands = [-0.17, 0.99, mix(0.17, 0.16, y), mix(0.99, -0.02, y)];
        m.feet = [-0.22, -0.98 + 0.03 * Math.sin(s * 3), 0.24, -1.0 + 0.03 * Math.cos(s * 2.6)];
        m.head = [-sg + 0.16 * y, 0.15, -0.18 * y, y]; m.eyes = [0, -0.3, mix(0.45, 0.95, y), 0]; m.hue = 0.6;
        return m;
    }
    if (s >= CITY) {
        var a0 = CITY + 2.2 + i * 1.5;
        if (s < a0) return m;
        var u = (Math.min(s, Math.max(104.9, a0)) - a0) / 6.2; u = u - Math.floor(u);
        var ring = ease(s, 104.5 + i * 0.25, 106.5 + i * 0.25), sq = u * u * u, si = i % 2 ? 1 : -1, an = i / 5 * 2 * Math.PI + s * 0.9, fl = Math.sin(s * 11 + i * 2), k0 = kick(s), end = ease(s, HIT - 1.2, HIT);
        m.on = true;
        m.size = mix(0.05 + 0.85 * sq, 0.30 + 0.03 * k0, ring) * (1 - 0.6 * end);
        m.x = mix(0.5 + si * (0.05 + 0.62 * sq), 0.5 + Math.cos(an) * 0.33 * H / W * (1 + 0.15 * k0), ring);
        m.y = mix(0.42 + (rnd(i + 3) - 0.35) * 0.5 * sq, 0.52 + Math.sin(an) * 0.33 * (1 + 0.15 * k0), ring);
        m.rot = mix(si * 0.5 * Math.sin(s * 1.7 + i) + si * sq * 1.5, an + Math.PI / 2, ring);
        m.hands = [-0.62, 0.25 + 0.13 * fl, 0.62, 0.25 - 0.13 * fl];
        m.feet = [-0.40, -0.84 + 0.07 * fl, 0.40, -0.84 - 0.07 * fl];
        m.head = [0.15 * Math.sin(s * 3 + i), -si * 0.3, -0.05, clamp(0.35 + 0.8 * k0)];
        m.eyes = [-si * 0.6, 0.1, 0, 1]; m.hue = s * 0.12 + i * 0.2;
        return m;
    }
    if (s >= IN) {
        if (i > 1) return m;
        var w = dance(i, s, 0.25), sd = i ? 1 : -1, gasp = ease(s, DROP, DROP + 0.3);
        m.on = true; m.size = 0.44; m.x = 0.5 + sd * (0.275 + 0.35 * (1 - out(s, IN + 0.8 + i * 0.5, IN + 2.4 + i * 0.5))); m.y = 0.70 - w.lift * 0.6;
        m.hands = i ? [mix(-0.62, -0.60, gasp), mix(-0.02 + 0.10 * Math.sin(s * 4), 0.45, gasp), 0.40, mix(-0.45, 0.45, gasp)] : [-0.40, mix(-0.45, 0.45, gasp), 0.62, mix(-0.02 + 0.10 * Math.sin(s * 4.6), 0.45, gasp)];
        m.feet = w.feet; m.squash = w.squash;
        m.head = [-sd * 0.12 + w.head[0] * 0.4, -sd * 0.55, -0.15, gasp];
        m.eyes = [-sd * 0.9, -0.5, Math.sin(s * 1.9 + i * 5) > 0.985 ? 1 : 0.05, 0.6];
        m.hue = s * 0.05 + i * 0.4;
        return m;
    }
    var from = [BAM, BAM + 2 * BEAT, BAM + 4 * BEAT, BAM + 16 * BEAT, BAM + 6 * BEAT][i];
    if (s < from) return m;
    m.on = true;
    var g = out(s, from, from + 1.1), wild = 0.55 + 0.45 * Math.sin(s * 0.7 + i * 2);
    var d = dance(i, s, wild);
    m.hands = d.hands; m.feet = d.feet; m.head = d.head; m.squash = d.squash;
    m.hue = s * 0.09 + i * 0.21;
    m.eyes = [0.8 * Math.sin(s * 1.1 + i), 0.5 * Math.sin(s * 0.8 + i * 2), 0.18 * (1 - wild) + (Math.sin(s * 1.9 + i * 5) > 0.985 ? 1 : 0), ease(s, BAM + 2, BAM + 14)];
    if (i === 0) { m.size = 0.52; m.x = mix(-0.25, 0.19, g); m.y = 0.70 - d.lift - 0.35 * Math.sin(g * Math.PI); m.rot = (1 - g) * -2.6; }
    if (i === 1) { m.size = 0.56; m.x = mix(1.25, 0.81, g); m.y = 0.66 - d.lift - 0.30 * Math.sin(g * Math.PI); m.rot = (1 - g) * 2.6; }
    if (i === 2) {
        var sw = Math.sin(beat(s) * Math.PI / 2) * 0.32;
        m.size = 0.42; m.rot = sw;
        var arm = 0.36 * m.size;
        m.x = 0.5 - Math.sin(sw) * arm * H / W * 1; m.y = mix(-0.3, 0.035 + Math.cos(sw) * arm, g);
        m.hands = [-0.17, 0.99, 0.17, 0.99];
        m.feet = [-0.22 - 0.12 * Math.sin(s * 5), -0.98 + 0.1 * Math.sin(s * 4), 0.24 + 0.1 * Math.sin(s * 5.3), -1.0 + 0.1 * Math.cos(s * 4.4)];
        var th = ease(s, CLOCK - 1.2, CLOCK) ;
        m.hands = [-0.17, 0.99, mix(0.17, 0.46, ease(s, CLOCK, CLOCK + 0.8)), mix(0.99, 0.30, ease(s, CLOCK, CLOCK + 0.8))];
        m.eyes[1] = mix(m.eyes[1], 0.8, th * (1 - ease(s, CLOCK, CLOCK + 0.5)));
        m.head = [-sw * 0.8, d.head[1], -0.1, 0.15 + 0.85 * ease(s, CLOCK, CLOCK + 0.3) * d.head[3]];
        m.squash = 0;
    }
    if (i === 3) {
        var up = ease(s, from, from + 0.9) * (1 - ease(s, from + 10 * BEAT, from + 12 * BEAT));
        m.on = up > 0.001;
        m.size = 1.55; m.x = 0.5 + 0.02 * Math.sin(s * 2); m.y = mix(2.0, 1.02, up); m.rot = 0.10 * Math.sin(beat(s) * Math.PI / 2);
        m.hands = [-0.60, 0.05 + 0.1 * Math.sin(s * 6), 0.60, 0.05 - 0.1 * Math.sin(s * 6)];
        m.head = [0.12 * Math.sin(beat(s) * Math.PI / 2), 0.25 * Math.sin(s * 1.3), -0.05, ease(s, from + 4 * BEAT, from + 4.6 * BEAT) * (0.65 + 0.35 * kick(s))];
        m.eyes = [0.5 * Math.sin(s * 2.4), 0.2, 0.45 * (1 - ease(s, from + 3 * BEAT, from + 4 * BEAT)), 1];
        m.squash = d.squash * 0.4;
    }
    if (i === 4) {
        var run = (s - from) / (8 * BEAT), leg = Math.floor(run), u = run - leg, k = leg % 2 ? 1 - u : u;
        m.size = 0.34; m.x = mix(-0.15, 1.15, k); m.y = 0.84 - 0.05 * hop(s); m.rot = (leg % 2 ? -1 : 1) * u * Math.PI * 6;
        m.hands = [-0.55, 0.40, 0.55, 0.40]; m.feet = [-0.42, -0.86, 0.42, -0.86]; m.head = [0, 0, 0, 0.8];
    }
    if (i === 0 || i === 1) {
        var h = hold(s);
        m.holds = h.who === i ? h.k : 0;
        var grip = h.who === i ? h.k : h.next === i ? h.rest : 0;
        m.hands = [m.hands[0], m.hands[1], mix(m.hands[2], 0.50, grip), mix(m.hands[3], 0.42, grip)];
        if (h.who === i) {
            m.eyes = [0.9, 0.55, 0, m.eyes[3]];
        } else if (s > GRAB && s < LIFT) m.eyes = [i === 0 ? 0.9 : -0.9, 0.2, 0, m.eyes[3]];
    }
    var q = [0, 2, 3, 9, 1][i], a = LIFT + 0.6 + q * 1.5;
    if (s > UFO) {
        if (i === 2) {
            var f = clamp((s - UFO) / 0.7); f = f * f;
            m.y = mix(m.y, 0.72, f); m.rot *= 1 - f;
            m.hands = [mix(-0.17, -0.5, f), mix(0.99, 0.4, f), 0.5, 0.35];
            m.head = [0, 0, -0.15, 1];
        }
        m.head = [m.head[0], m.head[1], -0.22 * ease(s, UFO, UFO + 1), Math.max(m.head[3], 0.5)];
        m.eyes = [m.eyes[0] * 0.4, 0.9, 0, 1];
    }
    if (s > a) {
        var pull = ease(s, a, a + 1.5), rise = clamp((s - a - 0.5) / 2.3); rise = rise * rise;
        m.x = mix(m.x, 0.5 + 0.05 * Math.sin(s * 3 + i), pull); m.y = mix(mix(m.y, 0.70, pull), 0.26, rise);
        m.size *= 1 - 0.86 * rise; m.rot += rise * 7 * (i % 2 ? -1 : 1);
        var soft = clamp((s - a) / 0.4), to = function (from, want) { return from.map(function (v, j) { return mix(v, want[j], soft); }); };
        m.hands = to(m.hands, [-0.6, 0.3 + 0.25 * Math.sin(s * 14), 0.6, 0.3 - 0.25 * Math.sin(s * 14)]);
        m.feet = to(m.feet, [-0.35, -0.85 + 0.1 * Math.sin(s * 13), 0.35, -0.85 - 0.1 * Math.sin(s * 13)]);
        m.head = to(m.head, [0.2 * Math.sin(s * 9), 0, -0.2, 1]);
        m.on = rise < 0.995;
    }
    return m;
}
var CLOCK = BAM + 30 * BEAT;
function palm(m, W, H, side) {
    var z = m.size * H * 1.15, x = (side ? m.hands[2] : m.hands[0]) / 2.8 * z, y = -((side ? m.hands[3] : m.hands[1]) + 0.02) / 2.8 * z;
    var c = Math.cos(m.rot), n = Math.sin(m.rot);
    return [m.x * W + c * x - n * y, m.y * H + n * x + c * y];
}

function hold(s) {
    if (s < GRAB || s > LIFT) return { who: -1, next: 0, k: 0, rest: s > LIFT ? 1 - ease(s, LIFT, LIFT + 0.3) : 0, fly: 0 };
    var x = (s - GRAB) / (4 * BEAT), n = Math.floor(x), u = x - n;
    return { who: n % 2, next: (n + 1) % 2, k: ease(u, 0, 0.12), rest: n > 0 ? 1 - ease(u, 0, 0.12) : 0, fly: clamp((u - 0.62) / 0.38) };
}
function cursor(s, W, H, free) {
    var h = hold(s), p = free, r = 0, z = 1;
    if (s >= FIN) return cursor(again(s), W, H, free);
    if (s >= HIT) {
        var bo = 1 - out(s, HIT, HIT + 0.9), ho = ease(s, HIT + 0.5, HIT + 2);
        return { x: mix(W / 2, free[0], ho), y: mix(H / 2, free[1], ho) - Math.abs(Math.sin((s - HIT) * 9)) * bo * H * 0.05, r: bo * Math.sin(s * 30) * 0.5, z: 1 + 2 * bo };
    }
    if (s >= CITY) {
        var en = ease(s, HIT - 1.5, HIT);
        return { x: W / 2 + (free[0] - W / 2) * 0.6 * (1 - en) + Math.sin(s * 19) * 2, y: mix(-H * 0.1, H * 0.52, out(s, CITY + 0.3, CITY + 1.8)) + (free[1] - H / 2) * 0.5 * (1 - en),
            r: 0.45 * Math.sin(s * 2.7) + ease(s, 104.5, HIT) * Math.PI * 6, z: H / 1080 * (2.0 + 0.4 * kick(s)) };
    }
    if (s >= IN) {
        var land = out(s, IN + 0.6, IN + 1.8), f = clamp((s - DROP - 0.25) / 1.3); f = f * f;
        return { x: W * 0.5 - H * 0.03 + (free[0] - W / 2) * 0.10 * (1 - f) + Math.sin(s * 23) * 1.5, y: mix(-H * 0.1, H * 0.575, land) + (free[1] - H / 2) * 0.05 * (1 - f),
            r: -0.35 + 0.10 * Math.sin(s * 3.1) + f * 8, z: H / 1080 * 3.0 * (1 - f) };
    }
    if (s >= GRAB && s < LIFT) {
        var a = palm(monkey(h.who, s, W, H), W, H, 1);
        p = a; r = Math.sin(s * 9) * 0.25;
        if (h.fly > 0) {
            var b = palm(monkey(h.next, s, W, H), W, H, 1), f = h.fly;
            p = [mix(a[0], b[0], f), mix(a[1], b[1], f) - Math.sin(f * Math.PI) * H * 0.34]; r += f * Math.PI * 4;
        }
        p = [p[0] + (free[0] - p[0]) * 0.05, p[1] + (free[1] - p[1]) * 0.05];
    } else if (s < GRAB && s > GRAB - 0.5) {
        var g = ease(s, GRAB - 0.5, GRAB), q = palm(monkey(0, s, W, H), W, H, 1);
        p = [mix(free[0], q[0], g), mix(free[1], q[1], g)];
    } else if (s >= LIFT) {
        var d = ease(s, LIFT, LIFT + 1.6), st = palm(monkey(1, LIFT - 0.01, W, H), W, H, 1), up = clamp((s - 68.6) / 4.2); up = up * up;
        p = [mix(st[0], W / 2 + (free[0] - W / 2) * 0.16 * (1 - up), d), mix(mix(st[1], H * 0.80 + (free[1] - H / 2) * 0.10, d), H * 0.27, up)];
        p[0] += Math.sin(s * 21) * 3 * d; r = Math.sin(s * 2.2) * 0.4 * d + up * 9; z = 1 - 0.75 * up;
    }
    return { x: p[0], y: p[1], r: r, z: z * (1 + 0.5 * ease(s, 21, 30)) };
}

function ship(s) {
    var free = ease(s, UFO, UFO + 1.7), shake = ease(s, UFO - 3.4, UFO) * (1 - free);
    return {
        born: ease(s, UFO - 0.15, UFO + 0.9), shake: shake * Math.sin(s * 47),
        x: 0.5 + 0.06 * Math.sin((s - UFO) * 1.1) * free * (1 - ease(s, LIFT - 0.6, LIFT + 0.4)),
        y: mix(0.02, 0.235, free) + 0.008 * Math.sin(s * 2) * free,
        size: mix(0.10, 0.25, free) * (1 + 0.03 * kick(s)), tilt: 0.22 * Math.sin((s - UFO) * 1.4) * (1 - ease(s, LIFT, LIFT + 1)),
        beam: ease(s, LIFT - 0.25, LIFT + 0.5)
    };
}

function arrow(c, fill, line) {
    c.reset(); c.translate(4, 3); c.scale(1.35, 1.35);
    c.beginPath(); c.moveTo(0, 0); c.lineTo(0, 24); c.lineTo(5.6, 18.6); c.lineTo(9.6, 27.4); c.lineTo(13.6, 25.6); c.lineTo(9.8, 17); c.lineTo(17.4, 17); c.closePath();
    c.lineJoin = "round"; c.lineWidth = 2.4; c.strokeStyle = line; c.stroke(); c.fillStyle = fill; c.fill();
}

var PLAZA = 72.5;
function fly(s) {
    var down = ease(s, CITY, CITY + 7), rise = ease(s, 109.5, 114.5), dive = ease(s, 108.5, 114), f = clamp((s - 114) / (HIT - 114));
    var y = mix(9.5, 1.55 + 0.45 * Math.sin(s * 0.9), down);
    y = mix(y, 15, rise); y = mix(y, 1.1, f * f * (1.6 - 0.6 * f));
    return { x: 0.5 + 0.16 * Math.sin(s * 0.8) * (1 - rise), y: y, z: mix(PLAZA - 62 + (s - CITY) * 2.65, PLAZA, ease(s, 109, 116)),
        roll: 0.28 * Math.sin(s * 0.8 + 1.2) * (1 - dive) + dive * (1 - ease(s, 115, HIT)) * Math.PI * 2, yaw: 0.16 * Math.cos(s * 0.8) * (1 - rise), pitch: mix(mix(-0.75, -0.04, down), -Math.PI / 2, dive) };
}
