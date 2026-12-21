import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"

Scope {
    id: root

    property var screenOverride: null
    property string cls: "rosa-term"
    readonly property string sock: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/" + root.cls + ".sock"
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    property string phase: ""
    property var win: null
    property var handle: null
    property int cards: 0
    readonly property bool alive: root.phase !== ""
    readonly property bool flying: root.phase === "out" || root.phase === "in"
    signal torn(string path, real x, real y)

    onAliveChanged: IslandBus.watch = Math.max(0, IslandBus.watch + (root.alive ? 1 : -1))
    Component.onDestruction: if (root.alive) IslandBus.watch = Math.max(0, IslandBus.watch - 1)

    function toggle() {
        if (root.flying || root.phase === "wait")
            return;
        Wins.fetch(list => {
            if (root.flying || root.phase === "wait")
                return;
            const w = list.find(c => c.class === root.cls);
            if (!w) {
                root.launch();
                return;
            }
            const away = w.workspace.name === "special:dropterm" || ("" + w.workspace.id !== Wins.activeWs && w.workspace.name !== Wins.activeWs);
            if (away)
                root.open(w);
            else
                root.close(w);
        });
    }

    property int tries: 0
    function launch() {
        surface.held = Focus.screen;
        root.phase = "wait";
        root.tries = 0;
        const sw = surface.screen ? surface.screen.width : 1920;
        const w = Math.round(Math.min(1040, sw * 0.6)), h = 520;
        Hyprland.dispatch('hl.dsp.exec_cmd("kitty --class ' + root.cls + ' --listen-on unix:' + root.sock
            + ' -o allow_remote_control=socket-only -o confirm_os_window_close=0", { workspace = "special:dropterm silent", float = true, size = "' + w + ' ' + h
            + '", move = "' + Math.round((sw - w) / 2) + ' ' + Math.round(isle.base + 10) + '", no_anim = true })');
        Emergence.launch();
        hunt.restart();
    }
    Timer {
        id: hunt
        interval: 90
        onTriggered: Wins.fetch(list => {
            const w = list.find(c => c.class === root.cls && c.mapped);
            if (w && Wins.handleOf(w.address)) {
                warm.win = w;
                warm.restart();
                return;
            }
            root.tries += 1;
            if (root.tries > 45) {
                root.phase = "";
                IslandBus.failed("", "kitty");
                return;
            }
            hunt.restart();
        })
    }
    Timer { id: warm; property var win: null; interval: 260; onTriggered: root.open(warm.win) }

    function open(w) {
        surface.held = Focus.screen;
        root.win = w;
        root.handle = Wins.handleOf(w.address);
        if (!root.handle) {
            root.phase = "";
            return;
        }
        flow.p = 1;
        body.opacity = 1;
        root.phase = "out";
        ready.restart();
    }
    Timer {
        id: ready
        interval: 260
        onTriggered: body.pour()
    }

    function close(w) {
        surface.held = Focus.screen;
        root.win = w;
        root.handle = Wins.handleOf(w.address);
        flow.p = 0;
        body.opacity = 1;
        root.phase = "in";
        late.restart();
    }
    Timer { id: late; interval: 260; onTriggered: body.sink() }

    Connections {
        target: root.handle
        function onClosed() {
            goOut.stop();
            goIn.stop();
            root.phase = "";
            root.win = null;
        }
    }

    Timer {
        interval: 500
        repeat: true
        running: root.phase === "open" && !grip.held
        onTriggered: {
            Hyprland.refreshToplevels();
            const t = Hyprland.toplevels.values.find(o => root.win && Wins.clean(o.address) === Wins.clean(root.win.address));
            const o = t ? t.lastIpcObject : null;
            if (!o || !o.at)
                return;
            const lost = o.workspace.name === "special:dropterm" && Wins.activeWs !== "special:dropterm";
            surface.stray = lost ? surface.stray + 1 : 0;
            if (lost) {
                if (surface.stray >= 3)
                    root.phase = "";
                return;
            }
            surface.here = "" + o.workspace.id === Wins.activeWs || o.workspace.name === Wins.activeWs;
            surface.spot = Qt.rect(o.at[0] - surface.ox, o.at[1] - surface.oy, o.size[0], o.size[1]);
        }
    }

    Process {
        id: last
        command: ["kitty", "@", "--to", "unix:" + root.sock, "get-text", "--extent", "last_cmd_output"]
        stdout: StdioCollector {
            onStreamFinished: {
                const rows = this.text.replace(/\s+$/, "").split("\n").map(r => r.replace(/\s+$/, "").replace(/\t/g, "    "));
                sheet.body = rows.length > 26 ? "…\n" + rows.slice(-25).join("\n") : rows.join("\n");
            }
        }
    }

    function tear() {
        if (root.phase !== "open" || !surface.here)
            return;
        grip.grab(grip.gx, grip.gy);
        pull.restart();
    }

    GlobalShortcut { appid: "quickshell"; name: "dropTerm"; onPressed: root.toggle() }
    IpcHandler {
        target: "dropterm"
        function toggle(): void { root.toggle(); }
        function tear(): void { root.tear(); }
        function state(): string { return root.phase; }
    }

    PanelWindow {
        id: surface

        WlrLayershell.namespace: "qs-dropterm"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        property var held: null
        screen: root.screenOverride || surface.held || Focus.screen
        visible: root.alive
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: root.phase === "open" && surface.here ? grip : null }

        readonly property real ox: surface.screen && !root.screenOverride ? surface.screen.x : 0
        readonly property real oy: surface.screen && !root.screenOverride ? surface.screen.y : 0
        property bool here: true
        property int stray: 0
        property rect spot: Qt.rect(0, 0, 100, 100)
        property real t: 0

        IsleSpot { id: isle; span: surface.width }

        FrameAnimation {
            running: root.flying || grip.busy
            onTriggered: surface.t += frameTime
        }

        GooPath {
            id: flow
            home: surface.spot
            homeR: 12
            sx: isle.cx
            sy: isle.cy
            shw: Math.max(12, isle.h * 0.42)
            shh: Math.max(12, isle.h * 0.42)
            slotR: Math.max(12, isle.h * 0.42)
        }

        Item {
            id: body
            anchors.fill: parent
            visible: root.flying || opacity > 0.01 && root.phase === "open"

            function pour() {
                const w = root.win;
                surface.spot = Qt.rect(w.at[0] - surface.ox, w.at[1] - surface.oy, w.size[0], w.size[1]);
                surface.here = true;
                Wins.ghostly(w.address, 1500);
                Wins.bring(w.address, Wins.activeWs);
                Emergence.launch();
                Sfx.swoosh();
                goOut.restart();
            }
            function sink() {
                const w = root.win;
                surface.spot = Qt.rect(w.at[0] - surface.ox, w.at[1] - surface.oy, w.size[0], w.size[1]);
                Wins.hide(w.address, "dropterm");
                Sfx.swoosh();
                goIn.restart();
            }

            SequentialAnimation {
                id: goOut
                NumberAnimation { target: flow; property: "p"; from: 1; to: 0; duration: 780 }
                ScriptAction { script: { Wins.solid(root.win.address); Wins.focus(root.win.address); root.phase = "open"; } }
                NumberAnimation { target: body; property: "opacity"; to: 0; duration: 130 }
            }
            SequentialAnimation {
                id: goIn
                NumberAnimation { target: flow; property: "p"; from: 0; to: 1; duration: 720 }
                ScriptAction { script: Emergence.swallow() }
                NumberAnimation { target: body; property: "opacity"; to: 0; duration: 110 }
                ScriptAction { script: root.phase = "" }
            }

            Item {
                id: pane
                width: root.win ? root.win.size[0] : 1
                height: root.win ? root.win.size[1] : 1
                visible: false
                ScreencopyView {
                    anchors.fill: parent
                    captureSource: root.flying ? root.handle : null
                    live: true
                }
            }
            ShaderEffectSource { id: paneTex; sourceItem: pane; visible: false; live: true; smooth: true; mipmap: true }

            RectangularShadow {
                x: flow.x - width / 2
                y: flow.y - height / 2 + 8
                width: flow.hw * 2
                height: flow.hh * 2
                radius: flow.r
                blur: 34
                color: Qt.rgba(0, 0, 0, 0.42 * (1 - flow.p))
                visible: color.a > 0.01 && (goOut.running || goIn.running)
            }
            AquaView {
                visible: goOut.running || goIn.running
                src: paneTex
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
                t: surface.t
                rooted: isle.base > 20 && flow.p > 0.4
                ix: isle.x
                iy: isle.y
                iw: isle.w
                ih: isle.h
                isleR: isle.r
                fuse: 26 * flow.ease(flow.p, 0.62, 0.92)
                ink: flow.ease(flow.p, 0.72, 0.97)
                rimColor: Colors.fg
                rimK: 0.05
            }
        }

        Rectangle {
            id: sheet
            property string body: ""
            width: Math.max(120, Math.min(760, out.implicitWidth + 32))
            height: out.implicitHeight + 26
            color: "#0c0c0e"
            visible: false
            clip: true
            Text {
                id: out
                x: 16
                y: 13
                text: sheet.body
                textFormat: Text.PlainText
                color: "#e8e6e3"
                font.family: Fonts.glyph
                font.pixelSize: 13
            }
        }
        ShaderEffectSource { id: sheetTex; sourceItem: sheet; visible: false; live: true; smooth: true; mipmap: true }

        MouseArea {
            id: grip
            readonly property real gx: surface.spot.x + surface.spot.width / 2
            readonly property real gy: surface.spot.y + surface.spot.height
            readonly property bool busy: grip.held || grow.running || slip.running
            property real cx: 0
            property real cy: 0
            property bool dropped: false
            property bool held: false
            readonly property real far: Math.hypot(grip.cx - grip.gx, grip.cy - grip.gy)
            readonly property real k: Math.max(0, grow.value)

            x: grip.gx - 34
            y: grip.gy - 10
            width: 68
            height: 30
            enabled: root.phase === "open" && surface.here && !slip.running
            hoverEnabled: true
            cursorShape: Qt.OpenHandCursor
            function grab(x, y) {
                grip.dropped = false;
                grip.held = true;
                torn.opacity = 1;
                grip.cx = x;
                grip.cy = y;
                sheet.body = "";
                last.running = true;
            }
            function letGo() {
                if (!grip.held)
                    return;
                grip.held = false;
                if (grip.far < 90)
                    return;
                if (sheet.body === "") {
                    IslandBus.failed("", I18n.t("term.empty"));
                    return;
                }
                grip.dropped = true;
                root.cards += 1;
                const file = root.dir + "/rosa-card-" + root.cards + ".png";
                const x = grip.cx - sheet.width / 2, y = grip.cy - sheet.height / 2;
                sheet.grabToImage(res => {
                    if (res.saveToFile(file))
                        root.torn(file, x, y);
                    slip.restart();
                }, Qt.size(sheet.width, sheet.height));
            }
            onPressed: e => grip.grab(grip.x + e.x, grip.y + e.y)
            onCanceled: grip.held = false
            onPositionChanged: e => {
                if (!grip.held)
                    return;
                grip.cx = grip.x + e.x;
                grip.cy = grip.y + e.y;
            }
            onReleased: grip.letGo()

            MorphSpring {
                id: grow
                response: 0.46
                damping: 0.84
                closeMs: 300
                softClose: true
                target: (grip.held && grip.far > 26 && sheet.body !== "") || grip.dropped ? 1 : 0
            }
            SequentialAnimation {
                id: pull
                ParallelAnimation {
                    NumberAnimation { target: grip; property: "cx"; to: Math.min(surface.width - 260, grip.gx + 420); duration: 900; easing.type: Easing.InOutCubic }
                    NumberAnimation { target: grip; property: "cy"; to: Math.min(surface.height - 160, grip.gy + 190); duration: 900; easing.type: Easing.InOutSine }
                }
                ScriptAction { script: grip.letGo() }
            }
            SequentialAnimation {
                id: slip
                PauseAnimation { duration: 200 }
                NumberAnimation { target: torn; property: "opacity"; to: 0; duration: 180 }
                ScriptAction { script: { grip.dropped = false; grip.cx = grip.gx; grip.cy = grip.gy; } }
            }
        }

        Rectangle {
            id: bead
            readonly property real k: grip.containsMouse || grip.held ? 1 : 0
            property real open_: bead.k
            Behavior on open_ { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }
            width: Motion.mix(34, 48, bead.open_)
            height: Motion.mix(5, 8, bead.open_)
            radius: height / 2
            x: grip.gx - width / 2
            y: grip.gy - height / 2 + 6 * bead.open_
            color: Colors.fg
            opacity: root.phase === "open" && surface.here && grip.k < 0.05 ? Motion.mix(0.35, 0.9, bead.open_) : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
            visible: opacity > 0.01
        }

        AquaView {
            id: torn
            readonly property real reach: Math.max(0, 1 - grip.far / 340)
            visible: grip.k > 0.01
            src: sheetTex
            bx: grip.cx
            by: grip.cy
            hw: Motion.mix(17, sheet.width / 2, grip.k)
            hh: Motion.mix(4, sheet.height / 2, grip.k)
            corner: Motion.mix(4, 12, grip.k)
            tx: grip.gx
            ty: grip.gy
            tr: grip.dropped ? 0 : 20 * torn.reach
            tfuse: 70 * torn.reach + 8
            wob: 2.2 * Math.min(1, grip.k) * (grip.dropped ? 0 : 1)
            lens: 12
            t: surface.t
            rimColor: Colors.fg
            rimK: 0.08
        }
    }
}
