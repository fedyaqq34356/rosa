pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    readonly property string tool: Quickshell.env("SDDM_ROTATE") || "/usr/local/bin/sddm-rotate"
    readonly property string themeDir: (Quickshell.env("SDDM_THEMES") || "/usr/share/sddm/themes") + "/"

    readonly property var names: ({
        "pixel-munchlax": "Pixel · Munchlax",
        "pixel-rainyroom": "Pixel · Rainy Room",
        "pixel-sakura": "Pixel · Sakura",
        "pixel-waterfall": "Pixel · Waterfall",
        "enfield": "Enfield",
        "sword": "Sword",
        "forest": "Forest",
        "field": "Field",
        "nothing": "Nothing",
        "windows_7": "Windows 7",
        "ninja_gaiden": "Ninja Gaiden",
        "clockwork-orbital": "Clockwork · Orbital",
        "clockwork-neo-orbital": "Clockwork · Neo Orbital",
        "clockwork-tape": "Clockwork · Tape",
        "nier-automata": "NieR: Automata",
        "minecraft": "Minecraft",
        "wuwa": "Wuthering Waves",
        "island": "Island · rosa",
        "dog-samurai": "Dog Samurai",
        "f": "f"
    })

    property var installed: []
    property string current: ""

    readonly property bool ready: root.installed.length > 0
    readonly property bool rotate: adapter.rotate
    readonly property string mode: adapter.mode
    readonly property string single: adapter.single
    readonly property var pool: adapter.pool

    function label(id) {
        return root.names[id] || id;
    }

    function preview(id) {
        return "file://" + root.themeDir + id + "/preview.jpg";
    }

    function inPool(id) {
        return root.pool.indexOf(id) >= 0;
    }

    function setRotate(value) {
        adapter.rotate = value;
        root.save();
    }

    function setMode(value) {
        adapter.mode = value;
        root.save();
    }

    function choose(id) {
        adapter.single = id;
        root.save();
    }

    function togglePool(id) {
        const next = root.pool.slice();
        const i = next.indexOf(id);
        if (i >= 0) {
            if (next.length === 1)
                return;
            next.splice(i, 1);
        } else {
            next.push(id);
        }
        adapter.pool = next;
        root.save();
    }

    signal previewOpened()
    signal previewClosed()

    function show(id) {
        if (previewer.running)
            return;
        root.previewOpened();
        previewer.command = ["sh", "-c", "sleep 0.35; exec \"$0\" preview \"$1\"", root.tool, id];
        previewer.running = true;
    }

    function refresh() {
        lister.running = true;
        reader.running = true;
    }

    function save() {
        view.writeAdapter();
        applier.running = false;
        applier.running = true;
    }

    Component.onCompleted: root.refresh()

    FileView {
        id: view

        path: Quickshell.env("HOME") + "/.config/f-sddm/login.json"
        watchChanges: true
        onFileChanged: view.reload()
        onLoadFailed: (error) => {
            if (error === FileViewError.FileNotFound)
                view.writeAdapter();
        }

        JsonAdapter {
            id: adapter

            property bool rotate: true
            property string mode: "cycle"
            property string single: "pixel-sakura"
            property var pool: ["island", "pixel-munchlax", "pixel-rainyroom", "pixel-sakura",
                "pixel-waterfall", "enfield", "sword", "forest", "field", "nothing",
                "windows_7", "ninja_gaiden", "clockwork-orbital", "nier-automata",
                "minecraft", "wuwa"]
        }
    }

    Process {
        id: lister
        command: [root.tool, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const all = this.text.split("\n").filter((s) => s !== "");
                root.installed = all.filter((s) => s === "island").concat(all.filter((s) => s !== "island"));
            }
        }
    }

    Process {
        id: reader
        command: [root.tool, "current"]
        stdout: StdioCollector {
            onStreamFinished: root.current = this.text.trim()
        }
    }

    Process {
        id: previewer
        onExited: root.previewClosed()
    }

    Process {
        id: applier
        command: ["sh", "-c", "sleep 0.2; exec \"$0\" apply", root.tool]
        onExited: reader.running = true
    }
}
