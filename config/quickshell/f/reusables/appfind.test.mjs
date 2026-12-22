import { test } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";

const src = readFileSync(new URL("./appfind.js", import.meta.url), "utf8");
const { find, remember, recall, mark, normalize } = new Function(
    src.replace(/^\.pragma library/, "") + "\nreturn { find, remember, recall, mark, normalize };")();

const app = (name, generic, categories, keywords, exec, comment) => ({
    id: name.toLowerCase().replace(/ /g, "-"), name, generic: generic || "", comment: comment || "",
    keywords: keywords || [], categories: categories || [], exec: exec || ""
});

const apps = [
    app("Firefox", "Web Browser", ["Network", "WebBrowser"], ["web"], "firefox %u"),
    app("Telegram", "", ["Chat", "InstantMessaging"], ["tg", "chat"], "Telegram -- %U"),
    app("Visual Studio Code", "Text Editor", ["TextEditor", "IDE"], [], "code %F"),
    app("GNU Image Manipulation Program", "Image Editor", ["Graphics", "2DGraphics", "RasterGraphics"], ["GIMP"], "gimp-3.2 %U"),
    app("Spotify", "Music Player", ["Audio", "Music", "Player"], [], "env A=1 spotify --uri=%u"),
    app("Foot", "Terminal", ["System", "TerminalEmulator"], ["shell"], "foot"),
    app("Thunar File Manager", "File Manager", ["FileManager"], [], "thunar %F"),
    app("LibreWolf", "Web Browser", ["Network", "WebBrowser"], [], "/usr/lib/librewolf/librewolf %u"),
    app("Octopi", "Add/Remove Software", ["System"], [], "/usr/bin/octopi", "Frontend for pacman")
];

const names = (q, memory, use) => find(q, apps, memory || {}, use).map(r => apps[r.i].name);
const first = (q, memory, use) => names(q, memory, use)[0];

test("layout conversion", () => {
    assert.equal(first("ашкуащч"), "Firefox");
    assert.equal(first("еуду"), "Telegram");
    assert.ok(["Firefox", "LibreWolf"].includes(first(",hfepth")));
    assert.ok(names(",hfepth").includes("LibreWolf"));
});

test("abbreviations and aliases", () => {
    assert.equal(first("vsc"), "Visual Studio Code");
    assert.equal(first("tg"), "Telegram");
    assert.equal(first("ff"), "Firefox");
    assert.equal(first("frfx"), "Firefox");
    assert.equal(first("tlgr"), "Telegram");
    assert.equal(first("спотифай"), "Spotify");
});

test("meaning with prefixes in three languages", () => {
    assert.ok(["Firefox", "LibreWolf"].includes(first("брауз")));
    assert.equal(first("фото"), "GNU Image Manipulation Program");
    assert.equal(first("музыка"), "Spotify");
    assert.equal(first("музика"), "Spotify");
    assert.equal(first("терминал"), "Foot");
    assert.equal(first("файлы"), "Thunar File Manager");
    assert.equal(first("chat"), "Telegram");
});

test("typos, also over layout", () => {
    assert.equal(first("firfox"), "Firefox");
    assert.equal(first("telgeram"), "Telegram");
    assert.equal(first("ашкащч"), "Firefox");
    assert.deepEqual(names("fxr"), []);
});

test("firefox queries reach its fork when firefox is missing", () => {
    const fork = apps.filter(a => a.name !== "Firefox");
    for (const q of ["firefox", "ашкуащч", "firfox", "ff"])
        assert.equal(fork[find(q, fork, {}, null)[0].i].name, "LibreWolf", q);
});

test("tiers", () => {
    assert.equal(first("foot"), "Foot");
    assert.equal(first("wolf"), "LibreWolf");
    assert.deepEqual(names("pacman"), ["Octopi"]);
    assert.equal(first("fire"), "Firefox");
    const two = [app("Bravo Tele"), app("Telegram")];
    assert.equal(two[find("еуду", two, {}, null)[0].i].name, "Telegram");
    const lit = [app("Еуду"), app("Tele")];
    assert.equal(lit[find("еуду", lit, {}, null)[0].i].name, "Еуду");
});

test("use breaks ties only inside a tier", () => {
    assert.equal(first("браузер", {}, id => id === "librewolf" ? 9 : 0), "LibreWolf");
    assert.equal(first("fire", {}, id => id === "librewolf" ? 1e9 : 0), "Firefox");
});

