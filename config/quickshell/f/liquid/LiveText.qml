import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root

    property var screenOverride: null
    property string sample: ""
    property string phase: ""
    property int seq: 0
    property var words: []
    property real upto: 0
    property bool ended: false
    readonly property bool alive: root.phase !== ""
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property string path: root.sample !== "" ? root.sample : root.dir + "/rosa-livetext-" + (root.seq % 2) + ".ppm"

    onAliveChanged: IslandBus.watch = Math.max(0, IslandBus.watch + (root.alive ? 1 : -1))
    Component.onDestruction: {
        if (root.alive) IslandBus.watch = Math.max(0, IslandBus.watch - 1);
        root.wipe();
    }

    function wipe() {
        if (root.sample === "")
            Quickshell.execDetached(["rm", "-f", root.dir + "/rosa-livetext-0.ppm", root.dir + "/rosa-livetext-1.ppm"]);
    }

    function begin() {
        if (root.alive)
            return;
        root.seq += 1;
        root.words = [];
        root.upto = 0;
        root.ended = false;
        win.held = Focus.screen;
        win.reset();
        root.phase = "shoot";
        const name = root.screenOverride ? root.screenOverride.name : win.held ? win.held.name : "";
        const cmd = ["python3", Quickshell.env("HOME") + "/.config/hypr/scripts/capture/livetext.py", root.path];
        if (root.sample === "")
            cmd.push(name);
        reader.command = cmd;
        reader.running = true;
    }

    function finish() {
        if (root.phase !== "shoot" && root.phase !== "read")
            return;
        reader.running = false;
        const text = root.phase === "read" ? win.taken() : "";
        if (text !== "") {
            Quickshell.execDetached(["wl-copy", "--", text]);
            root.phase = "fly";
            win.fly();
        } else {
            root.cancel();
        }
    }

    function cancel() {
        if (root.phase === "" || root.phase === "fly" || root.phase === "bye")
            return;
        reader.running = false;
        if (root.phase === "shoot") {
            root.over();
            return;
        }
        root.phase = "bye";
        win.fade();
    }

    function over() {
        root.phase = "";
        root.words = [];
        root.wipe();
        Hyprland.dispatch('hl.dsp.submap("reset")');
    }

    Process {
        id: reader
        stdout: SplitParser {
            onRead: line => {
                if (!root.alive)
                    return;
                let j = null;
                try { j = JSON.parse(line); } catch (e) { return; }
                if (j.shot) {
                    win.pic = "file://" + j.shot;
                } else if (j.words) {
                    const k = win.width > 0 && win.picW > 0 ? win.width / win.picW : 1 / (win.screen ? win.screen.devicePixelRatio : 1);
                    root.words = root.words.concat(j.words.map(w => ({ x: w[0] * k, y: w[1] * k, w: w[2] * k, h: w[3] * k, text: w[4], on: false, k: 0 })));
                    root.upto = j.upto * k;
                    mask.stir();
                } else if (j.end) {
                    root.ended = true;
                    if (root.words.length === 0)
                        IslandBus.failed("󰊄", I18n.t("lt.none"));
                }
            }
        }
        onExited: code => {
            if (code === 0 || root.phase !== "shoot" && root.phase !== "read")
                return;
            IslandBus.failed("󰊄", I18n.t("lt.broken"));
            root.cancel();
        }
    }

    GlobalShortcut { appid: "quickshell"; name: "liveTextOn"; onPressed: root.begin() }
    GlobalShortcut { appid: "quickshell"; name: "liveTextOff"; onPressed: root.finish() }
    GlobalShortcut { appid: "quickshell"; name: "liveTextCancel"; onPressed: root.cancel() }

    IpcHandler {
        target: "livetext"
        function begin(): void { root.begin(); }
        function select(x0: int, y0: int, x1: int, y1: int): void { win.choose(x0, y0, x1, y1); }
        function finish(): void { root.finish(); }
        function cancel(): void { root.cancel(); }
        function state(): string { return root.phase + " " + root.words.length + " " + win.taken(); }
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-livetext"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        property var held: null
        screen: root.screenOverride || win.held || Focus.screen
        visible: root.alive && root.phase !== "shoot"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: root.phase === "read" ? field : null }

        property string pic: ""
        readonly property real picW: shot.implicitWidth
        property real front: -60
        property real dim: 0
        property real glow: 1
        property real gone: 0
        property real t: 0
        property rect patch: Qt.rect(0, 0, 10, 10)

        IsleSpot { id: isle; span: win.width }

        function reset() {
            win.pic = "";
            win.front = -60;
            win.dim = 0;
            win.glow = 1;
            win.gone = 0;
            flow.p = 0;
            bead.opacity = 1;
        }

        function choose(x0, y0, x1, y1) {
            const l = Math.min(x0, x1), r = Math.max(x0, x1), a = Math.min(y0, y1), b = Math.max(y0, y1);
            for (const w of root.words)
                w.on = w.x - 3 < r && w.x + w.w + 3 > l && w.y - 3 < b && w.y + w.h + 3 > a && w.y < win.front;
            mask.stir();
        }

        function lines(list) {
            const rows = [];
            for (const w of list.slice().sort((p, q) => (p.y + p.h / 2) - (q.y + q.h / 2))) {
                const mid = w.y + w.h / 2;
                const row = rows.find(o => Math.abs(o.mid - mid) < Math.max(o.h, w.h) * 0.5);
                if (row) {
                    row.list.push(w);
                    row.mid = (row.mid * (row.list.length - 1) + mid) / row.list.length;
                    row.h = Math.max(row.h, w.h);
                } else {
                    rows.push({ mid: mid, h: w.h, list: [w] });
                }
            }
            return rows.map(o => o.list.sort((p, q) => p.x - q.x).map(w => w.text).join(" "));
        }

        function taken() { return win.lines(root.words.filter(w => w.on)).join("\n"); }

        function fly() {
            const on = root.words.filter(w => w.on);
            let l = 1e6, a = 1e6, r = 0, b = 0;
            for (const w of on) {
                l = Math.min(l, w.x); a = Math.min(a, w.y);
                r = Math.max(r, w.x + w.w); b = Math.max(b, w.y + w.h);
            }
            win.patch = Qt.rect(Math.max(0, l - 8), Math.max(0, a - 6), Math.min(win.width - l + 8, r - l + 16), Math.min(win.height - a + 6, b - a + 12));
            Sfx.swoosh();
            soar.restart();
        }
        function fade() { hush.restart(); }

        FrameAnimation {
            running: root.phase === "read" || root.phase === "fly" || root.phase === "bye"
            onTriggered: {
                const dt = Math.min(0.05, frameTime);
                win.t += dt;
                if (root.phase !== "read")
                    return;
                win.dim += (1 - win.dim) * (1 - Math.exp(-dt * 7));
                const goal = root.ended ? win.height + 90 : Math.max(6, root.upto - 30);
                const v = Math.min(win.height / 1.05, (goal - win.front) * 5 + (root.ended ? 160 : 0));
                win.front = Math.min(goal, win.front + Math.max(0, v) * dt);
                if (root.ended && win.front >= win.height + 60)
                    win.glow = Math.max(0, win.glow - dt * 4);
            }
        }

        Image {
            id: shot
            anchors.fill: parent
            source: win.pic
            cache: false
            asynchronous: true
            visible: false
            onStatusChanged: {
                if (status === Image.Ready && root.phase === "shoot")
                    root.phase = "read";
                else if (status === Image.Error)
                    root.cancel();
            }
        }

        Canvas {
            id: mask
            width: Math.max(1, Math.round(win.width / 2))
            height: Math.max(1, Math.round(win.height / 2))
            visible: false
            renderStrategy: Canvas.Cooperative
            property bool busy: false
            function stir() { mask.busy = true; mask.requestPaint(); }
            onPaint: {
                const c = getContext("2d");
                c.globalCompositeOperation = "source-over";
                c.clearRect(0, 0, width, height);
                c.globalCompositeOperation = "lighter";
                for (const w of root.words) {
                    const px = Math.min(5, 2 + w.h * 0.16), py = 2.5;
                    const x = (w.x - px) / 2, y = (w.y - py) / 2, ww = (w.w + px * 2) / 2, hh = (w.h + py * 2) / 2;
                    const g = Math.round(255 * w.k);
                    c.fillStyle = "rgb(255," + g + ",0)";
                    c.beginPath();
                    c.roundedRect(x, y, ww, hh, 2.5, 2.5);
                    c.fill();
                }
            }
        }
        FrameAnimation {
            running: mask.busy && root.alive
            onTriggered: {
                let still = true;
                const q = 1 - Math.exp(-Math.min(0.05, frameTime) * 20);
                for (const w of root.words) {
                    const goal = w.on ? 1 : 0;
                    if (Math.abs(goal - w.k) < 0.01) { w.k = goal; continue; }
                    w.k += (goal - w.k) * q;
                    still = false;
                }
                mask.requestPaint();
                if (still)
                    mask.busy = false;
            }
        }
        ShaderEffectSource { id: maskTex; sourceItem: mask; visible: false; live: true; smooth: true }

        ShaderEffect {
            anchors.fill: parent
            visible: win.gone < 1
            property var src: shot
            property var words: maskTex
            property vector2d size: Qt.vector2d(width, height)
            property real front: win.front
            property real dim: win.dim
            property real glowK: win.glow
            property real gone: win.gone
            property color tint: Colors.accent
            fragmentShader: "root:/design/shaders/livetext.frag.qsb"
        }

        GooPath {
            id: flow
            home: win.patch
            homeR: 8
            sx: isle.cx
            sy: isle.cy
            shw: Math.max(12, isle.h * 0.4)
            shh: Math.max(12, isle.h * 0.4)
            slotR: Math.max(12, isle.h * 0.4)
        }
        ShaderEffectSource {
            id: cut
            visible: false
            sourceItem: shot
            sourceRect: win.patch
            smooth: true
            mipmap: true
        }
        AquaView {
            id: bead
            visible: root.phase === "fly"
            src: cut
            bx: flow.x
            by: flow.y
            hw: flow.hw
            hh: flow.hh
            corner: flow.r
            tx: flow.tx
            ty: flow.ty
            tr: flow.tr
            tfuse: Math.max(8, flow.tr)
            wob: flow.wob
            lens: flow.lens
            t: win.t
            rooted: isle.base > 20 && flow.p > 0.5
            ix: isle.x
            iy: isle.y
            iw: isle.w
            ih: isle.h
            isleR: isle.r
            fuse: 22 * flow.ease(flow.p, 0.7, 0.95)
            ink: flow.ease(flow.p, 0.86, 1)
            rimK: 0.25 * (1 - flow.p)
        }

        SequentialAnimation {
            id: soar
            ParallelAnimation {
                NumberAnimation { target: flow; property: "p"; from: 0; to: 1; duration: 820 }
                NumberAnimation { target: win; property: "gone"; from: 0; to: 1; duration: 380; easing.type: Easing.InOutSine }
            }
            ScriptAction { script: { Emergence.swallow(); IslandBus.finished("󰆏", I18n.t("lt.copied")); } }
            NumberAnimation { target: bead; property: "opacity"; to: 0; duration: 110 }
            ScriptAction { script: root.over() }
        }
        SequentialAnimation {
            id: hush
            NumberAnimation { target: win; property: "gone"; to: 1; duration: 240; easing.type: Easing.InOutSine }
            ScriptAction { script: root.over() }
        }

        MouseArea {
            id: field
            anchors.fill: parent
            enabled: root.phase === "read"
            cursorShape: Qt.IBeamCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property real ax: 0
            property real ay: 0
            onPressed: e => {
                if (e.button === Qt.RightButton) { root.cancel(); return; }
                field.ax = e.x;
                field.ay = e.y;
                win.choose(e.x, e.y, e.x, e.y);
            }
            onPositionChanged: e => { if (field.pressedButtons & Qt.LeftButton) win.choose(field.ax, field.ay, e.x, e.y); }
            onReleased: e => { if (e.button === Qt.LeftButton && win.taken() !== "") root.finish(); }
        }
    }
}
