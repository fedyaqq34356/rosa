import QtQuick

Item {
    id: dg

    property int cols: 1
    property int rows: 1
    property bool active: true
    property bool smooth: false

    property var cells: []
    property var last: new Int32Array(0)
    readonly property bool ready: dg.cells.length === dg.cols * dg.rows && dg.cols * dg.rows > 0

    readonly property alias tex: gridTex

    width: dg.cols
    height: dg.rows

    function push(buf) {
        const n = dg.cols * dg.rows;
        if (dg.cells.length !== n)
            return;
        if (dg.last.length !== n)
            dg.last = new Int32Array(n).fill(-1);
        const L = dg.last, C = dg.cells;
        for (let i = 0, o = 0; i < n; i++, o += 3) {
            const key = (buf[o] << 16) | (buf[o + 1] << 8) | buf[o + 2];
            if (L[i] === key)
                continue;
            L[i] = key;
            C[i].color = Qt.rgba(buf[o] / 255, buf[o + 1] / 255, buf[o + 2] / 255, 1);
        }
    }

    Item {
        id: holder
        width: dg.cols
        height: dg.rows

        Loader {
            active: dg.active
            onActiveChanged: if (!active) { dg.cells = []; dg.last = new Int32Array(0); }
            sourceComponent: Item {
                Component.onCompleted: {
                    const n = dg.cols * dg.rows;
                    const list = new Array(n);
                    for (let i = 0; i < n; i++)
                        list[i] = rep.itemAt(i);
                    dg.last = new Int32Array(n).fill(-1);
                    dg.cells = list;
                }

                Repeater {
                    id: rep
                    model: dg.cols * dg.rows

                    Rectangle {
                        x: index % dg.cols
                        y: (index - index % dg.cols) / dg.cols
                        width: 1
                        height: 1
                        color: "black"
                        antialiasing: false
                    }
                }
            }
        }
    }

    ShaderEffectSource {
        id: gridTex
        sourceItem: holder
        hideSource: true
        smooth: dg.smooth
        live: true
        visible: false
        width: 1
        height: 1
        textureSize: Qt.size(dg.cols, dg.rows)
    }
}
