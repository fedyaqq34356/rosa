import QtQuick
import "root:/design"
import "root:/assets/ink/InkGlyphs.js" as Glyphs

Item {
    id: veil

    property Item edit: null
    property color tone: Colors.accent
    property real pour: 1
    property real melt: 0
    property real lineH: 26

    readonly property real pad: 16
    readonly property bool busy: veil.pour < 1 || veil.melt > 0 || veil.live > 0
    readonly property bool writing: veil.live > 0 && veil.hand >= 0
    property point tip: Qt.point(0, 0)
    property real pace: 13
    readonly property int cells: Math.max(1, Math.min(4, Math.round(veil.inkW / 95)))
    property real inkW: 100
    property real inkH: veil.lineH

    property var spots: []
    property int hand: -1
    property int live: 0
    property real t: 0

    function pearl(i) {
        return Qt.vector4d(veil.pad + veil.inkW * (i + 0.5) / veil.cells, veil.pad + veil.inkH / 2,
                           4.6 + 1.5 * Math.abs(Math.sin(i * 2.3 + veil.inkW)), 0);
    }

    function pack(list, from) {
        const m = [];
        for (let i = 0; i < 4; i++)
            m.push(list[from + i] || Qt.vector4d(0, 0, 0, 0));
        return Qt.matrix4x4(m[0].x, m[1].x, m[2].x, m[3].x, m[0].y, m[1].y, m[2].y, m[3].y,
                            m[0].z, m[1].z, m[2].z, m[3].z, m[0].w, m[1].w, m[2].w, m[3].w);
    }

    function changed(was, now) {
        let a = 0;
        const top = Math.min(was.length, now.length);
        while (a < top && was[a] === now[a]) a++;
        let b = 0;
        while (b < top - a && was[was.length - 1 - b] === now[now.length - 1 - b]) b++;
        const came = now.length - a - b;
        const gone = was.length - a - b;
        const kept = [];
        for (const s of veil.spots) {
            if (s.at >= a + gone) s.at += came - gone;
            else if (s.at >= a) continue;
            kept.push(s);
        }
        veil.spots = kept;
        if (came > 90) veil.rise();
        else if (came > 0) veil.put(now, a, came, 13);
        else veil.place();
        return came - gone;
    }

    function rise() {
        const text = veil.edit.text;
        veil.pour = 1;
        if (text.length > 90) {
            veil.spots = [];
            veil.place();
            riseRun.restart();
        } else {
            veil.spots = [];
            veil.put(text, 0, text.length, 13);
            let all = 0;
            for (const s of veil.spots) all += s.len;
            veil.pace = Math.max(13, all / 0.95);
        }
    }

    function put(text, at, count, pace) {
        veil.pace = pace;
        for (let i = at; i < at + count; i++) {
            const g = Glyphs.map[text[i]];
            const blank = text[i].trim() === "";
            veil.spots.push({ at: i, g: g || null, blank: blank, len: g ? Math.max(0.3, g[6]) : blank ? 0.25 : 1.6, go: 0, age: 0 });
        }
        veil.place();
    }

    function place() {
        const em = veil.edit.font.pixelSize;
        const k = em / Glyphs.em;
        veil.spots.forEach((s, i) => {
            const p = veil.edit.positionToRectangle(s.at);
            s.ox = veil.pad + p.x;
            s.oy = veil.pad + p.y + metric.ascent;
            const q = { sx: 0, sy: 0, sw: 1, sh: 1, cu: 0, cv: 0, cw: 0, ch: 0, plain: 0 };
            if (s.g) {
                q.sx = s.ox + s.g[4] * k; q.sy = s.oy + s.g[5] * k; q.sw = s.g[2] * k; q.sh = s.g[3] * k;
                q.cu = s.g[0] / Glyphs.W; q.cv = s.g[1] / Glyphs.H; q.cw = s.g[2] / Glyphs.W; q.ch = s.g[3] / Glyphs.H;
            } else if (!s.blank) {
                const n = veil.edit.positionToRectangle(s.at + 1);
                q.sx = s.ox; q.sy = veil.pad + p.y; q.sw = n.y === p.y ? Math.max(1, n.x - p.x) : em; q.sh = p.height; q.plain = 1;
            }
            if (i < strokes.count) strokes.set(i, q);
            else strokes.append(q);
        });
        while (strokes.count > veil.spots.length) strokes.remove(strokes.count - 1);
        veil.live = veil.spots.length;
        veil.show();
    }

    function show() {
        veil.spots.forEach((s, i) => {
            const it = quads.itemAt(i);
            if (!it) return;
            it.dur = s.len / veil.pace;
            it.go = s.go;
            it.age = s.age;
        });
    }

    function step(dt) {
        let behind = 0;
        for (const s of veil.spots) behind += (1 - s.go) * s.len;
        let run = dt * veil.pace * (veil.pace > 13 ? 1 : 1 + Math.max(0, behind - 1.5) * 0.45);
        let hand = -1;
        let i = 0;
        for (const s of veil.spots) {
            if (s.go >= 1) { s.age += dt; i++; continue; }
            if (run <= 0) break;
            const d = Math.min(run, (1 - s.go) * s.len);
            s.go = (1 - s.go) * s.len - d < 0.0001 ? 1 : s.go + d / s.len;
            run -= d;
            hand = i++;
        }
        veil.hand = hand;
        if (veil.hand >= 0) veil.lead(veil.spots[veil.hand]);
        let dry = 0;
        while (dry < veil.spots.length && veil.spots[dry].go >= 1 && veil.spots[dry].age > 0.8) dry++;
        if (dry > 0) {
            veil.spots = veil.spots.slice(dry);
            veil.hand = veil.hand < 0 ? -1 : veil.hand - dry;
            strokes.remove(0, dry);
            veil.live = veil.spots.length;
        }
        veil.show();
    }

    function lead(s) {
        const em = veil.edit.font.pixelSize;
        let x = s.go * 0.2, y = -0.12;
        if (s.g) {
            const w = s.g[7];
            let i = 0;
            while (i + 5 < w.length && w[i + 5] < s.go) i += 3;
            const j = Math.min(i + 3, w.length - 3);
            const f = j > i ? Math.max(0, Math.min(1, (s.go - w[i + 2]) / Math.max(0.001, w[j + 2] - w[i + 2]))) : 0;
            x = w[i] + (w[j] - w[i]) * f;
            y = w[i + 1] + (w[j + 1] - w[i + 1]) * f;
        }
        veil.tip = Qt.point(s.ox - veil.pad + x * em, s.oy - veil.pad + y * em);
    }

    FontMetrics { id: metric; font: veil.edit.font }
    ListModel { id: strokes }

    Item {
        id: marks
        width: sheet.width
        height: sheet.height
        Repeater {
            id: quads
            model: strokes
            ShaderEffect {
                required property real sx
                required property real sy
                required property real sw
                required property real sh
                required property real cu
                required property real cv
                required property real cw
                required property real ch
                required property real plain
                x: sx
                y: sy
                width: sw
                height: sh
                property real go: 0
                property real age: 0
                property real dur: 0.1
                property vector4d cell: Qt.vector4d(cu, cv, cw, ch)
                property var atlas: pages
                fragmentShader: "root:/design/shaders/inkpen.frag.qsb"
            }
        }
    }
    Image { id: pages; source: veil.live > 0 ? "root:/assets/ink/inkpen.png" : ""; visible: false; asynchronous: false }
    ShaderEffectSource {
        id: wet
        sourceItem: marks
        width: sheet.width
        height: sheet.height
        hideSource: true
        live: veil.live > 0
        visible: false
    }

    NumberAnimation { id: riseRun; target: veil; property: "pour"; from: 0; to: 1; duration: 1000; easing.type: Easing.OutSine }

    FrameAnimation {
        running: veil.busy && veil.visible
        onTriggered: {
            const dt = Math.min(0.034, frameTime);
            if (veil.live > 0) veil.step(dt);
            if (veil.live === 0 || veil.melt > 0) veil.t += dt * 1.6;
        }
    }

    ShaderEffectSource {
        id: shot
        sourceItem: veil.edit
        sourceRect: Qt.rect(-veil.pad, -veil.pad, sheet.width, sheet.height)
        width: sheet.width
        height: sheet.height
        hideSource: veil.busy
        live: veil.busy
        visible: false
    }

    ShaderEffect {
        id: sheet
        x: -veil.pad
        y: -veil.pad
        width: veil.width + veil.pad * 2
        height: veil.height + veil.pad * 2
        visible: veil.busy
        property var src: shot
        property vector2d size: Qt.vector2d(width, height)
        property real pour: veil.pour
        property real melt: veil.melt
        property real lineH: veil.lineH
        property real cells: veil.cells
        property real t: veil.t
        property color tint: veil.tone
        property var map: wet
        property real pen: veil.live > 0 ? 1 : 0
        property matrix4x4 pearls: veil.pack([0, 1, 2, 3].map(i => i < veil.cells ? veil.pearl(i) : Qt.vector4d(0, 0, 0, 0)), 0)
        fragmentShader: "root:/design/shaders/inktext.frag.qsb"
    }
}
