pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property var queue: []

    function lua(expr) { Hyprland.dispatch(expr); }
    function run(code) { Quickshell.execDetached(["hyprctl", "eval", code]); }

    readonly property string active: {
        const w = ToplevelManager.activeToplevel;
        const t = w ? Hyprland.toplevels.values.find(t => t.wayland === w) : Hyprland.activeToplevel;
        return t ? root.clean(t.address) : "";
    }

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

    function bringWhole(addr, ws) {
        const w = "address:" + root.clean(addr);
        root.run('(function() pcall(hl.dispatch, hl.dsp.window.move({ workspace = "' + ws + '", follow = false, window = "' + w + '" }))'
            + ' pcall(function() local w = hl.get_window("' + w + '") if not w or not w.floating or not w.monitor then return end'
            + ' local m = w.monitor local k = m.scale or 1 local r = type(m.reserved) == "table" and m.reserved or {}'
            + ' local x0, y0 = m.position.x + (r.left or 0) + 8, m.position.y + (r.top or 0) + 8'
            + ' local x1, y1 = m.position.x + (m.size.width or m.size.x) / k - (r.right or 0) - 8, m.position.y + (m.size.height or m.size.y) / k - (r.bottom or 0) - 8'
            + ' local x = math.floor(math.max(x0, math.min(w.at.x, x1 - w.size.x))) local y = math.floor(math.max(y0, math.min(w.at.y, y1 - w.size.y)))'
            + ' if x ~= w.at.x or y ~= w.at.y then hl.dispatch(hl.dsp.window.move({ x = x, y = y, window = "' + w + '" })) end end) end)()');
    }

    function unveil(place, ws) {
        root.run('(function() local w = hl.get_active_window() if w and w.workspace and w.workspace.name == "' + place + '" then'
            + ' pcall(hl.dispatch, hl.dsp.window.move({ workspace = "' + ws + '", follow = true, window = "address:" .. w.address })) end'
            + ' for _, m in ipairs(hl.get_monitors()) do local s = m.active_special_workspace if s and s.name == "' + place + '" then'
            + ' pcall(hl.dispatch, hl.dsp.workspace.toggle_special("' + place.replace("special:", "") + '")) end end end)()');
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
