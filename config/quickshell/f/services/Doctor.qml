pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root
    readonly property string tool: (Quickshell.env("ROSA_TOOLS") || Quickshell.env("HOME") + "/.config/hypr/scripts/tools") + "/rosa-doctor"
    property var found: []
    property int seen: 0
    property bool done: false
    property bool broken: false
    readonly property bool busy: run.running
    readonly property var sick: root.found.filter(o => !o.ok)

    function check() {
        if (run.running) return;
        root.found = []; root.seen = 0; root.done = false; root.broken = false;
        run.running = true;
    }
    function mend(o) {
        if (!o.fix) return;
        Quickshell.execDetached(["kitty", "--hold", "-e", "sh", "-c", 'echo "$ $1"; exec sh -c "$1"', "sh", o.fix]);
    }
    Process {
        id: run
        command: [root.tool]
        stdout: SplitParser {
            onRead: line => {
                try { const o = JSON.parse(line); if (o.id) { root.found = root.found.concat([o]); root.seen++; } } catch (e) {}
            }
        }
        onRunningChanged: if (!running) { root.done = true; root.broken = root.seen === 0; }
    }
}
