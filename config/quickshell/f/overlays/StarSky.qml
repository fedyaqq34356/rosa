import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    readonly property bool alive: Stars.phase !== "idle" || life.value > 0.005 || fly.running
    onAliveChanged: Stars.shown = root.alive
    Component.onCompleted: { Stars.shown = root.alive; IslandBus.watch++; }
    Component.onDestruction: { Stars.shown = false; IslandBus.watch--; }

    PanelWindow {
        id: win
        screen: root.only ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-stars"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Stars.phase === "sky" && !root.only ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        mask: Region { item: Stars.phase === "sky" ? sky : null }

        Item {
            id: sky
            anchors.fill: parent
            focus: true
            Keys.onPressed: e => {
                e.accepted = true;
                if (e.key === Qt.Key_Escape) Stars.close();
                else if (e.key === Qt.Key_Left || e.key === Qt.Key_Up) Stars.step(-1);
                else if (e.key === Qt.Key_Right || e.key === Qt.Key_Down) Stars.step(1);
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) Stars.enter();
                else if (e.key === Qt.Key_Delete) Stars.forget();
                else e.accepted = false;
            }

            readonly property real pw: 760
            readonly property real ph: 480
            property bool laid: false
            readonly property bool sized: width > 100 && height > 100
            onSizedChanged: if (sky.sized && Stars.phase === "sky" && !sky.laid) Qt.callLater(() => { if (!sky.laid) sky.lay(true); })
            readonly property real px: (width - pw) / 2
            readonly property real py: (height - ph) / 2
            readonly property int most: 12

            property var from: []
            property var goal: []
            property var ties: []
            property real m: 1
            property real tie: 0
            property int near: -1
            property real drift: 0
            NumberAnimation { id: fly; target: sky; property: "m"; from: 0; to: 1; duration: 900; easing.type: Easing.InOutCubic }
            SequentialAnimation {
                id: weave
                PropertyAction { target: sky; property: "tie"; value: 0 }
                PauseAnimation { duration: 620 }
                NumberAnimation { target: sky; property: "tie"; from: 0; to: 1; duration: 900; easing.type: Easing.InOutSine }
            }
            Behavior on drift { NumberAnimation { duration: 1100; easing.type: Easing.InOutCubic } }

            function screenSpot(w) { return { x: w.x + w.w / 2, y: w.y + w.h / 2, b: 1 }; }
            function plate(list) {
                const s = win.screen, sw = s ? s.width : 1920, sh = s ? s.height : 1080, r = [];
                for (const w of list)
                    r.push({ x: sky.px + 90 + (sky.pw - 180) * Math.max(0, Math.min(1, (w.x + w.w / 2) / sw)),
                             y: sky.py + 62 + (sky.ph - 208) * Math.max(0, Math.min(1, (w.y + w.h / 2) / sh)), b: 1 });
                for (let i = 0; i < r.length; i++) {
                    r[i].x += 46 * Math.sin(i * 2.4 + 0.7 + r.length); r[i].y += 34 * Math.cos(i * 1.9 + r.length * 0.6);
                }
                for (let n = 0; n < 24; n++)
                    for (let i = 0; i < r.length; i++)
                        for (let j = 0; j < i; j++) {
                            let dx = r[i].x - r[j].x, dy = r[i].y - r[j].y, d = Math.hypot(dx, dy);
                            if (d >= 92) continue;
                            if (d < 1) { dx = Math.cos(i * 2.1); dy = Math.sin(i * 2.1); d = 1; }
                            const k = (92 - d) / 2 / d;
                            r[i].x += dx * k; r[i].y += dy * k; r[j].x -= dx * k; r[j].y -= dy * k;
                        }
                for (const p of r) {
                    p.x = Math.max(sky.px + 62, Math.min(sky.px + sky.pw - 62, p.x));
                    p.y = Math.max(sky.py + 54, Math.min(sky.py + sky.ph - 136, p.y));
                }
                return r;
            }
            function threads(p) {
                const inn = [0], out = [], r = [];
                for (let i = 1; i < p.length; i++) out.push(i);
                while (out.length) {
                    let best = 1e9, a = 0, b = 0;
                    for (const i of inn) for (const j of out) {
                        const d = Math.hypot(p[i].x - p[j].x, p[i].y - p[j].y);
                        if (d < best) { best = d; a = i; b = j; }
                    }
                    r.push([a, b]); inn.push(b); out.splice(out.indexOf(b), 1);
                }
                return r;
            }
            function here(i) {
                const a = sky.from[i], b = sky.goal[i];
                return a && b ? { x: Motion.mix(a.x, b.x, sky.m), y: Motion.mix(a.y, b.y, sky.m), b: Motion.mix(a.b, b.b, sky.m) } : { x: sky.width / 2, y: sky.height / 2, b: 0 };
            }
            function send(list, fromList) {
                const f = [], g = [];
                for (let i = 0; i < sky.most; i++) {
                    const h = sky.here(i), to = list[i];
                    f.push(fromList ? fromList[i] ?? { x: sky.width / 2, y: sky.height / 2, b: 0 }
                        : h.b < 0.02 && to ? { x: sky.width / 2, y: sky.py + sky.ph * 0.4, b: 0 } : h);
                    g.push(to ?? { x: f[i].x, y: f[i].y, b: 0 });
                }
                fly.stop();
                sky.from = f; sky.goal = g; sky.m = 0;
                fly.start();
            }
            function lay(first) {
                if (!sky.sized) return;
                sky.laid = true;
                const list = Stars.set.windows.slice(0, sky.most), p = sky.plate(list);
                sky.near = -1;
                sky.send(p, first ? list.map(w => { const s = sky.screenSpot(w); if (!Stars.present) s.b = 0; return s; }) : null);
                sky.ties = sky.threads(p);
                weave.restart();
                sky.drift = Stars.at * 130;
            }
            Connections {
                target: Stars
                function onTurned() { sky.lay(!sky.laid); }
                function onSaved() { pulse.restart(); }
                function onPhaseChanged() {
                    if (Stars.phase === "launch") { weave.stop(); fade.restart(); sky.send(Stars.set.windows.slice(0, sky.most).map(sky.screenSpot), null); gone.restart(); }
                    else if (Stars.phase === "sky") gone.stop();
                    else if (Stars.phase === "idle" && sky.goal.length && !gone.running) {
                        weave.stop(); fade.restart();
                        sky.send(Stars.present ? Stars.now.map(w => { const s = sky.screenSpot(w); s.b = 0; return s; }) : [], null);
                    }
                }
            }
            NumberAnimation { id: fade; target: sky; property: "tie"; to: 0; duration: 260; easing.type: Easing.OutCubic }
            SequentialAnimation {
                id: gone
                PauseAnimation { duration: 1250 }
                ScriptAction { script: { sky.send([], null); Stars.close(); } }
            }

            MorphSpring { id: life; response: 0.7; damping: 1; closeMs: 520; softClose: true; target: Stars.phase === "sky" ? 1 : 0 }

            property real t: 0
            NumberAnimation on t { running: root.alive; from: 0; to: 900; duration: 900000 }

            Item {
                id: slab
                readonly property real g: Math.max(0, life.value)
                anchors.centerIn: parent
                width: Motion.mix(120, sky.pw, g)
                height: Motion.mix(90, sky.ph, g)
                opacity: Math.min(1, g * 2.2)
                BlackGlass { id: glass; anchors.fill: parent; rad: Math.min(72, height / 2); lampK: 0.35; lamp: Qt.vector4d(width / 2, height, 0, 1) }
                ShaderEffect {
                    id: deep
                    anchors.fill: parent
                    property real t: sky.t
                    property real rad: glass.rad
                    property real ring: 0
                    property vector2d size: Qt.vector2d(width, height)
                    property vector2d shift: Qt.vector2d(sky.drift, 0)
                    property color tint: Colors.accent
                    fragmentShader: Quickshell.shellPath("design/shaders/sky.frag.qsb")
                    SequentialAnimation {
                        id: pulse
                        NumberAnimation { target: deep; property: "ring"; from: 0; to: 1; duration: 1500; easing.type: Easing.OutSine }
                        PropertyAction { target: deep; property: "ring"; value: 0 }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: Stars.phase === "sky"
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property real roll: 0
                function inside(x, y) { return x > sky.px && x < sky.px + sky.pw && y > sky.py && y < sky.py + sky.ph; }
                cursorShape: inside(mouseX, mouseY) ? Qt.PointingHandCursor : Qt.ArrowCursor
                onPositionChanged: e => {
                    let best = 70, who = -1;
                    for (let i = 0; i < Math.min(sky.most, Stars.set.windows.length); i++) {
                        const p = sky.here(i), d = Math.hypot(p.x - e.x, p.y - e.y);
                        if (d < best) { best = d; who = i; }
                    }
                    sky.near = who;
                }
                onWheel: e => {
                    roll += e.angleDelta.y || -e.angleDelta.x;
                    if (Math.abs(roll) >= 120) { Stars.step(roll > 0 ? -1 : 1); roll = 0; }
                }
                onClicked: e => {
                    if (!inside(e.x, e.y)) Stars.close();
                    else if (e.button === Qt.RightButton) Stars.forget();
                    else Stars.enter();
                }
            }

            Repeater {
                model: sky.ties
                delegate: Rectangle {
                    id: tie
                    required property var modelData
                    required property int index
                    readonly property var a: sky.here(tie.modelData[0])
                    readonly property var b: sky.here(tie.modelData[1])
                    readonly property real len: Math.hypot(b.x - a.x, b.y - a.y)
                    readonly property real part: Math.max(0, Math.min(1, sky.tie * (sky.ties.length + 1) / 2 - tie.index / 2))
                    x: a.x; y: a.y - 0.75
                    width: Math.max(0, len * part)
                    height: 1.5
                    antialiasing: true
                    transformOrigin: Item.Left
                    rotation: Math.atan2(b.y - a.y, b.x - a.x) * 180 / Math.PI
                    opacity: 0.55 * tie.part
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#ffffff" }
                        GradientStop { position: 0.5; color: Qt.rgba(Colors.accent.r, Colors.accent.g, Colors.accent.b, 0.55) }
                        GradientStop { position: 1; color: "#ffffff" }
                    }
                }
            }

            Repeater {
                model: sky.most
                delegate: BlackGlass {
                    id: drop
                    required property int index
                    readonly property var p: sky.here(drop.index)
                    readonly property real off: Math.max(Math.abs(p.x - sky.width / 2) - slab.width / 2, Math.abs(p.y - sky.height / 2) - slab.height / 2)
                    readonly property real k: Math.max(0, Math.min(1, (drop.off + 40) / 70))
                    width: 24 + 30 * k; height: width
                    rad: width / 2
                    x: p.x - width / 2; y: p.y - height / 2
                    opacity: k * p.b
                    visible: opacity > 0.01
                }
            }

            Repeater {
                model: sky.most
                delegate: ShaderEffect {
                    id: star
                    required property int index
                    readonly property var p: sky.here(star.index)
                    property real t: sky.t
                    property real seed: star.index * 0.37 + 0.1
                    property real lit: sky.near === star.index ? 1 : 0
                    property color tint: Colors.accent
                    Behavior on lit { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                    width: 108 + 34 * lit + 40 * Math.sin(Math.PI * sky.m); height: width
                    x: p.x - width / 2; y: p.y - height / 2
                    opacity: p.b
                    visible: opacity > 0.01
                    fragmentShader: Quickshell.shellPath("design/shaders/star.frag.qsb")
                }
            }

            Column {
                id: words
                x: sky.px + 48
                width: sky.pw - 96
                y: sky.py + sky.ph - 104
                spacing: 5
                opacity: Math.max(0, Math.min(1, life.value * 3 - 2)) * change
                property real change: 1
                property string head: ""
                property string line: ""
                readonly property var pointed: sky.near >= 0 ? Stars.set.windows[sky.near] ?? null : null
                function about(w) {
                    const r = w && w.cwd ? Stars.repos[w.cwd] : null;
                    if (!r) return "";
                    const s = [];
                    if (r.branch) s.push(r.branch);
                    if (r.changed > 0) s.push(I18n.t("stars.changed").arg(r.changed));
                    if (r.newest) s.push(r.newest.split("/").pop());
                    return s.join("  ·  ");
                }
                readonly property var project: Stars.now.find(w => w.cwd && Stars.repos[w.cwd] && Stars.repos[w.cwd].branch) ?? null
                readonly property string wantHead: words.pointed ? (words.pointed.cwd ? words.pointed.cwd.split("/").pop() : words.pointed.class.split(".").pop())
                    : Stars.present ? (words.project ? I18n.t("stars.stopped").arg(words.project.cwd.split("/").pop()) : I18n.t("stars.now")) : Stars.set.name
                readonly property string wantLine: words.pointed ? (words.about(words.pointed) || (words.pointed.cwd ? words.pointed.class : ""))
                    : Stars.present ? (words.about(words.project) || I18n.t("stars.keep")) : I18n.t("stars.open").arg(new Date(Stars.set.at || 0).toLocaleString(Qt.locale(I18n.lang), "d MMM, HH:mm"))
                onWantHeadChanged: swap.restart()
                onWantLineChanged: swap.restart()
                Component.onCompleted: { head = wantHead; line = wantLine; }
                SequentialAnimation {
                    id: swap
                    NumberAnimation { target: words; property: "change"; to: 0; duration: 130; easing.type: Easing.OutCubic }
                    ScriptAction { script: { words.head = words.wantHead; words.line = words.wantLine; } }
                    NumberAnimation { target: words; property: "change"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    text: words.head; color: "#ffffff"; elide: Text.ElideRight
                    font.family: Fonts.display; font.pixelSize: 24; font.weight: Font.Medium
                }
                Text {
                    width: parent.width; horizontalAlignment: Text.AlignHCenter
                    text: words.line; color: Qt.rgba(1, 1, 1, 0.62); elide: Text.ElideRight
                    font.family: Fonts.display; font.pixelSize: 14
                }
            }
        }
    }
}
