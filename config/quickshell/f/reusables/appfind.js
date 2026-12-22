.pragma library

const HALF_LIFE = 14 * 86400000;
const CAP = 300;

const US = "`qwertyuiop[]asdfghjkl;'zxcvbnm,./";
const RU = "ёйцукенгшщзхъфывапролджэячсмитьбю.";
const UA = "'йцукенгшщзхїфівапролджєячсмитьбю.";

function keyMap(from, to) {
    const m = Object.create(null);
    for (let i = 0; i < from.length; i++)
        m[from[i]] = to[i];
    return m;
}

const LAYOUTS = [keyMap(RU, US), keyMap(UA, US), keyMap(US, RU), keyMap(US, UA)];

const TIER = { memory: 10, exact: 9, prefix: 8, word: 7, abbr: 6, sub: 5, meaning: 4, meta: 3, typo: 2, comment: 1 };

const ALIASES = [
    ["ff firefox фаерфокс файрфокс", ["firefox", "librewolf"]],
    ["tg тг телега телеграм телеграмм", ["telegram"]],
    ["ds dc дс дискорд", ["discord"]],
    ["vsc vscode", ["visual studio code", "code - oss", "vscodium"]],
    ["chrome хром", ["google chrome", "chromium"]],
    ["спотифай спотік спотик", ["spotify"]],
    ["стим стім", ["steam"]],
    ["lo либреофис", ["libreoffice"]],
    ["word ворд", ["libreoffice writer"]],
    ["excel эксель ексель", ["libreoffice calc"]],
    ["powerpoint", ["libreoffice impress"]],
    ["qbit", ["qbittorrent"]],
    ["обс", ["obs studio"]],
    ["гимп", ["gnu image manipulation program", "gimp"]],
    ["блендер", ["blender"]],
    ["ютуб yt", ["youtube", "freetube"]]
].map(a => ({ keys: a[0].split(" "), names: a[1] }));

function group(words, cats, keys) {
    return { words: words.split(" "), cats: cats ? cats.split(" ") : [], keys: keys ? keys.split(" ") : [] };
}

const MEANINGS = [
    group("browser web internet браузер интернет інтернет веб", "webbrowser"),
    group("photo image picture фото фотки картинки изображения зображення світлини", "rastergraphics photography 2dgraphics viewer graphics", "photo image"),
    group("video movie видео відео кино кіно фильмы фільми", "video audiovideo", "video"),
    group("music song музыка музика песни пісні плеер плеєр", "music audio", "music"),
    group("terminal console shell терминал термінал консоль", "terminalemulator"),
    group("files folders explorer файлы файли папки проводник провідник", "filemanager"),
    group("editor notepad редактор блокнот текст", "texteditor wordprocessor"),
    group("code vsc vscode programming development код программирование програмування разработка розробка", "ide texteditor development"),
    group("mail email почта пошта", "email", "mail email"),
    group("chat messenger чат мессенджер месенджер переписка", "chat instantmessaging"),
    group("calculator calc калькулятор", "calculator", "calculator"),
    group("settings preferences config настройки налаштування параметры параметри", "settings desktopsettings hardwaresettings"),
    group("games игры ігри игра гра игрушки", "game"),
    group("office documents офис офіс документы документи", "office"),
    group("torrent торрент торент", "", "torrent bittorrent"),
    group("screenshot snapshot скриншот скрин скрін снимок знімок", "screenshot", "screenshot snapshot"),
    group("sound volume audio звук громкость гучність", "mixer audio audiovideo", "volume"),
    group("password passwords пароли паролі", "security", "password keyring")
];

const VOWELS = "aeiouyаеиоуыэюяіїє";

const cache = Object.create(null);

function normalize(s) {
    if (typeof s !== "string")
        return "";
    return s.toLowerCase().replace(/\s+/g, " ").trim().replace(/ё/g, "е");
}

function wordOffsets(raw) {
    const out = [];
    const sep = " -_.:()/+[]";
    let prev = " ";
    for (let i = 0; i < raw.length; i++) {
        const c = raw[i];
        if (sep.indexOf(c) < 0) {
            const camel = prev !== prev.toUpperCase() && c !== c.toLowerCase();
            if (sep.indexOf(prev) >= 0 || camel)
                out.push(i);
        }
        prev = c;
    }
    return out;
}

