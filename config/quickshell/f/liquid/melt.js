.pragma library

const EN = "`qwertyuiop[]asdfghjkl;'zxcvbnm,./~QWERTYUIOP{}ASDFGHJKL:\"ZXCVBNM<>?@#$^&";
const RU = "ёйцукенгшщзхъфывапролджэячсмитьбю.ЁЙЦУКЕНГШЩЗХЪФЫВАПРОЛДЖЭЯЧСМИТЬБЮ,\"№;:?";

function swap(text) {
    const lat = (text.match(/[a-z]/gi) || []).length;
    const cyr = (text.match(/[а-яёіїєґ]/gi) || []).length;
    if (lat + cyr < 2)
        return "";
    const toRu = lat >= cyr;
    const a = toRu ? EN : RU, b = toRu ? RU : EN;
    let out = "";
    for (const ch of text) {
        const i = a.indexOf(ch);
        if (i !== -1) { out += b[i]; continue; }
        const j = !toRu ? "іїєґІЇЄҐ".indexOf(ch) : -1;
        out += j !== -1 ? "s]'\\S}\"|"[j] : ch;
    }
    return out;
}

function cyrillic(text) {
    return (text.match(/[а-яёіїєґ]/gi) || []).length > (text.match(/[a-z]/gi) || []).length;
}

function layout(s, wide) {
    const parts = s.match(/"(?:[^"\\]|\\.)*"|[\[\]{},:]|[^\s\[\]{},:"]+/g) || [];
    let out = "", deep = 0;
    const line = () => wide ? "\n" + "  ".repeat(deep) : "";
    parts.forEach((p, i) => {
        if (p === "{" || p === "[") {
            deep += 1;
            out += p + (/^[\]}]$/.test(parts[i + 1]) ? "" : line());
        } else if (p === "}" || p === "]") {
            deep -= 1;
            out += (/^[\[{]$/.test(parts[i - 1]) ? "" : line()) + p;
        } else if (p === ",") {
            out += p + line();
        } else {
            out += p === ":" && wide ? ": " : p;
        }
    });
    return out;
}

function secret(text) {
    const t = text.trim();
    if (/-----BEGIN /.test(t) || !/\s/.test(t) && !/^[a-zа-яёіїєґ'’-]+[.!?…]*$/i.test(t))
        return true;
    return t.split(/\s+/).some(w => w.length >= 16 && /\d/.test(w) && /[a-z]/i.test(w));
}

function pretty(text) {
    const s = text.trim();
    if (!/^[\[{]/.test(s))
        return "";
    try {
        JSON.parse(s);
        const tidy = layout(s, true);
        return tidy === s ? layout(s, false) : tidy;
    } catch (e) {
        return "";
    }
}

const JUNK = /^(utm_.*|fbclid|gclid|gclsrc|dclid|yclid|msclkid|igshid|igsh|mc_cid|mc_eid|_ga|_gl|_hsenc|_hsmi|si|spm|scm|ref_src|ref_url|feature|vero_id|wickedid|ttclid|twclid|srsltid|share_id|ved|ei|sca_esv|from_source|pvid|algo_.*|trk|trackingId)$/i;

function cleanUrl(url) {
    const m = /^(https?:\/\/[^\s?#]+)(\?[^\s#]*)?(#\S*)?$/.exec(url);
    if (!m)
        return url;
    let base = m[1];
    const hash = m[3] && !/^#:~:text=/.test(m[3]) ? m[3] : "";
    const host = (/^https?:\/\/([^\/:]+)/.exec(base) || ["", ""])[1].replace(/^www\./, "");
    if (/(^|\.)aliexpress\./.test(host) || /(^|\.)amazon\./.test(host)) {
        const dp = /\/dp\/[A-Z0-9]{10}/.exec(base);
        return (dp ? base.slice(0, base.indexOf("/", 8)) + dp[0] : base) + hash;
    }
    const keep = (m[2] || "").slice(1).split("&").filter(p => p !== "" && !JUNK.test(p.split("=")[0]));
    return base + (keep.length > 0 ? "?" + keep.join("&") : "") + hash;
}

function clean(text) {
    if (!/https?:\/\//.test(text))
        return "";
    const out = text.replace(/https?:\/\/[^\s<>"']+/g, u => {
        const tail = (/[).,;!]+$/.exec(u) || [""])[0];
        return cleanUrl(u.slice(0, u.length - tail.length)) + tail;
    });
    return out === text ? "" : out;
}

function toNumber(raw) {
    let s = raw.replace(/[\s\u00a0\u202f']/g, "");
    const comma = s.lastIndexOf(","), dot = s.lastIndexOf(".");
    if (comma !== -1 && dot !== -1) {
        s = comma > dot ? s.replace(/\./g, "").replace(",", ".") : s.replace(/,/g, "");
    } else if (comma !== -1) {
        s = /^-?\d{1,3}(,\d{3})+$/.test(s) && s.split(",").length > 2 ? s.replace(/,/g, "") : s.replace(",", ".");
    } else if ((s.match(/\./g) || []).length > 1) {
        s = s.replace(/\./g, "");
    }
    return Number(s);
}

function sum(text) {
    if (/https?:\/\//.test(text) || /^[\s]*[\[{]/.test(text))
        return "";
    const plain = text.replace(/\+\d[\d\s()-]{7,}/g, " ");
    const re = /(^|[^\wа-яіїє.,:\/-])([-−]?\d{1,3}(?:[ \u00a0\u202f']\d{3})+(?:[.,]\d+)?(?![\w:\/])|[-−]?\d+(?:[.,]\d+)*(?![\w:\/]|[.,-]\d))/gi;
    const found = [];
    for (let m = re.exec(plain); m !== null; m = re.exec(plain))
        found.push(m[2]);
    const list = found.map(v => toNumber(v.replace("−", "-"))).filter(v => isFinite(v));
    if (list.length < 2)
        return "";
    const digits = Math.min(6, Math.max(...list.map(v => (String(v).split(".")[1] || "").length)));
    return String(Number(list.reduce((a, b) => a + b, 0).toFixed(digits)));
}

function kinds(text) {
    const list = [{ id: "same", text: text }];
    const add = (id, t) => { if (t !== "" && t !== text && !list.some(o => o.text === t)) list.push({ id: id, text: t }); };
    if (text.length > 40000)
        return list;
    const link = /^\s*https?:\/\/\S+\s*$/.test(text);
    add("clean", clean(text));
    add("json", pretty(text));
    add("sum", sum(text));
    if (!link && !list.some(o => o.id === "json")) {
        add("swap", swap(text));
        if (/[a-zа-яёіїєґ]{2}/i.test(text) && !secret(text))
            list.push({ id: "tr", text: "" });
    }
    return list;
}
