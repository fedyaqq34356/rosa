pragma Singleton

import Quickshell
import QtQuick
import "root:/services"

Singleton {
    id: root

    property var list: []

    Component {
        id: watcher
        Item {
            id: watch
            readonly property bool dentWatch: true
            anchors.fill: parent
            z: 1e6
            PointHandler {
                id: hand
                acceptedButtons: Qt.LeftButton
                enabled: watch.Window.visibility !== Window.Hidden
                onActiveChanged: if (hand.active) root.press(watch.parent, hand)
            }
            HoverHandler {
                id: over
                parent: watch.parent
                function tell() { Torch.move(watch.parent, over.point.position.x, over.point.position.y, over.hovered); }
                onPointChanged: over.tell()
                onHoveredChanged: over.tell()
            }
        }
    }

    function watch(content) {
        if (!content) return;
        for (const c of content.children)
            if (c.dentWatch) return;
        watcher.createObject(content);
    }

    function find(item, content, p) {
        if (!item.visible || item.opacity < 0.02) return null;
        const q = item.mapFromItem(content, p.x, p.y);
        const inside = q.x >= 0 && q.y >= 0 && q.x < item.width && q.y < item.height;
        if (item.clip && !inside) return null;
        let kids = Array.from(item.children);
        if (kids.some(k => k.z !== 0)) kids = kids.map((k, i) => [k, i]).sort((a, b) => a[0].z - b[0].z || a[1] - b[1]).map(k => k[0]);
        for (let i = kids.length - 1; i >= 0; i--) {
            const got = root.find(kids[i], content, p);
            if (got) return got;
        }
        return inside && item.dent !== undefined && item.bevel !== undefined ? item : null;
    }

    function press(content, hand) {
        if (Stage.gaming || !Prefs.liquid) return;
        const p = hand.point.position;
        const glass = root.find(content, content, p);
        if (!glass) return;
        const at = glass.mapFromItem(content, p.x, p.y);
        for (const d of root.list) if (d.hand === hand) d.down = false;
        const old = root.list.find(d => d.glass === glass);
        const d = old || { glass: glass, depth: 0, speed: 0 };
        d.content = content;
        d.hand = hand;
        d.held = 0;
        d.wave = 0.0001;
        d.down = true;
        if (!old || d.depth < 0.05) { d.x = at.x; d.y = at.y; }
        if (!old) root.list = root.list.concat([d]);
    }

    function step(d, dt) {
        if (!d.glass || !d.glass.visible) {
            if (d.glass) d.glass.dent = Qt.vector4d(0, 0, 0, 0);
            return false;
        }
        d.held += dt;
        if (d.down && (!d.hand || !d.hand.active)) d.down = false;
        const push = d.down || d.held < 0.11;
        const goal = push ? 1 : 0;
        const w = push ? 24 : 9.5;
        const x = d.depth - goal;
        const c = (d.speed + w * x) * dt;
        const e = Math.exp(-w * dt);
        d.speed = (d.speed - w * c) * e;
        d.depth = Math.max(0, goal + (x + c) * e);
        d.wave = Math.min(1, d.wave + dt / 0.95);
        if (d.down) {
            const p = d.glass.mapFromItem(d.content, d.hand.point.position.x, d.hand.point.position.y);
            const k = 1 - Math.exp(-18 * dt);
            d.x += (p.x - d.x) * k;
            d.y += (p.y - d.y) * k;
        }
        const over = !push && d.wave >= 1 && d.depth < 0.004;
        d.glass.dent = over ? Qt.vector4d(0, 0, 0, 0) : Qt.vector4d(d.x, d.y, d.depth, d.wave);
        return !over;
    }

    FrameAnimation {
        running: root.list.length > 0
        onTriggered: {
            const dt = Math.min(0.034, frameTime);
            const left = root.list.filter(d => root.step(d, dt));
            if (left.length !== root.list.length) root.list = left;
        }
    }
}
