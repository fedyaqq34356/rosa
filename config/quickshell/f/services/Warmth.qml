pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/design"
import "root:/services"

Singleton {
    id: root

    property bool armed: false
    property string bin: "hyprsunset"
    property bool ready: false

    readonly property real cold: 6500
    readonly property real candle: 4100
    readonly property bool on: root.armed && Prefs.warmEvening

    readonly property real depth: {
        const s = k => { const c = Math.max(0, Math.min(1, k)); return c * c * (3 - 2 * c); };
        const since = (Sun.minute - (Sun.set - 20) + 1440) % 1440;
        const night = (Sun.rise - (Sun.set - 20) + 1440) % 1440;
        if (since >= night)
            return 0;
        return s(since / 200) * s((night - since) / 60);
    }
    readonly property real goal: root.ready && !Stage.gaming ? root.cold - (root.cold - root.candle) * root.depth : root.cold
    property real shown: root.cold
    Behavior on shown { NumberAnimation { duration: 6000; easing.type: Easing.InOutSine } }
    onGoalChanged: root.shown = root.goal

    readonly property int kelvin: Math.round(root.shown / 25) * 25
    onKelvinChanged: root.send()

    function send() {
        if (!root.ready || !lamp.running)
            return;
        lamp.write(root.kelvin >= root.cold ? "identity\n" : "temperature " + root.kelvin + "\n");
    }

    Process {
        id: lamp
        running: root.on
        stdinEnabled: true
        command: ["bash", "-c", `
command -v "$1" >/dev/null || exit 0
for _ in 1 2 3 4 5 6 7 8; do
    pgrep -x 'hyprsunset|wlsunset|gammastep|redshift' >/dev/null || break
    sleep 0.5
done
pgrep -x 'hyprsunset|wlsunset|gammastep|redshift' >/dev/null && exit 0
sock="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.hyprsunset.sock"
rm -f "$sock"
setpriv --pdeathsig TERM "$1" --identity </dev/null >/dev/null 2>&1 &
lamp=$!
trap 'kill $lamp 2>/dev/null' EXIT
for _ in $(seq 30); do [ -S "$sock" ] && break; sleep 0.1; done
sleep 0.2
kill -0 $lamp 2>/dev/null || exit 0
echo ready
while read -r line; do hyprctl hyprsunset $line >/dev/null 2>&1; done
`, "warmth", root.bin]
        stdout: SplitParser {
            onRead: line => {
                if (line.trim() !== "ready")
                    return;
                root.ready = true;
                root.send();
            }
        }
        onExited: root.ready = false
    }
}
