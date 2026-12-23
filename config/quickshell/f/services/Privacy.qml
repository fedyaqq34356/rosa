pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property var ignore: /cava|rosa-hear|rosa-dictate|quickshell|peak|easyeffects|pavucontrol|pwvucontrol|^capture\.|_aec_|echo.?cancel/i

    readonly property bool mic: {
        const list = Pipewire.nodes ? Pipewire.nodes.values : [];
        for (const n of list) {
            if (!n || !n.isStream || !n.audio)
                continue;
            if ((n.type & PwNodeType.AudioInStream) !== PwNodeType.AudioInStream)
                continue;
            if (root.ignore.test(n.name || ""))
                continue;
            return true;
        }
        return false;
    }

    property bool polled: false
    readonly property bool camera: Islandd.cameraReady ? Islandd.camera : root.polled
    property bool watching: false

    Timer {
        interval: 4000
        repeat: true
        running: root.watching && !Islandd.cameraReady
        triggeredOnStart: true
        onTriggered: if (!probe.running) probe.running = true
    }

    readonly property bool screen: Veil.streaming
    readonly property bool any: root.mic || root.camera || root.screen
    readonly property color hue: root.camera ? "#30d158" : root.screen ? "#ff453a" : "#ff9f0a"

    function cut() {
        if (!root.any || cutter.running) return;
        const ids = [];
        for (const n of Pipewire.nodes.values) {
            if (!n || !n.isStream && !/^xdph-streaming/.test(n.name || "")) continue;
            const mic = n.isStream && n.audio && (n.type & PwNodeType.AudioInStream) === PwNodeType.AudioInStream && !root.ignore.test(n.name || "");
            if (mic || /^xdph-streaming/.test(n.name || "")) ids.push("" + n.id);
        }
        cutter.command = ["sh", "-c", 'v=$(pw-dump 2>/dev/null | python3 -c "import json,sys\nfor o in json.load(sys.stdin):\n  if ((o.get(\\"info\\") or {}).get(\\"props\\") or {}).get(\\"media.class\\")==\\"Stream/Input/Video\\": print(o[\\"id\\"])" 2>/dev/null); for i in "$@" $v; do pw-cli destroy "$i"; done >/dev/null 2>&1; sleep 1.2; p=$(fuser /dev/video* 2>/dev/null | tr -s " " "\\n" | grep -m1 .); [ -n "$p" ] && ps -o comm= -p "$p"; true', "sh"].concat(ids);
        cutter.running = true;
    }
    Process {
        id: cutter
        stdout: StdioCollector { id: who }
        onExited: {
            const name = who.text.trim();
            if (name !== "") IslandBus.failed("󰄀", I18n.t("priv.held").replace("%1", name));
            else if (root.mic || root.screen) IslandBus.failed("󰦝", I18n.t("priv.back"));
            else IslandBus.finished("󰦝", I18n.t("priv.cut"));
        }
    }

    Process {
        id: probe
        command: ["sh", "-c", "fuser -s /dev/video* 2>/dev/null"]
        onExited: (code) => root.polled = code === 0
    }
}
