import QtQuick

Item {
    id: rings

    property real spanX: 200
    property real spanY: 28
    property bool allowed: true
    property bool touching: false
    property real touchX: 0
    property real touchY: 0
    property bool pressed: false

    readonly property real life: 1.5
    readonly property real stride: 44

    property vector4d hand: Qt.vector4d(0, 0, 0, 0)
    property matrix4x4 near: rings.none
    property matrix4x4 far: rings.none
    property real live: 0
    readonly property matrix4x4 none: Qt.matrix4x4(0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)

    property var list: []
    property real handX: 0
    property real handY: 0
    property real weight: 0
    property real lastX: 0
    property real lastY: 0
    property real pace: 0

    onTouchXChanged: rings.wake()
    onTouchYChanged: rings.wake()
    onPressedChanged: {
        if (rings.pressed && rings.touching)
            rings.drop(rings.touchX, rings.touchY, 3.6);
        rings.wake();
    }
    onTouchingChanged: {
        if (rings.touching && rings.weight < 0.02) {
            rings.handX = rings.lastX = rings.touchX;
            rings.handY = rings.lastY = rings.touchY;
            rings.pace = 0;
        }
        rings.wake();
    }
    onAllowedChanged: if (!rings.allowed) rings.still()

    function wake() {
        if (rings.allowed && !clock.running && (rings.touching || rings.weight > 0 || rings.list.length > 0))
            clock.running = true;
    }

    function still() {
        clock.running = false;
        rings.list = [];
        rings.weight = 0;
        rings.publish();
    }

    function drop(x, y, amp) {
        if (!rings.allowed)
            return;
        if (rings.list.length >= 8)
            rings.list.shift();
        rings.list.push({ x: x - rings.spanX / 2, y: y, age: 0, amp: amp });
        clock.running = true;
    }

    function pack(from) {
        const m = [];
        for (let i = 0; i < 4; i++) {
            const d = rings.list[from + i];
            m.push(d ? [d.x + rings.spanX / 2, d.y, d.age, d.amp] : [0, 0, 0, 0]);
        }
        return Qt.matrix4x4(m[0][0], m[1][0], m[2][0], m[3][0], m[0][1], m[1][1], m[2][1], m[3][1],
                            m[0][2], m[1][2], m[2][2], m[3][2], m[0][3], m[1][3], m[2][3], m[3][3]);
    }

    function publish() {
        rings.near = rings.pack(0);
        rings.far = rings.pack(4);
        rings.live = rings.list.length;
        rings.hand = Qt.vector4d(rings.handX, rings.handY, rings.weight, 0);
    }

    function step(frame) {
        const dt = Math.max(0.001, Math.min(0.034, frame));
        const glide = 1 - Math.exp(-dt / 0.055);
        const mx = (rings.touchX - rings.handX) * glide;
        const my = (rings.touchY - rings.handY) * glide;
        rings.handX += mx;
        rings.handY += my;
        const want = rings.touching ? (rings.pressed ? 4.4 : 2.4) : 0;
        rings.weight += (want - rings.weight) * (1 - Math.exp(-dt / 0.12));
        rings.pace += (Math.sqrt(mx * mx + my * my) / dt - rings.pace) * (1 - Math.exp(-dt / 0.08));

        for (const d of rings.list)
            d.age += dt;
        while (rings.list.length > 0 && rings.list[0].age > rings.life)
            rings.list.shift();

        const gx = rings.handX - rings.lastX;
        const gy = rings.handY - rings.lastY;
        if (rings.touching && gx * gx + gy * gy > rings.stride * rings.stride) {
            rings.lastX = rings.handX;
            rings.lastY = rings.handY;
            rings.drop(rings.handX, rings.handY, Math.min(1.5, 0.5 + rings.pace / 1100));
        }

        const far = Math.abs(rings.touchX - rings.handX) + Math.abs(rings.touchY - rings.handY);
        if (rings.list.length === 0 && far < 0.2 && Math.abs(want - rings.weight) < 0.01) {
            rings.weight = want;
            clock.running = false;
        }
        rings.publish();
    }

    FrameAnimation {
        id: clock
        running: false
        onTriggered: rings.step(clock.frameTime)
    }
}