test("short queries give no noise", () => {
    assert.deepEqual(names("t").sort(), ["Telegram", "Thunar File Manager"]);
    assert.deepEqual(names("ee"), []);
    assert.deepEqual(names("ox"), []);
});

test("empty and garbage input", () => {
    assert.deepEqual(find("", apps, {}, null), []);
    assert.deepEqual(find("   ", apps, {}, null), []);
    assert.deepEqual(find(null, apps, null, null), []);
    assert.deepEqual(find("fire", null, {}, null), []);
    assert.deepEqual(names("zzzzqq"), []);
    for (const bad of [null, 5, "x", [], { ":fire": null }, { ":fire": { ":firefox": "no" } }])
        assert.equal(apps[find("fire", apps, bad, () => NaN)[0].i].name, "Firefox");
    assert.deepEqual(find("constructor", [{ id: "a" }], {}, null), []);
    assert.deepEqual(recall(null, "x", 0), []);
    assert.deepEqual(recall({}, "__proto__", 0), []);
    assert.deepEqual(remember(null, "", "a", 0), {});
    assert.deepEqual(remember(42, "a", null, 0), {});
    assert.equal(normalize("  Ёж   Ёлка "), "еж елка");
});

test("memory picks win", () => {
    const now = Date.now();
    const m = remember({}, "fire", "librewolf", now);
    assert.equal(first("fire", m), "Firefox");
    const n = remember({}, "brows", "octopi", now);
    assert.ok(!names("brows", n).includes("Octopi"));
    assert.equal(first("brows", remember(n, "brows", "octopi", now)), "Octopi");
    assert.equal(first("браузер", remember({}, " Браузер ", "librewolf", now)), "LibreWolf");
    assert.equal(first("t", remember({}, "t", "thunar-file-manager", now)), "Thunar File Manager");
});

test("memory decay, odd keys, cap, purity", () => {
    const day = 86400000;
    const a = remember({}, "q", "one", 0);
    const copy = JSON.stringify(a);
    const b = remember(a, "q", "two", 14 * day);
    assert.equal(JSON.stringify(a), copy);
    const r = recall(b, "q", 14 * day);
    assert.deepEqual(r.map(x => x.id), ["two", "one"]);
    assert.ok(Math.abs(r[1].w - 0.5) < 1e-9);
    assert.deepEqual(recall(b, "qq", 0), []);
    for (const k of ["constructor", "__proto__", "toString"]) {
        const m = JSON.parse(JSON.stringify(remember({}, k, k, 1)));
        assert.deepEqual(recall(m, k, 1), [{ id: k, w: 1 }]);
    }
    let m = {};
    for (let i = 0; i < 305; i++)
        m = remember(m, "query" + i, "a", i);
    assert.equal(Object.keys(m).length, 300);
    assert.deepEqual(recall(m, "query0", 400), []);
    assert.equal(recall(m, "query304", 400).length, 1);
});

test("mark", () => {
    assert.deepEqual(mark("fox", "Firefox"), [4, 3]);
    assert.deepEqual(mark("ашку", "Firefox"), [0, 4]);
    assert.deepEqual(mark("firfox", "Mozilla Firefox"), [8, 6]);
    assert.deepEqual(mark("telegarm", "Telegram"), [0, 8]);
    assert.equal(mark("zzzzqq", "Firefox"), null);
    assert.equal(mark("", "Firefox"), null);
    assert.equal(mark("a", null), null);
});

test("under 3 ms per key press for 200 apps", () => {
    const many = [];
    for (let i = 0; i < 200; i++) {
        const b = apps[i % apps.length];
        many.push(Object.assign({}, b, { id: b.id + i, name: b.name + " " + i, comment: "Some longer description of the application" }));
    }
    const queries = ["f", "fi", "firfox", "ашкуащч", "браузер", "telegarm x", "zzzzqqqq", ",hfepth"];
    for (let k = 0; k < 20; k++)
        for (const q of queries)
            find(q, many, {}, () => 1);
    for (const q of queries) {
        const start = performance.now();
        for (let k = 0; k < 20; k++)
            find(q, many, {}, () => 1);
        const ms = (performance.now() - start) / 20;
        assert.ok(ms < 3, q + " " + ms.toFixed(2) + " ms");
    }
});
