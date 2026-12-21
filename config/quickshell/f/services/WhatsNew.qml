pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string path:
        (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/f/whatsnew.json"

    property bool pending: false
    property string title: ""
    property string date: ""
    property string music: ""
    property string chapter: ""
    signal chapterPlay(string version)
    readonly property string readPath: root.path.replace("whatsnew.json", "chapters-read.json")
    property var cues: null
    property string raw: ""
    property var items: []
    property var releases: []
    readonly property int maxReleases: 4
    readonly property int maxItems: 16

    signal play()

    function pick(o) {
        if (!o) return "";
        if (typeof o === "string") return o;
        return o[Prefs.language] || o.en || o.ru || "";
    }

    function take(raw) {
        let d;
        try { d = JSON.parse(raw); } catch (e) { return false; }
        const rels = Array.isArray(d.releases) && d.releases.length ? d.releases : [d];
        const first = rels[0] && rels[0].items && rels[0].items[0];
        root.chapter = first && first.chapter && /^[0-9.]+$/.test(first.chapter) ? first.chapter : "";
        const out = [];
        const meta = [];
        let extra = 0;
        for (const rel of rels) {
            const items = [];
            for (const it of (rel.items || [])) {
                const t = root.pick(it.t !== undefined ? it.t : it);
                if (!t) continue;
                let v = it.video || "";
                if (v && v[0] === "/") v = "file://" + v;
                items.push({ g: it.g || "󰄬", t: t, video: v });
            }
            if (!items.length) continue;
            if (meta.length >= root.maxReleases
                    || (meta.length > 0 && out.length + Math.min(items.length, 8) > root.maxItems)) {
                extra++;
                continue;
            }
            meta.push({ title: root.pick(rel.title), date: rel.date || "" });
            for (const it of items.slice(0, meta.length === 1 ? 24 : 8)) {
                it.rel = meta.length - 1;
                out.push(it);
            }
        }
        if (!out.length) return false;
        if (extra > 0)
            out.push({ g: "󰋚", t: I18n.t("fresh.more").replace("%1", extra), video: "", rel: meta.length - 1 });
        root.items = out;
        root.releases = meta;
        root.title = meta[0].title;
        root.date = meta[0].date;
        const m = rels[0].music || "";
        root.music = m ? (m[0] === "/" ? "file://" + m : m) : "";
        const q = rels[0].cues;
        root.cues = q && q.cues && q.cues.length && q.beat > 0 ? q : null;
        return true;
    }

    function seen() {
        root.pending = false;
        Quickshell.execDetached(["sh", "-c", '[ "$(cat "$2")" = "$1" ] && rm -f "$2"', "sh", root.raw.replace(/\n+$/, ""), root.path]);
    }

    function demo() {
        root.take(JSON.stringify({ releases: [{
            date: "2026-12-09",
            title: { ru: "Змейка", en: "Snake" },
            items: [
                { g: "󱔎", ru: "Змейка на столе и игра по Super+Alt+S", en: "A desk snake and a game on Super+Alt+S" }
            ] }, {
            date: "2026-12-03",
            items: [
                { g: "󰝚", ru: "Прогресс трека идёт живой волной и замирает на паузе",
                          en: "Track progress flows as a living wave and settles on pause" },
                { g: "󰍹", ru: "Рабочие столы перетекают каплей",
                          en: "Workspaces flow like a liquid drop" },
                { g: "󰹑", ru: "Можно не сохранять скриншоты на диск",
                          en: "Screenshots can stay in the clipboard only" },
                { g: "󰔟", ru: "Кольца таймера дышат волной",
                          en: "Timer rings breathe with a wave" }
            ] }]
        }));
        root.play();
    }

    FileView {
        id: file
        path: root.path
        printErrors: false
        onLoaded: {
            if (root.pending)
                return;
            const raw = file.text();
            if (root.take(raw)) {
                root.raw = raw;
                root.pending = true;
            }
        }
    }

    Timer {
        interval: 15000
        repeat: true
        running: !root.pending
        onTriggered: file.reload()
    }

    IpcHandler {
        target: "whatsNew"
        function demo(): void { root.demo(); }
        function check(): void { file.reload(); }
        function chapter(version: string): void { root.chapterPlay(version); }
    }
}
