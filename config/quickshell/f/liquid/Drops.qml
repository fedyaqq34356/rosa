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
    property bool rescue: false
    property int seq: 0
    property var items: []
    property bool picking: false
    readonly property bool alive: root.items.length > 0 || root.picking
    onAliveChanged: IslandBus.watch = Math.max(0, IslandBus.watch + (root.alive ? 1 : -1))
    Component.onDestruction: if (root.alive) IslandBus.watch = Math.max(0, IslandBus.watch - 1)

    function add(kind, w, crop) {
        const handle = Wins.handleOf(w.address);
        if (!handle)
            return false;
        root.seq += 1;
        root.items = root.items.concat([{ id: root.seq, kind: kind, win: w, crop: crop, handle: handle }]);
        return true;
    }

    function sip() {
        if (!who.running)
            who.running = true;
    }
    Process {
        id: who
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let w = null;
                try { w = JSON.parse(this.text); } catch (e) {}
                if (w && w.address && w.mapped)
                    root.take(w);
            }
        }
    }

    function take(w) {
        if (w.workspace.name === "special:undo" || root.items.some(i => i.kind === "undo" && i.win.address === w.address))
            return;
        if (w.class === "rosa-term") {
            Wins.lua('hl.dsp.global("quickshell:dropTerm")');
            return;
        }
        const live = root.items.filter(i => i.kind === "undo");
        if (w.fullscreen || Stage.gaming || w.workspace.id < 0 || w.size[0] < 80 || w.size[1] < 60 || (w.grouped && w.grouped.length > 0)
            || !Prefs.undoClose || !root.add("undo", w, Qt.rect(0, 0, w.size[0], w.size[1]))) {
            Wins.close(w.address);
            return;
        }
        if (live.length >= 3) {
            const b = win.bodyOf(live[0].id);
            if (b)
                b.leave(false);
        }
    }

    function visit(addr) {
        const hid = root.items.find(i => i.kind === "undo" && i.win.address === addr);
        const b = hid ? win.bodyOf(hid.id) : null;
        if (b)
            b.restore();
        else
            Wins.focus(addr);
    }

    function undo() {
        const live = root.items.filter(i => i.kind === "undo");
        for (let i = live.length - 1; i >= 0; i--) {
            const b = win.bodyOf(live[i].id);
            if (b && b.phase !== "back" && b.phase !== "out") {
                b.restore();
                return;
            }
        }
        IslandBus.failed("󰕌", I18n.t("drop.nothing"));
    }

    function drop(id) { root.items = root.items.filter(i => i.id !== id); }

    property var graves: []
    function bury(addr) {
        Wins.close(addr);
        root.graves = root.graves.concat([addr]);
        mourn.restart();
    }
    Timer {
        id: mourn
        interval: 1800
        onTriggered: {
            const g = root.graves;
            root.graves = [];
            Wins.fetch(list => {
                for (const w of list) {
                    if (g.indexOf(w.address) === -1 || w.workspace.name !== "special:undo")
                        continue;
                    Wins.bring(w.address, Wins.activeWs);
                    Wins.focus(w.address);
                }
            });
        }
    }

    Timer {
        interval: 900
        running: root.rescue
        onTriggered: Wins.fetch(list => {
            for (const w of list)
                if (w.workspace.name === "special:undo")
                    Wins.bring(w.address, Wins.activeWs);
        })
    }

    function peepAt(area) {
        root.picking = false;
        const mid = [area.x + area.width / 2 + win.ox, area.y + area.height / 2 + win.oy];
        Wins.fetch(list => {
            const ws = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1;
            const w = Wins.stacked(list, ws).find(c => Wins.inside(c, mid[0], mid[1]));
            if (!w) {
                IslandBus.failed("󰈉", I18n.t("drop.nowin"));
                return;
            }
            const x = Math.max(0, area.x + win.ox - w.at[0]);
            const y = Math.max(0, area.y + win.oy - w.at[1]);
            const cw = Math.min(w.size[0] - x, area.x + area.width + win.ox - w.at[0] - x);
            const ch = Math.min(w.size[1] - y, area.y + area.height + win.oy - w.at[1] - y);
            const peeps = root.items.filter(i => i.kind === "peep");
            if (peeps.length >= 3) {
                const b = win.bodyOf(peeps[0].id);
                if (b)
                    b.leave(true);
            }
            root.add("peep", w, Qt.rect(x, y, Math.max(8, cw), Math.max(8, ch)));
        });
    }

    GlobalShortcut { appid: "quickshell"; name: "sip"; onPressed: root.sip() }
    GlobalShortcut { appid: "quickshell"; name: "unsip"; onPressed: root.undo() }
    GlobalShortcut { appid: "quickshell"; name: "peep"; onPressed: Gaze.begin("watch") }
    Connections { target: Gaze; function onWatchAt(area) { root.peepAt(area); } }

    IpcHandler {
        target: "drops"
        function sip(): void { root.sip(); }
        function undo(): void { root.undo(); }
        function peep(): void { root.picking = true; }
        function peepRect(x: int, y: int, w: int, h: int): void { root.peepAt(Qt.rect(x, y, w, h)); }
        function clear(): void { for (const i of root.items) { const b = win.bodyOf(i.id); if (b) b.leave(false); } }
        function state(): string {
            return root.items.map(i => { const b = win.bodyOf(i.id); return i.kind + ":" + (b ? b.phase + (b.alarmed ? "!" : "") : "?"); }).join(" ");
        }
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-drops"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.picking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        property var held: null
        screen: root.screenOverride || win.held || Focus.screen
        Connections {
            target: root
            function onAliveChanged() { win.held = root.alive ? Focus.screen : null; }
        }
        visible: root.alive
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"

        readonly property real ox: win.screen ? win.screen.x : 0
        readonly property real oy: win.screen ? win.screen.y : 0

        mask: Region {
            Region { item: root.picking ? pick : null }
            Region { item: bodies.count > 0 && bodies.itemAt(0) ? bodies.itemAt(0).hitItem : null }
            Region { item: bodies.count > 1 && bodies.itemAt(1) ? bodies.itemAt(1).hitItem : null }
            Region { item: bodies.count > 2 && bodies.itemAt(2) ? bodies.itemAt(2).hitItem : null }
            Region { item: bodies.count > 3 && bodies.itemAt(3) ? bodies.itemAt(3).hitItem : null }
            Region { item: bodies.count > 4 && bodies.itemAt(4) ? bodies.itemAt(4).hitItem : null }
            Region { item: bodies.count > 5 && bodies.itemAt(5) ? bodies.itemAt(5).hitItem : null }
        }

        function bodyOf(id) {
            for (let i = 0; i < bodies.count; i++) {
                const b = bodies.itemAt(i);
                if (b && b.entry.id === id)
                    return b;
            }
            return null;
        }

        Item {
            id: board
            anchors.fill: parent
            focus: root.picking
            Keys.onEscapePressed: root.picking = false

            readonly property bool known: IslandBus.isleW > 0
            readonly property real ix: board.known ? IslandBus.isleX : board.width / 2 - 55
            readonly property real iy: board.known ? IslandBus.isleY : 4
            readonly property real iw: board.known ? IslandBus.isleW : 110
            readonly property real ih: board.known ? IslandBus.isleH : 34
            readonly property real ir: board.known ? IslandBus.isleR : 17
            readonly property real cx: board.ix + board.iw / 2
            readonly property real base: board.iy + board.ih
            readonly property real ox: win.ox
            readonly property real oy: win.oy

            function drop(id) { root.drop(id); }
            function bury(addr) { root.bury(addr); }
            function visit(addr) { root.visit(addr); }
            function rings() { halo.restart(); }

            function arrange() {
                let total = 0;
                const list = [];
                for (let i = 0; i < bodies.count; i++) {
                    const b = bodies.itemAt(i);
                    if (!b || b.phase === "out" || b.phase === "back")
                        continue;
                    list.push(b);
                    total += b.slotW;
                }
                total += Math.max(0, list.length - 1) * 16;
                let x = board.cx - total / 2;
                for (const b of list) {
                    b.slotX = x + b.slotW / 2;
                    x += b.slotW + 16;
                }
            }
            onCxChanged: board.arrange()

            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    readonly property real k: Math.max(0, Math.min(1, halo.v * 1.6 - index * 0.28))
                    x: board.ix - 90 * k
                    y: board.iy - 34 * k
                    width: board.iw + 180 * k
                    height: board.ih + 68 * k
                    radius: height / 2
                    color: "transparent"
                    border.width: 2 * (1 - k)
                    border.color: Colors.alpha(Colors.accent, 0.6 * Math.sin(Math.PI * k))
                    visible: k > 0.001 && k < 0.999
                }
            }
            NumberAnimation {
                id: halo
                property real v: 0
                target: halo; property: "v"; from: 0; to: 1; duration: 1500; easing.type: Easing.OutSine
            }

            Repeater {
                id: bodies
                model: ScriptModel { values: root.items; objectProp: "id" }
                onCountChanged: board.arrange()
                delegate: DropBody {
                    required property var modelData
                    entry: modelData
                    host: board
                    anchors.fill: parent
                    onSlotWChanged: board.arrange()
                    onPhaseChanged: board.arrange()
                    Component.onCompleted: board.arrange()
                }
            }

            PeepPick {
                id: pick
                anchors.fill: parent
                on: root.picking
                onPicked: area => root.peepAt(area)
                onCancelled: root.picking = false
            }
        }
    }
}
