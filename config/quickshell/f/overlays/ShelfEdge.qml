import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null

    PanelWindow {
        id: win
        screen: root.only ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-shelf"
        WlrLayershell.layer: WlrLayer.Top
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        mask: Region { item: touch }

        readonly property real slot: Math.min(146, (height - 48) / Math.max(1, Shelf.books.length))
        property var open: null
        Item {
            id: touch
            readonly property int n: Shelf.books.length
            width: win.open ? 420 : n ? 24 : 0
            height: Math.max(win.open ? 330 : 0, n * win.slot)
            x: win.width - width
            y: (win.height - height) / 2
        }

        Repeater {
            model: ScriptModel { values: Shelf.books }
            delegate: Item {
                id: book
                required property var modelData
                required property int index
                readonly property var b: book.modelData
                readonly property var handle: Wins.handleOf(b.address)
                property bool leaving: false
                property real fold: b.fresh ? 0 : 1
                property real peek: 0
                property real gone: 0
                readonly property bool on: win.open === book.b
                onOnChanged: { if (on) Wins.wake(b.address); else rest.restart(); }
                Timer { id: rest; interval: 600; onTriggered: if (!book.on && !book.leaving) Wins.doze(book.b.address) }
                Connections { target: book.handle; function onClosed() { if (win.open === book.b) win.open = null; Shelf.drop(book.b); } }

                Behavior on peek { enabled: !book.leaving; NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                Binding { target: book; property: "peek"; value: book.on && !book.leaving ? 1 : 0; when: !book.leaving; restoreMode: Binding.RestoreNone }

                NumberAnimation { id: away; target: book; property: "fold"; to: 1; duration: 760; easing.type: Easing.InOutCubic }
                SequentialAnimation {
                    id: home
                    NumberAnimation { target: book; property: "fold"; to: 0; duration: 620; easing.type: Easing.InOutCubic }
                    ScriptAction { script: Wins.solid(book.b.address) }
                    PauseAnimation { duration: 120 }
                    NumberAnimation { target: book; property: "gone"; to: 1; duration: 240; easing.type: Easing.OutCubic }
                    ScriptAction { script: Shelf.drop(book.b) }
                }

                readonly property real s: { const v = Math.max(0, Math.min(1, (fold - 0.25) / 0.75)); return v * v * (3 - 2 * v); }
                property rect flat: Qt.rect(b.x, b.y, b.w, b.h)
                readonly property real ratio: shot.sourceSize.height > 0 ? shot.sourceSize.width / shot.sourceSize.height : b.w / Math.max(1, b.h)
                property real shape: ratio
                Behavior on shape { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                readonly property real coverW: Math.min(340, 230 * shape)
                readonly property real coverH: coverW / Math.max(0.1, shape)
                readonly property real cw: Motion.mix(flat.width, coverW, fold)
                readonly property real ch: Motion.mix(flat.height, Motion.mix(win.slot - 18, coverH, peek), fold)
                readonly property real thick: 18 * s
                readonly property real turn: 90 * s * (1 - 0.8 * peek)
                property real restY: win.height / 2 + (book.index - (Shelf.books.length - 1) / 2) * win.slot
                Behavior on restY { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                readonly property real midY: Motion.mix(flat.y - win.screen.y + flat.height / 2, Motion.mix(restY, Math.max(190, Math.min(win.height - 190, restY)), peek), fold)
                readonly property real hinge: Motion.mix(flat.x - win.screen.x, Motion.mix(win.width - 2, win.width - coverW - 26, peek), fold)
                opacity: 1 - gone
                z: on ? 2 : 1

                Item {
                    id: cover
                    x: book.hinge; y: book.midY - height / 2
                    width: book.cw; height: book.ch
                    visible: book.turn < 89.5
                    transform: Rotation { origin.x: 0; origin.y: cover.height / 2; axis { x: 0; y: 1; z: 0 } angle: book.turn }
                    ClippingRectangle {
                        anchors.fill: parent
                        radius: 14
                        color: "#050506"
                        ScreencopyView {
                            id: shot
                            anchors.centerIn: parent
                            width: Math.max(parent.width, parent.height * book.ratio)
                            height: width / Math.max(0.1, book.ratio)
                            captureSource: book.handle
                            live: book.on || book.leaving
                            onHasContentChanged: if (hasContent && book.b.fresh) { Shelf.stow(book.b); away.start(); }
                        }
                        Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.7 * Math.sin(book.turn * Math.PI / 180) }
                    }
                }
                Item {
                    id: spine
                    width: book.thick; height: book.ch
                    x: book.hinge - width; y: cover.y
                    visible: book.s > 0.02
                    transform: Rotation { origin.x: spine.width; origin.y: spine.height / 2; axis { x: 0; y: 1; z: 0 } angle: -(90 - book.turn) * 0.8 }
                    BlackGlass {
                        anchors.fill: parent
                        rad: 7
                        lampK: 0.25 + 0.5 * book.peek
                        lamp: Qt.vector4d(width / 2, height - 14, 0, 1)
                    }
                    IconImage {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - 22
                        implicitSize: 13
                        opacity: book.s
                        source: Quickshell.iconPath(DesktopEntries.heuristicLookup(book.b.cls)?.icon ?? book.b.cls, true)
                    }
                    Text {
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -10
                        width: parent.height - 44
                        rotation: -90
                        text: book.b.title
                        elide: Text.ElideRight
                        horizontalAlignment: Text.AlignRight
                        color: Qt.rgba(1, 1, 1, 0.82)
                        opacity: book.s
                        font.family: Fonts.display
                        font.pixelSize: 11
                        font.weight: Font.Medium
                    }
                }
                Connections { target: root; function onTaken(b) { if (b === book.b) book.open(); } }
                function open() {
                    if (book.leaving) return;
                    Wins.wake(book.b.address);
                    book.leaving = true;
                    if (win.open === book.b) win.open = null;
                    Shelf.back(book.b, place => { if (place) book.flat = place; home.start(); });
                    Sfx.tap();
                }
            }
        }

        MouseArea {
            x: touch.x; y: touch.y; width: touch.width; height: touch.height
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            function find(y) {
                const i = Math.floor((touch.y + y - (win.height - Shelf.books.length * win.slot) / 2) / win.slot);
                return Shelf.books[i] ?? null;
            }
            onPositionChanged: e => { if (e.x > width - 24 || !win.open) { const b = find(e.y); if (b && b !== win.open) win.open = b; } }
            onExited: shut.restart()
            onEntered: shut.stop()
            onClicked: if (win.open) root.take(win.open)
        }
        Timer { id: shut; interval: 180; onTriggered: win.open = null }
    }
    function peek(i) { win.open = Shelf.books[i] ?? null; }
    signal taken(var b)
    function take(b) { root.taken(b); }
}
