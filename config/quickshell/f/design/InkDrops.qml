import QtQuick
import "root:/design"

ShaderEffect {
    id: rain

    property color tint: Colors.accent
    property real live: 0
    property matrix4x4 near
    property matrix4x4 far
    property real floor: rain.height - 9
    readonly property vector2d size: Qt.vector2d(width, height)
    property var list: []

    signal landed(real x, real y, real speed)

    visible: rain.live > 0
    fragmentShader: "root:/design/shaders/inkdrops.frag.qsb"

    function let_(x, y, r, wait) {
        if (rain.list.length >= 8) rain.list.shift();
        rain.list.push({ x: x, y: y, r: r, wait: wait, v: 0, s: 0, hit: -1 });
        rain.publish();
    }

    function publish() {
        const m = [];
        for (let i = 0; i < 8; i++) {
            const d = rain.list[i];
            m.push(d ? [d.x, d.y, d.r, d.s] : [0, 0, 0, 0]);
        }
        const row = (f, k) => [m[f][k], m[f + 1][k], m[f + 2][k], m[f + 3][k]];
        rain.near = Qt.matrix4x4(...row(0, 0), ...row(0, 1), ...row(0, 2), ...row(0, 3));
        rain.far = Qt.matrix4x4(...row(4, 0), ...row(4, 1), ...row(4, 2), ...row(4, 3));
        rain.live = rain.list.length;
    }

    FrameAnimation {
        running: rain.live > 0
        onTriggered: {
            const dt = Math.min(0.034, frameTime);
            for (const d of rain.list) {
                if (d.wait > 0) { d.wait -= dt; continue; }
                if (d.hit >= 0) {
                    d.hit += dt / 0.34;
                    d.s = -(1 - Math.pow(1 - Math.min(1, d.hit), 3));
                    continue;
                }
                d.v += 1900 * dt;
                d.y += d.v * dt;
                d.s = Math.min(0.85, d.v / 1300);
                if (d.y >= rain.floor) {
                    d.y = rain.floor;
                    d.hit = 0;
                    d.s = 0;
                    rain.landed(d.x, d.y, d.v);
                }
            }
            rain.list = rain.list.filter(d => d.hit < 1);
            rain.publish();
        }
    }
}
