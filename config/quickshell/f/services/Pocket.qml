pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var items: []
    property bool shown: false
    property bool dragIn: false
    property bool dragOut: false
    property int fresh: -1

    readonly property int count: root.items.length
    readonly property string statePath: Quickshell.statePath("pocket.json")

    readonly property var imageExt: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "avif", "svg"]

    function ext(path) {
        const n = path.split("/").pop();
        const i = n.lastIndexOf(".");
        return i > 0 ? n.slice(i + 1).toLowerCase() : "";
    }

    function isImage(path) { return root.imageExt.indexOf(root.ext(path)) >= 0; }

    function glyph(path) {
        const e = root.ext(path);
        if (root.isImage(path)) return "󰋩";
        if (["mp4", "mkv", "webm", "mov", "avi"].indexOf(e) >= 0) return "󰈫";
        if (["mp3", "flac", "ogg", "wav", "m4a", "opus"].indexOf(e) >= 0) return "󰈣";
        if (["zip", "tar", "gz", "xz", "zst", "7z", "rar"].indexOf(e) >= 0) return "󰗄";
        if (e === "pdf") return "󰈦";
        if (["doc", "docx", "odt", "txt", "md", "rtf"].indexOf(e) >= 0) return "󰈙";
        if (["py", "js", "ts", "qml", "rs", "c", "cpp", "h", "go", "java", "kt", "lua", "sh", "json", "html", "css"].indexOf(e) >= 0) return "󰅩";
        if (["deb", "rpm", "appimage", "exe", "iso", "apk"].indexOf(e) >= 0) return "󰏗";
        if (e === "") return "󰉋";
        return "󰈔";
    }

    function hue(path) {
        const e = root.ext(path);
        if (root.isImage(path)) return "#7fb7ff";
        if (["mp4", "mkv", "webm", "mov", "avi"].indexOf(e) >= 0) return "#ff7a90";
        if (["mp3", "flac", "ogg", "wav", "m4a", "opus"].indexOf(e) >= 0) return "#c792ff";
        if (["zip", "tar", "gz", "xz", "zst", "7z", "rar"].indexOf(e) >= 0) return "#ffc46b";
        if (e === "pdf") return "#ff6b5e";
        if (e === "") return "#8fd3a8";
        return "#9fb2c8";
    }

    function uri(path) {
        return "file://" + path.split("/").map(s => encodeURIComponent(s)).join("/");
    }

    function add(urls) {
        const next = root.items.slice();
        let added = -1;
        for (const u of urls || []) {
            let s = u.toString();
            if (!s.startsWith("file://"))
                continue;
            s = decodeURIComponent(s.slice(7));
            if (s.length > 1 && s.endsWith("/"))
                s = s.slice(0, -1);
            if (s === "" || s === "/")
                continue;
            const have = next.findIndex(x => x.path === s);
            if (have >= 0)
                next.splice(have, 1);
            next.push({ path: s, name: s.split("/").pop(), at: Date.now() });
            added = next.length - 1;
        }
        if (added < 0)
            return false;
        while (next.length > 12)
            next.shift();
        root.items = next;
        root.fresh = Math.min(added, next.length - 1);
        root.save();
        return true;
    }

    function remove(path) {
        root.items = root.items.filter(x => x.path !== path);
        root.fresh = -1;
        root.save();
    }

    function clear() {
        root.items = [];
        root.fresh = -1;
        root.save();
    }

    function toggle() { root.shown = !root.shown; }

    function save() { store.setText(JSON.stringify(root.items)); }

    FileView {
        id: store
        path: root.statePath
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const v = JSON.parse(store.text());
                if (Array.isArray(v))
                    root.items = v.filter(x => x && typeof x.path === "string" && x.path !== "");
            } catch (e) {}
        }
    }
}
