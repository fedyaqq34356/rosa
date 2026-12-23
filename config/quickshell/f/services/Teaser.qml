pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "root:/services"

Singleton {
    id: root

    property bool armed: false
    readonly property bool on: root.armed && Prefs.loaded && Prefs.teasers

    readonly property string home: Quickshell.env("HOME")
    property string base: ""
    property string reels: root.home + "/.local/share/rosa/teaser"
    property string marks: (Quickshell.env("XDG_STATE_HOME") || root.home + "/.local/state") + "/rosa-teaser"

    property string next: ""
    property var gone: ({})

    readonly property bool full: Hyprland.monitors.values.some(m => m && m.activeWorkspace && m.activeWorkspace.hasFullscreen)
    readonly property bool quiet: !IslandBus.locked && !Stage.gaming && !root.full && !Dnd.active && !Privacy.any
        && !WhatsNew.pending && !Night.busy && IslandBus.watch === 0
    readonly property bool shown: root.on && root.next !== "" && !root.playing && root.quiet

    Timer {
        interval: 180000
        repeat: true
        running: root.on
        onTriggered: { interval = 3600000; root.check(); }
    }
    function check() {
        if (!root.playing && !fetch.running)
            fetch.running = true;
    }
    Process {
        id: fetch
        command: ["sh", Quickshell.shellPath("teaser/fetch.sh"), root.reels, root.marks].concat(root.base !== "" ? [root.base] : [])
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if (root.playing || lines.indexOf("ok") === -1)
                    return;
                const hit = lines.find(l => l.startsWith("ready "));
                const id = hit && !root.gone[hit.slice(6)] ? hit.slice(6) : "";
                if (id === root.next)
                    return;
                root.next = id;
            }
        }
    }

    function mark(id) {
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && : > "$1/$2"', "sh", root.marks, id]);
    }
    function seen(id) {
        root.gone[id] = true;
        root.next = "";
        Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && : > "$1/$2"; rm -f "${3:?}/${2:?}.mp4"', "sh", root.marks, id, root.reels]);
    }
    function dismiss() {
        if (root.shown)
            root.seen(root.next);
    }

    property bool playing: false
    function open() {
        if (!root.shown)
            return;
        show.environment = {
            FILM_KIND: "teaser",
            FILM_VIDEO: root.reels + "/" + root.next + ".mp4",
            FILM_LANG: Prefs.language,
            FILM_SCREEN: Focus.screen ? Focus.screen.name : ""
        };
        root.playing = true;
        root.mark(root.next);
        IslandBus.watch += 1;
        show.running = true;
    }
    Process {
        id: show
        command: ["setsid", "-w", "quickshell", "-p", Quickshell.shellPath("film.qml")]
        onRunningChanged: {
            if (running || !root.playing)
                return;
            IslandBus.watch = Math.max(0, IslandBus.watch - 1);
            root.seen(root.next);
            root.playing = false;
        }
    }
}
