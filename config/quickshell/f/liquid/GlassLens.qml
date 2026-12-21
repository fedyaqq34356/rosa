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
    property string phase: ""
    readonly property bool alive: root.phase !== ""
    readonly property string dir: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"
    property var clients: []
    property var found: []
    property int layer: 0
    property int wsId: -1
    property int turn: 0
    property string shown: ""

    function begin() {
        if (root.alive && root.phase !== "bye")
            return;
        bye.stop();
        win.held = Focus.screen;
        root.shown = "";
        root.found = [];
        root.layer = 0;
        root.phase = "ask";
        where.running = true;
    }

    function end() {
        if (root.phase === "" || root.phase === "bye")
            return;
        if (root.phase === "ask") {
            root.over();
            return;
        }
        root.phase = "bye";
        size.target = 0;
        bye.restart();
    }

    function over() {
        root.phase = "";
        root.clients = [];
        root.found = [];
        slotA.win = null;
        slotB.win = null;
        Hyprland.dispatch('hl.dsp.submap("reset")');
    }

    function seek() {
        const x = win.mx + win.ox, y = win.my + win.oy;
        const here = Wins.stacked(root.clients, root.wsId).filter(w => Wins.inside(w, x, y));
        const far = root.clients.filter(w => w.mapped && w.workspace.id > 0 && w.workspace.id !== root.wsId && !w.pinned && Wins.inside(w, x, y))
            .sort((a, b) => a.workspace.id - b.workspace.id || a.focusHistoryID - b.focusHistoryID);
        const list = here.slice(1).concat(far);
        const was = root.found.length > 0 ? root.found[Math.min(root.layer, root.found.length - 1)] : null;
        root.found = list;
        const at = was ? list.findIndex(w => w.address === was.address) : -1;
        root.layer = at !== -1 ? at : 0;
        root.show();
    }

    Connections {
        target: Hyprland
        enabled: root.phase === "on"
        function onRawEvent(e) {
            if (e.name !== "closewindow")
                return;
            const gone = Wins.clean(e.data);
            root.clients = root.clients.filter(w => Wins.clean(w.address) !== gone);
            root.seek();
        }
    }

    function show() {
        const w = root.found.length > 0 ? root.found[Math.min(root.layer, root.found.length - 1)] : null;
        const a = w ? w.address : "";
        if (a === root.shown)
            return;
        root.shown = a;
        root.turn += 1;
        const next = root.turn % 2 ? slotA : slotB;
        next.open(w);
    }

    function shift(dir) {
        if (root.found.length < 2)
            return;
        root.layer = (root.layer + dir + root.found.length) % root.found.length;
        root.show();
    }

    Process {
        id: where
        command: ["hyprctl", "cursorpos"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = /(-?\d+), *(-?\d+)/.exec(this.text);
                const px = m ? Number(m[1]) : 960, py = m ? Number(m[2]) : 540;
                Wins.fetch(list => {
                    if (root.phase !== "ask")
                        return;
                    root.wsId = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1;
                    root.clients = list;
                    win.place(px - win.ox, py - win.oy);
                    root.phase = "on";
                    size.target = 1;
                    root.seek();
                });
            }
        }
    }

    function at(x, y) {
        win.mx = x;
        win.my = y;
        root.seek();
    }

    function copy() {
        const s = root.turn % 2 ? slotA : slotB;
        if (!s.win || reader.running)
            return;
        ripple.restart();
        const file = root.dir + "/rosa-lens.png";
        const cx = Math.round(win.mx + win.ox - s.win.at[0]), cy = Math.round(win.my + win.oy - s.win.at[1]);
        const top = Math.max(0, cy - 80);
        const ok = s.stage.grabToImage(res => {
            if (!res.saveToFile(file)) {
                IslandBus.failed("󰊄", I18n.t("lt.none"));
                return;
            }
            reader.got = [];
            reader.cx = cx;
            reader.cy = cy - top;
            reader.command = ["python3", Quickshell.env("HOME") + "/.config/hypr/scripts/capture/livetext.py", file, "0," + top + "," + s.win.size[0] + ",160"];
            reader.running = true;
        }, Qt.size(s.win.size[0], s.win.size[1]));
        if (!ok)
            IslandBus.failed("󰊄", I18n.t("lt.none"));
    }

    Process {
        id: reader
        property var got: []
        property int cx: 0
        property int cy: 0
        stdout: SplitParser {
            onRead: line => {
                try {
                    const j = JSON.parse(line);
                    if (j.words)
                        reader.got = reader.got.concat(j.words);
                } catch (e) {}
            }
        }
        onExited: {
            Quickshell.execDetached(["rm", "-f", root.dir + "/rosa-lens.png"]);
            let best = null, far = 1e9;
            for (const w of reader.got) {
                const d = Math.abs(w[1] + w[3] / 2 - reader.cy) * 3 + Math.max(0, w[0] - reader.cx, reader.cx - w[0] - w[2]);
                if (d < far) { far = d; best = w; }
            }
            if (!best || far > win.rad * 3) {
                IslandBus.failed("󰊄", I18n.t("lt.none"));
                return;
            }
            const mid = best[1] + best[3] / 2;
            const row = reader.got.filter(w => Math.abs(w[1] + w[3] / 2 - mid) < Math.max(best[3], w[3]) * 0.6).sort((a, b) => a[0] - b[0]);
            let l = row.indexOf(best), r = l;
            const near = (a, b) => b[0] - a[0] - a[2] < Math.max(26, best[3] * 2.4);
            while (l > 0 && near(row[l - 1], row[l])) l--;
            while (r < row.length - 1 && near(row[r], row[r + 1])) r++;
            const text = row.slice(l, r + 1).map(w => w[4]).join(" ");
            Quickshell.execDetached(["wl-copy", "--", text]);
            IslandBus.finished("󰆏", I18n.t("lt.copied"));
            Sfx.isleOk();
        }
    }

    GlobalShortcut { appid: "quickshell"; name: "lensOn"; onPressed: root.begin() }
    GlobalShortcut { appid: "quickshell"; name: "lensOff"; onPressed: root.end() }

    IpcHandler {
        target: "glass"
        function begin(): void { root.begin(); }
        function end(): void { root.end(); }
        function shift(dir: int): void { root.shift(dir); }
        function at(x: int, y: int): void { root.at(x, y); }
        function copy(): void { root.copy(); }
        function state(): string { return root.phase + " " + root.layer + "/" + root.found.length + " " + root.shown; }
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-glass"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        property var held: null
        screen: root.screenOverride || win.held || Focus.screen
        visible: root.alive
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: root.phase === "on" ? pad : null }

        readonly property real ox: win.screen ? win.screen.x : 0
        readonly property real oy: win.screen ? win.screen.y : 0
        readonly property int rad: Math.round(Math.min(win.width, win.height) * 0.155)

        property real mx: 0
        property real my: 0
        property real px: 0
        property real py: 0
        property real lx: 0
        property real ly: 0
        property real t: 0
        readonly property real pull: Math.min(1, Math.hypot(win.px - win.lx, win.py - win.ly) / win.rad)

        function place(x, y) {
            win.mx = win.px = win.lx = x;
            win.my = win.py = win.ly = y;
        }

        MorphSpring {
            id: size
            response: 0.42
            damping: 0.86
            closeMs: 260
            softClose: true
            target: 0
        }
        Timer { id: bye; interval: 330; onTriggered: root.over() }

        MorphSpring {
            id: there
            response: 0.4
            damping: 0.95
            closeMs: 300
            softClose: true
            target: root.shown !== "" ? 1 : 0
        }

        FrameAnimation {
            running: root.alive
            onTriggered: {
                const dt = Math.min(0.05, frameTime);
                win.t += dt;
                const a = 1 - Math.exp(-dt * 26), b = 1 - Math.exp(-dt * 9);
                win.px += (win.mx - win.px) * a;
                win.py += (win.my - win.py) * a;
                win.lx += (win.px - win.lx) * b;
                win.ly += (win.py - win.ly) * b;
            }
        }

        component Slot: Item {
            id: slot
            property var win: null
            property real open_: 0
            property alias stage: pane
            readonly property var handle: slot.win ? Wins.handleOf(slot.win.address) : null
            readonly property real r: win_.rad * Math.max(0, size.value) * Motion.mix(0.13, 1, Math.max(0, there.value))
            required property var win_
            anchors.fill: parent

            function open(w) {
                slot.win = w;
                slot.open_ = 0;
                slot.parent.raise(slot);
                iris.restart();
            }
            NumberAnimation { id: iris; target: slot; property: "open_"; from: 0; to: 1; duration: 460; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo }

            Item {
                id: pane
                width: slot.win ? slot.win.size[0] : 1
                height: slot.win ? slot.win.size[1] : 1
                visible: false
                ScreencopyView {
                    anchors.fill: parent
                    captureSource: root.alive ? slot.handle : null
                    live: true
                }
            }
            ShaderEffectSource {
                id: paneTex
                sourceItem: pane
                sourceRect: slot.win ? Qt.rect(win_.px - win_.rad + win_.ox - slot.win.at[0], win_.py - win_.rad + win_.oy - slot.win.at[1], win_.rad * 2, win_.rad * 2) : Qt.rect(0, 0, 1, 1)
                textureSize: Qt.size(win_.rad * 2, win_.rad * 2)
                visible: false
                live: true
                smooth: true
            }

            AquaView {
                src: paneTex
                visible: slot.r > 0.5 && slot.open_ > 0.01
                bx: win_.px
                by: win_.py
                hw: Math.max(1, slot.r * slot.open_)
                hh: hw
                corner: hw
                crop: {
                    const k = Math.min(1, hw / win_.rad);
                    return Qt.vector4d(0.5 - k / 2, 0.5 - k / 2, k, k);
                }
                tx: win_.lx
                ty: win_.ly
                tr: slot.r * 0.55 * win_.pull * slot.open_
                tfuse: Math.max(10, tr)
                wob: 3.5 * win_.pull + 5 * Math.sin(Math.PI * slot.open_)
                lens: 20 + 14 * Math.sin(Math.PI * slot.open_)
                t: win_.t
                ink: 1 - Math.min(1, Math.max(0, there.value) * 1.4)
                rimK: 0.05
                rimColor: Colors.fg
                ring: ripple.ring
                ringK: ripple.k
            }
        }

        Item {
            id: pond
            anchors.fill: parent
            function raise(s) { slotA.z = s === slotA ? 2 : 1; slotB.z = s === slotB ? 2 : 1; }
            Slot { id: slotA; win_: win }
            Slot { id: slotB; win_: win }
        }

        Rectangle {
            readonly property var w: root.found.length > 0 ? root.found[Math.min(root.layer, root.found.length - 1)] : null
            x: Math.max(8, Math.min(win.width - width - 8, win.px - width / 2))
            y: win.py + win.rad + 14 + height > win.height ? win.py - win.rad - 14 - height : win.py + win.rad + 14
            width: Math.min(label.implicitWidth, 300) + 22
            height: 26
            radius: 13
            color: Qt.rgba(0, 0, 0, 0.72)
            opacity: Math.max(0, Math.min(1, size.value * 2 - 1)) * Math.max(0, Math.min(1, there.value))
            visible: opacity > 0.01
            Text {
                id: label
                anchors.centerIn: parent
                width: Math.min(implicitWidth, 300)
                elide: Text.ElideRight
                text: parent.w ? (parent.w.title || parent.w.class) + (parent.w.workspace.id !== root.wsId ? "  " + parent.w.workspace.name : "") : ""
                color: Colors.fg
                font.family: Fonts.display
                font.pixelSize: Fonts.text
            }
        }

        SequentialAnimation {
            id: ripple
            property real ring: 0
            property real k: 0
            ParallelAnimation {
                NumberAnimation { target: ripple; property: "ring"; from: 0; to: win.rad * 1.3; duration: 760; easing.type: Easing.OutSine }
                SequentialAnimation {
                    NumberAnimation { target: ripple; property: "k"; from: 0; to: 1; duration: 90 }
                    NumberAnimation { target: ripple; property: "k"; to: 0; duration: 660; easing.type: Easing.InOutSine }
                }
            }
        }

        MouseArea {
            id: pad
            anchors.fill: parent
            enabled: root.phase === "on"
            hoverEnabled: true
            cursorShape: root.shown !== "" ? Qt.BlankCursor : Qt.ArrowCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property real acc: 0
            onPositionChanged: e => { win.mx = e.x; win.my = e.y; root.seek(); }
            onWheel: e => {
                pad.acc += e.angleDelta.y;
                if (Math.abs(pad.acc) < 100)
                    return;
                root.shift(pad.acc > 0 ? -1 : 1);
                pad.acc = 0;
            }
            onClicked: e => {
                if (e.button === Qt.LeftButton) {
                    root.copy();
                    return;
                }
                if (root.shown !== "")
                    Wins.focus(root.shown);
                root.end();
            }
        }
    }
}
