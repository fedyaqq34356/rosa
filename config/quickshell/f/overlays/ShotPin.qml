import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/overlays/cards"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property var screenOverride: null
    property var pins: []
    property int seq: 0

    function open(path, x, y) {
        if (!path)
            return false;
        root.seq += 1;
        root.pins = root.pins.concat([{ id: root.seq, path: String(path), x: x, y: y }]);
        return true;
    }

    function close(id) {
        root.pins = root.pins.filter(p => p.id !== id);
    }

    IpcHandler {
        target: "pin"
        function open(path: string): string { return root.open(path) ? "ok" : "no"; }
        function clear(): void { root.pins = []; }
        function count(): int { return root.pins.length; }
    }

    Variants {
        model: root.pins

        delegate: Component {
            PanelWindow {
                id: win

                required property var modelData
                readonly property int pinId: win.modelData.id
                readonly property int pad: 22

                WlrLayershell.namespace: "qs-pin"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                screen: root.screenOverride || Focus.screen
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"

                anchors {
                    top: true
                    left: true
                }

                property real zoom: 1
                property real fade: 1
                property bool placed: false
                property bool leaving: false

                readonly property real sw: win.screen ? win.screen.width : 1920
                readonly property real sh: win.screen ? win.screen.height : 1080
                readonly property real natW: Math.max(1, img.implicitWidth)
                readonly property real natH: Math.max(1, img.implicitHeight)
                readonly property real fit: Math.min(1, win.sw * 0.45 / win.natW, win.sh * 0.45 / win.natH)
                readonly property real cardW: Math.round(win.natW * win.fit * win.zoom)
                readonly property real cardH: Math.round(win.natH * win.fit * win.zoom)

                implicitWidth: win.cardW + win.pad * 2
                implicitHeight: win.cardH + win.pad * 2

                property real px: 0
                property real py: 0
                margins.left: Math.round(win.px)
                margins.top: Math.round(win.py)

                function place() {
                    if (win.placed || img.status !== Image.Ready)
                        return;
                    if (win.modelData.x !== undefined) {
                        win.px = win.modelData.x - win.pad;
                        win.py = win.modelData.y - win.pad;
                        win.placed = true;
                        return;
                    }
                    const n = root.pins.findIndex(p => p.id === win.pinId);
                    const k = Math.max(0, n) % 6;
                    win.px = (win.sw - win.implicitWidth) / 2 + k * 28;
                    win.py = (win.sh - win.implicitHeight) / 2 + k * 28;
                    win.placed = true;
                }

                function leave() {
                    if (win.leaving)
                        return;
                    win.leaving = true;
                    bye.restart();
                }

                Timer {
                    id: bye
                    interval: Motion.base
                    onTriggered: root.close(win.pinId)
                }

                Item {
                    id: card
                    x: win.pad
                    y: win.pad
                    width: win.cardW
                    height: win.cardH
                    opacity: win.placed && !win.leaving ? win.fade : 0
                    scale: win.placed && !win.leaving ? 1 : 0.92
                    Behavior on opacity { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }
                    Behavior on scale { Spring {} }

                    RectangularShadow {
                        anchors.fill: parent
                        radius: 12
                        blur: 18
                        spread: 0
                        offset.y: 6
                        color: Qt.rgba(0, 0, 0, 0.45)
                    }

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: 12
                        color: Colors.bg
                        border.width: 1
                        border.color: Colors.alpha(Colors.fg, pinHover.hovered ? 0.28 : 0.12)
                        Behavior on border.color { ColorAnimation { duration: Motion.fast } }

                        Image {
                            id: img
                            anchors.fill: parent
                            source: "file://" + win.modelData.path
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                            mipmap: true
                            smooth: true
                            onStatusChanged: {
                                if (img.status === Image.Ready)
                                    win.place();
                                else if (img.status === Image.Error)
                                    root.close(win.pinId);
                            }
                        }
                    }

                    HoverHandler { id: pinHover }

                    MouseArea {
                        id: drag
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                        property real ox: 0
                        property real oy: 0
                        onPressed: mouse => {
                            if (mouse.button === Qt.MiddleButton) {
                                win.leave();
                                return;
                            }
                            drag.ox = mouse.x;
                            drag.oy = mouse.y;
                        }
                        onPositionChanged: mouse => {
                            if (!drag.pressed)
                                return;
                            win.px = Math.max(-win.cardW / 2, Math.min(win.sw - win.cardW / 2, win.px + mouse.x - drag.ox));
                            win.py = Math.max(-win.pad, Math.min(win.sh - win.cardH / 2, win.py + mouse.y - drag.oy));
                        }
                        onDoubleClicked: win.leave()
                        onWheel: wheel => {
                            const step = wheel.angleDelta.y > 0 ? 1 : -1;
                            if (wheel.modifiers & Qt.ControlModifier) {
                                win.fade = Math.max(0.25, Math.min(1, win.fade + step * 0.1));
                                return;
                            }
                            const old = win.zoom;
                            const z = Math.max(0.2, Math.min(4, old * (step > 0 ? 1.1 : 1 / 1.1)));
                            const r = z / old;
                            win.px += wheel.x - wheel.x * r;
                            win.py += wheel.y - wheel.y * r;
                            win.zoom = z;
                        }
                    }

                    IslandKey {
                        anchors.top: parent.top
                        anchors.right: parent.right
                        anchors.margins: 4
                        glyph: "󰅖"
                        size: 14
                        opacity: pinHover.hovered ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                        onActivated: win.leave()
                    }

                    Text {
                        anchors.bottom: parent.bottom
                        anchors.left: parent.left
                        anchors.margins: 8
                        text: Math.round(win.fit * win.zoom * 100) + "%" + (win.fade < 1 ? " · " + Math.round(win.fade * 100) + "%" : "")
                        color: Colors.fg
                        style: Text.Outline
                        styleColor: Colors.alpha(Colors.bg, 0.6)
                        font.family: Fonts.mono
                        font.pixelSize: 11
                        opacity: pinHover.hovered ? 0.8 : 0
                        Behavior on opacity { NumberAnimation { duration: Motion.fast } }
                    }
                }
            }
        }
    }
}