function splitWords(name, offs) {
    const out = [];
    for (let k = 0; k < offs.length; k++) {
        const end = k + 1 < offs.length ? offs[k + 1] : name.length;
        const w = name.slice(offs[k], end).replace(/[ \-_.:()\/+\[\]]+$/, "");
        out.push(w);
    }
    return out;
}

function execName(exec) {
    const parts = String(exec || "").split(" ");
    for (let i = 0; i < parts.length; i++) {
        const p = parts[i].replace(/"/g, "");
        if (!p || p[0] === "-" || p.indexOf("=") >= 0)
            continue;
        const base = p.slice(p.lastIndexOf("/") + 1).toLowerCase();
        if (base !== "env" && base !== "firejail")
            return base;
    }
    return "";
}

function lowerList(list) {
    const out = [];
    if (list)
        for (let i = 0; i < list.length; i++)
            out.push(normalize(String(list[i])));
    return out;
}

function prepare(app) {
    const sig = [app.name, app.generic, app.comment, app.exec, String(app.keywords), String(app.categories)].join("\n");
    const key = ":" + app.id;
    const hit = cache[key];
    if (hit && hit.sig === sig)
        return hit;
    const raw = String(app.name || "").replace(/\s+/g, " ").trim();
    const name = normalize(raw);
    const offs = wordOffsets(raw);
    const words = splitWords(name, offs);
    const generic = normalize(app.generic);
    const comment = normalize(app.comment);
    const p = {
        sig: sig,
        name: name,
        offs: offs,
        words: words,
        initials: words.map(w => w[0]).join(""),
        compact: name.replace(/ /g, ""),
        generic: generic,
        genericOffs: wordOffsets(generic),
        comment: comment,
        commentOffs: wordOffsets(comment),
        keywords: lowerList(app.keywords),
        categories: lowerList(app.categories),
        exec: execName(app.exec)
    };
    cache[key] = p;
    return p;
}

function convert(q, map) {
    let out = "";
    let changed = false;
    for (let i = 0; i < q.length; i++) {
        const c = map[q[i]];
        if (c !== undefined && c !== q[i]) {
            out += c;
            changed = true;
        } else {
            out += q[i];
        }
    }
    return changed ? out.replace(/ё/g, "е") : null;
}

function variants(q) {
    const out = [q];
    const cyr = /[а-яіїєґ]/.test(q);
    const from = cyr ? 0 : 2;
    for (let i = from; i < from + 2; i++) {
        const v = convert(q, LAYOUTS[i]);
        if (v !== null && out.indexOf(v) < 0)
            out.push(v);
    }
    return out;
}

function distance(a, b, max) {
    const n = a.length;
    const m = b.length;
    if (Math.abs(n - m) > max)
        return max + 1;
    let before = [];
    let prev = [];
    for (let j = 0; j <= m; j++)
        prev.push(j);
    for (let i = 1; i <= n; i++) {
        const cur = [i];
        let low = i;
        for (let j = 1; j <= m; j++) {
            let d = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
            if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1])
                d = Math.min(d, before[j - 2] + 1);
            cur.push(d);
            if (d < low)
                low = d;
        }
        if (low > max)
            return max + 1;
        before = prev;
        prev = cur;
    }
    return prev[m];
}

function maxEdits(q) {
    return q.length >= 7 ? 2 : q.length >= 4 ? 1 : 0;
}

function typoDistance(q, word, max) {
    let d = distance(q, word, max);
    if (d > 1 && word.length > q.length)
        d = Math.min(d, distance(q, word.slice(0, q.length), max));
    return d;
}

function skeleton(q, s) {
    if (q.length < 3 || s[0] !== q[0])
        return false;
    let last = 0;
    for (let i = 1; i < q.length; i++) {
        let j = last + 1;
        while (j < s.length && !(s[j] === q[i] && (j === last + 1 || VOWELS.indexOf(q[i]) < 0)))
            j++;
        if (j >= s.length)
            return false;
        last = j;
    }
    return last < q.length * 2 + 2;
}

