pragma Singleton

import Quickshell
import QtQuick
import "root:/services"

Singleton {
    id: root

    property var glasses: []
    property var lamps: []
    readonly property bool allowed: Prefs.cursorLight && !Stage.gaming

    function join(g) { root.glasses.push(g); }
    function leave(g) {
        const i = root.glasses.indexOf(g);
        if (i >= 0) root.glasses.splice(i, 1);
    }

    function move(content, x, y, over) {
        let l = root.lamps.find(c => c.content === content);
        const want = over && root.allowed;
        if (!l) {
            if (!want) return;
            l = { content: content, x: x, y: y, k: 0 };
            root.lamps.push(l);
        }
        if (want) {
            if (l.k < 0.02) { l.x = x; l.y = y; }
            l.tx = x;
            l.ty = y;
        }
        l.on = want;
        tick.running = true;
    }

    onAllowedChanged: if (!root.allowed) {
        for (const l of root.lamps) l.on = false;
        if (root.lamps.length) tick.running = true;
    }

    function shine(l) {
        for (const g of root.glasses) {
            if (!g || g.home !== l.content) continue;
            if (!g.visible || l.k <= 0) {
                if (g.torch.z !== 0) g.torch = Qt.vector4d(0, 0, 0, 0);
                continue;
            }
            const p = g.mapFromItem(l.content, l.x, l.y);
            const dx = Math.max(-p.x, 0, p.x - g.width);
            const dy = Math.max(-p.y, 0, p.y - g.height);
            if (dx * dx + dy * dy > 260 * 260) {
                if (g.torch.z !== 0) g.torch = Qt.vector4d(0, 0, 0, 0);
            } else {
                g.torch = Qt.vector4d(p.x, p.y, l.k, 0);
            }
        }
    }

    function step(l, dt) {
        if (!l.content) return false;
        const a = 1 - Math.exp(-15 * dt);
        l.x += (l.tx - l.x) * a;
        l.y += (l.ty - l.y) * a;
        l.k += ((l.on ? 1 : 0) - l.k) * (1 - Math.exp((l.on ? -7 : -4.5) * dt));
        const still = Math.abs(l.tx - l.x) + Math.abs(l.ty - l.y) < 0.15;
        if (l.on && still && l.k > 0.995) l.k = 1;
        if (!l.on && l.k < 0.004) l.k = 0;
        root.shine(l);
        return !(still && l.k === 1) && l.k !== 0;
    }

    FrameAnimation {
        id: tick
        running: false
        onTriggered: {
            const dt = Math.min(0.034, frameTime);
            let busy = false;
            for (const l of root.lamps) if (root.step(l, dt)) busy = true;
            root.lamps = root.lamps.filter(l => l.content && l.k > 0);
            if (!busy) tick.running = false;
        }
    }
}
