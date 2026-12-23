import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    readonly property bool alive: spark.t < 1 || fold.running || pane.k > 0 || pane.open || pet.k > 0
    onAliveChanged: Dictate.shown = root.alive
    Component.onDestruction: Dictate.shown = false

    PanelWindow {
        id: win
        screen: root.only ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-dictation"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        anchors.bottom: true
        readonly property real tall: win.screen ? win.screen.height : 1080
        readonly property real em: Math.round(win.tall * 0.0275)
        margins.bottom: Math.round(win.tall * 0.075)
        implicitWidth: pane.room + pet.side * 2.4
        implicitHeight: pane.height + pet.side * 1.3

        CaptionPane {
            id: pane
            pinned: Dictate.mode !== "ask" && (Dictate.busy && !win.packed || Dictate.preparing || Dictate.note !== "")
            onPinnedChanged: if (!pane.pinned) pane.open = false
            anchors.horizontalCenter: parent.horizontalCenter
            y: win.height - pane.height - 30
            room: Math.round(Math.min(860, (win.screen ? win.screen.width : 1920) * 0.42))
            pixelSize: win.em
            spare: pet.side * (pet.isCrab ? 0.85 : 0.5)
        }

        Mascot {
            id: pet
            readonly property bool here: Dictate.phase === "listen" || Dictate.phase === "think"
            readonly property real nibX: pet.isCrab ? 0.5 - 0.625 / 2 : 0.5 - 0.50 / 2
            readonly property real nibY: pet.isCrab ? 0.5 + 0.46 / 2 : 0.5 + 0.72 / 2
            property bool wrote: false
            property real k: 0
            property real tip: pet.wrote ? pane.x + pane.padX + pane.tipX + pane.pixelSize * (pet.isCrab ? 0.7 : 0.35) : win.width / 2

            side: Math.round(win.em * (pet.isCrab ? 2.9 : 2.8))
            flip: pet.isCrab
            working: true
            running: pet.k > 0
            pen: pet.here ? 1 : 0
            voice: Dictate.level
            greeting: Dictate.phase === "sent"
            opacity: Math.min(1, pet.k * 1.6)
            scale: 0.72 + 0.28 * pet.k
            x: pet.tip - pet.side * pet.nibX
            y: pane.y + pane.height - pane.padY - pane.lh * 0.5 + (pet.isCrab ? -pet.side * 0.5 : pane.pixelSize * 0.34 - pet.side * pet.nibY) + (1 - pet.k) * pet.side * 0.22

            Behavior on tip { enabled: pet.k > 0.3; NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }
            Behavior on voice { NumberAnimation { duration: 110; easing.type: Easing.OutSine } }
            states: State { when: Dictate.busy; PropertyChanges { pet.k: 1 } }
            transitions: Transition { NumberAnimation { property: "k"; duration: 520; easing.type: Easing.InOutCubic } }
        }

        property int turn: 0
        property bool packed: false
        property string stamp: ""
        Timer {
            id: fold
            interval: 1100
            onTriggered: { win.packed = true; pane.open = false; spark.go(); }
        }
        function fresh() {
            pane.clear();
            pane.open = false;
            pet.wrote = false;
            win.packed = false;
            win.turn++;
        }
        function announce() {
            if (Dictate.note === "")
                return;
            pane.clear();
            pane.done(-7, Dictate.note);
        }

        Component.onCompleted: win.announce()

        Connections {
            target: Dictate
            function onPhaseChanged() { if (Dictate.phase === "listen") win.fresh(); }
            function onPart(sure, tail) { pane.part(win.turn, sure, tail); pet.wrote = true; }
            function onDone(text) { pane.done(win.turn, text); pet.wrote = true; }
            function onReminded(item) {
                if (!item) return;
                const d = new Date(item.at), n = new Date();
                const days = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(n.getFullYear(), n.getMonth(), n.getDate())) / 86400000);
                const day = days === 0 ? I18n.t("dict.today") : days === 1 ? I18n.t("dict.tomorrow") : Qt.formatDate(d, "d.MM");
                win.stamp = day + ", " + Qt.formatTime(d, "HH:mm");
                pane.clear();
                pane.done(++win.turn, win.stamp + "  " + item.title);
                pet.wrote = true;
                fold.restart();
            }
            function onNoteChanged() { win.announce(); }
        }
    }

    PanelWindow {
        id: sky
        screen: win.screen
        visible: spark.t < 1
        WlrLayershell.namespace: "qs-dictation-spark"
        WlrLayershell.layer: WlrLayer.Overlay
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        anchors { top: true; bottom: true; left: true; right: true }

        Item {
            id: spark
            property real t: 1
            readonly property bool isle: IslandBus.isleW > 0 && sky.screen && IslandBus.isleScreen === sky.screen.name
            readonly property real x0: sky.width / 2
            readonly property real y0: sky.height - win.tall * 0.075 - 40 - pane.lh * 0.5
            readonly property real x1: spark.isle ? IslandBus.isleX + IslandBus.isleW / 2 : sky.width / 2
            readonly property real y1: spark.isle ? IslandBus.isleY + IslandBus.isleH / 2 : 22
            readonly property real bow: win.tall * 0.16

            function at(u) {
                const v = 1 - u;
                return Qt.point(v * v * spark.x0 + 2 * v * u * ((spark.x0 + spark.x1) / 2 + spark.bow) + u * u * spark.x1,
                                v * v * spark.y0 + 2 * v * u * (spark.y0 * 0.42 + spark.y1 * 0.58) + u * u * spark.y1);
            }
            function go() { spark.t = 0; fly.restart(); }

            SequentialAnimation {
                id: fly
                PauseAnimation { duration: 300 }
                NumberAnimation { target: spark; property: "t"; from: 0.001; to: 0.999; duration: 1150; easing.type: Easing.InOutCubic }
                ScriptAction {
                    script: {
                        if (spark.isle) IslandBus.ripple(spark.x1, spark.y1, 1);
                        IslandBus.finished("\u{f0020}", win.stamp);
                        spark.t = 1;
                    }
                }
            }

            Repeater {
                model: 14
                Rectangle {
                    required property int index
                    readonly property real u: Math.max(0, spark.t - index * 0.011 * Math.sin(Math.PI * spark.t))
                    readonly property point p: spark.at(u)
                    readonly property real size: win.em * (0.62 - index * 0.036) * Math.min(1, spark.t * 14)
                    width: size
                    height: size
                    radius: size / 2
                    x: p.x - size / 2
                    y: p.y - size / 2
                    color: index === 0 ? "#fff3df" : Colors.accent
                    opacity: index === 0 ? 1 : 0.5 * (1 - index / 14)
                }
            }
        }
    }
}
