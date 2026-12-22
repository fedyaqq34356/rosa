import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property bool shown: false
    property int selected: 0
    property string filter: ""
    property var screenOverride: null
    property int picked: -1
    property var pickedTop: null

    readonly property real g: Math.max(0, life.value)
    property bool gulped: true
    Component.onDestruction: IslandBus.reachFrom(root, 0, 0)
    onGChanged: { IslandBus.reachFrom(root, root.cardW, root.g); if (!root.shown && !root.gulped && root.g < 0.1) { root.gulped = true; Emergence.swallow(); } }
    readonly property bool alive: root.shown || life.value > 0.004
    readonly property bool holding: !root.shown && life.value > 0.14

    readonly property real cardW: 560
    readonly property real cardH: 350
    readonly property real sideK: 0.64
    readonly property real topPad: 28
    readonly property real titleH: 84

    function clamp01(x) { return Math.max(0, Math.min(1, x)); }

    function ease(a, b, x) {
        const t = root.clamp01((x - a) / (b - a));
        return t * t * (3 - 2 * t);
    }

    function easeIn(a, b, x) {
        const t = root.clamp01((x - a) / (b - a));
        return t * t * t;
    }

    function xOff(d) {
        const a = Math.abs(d);
        const s = d < 0 ? -1 : 1;
        const sideW = root.cardW * root.sideK;
        const first = root.cardW / 2 + 36 + sideW / 2;
        return s * (a <= 1 ? a * first : first + (a - 1) * sideW * 0.40);
    }

    function scaleAt(d) {
        const a = Math.abs(d);
        return a <= 1 ? 1 - (1 - root.sideK) * a : root.sideK - 0.08 * Math.min(a - 1, 2);
    }

    MorphSpring {
        id: life
        target: 0
        response: 0.74
        damping: 0.95
        closeMs: 640
        softClose: true
    }

    MorphSpring {
        id: pos
        springBack: true
        response: 0.42
        damping: 1.0
        epsilon: 0.0004
        target: root.selected
    }

    MorphSpring {
        id: lean
        springBack: true
        response: 0.42
        damping: 0.9
        epsilon: 0.002
        target: 0
    }
    Timer { id: leanBack; interval: 110; onTriggered: lean.target = 0 }

    Timer {
        id: launch
        interval: 16
        onTriggered: life.target = root.shown ? 1 : 0
    }

    property int orderTick: 0
    Timer {
        id: reorder
        interval: 70
        onTriggered: { root.orderTick++; root.pickStart(); }
    }

    readonly property var focusOrder: {
        void root.shown; void root.orderTick;
        const map = new Map();
        const list = Hyprland.toplevels ? Hyprland.toplevels.values : [];
        for (const t of list) {
            if (!t || !t.wayland)
                continue;
            const o = t.lastIpcObject;
            const f = o && o.focusHistoryID !== undefined ? o.focusHistoryID : 999;
            map.set(t.wayland, f);
        }
        return map;
    }

    property var frozen: []

    readonly property var windows: {
        if (!root.shown)
            return root.frozen;
        const all = ToplevelManager.toplevels.values.filter(t => t && t.title !== undefined);
        const ord = root.focusOrder;
        const idx = new Map();
        all.forEach((t, i) => idx.set(t, i));
        all.sort((a, b) => {
            const fa = ord.has(a) ? ord.get(a) : 999;
            const fb = ord.has(b) ? ord.get(b) : 999;
            return fa !== fb ? fa - fb : idx.get(a) - idx.get(b);
        });
        const q = root.filter.toLowerCase().trim();
        if (q === "")
            return all;
        return all.filter(t => (t.title || "").toLowerCase().includes(q)
                            || (t.appId || "").toLowerCase().includes(q));
    }

    readonly property var current: root.windows.length > 0
        ? root.windows[Math.max(0, Math.min(root.selected, root.windows.length - 1))] : null

    function workspaceOf(toplevel) {
        if (!toplevel || !Hyprland.toplevels)
            return -1;
        for (const t of Hyprland.toplevels.values) {
            if (t && t.wayland === toplevel) {
                const w = t.workspace;
                return w ? w.id : -1;
            }
        }
        return -1;
    }

    function toggle() { if (root.shown) root.close(); else root.shown = true; }
    function close()  { root.frozen = root.windows; root.shown = false; }

    onShownChanged: {
        if (root.shown)
            root.gulped = false;
        Sfx.panel(root.shown);
        if (root.shown) {
            root.filter = "";
            root.picked = -1;
            root.pickedTop = null;
            Hyprland.refreshToplevels();
            root.selected = 0;
            root.snap(0);
            Qt.callLater(root.pickStart);
            reorder.restart();
            launch.restart();
            Qt.callLater(root.takeFocus);
        } else {
            launch.stop();
            life.target = 0;
        }
    }

    function snap(s) {
        pos.settle(s);
        pos.target = Qt.binding(() => root.selected);
    }

    function pickStart() {
        const n = root.windows.length;
        const s = n > 1 ? 1 : 0;
        root.selected = s;
        root.snap(s);
    }

    property var focusTarget: null

    function takeFocus() {
        if (root.focusTarget)
            root.focusTarget.forceActiveFocus();
    }

    function activate(index) {
        const t = root.windows[index];
        if (!t)
            return;
        root.picked = index;
        root.pickedTop = t;
        root.close();
        t.activate();
    }

    function move(delta) {
        const n = root.windows.length;
        if (n === 0)
            return;
        const next = Math.max(0, Math.min(n - 1, root.selected + delta));
        if (next === root.selected) {
            lean.target = delta * 0.6;
            leanBack.restart();
            return;
        }
        root.selected = next;
        lean.target = delta;
        leanBack.restart();
    }

    function setFilter(f) {
        root.filter = f;
        root.selected = 0;
    }

    function esc(s) {
        return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    }

    function marked(s, glow) {
        const q = root.filter.trim();
        const src = String(s || "");
        if (q === "")
            return root.esc(src);
        const i = src.toLowerCase().indexOf(q.toLowerCase());
        if (i < 0)
            return root.esc(src);
        return root.esc(src.slice(0, i))
            + "<font color=\"" + glow + "\">" + root.esc(src.slice(i, i + q.length)) + "</font>"
            + root.esc(src.slice(i + q.length));
    }

    readonly property bool isle: !root.screenOverride
    readonly property bool busOn: root.isle && (root.shown || root.holding)

    Binding { target: IslandBus; property: "searching"; value: root.busOn; when: root.isle && root.alive }
    Binding { target: IslandBus; property: "searchScreen"; value: win.screen ? win.screen.name : ""; when: root.busOn }
    Binding { target: IslandBus; property: "query"; value: root.filter; when: root.busOn }
    Binding { target: IslandBus; property: "cursor"; value: root.filter.length; when: root.busOn }
    Binding { target: IslandBus; property: "mode"; value: "win"; when: root.busOn }
    Binding {
        target: IslandBus; property: "hint"; when: root.busOn
        value: root.windows.length > 0
            ? (Math.min(root.selected, root.windows.length - 1) + 1) + " / " + root.windows.length
            : (root.filter.trim() !== "" ? I18n.t("ov.noMatch") : I18n.t("ov.noWindows"))
    }
    Binding { target: IslandBus; property: "hintGlyph"; value: ""; when: root.busOn }
    Binding { target: IslandBus; property: "hue"; value: root.glow; when: root.busOn }
    Binding { target: IslandBus; property: "hueOn"; value: true; when: root.busOn }

    ArtTint {
        id: art
        source: root.current && root.current.appId
            ? Quickshell.iconPath(root.current.appId, "application-x-executable") : ""
        fallback: Colors.accent
    }
    property color glow: art.found ? art.color : Colors.accent
    Behavior on glow { ColorAnimation { duration: 900; easing.type: Easing.InOutCubic } }

    HyprlandFocusGrab {
        active: root.shown && root.isle
        windows: IslandBus.seekWin ? [win, IslandBus.seekWin] : [win]
        onCleared: root.close()
    }

    PanelWindow {
        WlrLayershell.namespace: "qs-overview"
        id: win
        screen: root.screenOverride || Focus.screen
        visible: root.alive
        focusable: root.isle

        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"

        Loader {
            anchors.fill: parent
            active: root.alive

            sourceComponent: Item {
                id: stage
                anchors.fill: parent

                readonly property bool known: IslandBus.isleW > 0 && win.screen
                                              && IslandBus.isleScreen === win.screen.name
                readonly property real cx: stage.known ? IslandBus.isleX + IslandBus.isleW / 2 : stage.width / 2
                readonly property real isleY: stage.known ? IslandBus.isleY : 6
                readonly property real isleH: stage.known ? IslandBus.isleH : IslandBus.searchH
                readonly property real base: stage.isleY + stage.isleH
                readonly property real isleW: stage.known ? IslandBus.isleW : IslandBus.searchW

                readonly property real bodyW: Math.min(stage.width - 160, 1500)
                readonly property real wantH: root.windows.length > 0
                    ? root.topPad + root.cardH + root.titleH : 132
                property real shownH: stage.wantH
                Behavior on shownH { NumberAnimation { duration: 520; easing.type: Easing.InOutCubic } }

                readonly property real g: root.g
                readonly property real pour: root.ease(0.0, 0.62, stage.g)
                readonly property real spread: root.ease(0.16, 1.0, stage.g)
                readonly property real stretch: lean.value

                readonly property real bw: Motion.mix(stage.isleW * 0.36, stage.bodyW, stage.spread)
                                           * (1 + 0.025 * Math.abs(stage.stretch))
                readonly property real bh: Motion.mix(6, stage.shownH, stage.pour)
                                           * (1 - 0.02 * Math.abs(stage.stretch))
                readonly property real by: Motion.mix(stage.base - 14, stage.base + 14, root.ease(0, 0.5, stage.g))
                readonly property real bx: stage.cx - stage.bw / 2 + 16 * stage.stretch

                readonly property real reelCx: stage.bodyW / 2
                readonly property real reelCy: root.topPad + root.cardH / 2

                Rectangle {
                    anchors.fill: parent
                    color: "#000000"
                    opacity: 0.30 * root.ease(0, 0.7, stage.g)

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.close()
                    }
                }

                RectangularShadow {
                    x: stage.bx
                    y: stage.by + 16
                    width: stage.bw
                    height: stage.bh
                    radius: 40
                    blur: 90
                    spread: -8
                    color: Colors.alpha(root.glow, 0.32)
                    opacity: stage.g
                    visible: opacity > 0.01
                }

                Item {
                    id: host
                    x: stage.cx - stage.bodyW / 2 - 80
                    y: stage.base - 24
                    width: stage.bodyW + 160
                    height: stage.shownH + 140

                    Item {
                        id: body
                        property bool isBlob: true
                        width: stage.bw
                        height: stage.bh
                        x: stage.bx - host.x
                        y: stage.by - host.y
                        visible: stage.g > 0.02
                    }

                    Item {
                        id: twin
                        property bool isBlob: true
                        width: Math.max(24, Math.min(stage.isleW - 44, 300))
                        height: 10
                        x: stage.cx - width / 2 - host.x
                        y: stage.base - 11 - host.y
                        visible: stage.g > 0.02
                    }
                }

                onBxChanged: goo.applySync()
                onByChanged: goo.applySync()
                onBwChanged: goo.applySync()
                onBhChanged: goo.applySync()
                onCxChanged: goo.applySync()

                Blobs {
                    id: goo
                    ghost: Prefs.liquid
                    host: host
                    fuse: 26
                    corner: 34
                    stroke: 0
                    shadow: false
                    fillColor: "black"
                    fillAlpha: 1
                    hoverColor: "black"
                    hoverAlpha: 1
                    strokeAlpha: 0
                    visible: count > 0 && stage.g > 0.02
                }

                LiquidSea {
                    id: sea
                    readonly property point at: goo.mapFromItem(palm.parent, palm.point.position.x, palm.point.position.y)
                    blobs: goo
                    visible: Prefs.liquid && goo.visible
                    poured: sea.visible
                    glow: root.glow
                    touching: palm.hovered
                    touchX: sea.at.x
                    touchY: sea.at.y
                    pressed: thumb.active || floor.pressed
                }

                FocusScope {
                    id: grab

                    Component.onCompleted: root.focusTarget = grab
                    Component.onDestruction: root.focusTarget = null
                    anchors.fill: parent
                    focus: true

                    Keys.onEscapePressed: root.close()
                    Keys.onLeftPressed: root.move(-1)
                    Keys.onRightPressed: root.move(1)
                    Keys.onUpPressed: root.move(-1)
                    Keys.onDownPressed: root.move(1)
                    Keys.onTabPressed: root.move(1)
                    Keys.onBacktabPressed: root.move(-1)
                    Keys.onReturnPressed: root.activate(root.selected)
                    Keys.onEnterPressed: root.activate(root.selected)
                    Keys.onPressed: event => {
                        if (event.key === Qt.Key_Home) {
                            root.move(-root.selected);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_End) {
                            root.move(root.windows.length - 1 - root.selected);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Backspace) {
                            if (root.filter !== "") {
                                root.setFilter(root.filter.slice(0, -1));
                                IslandBus.keyed(-1);
                            }
                            event.accepted = true;
                        } else if (event.text && event.text.length === 1
                                   && event.text.charCodeAt(0) >= 32) {
                            root.setFilter(root.filter + event.text);
                            IslandBus.keyed(1);
                            event.accepted = true;
                        }
                    }
                }

                ClippingRectangle {
                    id: shell

                    x: stage.bx
                    y: stage.by
                    width: stage.bw
                    height: stage.bh
                    radius: Math.min(34, height / 2)
                    color: "transparent"
                    visible: stage.g > 0.02

                    readonly property real t: shell.visible ? (Phase.ts % 14) / 14 * Math.PI * 2 : 0
                    PhaseHold { active: shell.visible && !Prefs.liquid; slow: true }

                    HoverHandler { id: palm }
                    PointHandler { id: thumb; acceptedButtons: Qt.LeftButton }

                    MouseArea { id: floor; anchors.fill: parent }

                    Item {
                        id: well
                        width: stage.bodyW
                        height: stage.shownH
                        x: (shell.width - stage.bodyW) / 2
                        y: 0
                        opacity: root.ease(0.3, 0.9, stage.g)

                        RectangularShadow {
                            visible: !Prefs.liquid
                            x: well.width * (0.18 + 0.08 * Math.sin(shell.t)) - 120
                            y: well.height * (0.30 + 0.12 * Math.cos(shell.t * 2)) - 110
                            width: 360
                            height: 260
                            radius: 130
                            blur: 140
                            color: Colors.alpha(root.glow, 0.22)
                        }
                        RectangularShadow {
                            visible: !Prefs.liquid
                            x: well.width * (0.72 + 0.08 * Math.cos(shell.t)) - 140
                            y: well.height * (0.56 + 0.14 * Math.sin(shell.t * 2 + 1)) - 120
                            width: 400
                            height: 260
                            radius: 130
                            blur: 150
                            color: Colors.alpha(Qt.lighter(root.glow, 1.3), 0.12)
                        }

                        RectangularShadow {
                            x: stage.reelCx - root.cardW / 2
                            y: root.topPad + 10
                            width: root.cardW
                            height: root.cardH
                            radius: 26
                            blur: 64
                            spread: 4
                            color: Colors.alpha(root.glow, 0.46)
                            opacity: root.windows.length > 0
                                ? root.ease(0.6, 1, stage.g) * root.clamp01(1 - Math.abs(pos.value - root.selected) * 1.6)
                                : 0
                        }

                        Repeater {
                            id: rep
                            model: ToplevelManager.toplevels

                            Item {
                                id: slot

                                required property var modelData
                                readonly property int vis: root.windows.indexOf(slot.modelData)
                                property int lastVis: 0
                                onVisChanged: if (slot.vis >= 0) slot.lastVis = slot.vis
                                Component.onCompleted: if (slot.vis >= 0) slot.lastVis = slot.vis

                                property real here: slot.vis >= 0 ? 1 : 0
                                Behavior on here { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                                readonly property real d: (slot.vis >= 0 ? slot.vis : slot.lastVis) - pos.value
                                readonly property real a: Math.abs(slot.d)
                                readonly property bool chosen: root.pickedTop === slot.modelData && !root.shown
                                readonly property bool center: slot.vis === root.selected

                                readonly property real k: {
                                    const s = 0.40 + 0.06 * Math.min(slot.a, 3);
                                    return root.ease(s, s + 0.40, stage.g);
                                }
                                readonly property real edge: root.clamp01(1 - (slot.a - 2.2) / 1.0)
                                readonly property real dim: slot.a <= 1 ? 0.42 * slot.a
                                                                       : 0.42 + 0.20 * Math.min(slot.a - 1, 1.5)
                                readonly property real haze: Math.max(1 - slot.k, root.clamp01((slot.a - 1.2) * 0.5))

                                visible: slot.here > 0.01 && slot.a < 4.2 && slot.k > 0.003 && !slot.chosen
                                width: root.cardW
                                height: root.cardH
                                x: stage.reelCx + root.xOff(slot.d) - width / 2
                                y: root.topPad - 34 * (1 - slot.k)
                                z: 100 - slot.a * 10
                                opacity: slot.k * slot.edge * slot.here
                                scale: root.scaleAt(slot.d) * (0.86 + 0.14 * slot.k) * (0.9 + 0.1 * slot.here)

                                transform: Rotation {
                                    origin.x: root.cardW / 2
                                    origin.y: root.cardH / 2
                                    axis { x: 0; y: 1; z: 0 }
                                    angle: -Math.max(-1, Math.min(1, slot.d)) * 16
                                }

                                layer.enabled: slot.haze > 0.02
                                layer.effect: MultiEffect {
                                    blurEnabled: true
                                    blurMax: 40
                                    blur: slot.haze
                                    autoPaddingEnabled: true
                                }

                                ClippingRectangle {
                                    id: card
                                    anchors.fill: parent
                                    radius: 24
                                    color: Colors.surface1

                                    IconImage {
                                        anchors.centerIn: parent
                                        opacity: preview.hasContent ? 0 : 0.8
                                        implicitSize: 84
                                        source: Quickshell.iconPath(slot.modelData.appId,
                                                                    "application-x-executable")
                                    }

                                    ScreencopyView {
                                        id: preview
                                        anchors.fill: parent
                                        captureSource: root.alive ? slot.modelData : null
                                        live: false
                                        opacity: hasContent ? 1 : 0
                                        Behavior on opacity { NumberAnimation { duration: 260 } }
                                        constraintSize: Qt.size(root.cardW, root.cardH)
                                    }

                                    Rectangle {
                                        anchors.fill: parent
                                        color: "black"
                                        opacity: slot.dim
                                    }

                                    Rectangle {
                                        anchors.top: parent.top
                                        anchors.topMargin: 1
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        width: parent.width - 60
                                        height: 1
                                        opacity: 1 - slot.dim
                                        gradient: Gradient {
                                            orientation: Gradient.Horizontal
                                            GradientStop { position: 0.0; color: "transparent" }
                                            GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.30) }
                                            GradientStop { position: 1.0; color: "transparent" }
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 24
                                    color: "transparent"
                                    border.width: 1.5
                                    border.color: Colors.alpha(Qt.lighter(root.glow, 1.25),
                                                               0.55 * root.clamp01(1 - slot.a * 1.6))
                                }

                                Rectangle {
                                    x: 14
                                    y: parent.height - height - 14
                                    width: 40
                                    height: 40
                                    radius: 13
                                    color: Qt.rgba(0, 0, 0, 0.55)
                                    opacity: root.clamp01(slot.a * 1.5)

                                    IconImage {
                                        anchors.centerIn: parent
                                        implicitSize: 26
                                        source: Quickshell.iconPath(slot.modelData.appId,
                                                                    "application-x-executable")
                                    }
                                }

                                TapHandler {
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                    enabled: root.shown && slot.vis >= 0
                                    onTapped: (ev, button) => {
                                        if (button === Qt.MiddleButton)
                                            slot.modelData.close();
                                        else if (slot.vis === root.selected)
                                            root.activate(slot.vis);
                                        else
                                            root.move(slot.vis - root.selected);
                                    }
                                }
                                HoverHandler { cursorShape: Qt.PointingHandCursor }
                            }
                        }

                        Item {
                            id: label

                            x: 40
                            width: stage.bodyW - 80
                            y: root.topPad + root.cardH + 14
                            height: root.titleH - 24
                            visible: root.windows.length > 0
                            opacity: root.ease(0.7, 1, stage.g)

                            property var face: null
                            property int dir: 1
                            readonly property var want: root.current
                            onWantChanged: {
                                if (!label.want)
                                    return;
                                if (label.face === null) {
                                    label.face = label.want;
                                    faceIn.restart();
                                    return;
                                }
                                label.dir = root.selected >= root.windows.indexOf(label.face) ? 1 : -1;
                                swap.restart();
                            }

                            SequentialAnimation {
                                id: swap
                                ParallelAnimation {
                                    NumberAnimation { target: line; property: "opacity"; to: 0; duration: 140; easing.type: Easing.InCubic }
                                    NumberAnimation { target: line; property: "shift"; to: -22 * label.dir; duration: 140; easing.type: Easing.InCubic }
                                    NumberAnimation { target: line; property: "haze"; to: 1; duration: 140 }
                                }
                                ScriptAction { script: label.face = label.want }
                                ScriptAction { script: faceIn.restart() }
                            }

                            ParallelAnimation {
                                id: faceIn
                                NumberAnimation { target: line; property: "opacity"; from: 0; to: 1; duration: 380; easing.type: Easing.OutCubic }
                                NumberAnimation { target: line; property: "shift"; from: 26 * label.dir; to: 0; duration: 480; easing.type: Easing.OutCubic }
                                NumberAnimation { target: line; property: "haze"; from: 1; to: 0; duration: 380; easing.type: Easing.OutCubic }
                            }

                            Row {
                                id: line
                                property real shift: 0
                                property real haze: 0
                                anchors.centerIn: parent
                                spacing: 14
                                transform: Translate { x: line.shift }

                                layer.enabled: line.haze > 0.01
                                layer.effect: MultiEffect {
                                    blurEnabled: true
                                    blurMax: 24
                                    blur: line.haze
                                }

                                readonly property var e: label.face
                                readonly property int ws: line.e ? root.workspaceOf(line.e) : -1

                                IconImage {
                                    anchors.verticalCenter: parent.verticalCenter
                                    implicitSize: 30
                                    source: line.e ? Quickshell.iconPath(line.e.appId, "application-x-executable") : ""
                                }

                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2

                                    Text {
                                        width: Math.min(implicitWidth, label.width - 160)
                                        elide: Text.ElideRight
                                        textFormat: Text.StyledText
                                        text: line.e ? root.marked(line.e.title || line.e.appId, Qt.lighter(root.glow, 1.2)) : ""
                                        color: "white"
                                        font.family: Fonts.display
                                        font.pixelSize: Fonts.large
                                        font.weight: Font.DemiBold
                                    }
                                    Text {
                                        visible: text !== ""
                                        textFormat: Text.StyledText
                                        text: line.e && line.e.appId ? root.marked(line.e.appId, Qt.lighter(root.glow, 1.2)) : ""
                                        color: Qt.rgba(1, 1, 1, 0.45)
                                        font.family: Fonts.mono
                                        font.pixelSize: Fonts.small
                                    }
                                }

                                Plate {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: line.ws > 0
                                    width: 34
                                    height: 26
                                    radius: 9
                                    color: Colors.alpha(root.glow, 0.20)

                                    Text {
                                        anchors.centerIn: parent
                                        text: line.ws
                                        color: Qt.lighter(root.glow, 1.3)
                                        font.family: Fonts.display
                                        font.features: { "tnum": 1 }
                                        font.pixelSize: Fonts.text
                                        font.weight: Font.DemiBold
                                    }
                                }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: root.windows.length === 0
                            opacity: 0.5 * root.ease(0.7, 1, stage.g)
                            text: root.filter.trim() !== "" ? I18n.t("ov.noMatch") : I18n.t("ov.noWindows")
                            color: "white"
                            font.family: Fonts.display
                            font.pixelSize: Fonts.medium
                        }
                    }

                    WheelHandler {
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        property real acc: 0
                        onWheel: ev => {
                            acc += ev.angleDelta.y || ev.angleDelta.x;
                            if (Math.abs(acc) < 120 || wheelRest.running)
                                return;
                            root.move(acc < 0 ? 1 : -1);
                            acc = 0;
                            wheelRest.restart();
                        }
                    }
                    Timer { id: wheelRest; interval: 140 }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: stage.by + stage.bh + 16
                    text: I18n.t("ov.keys")
                    color: "white"
                    opacity: 0.32 * root.ease(0.8, 1, stage.g) * (root.shown ? 1 : 0)
                    font.family: Fonts.display
                    font.pixelSize: Fonts.small
                }

                Item {
                    id: ghost

                    readonly property real t: 1 - stage.g
                    readonly property real e: root.easeIn(0.0, 0.92, ghost.t)
                    readonly property real fromX: stage.cx - stage.bodyW / 2 + stage.reelCx
                    readonly property real fromY: stage.base + 14 + stage.reelCy
                    readonly property real toY: stage.isleY + stage.isleH / 2

                    visible: root.pickedTop !== null && !root.shown && stage.g > 0.01
                    z: 50
                    width: root.cardW
                    height: root.cardH
                    x: Motion.mix(ghost.fromX, stage.cx, ghost.e) - width / 2
                    y: Motion.mix(ghost.fromY, ghost.toY, ghost.e) - height / 2
                    scale: Motion.mix(1.0, 0.07, root.ease(0.0, 1.0, ghost.t))
                    opacity: 1 - root.ease(0.72, 1.0, ghost.t)

                    layer.enabled: ghost.visible && ghost.t > 0.4
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blurMax: 32
                        blur: root.ease(0.4, 1.0, ghost.t)
                    }

                    RectangularShadow {
                        anchors.fill: parent
                        radius: rim.radius
                        blur: 60
                        spread: 4
                        color: Colors.alpha(root.glow, 0.5)
                        opacity: 1 - ghost.t
                    }

                    ClippingRectangle {
                        id: rim
                        anchors.fill: parent
                        radius: Motion.mix(24, root.cardH / 2, root.ease(0.15, 0.85, ghost.t))
                        color: Colors.surface1

                        ScreencopyView {
                            anchors.fill: parent
                            captureSource: ghost.visible ? root.pickedTop : null
                            live: false
                            constraintSize: Qt.size(root.cardW, root.cardH)
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: root.glow
                            opacity: 0.55 * root.ease(0.25, 0.9, ghost.t)
                        }
                    }
                }
            }
        }
    }
}
