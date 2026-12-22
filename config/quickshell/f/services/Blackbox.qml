pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property bool on: false
    readonly property string flag: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/rosa/blackbox/enabled"

    function refresh() {
        if (!turn.running && !look.running)
            look.running = true;
    }
    function set(value) {
        if (turn.running)
            return;
        root.on = value;
        turn.command = ["sh", "-c", 'exec "$HOME/.local/bin/rosa-blackbox" "$1"', "sh", value ? "on" : "off"];
        turn.running = true;
    }

    Process {
        id: look
        running: true
        command: ["sh", "-c", '[ -e "$1" ] && echo on || echo off', "sh", root.flag]
        stdout: SplitParser { onRead: line => { if (!turn.running) root.on = line.trim() === "on"; } }
    }
    Process {
        id: turn
        onExited: root.refresh()
    }
}
