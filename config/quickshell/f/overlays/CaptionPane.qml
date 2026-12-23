import QtQuick
import QtQuick.Effects
import "root:/design"

Item {
    id: pane

    property real room: 860
    property real pixelSize: 30
    property bool open: false
    property bool pinned: false
    onPinnedChanged: if (!pane.pinned) rest.restart()
    readonly property real lh: Math.round(pane.pixelSize * 1.42)
    readonly property real padX: Math.round(pane.pixelSize * 1.05)
    readonly property real padY: Math.round(pane.pixelSize * 0.62)
    readonly property int rows: Math.min(2, pane.lastRow - pane.firstRow + 1)

    property real tipX: 0
    property real spare: 0
    property int base: 0
    property int current: -1
    property int firstRow: 0
    property int lastRow: 0
    property real k: pane.open && words.count > 0 ? 1 : 0

    width: pane.room
    height: pane.lh * 2 + pane.padY * 2

    Behavior on k { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }
    onKChanged: if (pane.k === 0 && !pane.open) pane.clear()

    function clear() {
        words.clear();
        pane.base = 0;
        pane.current = -1;
        pane.firstRow = 0;
        pane.lastRow = 0;
        pane.tipX = 0;
    }

    function begin(id) {
        if (pane.current === id) return;
        pane.current = id;
        pane.base = words.count;
    }

    function write(raw, known) {
        const list = [];
        let sure = 0;
        for (let i = 0; i < raw.length; i++) {
            if (list.length > 0 && /^[-–—.,!?…:;]+$/.test(raw[i])) { list[list.length - 1] += "\u00a0" + raw[i]; continue; }
            list.push(raw[i]);
            if (i < known) sure = list.length;
        }
        for (let i = 0; i < list.length; i++) {
            const at = pane.base + i;
            if (at < words.count) {
                if (words.get(at).word !== list[i]) words.setProperty(at, "word", list[i]);
                if (words.get(at).sure !== (i < sure)) words.setProperty(at, "sure", i < sure);
            } else {
                words.append({ word: list[i], sure: i < sure, head: i === 0, px: 0, line: pane.lastRow });
            }
        }
        while (words.count > pane.base + list.length) words.remove(words.count - 1);
        pane.flow();
    }

    function part(id, sure, tail) {
        pane.begin(id);
        const a = sure ? sure.split(" ") : [], b = tail ? tail.split(" ") : [];
        pane.write(a.concat(b), a.length);
        pane.open = true;
        rest.restart();
    }

    function done(id, text) {
        pane.begin(id);
        const a = text ? text.split(" ") : [];
        pane.write(a, a.length);
        if (a.length > 0) pane.open = true;
        rest.restart();
    }

    readonly property real wide: pane.room - pane.padX * 2 - pane.spare
    onWideChanged: Qt.callLater(pane.reflow)
    onPixelSizeChanged: Qt.callLater(pane.reflow)
    function reflow() {
        if (words.count === 0 || pane.wide <= 0) return;
        pane.lastRow = pane.firstRow;
        pane.flow();
    }

    function flow() {
        const wide = pane.wide;
        if (wide <= 0) return;
        const gap = metrics.advanceWidth(" ");
        let x = 0, line = pane.firstRow;
        for (let i = 0; i < words.count; i++) {
            const o = words.get(i), w = metrics.advanceWidth(o.word);
            if (x > 0 && (o.head || x + w > wide)) { x = 0; line++; }
            if (o.line !== line) words.setProperty(i, "line", line);
            if (o.px !== x) words.setProperty(i, "px", x);
            x += w + gap;
        }
        pane.tipX = Math.min(wide, x);
        pane.lastRow = Math.max(line, pane.lastRow);
        while (pane.lastRow - pane.firstRow > 5 && words.count > 0 && pane.base > 0) {
            const t = words.get(0).line;
            while (words.count > 0 && pane.base > 0 && words.get(0).line === t) { words.remove(0); pane.base--; }
            if (words.count > 0 && words.get(0).line === t) break;
            pane.firstRow = words.count > 0 ? words.get(0).line : t + 1;
        }
    }

    Timer { id: rest; interval: 5000; onTriggered: if (!pane.pinned) pane.open = false }
    ListModel { id: words }
    FontMetrics {
        id: metrics
        font.family: Fonts.display
        font.pixelSize: pane.pixelSize
        font.weight: Font.Medium
    }

    BlackGlass {
        id: glass
        property real tall: pane.lh * pane.rows + pane.padY * 2
        Behavior on tall { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }
        width: pane.room * (0.32 + 0.68 * pane.k)
        height: glass.tall
        x: (pane.width - width) / 2
        y: pane.height - height
        rad: Math.min(height / 2, pane.pixelSize * 1.32)
        opacity: Math.min(1, pane.k * 2.2)
        visible: pane.k > 0.002
    }

    Item {
        x: pane.padX
        y: pane.height - pane.padY - pane.lh
        width: pane.room - pane.padX * 2
        height: pane.lh
        opacity: Math.max(0, (pane.k - 0.84) / 0.16)

        property real lift: pane.lastRow
        Behavior on lift { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }
        id: sheet

        Repeater {
            model: words

            Item {
                id: w
                required property string word
                required property bool sure
                required property real px
                required property int line
                required property int index
                readonly property int back: pane.lastRow - w.line
                property string shown: ""
                property real fog: 1
                property real lit: w.back > 1 ? 0 : !w.sure ? 0.62 : w.back === 1 ? 0.6 : 1

                x: w.px
                y: (w.line - sheet.lift) * pane.lh
                width: ink.implicitWidth
                height: pane.lh
                readonly property real inside: Math.max(0, 1 - Math.max(0, w.line - sheet.lift) * 2.4) * Math.max(0, 1 - Math.max(0, sheet.lift - w.line - 1) * 2.4)
                opacity: w.lit * (1 - w.fog) * w.inside
                visible: opacity > 0.004

                Behavior on lit { NumberAnimation { duration: 480; easing.type: Easing.InOutSine } }
                Behavior on x { enabled: w.fog < 0.6; NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }

                Component.onCompleted: { w.shown = w.word; clearing.restart(); }
                onLineChanged: { w.fog = 1; clearing.restart(); }
                onWordChanged: {
                    if (w.shown === "" || w.fog > 0.6) { w.shown = w.word; return; }
                    const bare = s => s.toLowerCase().replace(/[.,!?…:;«»"\u00a0–—-]+/g, "");
                    if (bare(w.shown) === bare(w.word)) { w.shown = w.word; return; }
                    swap.restart();
                }

                NumberAnimation { id: clearing; target: w; property: "fog"; to: 0; duration: 560; easing.type: Easing.OutCubic }
                SequentialAnimation {
                    id: swap
                    NumberAnimation { target: w; property: "fog"; to: 1; duration: 130; easing.type: Easing.InSine }
                    ScriptAction { script: w.shown = w.word }
                    NumberAnimation { target: w; property: "fog"; to: 0; duration: 340; easing.type: Easing.OutCubic }
                }

                property real haze: Math.max(w.fog, w.sure ? 0 : 0.1)
                Behavior on haze { enabled: w.fog === 0; NumberAnimation { duration: 480; easing.type: Easing.InOutSine } }

                Text {
                    id: ink
                    anchors.verticalCenter: parent.verticalCenter
                    text: w.shown
                    color: "white"
                    font.family: Fonts.display
                    font.pixelSize: pane.pixelSize
                    font.weight: Font.Medium
                    layer.enabled: w.haze > 0.01
                    layer.effect: MultiEffect {
                        blurEnabled: true
                        blurMax: Math.round(pane.pixelSize * 0.8)
                        blur: w.haze
                    }
                }
            }
        }
    }
}
