import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"
import "root:/reusables/runes.js" as Lib

Scope {
    id: root

    property var strokes: []
    property bool ended: false
    property int seq: -1
    property bool ready: false
    property bool drawing: false
    property string mode: ""
    property string act: ""
    property var scr: null
    property var learned: ({})
    property var box: ({ x: 0, y: 0, w: 0, h: 0 })

    property real dim: 0
    property real seal: 0
    property real fade: 0
    property real hint: 0

    readonly property bool live: root.drawing || root.mode !== "" || root.dim > 0.002
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    readonly property string handPath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/rosa/runes-hand.json"

    readonly property var acts: ({
        circle:   { glyph: "󰹑", key: "rune.circle" },
        bolt:     { glyph: "󱐋", key: "rune.bolt" },
        cross:    { glyph: "󰅖", key: "rune.cross" },
        check:    { glyph: "󰂛", key: "rune.check" },
        right:    { glyph: "󰁔", key: "rune.right" },
        left:     { glyph: "󰁍", key: "rune.left" },
        up:       { glyph: "󰕰", key: "rune.up" },
        down:     { glyph: "", key: "rune.down" },
        triangle: { glyph: "󰌾", key: "rune.triangle" },
        square:   { glyph: "󰊓", key: "rune.square" },
        heart:    { glyph: "󰋑", key: "rune.heart" },
        w:        { glyph: "󰸉", key: "rune.w" },
        s:        { glyph: "󰒓", key: "rune.s" },
        m:        { glyph: "󰝚", key: "rune.m" }
    })

    readonly property var legendRunes: ["circle", "bolt", "cross", "check", "right", "up", "down",
                                        "triangle", "square", "heart", "w", "s", "m"]

    function screenAt(x, y) {
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++) {
            const s = list[i];
            if (x >= s.x && x < s.x + s.width && y >= s.y && y < s.y + s.height)
                return s;
        }
        return list.length ? list[0] : null;
    }

    function parse(text) {
        const lines = text.split("\n");
        let n = -1;
        const out = [];
        let cur = null;
        let open = false;
        for (const raw of lines) {
            const l = raw.trim();
            if (l === "")
                continue;
            if (l[0] === "n") {
                n = parseInt(l.slice(2));
            } else if (l === "s") {
                cur = [];
                out.push(cur);
                open = true;
            } else if (l === "e") {
                open = false;
            } else if (cur) {
                const sp = l.indexOf(" ");
                const x = parseInt(l.slice(0, sp));
                const y = parseInt(l.slice(sp + 1));
                if (!isNaN(x) && !isNaN(y))
                    cur.push({ x: x, y: y });
            }
        }
        return { seq: n, strokes: out.filter(s => s.length > 0), open: open };
    }

    function feed(text) {
        const p = root.parse(text);
        if (!root.ready) {
            root.seq = p.seq;
            root.ready = true;
            return;
        }
        if (p.seq < 0 || p.strokes.length === 0)
            return;
        if (p.seq !== root.seq) {
            root.seq = p.seq;
            outro.stop();
            failFx.stop();
            root.mode = "";
            root.fade = 0;
            root.seal = 0;
            root.hint = 0;
            root.scr = root.screenAt(p.strokes[0][0].x, p.strokes[0][0].y);
            ink.wipe();
        }
        if (root.mode !== "")
            return;
        root.strokes = p.strokes;
        root.ended = !p.open;
        if (!root.drawing) {
            root.drawing = true;
            dimOut.stop();
            dimIn.restart();
        }
        if (p.open)
            settle.stop();
        else
            settle.restart();
    }

    function bounds() {
        let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
        for (const s of root.strokes)
            for (const p of s) {
                x0 = Math.min(x0, p.x); y0 = Math.min(y0, p.y);
                x1 = Math.max(x1, p.x); y1 = Math.max(y1, p.y);
            }
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
    }

    function finish() {
        root.drawing = false;
        if (root.strokes.length === 0) {
            dimOut.restart();
            return;
        }
        root.box = root.bounds();
        const cut = Prefs.runes && root.strokes.length === 1 ? Slice.line(root.strokes[0]) : null;
        if (cut) {
            Slice.begin(cut, root.scr, ok => {
                if (ok) {
                    root.clear();
                    dimIn.stop();
                    dimOut.restart();
                } else
                    root.judge();
            });
            return;
        }
        root.judge();
    }

    function judge() {
        const r = Prefs.runes ? Lib.recognize(root.strokes, root.learned) : { rune: "" };
        if (!r.rune || !root.acts[r.rune]) {
            root.mode = "fail";
            Sfx.isleFail();
            failFx.restart();
            return;
        }
        if (r.pts && r.score >= 0.88)
            root.learn(r.rune, r.pts);
        if (r.rune === "circle") {
            root.shoot();
            return;
        }
        root.act = r.rune;
        root.mode = "seal";
        outro.restart();
    }

    function shoot() {
        const b = root.box;
        const s = root.scr;
        const pad = 6;
        let x = Math.round(b.x - pad), y = Math.round(b.y - pad);
        let w = Math.round(b.w + pad * 2), h = Math.round(b.h + pad * 2);
        if (s) {
            const x1 = Math.min(x + w, s.x + s.width), y1 = Math.min(y + h, s.y + s.height);
            x = Math.max(x, s.x); y = Math.max(y, s.y);
            w = x1 - x; h = y1 - y;
        }
        root.strokes = [];
        root.mode = "";
        dimIn.stop();
        root.dim = 0;
        if (w < 8 || h < 8)
            return;
        shotDelay.geom = x + "," + y + " " + w + "x" + h;
        shotDelay.restart();
    }

    function global(name) {
        Quickshell.execDetached(["hyprdo", "dispatch", "global", "quickshell:" + name]);
    }

    function run() {
        const a = root.act;
        const info = root.acts[a];
        if (!info)
            return;
        let glyph = info.glyph;
        let label = I18n.t(info.key);
        let flash = true;
        if (a === "bolt") {
            Modes.toggle("sport");
        } else if (a === "check") {
            Dnd.toggle();
            glyph = Dnd.active ? "󰂛" : "󰂚";
            label = I18n.t(Dnd.active ? "rune.check" : "rune.checkOff");
        } else if (a === "heart") {
            if (Music.current) {
                Music.toggleLike();
                glyph = Music.currentLiked ? "󰋑" : "󰋕";
            } else {
                label = I18n.t("rune.heartNone");
                glyph = "󰋕";
            }
        } else if (a === "up") {
            root.global("overview");
            flash = false;
        } else if (a === "w") {
            root.global("wallpapers");
            flash = false;
        } else if (a === "s") {
            root.global("settings");
            flash = false;
        } else if (a === "m") {
            root.global("music");
            flash = false;
        } else if (a === "down") {
            Quickshell.execDetached(["kitty"]);
            flash = false;
        } else if (a === "triangle") {
            Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/lock/lock.sh"]);
            flash = false;
        } else {
            Quickshell.execDetached(["hyprctl", "eval", "rosa_rune(\"" + a + "\")"]);
        }
        if (flash)
            IslandBus.finished(glyph, label);
    }

    function learn(rune, pts) {
        const all = Object.assign({}, root.learned);
        const list = (all[rune] || []).slice();
        list.push(pts.map(p => ({ x: +p.x.toFixed(4), y: +p.y.toFixed(4), id: p.id })));
        while (list.length > 6)
            list.shift();
        all[rune] = list;
        root.learned = all;
        hand.setText(JSON.stringify(all));
    }

    function clear() {
        root.mode = "";
        root.strokes = [];
        root.fade = 0;
        root.seal = 0;
        root.hint = 0;
    }

    FileView {
        id: stream
        path: root.runtime + "/rosa-rune"
        watchChanges: true
        printErrors: false
        onFileChanged: stream.reload()
        onLoaded: root.feed(stream.text())
        onLoadFailed: root.ready = true
    }

    FileView {
        id: hand
        path: root.handPath
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const v = JSON.parse(hand.text());
                if (v && typeof v === "object")
                    root.learned = v;
            } catch (e) {}
        }
    }

    Timer {
        id: settle
        interval: 420
        onTriggered: root.finish()
    }

    Timer {
        id: shotDelay
        property string geom: ""
        interval: 120
        onTriggered: Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/capture/screenshot.sh", "geom", shotDelay.geom])
    }

    NumberAnimation { id: dimIn; target: root; property: "dim"; to: 1; duration: 260; easing.type: Easing.OutCubic }
    NumberAnimation { id: dimOut; target: root; property: "dim"; to: 0; duration: 420; easing.type: Easing.InOutQuad }

    SequentialAnimation {
        id: outro
        NumberAnimation { target: root; property: "seal"; from: 0; to: 1; duration: 230; easing.type: Easing.OutCubic }
        PauseAnimation { duration: 380 }
        ScriptAction { script: root.run() }
        ParallelAnimation {
            NumberAnimation { target: root; property: "fade"; from: 0; to: 1; duration: 700; easing.type: Easing.InOutSine }
            NumberAnimation { target: root; property: "dim"; to: 0; duration: 560; easing.type: Easing.InOutQuad }
        }
        ScriptAction { script: root.clear() }
    }

    SequentialAnimation {
        id: failFx
        ParallelAnimation {
            NumberAnimation { target: root; property: "fade"; from: 0; to: 1; duration: 900; easing.type: Easing.InQuad }
            SequentialAnimation {
                PauseAnimation { duration: 160 }
                NumberAnimation { target: root; property: "hint"; from: 0; to: 1; duration: 1100; easing.type: Easing.Linear }
            }
        }
        PauseAnimation { duration: 1500 }
        ParallelAnimation {
            NumberAnimation { target: root; property: "hint"; to: 0; duration: 420; easing.type: Easing.InOutQuad }
            NumberAnimation { target: root; property: "dim"; to: 0; duration: 520; easing.type: Easing.InOutQuad }
        }
        ScriptAction { script: root.clear() }
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-rune"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        screen: root.scr
        visible: root.live && root.scr !== null
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"
        mask: Region {}

        readonly property real ox: root.scr ? root.scr.x : 0
        readonly property real oy: root.scr ? root.scr.y : 0

        Rectangle {
            anchors.fill: parent
            color: "#05050a"
            opacity: 0.62 * root.dim
        }

        Item {
            id: sheet
            anchors.fill: parent
            readonly property bool fail: root.mode === "fail"
            opacity: fail ? 1 - root.fade * 0.92 : 1 - root.fade
            y: fail ? root.fade * root.fade * 46 : -root.fade * 26
            scale: fail ? 1 : 1 + root.fade * 0.06
            transformOrigin: Item.Center
            visible: root.strokes.length > 0

            Canvas {
                id: ink
                anchors.fill: parent
                renderStrategy: Canvas.Cooperative
                visible: false

                property bool full: true
                property var done: []
                property int closed: 0

                function wipe() {
                    ink.full = true;
                    ink.done = [];
                    ink.closed = 0;
                }

                onPaint: {
                    const ctx = getContext("2d");
                    const list = root.strokes;
                    const nClosed = list.length - (root.ended ? 0 : 1);
                    if (nClosed !== ink.closed || list.length < ink.done.length)
                        ink.full = true;
                    if (ink.full) {
                        ctx.reset();
                        ink.done = [];
                        ink.full = false;
                    }
                    ink.closed = nClosed;
                    const done = ink.done.slice();
                    for (let s = 0; s < list.length; s++) {
                        const isClosed = s < nClosed;
                        const from = done[s] === undefined ? 0 : done[s];
                        if (from === -1)
                            continue;
                        const pts = list[s].map(p => ({ x: p.x - win.ox, y: p.y - win.oy }));
                        Lib.brush(ctx, pts, Lib.widths(pts, isClosed), from, pts.length - 1, 1, s + 1);
                        done[s] = isClosed ? -1 : pts.length - 1;
                    }
                    ink.done = done;
                }

                Connections {
                    target: root
                    function onStrokesChanged() {
                        if (root.strokes.length === 0)
                            ink.wipe();
                        ink.requestPaint();
                    }
                    function onEndedChanged() { ink.requestPaint(); }
                }
            }

            MultiEffect {
                source: ink
                anchors.fill: ink
                blurEnabled: true
                blurMax: 48
                blur: sheet.fail ? Math.min(1, root.fade * 1.3) : root.fade
                shadowEnabled: true
                shadowColor: Qt.rgba(1, 1, 1, 0.22)
                shadowBlur: 0.7
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0
            }
        }

        Item {
            id: hanko
            readonly property real size: 62
            x: Math.min(win.width - size - 24, root.box.x + root.box.w - win.ox + 18)
            y: Math.min(win.height - size - 24, Math.max(24, root.box.y + root.box.h - win.oy - size * 0.35))
            width: size
            height: size
            visible: root.mode === "seal" && root.seal > 0
            opacity: Math.min(1, root.seal * 1.6) * (1 - root.fade)
            scale: 1.55 - 0.55 * root.seal
            rotation: -7

            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: parent.height
                radius: 7
                color: "#b3261e"
                opacity: 0.35 * (1 - root.seal)
                scale: 1 + 0.35 * root.seal
            }

            Rectangle {
                anchors.fill: parent
                radius: 7
                color: "#b3261e"

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 5
                    radius: 4
                    color: "transparent"
                    border.width: 1.6
                    border.color: Qt.rgba(0.96, 0.91, 0.84, 0.75)
                }

                Text {
                    anchors.centerIn: parent
                    text: root.acts[root.act] ? root.acts[root.act].glyph : ""
                    color: "#f4e9d8"
                    font.family: Fonts.glyph
                    font.pixelSize: 28
                }

                Repeater {
                    model: 7
                    Rectangle {
                        required property int index
                        x: 4 + Lib.hash(index, 2) * 50
                        y: 4 + Lib.hash(3, index) * 50
                        width: 2 + Lib.hash(index, 9) * 4
                        height: width
                        radius: width / 2
                        color: "#05050a"
                        opacity: 0.22
                    }
                }
            }
        }

        Grid {
            id: legend
            columns: 7
            columnSpacing: 26
            rowSpacing: 22
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.round(win.height * 0.62)
            visible: root.hint > 0.001
            opacity: root.mode === "fail" ? 1 : root.hint

            Repeater {
                model: root.legendRunes

                Column {
                    id: cell
                    required property string modelData
                    required property int index
                    readonly property real k: Math.max(0, Math.min(1, root.hint * 2.2 - index * 0.075))
                    spacing: 8
                    opacity: Math.min(1, cell.k * 2.5)
                    width: 74

                    Canvas {
                        id: glyphInk
                        width: 74
                        height: 58
                        renderStrategy: Canvas.Cooperative
                        property real k: cell.k
                        onKChanged: requestPaint()

                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.reset();
                            const shape = Lib.shape(cell.modelData);
                            if (!shape.length)
                                return;
                            let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
                            for (const s of shape)
                                for (const p of s) {
                                    x0 = Math.min(x0, p.x); y0 = Math.min(y0, p.y);
                                    x1 = Math.max(x1, p.x); y1 = Math.max(y1, p.y);
                                }
                            const sz = Math.max(x1 - x0, y1 - y0) || 1;
                            const sc = 40 / sz;
                            const cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
                            const total = shape.reduce((n, s) => n + s.length, 0);
                            let budget = Math.floor(total * glyphInk.k);
                            for (let si = 0; si < shape.length && budget > 1; si++) {
                                const s = shape[si];
                                const n = Math.min(s.length, budget);
                                budget -= n;
                                const pts = [];
                                for (let i = 0; i < n; i++)
                                    pts.push({ x: 37 + (s[i].x - cx) * sc, y: 29 + (s[i].y - cy) * sc });
                                const ws = [];
                                for (let i = 0; i < n; i++) {
                                    const u = i / Math.max(1, s.length - 1);
                                    ws.push(5.2 * (0.35 + 0.65 * Math.sin(Math.PI * Math.min(1, 0.15 + u * 0.85))));
                                }
                                Lib.brush(ctx, pts, ws, 0, n - 1, 0.95, si + 7);
                            }
                        }
                    }

                    Text {
                        width: 74
                        horizontalAlignment: Text.AlignHCenter
                        text: I18n.t(cell.modelData === "right" ? "rune.desks" : root.acts[cell.modelData].key)
                        color: Qt.rgba(1, 1, 1, 0.62)
                        font.family: Fonts.display
                        font.pixelSize: 11
                        font.letterSpacing: 0.6
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
