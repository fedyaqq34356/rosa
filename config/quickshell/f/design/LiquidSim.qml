import QtQuick

Item {
    id: sim

    property real spanX: 200
    property real spanY: 28
    property real depth: 10
    property real driftX: 0
    property real driftY: 0
    property real growY: 0.5
    property bool allowed: true

    property bool touching: false
    property real touchX: 0
    property real touchY: 0
    property real pressing: 0

    property matrix4x4 field: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
    readonly property bool awake: clock.running

    readonly property real gravity: 19620
    readonly property real tension: 576000
    readonly property real viscosity: 200
    readonly property real friction: 4.2

    readonly property var nx: [1, 2, 3, 4, 5, 6, 7, 8, 0, 1, 2, 3, 4, 0, 1, 2]
    readonly property var ny: [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 2, 2, 2]

    property var q: new Array(16).fill(0)
    property var v: new Array(16).fill(0)
    property real seenX: 0
    property real seenY: 0
    property real seenDX: 0
    property real seenDY: 0
    property real velX: 0
    property real velY: 0
    property real velDX: 0
    property real velDY: 0
    property real weight: 0
    property real handX: 0
    property real handY: 0
    property int calm: 0

    onSpanXChanged: sim.wake()
    onSpanYChanged: sim.wake()
    onDriftXChanged: sim.wake()
    onDriftYChanged: sim.wake()
    onTouchingChanged: sim.wake()
    onTouchXChanged: sim.wake()
    onTouchYChanged: sim.wake()
    onPressingChanged: sim.wake()
    onAllowedChanged: {
        if (!sim.allowed) {
            sim.still();
            return;
        }
        sim.rest();
        sim.wake();
    }

    function wake() {
        if (!sim.allowed)
            return;
        sim.calm = 0;
        if (clock.running)
            return;
        sim.velX = sim.velY = sim.velDX = sim.velDY = 0;
        clock.running = true;
    }

    function still() {
        clock.running = false;
        sim.q = new Array(16).fill(0);
        sim.v = new Array(16).fill(0);
        sim.weight = 0;
        sim.rest();
        sim.publish();
    }

    function rest() {
        sim.seenX = sim.spanX;
        sim.seenY = sim.spanY;
        sim.seenDX = sim.driftX;
        sim.seenDY = sim.driftY;
    }

    Component.onCompleted: sim.rest()

    function share(n, at, room, w) {
        const span = Math.max(8, room);
        const k = n * Math.PI / span;
        const c = n > 0 ? 2 : 1;
        return c * Math.min(1, 2.5066 * w / span) * Math.exp(-k * k * w * w / 2)
             * Math.cos(k * Math.max(0, Math.min(span, at)));
    }

    function drop(x, y, speed, w) {
        if (!sim.allowed)
            return;
        sim.wake();
        const v = sim.v;
        for (let i = 0; i < 16; i++)
            v[i] -= speed * sim.share(sim.nx[i], x, sim.spanX, w)
                          * sim.share(sim.ny[i], y, sim.spanY, w);
    }

    function publish() {
        const q = sim.q;
        sim.field = Qt.matrix4x4(q[0], q[4], q[8], q[12], q[1], q[5], q[9], q[13],
                                 q[2], q[6], q[10], q[14], q[3], q[7], q[11], q[15]);
    }

    function step(frame) {
        const dt = Math.max(0.001, Math.min(0.034, frame));
        const X = Math.max(20, sim.spanX);
        const Y = Math.max(8, sim.spanY);
        const h = Math.max(4, sim.depth);

        const ease = 1 - Math.exp(-dt / 0.028);
        const dX = ((sim.spanX - sim.seenX) / dt - sim.velX) * ease;
        const dY = ((sim.spanY - sim.seenY) / dt - sim.velY) * ease;
        const dDX = ((sim.driftX - sim.seenDX) / dt - sim.velDX) * ease;
        const dDY = ((sim.driftY - sim.seenDY) / dt - sim.velDY) * ease;
        sim.velX += dX;
        sim.velY += dY;
        sim.velDX += dDX;
        sim.velDY += dDY;
        sim.rest();

        const pull = 1 - Math.exp(-dt / 0.09);
        const want = sim.touching ? 0.9 + 2.0 * sim.pressing : 0;
        sim.weight += (want - sim.weight) * pull;
        if (sim.weight < 0.05 && sim.touching) {
            sim.handX = sim.touchX;
            sim.handY = sim.touchY;
        } else {
            sim.handX += (sim.touchX - sim.handX) * (1 - Math.exp(-dt / 0.05));
            sim.handY += (sim.touchY - sim.handY) * (1 - Math.exp(-dt / 0.05));
        }

        const q = sim.q;
        const v = sim.v;
        const parts = Math.ceil(dt / 0.004);
        const s = dt / parts;
        let busy = 0;

        for (let i = 0; i < 16; i++) {
            const n = sim.nx[i];
            const m = sim.ny[i];
            const kx = n * Math.PI / X;
            const ky = m * Math.PI / Y;
            const k = Math.sqrt(kx * kx + ky * ky);
            const th = Math.tanh(k * h);
            const w2 = Math.min(90000, (sim.gravity * k + sim.tension * k * k * k) * th);
            const damp = Math.exp(-(sim.friction + 2 * sim.viscosity * k * k) * s);

            const soft = Math.exp(-k * k * 160);
            if (m === 0) {
                if (n % 2 === 0)
                    v[i] -= 0.9 * soft * h * dX / X;
                else
                    v[i] += 1.8 * soft * h * dDX / X;
            } else if (n === 0) {
                if (m === 2)
                    v[i] -= 0.9 * h * dY / Y;
                else
                    v[i] += 1.8 * h * (dDY + sim.growY * dY) / Y;
            }

            const cap = Math.min(3.2, 0.42 / k);
            const force = sim.weight > 0.001
                ? -sim.weight * 4 * sim.gravity * k * th
                  * sim.share(n, sim.handX, X, 16) * sim.share(m, sim.handY, Y, 12) : 0;
            const push = Math.max(-0.95 * cap * w2, Math.min(0.95 * cap * w2, force));
            for (let j = 0; j < parts; j++) {
                v[i] = (v[i] + (push - w2 * q[i]) * s) * damp;
                q[i] += v[i] * s;
            }
            const over = Math.abs(q[i]) / cap;
            if (over > 1) {
                q[i] /= over;
                v[i] *= 0.6;
            }
            busy = Math.max(busy, Math.abs(v[i]) * 0.3, Math.abs(push / w2 - q[i]) * 5);
        }

        sim.publish();

        const moving = Math.abs(sim.velX) + Math.abs(sim.velY) + Math.abs(sim.velDX) + Math.abs(sim.velDY);
        sim.calm = busy < 0.35 && moving < 1.5 && Math.abs(want - sim.weight) < 0.01 ? sim.calm + 1 : 0;
        if (sim.calm > 8) {
            clock.running = false;
            if (!sim.touching) {
                sim.weight = 0;
                sim.q = new Array(16).fill(0);
                sim.v = new Array(16).fill(0);
                sim.publish();
            }
        }
    }

    FrameAnimation {
        id: clock
        running: false
        onTriggered: sim.step(clock.frameTime)
    }
}
