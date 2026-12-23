import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    readonly property bool alive: Lead.phase !== "idle" || pane.k > 0 || pet.k > 0 || ray.fade > 0
    onAliveChanged: Lead.shown = root.alive
    Component.onCompleted: Lead.shown = root.alive
    Component.onDestruction: Lead.shown = false

    PanelWindow {
        id: win
        screen: root.only ?? Quickshell.screens.find(s => s.name === Lead.output) ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-lead"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Lead.phase === "ask" && Lead.typed && root.only === null ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        anchors { top: true; bottom: true; left: true; right: true }

        readonly property real em: Math.round(win.height * 0.0275)

        ShaderEffect {
            id: ray
            anchors.fill: parent
            visible: ray.fade > 0
            property vector2d size: Qt.vector2d(width, height)
            property vector2d from: Qt.vector2d(pet.x + pet.width * 0.5, pet.y + pet.height * 0.5)
            property vector4d spot: Qt.vector4d(0, 0, 1, 1)
            property real t: 0
            property real reach: 0
            property real fade: 0
            property real dim: 0.42
            property color warm: Qt.tint("#ffd9a0", Colors.alpha(Colors.accent, 0.22))
            fragmentShader: Quickshell.shellPath("design/shaders/ray.frag.qsb")
            NumberAnimation on t { running: ray.visible; from: 0; to: 600; duration: 600000; loops: Animation.Infinite }

            function aim(o) {
                const pad = win.em * 0.42;
                ray.spot = Qt.vector4d((o.x + o.w / 2) * ray.width, (o.y + o.h / 2) * ray.height, o.w * ray.width / 2 + pad * 1.3, o.h * ray.height / 2 + pad);
                gone.stop();
                shine.restart();
            }
            ParallelAnimation {
                id: shine
                NumberAnimation { target: ray; property: "fade"; to: 1; duration: 420; easing.type: Easing.OutCubic }
                NumberAnimation { target: ray; property: "reach"; from: 0; to: 1.12; duration: 1150; easing.type: Easing.InOutCubic }
            }
            NumberAnimation { id: gone; target: ray; property: "fade"; to: 0; duration: 620; easing.type: Easing.InOutCubic }
        }

        CaptionPane {
            id: pane
            pinned: Lead.phase !== "idle"
            onPinnedChanged: if (!pane.pinned) pane.open = false
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property real low: win.height - win.height * 0.075 - pane.height - 30
            readonly property bool covers: Lead.spot !== null && (Lead.spot.y + Lead.spot.h) * win.height > pane.low - win.em * 2
                && Lead.spot.x * win.width < pane.x + pane.width + win.em && (Lead.spot.x + Lead.spot.w) * win.width > pane.x - win.em
            property real lift: pane.covers ? win.height * 0.3 : 0
            Behavior on lift { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
            y: pane.low - pane.lift
            Binding { target: Lead; property: "cover"; value: [pane.x / win.width, pane.y / win.height, pane.width / win.width, pane.height / win.height] }
            room: Math.round(Math.min(860, win.width * 0.42))
            pixelSize: win.em
            spare: pet.side * (pet.isCrab ? 0.85 : 0.5)
        }

        Mascot {
            id: pet
            property bool wrote: false
            property real k: 0
            readonly property real nibX: pet.isCrab ? 0.5 - 0.625 / 2 : 0.5 - 0.50 / 2
            readonly property real nibY: pet.isCrab ? 0.5 + 0.46 / 2 : 0.5 + 0.72 / 2
            readonly property bool writing: Lead.phase === "ask" || Lead.phase === "look"
            property real tip: pet.wrote ? pane.x + pane.padX + pane.tipX + pane.pixelSize * (pet.isCrab ? 0.7 : 0.35) : win.width / 2

            side: Math.round(win.em * (pet.isCrab ? 2.9 : 2.8))
            flip: pet.isCrab
            working: true
            running: pet.k > 0
            pen: pet.writing ? 1 : 0
            voice: Lead.phase === "ask" ? Dictate.level : ray.fade * 0.55
            opacity: Math.min(1, pet.k * 1.6)
            scale: 0.72 + 0.28 * pet.k
            x: pet.tip - pet.side * pet.nibX
            y: pane.y + pane.height - pane.padY - pane.lh * 0.5 + (pet.isCrab ? -pet.side * 0.5 : pane.pixelSize * 0.34 - pet.side * pet.nibY) + (1 - pet.k) * pet.side * 0.22

            Behavior on tip { enabled: pet.k > 0.3; NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }
            Behavior on voice { NumberAnimation { duration: 160; easing.type: Easing.OutSine } }
            states: State { when: Lead.phase !== "idle"; PropertyChanges { pet.k: 1 } }
            transitions: Transition { NumberAnimation { property: "k"; duration: 520; easing.type: Easing.InOutCubic } }
        }

        property int turn: 0

        function write(text) {
            if (text !== "") pane.part(win.turn, text, "");
            else pane.part(win.turn, "", I18n.t("lead.hint"));
            pet.wrote = true;
        }

        TextInput {
            id: field
            width: 1
            height: 1
            opacity: 0
            focus: Lead.typed
            maximumLength: 90
            onTextChanged: if (Lead.phase === "ask" && Lead.typed) win.write(field.text)
            Keys.onEscapePressed: Lead.cancel()
            onAccepted: Lead.ask(field.text)
        }

        function sync() {
            if (Lead.phase === "ask") {
                gone.restart();
                pane.clear();
                win.turn++;
                field.text = "";
                pet.wrote = false;
                if (Lead.typed) { field.forceActiveFocus(); win.write(""); }
            } else if (Lead.phase === "idle") {
                shine.stop();
                gone.restart();
            }
        }
        Component.onCompleted: win.sync()

        Connections {
            target: Lead
            function onPhaseChanged() { win.sync(); }
            function onSpotChanged() { if (Lead.spot) ray.aim(Lead.spot); }
            function onSaid(text) { pane.clear(); pane.done(++win.turn, text); pet.wrote = true; }
        }
        Connections {
            target: Dictate
            enabled: Lead.phase === "ask" && !Lead.typed
            function onPart(sure, tail) { pane.part(win.turn, sure, tail); pet.wrote = true; }
            function onAsked(text) { pane.done(win.turn, text); pet.wrote = true; }
        }
    }
}
