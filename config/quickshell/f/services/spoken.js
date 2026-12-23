.pragma library

var UNIT = { "ноль": 0, "нуль": 0, "один": 1, "одну": 1, "одна": 1, "одно": 1, "два": 2, "две": 2, "дві": 2, "три": 3, "четыре": 4, "чотири": 4,
    "пять": 5, "п'ять": 5, "шесть": 6, "шість": 6, "семь": 7, "сім": 7, "восемь": 8, "вісім": 8, "девять": 9, "дев'ять": 9, "десять": 10,
    "одиннадцать": 11, "одинадцять": 11, "двенадцать": 12, "дванадцять": 12, "тринадцать": 13, "тринадцять": 13, "четырнадцать": 14, "чотирнадцять": 14,
    "пятнадцать": 15, "п'ятнадцять": 15, "шестнадцать": 16, "шістнадцять": 16, "семнадцать": 17, "сімнадцять": 17, "восемнадцать": 18, "вісімнадцять": 18,
    "девятнадцать": 19, "дев'ятнадцять": 19,
    "one": 1, "two": 2, "three": 3, "four": 4, "five": 5, "six": 6, "seven": 7, "eight": 8, "nine": 9, "ten": 10, "eleven": 11, "twelve": 12,
    "thirteen": 13, "fourteen": 14, "fifteen": 15, "sixteen": 16, "seventeen": 17, "eighteen": 18, "nineteen": 19 };
var TENS = { "двадцать": 20, "двадцять": 20, "тридцать": 30, "тридцять": 30, "сорок": 40, "пятьдесят": 50, "п'ятдесят": 50,
    "twenty": 20, "thirty": 30, "forty": 40, "fifty": 50 };
var ORD = [["перв", "перш"], ["втор", "друг"], ["трет"], ["четв"], ["пят", "п'ят"], ["шест", "шост"], ["седьм", "сьом"], ["восьм"], ["девят", "дев'ят"],
    ["десят"], ["одиннадцат", "одинадцят"], ["двенадцат", "дванадцят"]];
var GEN = { "пяти": 5, "п'яти": 5, "десяти": 10, "пятнадцати": 15, "п'ятнадцяти": 15, "двадцати": 20, "двадцяти": 20, "четверти": 15, "чверті": 15 };
var SAME = { "післязавтра": "послезавтра", "сьогодні": "сегодня", "понеділок": "понедельник", "вівторок": "вторник", "середу": "среду", "четвер": "четверг",
    "п'ятницю": "пятницу", "суботу": "субботу", "неділю": "воскресенье" };
var PART = { "утра": "утра", "утром": "утра", "ранку": "утра", "вранці": "утра", "зранку": "утра", "morning": "утра",
    "дня": "дня", "днем": "дня", "днём": "дня", "вдень": "дня", "afternoon": "дня",
    "вечера": "вечера", "вечером": "вечера", "вечора": "вечера", "ввечері": "вечера", "увечері": "вечера", "evening": "вечера", "tonight": "вечера",
    "ночи": "ночи", "ночью": "ночи", "ночі": "ночи", "вночі": "ночи" };
var ALONE = { "утра": "9:00", "дня": "14:00", "вечера": "19:00", "ночи": "23:00" };

function number(t, i) {
    var w = t[i];
    if (w === undefined) return null;
    if (/^\d+([.,]\d+)?$/.test(w)) return { v: parseFloat(w.replace(",", ".")), n: 1 };
    if (TENS[w] !== undefined) {
        var u = UNIT[t[i + 1]];
        return u > 0 && u < 10 ? { v: TENS[w] + u, n: 2 } : { v: TENS[w], n: 1 };
    }
    return UNIT[w] !== undefined ? { v: UNIT[w], n: 1 } : null;
}

function ordinal(w) {
    if (!w || !/(ого|его|ої|ій|у|ю|а)$/.test(w)) return 0;
    var stem = w.replace(/(ьего|ьої|ого|его|ої|ій|у|ю|а)$/, "");
    for (var i = 0; i < ORD.length; i++)
        if (ORD[i].indexOf(stem) >= 0 || (i === 3 && /^четв[её]рт$/.test(stem))) return i + 1;
    return 0;
}

function two(n) { return (n < 10 ? "0" : "") + n; }

function clock(h, m, part) {
    if (part === "ночи" && h === 12) h = 0;
    else if ((part === "дня" || part === "вечера") && h < 12) h += 12;
    else if (part === "" && h > 0 && h < 8) h += 12;
    return h + ":" + two(m);
}

