import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root

    property var info: null
    property string phase: ""
    property string addr: ""
    property real age: 0
    property real since: 0
    property real t: 0
    property var pos: ({ x: 0, y: 0, vx: 0, vy: 0, r: 0 })
    property var tail: ({ x: 0, y: 0, vx: 0, vy: 0, r: 0 })
    property var start: ({ x: 0, y: 0, r: 0 })
    property var goal: null
    property real fade: 1
    readonly property bool shown: root.info !== null

    function smooth(a, b, v) {
        const k = Math.max(0, Math.min(1, (v - a) / (b - a)));
        return k * k * k * (k * (k * 6 - 15) + 10);
    }
    function mix(a, b, k) { return a + (b - a) * k; }

    Connections {
        target: IslandBus
        function onDropFly(info) {
            root.addr = info.addr || "";
            root.goal = null;
            root.start = { x: info.x, y: info.y, r: info.r };
            root.pos = { x: info.x, y: info.y, vx: 0, vy: 0, r: info.r };
            root.tail = { x: info.x, y: info.y, vx: 0, vy: 0, r: info.r };
            root.age = 0;
            root.since = 0;
            root.fade = 1;
            root.phase = "fall";
            root.info = info;
            if (root.addr !== "")
                probe.look(140);
        }
    }

    function plain(a) { return ("" + (a || "")).replace(/^0x/, ""); }

    function toGoal(o) {
        const scr = win.screen;
        const wsOn = Hyprland.monitors.values.some(m => m.name === (scr ? scr.name : "") && m.activeWorkspace && m.activeWorkspace.id === o.workspace.id);
        if (!scr || !wsOn || !o.at || !o.size)
            return null;
        return { x: o.at[0] - scr.x + o.size[0] / 2, y: o.at[1] - scr.y + o.size[1] / 2,
                 s: Math.min(o.size[0], o.size[1]) };
    }

    Timer {
        id: probe
        property int tries: 0
        function look(ms) {
            probe.tries = 0;
            probe.interval = ms;
            Hyprland.refreshToplevels();
            probe.restart();
        }
        onTriggered: {
            if (!root.info || root.addr === "")
                return;
            const w = Hyprland.toplevels.values.find(x => x && root.plain(x.address) === root.plain(root.addr));
            const o = w ? w.lastIpcObject : null;
            const g = o && o.at && o.size && o.workspace ? root.toGoal(o) : null;
            if (g) {
                root.goal = g;
                return;
            }
            probe.tries++;
            if (probe.tries > 6) {
                root.home();
                return;
            }
            probe.interval = 70;
            Hyprland.refreshToplevels();
            probe.restart();
        }
    }

    function home() {
        if (root.phase === "fall" || root.phase === "wait") {
            root.start = { x: root.pos.x, y: root.pos.y, r: root.pos.r };
            root.since = 0;
            root.phase = "home";
        }
    }

    Connections {
        target: Hyprland
        enabled: root.shown && root.addr === ""
        function onRawEvent(event) {
            if (event.name === "openwindow") {
                const p = event.data.split(",");
                if (p.length < 3 || (!Running.matches(root.info, p[2]) && root.age < 0.35))
                    return;
                root.addr = p[0];
                probe.look(60);
            } else if (event.name === "activewindowv2" && root.age > 0.25) {
                const a = root.plain(event.data);
                const w = Hyprland.toplevels.values.find(x => x && root.plain(x.address) === a);
                const o = w ? w.lastIpcObject : null;
                if (o && Running.matches(root.info, o["class"])) {
                    root.addr = a;
                    probe.look(60);
                }
            }
        }
    }

    function follow(o, x, y, w, dt) {
        o.vx += (w * w * (x - o.x) - 2 * w * o.vx) * dt;
        o.vy += (w * w * (y - o.y) - 2 * w * o.vy) * dt;
        o.x += o.vx * dt;
        o.y += o.vy * dt;
    }

    function step(frame) {
        const dt = Math.min(frame, 0.034);
        root.age += dt;
        root.since += dt;
        root.t += dt;
        const p = root.pos, q = root.tail;
        const mid = win.width / 2;
        const restY = IslandBus.isleY + 150;

        if (root.phase === "fall") {
            const k = root.smooth(0, 0.62, root.since);
            p.x = root.mix(root.start.x, mid, root.smooth(0, 0.62, root.since));
            p.y = root.mix(root.start.y, restY, k);
            p.r = root.start.r * (1 - 0.12 * k);
            q.x = root.start.x + (p.x - root.start.x) * 0.25 * k;
            q.y = root.start.y - 6 * k;
            q.r = root.start.r * 0.82 * (1 - root.smooth(0.05, 0.50, root.since));
            if (root.since >= 0.62) {
                root.phase = "wait";
                root.since = 0;
                q.x = p.x; q.y = p.y; q.vx = 0; q.vy = 0; q.r = 0;
            }
        } else if (root.phase === "wait") {
            const calm = root.smooth(0, 0.8, root.since);
            p.x = mid + Math.sin(root.since * 1.1) * 7 * calm;
            p.y = restY + Math.sin(root.since * 1.9) * 6 * calm;
            p.r = root.start.r * root.mix(0.88, 0.66, root.smooth(1.2, 2.6, root.since));
            if (root.goal) {
                root.start = { x: p.x, y: p.y, r: p.r };
                root.phase = "dive";
                root.since = 0;
                q.x = p.x; q.y = p.y; q.vx = 0; q.vy = 0;
            } else if (root.since > 9) {
                root.home();
            }
        } else if (root.phase === "dive") {
            const g = root.goal;
            const k = root.smooth(0, 0.60, root.since);
            p.x = root.mix(root.start.x, g.x, k);
            p.y = root.mix(root.start.y, g.y, k) - 26 * Math.sin(Math.PI * k);
            const land = root.smooth(0.46, 0.92, root.since);
            p.r = root.start.r * (1 + 0.10 * Math.sin(Math.PI * k)) + Math.min(70, g.s * 0.16) * land;
            const n = Math.max(1, Math.ceil(dt / 0.006));
            for (let i = 0; i < n; i++) root.follow(q, p.x, p.y, 34, dt / n);
            q.r = p.r * 0.62 * root.smooth(0, 0.16, root.since) * (1 - land);
            root.fade = 1 - root.smooth(0.50, 0.92, root.since);
            if (root.since >= 0.93) root.info = null;
        } else if (root.phase === "home") {
            const k = root.smooth(0, 0.55, root.since);
            p.x = root.mix(root.start.x, mid, k);
            p.y = root.mix(root.start.y, IslandBus.isleY + IslandBus.isleH / 2, k);
            p.r = root.start.r * (1 - 0.6 * k);
            q.r = 0;
            root.fade = 1 - root.smooth(0.32, 0.55, root.since);
            if (root.since >= 0.56) root.info = null;
        }
        if (!root.info) {
            root.phase = "";
            root.addr = "";
            return;
        }
        fx.x = Math.round(p.x - fx.width / 2);
        fx.y = Math.round(p.y - fx.height / 2);
        fx.b = Qt.vector4d(p.x - fx.x, p.y - fx.y, p.r, pic.status === Image.Ready ? 1 : 0);
        fx.a = Qt.vector4d(q.x - fx.x, q.y - fx.y, q.r, 0);
        fx.t = root.t;
        fx.opacity = root.fade;
    }

    PanelWindow {
        id: win
        screen: root.info ? Quickshell.screens.find(s => s.name === root.info.screen) || Quickshell.screens[0] : Quickshell.screens[0]
        visible: root.shown
        color: "transparent"
        exclusiveZone: -1
        focusable: false
        mask: Region {}
        WlrLayershell.namespace: "qs-launchdrop"
        WlrLayershell.layer: WlrLayer.Overlay
        anchors { top: true; bottom: true; left: true; right: true }

        FrameAnimation { running: root.shown; onTriggered: root.step(frameTime) }

        Image {
            id: pic
            width: 96
            height: 96
            sourceSize: Qt.size(128, 128)
            source: root.info ? root.info.icon : ""
            fillMode: Image.PreserveAspectFit
            mipmap: true
            visible: false
        }

        ShaderEffect {
            id: fx
            width: 380
            height: 380
            property vector2d size: Qt.vector2d(width, height)
            property var srcA: pic
            property var srcB: pic
            property vector4d a: Qt.vector4d(0, 0, 0, 0)
            property vector4d b: Qt.vector4d(0, 0, 0, 0)
            property color tint: root.info ? root.info.hue : Colors.accent
            property color tint2: Qt.lighter(fx.tint, 1.35)
            property real t: 0
            property real fuse: 30
            property real wob: 0.045
            property vector4d sun: Sun.key
            property color sunTint: Sun.tint
            fragmentShader: "root:/design/shaders/leaddrop.frag.qsb"
        }
    }
}
