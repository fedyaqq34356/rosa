pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root
    readonly property string tool: (Quickshell.env("ROSA_TOOLS") || Quickshell.env("HOME") + "/.config/hypr/scripts/tools") + "/rosa-seen"
    property bool armed: false
    property bool open: false
    property bool gone: false
    property bool shown: false
    property string words: ""
    property var hits: []
    property bool asked: false

    Process {
        running: root.armed && Prefs.seen && !root.gone && !Stage.gaming && (!Power.present || Power.plugged) && !IslandBus.locked && !Veil.sharing
        command: [root.tool, "watch"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const o = JSON.parse(line);
                    if (o.error !== "missing") return;
                    root.gone = true;
                    IslandBus.failed("󰧑", I18n.t("seen.missing").replace("%1", o.need));
                } catch (e) {}
            }
        }
    }
    function toggle() {
        if (root.open) { root.open = false; return; }
        if (IslandBus.locked) return;
        if (!Prefs.seen) { IslandBus.failed("󰧑", I18n.t("seen.off")); return; }
        root.words = ""; root.hits = []; root.asked = false;
        root.open = true;
    }
    onWordsChanged: { root.asked = false; type.restart(); }
    Timer {
        id: type
        interval: 180
        onTriggered: {
            find.running = false;
            find.asks = "";
            if (root.words.trim().length < 2) { root.hits = []; return; }
            find.asks = root.words;
            find.command = [root.tool, "find", "--"].concat(root.words.trim().split(/\s+/));
            find.running = true;
        }
    }
    Process {
        id: find
        property var got: []
        property string asks: ""
        stdout: SplitParser { onRead: line => { try { const o = JSON.parse(line); if (o.id) find.got.push(o); } catch (e) {} } }
        onStarted: find.got = []
        onExited: code => { if (code === 15 || find.asks !== root.words) return; root.hits = find.got; root.asked = true; }
    }
    function forget() {
        Quickshell.execDetached([root.tool, "wipe"]);
        root.hits = [];
        IslandBus.finished("󰧑", I18n.t("seen.gone"));
    }
}
