import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/liquid"
import "root:/services"

Scope {
    id: root

    property var screenOverride: null
    readonly property bool want: Pocket.shown || Pocket.dragIn || settle.running

    onWantChanged: {
        if (root.want)
            closeDelay.stop();
        else
            closeDelay.restart();
    }

    Timer { id: closeDelay; interval: 1300 }
    Timer { id: settle; interval: 1100 }
    Timer { id: demoEnd; interval: 3200; onTriggered: Pocket.dragIn = false }
    Timer {
        id: leave
        interval: 650
        onTriggered: Pocket.dragIn = false
    }

    Connections {
        target: Pocket
        function onShownChanged() {
            Sfx.panel(Pocket.shown);
        }
        function onDragInChanged() {
            if (Pocket.dragIn)
                leave.stop();
        }
    }

    function reset() {
        leave.stop();
        Pocket.shown = false;
        Pocket.dragIn = false;
        Pocket.dragOut = false;
    }

    signal poured()

    function handed(urls) {
        leave.stop();
        if (Phone.give(urls)) {
            root.poured();
            Sfx.isleOk();
            settle.restart();
        } else {
            IslandBus.failed("\u{f011c}", I18n.t("phone.lost"));
        }
        Pocket.dragIn = false;
    }

    function dropped(urls) {
        leave.stop();
        if (Pocket.add(urls)) {
            Sfx.isleOk();
            settle.restart();
        }
        Pocket.dragIn = false;
    }

    IpcHandler {
        target: "pocket"
        function toggle(): void { Pocket.toggle(); }
        function open(): void { Pocket.shown = true; }
        function close(): void { root.reset(); }
        function clear(): void { Pocket.clear(); }
        function add(path: string): void { root.dropped(["file://" + path]); }
        function demo(): void { Pocket.dragIn = true; demoEnd.restart(); }
    }

    Loader {
        active: root.want || closeDelay.running || Pocket.dragOut

        sourceComponent: Component {
            PanelWindow {
                id: win
                WlrLayershell.namespace: "qs-pocket"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: Pocket.shown && !Pocket.dragOut
                                             ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                screen: root.screenOverride || Focus.screen

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                exclusiveZone: -1
                color: "transparent"
                mask: Region {
                    item: Pocket.dragOut ? nothing
                        : Pocket.shown ? everything
                        : catchZone
                }

                Item { id: nothing; width: 0; height: 0 }
                Item { id: everything; anchors.fill: parent }
                Item {
                    id: catchZone
                    x: drip.cx - drip.cardW / 2 - 60
                    y: 0
                    width: drip.cardW + (Phone.near && Pocket.dragIn ? 220 : 120)
                    height: drip.by + drip.cardH + 60
                }

                readonly property bool holdingDrag: Pocket.dragIn
                property real px: drip.cardW / 2
                property real py: drip.cardH / 2
                property bool over: false

                MouseArea {
                    anchors.fill: parent
                    enabled: Pocket.shown || Pocket.dragIn
                    onClicked: root.reset()
                }

                DropArea {
                    anchors.fill: parent
                    onEntered: drag => {
                        if (!drag.hasUrls || Pocket.dragOut) {
                            drag.accepted = false;
                            return;
                        }
                        drag.accept(Qt.CopyAction);
                        Pocket.dragIn = true;
                        win.track(drag.x, drag.y);
                    }
                    onPositionChanged: drag => win.track(drag.x, drag.y)
                    onExited: {
                        win.over = false;
                        hand.seen = false;
                        if (!Pocket.dragOut)
                            leave.restart();
                    }
                    onDropped: drop => {
                        if (!drop.hasUrls || Pocket.dragOut)
                            return;
                        drop.accept(Qt.CopyAction);
                        win.over = false;
                        const q = hand.mapFromItem(win.contentItem, drop.x, drop.y);
                        const mine = hand.hit(q.x, q.y);
                        hand.seen = false;
                        if (mine) {
                            root.handed(drop.urls);
                            return;
                        }
                        stage.gulp(win.px, win.py);
                        root.dropped(drop.urls);
                    }
                }

                function track(x, y) {
                    const p = drip.face.mapFromItem(win.contentItem, x, y);
                    const q = hand.mapFromItem(win.contentItem, x, y);
                    hand.mx = q.x;
                    hand.my = q.y;
                    hand.seen = true;
                    win.px = p.x;
                    win.py = p.y;
                    win.over = p.x > -40 && p.x < drip.cardW + 40 && p.y > -80 && p.y < drip.shownH + 40;
                    leave.stop();
                }

                IsleScrim {
                    anchors.fill: parent
                    opacity: Pocket.shown ? 0.18 : 0
                    Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
                }

                PhoneHand {
                    id: hand
                    x: Math.round(drip.cx + drip.cardW / 2 + 16)
                    y: Math.round(drip.by + 8)
                    open: Pocket.dragIn && Phone.near && drip.g > 0.7
                    Connections {
                        target: root
                        function onPoured() { hand.swallow(); }
                    }
                }

                IsleDrip {
                    id: drip
                    anchors.fill: parent
                    open: root.want && !Pocket.dragOut
                    cardW: 620
                    cardH: 214
                    radius: 34
                    glow: stage.tone

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.AllButtons
                        onPressed: {
                            if (Pocket.dragIn && !Pocket.shown)
                                root.reset();
                        }
                    }

                    Item {
                        focus: true
                        Component.onCompleted: forceActiveFocus()
                        Keys.onEscapePressed: root.reset()
                    }

                    PocketStage {
                        id: stage
                        anchors.fill: parent
                        catching: Pocket.dragIn
                        over: win.over
                        px: win.px
                        py: win.py
                        living: drip.living
                    }
                }
            }
        }
    }
}
