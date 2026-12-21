import QtQuick
import "root:/design"
import "root:/services"

QtObject {
    id: f

    property real p: 0

    property rect home: Qt.rect(0, 0, 100, 100)
    property real sx: 0
    property real sy: 0
    property real shw: 18
    property real shh: 18
    property real homeR: 12
    property real slotR: 18

    function ease(v, a, b) {
        const x = Math.max(0, Math.min(1, (v - a) / (b - a)));
        return x * x * x * (x * (x * 6 - 15) + 10);
    }

    readonly property real hx: f.home.x + f.home.width / 2
    readonly property real hy: f.home.y + f.home.height / 2

    function atX(v) { return Motion.mix(f.hx, f.sx, f.ease(v, 0.16, 0.94)); }
    function atY(v) {
        const sag = Math.sin(Math.PI * f.ease(v, 0.0, 0.62)) * Math.min(46, f.home.height * 0.09);
        return Motion.mix(f.hy, f.sy, f.ease(v, 0.24, 1.0)) + sag;
    }

    readonly property real shrink: f.ease(f.p, 0.0, 0.70)
    readonly property real speed: Math.sin(Math.PI * f.ease(f.p, 0.2, 0.98))

    readonly property real x: f.atX(f.p)
    readonly property real y: f.atY(f.p)
    readonly property real hw: Motion.mix(f.home.width / 2, f.shw, Math.pow(f.shrink, 0.86)) * (1 - 0.10 * f.speed * f.shrink)
    readonly property real hh: Motion.mix(f.home.height / 2, f.shh, Math.pow(f.shrink, 1.18)) * (1 + 0.16 * f.speed * f.shrink)
    readonly property real r: Motion.mix(f.homeR, Math.max(f.slotR, Math.min(f.hw, f.hh)), f.ease(f.p, 0.0, 0.55))
                              * (1 - f.ease(f.p, 0.8, 1)) + f.slotR * f.ease(f.p, 0.8, 1)
    readonly property real wob: Math.min(13, Math.min(f.hw, f.hh) * 0.085) * Math.sin(Math.PI * f.ease(f.p, 0.02, 0.92))
    readonly property real tx: f.atX(Math.max(0, f.p - 0.075))
    readonly property real ty: f.atY(Math.max(0, f.p - 0.075))
    readonly property real tr: Math.min(f.hw, f.hh) * 0.62 * f.speed * f.ease(f.p, 0.35, 0.6)
    readonly property real lens: 26 * Math.sin(Math.PI * Math.min(1, f.p * 1.0)) + 9 * f.ease(f.p, 0.6, 1)
}
