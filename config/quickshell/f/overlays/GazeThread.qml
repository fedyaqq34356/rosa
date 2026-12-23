import QtQuick
import QtQuick.Shapes as Sh
import "root:/design"

Item {
    id: th

    property var ink: []
    property var a: []
    property var b: []
    property var fine: []
    property real k: 1
    property real wide: 2
    property color hue: Colors.accent
    readonly property int count: 120
    readonly property var line: {
        if (th.b.length === 0) return th.ink;
        if (th.k >= 1) return th.fine;
        const out = new Array(th.b.length);
        for (let i = 0; i < out.length; i++) {
            const p = th.a[i], q = th.b[i];
            out[i] = Qt.point(p.x + (q.x - p.x) * th.k, p.y + (q.y - p.y) * th.k);
        }
        return out;
    }

    function clear() { flow.stop(); th.ink = []; th.a = []; th.b = []; th.fine = []; th.k = 1; }

    function even(src, closed) {
        const pts = closed ? src.concat([src[0]]) : src;
        const run = [0];
        for (let i = 1; i < pts.length; i++) run.push(run[i - 1] + Math.hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y));
        const all = run[run.length - 1], out = [];
        let j = 1;
        for (let i = 0; i <= th.count; i++) {
            const d = all * i / th.count;
            while (j < pts.length - 1 && run[j] < d) j++;
            const s = Math.max(0.0001, run[j] - run[j - 1]), f = Math.max(0, Math.min(1, (d - run[j - 1]) / s));
            out.push(Qt.point(pts[j - 1].x + (pts[j].x - pts[j - 1].x) * f, pts[j - 1].y + (pts[j].y - pts[j - 1].y) * f));
        }
        return out;
    }

    function around(r, rad) {
        const c = Math.min(rad, r.width / 2, r.height / 2), out = [];
        const arc = (cx, cy, from) => { for (let i = 0; i <= 10; i++) { const w = from + Math.PI / 2 * i / 10; out.push(Qt.point(cx + Math.cos(w) * c, cy + Math.sin(w) * c)); } };
        arc(r.x + r.width - c, r.y + c, -Math.PI / 2);
        arc(r.x + r.width - c, r.y + r.height - c, 0);
        arc(r.x + c, r.y + r.height - c, Math.PI / 2);
        arc(r.x + c, r.y + c, Math.PI);
        out.push(out[0]);
        return out;
    }

    function flowTo(r, rad, ms) {
        const was = th.line, rim = th.around(r, rad);
        if (was.length < 2) { th.b = rim; th.fine = rim; th.k = 1; return; }
        const from = was.length > th.count ? was.slice(0, th.count + 1) : th.even(was, true);
        if (from.length <= th.count) { th.b = rim; th.fine = rim; th.k = 1; return; }
        let goal = th.even(rim.slice(0, -1), true).slice(0, th.count), turn = 0;
        for (let i = 0; i < th.count; i++) turn += from[i].x * from[i + 1].y - from[i + 1].x * from[i].y;
        if (turn < 0) goal.reverse();
        let mx = 0, my = 0;
        for (const p of from) { mx += p.x / from.length; my += p.y / from.length; }
        const gx = r.x + r.width / 2, gy = r.y + r.height / 2;
        let best = 0, far = 1e12;
        for (let s = 0; s < th.count; s += 2) {
            let sum = 0;
            for (let i = 0; i < th.count; i += 10) {
                const g = goal[(i + s) % th.count];
                sum += Math.pow(g.x - gx - from[i].x + mx, 2) + Math.pow(g.y - gy - from[i].y + my, 2);
            }
            if (sum < far) { far = sum; best = s; }
        }
        goal = goal.slice(best).concat(goal.slice(0, best));
        goal.push(goal[0]);
        flow.stop();
        th.a = from;
        th.k = 0;
        th.b = goal;
        th.fine = rim;
        flow.duration = ms;
        flow.start();
    }
    NumberAnimation { id: flow; target: th; property: "k"; from: 0; to: 1; easing.type: Easing.InOutCubic }

    component Strand: Sh.ShapePath {
        fillColor: "transparent"
        capStyle: Sh.ShapePath.RoundCap
        joinStyle: Sh.ShapePath.RoundJoin
        PathPolyline { path: th.line }
    }
    Sh.Shape {
        anchors.fill: parent
        preferredRendererType: Sh.Shape.CurveRenderer
        visible: th.line.length > 1
        Strand { strokeWidth: th.wide * 7; strokeColor: Qt.rgba(0, 0, 0, 0.10) }
        Strand { strokeWidth: th.wide * 3.6; strokeColor: "#000000" }
    }
    Sh.Shape {
        x: Sun.key.x * th.wide * 0.9
        y: Sun.key.y * th.wide * 0.9
        width: parent.width; height: parent.height
        preferredRendererType: Sh.Shape.CurveRenderer
        visible: th.line.length > 1
        Strand { strokeWidth: th.wide * 1.5; strokeColor: Colors.alpha(th.hue, 0.35) }
        Strand { strokeWidth: th.wide * 0.55; strokeColor: Qt.tint(Sun.tint, Colors.alpha(th.hue, 0.2)) }
    }
}
