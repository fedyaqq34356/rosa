import Quickshell
import QtQuick
import "root:/design"
import "root:/reusables"
import "root:/services"
import "root:/reusables/snake.js" as Lib

Item {
    id: face

    property string variant: "roam"
    property real boxWidth: 0
    property real boxHeight: 0

    readonly property bool stretchy: true
    readonly property real minWidth: 220
    readonly property real minHeight: 140

    implicitWidth: face.boxWidth > 0 ? face.boxWidth : 460
    implicitHeight: face.boxHeight > 0 ? face.boxHeight : 280

    readonly property bool live: Window.window !== null && Window.window.visible
                                 && !Stage.gaming && face.width > 0

    readonly property real r: 9
    readonly property real speed: 62
    readonly property real bodyLength: Math.min(340, (face.width + face.height) * 0.42)

    property var trail: []
    property real hx: 0
    property real hy: 0
    property real heading: 0
    property real clock: 0
    property bool ready: false

    property real berryX: 0
    property real berryY: 0
    property real berryA: 0
    property real berryIn: 4
    property bool berryUp: false

    property real nextBlink: 2.5
    property real blinkT: -1
    property real nextTongue: 1.5
    property real tongueT: -1
    property real gulpT: -1
    property real happyT: 0

    function init() {
        face.hx = face.width * 0.5;
        face.hy = face.height * 0.5;
        face.heading = Math.random() * Math.PI * 2;
        const pts = [];
        for (let i = 0; i < 60; i++)
            pts.push({ x: face.hx - Math.cos(face.heading) * i * 2,
                       y: face.hy - Math.sin(face.heading) * i * 2 });
        face.trail = pts;
        face.ready = true;
    }

    function spawnBerry() {
        const m = Math.min(face.width, face.height) * 0.3;
        face.berryX = m + Math.random() * Math.max(1, face.width - 2 * m);
        face.berryY = m + Math.random() * Math.max(1, face.height - 2 * m);
        face.berryUp = true;
    }

    function step(dt) {
        if (!face.ready)
            face.init();
        dt = Math.min(dt, 0.05);
        face.clock += dt;

        const W = face.width;
        const H = face.height;
        const t = face.clock;

        let want = face.heading + (Math.sin(t * 0.63) * 0.9 + Math.sin(t * 1.71 + 1.3) * 0.45) * dt * 2.2;
        if (face.berryUp && face.berryA > 0.6)
            want = Math.atan2(face.berryY - face.hy, face.berryX - face.hx);

        const m = Math.min(W, H) * 0.26;
        let rx = 0;
        let ry = 0;
        if (face.hx < m) rx = (m - face.hx) / m;
        else if (face.hx > W - m) rx = -(face.hx - (W - m)) / m;
        if (face.hy < m) ry = (m - face.hy) / m;
        else if (face.hy > H - m) ry = -(face.hy - (H - m)) / m;
        if (rx !== 0 || ry !== 0) {
            const k = 3.4;
            want = Math.atan2(Math.sin(want) + ry * k, Math.cos(want) + rx * k);
        }

        const turn = Lib.angleDiff(want, face.heading);
        const maxTurn = 1.55 * dt;
        face.heading += Math.max(-maxTurn, Math.min(maxTurn, turn));

        const sp = face.speed * (0.85 + 0.15 * Math.sin(t * 0.9));
        face.hx += Math.cos(face.heading) * sp * dt;
        face.hy += Math.sin(face.heading) * sp * dt;
        face.hx = Math.max(face.r, Math.min(W - face.r, face.hx));
        face.hy = Math.max(face.r, Math.min(H - face.r, face.hy));

        const tr = face.trail;
        const last = tr[0];
        if (!last || Math.hypot(face.hx - last.x, face.hy - last.y) > 1.5)
            tr.unshift({ x: face.hx, y: face.hy });
        else
            tr[0] = { x: face.hx, y: face.hy };

        let acc = 0;
        let cut = tr.length;
        for (let i = 1; i < tr.length; i++) {
            acc += Math.hypot(tr[i].x - tr[i - 1].x, tr[i].y - tr[i - 1].y);
            if (acc > face.bodyLength) {
                cut = i + 1;
                break;
            }
        }
        tr.length = cut;

        if (!face.berryUp) {
            face.berryIn -= dt;
            if (face.berryIn <= 0)
                face.spawnBerry();
        }
        if (face.berryUp) {
            face.berryA = Math.min(1, face.berryA + dt * 1.6);
            if (Math.hypot(face.berryX - face.hx, face.berryY - face.hy) < face.r * 1.6) {
                face.berryUp = false;
                face.berryIn = 5 + Math.random() * 6;
                face.gulpT = 0;
                face.happyT = 0.9;
            }
        } else {
            face.berryA = Math.max(0, face.berryA - dt * 5);
        }

        if (face.gulpT >= 0) {
            face.gulpT += dt / 2.2;
            if (face.gulpT > 1)
                face.gulpT = -1;
        }

        face.nextBlink -= dt;
        if (face.nextBlink <= 0 && face.blinkT < 0) {
            face.blinkT = 0;
            face.nextBlink = 2.5 + Math.random() * 4;
        }
        let blink = 1;
        if (face.blinkT >= 0) {
            face.blinkT += dt / 0.22;
            blink = Math.abs(1 - 2 * Math.min(1, face.blinkT));
            if (face.blinkT >= 1) {
                face.blinkT = -1;
                blink = 1;
            }
        }
        face.nextTongue -= dt;
        if (face.nextTongue <= 0 && face.tongueT < 0) {
            face.tongueT = 0;
            face.nextTongue = 2 + Math.random() * 5;
        }
        let tongue = 0;
        if (face.tongueT >= 0) {
            face.tongueT += dt / 0.7;
            const k = face.tongueT;
            tongue = Math.sin(Math.min(1, k) * Math.PI) * (0.75 + 0.25 * Math.sin(k * 40));
            if (k >= 1) {
                face.tongueT = -1;
                tongue = 0;
            }
        }

        face.happyT = Math.max(0, face.happyT - dt);
        snake.mood = face.happyT > 0 ? 1 : 0;
        snake.time = face.clock;
        snake.blink = blink;
        snake.tongue = Math.max(0, tongue);
        snake.gulp = face.gulpT;
        snake.food = Qt.vector4d(face.berryX, face.berryY, face.r * 0.62, face.berryA);
        snake.push(Lib.chaikin(Lib.resample(tr, 36), 2));
    }

    onWidthChanged: face.ready = false
    onHeightChanged: face.ready = false

    SnakeBody {
        id: snake
        anchors.fill: parent
        radius: face.r
        glow: 0.45
    }

    FrameAnimation {
        running: face.live
        onTriggered: face.step(frameTime)
    }
}
