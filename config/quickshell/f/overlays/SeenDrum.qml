import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    readonly property bool alive: win.k > 0 || Seen.open
    onAliveChanged: Seen.shown = root.alive
    Component.onCompleted: win.ready = true
    function nudge(d) { win.step(d); }
    Component.onDestruction: Seen.shown = false

    PanelWindow {
        id: win
        screen: root.only ?? Focus.screen
        visible: root.alive
        WlrLayershell.namespace: "qs-seen"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Seen.open && root.only === null ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }

        readonly property real em: Math.round(win.height * 0.0275)
        property bool ready: false
        property real k: win.ready && Seen.open ? 1 : 0
        Behavior on k { NumberAnimation { duration: 560; easing.type: Easing.InOutCubic } }
        property real full: Seen.hits.length > 0 ? 1 : 0
        Behavior on full { NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }
        property real room: 10
        readonly property int count: Seen.hits.length
        onCountChanged: if (win.count > 0) win.room = win.count === 1 ? 4 : win.count === 2 ? 6.6 : 10
        Behavior on room { enabled: win.full > 0; NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }
        property int at: 0
        property real roll: win.at
        Behavior on roll { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        property bool taken: false
        Connections { target: Seen; function onHitsChanged() { win.at = 0; } function onOpenChanged() { if (Seen.open) { win.taken = false; field.text = ""; field.forceActiveFocus(); } } }

        function step(d) { if (!win.taken) win.at = Math.max(0, Math.min(Seen.hits.length - 1, win.at + d)); }
        property bool hurry: false
        Connections {
            target: Seen
            function onWordsChanged() { win.hurry = false; }
            function onAskedChanged() { if (Seen.asked && win.hurry) { win.hurry = false; win.take(); } }
        }
        function take() {
            if (!Seen.asked) { win.hurry = true; return; }
            const o = Seen.hits[win.at];
            if (!o || win.taken) return;
            win.taken = true;
            Quickshell.execDetached(["sh", "-c", '"$1" text "$2" | python3 -c "import json,sys;print(json.loads(sys.stdin.read()).get(\'text\',\'\'),end=\'\')" | wl-copy', "sh", Seen.tool, "" + o.id]);
            leave.restart();
        }
        Timer { id: leave; interval: 520; onTriggered: Seen.open = false }

        MouseArea {
            anchors.fill: parent
            property real acc: 0
            onClicked: Seen.open = false
            onWheel: e => {
                acc += e.angleDelta.y;
                while (Math.abs(acc) >= 120) { win.step(acc > 0 ? -1 : 1); acc -= Math.sign(acc) * 120; }
            }
        }

        Item {
            id: pane
            width: Math.round(Math.min(980, win.width * 0.46))
            readonly property real low: win.em * 2.8
            readonly property real tall: low + win.em * win.room * win.full
            height: tall
            anchors.horizontalCenter: parent.horizontalCenter
            y: win.height * 0.28
            opacity: Math.min(1, win.k * 2)

            BlackGlass {
                width: pane.width * (0.4 + 0.6 * win.k)
                height: pane.height
                x: (pane.width - width) / 2
                rad: win.em * 1.4
            }
            MouseArea { anchors.fill: parent; acceptedButtons: Qt.LeftButton }

            TextInput {
                id: field
                x: win.em * 1.3; width: pane.width - win.em * 2.6
                height: pane.low
                verticalAlignment: Text.AlignVCenter
                opacity: Math.max(0, (win.k - 0.7) / 0.3)
                focus: true
                clip: true
                color: "white"
                selectionColor: Colors.accent
                font { family: Fonts.display; pixelSize: win.em * 0.95; weight: Font.Medium }
                onTextEdited: Seen.words = text
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) Seen.open = false;
                    else if (e.key === Qt.Key_Up) win.step(-1);
                    else if (e.key === Qt.Key_Down) win.step(1);
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.take();
                    else return;
                    e.accepted = true;
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: I18n.t("seen.ask")
                    color: "white"; opacity: field.text === "" ? 0.4 : 0
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                    font: field.font
                }
                Text {
                    anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                    text: I18n.t("seen.none")
                    color: "white"; opacity: Seen.asked && Seen.hits.length === 0 && Seen.words.trim().length > 1 ? 0.45 : 0
                    Behavior on opacity { NumberAnimation { duration: 260 } }
                    font { family: Fonts.display; pixelSize: win.em * 0.62 }
                }
            }

            Item {
                id: drum
                y: pane.low
                width: pane.width; height: Math.max(0, pane.height - pane.low)
                clip: true
                opacity: Math.max(0, (win.full - 0.5) * 2) * win.k
                Repeater {
                    model: Seen.hits
                    Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property real off: row.index - win.roll
                        readonly property real far: Math.min(1, Math.abs(row.off) / 2.6)
                        readonly property bool mine: row.index === win.at
                        width: drum.width - win.em * 2.6
                        height: win.em * 3
                        x: win.em * 1.3
                        y: win.em * (1.8 + 2.6 * Math.min(1, win.roll) * (win.count > 2 ? 1 : 0.4)) - height / 2 + Math.sin(Math.max(-1.45, Math.min(1.45, row.off * 0.52))) * win.em * 6.2
                        scale: 1 - 0.14 * row.far
                        transformOrigin: Item.Left
                        opacity: (win.taken && !row.mine ? 0 : 1) * Math.pow(1 - row.far, 1.1) * (1 - 0.35 * Math.min(1, Math.abs(row.off)))
                        visible: opacity > 0.01
                        Text {
                            id: line
                            width: parent.width - win.em * 3.4
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property string safe: ("" + row.modelData.snippet).replace(/&/g, "&amp;").replace(/</g, "&lt;")
                            readonly property string hit: ("" + (row.modelData.hit || "")).replace(/&/g, "&amp;").replace(/</g, "&lt;")
                            text: line.hit === "" ? line.safe : line.safe.split(line.hit).join('<font color="' + Colors.accent + '">' + line.hit + "</font>")
                            textFormat: Text.StyledText
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            color: "white"
                            font { family: Fonts.display; pixelSize: win.em * 0.74; weight: Font.Medium }
                        }
                        Column {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            spacing: 2
                            Text {
                                anchors.right: parent.right
                                text: win.taken && row.mine ? I18n.t("recall.copied") : Qt.formatTime(new Date(row.modelData.at * 1000), "HH:mm")
                                color: win.taken && row.mine ? Colors.accent : "white"; opacity: 0.8
                                font { family: Fonts.display; pixelSize: win.em * 0.66; features: { "tnum": 1 } }
                            }
                            Text {
                                anchors.right: parent.right
                                width: Math.min(implicitWidth, win.em * 3.6); elide: Text.ElideRight
                                text: row.modelData.app
                                color: "white"; opacity: 0.4
                                font { family: Fonts.display; pixelSize: win.em * 0.48 }
                            }
                        }
                        TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: if (row.mine) win.take(); else win.at = row.index }
                    }
                }
            }
        }
    }
}
