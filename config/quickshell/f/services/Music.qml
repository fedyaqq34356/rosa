pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property string bin: Quickshell.env("HOME") + "/.local/bin/rosa-music"
    readonly property string likesPath: Quickshell.env("HOME") + "/.local/share/rosa-music/likes.json"

    property var likes: []
    property var lists: []
    readonly property string listsPath: Quickshell.env("HOME") + "/.local/share/rosa-music/playlists.json"
    property var results: []
    property string asked: ""
    property bool searching: false

    readonly property bool ours: Media.has && Media.source === "Rosa Music"
    readonly property string currentId: {
        if (!root.ours || !Media.player.metadata)
            return "";
        const u = String(Media.player.metadata["xesam:url"] || "");
        const i = u.indexOf("v=");
        return i >= 0 ? u.slice(i + 2) : "";
    }

    readonly property var current: Media.has && Media.title !== ""
        ? ({ id: root.currentId, title: Media.title, artist: Media.artist, art: Media.art })
        : null

    function same(a, b) {
        if (!a || !b)
            return false;
        if (a.id && b.id)
            return a.id === b.id;
        return (a.title || "").toLowerCase() === (b.title || "").toLowerCase()
            && (a.artist || "").toLowerCase() === (b.artist || "").toLowerCase();
    }

    function isLiked(t) {
        if (!t)
            return false;
        for (const x of root.likes)
            if (root.same(x, t))
                return true;
        return false;
    }

    readonly property bool currentLiked: {
        root.likes;
        return root.isLiked(root.current);
    }

    signal liked(bool on)

    function toggleLike() {
        const t = root.current;
        if (!t)
            return;
        const on = !root.isLiked(t);
        if (on)
            root.likes = [Object.assign({ at: Math.floor(Date.now() / 1000) }, t)].concat(root.likes);
        else
            root.likes = root.likes.filter(x => !root.same(x, t));
        root.liked(on);
        root.settle();
        Quickshell.execDetached(root.ours
            ? [root.bin, "like"]
            : [root.bin, "like", JSON.stringify(t)]);
    }

    function play(t, fromLikes) {
        if (!t)
            return;
        Quickshell.execDetached([root.bin, fromLikes ? "likes" : "play", JSON.stringify(t)]);
    }

    function arts(rows) {
        const out = [];
        for (const x of rows) {
            if (x.art && out.indexOf(x.art) < 0)
                out.push(x.art);
            if (out.length === 4)
                break;
        }
        return out;
    }

    function listItem(pl) {
        return { kind: "list", name: pl.name, title: pl.name, count: pl.tracks.length, arts: root.arts(pl.tracks) };
    }

    function holds(pl, t) {
        return t !== null && pl.tracks.some(x => root.same(x, t));
    }

    function items(text) {
        const raw = text || "";
        const q = raw.trim();
        const low = q.toLowerCase();
        const cur = root.current;

        if (raw.startsWith("+")) {
            const name = q.slice(1).trim();
            const out = [];
            const hit = root.lists.find(pl => pl.name.toLowerCase() === name.toLowerCase());
            if (hit)
                out.push({ kind: "add", name: hit.name, fresh: false, count: hit.tracks.length, arts: root.arts(hit.tracks) });
            for (const pl of root.lists)
                if (pl !== hit && pl.name.toLowerCase().includes(name.toLowerCase()))
                    out.push({ kind: "add", name: pl.name, fresh: false, count: pl.tracks.length,
                               arts: root.arts(pl.tracks) });
            if (name !== "" && !hit)
                out.push({ kind: "add", name: name, fresh: true, count: 0, arts: [] });
            return out;
        }

        if (raw.startsWith("-")) {
            const name = q.slice(1).trim().toLowerCase();
            return root.lists
                .filter(pl => pl.name.toLowerCase().includes(name))
                .map(pl => ({ kind: root.holds(pl, cur) ? "remove" : "drop", name: pl.name,
                              count: pl.tracks.length, arts: root.arts(pl.tracks) }));
        }

        if (q === "") {
            const out = [];
            if (root.likes.length > 0)
                out.push({ kind: "list", name: "\u2665", title: "Liked", liked: true,
                           count: root.likes.length, arts: root.arts(root.likes) });
            for (const pl of root.lists)
                out.push(root.listItem(pl));
            for (const t of root.likes.slice(0, 40))
                out.push(Object.assign({ kind: "track", fromLikes: true }, t));
            return out;
        }

        const out = [];
        for (const pl of root.lists)
            if (pl.name.toLowerCase().includes(low))
                out.push(root.listItem(pl));
        for (const t of root.results)
            out.push(Object.assign({ kind: "track" }, t));
        return out;
    }

    function run(item) {
        if (!item)
            return;
        const cur = root.current;
        if (item.kind === "list")
            Quickshell.execDetached([root.bin, "list", item.name]);
        else if (item.kind === "add" && cur)
            Quickshell.execDetached(root.ours ? [root.bin, "add", item.name]
                                              : [root.bin, "add", item.name, JSON.stringify(cur)]);
        else if (item.kind === "remove" && cur)
            Quickshell.execDetached([root.bin, "remove", item.name, JSON.stringify(cur)]);
        else if (item.kind === "drop")
            Quickshell.execDetached([root.bin, "drop", item.name]);
        else if (item.kind === "track" && item.fromLikes)
            Quickshell.execDetached([root.bin, "list", "\u2665", JSON.stringify(item)]);
        else if (item.kind === "track")
            root.play(item, false);
        root.settle();
    }

    function settle() {
        settleLater.restart();
    }

    Timer {
        id: settleLater
        interval: 900
        onTriggered: {
            listFile.reload();
            file.reload();
        }
    }

    function warm() {
        if (!pinger.running)
            pinger.running = true;
    }

    function search(q) {
        q = (q || "").trim();
        if (q.startsWith("+") || q.startsWith("-"))
            q = "";
        root.asked = q;
        if (q === "") {
            debounce.stop();
            root.results = [];
            root.searching = false;
            return;
        }
        root.searching = true;
        debounce.restart();
    }

    Timer {
        id: debounce
        interval: 240
        onTriggered: {
            finder.running = false;
            finder.q = root.asked;
            finder.command = [root.bin, "search", root.asked];
            finder.running = true;
        }
    }

    Process {
        id: finder
        property string q: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (finder.q !== root.asked)
                    return;
                try {
                    const r = JSON.parse(text);
                    root.results = r.tracks || [];
                } catch (e) {
                    root.results = [];
                }
                root.searching = false;
            }
        }
    }

    Process {
        id: pinger
        command: [root.bin, "ping"]
    }

    FileView {
        id: listFile
        path: root.listsPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.lists = JSON.parse(listFile.text()) || [];
            } catch (e) {}
        }
        onLoadFailed: root.lists = []
    }

    FileView {
        id: file
        path: root.likesPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.likes = JSON.parse(file.text()) || [];
            } catch (e) {}
        }
        onLoadFailed: root.likes = []
    }
}