function aliasHit(q, name) {
    for (let a = 0; a < ALIASES.length; a++) {
        const keys = ALIASES[a].keys;
        let found = false;
        for (let k = 0; k < keys.length && !found; k++)
            found = keys[k] === q || (q.length >= 4 && /[а-яіє]/.test(q) && keys[k].indexOf(q) === 0);
        if (!found)
            continue;
        const names = ALIASES[a].names;
        for (let n = 0; n < names.length; n++)
            if (name.indexOf(names[n]) === 0)
                return n;
    }
    return -1;
}

function aliasTypo(q, name, max) {
    let best = max + 1;
    for (let a = 0; a < ALIASES.length; a++) {
        if (!ALIASES[a].names.some(n => name.indexOf(n) === 0))
            continue;
        const keys = ALIASES[a].keys;
        for (let k = 0; k < keys.length; k++)
            if (keys[k].length >= 4)
                best = Math.min(best, distance(q, keys[k], max));
    }
    return best;
}

function meaningsFor(q) {
    if (q.length < 3)
        return [];
    return MEANINGS.filter(g => g.words.some(w => w.indexOf(q) === 0));
}

function meaningRank(p, groups) {
    let best = -1;
    for (let g = 0; g < groups.length; g++) {
        const cats = groups[g].cats;
        const keys = groups[g].keys;
        let rank = -1;
        for (let c = 0; c < cats.length && rank < 0; c++)
            if (p.categories.indexOf(cats[c]) >= 0)
                rank = c;
        for (let k = 0; k < keys.length && rank < 0; k++)
            if (p.keywords.indexOf(keys[k]) >= 0)
                rank = cats.length + k;
        if (rank >= 0 && (best < 0 || rank < best))
            best = rank;
    }
    return best;
}

function startsAt(s, offs, q) {
    for (let i = 0; i < offs.length; i++)
        if (s.startsWith(q, offs[i]))
            return true;
    return false;
}

function classify(q, p, groups) {
    if (p.name === q)
        return [TIER.exact, 0];
    if (p.name.startsWith(q))
        return [TIER.prefix, 0];
    if (startsAt(p.name, p.offs, q))
        return [TIER.word, 0];
    const alias = aliasHit(q, p.name);
    if (alias >= 0)
        return [TIER.abbr, alias];
    if (q.length >= 2 && p.initials.startsWith(q))
        return [TIER.abbr, 5];
    if (q.length < 3)
        return null;
    if (skeleton(q, p.compact))
        return [TIER.abbr, 10];
    if (p.name.indexOf(q) >= 0)
        return [TIER.sub, 0];
    const rank = meaningRank(p, groups);
    if (rank >= 0)
        return [TIER.meaning, rank];
    if (startsAt(p.generic, p.genericOffs, q))
        return [TIER.meta, 0];
    if (p.keywords.some(k => k.startsWith(q)))
        return [TIER.meta, 1];
    if (p.exec.startsWith(q))
        return [TIER.meta, 2];
    const max = maxEdits(q);
    if (max > 0) {
        let best = aliasTypo(q, p.name, max);
        for (let i = 0; i < p.words.length; i++)
            best = Math.min(best, typoDistance(q, p.words[i], max));
        if (q.indexOf(" ") >= 0)
            best = Math.min(best, typoDistance(q, p.name, max));
        if (best <= max)
            return [TIER.typo, best];
    }
    if (startsAt(p.comment, p.commentOffs, q))
        return [TIER.comment, 0];
    return null;
}

function own(o, k) {
    return o !== null && typeof o === "object" && Object.prototype.hasOwnProperty.call(o, k);
}

function decayed(e, now) {
    return e.n * Math.pow(0.5, Math.max(0, now - e.at) / HALF_LIFE);
}

function picks(memory, q) {
    const out = Object.create(null);
    const key = ":" + q;
    if (!own(memory, key))
        return out;
    const bucket = memory[key];
    if (bucket === null || typeof bucket !== "object")
        return out;
    for (const k in bucket) {
        const e = bucket[k];
        if (k[0] === ":" && own(bucket, k) && e && isFinite(e.n) && e.n > 0 && isFinite(e.at))
            out[k] = { n: e.n, at: e.at, c: isFinite(e.c) ? e.c : 1 };
    }
    return out;
}

function recall(memory, query, now) {
    const t = isFinite(now) && now !== null ? now : Date.now();
    const found = picks(memory, normalize(query));
    const out = [];
    for (const k in found)
        out.push({ id: k.slice(1), w: decayed(found[k], t) });
    return out.sort((a, b) => b.w - a.w || (a.id < b.id ? -1 : 1));
}

