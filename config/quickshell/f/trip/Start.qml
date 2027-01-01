import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "root:/services"

Scope {
    id: root
    readonly property string marks: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/rosa-trip"
    property real freeAt: Date.now()
    property bool due: false
    property int tries: 0
    property real until: 0
    property real retryAt: 0
    readonly property bool quiet: Night.loaded && Night.quiet && (Night.back === null || Night.backUntil === 0) && !Teaser.playing && !away.isIdle

    Process {
        running: true
        command: ["sh", "-c", 'mkdir -p "$1" && cd "$1" || exit 0; [ -e done ] && exit 0; now=$(cat /proc/sys/kernel/random/boot_id) || exit 0;'
            + ' old=$(cat boot 2>/dev/null); [ "$old" = "$now" ] && exit 0; echo "$now" > boot; [ -n "$old" ] || exit 0;'
            + ' n=$(cat tries 2>/dev/null); n=$((${n:-0} + 1)); echo "$n" > tries; [ "$n" -le 20 ] || exit 0; echo "due $n"', "sh", root.marks]
        stdout: SplitParser {
            onRead: line => {
                const p = line.split(" ");
                if (p[0] !== "due")
                    return;
                root.tries = Number(p[1]);
                root.until = Date.now() + 300000;
                root.due = true;
            }
        }
    }
    IdleMonitor { id: away; enabled: root.due; timeout: 45; respectInhibitors: false }
    Timer {
        interval: 500
        repeat: true
        running: root.due
        onTriggered: {
            const now = Date.now();
            if (IslandBus.locked) {
                root.until = now + 300000;
                root.freeAt = now;
            } else if (now > root.until)
                root.due = false;
            if (root.quiet && now - root.freeAt > 12000 && now > root.retryAt && !look.running) {
                look.said = "";
                look.running = true;
            }
        }
    }
    Process {
        id: look
        property string said: ""
        command: ["sh", "-c", 'pidof hyprlock > /dev/null && exit 1; exec timeout 10 python3 "$@"', "sh", Quickshell.shellPath("night/guard.py"), "check", root.tries < 3 ? "desk" : "free"]
        stdout: SplitParser { onRead: line => look.said = line.trim() }
        onExited: {
            if (look.said === "ok" && root.due && root.quiet) {
                root.due = false;
                IslandBus.watch += 1;
                show.held = true;
                show.running = true;
            } else
                root.retryAt = Date.now() + 5000;
        }
    }
    Process {
        id: show
        property bool held: false
        environment: ({ TRIP_DONE: root.marks + "/done", TRIP_LANG: Prefs.language })
        command: ["setsid", "-w", "quickshell", "-p", Quickshell.shellPath("trip.qml")]
        onRunningChanged: {
            if (running || !show.held)
                return;
            show.held = false;
            IslandBus.watch = Math.max(0, IslandBus.watch - 1);
        }
    }
}