function normalize(raw) {
    var src = String(raw || "").replace(/[’ʼ`]/g, "'").replace(/[.,!?…;]+(?=\s|$)/g, "").split(/\s+/).filter(function (x) { return x !== ""; });
    var t = src.map(function (x) { return x.toLowerCase(); });
    var out = [], timed = false, i = 0;
    var early = "";
    var DAYS = /^(понедельник|понеділок|вторник|вівторок|сред[ау]|серед[ау]|четверг|четвер|пятниц[ау]|п'ятниц[яю]|суббот[ау]|субот[ау]|воскресенье|неділ[яю])$/;

    function dayOf(at) {
        var ten = TENS[t[at]] || 0, o = ordinal(t[at + (ten ? 1 : 0)]), len = ten ? 2 : 1;
        var v = o && o < 10 ? ten + o : !ten && o ? o : 0;
        if (!v && /^(двадцатого|двадцятого)$/.test(t[at] || "")) { v = 20; len = 1; }
        if (!v && /^(тридцатого|тридцятого)$/.test(t[at] || "")) { v = 30; len = 1; }
        if (!v && /^\d{1,2}$/.test(t[at] || "") && /^числ/.test(t[at + 1] || "")) v = +t[at];
        if (!v || v > 31) return null;
        if (/^числ/.test(t[at + len] || "")) len++;
        return { v: v, n: len, month: /^(январ|феврал|март|апрел|ма[йя]$|июн|июл|август|сентябр|октябр|ноябр|декабр)/.test(t[at + len] || "") };
    }

    function part(at) {
        var skip = (t[at] === "in" && t[at + 1] === "the") ? 2 : 0;
        return PART[t[at + skip]] ? { p: PART[t[at + skip]], n: skip + 1 } : { p: "", n: 0 };
    }
    function put(h, m, at) {
        var p = part(at);
        if (p.p === "") p.p = early;
        out.push("в " + clock(h, m, p.p));
        timed = true;
        i = at + p.n;
    }

    while (i < t.length) {
        var w = t[i], n, h;

        if (w === "через" || w === "in" || w === "за") {
            var u = t[i + 1];
            if (u === "полчаса" || u === "півгодини") { out.push("через полчаса"); timed = true; i += 2; continue; }
            if (u === "полтора" || u === "півтори") { out.push("через 1.5 часа"); timed = true; i += 3; continue; }
            n = number(t, i + 1);
            var at = i + 1 + (n ? n.n : (u === "a" || u === "an") ? 1 : 0);
            var unit = t[at] || "", k = n ? n.v : 1;
            var name = /^(минут|хвилин|minute|min$)/.test(unit) ? "минут" : /^(час|годин|hour)/.test(unit) ? "часа"
                : /^(день|дн|day)/.test(unit) ? "дней" : /^(недел|тижд|тижн|week)/.test(unit) ? "week" : "";
            if (name && (w !== "за" || n)) {
                out.push("через " + (name === "week" ? k * 7 + " дней" : k + " " + name));
                timed = true;
                i = at + 1;
                continue;
            }
        }

        if (w === "у" && DAYS.test(t[i + 1] || "")) { i++; continue; }
        var d = dayOf(i);
        if (d) {
            if (d.month) out.push(String(d.v));
            else {
                var now = new Date(), m0 = now.getMonth() + (d.v < now.getDate() ? 1 : 0);
                out.push(d.v + "." + (m0 % 12 + 1));
            }
            i += d.n;
            continue;
        }

        var lead = w === "в" || w === "у" || w === "о" || w === "об" || w === "на" || w === "at" ? 1 : 0;
        var a = i + lead;
        if (!timed) {
            var half = /^(половин[аеіу]|пів)$/.test(t[a]) ? 1 : 0;
            if (half) {
                var b = a + 1 + (t[a + 1] === "на" ? 1 : 0);
                h = ordinal(t[b]);
                if (h) { put(h === 1 ? 12 : h - 1, 30, b + 1); continue; }
            } else if (/^пол/.test(t[a] || "") && ordinal(t[a].slice(3))) {
                h = ordinal(t[a].slice(3));
                put(h === 1 ? 12 : h - 1, 30, a + 1);
                continue;
            }
            if (t[a] === "без") {
                var g = GEN[t[a + 1]] || (/^\d+$/.test(t[a + 1] || "") ? +t[a + 1] : 0);
                var hh = number(t, a + 2);
                if (g && hh && hh.v <= 24) { put(hh.v === 1 ? 12 : hh.v - 1, 60 - g, a + 2 + hh.n); continue; }
            }
            if (/^\d{1,2}:\d{2}$/.test(t[a] || "")) {
                var q = part(a + 1);
                if (q.p) { put(+t[a].split(":")[0], +t[a].split(":")[1], a + 1); continue; }
                out.push("в " + t[a]); timed = true; i = a + 1; continue;
            }
            if (t[a] === "полдень" || t[a] === "полудень" || t[a] === "noon") { out.push("в 12:00"); timed = true; i = a + 1; continue; }
            if (t[a] === "полночь" || t[a] === "опівночі" || t[a] === "midnight") { out.push("в 0:00"); timed = true; i = a + 1; continue; }
            if (lead) {
                h = w === "о" || w === "об" || w === "на" ? ordinal(t[a]) : 0;
                n = h ? { v: h, n: 1 } : w === "на" ? null : t[a] === "час" ? { v: 1, n: 1 } : number(t, a);
                if (n && n.v <= 24 && n.v % 1 === 0) {
                    var c = a + n.n;
                    if (/^(час|часа|часов|годині|година|o'clock)$/.test(t[c] || "")) c++;
                    var mm = number(t, c), min = 0;
                    if (mm && mm.v < 60 && mm.v >= 10) {
                        min = mm.v;
                        c += mm.n;
                        if (/^(минут|хвилин)/.test(t[c] || "")) c++;
                    }
                    if (n.v < 24 || min === 0) { put(n.v % 24, min, c); continue; }
                }
            }
            if (PART[w] && w !== "дня" && !/\d/.test(t.slice(i + 1).join(" ")) && !t.slice(i + 1).some(function (x, j) { return /^(в|о|об|at)$/.test(x) && (number(t, i + 2 + j) || ordinal(t[i + 2 + j])); })) {
                out.push("в " + ALONE[PART[w]]);
                timed = true;
                i++;
                continue;
            }
        }
        if (PART[w] && w !== "дня" && !timed) { early = PART[w]; i++; continue; }
        out.push(SAME[w] !== undefined ? SAME[w] : src[i]);
        i++;
    }
    return out.join(" ").replace(/\b(in the|на)$/i, "").trim();
}
