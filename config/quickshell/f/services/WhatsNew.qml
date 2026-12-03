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
    property var items: []

    signal play()

    function pick(o) {
        if (!o) return "";
        if (typeof o === "string") return o;
        return o[Prefs.language] || o.en || o.ru || "";
    }

    function take(raw) {
        let d;
        try { d = JSON.parse(raw); } catch (e) { return false; }
        const out = [];
        for (const it of (d.items || [])) {
            const t = root.pick(it.t !== undefined ? it.t : it);
            if (!t) continue;
            let v = it.video || "";
            if (v && v[0] === "/") v = "file://" + v;
            out.push({ g: it.g || "󰄬", t: t, video: v });
        }
        if (!out.length) return false;
        root.items = out.slice(0, 8);
        root.title = root.pick(d.title);
        root.date = d.date || "";
        root.music = d.music ? (d.music[0] === "/" ? "file://" + d.music : d.music) : "";
        return true;
    }

    function seen() {
        root.pending = false;
        Quickshell.execDetached(["rm", "-f", root.path]);
    }

    function demo() {
        root.take(JSON.stringify({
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
            ]
        }));
        root.play();
    }

    FileView {
        id: file
        path: root.path
        printErrors: false
        onLoaded: {
            if (root.take(file.text()))
                root.pending = true;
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
    }
}
