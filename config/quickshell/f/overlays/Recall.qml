import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    readonly property bool alive: win.k > 0 || Hear.recall
    onAliveChanged: Hear.recallShown = root.alive
    Component.onDestruction: Hear.recallShown = false

    PanelWindow {
        id: win
        screen: root.only ?? Focus.screen
        visible: root.alive
        WlrLayershell.namespace: "qs-recall"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Hear.recall && root.only === null ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }

        readonly property real tall: win.screen ? win.screen.height : 1080
        readonly property real em: Math.round(win.tall * 0.0275)
        property real k: Hear.recall ? 1 : 0
        Behavior on k { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }

        property int at: Math.max(0, Hear.log.length - 1)
        property real roll: win.at
        Behavior on roll { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        property bool taken: false
        property double now: Date.now()

        function step(d) { if (!win.taken) win.at = Math.max(0, Math.min(Hear.log.length - 1, win.at + d)); }
        function take() {
            const o = Hear.log[win.at];
            if (!o || win.taken) return;
            win.taken = true;
            Quickshell.execDetached(["wl-copy", "--", o.text]);
            leave.restart();
        }
        Timer { id: leave; interval: 420; onTriggered: Hear.recall = false }

        MouseArea {
            anchors.fill: parent
            property real acc: 0
            onClicked: Hear.recall = false
            onWheel: (e) => {
                acc += e.angleDelta.y;
                while (Math.abs(acc) >= 120) { win.step(acc > 0 ? -1 : 1); acc -= Math.sign(acc) * 120; }
            }
        }

        Item {
            focus: true
            Keys.onPressed: (e) => {
                if (e.key === Qt.Key_Escape) Hear.recall = false;
                else if (e.key === Qt.Key_Up) win.step(-1);
                else if (e.key === Qt.Key_Down) win.step(1);
                else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) win.take();
                else return;
                e.accepted = true;
            }
        }

        Item {
            id: drum
            width: Math.round(Math.min(980, (win.screen ? win.screen.width : 1920) * 0.46))
            height: Math.round(win.em * 13)
            anchors.horizontalCenter: parent.horizontalCenter
            y: win.height - win.tall * 0.075 - drum.height - 30

            BlackGlass {
                width: drum.width * (0.32 + 0.68 * win.k)
                height: win.em * 2.7 + (drum.height - win.em * 2.7) * win.k
                x: (drum.width - width) / 2
                y: drum.height - height
                rad: win.em * 1.32
                opacity: Math.min(1, win.k * 2.2)
            }

            Text {
                anchors.centerIn: parent
                visible: Hear.log.length === 0
                opacity: Math.max(0, (win.k - 0.8) / 0.2)
                text: I18n.t("recall.empty")
                color: "white"
                font { family: Fonts.display; pixelSize: win.em * 0.85; weight: Font.Medium }
            }

            Item {
                anchors.fill: parent
                clip: true
                opacity: Math.max(0, (win.k - 0.8) / 0.2)

                Repeater {
                    id: rows
                    model: Hear.log
                    Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property real off: row.index - win.roll
                        readonly property real far: Math.min(1, Math.abs(row.off) / 4.2)
                        readonly property bool mine: row.index === win.at
                        width: drum.width - win.em * 2.2
                        height: words.implicitHeight
                        x: win.em * 1.1
                        y: drum.height * 0.76 - height / 2 + Math.sin(Math.max(-1.45, Math.min(1.45, row.off * 0.34))) * drum.height * 0.72
                        scale: 1 - 0.16 * row.far
                        transformOrigin: Item.Left
                        opacity: (win.taken && !row.mine ? 0 : 1) * Math.pow(1 - row.far, 1.1) * (1 - 0.3 * Math.min(1, Math.abs(row.off)))
                        visible: opacity > 0.01
                        Behavior on opacity { enabled: win.taken; NumberAnimation { duration: 260; easing.type: Easing.InOutSine } }

                        Text {
                            id: words
                            width: parent.width - win.em * 4
                            text: row.modelData.text
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            color: "white"
                            font { family: Fonts.display; pixelSize: win.em * 0.86; weight: Font.Medium }
                        }
                        Text {
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            readonly property int ago: Math.max(0, Math.round((win.now - row.modelData.at) / 1000))
                            text: win.taken && row.mine ? I18n.t("recall.copied") : "−" + Math.floor(ago / 60) + ":" + String(ago % 60).padStart(2, "0")
                            color: win.taken && row.mine ? Colors.accent : "white"
                            opacity: row.mine ? 0.75 : 0.4
                            font { family: Fonts.display; pixelSize: win.em * 0.6; features: { "tnum": 1 } }
                        }
                        TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: if (row.mine) win.take(); else win.at = row.index }
                    }
                }
            }
        }
    }
}
