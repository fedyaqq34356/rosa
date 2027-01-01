import QtQuick
import "plan.js" as Plan

Item {
    id: words
    property string text: ""
    property real s: 0
    property real from: 0
    property real step: 0.07
    property real gone: 1e6
    property real loose: 0
    property real size: 40
    property int seed: 0
    property var sniff: []
    readonly property int shown: Math.max(0, Math.min(text.length, Math.floor((s - from) / step)))
    function at(n) { return measure.implicitWidth > 0 ? metrics.advanceWidth(text.slice(0, n)) : 0; }
    width: measure.implicitWidth
    Text { id: measure; visible: false; text: words.text; font: metrics.font }
    height: size * 1.4
    visible: s > from - 0.6 && s < gone + 3
    FontMetrics { id: metrics; font.family: "Adwaita Sans"; font.pixelSize: words.size; font.weight: Font.Medium }
    Repeater {
        model: words.text.length
        Text {
            required property int index
            readonly property real r: Plan.rnd(index + words.seed * 31)
            readonly property real q: Plan.rnd(index * 3.7 + words.seed * 17 + 5)
            readonly property real out: Plan.ease(words.s, words.gone + r * 0.9, words.gone + r * 0.9 + 1.3)
            readonly property real w: words.loose * (0.45 + r)
            readonly property real t0: words.sniff.length ? words.sniff[index * 2 < words.text.length ? 0 : 1] + r * 0.22 : 1e6
            readonly property real suck: Math.pow(Math.max(0, Math.min(1, (words.s - t0) / 0.42)), 2)
            scale: 1 - 0.85 * suck
            text: words.text[index]
            font: metrics.font
            color: Qt.hsva((words.s * 0.10 + index * 0.035) % 1, Math.min(0.75, words.loose * 0.75), 1, 1)
            opacity: index < words.shown ? (1 - out) * (1 - Math.pow(suck, 6)) : 0
            x: words.at(index) + (words.width / 2 - words.at(index)) * suck + w * words.size * (1.1 * Math.sin(words.s * 0.9 + index * 0.55) + (q - 0.5) * 2.4 * words.loose)
            y: w * words.size * (1.5 * Math.sin(words.s * 1.15 + index * 0.42) + (r - 0.5) * 3.0 * words.loose) + out * words.size * 2.5 - words.size * (6 * suck + (r - 0.5) * 2.5 * suck * (1 - suck))
            rotation: w * 32 * Math.sin(words.s * 0.8 + index * 1.3) + (q - 0.5) * 160 * suck
            transform: Scale {
                origin.y: words.size * 0.3
                yScale: 1 + w * (0.9 + 0.9 * Math.sin(words.s * 1.4 + index * 0.6)) + out * 2.5
            }
        }
    }
    Rectangle {
        width: 3; height: words.size * 1.1; y: words.size * 0.14
        x: words.at(words.shown) + 5
        color: "white"
        readonly property real end: words.from + words.text.length * words.step
        opacity: words.s > (words.sniff.length ? words.sniff[1] : end + 0.9) ? 0 : words.s > words.from && words.s < end ? 1 : Math.sin(words.s * 6) > 0 ? 1 : 0
    }
}
