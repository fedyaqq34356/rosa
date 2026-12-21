import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "root:/services"

Item {
    id: eye

    property var source: null
    property rect crop: Qt.rect(0, 0, 0, 0)
    property bool watching: false
    property string addr: ""
    signal pulse()
    signal noticed()

    property var last: null
    property real movedAt: 0
    property real stillAt: 0
    property real busySince: 0
    property bool busy: false
    readonly property int cols: 160
    readonly property int rows: 90
    readonly property string path: Quickshell.env("XDG_RUNTIME_DIR") + "/rosa-eye-" + eye.uid + ".ppm"
    readonly property string uid: "" + Math.floor(Math.random() * 1e9)

    ShaderEffectSource {
        id: small
        x: -400
        width: eye.cols
        height: eye.rows
        sourceItem: eye.source
        sourceRect: eye.crop
        textureSize: Qt.size(eye.cols, eye.rows)
        smooth: true
        live: true
        visible: eye.watching && eye.source !== null
    }

    Timer {
        interval: 700
        repeat: true
        running: eye.watching
        onTriggered: {
            eye.pulse();
            grabLater.restart();
        }
    }
    Timer {
        id: grabLater
        interval: 120
        onTriggered: small.grabToImage(r => { if (r.saveToFile(eye.path)) file.reload(); }, Qt.size(eye.cols, eye.rows))
    }

    FileView {
        id: file
        path: eye.path
        printErrors: false
        onLoaded: eye.compare(new Uint8Array(file.data()))
    }

    property bool roused: false
    onWatchingChanged: {
        if (eye.watching && !eye.roused) {
            eye.roused = true;
            Wins.wake(eye.addr);
        }
    }
    Timer { id: rouse; interval: 60; onTriggered: if (eye.watching) Wins.wake(eye.addr) }
    Connections {
        target: Hyprland
        enabled: eye.watching
        function onRawEvent(e) {
            if (["workspacev2", "activespecialv2", "movewindowv2", "focusedmonv2", "fullscreen"].includes(e.name))
                rouse.restart();
        }
    }
    Component.onDestruction: {
        if (eye.roused)
            Wins.doze(eye.addr);
        Quickshell.execDetached(["rm", "-f", eye.path]);
    }

    function compare(bytes) {
        const need = eye.cols * eye.rows * 3;
        if (bytes.length < need)
            return;
        const at = bytes.length - need;
        const now = Date.now();
        const prev = eye.last;
        eye.last = bytes;
        if (!prev || prev.length !== bytes.length) {
            eye.stillAt = now;
            return;
        }
        let cells = 0;
        for (let i = at; i < bytes.length; i += 3) {
            const dv = Math.abs(bytes[i] - prev[i]) + Math.abs(bytes[i + 1] - prev[i + 1]) + Math.abs(bytes[i + 2] - prev[i + 2]);
            if (dv > 24)
                cells++;
        }
        const moved = cells > 2;
        if (moved) {
            if (!eye.busy) {
                const calm = now - eye.stillAt;
                eye.busy = true;
                eye.busySince = now;
                if (calm > 8000)
                    eye.noticed();
            }
            eye.movedAt = now;
        } else if (eye.busy && now - eye.movedAt > 4000) {
            eye.busy = false;
            eye.stillAt = eye.movedAt;
            if (eye.movedAt - eye.busySince > 5000)
                eye.noticed();
        }
    }
}
