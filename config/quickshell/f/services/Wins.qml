pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var queue: []

    function lua(expr) { Hyprland.dispatch(expr); }
    function run(code) { Quickshell.execDetached(["hyprctl", "eval", code]); }

    function clean(addr) { return "" + addr === "" ? "" : "0x" + String(addr).replace(/^0x/, "").replace(/[^0-9a-f]/gi, ""); }

    function fetch(cb) {
        root.queue = root.queue.concat([cb]);
        if (!ask.running)
            ask.running = true;
    }

    function handleOf(addr) {
        const a = root.clean(addr);
        const list = Hyprland.toplevels.values;
        for (const t of list)
            if (root.clean(t.address) === a)
                return t.wayland;
        return null;
    }

    function stacked(list, wsId) {
        const rank = w => (w.fullscreen ? 4 : 0) + (w.pinned ? 2 : 0) + (w.floating ? 1 : 0);
        return list.filter(w => w.mapped && !w.hidden && w.size[0] > 1
                                && (wsId === undefined || w.workspace.id === wsId || w.pinned))
                   .sort((a, b) => rank(b) - rank(a) || a.focusHistoryID - b.focusHistoryID);
    }

    function inside(w, x, y) {
        return x >= w.at[0] && y >= w.at[1] && x < w.at[0] + w.size[0] && y < w.at[1] + w.size[1];
    }

    function hide(addr, space) {
        root.lua('hl.dsp.window.move({ workspace = "special:' + space + '", follow = false, window = "address:' + root.clean(addr) + '" })');
    }

    function fade(addr, v) {
        return '(function() for _, p in ipairs({ "opacity", "opacity_inactive" }) do pcall(hl.dispatch, hl.dsp.window.set_prop({ window = "address:'
            + root.clean(addr) + '", prop = p, value = "' + v + '" })) end end)';
    }

    function ghostly(addr, ms) {
        root.run(root.fade(addr, 0) + '() hl.timer(' + root.fade(addr, 1) + ', { timeout = ' + ms + ', type = "oneshot" })');
    }

    function solid(addr) { root.run(root.fade(addr, 1) + '()'); }

    function wake(addr) {
        const a = root.clean(addr);
        root.run('(function() local w = hl.get_window("address:' + a + '") if not w or w.hidden then return end'
            + ' for p, v in pairs({ render_unfocused = "1", min_size = "20 20" }) do pcall(hl.dispatch, hl.dsp.window.set_prop({ window = "address:' + a + '", prop = p, value = v })) end end)()');
    }
    function doze(addr) {
        root.run('pcall(hl.dispatch, hl.dsp.window.set_prop({ window = "address:' + root.clean(addr) + '", prop = "render_unfocused", value = "0" }))');
    }
    function bring(addr, ws) {
        root.lua('hl.dsp.window.move({ workspace = "' + ws + '", follow = false, window = "address:' + root.clean(addr) + '" })');
    }

    function focus(addr) { if (root.wsOverride === "") root.lua('hl.dsp.focus({ window = "address:' + root.clean(addr) + '" })'); }
    function close(addr) { root.lua('hl.dsp.window.close({ window = "address:' + root.clean(addr) + '" })'); }

    property string wsOverride: ""
    readonly property string activeWs: root.wsOverride !== "" ? root.wsOverride : Hyprland.focusedWorkspace ? "" + Hyprland.focusedWorkspace.id : "1"

    Process {
        id: ask
        command: ["hyprctl", "clients", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = [];
                try { list = JSON.parse(this.text); } catch (e) {}
                const q = root.queue;
                root.queue = [];
                for (const cb of q)
                    cb(list);
            }
        }
        onExited: if (root.queue.length > 0) Qt.callLater(() => ask.running = true)
    }
}
