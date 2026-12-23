import QtQuick
import "root:/design"

Item {
    id: scene

    property var entries: []
    property bool running: true
    property bool powered: true
    property bool hubLive: false
    property bool busy: false
    property bool collapse: false
    property string hubGlyph: ""
    property string chosenKey: ""
    property string joinKey: ""
    property string cursorKey: ""
    property color tint: Colors.accent
    property color tint2: Colors.accentAlt

    signal picked(var entry)
    signal hubHeld()

    readonly property int slots: 8
    readonly property var angles: [22.5, 157.5, 202.5, -22.5, 67.5, 112.5, -67.5, 247.5]
    readonly property real cx: width / 2
    readonly property real cy: height / 2 - 6
    readonly property bool asking: scene.chosenKey !== ""

    property string hoverKey: ""
    property bool hubHover: false
    readonly property string hotKey: scene.asking || scene.collapse ? "" : (scene.hoverKey || (scene.keys.indexOf(scene.cursorKey) >= 0 ? scene.cursorKey : ""))

    property var keys: ["", "", "", "", "", "", "", ""]
    property var bySlot: [null, null, null, null, null, null, null, null]
    property var st: []
    property var hubS: ({ r: 0, vr: 0, lit: 0 })
    property real time: 0
    property real mx: 0
    property real my: 0
    property real holdK: 0
    property bool placed: false
    property bool holding: false

    onEntriesChanged: scene.assign()
    Component.onCompleted: {
        const a = [];
        for (let i = 0; i < scene.slots; i++)
            a.push({ x: scene.cx, y: scene.cy, z: 0, r: 0, vx: 0, vy: 0, vz: 0, vr: 0, lit: 0, show: 0 });
        scene.st = a;
        scene.assign();
    }

    function assign() {
        const want = Object.create(null);
        for (const e of scene.entries) want[e.key] = e;
        const keys = scene.keys.slice();
        const by = [];
        const used = Object.create(null);
        for (let i = 0; i < scene.slots; i++) {
            if (keys[i] !== "" && want[keys[i]] && !used[keys[i]]) used[keys[i]] = true;
            else keys[i] = "";
        }
        for (const e of scene.entries) {
            if (used[e.key]) continue;
            const free = keys.indexOf("");
            if (free < 0) break;
            keys[free] = e.key;
            used[e.key] = true;
        }
        for (let i = 0; i < scene.slots; i++) by.push(keys[i] !== "" ? want[keys[i]] : null);
        scene.keys = keys;
        scene.bySlot = by;
        if (scene.hoverKey !== "" && !used[scene.hoverKey]) scene.hoverKey = "";
    }

    function moveCursor(dir) {
        const ring = scene.angles.map((a, i) => ({ a: (a + 360) % 360, i: i }))
            .filter(o => scene.bySlot[o.i]).sort((p, q) => p.a - q.a);
        if (!ring.length) return "";
        const at = ring.findIndex(o => scene.keys[o.i] === scene.cursorKey);
        const next = at < 0 ? 0 : (at + dir + ring.length) % ring.length;
        return scene.keys[ring[next].i];
    }

    function spring(o, k, vk, target, w, dt) {
        const a = w * w * (target - o[k]) - 2 * w * o[vk];
        o[vk] += a * dt;
        o[k] += o[vk] * dt;
    }

    function step(frame) {
        const dt = Math.min(frame, 0.034);
        scene.time += dt;
        const t = scene.time;
        if (!scene.placed && scene.width > 0) {
            scene.placed = true;
            for (const o of scene.st) { o.x = scene.cx; o.y = scene.cy; }
        }
        const follow = 1 - Math.exp(-dt * 4);
        const inside = mouse.containsMouse;
        scene.mx += ((inside ? (mouse.mouseX - scene.cx) / scene.cx : 0) - scene.mx) * follow;
        scene.my += ((inside ? (mouse.mouseY - scene.cy) / scene.cy : 0) - scene.my) * follow;

        if (scene.holding && scene.hubLive) {
            scene.holdK = Math.min(1, scene.holdK + dt / 0.75);
            if (scene.holdK >= 1) {
                scene.holding = false;
                scene.hubHeld();
            }
        } else {
            scene.holdK = Math.max(0, scene.holdK - dt / 0.35);
        }

        const hub = scene.hubS;
        const hubR = scene.asking ? 0
            : scene.collapse ? 74
            : !scene.powered ? 40
            : (scene.hubLive ? 66 : 50) * (scene.hubHover && scene.hubLive ? 1.05 : 1) * (1 - 0.34 * scene.holdK);
        const hubLit = !scene.powered ? 0.0 : scene.hubLive ? 1 : 0.4;
        const out = [];
        const sub = Math.max(1, Math.ceil(dt / 0.006));
        const h = dt / sub;
        for (let q = 0; q < sub; q++) scene.spring(hub, "r", "vr", hubR, 8.5, h);
        hub.lit += (hubLit - hub.lit) * (1 - Math.exp(-dt * 5));

        for (let i = 0; i < scene.slots; i++) {
            const o = scene.st[i];
            const e = scene.bySlot[i];
            const rad = scene.angles[i] * Math.PI / 180;
            let tx = scene.cx, ty = scene.cy, tz = 0, tr = 0, lit = 0.6;
            const gone = !e || !scene.powered || scene.collapse;
            if (!gone) {
                const hot = scene.hotKey === e.key;
                const depth = Math.sin(rad);
                let reach = 1;
                if (e.working || scene.joinKey === e.key)
                    reach = 0.50 + 0.05 * Math.sin(t * 2.6);
                tx += Math.cos(rad) * 214 * reach + Math.sin(t * 0.55 + i * 1.7) * 4;
                ty += depth * 126 * reach + Math.sin(t * 0.7 + i * 2.3) * 4;
                tz = depth * 78 + (hot ? 24 : 0);
                tr = (17 + 13 * e.weight) * (1 + 0.10 * depth) * (hot ? 1.2 : 1);
                lit = Math.min(1, 0.25 + 0.6 * e.weight + (hot ? 0.4 : 0) + (e.active ? 0.4 : 0));
                if (scene.asking) {
                    if (scene.chosenKey === e.key) {
                        tx = scene.cx; ty = scene.cy - 74; tz = 60; tr = 50; lit = 1;
                    } else {
                        tx = scene.cx + (tx - scene.cx) * 1.12; tz = -120; tr *= 0.5; lit = 0.05;
                    }
                }
                tx += tz * 0.16 * scene.mx;
                ty += tz * 0.12 * scene.my;
            }
            const w = gone ? 10 : 7.4;
            for (let q = 0; q < sub; q++) {
                scene.spring(o, "x", "vx", tx, w, h);
                scene.spring(o, "y", "vy", ty, w, h);
                scene.spring(o, "z", "vz", tz, w, h);
                scene.spring(o, "r", "vr", tr, w, h);
            }
            const ease = 1 - Math.exp(-dt * 7);
            o.lit += (lit - o.lit) * ease;
            const label = gone ? 0 : scene.asking ? 0
                : Math.min(1, Math.hypot(o.x - scene.cx, o.y - scene.cy) / 95)
                  * (scene.hotKey === "" || scene.hotKey === e.key ? 1 : 0.45);
            o.show += (label - o.show) * ease;
            out.push(Qt.vector4d(o.x, o.y, o.z, Math.max(0, o.r)));
            const tag = tags.itemAt(i);
            if (tag) {
                tag.px = o.x;
                tag.py = o.y;
                tag.pr = Math.max(0, o.r);
                tag.show = o.show;
            }
        }
        const lr = Math.max(0, hub.r);
        fx.hub = Qt.vector4d(scene.cx + 5 * scene.mx, scene.cy + 4 * scene.my + Math.sin(t * 0.6) * 3, 0, lr);
        fx.p0 = out[0]; fx.p1 = out[1]; fx.p2 = out[2]; fx.p3 = out[3];
        fx.p4 = out[4]; fx.p5 = out[5]; fx.p6 = out[6]; fx.p7 = out[7];
        const s = scene.st;
        fx.litA = Qt.vector4d(s[0].lit, s[1].lit, s[2].lit, s[3].lit);
        fx.litB = Qt.vector4d(s[4].lit, s[5].lit, s[6].lit, s[7].lit);
        fx.hubLit = hub.lit;
        fx.t = t;
        const wob = 0.035 + (scene.busy ? 0.03 : 0) + 0.10 * scene.holdK;
        fx.wob += (wob - fx.wob) * (1 - Math.exp(-dt * 3));
    }

    FrameAnimation {
        running: scene.running && scene.st.length > 0
        onTriggered: scene.step(frameTime)
    }

    ShaderEffect {
        id: fx
        anchors.fill: parent
        property vector2d size: Qt.vector2d(width, height)
        property vector4d hub: Qt.vector4d(0, 0, 0, 0)
        property vector4d p0: Qt.vector4d(0, 0, 0, 0)
        property vector4d p1: Qt.vector4d(0, 0, 0, 0)
        property vector4d p2: Qt.vector4d(0, 0, 0, 0)
        property vector4d p3: Qt.vector4d(0, 0, 0, 0)
        property vector4d p4: Qt.vector4d(0, 0, 0, 0)
        property vector4d p5: Qt.vector4d(0, 0, 0, 0)
        property vector4d p6: Qt.vector4d(0, 0, 0, 0)
        property vector4d p7: Qt.vector4d(0, 0, 0, 0)
        property vector4d litA: Qt.vector4d(0, 0, 0, 0)
        property vector4d litB: Qt.vector4d(0, 0, 0, 0)
        property color tint: scene.tint
        property color tint2: scene.tint2
        property real hubLit: 0
        property real fuse: 48
        property real wob: 0.035
        property real t: 0
        property vector4d sun: Sun.key
        property color sunTint: Sun.tint
        fragmentShader: "root:/design/shaders/netliquid.frag.qsb"
    }

    Text {
        x: fx.hub.x - width / 2
        y: fx.hub.y - height / 2
        text: scene.hubGlyph
        color: "white"
        opacity: scene.asking || scene.collapse ? 0 : scene.powered ? 0.95 : 0.4
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }
        font.family: Fonts.mono
        font.pixelSize: 34
        style: Text.Raised
        styleColor: Qt.rgba(0, 0, 0, 0.35)
    }

    Repeater {
        id: tags
        model: scene.slots

        Item {
            id: tag
            required property int index
            readonly property var entry: scene.bySlot[tag.index]
            property var kept: null
            onEntryChanged: if (tag.entry) tag.kept = tag.entry
            Component.onCompleted: if (tag.entry) tag.kept = tag.entry
            property real px: scene.cx
            property real py: scene.cy
            property real pr: 0
            property real show: 0

            visible: tag.kept !== null && tag.show > 0.01
            opacity: tag.show
            x: tag.px
            y: tag.py

            Text {
                x: -width / 2
                y: -height / 2
                text: tag.kept ? tag.kept.glyph : ""
                color: "white"
                opacity: 0.92
                font.family: Fonts.mono
                font.pixelSize: 17
            }
            Text {
                x: -width / 2
                y: Math.sin(scene.angles[tag.index] * Math.PI / 180) < 0 ? -tag.pr - 7 - height : tag.pr + 7
                width: 122
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                text: tag.kept ? tag.kept.title : ""
                color: Colors.fg
                opacity: 0.86
                font.family: Fonts.display
                font.pixelSize: 12
            }
        }
    }

    function hit(x, y) {
        let best = "";
        let bestD = 1e9;
        for (let i = 0; i < scene.slots; i++) {
            if (!scene.bySlot[i]) continue;
            const o = scene.st[i];
            const d = Math.hypot(x - o.x, y - o.y) - o.r;
            if (d < 15 && d < bestD) { best = scene.keys[i]; bestD = d; }
        }
        return best;
    }
    function onHub(x, y) { return Math.hypot(x - scene.cx, y - scene.cy) < scene.hubS.r + 4; }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        enabled: !scene.asking && !scene.collapse && scene.powered
        cursorShape: scene.hoverKey !== "" || (scene.hubHover && scene.hubLive) ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPositionChanged: ev => {
            scene.hoverKey = scene.hit(ev.x, ev.y);
            scene.hubHover = scene.hoverKey === "" && scene.onHub(ev.x, ev.y);
            if (!scene.hubHover) scene.holding = false;
        }
        onExited: { scene.hoverKey = ""; scene.hubHover = false; scene.holding = false; }
        onPressed: ev => {
            if (scene.hit(ev.x, ev.y) === "" && scene.onHub(ev.x, ev.y)) scene.holding = true;
        }
        onReleased: scene.holding = false
        onCanceled: scene.holding = false
        onClicked: ev => {
            const k = scene.hit(ev.x, ev.y);
            const i = k === "" ? -1 : scene.keys.indexOf(k);
            if (i >= 0) scene.picked(scene.bySlot[i]);
        }
    }
}
