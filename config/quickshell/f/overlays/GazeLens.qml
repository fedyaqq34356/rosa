import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Shapes as Vec
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    property var sample: []
    readonly property bool alive: Gaze.phase !== "idle" || scene.opacity > 0.01
    onAliveChanged: Gaze.shown = root.alive
    Component.onCompleted: { Gaze.shown = root.alive; IslandBus.watch++; }
    Component.onDestruction: { Gaze.shown = false; IslandBus.watch--; }

    PanelWindow {
        id: win
        screen: root.only ?? Quickshell.screens.find(s => s.name === Gaze.output) ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-gaze"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.only || Gaze.phase === "idle" ? WlrKeyboardFocus.None : Gaze.phase !== "show" ? WlrKeyboardFocus.Exclusive : scene.tongue ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        mask: Region { item: Gaze.phase === "draw" ? pad : Gaze.phase === "show" ? (scene.tongue ? sheet : card) : null }

        Item {
            id: scene
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Gaze.cancel()

            property bool tongue: false
            property var fact: null
            property string text: ""
            property string note: Gaze.note
            property rect spot: Qt.rect(0, 0, 0, 0)

            opacity: Gaze.phase === "idle" ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 340; easing.type: Easing.InOutSine } }

            function follow() {
                if (Gaze.phase === "draw") { fade.stop(); thread.lit = 1; card.poured = false; thread.clear(); thread.ink = root.sample; scene.spot = Qt.rect(0, 0, 0, 0); return; }
                if (Gaze.phase === "read") {
                    scene.tongue = Gaze.kind === "tongue";
                    scene.spot = Gaze.area;
                    fade.stop(); thread.lit = 1; card.poured = false;
                    const m = scene.tongue ? 5 : 3;
                    thread.flowTo(Qt.rect(Gaze.area.x - m, Gaze.area.y - m, Gaze.area.width + 2 * m, Gaze.area.height + 2 * m), 14, 520);
                }
                if (Gaze.phase === "show" && !scene.tongue) {
                    scene.fact = Gaze.fact;
                    scene.text = Gaze.text;
                    card.poured = true;
                    thread.flowTo(Qt.rect(card.x, card.y, card.width, card.height), card.rad, 720);
                    fade.to = 0;
                    fade.restart();
                } else if (Gaze.phase === "show") {
                    fade.to = 0;
                    fade.restart();
                }
            }
            Component.onCompleted: scene.follow()
            Connections { target: Gaze; function onPhaseChanged() { scene.follow(); } }

            Rectangle {
                anchors.fill: parent
                color: "#000000"
                opacity: Gaze.phase === "draw" ? 0.22 : Gaze.phase === "read" ? 0.12 : 0
                visible: opacity > 0.003
                Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.InOutSine } }
            }
            Item {
                id: ember
                property real k: Gaze.phase === "draw" && pad.containsMouse ? 1 : 0
                Behavior on k { NumberAnimation { duration: 380; easing.type: Easing.InOutSine } }
                x: pad.mouseX; y: pad.mouseY
                visible: ember.k > 0.003
                opacity: ember.k
                Behavior on x { enabled: ember.k > 0.05; SmoothedAnimation { velocity: -1; duration: 110 } }
                Behavior on y { enabled: ember.k > 0.05; SmoothedAnimation { velocity: -1; duration: 110 } }
                Vec.Shape {
                    x: -90; y: -90
                    width: 180; height: 180
                    preferredRendererType: Vec.Shape.CurveRenderer
                    Vec.ShapePath {
                        strokeWidth: -1
                        fillGradient: Vec.RadialGradient {
                            centerX: 90; centerY: 90; focalX: 90; focalY: 90; centerRadius: 90
                            GradientStop { position: 0; color: Colors.alpha(Colors.accent, pad.pressed ? 0.42 : 0.30) }
                            GradientStop { position: 0.35; color: Colors.alpha(Colors.accent, 0.10) }
                            GradientStop { position: 1; color: "transparent" }
                        }
                        startX: 0; startY: 90
                        PathArc { x: 180; y: 90; radiusX: 90; radiusY: 90 }
                        PathArc { x: 0; y: 90; radiusX: 90; radiusY: 90 }
                    }
                }
            }

            Item {
                id: sheet
                x: scene.spot.x; y: scene.spot.y
                width: scene.spot.width; height: scene.spot.height
                visible: scene.tongue
                property real sweep: Gaze.phase === "show" && scene.tongue ? 1 : 0
                property bool peek: false
                Behavior on sweep { enabled: Gaze.phase === "show"; NumberAnimation { duration: 1100; easing.type: Easing.InOutSine } }
                readonly property real front: sheet.sweep * (sheet.height + 90)
                opacity: sheet.peek ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.InOutSine } }

                Repeater {
                    model: scene.tongue ? Gaze.blocks : []
                    delegate: Rectangle {
                        id: block
                        required property var modelData
                        readonly property real k: 1 / Gaze.scale
                        readonly property real px: modelData.px * k
                        x: modelData.x * k - 3
                        y: modelData.y * k - 3
                        width: Math.min(sheet.width - x, Math.max(modelData.w * k * (modelData.rows > 1 ? 1.02 : 1.35), 40) + 6)
                        height: modelData.h * k + 6
                        radius: 4
                        color: modelData.bg
                        opacity: Math.max(0, Math.min(1, (sheet.front - y) / 90))
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 3; anchors.rightMargin: 3
                            verticalAlignment: Text.AlignVCenter
                            text: block.modelData.said || ""
                            color: block.modelData.fg
                            wrapMode: Text.Wrap
                            font.family: Fonts.display
                            font.pixelSize: Math.max(9, Math.round(block.px * 1.06))
                            fontSizeMode: Text.Fit
                            minimumPixelSize: 8
                            lineHeight: block.modelData.rows > 1 ? Math.min(1.5, Math.max(0.9, block.modelData.h / block.modelData.rows / block.modelData.px / 1.12)) : 1
                        }
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 70
                    y: sheet.front - 70
                    visible: sheet.sweep > 0 && sheet.sweep < 1
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 0.85; color: Colors.alpha(Colors.accent, 0.20) }
                        GradientStop { position: 1; color: "transparent" }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    pressAndHoldInterval: 220
                    property bool was: false
                    onPressed: was = false
                    onPressAndHold: { was = true; sheet.peek = true; }
                    onReleased: sheet.peek = false
                    onCanceled: sheet.peek = false
                    onClicked: e => {
                        if (was) return;
                        if (e.button === Qt.LeftButton) Gaze.copy(Gaze.blocks.map(b => b.said).join("\n"));
                        Gaze.cancel();
                    }
                }
            }

            Item {
                id: card
                readonly property real rad: 26
                readonly property bool under: scene.spot.y + scene.spot.height + 14 + height < win.height - 12
                width: Math.min(520, Math.max(280, Math.max(head.implicitWidth, tail.implicitWidth) + 152))
                readonly property real k: thread.k
                function soft(a, b) { const t = Math.max(0, Math.min(1, (card.k - a) / (b - a))); return t * t * (3 - 2 * t); }
                height: 84
                x: Math.max(12, Math.min(win.width - width - 12, scene.spot.x + scene.spot.width / 2 - width / 2))
                y: under ? scene.spot.y + scene.spot.height + 14 : Math.max(60, scene.spot.y - 14 - height)
                visible: !scene.tongue && card.poured
                property bool poured: false
                opacity: card.poured ? 1 : 0

                readonly property string sort: scene.fact ? scene.fact.kind : "text"
                readonly property string glyph: ({ date: "󰃰", price: "󰄔", address: "󰍎", error: "󰍉", url: "󰖟", email: "󰇮", phone: "󰏲", code: "󰌾", track: "󰏗", math: "󰃬" })[card.sort] || "󰆏"

                function day(ms, whole) {
                    const d = new Date(ms), n = new Date();
                    const gap = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(n.getFullYear(), n.getMonth(), n.getDate())) / 86400000);
                    const name = gap === 0 ? I18n.t("gaze.today") : gap === 1 ? I18n.t("gaze.tomorrow")
                        : d.toLocaleDateString(Qt.locale(I18n.lang), gap > 0 && gap < 7 ? "dddd" : "d MMMM");
                    return whole ? name : name + ", " + Qt.formatTime(d, "HH:mm");
                }
                readonly property string headline: {
                    const f = scene.fact;
                    if (!f) return scene.text.replace(/\s+/g, " ");
                    if (f.kind === "date") return card.day(f.at, f.whole);
                    if (f.kind === "price" && scene.note !== "") return scene.note;
                    if (f.kind === "math") return "= " + f.value;
                    if (f.kind === "error") return f.query || f.text;
                    return f.code || f.number || f.text;
                }
                readonly property string deed: {
                    const f = scene.fact;
                    if (!f) return I18n.t("gaze.do.copy");
                    if (f.kind === "date") return f.past ? I18n.t("gaze.do.copy") : I18n.t("gaze.do.date");
                    if (["address", "error", "url", "email", "track"].indexOf(f.kind) >= 0) return I18n.t("gaze.do." + f.kind);
                    return I18n.t("gaze.do.copy");
                }

                BlackGlass {
                    readonly property real far: 1 - card.k
                    x: (scene.spot.x - card.x) * far
                    y: (scene.spot.y - card.y) * far
                    width: card.width + (scene.spot.width - card.width) * far
                    height: card.height + (scene.spot.height - card.height) * far
                    opacity: card.soft(0.25, 0.8)
                    rad: card.rad
                    lampK: 0.35 + 0.35 * glow.k
                    lamp: Qt.vector4d(46, height / 2, 0, 1)
                }
                HoverHandler { id: over; onHoveredChanged: Gaze.held = hovered }
                QtObject { id: glow; property real k: over.hovered ? 1 : 0; Behavior on k { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } } }

                Text {
                    x: 28
                    anchors.verticalCenter: parent.verticalCenter
                    text: card.glyph
                    opacity: card.soft(0.7, 1)
                    color: Qt.tint("#ffffff", Colors.alpha(Colors.accent, 0.55))
                    font.family: Fonts.glyph
                    font.pixelSize: 28
                }
                Column {
                    x: 74
                    width: card.width - x - 72
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    opacity: card.soft(0.75, 1)
                    Text {
                        id: head
                        width: parent.width
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: card.headline
                        color: "#ffffff"
                        font.family: Fonts.display
                        font.features: { "tnum": 1 }
                        font.pixelSize: 21
                        font.weight: Font.DemiBold
                    }
                    Text {
                        id: tail
                        width: parent.width
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: {
                            const f = scene.fact;
                            const more = f && f.kind === "date" ? f.title || "" : f && f.kind === "price" && scene.note !== "" || f && f.kind === "math" ? f.text : "";
                            return more !== "" ? card.deed + "  ·  " + more : card.deed;
                        }
                        color: Qt.rgba(1, 1, 1, 0.62)
                        font.family: Fonts.display
                        font.pixelSize: 14
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: e => { if (e.button === Qt.RightButton) Gaze.cancel(); else Gaze.act(); }
                }
                Item {
                    anchors.right: parent.right
                    width: 66; height: parent.height
                    opacity: card.soft(0.8, 1)
                    Text {
                        anchors.centerIn: parent
                        text: "󰗊"
                        color: "#ffffff"
                        opacity: tr.containsMouse ? 1 : 0.5
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                        font.family: Fonts.glyph
                        font.pixelSize: 21
                    }
                    MouseArea { id: tr; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: Gaze.toTongue() }
                }
            }

            GazeThread {
                id: thread
                anchors.fill: parent
                wide: 2
                property real lit: 1
                opacity: thread.lit * wait.k
                NumberAnimation { id: fade; target: thread; property: "lit"; duration: 900; easing.type: Easing.InOutSine }
                SequentialAnimation {
                    id: wait
                    property real k: 1
                    running: Gaze.phase === "read"
                    onStopped: wait.k = 1
                    loops: Animation.Infinite
                    NumberAnimation { target: wait; property: "k"; from: 1; to: 0.55; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { target: wait; property: "k"; from: 0.55; to: 1; duration: 900; easing.type: Easing.InOutSine }
                }
            }

            MouseArea {
                id: pad
                anchors.fill: parent
                enabled: Gaze.phase === "draw"
                visible: enabled
                hoverEnabled: true
                cursorShape: Qt.CrossCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property var pts: []
                function add(x, y) {
                    const l = pad.pts[pad.pts.length - 1];
                    if (l && Math.hypot(l.x - x, l.y - y) < 3) return;
                    pad.pts.push(Qt.point(x, y));
                    thread.ink = pad.pts.slice();
                }
                onPressed: e => {
                    if (e.button === Qt.RightButton) { Gaze.cancel(); return; }
                    thread.clear();
                    pad.pts = [];
                    pad.add(e.x, e.y);
                }
                onPositionChanged: e => { if (pad.pressed) pad.add(e.x, e.y); }
                onReleased: e => {
                    if (e.button !== Qt.LeftButton || pad.pts.length < 2) { if (e.button === Qt.LeftButton) Gaze.cancel(); return; }
                    let x0 = 1e9, y0 = 1e9, x1 = 0, y1 = 0;
                    for (const p of pad.pts) { x0 = Math.min(x0, p.x); y0 = Math.min(y0, p.y); x1 = Math.max(x1, p.x); y1 = Math.max(y1, p.y); }
                    x0 = Math.max(0, x0); y0 = Math.max(0, y0);
                    x1 = Math.min(win.width, x1); y1 = Math.min(win.height, y1);
                    Gaze.take(x0, y0, x1 - x0, y1 - y0);
                }
            }
        }
    }
}
