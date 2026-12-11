pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property bool shown: false
    property int count: 0
    property real bytes: 0
    property var recent: []
    property bool busy: false
    property bool loaded: false
    property bool demo: false

    property int lastCount: 0
    property real lastBytes: 0

    signal emptied(int count, real bytes)
    signal quick()

    readonly property string dir: Quickshell.env("F_TRASH_DIR") || (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/Trash"

    function size(b) {
        const ru = I18n.t("trash.units");
        const u = Array.isArray(ru) ? ru : ["B", "KB", "MB", "GB", "TB"];
        let v = b, i = 0;
        while (v >= 1024 && i < u.length - 1) { v /= 1024; i++; }
        const s = i === 0 ? Math.round(v) : v >= 100 ? Math.round(v) : v.toFixed(1);
        return String(s).replace(".", ",") + " " + u[i];
    }

    function kind(name) {
        const m = name.toLowerCase().match(/\.([a-z0-9]+)$/);
        const e = m ? m[1] : "";
        if (["png", "jpg", "jpeg", "webp", "gif", "bmp", "avif"].includes(e)) return "img";
        if (["mp4", "mkv", "webm", "mov", "avi"].includes(e)) return "vid";
        if (["mp3", "flac", "ogg", "wav", "m4a", "opus"].includes(e)) return "aud";
        if (["zip", "tar", "gz", "xz", "zst", "7z", "rar"].includes(e)) return "zip";
        if (["pdf", "doc", "docx", "odt", "txt", "md"].includes(e)) return "doc";
        if (["py", "js", "qml", "rs", "c", "cpp", "sh", "lua", "json", "html", "css"].includes(e)) return "code";
        return e === "" ? "dir" : "file";
    }

    function refresh() { scan.running = true; }

    Process {
        id: scan
        command: ["sh", "-c",
            "d=\"$1\"; n=$(ls -A \"$d/files\" 2>/dev/null | wc -l); " +
            "s=$(du -sb \"$d/files\" 2>/dev/null | cut -f1); [ \"$n\" = 0 ] && s=0; " +
            "echo \"$n ${s:-0}\"; ls -At \"$d/info\" 2>/dev/null | head -6",
            "sh", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n");
                const head = (lines[0] || "0 0").trim().split(" ");
                root.count = parseInt(head[0]) || 0;
                root.bytes = parseFloat(head[1]) || 0;
                const out = [];
                for (let i = 1; i < lines.length; i++) {
                    const l = lines[i].trim();
                    if (!l.endsWith(".trashinfo"))
                        continue;
                    const name = l.slice(0, -10);
                    out.push({ name: name, path: root.dir + "/files/" + name, kind: root.kind(name) });
                }
                root.recent = out;
                root.loaded = true;
            }
        }
    }

    Process {
        id: wipe
        command: ["gio", "trash", "--empty"]
        onExited: {
            root.busy = false;
            root.emptied(root.lastCount, root.lastBytes);
            root.refresh();
        }
    }

    function empty() {
        const demo = root.demo;
        if (root.busy)
            return false;
        root.lastCount = root.count;
        root.lastBytes = root.bytes;
        if (demo) {
            fake.restart();
            return true;
        }
        if (root.count === 0)
            return false;
        root.busy = true;
        wipe.running = true;
        return true;
    }

    Timer {
        id: fake
        interval: 600
        onTriggered: {
            root.emptied(root.lastCount, root.lastBytes);
            root.count = 0;
            root.bytes = 0;
            root.recent = [];
        }
    }

    onShownChanged: if (root.shown) root.refresh()
    Component.onCompleted: root.refresh()
}
