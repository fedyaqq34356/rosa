import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root

    property var screenOverride: null
    property bool running: false
    property real t: 0
    property int n: 0

    function start() {
        if (root.running)
            return;
        if (!Trash.demo && Trash.loaded && Trash.count === 0) {
            IslandBus.finished("󰩹", I18n.t("trash.already"));
            return;
        }
        root.n = Math.max(10, Math.min(36, (Trash.demo ? 24 : Trash.count) * 2));
        if (!Trash.empty())
            return;
        root.running = true;
        Sfx.swoosh();
        anim.restart();
    }

    Connections {
        target: Trash
        function onQuick() { root.start(); }
    }

    SequentialAnimation {
        id: anim
        NumberAnimation { target: root; property: "t"; from: 0; to: 0.9; duration: 1650; easing.type: Easing.Linear }
        ScriptAction {
            script: IslandBus.finished("󰩹", I18n.t("trash.done") + " · " + Trash.size(Trash.lastBytes))
        }
        NumberAnimation { target: root; property: "t"; to: 1; duration: 450; easing.type: Easing.OutSine }
        ScriptAction { script: root.running = false }
    }

    Loader {
        active: root.running

        sourceComponent: Component {
            PanelWindow {
                id: win
                WlrLayershell.namespace: "qs-trash-swirl"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
                screen: root.screenOverride || Focus.screen
                anchors { top: true; left: true; right: true }
                implicitHeight: 360
                exclusiveZone: -1
                color: "transparent"
                mask: Region {}

                Component.onCompleted: IslandBus.watch += 1
                Component.onDestruction: IslandBus.watch -= 1

                readonly property bool isleHere: IslandBus.isleW > 0
                    && (IslandBus.isleScreen === "" || (win.screen && IslandBus.isleScreen === win.screen.name))

                FrameAnimation { id: clock; running: true }

                ShaderEffect {
                    anchors.fill: parent
                    fragmentShader: Qt.resolvedUrl("../design/shaders/trashswirl.frag.qsb")
                    blending: true
                    property vector2d size: Qt.vector2d(width, height)
                    property vector2d center: win.isleHere
                        ? Qt.vector2d(IslandBus.isleX + IslandBus.isleW / 2, IslandBus.isleY + IslandBus.isleH - 2)
                        : Qt.vector2d(width / 2, 44)
                    property real halfW: win.isleHere ? IslandBus.isleW / 2 : 60
                    property real t: root.t
                    property real n: root.n
                    property real time: clock.elapsedTime
                    property color color: Colors.accent
                    property color color2: Colors.accentAlt
                }
            }
        }
    }
}