function newest(bucket) {
    let at = 0;
    for (const k in bucket)
        at = Math.max(at, bucket[k].at);
    return at;
}

function remember(memory, query, id, now) {
    const t = isFinite(now) && now !== null ? now : Date.now();
    const out = {};
    if (memory !== null && typeof memory === "object") {
        for (const key in memory) {
            if (key[0] !== ":" || !own(memory, key))
                continue;
            const found = picks(memory, key.slice(1));
            const bucket = {};
            let any = false;
            for (const k in found) {
                bucket[k] = found[k];
                any = true;
            }
            if (any)
                out[key] = bucket;
        }
    }
    const q = normalize(query);
    if (!q || typeof id !== "string" || !id)
        return out;
    const key = ":" + q;
    const bucket = own(out, key) ? out[key] : {};
    const k = ":" + id;
    const e = own(bucket, k) ? bucket[k] : null;
    bucket[k] = { n: (e ? decayed(e, t) : 0) + 1, at: t, c: (e ? e.c : 0) + 1 };
    out[key] = bucket;
    const keys = Object.keys(out);
    if (keys.length > CAP) {
        const ages = keys.filter(x => x !== key).map(x => ({ key: x, at: newest(out[x]) }));
        ages.sort((a, b) => a.at - b.at);
        for (let i = 0; i < keys.length - CAP; i++)
            delete out[ages[i].key];
    }
    return out;
}

function find(query, apps, memory, use) {
    const q = normalize(query);
    if (!q || !apps || !apps.length)
        return [];
    const now = Date.now();
    const remembered = picks(memory, q);
    const vs = variants(q);
    const groups = vs.map(meaningsFor);
    const rows = [];
    for (let i = 0; i < apps.length; i++) {
        const app = apps[i];
        if (!app)
            continue;
        const p = prepare(app);
        let tier = 0;
        let lit = 0;
        let sub = 0;
        for (let v = 0; v < vs.length; v++) {
            const hit = classify(vs[v], p, groups[v]);
            const literal = v === 0 ? 1 : 0;
            if (hit && (hit[0] > tier || (hit[0] === tier && literal === lit && hit[1] < sub))) {
                tier = hit[0];
                sub = hit[1];
                lit = literal;
            }
        }
        const e = remembered[":" + app.id];
        let order;
        if (e && (tier > 0 || e.c >= 2)) {
            tier = TIER.memory;
            order = Math.min(decayed(e, now), 99) * 100;
        } else if (tier > 0) {
            order = lit * 5000 + (49 - Math.min(sub, 49)) * 100;
        } else {
            continue;
        }
        const u = use ? Number(use(app.id)) : 0;
        const bonus = u > 0 ? 99 * u / (u + 1) : 0;
        rows.push({ i: i, score: tier * 10000 + order + bonus, name: p.name });
    }
    rows.sort((a, b) => b.score - a.score || a.name.length - b.name.length
        || (a.name < b.name ? -1 : a.name > b.name ? 1 : a.i - b.i));
    return rows.map(r => ({ i: r.i, score: r.score }));
}

function mark(query, name) {
    const q = normalize(query);
    if (!q || typeof name !== "string" || !name)
        return null;
    const low = name.toLowerCase().replace(/ё/g, "е");
    const offs = wordOffsets(name);
    const vs = variants(q);
    for (let v = 0; v < vs.length; v++) {
        const s = vs[v];
        let at = -1;
        for (let i = 0; i < offs.length && at < 0; i++)
            if (low.startsWith(s, offs[i]))
                at = offs[i];
        if (at < 0)
            at = low.indexOf(s);
        if (at >= 0)
            return [at, s.length];
    }
    const words = splitWords(low, offs);
    for (let v = 0; v < vs.length; v++) {
        const max = maxEdits(vs[v]);
        if (max === 0)
            continue;
        let best = max + 1;
        let span = null;
        for (let i = 0; i < words.length; i++) {
            const d = typoDistance(vs[v], words[i], max);
            if (d < best) {
                best = d;
                span = [offs[i], Math.min(vs[v].length, words[i].length)];
            }
        }
        if (span)
            return span;
    }
    return null;
}
