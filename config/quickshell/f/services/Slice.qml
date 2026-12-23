pragma Singleton

import Quickshell
import QtQuick
import "root:/services"

Singleton {
    id: root

    property string phase: "idle"
    property bool shown: false
    property var win: null
    property var next: null
    property bool upright: true
    property real at: 0.5
    property bool backwards: false
    property var scr: null

    function line(pts) {
        if (!pts || pts.length < 4) return null;
        const a = pts[0], b = pts[pts.length - 1], dx = b.x - a.x, dy = b.y - a.y, len = Math.hypot(dx, dy);
        if (len < 220) return null;
        const upright = Math.abs(dy) > Math.abs(dx);
        if (Math.min(Math.abs(dx), Math.abs(dy)) > 0.22 * len) return null;
        let way = 0;
        for (let i = 0; i < pts.length; i++) {
            const p = pts[i];
            if (Math.abs(dx * (a.y - p.y) - (a.x - p.x) * dy) / len > Math.max(16, len * 0.05)) return null;
            if (i) way += Math.hypot(p.x - pts[i - 1].x, p.y - pts[i - 1].y);
        }
        if (way > len * 1.18) return null;
        return { a: a, b: b, upright: upright, x: (a.x + b.x) / 2, y: (a.y + b.y) / 2, back: upright ? dy < 0 : dx < 0 };
    }

    function begin(l, scr, done) {
        if (root.phase !== "idle") { done(false); return; }
        Wins.fetch(list => {
            const here = Wins.stacked(list, Number(Wins.activeWs));
            const w = here.find(w => Wins.inside(w, l.x, l.y));
            if (!w || w.fullscreen) { done(false); return; }
            const lo = l.upright ? w.at[1] : w.at[0], size = l.upright ? w.size[1] : w.size[0];
            const s = l.upright ? Math.min(l.a.y, l.b.y) : Math.min(l.a.x, l.b.x), e = l.upright ? Math.max(l.a.y, l.b.y) : Math.max(l.a.x, l.b.x);
            if (Math.min(e, lo + size) - Math.max(s, lo) < size * 0.6) { done(false); return; }
            root.win = w;
            root.upright = l.upright;
            root.backwards = l.back;
            root.at = Math.max(0.2, Math.min(0.8, l.upright ? (l.x - w.at[0]) / w.size[0] : (l.y - w.at[1]) / w.size[1]));
            const rest = list.filter(o => o.mapped && !o.hidden && !o.pinned && !o.fullscreen && o.address !== w.address && o.workspace.id > 0)
                .sort((a, b) => a.focusHistoryID - b.focusHistoryID);
            root.next = rest.find(o => o.workspace.id === w.workspace.id && !o.floating) || rest[0] || null;
            root.scr = scr;
            root.phase = "open";
            done(true);
        });
    }
    function cut() {
        const side = root.upright ? "r" : "d", share = (root.at * 2).toFixed(3);
        Wins.run(root.next ? 'rosa_cut("' + Wins.clean(root.win.address) + '","' + Wins.clean(root.next.address) + '","' + side + '",' + share + ')'
            : 'rosa_cut("' + Wins.clean(root.win.address) + '",nil,"' + side + '",' + share + ')');
        root.phase = "close";
    }
}
