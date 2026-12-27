.pragma library

var SHOWS = [
    { id: "bones", from: "2026-12-27", when: "back", mode: "plain", soft: 45 },
    { id: "bones", from: "2026-12-27", when: "power", mode: "plain", soft: 45 },
    { id: "fall", from: "2026-12-22", when: "power", mode: "torch" },
    { id: "seat", from: "2026-12-24", when: "back", mode: "plain", was: "chair", again: "2026-12-25", soft: 45 },
    { id: "spot", from: "2026-12-26", when: "late", mode: "plain", was: "blind", soft: 45 },
    { id: "eye", from: "2026-12-27", when: "update", mode: "plain", tail: 6000 }
];
var AWAY = 600000, STAY = 300000;

function day(ms) {
    const d = new Date(ms - 4 * 3600000), two = n => (n < 10 ? "0" : "") + n;
    return d.getFullYear() + "-" + two(d.getMonth() + 1) + "-" + two(d.getDate());
}
function pick(when, s) {
    if (!s.loaded || s.stopped)
        return null;
    const today = day(s.now);
    if (when !== "update") for (const k in s.seen)
        if (day(s.seen[k]) === today)
            return null;
    for (const e of SHOWS)
        if (e.when === when && s.have.indexOf(e.id) !== -1 && !s.seen[e.id] && !(e.was && s.seen[e.was]) && today >= e.from)
            return e;
    return null;
}

function booted(up, alive, now) { return up < 600 && alive > 0 && now - alive > AWAY; }
function daylight(a, b) {
    if (b - a > 86400000)
        return true;
    for (let t = a; t <= b; t += 300000) {
        const d = new Date(t), h = d.getHours() + d.getMinutes() / 60;
        if (h >= 9 && h <= 15.5)
            return true;
    }
    return false;
}
function returned(e, since, now) {
    return !!e && now - since >= AWAY && day(now) >= e.again && daylight(since, now);
}

function night(ms) { const h = new Date(ms).getHours(); return h >= 20 || h < 4; }

function step(when, s) {
    if (!s.quiet || !s.since || s.now - s.started < (when === "late" ? 20000 : 12000))
        return "";
    if (when === "late" && !night(s.now))
        return "";
    if (s.okAt >= s.since && s.now - s.okAt < 3000)
        return s.now - s.since >= 1000 ? "go" : "";
    return s.looking || s.now < s.retryAt ? "" : "look";
}
