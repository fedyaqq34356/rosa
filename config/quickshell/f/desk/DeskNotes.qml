import Quickshell
import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: face

    property string variant: "list"

    readonly property int limit: 6
    readonly property real lineW: 320

    implicitWidth: face.lineW
    implicitHeight: head.height + 10 + list.contentHeight

    opacity: rows.count > 0 || rain.live > 0 ? 1 : 0
    visible: opacity > 0.01
    Behavior on opacity { NumberAnimation { duration: Motion.slow } }

    ListModel { id: rows }

    Connections {
        target: Notes
        function onItemsChanged() { face.sync(); }
    }
    Component.onCompleted: face.sync()

    function sync() {
        const want = Notes.open.slice(-face.limit).reverse();
        const ids = want.map(n => n.id);

        for (let i = rows.count - 1; i >= 0; i--) {
            const r = rows.get(i);
            if (r.leaving || ids.indexOf(r.nid) >= 0)
                continue;
            if (Notes.open.some(n => n.id === r.nid))
                rows.remove(i);
            else
                rows.setProperty(i, "leaving", true);
        }

        const have = [];
        for (let i = 0; i < rows.count; i++)
            have.push(rows.get(i).nid);

        let at = 0;
        for (const n of want) {
            while (at < rows.count && rows.get(at).leaving && rows.get(at).nid !== n.id)
                at++;
            const i = have.indexOf(n.id);
            if (i >= 0 && rows.get(i).text !== n.text)
                rows.setProperty(i, "text", n.text);
            if (i < 0) {
                rows.insert(at, { nid: n.id, text: n.text, leaving: false });
                have.splice(at, 0, n.id);
            }
            at++;
        }
    }

    function drop(nid) {
        for (let i = 0; i < rows.count; i++) {
            if (rows.get(i).nid === nid) {
                rows.remove(i);
                face.sync();
                return;
            }
        }
    }

    Row {
        id: head
        spacing: 8

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "󰎚"
            color: Colors.accent
            font.family: Fonts.glyph
            font.pixelSize: 15
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: I18n.t("desk.notes")
            color: Qt.rgba(1, 1, 1, 0.62)
            font.family: Fonts.display
            font.pixelSize: 13
            font.weight: Font.DemiBold
            font.letterSpacing: 0.4
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Notes.count > 0 ? String(Notes.count) : ""
            color: Qt.rgba(1, 1, 1, 0.38)
            font.family: Fonts.display
            font.pixelSize: 13
            font.features: { "tnum": 1 }
        }
    }

    ListView {
        id: list

        y: head.height + 10
        width: face.lineW
        height: contentHeight
        interactive: false
        model: rows
        spacing: 2

        delegate: Item {
            id: row

            required property int index
            required property int nid
            required property string text
            required property bool leaving

            property real melt: 0
            property real collapse: 0

            width: list.width
            height: (line.implicitHeight + 8) * (1 - row.collapse)
            clip: row.collapse > 0

            onLeavingChanged: if (row.leaving) out.start()

            function spill() {
                const v = ink.item;
                if (rain.live === 0)
                    rain.floor = list.y + list.contentHeight + 26;
                for (let i = 0; i < v.cells; i++) {
                    const p = v.pearl(i);
                    const q = line.mapToItem(rain, p.x - v.pad, p.y - v.pad);
                    rain.let_(q.x, q.y, p.z, ((i * 3) % 4) * 0.05);
                }
                line.visible = false;
                ink.visible = false;
            }

            SequentialAnimation {
                id: out
                NumberAnimation { target: row; property: "melt"; from: 0.001; to: 1; duration: 820 }
                ScriptAction { script: row.spill() }
                NumberAnimation { target: row; property: "collapse"; to: 1; duration: 460; easing.type: Easing.InOutCubic }
                ScriptAction { script: face.drop(row.nid) }
            }

            Rectangle {
                id: dot
                x: 3
                y: 4 + line.font.pixelSize * 0.62 - height / 2
                width: 6
                height: 6
                radius: 3
                color: Colors.accent
                opacity: 0.85 * (1 - row.melt)
            }

            Text {
                x: line.x + 1
                y: line.y + 1
                width: line.width
                text: line.text
                textFormat: Text.PlainText
                wrapMode: line.wrapMode
                maximumLineCount: line.maximumLineCount
                elide: line.elide
                color: Qt.rgba(0, 0, 0, 0.35 * Math.max(0, 1 - row.melt * 4))
                font: line.font
            }

            Text {
                id: line
                x: 20
                y: 4
                width: parent.width - 20
                text: row.text
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                color: Qt.rgba(1, 1, 1, 0.94)
                font.family: Fonts.display
                font.pixelSize: 16
                font.weight: Font.Medium
            }

            Loader {
                id: ink
                active: row.leaving
                x: line.x
                y: line.y
                sourceComponent: InkVeil {
                    width: line.width
                    height: line.height
                    edit: line
                    inkW: Math.max(12, line.contentWidth)
                    inkH: line.contentHeight
                    lineH: line.contentHeight / Math.max(1, line.lineCount)
                    melt: row.melt
                }
            }
        }

        add: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 560; easing.type: Easing.OutCubic }
                NumberAnimation { property: "x"; from: 16; to: 0; duration: 640; easing.type: Easing.OutCubic }
            }
        }

        remove: Transition {
            NumberAnimation { property: "opacity"; to: 0; duration: 420; easing.type: Easing.InOutCubic }
        }

        displaced: Transition {
            NumberAnimation { property: "y"; duration: 460; easing.type: Easing.OutCubic }
        }
    }

    InkDrops {
        id: rain
        width: face.width
        height: rain.floor + 12
        floor: 60
    }
}
