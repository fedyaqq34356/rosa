import QtQuick
import "root:/design"
import "snake.js" as Lib

ShaderEffect {
    id: body

    property real radius: 10
    property real time: 0
    property real dissolve: 0
    property real glow: 0.4
    property real gulp: -1
    property real shadow: 0.55
    property real blink: 1
    property real tongue: 0
    property vector4d food: Qt.vector4d(0, 0, 0, 0)
    property real mood: 0
    property vector2d lookDir: Qt.vector2d(0, 0)

    property color colA: Colors.accent
    property color colB: Colors.accentAlt
    property color colC: Colors.accentGlow
    property color colFood: Colors.bad

    property vector2d size: Qt.vector2d(body.width, body.height)
    property real count: 0
    property real bodyLen: 0
    property vector4d face: Qt.vector4d(body.blink, body.tongue, body.mood, 0)
    property vector4d look: Qt.vector4d(body.lookDir.x, body.lookDir.y, 0, 0)

    property vector4d q0
    property vector4d q1
    property vector4d q2
    property vector4d q3
    property vector4d q4
    property vector4d q5
    property vector4d q6
    property vector4d q7
    property vector4d q8
    property vector4d q9
    property vector4d q10
    property vector4d q11
    property vector4d q12
    property vector4d q13
    property vector4d q14
    property vector4d q15
    property vector4d q16
    property vector4d q17
    property vector4d q18
    property vector4d q19
    property vector4d q20
    property vector4d q21
    property vector4d q22
    property vector4d q23
    property vector4d q24
    property vector4d q25
    property vector4d q26
    property vector4d q27
    property vector4d q28
    property vector4d q29
    property vector4d q30
    property vector4d q31
    property vector4d q32
    property vector4d q33
    property vector4d q34
    property vector4d q35
    property vector4d q36
    property vector4d q37
    property vector4d q38
    property vector4d q39
    property vector4d q40
    property vector4d q41
    property vector4d q42
    property vector4d q43
    property vector4d q44
    property vector4d q45
    property vector4d q46
    property vector4d q47

    readonly property int maxPoints: 96

    property real _lx: 0
    property real _ly: 0
    function aimAt(head) {
        let tx = 0;
        let ty = 0;
        if (body.food.w > 0.3) {
            const dx = body.food.x - head.x;
            const dy = body.food.y - head.y;
            const l = Math.hypot(dx, dy);
            if (l > 1) {
                const k = Math.min(1, l / (body.radius * 3));
                tx = dx / l * k;
                ty = dy / l * k;
            }
        }
        body._lx += (tx - body._lx) * 0.12;
        body._ly += (ty - body._ly) * 0.12;
        body.lookDir = Qt.vector2d(body._lx, body._ly);
    }

    function push(pts) {
        if (!pts || pts.length < 2) {
            body.count = 0;
            return;
        }
        const len = Lib.pathLength(pts);
        const n = Math.max(2, Math.min(body.maxPoints,
                    Math.round(len / Math.max(2, body.radius * 0.55)) + 2));
        const r = Lib.resample(pts, n);
        for (let i = 0; i < 48; i++) {
            const a = r[Math.min(2 * i, r.length - 1)];
            const b = r[Math.min(2 * i + 1, r.length - 1)];
            body["q" + i] = Qt.vector4d(a.x, a.y, b.x, b.y);
        }
        body.bodyLen = len;
        body.aimAt(r[0]);
        body.count = r.length;
    }

    blending: true
    fragmentShader: Qt.resolvedUrl("../design/shaders/snake.frag.qsb")
}
