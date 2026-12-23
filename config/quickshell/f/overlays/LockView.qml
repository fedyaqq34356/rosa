import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: view

    required property var host
    property var screen: null
    property bool preview: false

    function simType(n) { surface.simType(n); }
    function simFail() { surface.simFail(); }
    function simOk() { surface.simOk(); }
    function simWake(on) { surface.simWake(on); }

    Item {
        id: surface
        anchors.fill: parent
        readonly property var screen: view.screen

        property string entry: ""
        property string notice: ""
        property bool failed: false
        property int attempts: 0
        property int missed: 0

        readonly property var battery: UPower.displayDevice
        readonly property bool hasBattery:
            surface.battery !== null && surface.battery.isLaptopBattery
        readonly property int batteryPct:
            surface.hasBattery ? Math.round(surface.battery.percentage * 100) : 0
        readonly property bool charging: surface.hasBattery
            && surface.battery.state === UPowerDeviceState.Charging

        function missedWord(n) {
            return I18n.plural("plural.notification", n);
        }

        PamContext {
            id: pam
            config: "hyprlock"

            onPamMessage: {
                if (pam.responseRequired)
                    pam.respond(surface.entry);
            }

            onCompleted: function (result) {
                if (result === PamResult.Success) {
                    surface.notice = "";
                    okRun.restart();
                    unlockGuard.restart();
                    return;
                }

                surface.attempts++;
                surface.failed = true;
                surface.notice = result === PamResult.MaxTries
                    ? I18n.t("lock.tooMany")
                    : I18n.t("lock.wrong");
                intruder.running = true;
                failRun.restart();
            }

            onError: function (err) {
                surface.failed = true;
                surface.notice = I18n.t("lock.pamError") + err;
                failRun.restart();
            }
        }

        Timer {
            id: unlockGuard
            interval: 1500
            onTriggered: {
                if (view.host.locked && !view.preview) {
                    view.host.unlocked();
                    view.host.locked = false;
                }
            }
        }

        function simType(n) { sink.text = "•".repeat(Math.max(0, n)); }
        function simFail() {
            surface.attempts++;
            surface.failed = true;
            surface.notice = I18n.t("lock.wrong");
            failRun.restart();
        }
        function simOk() { surface.failed = false; surface.notice = ""; okRun.restart(); }
        function simWake(on) { if (on) surface.poke(); else surface.awake = false; }

        function submit() {
            if (view.preview)
                return;
            if (surface.entry === "" || pam.active)
                return;
            surface.notice = I18n.t("state.checking");
            surface.failed = false;
            pam.start();
        }

        FileView {
            id: missedFile
            path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/missed-notifications"
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
            onLoaded: {
                const n = parseInt(text().trim(), 10);
                surface.missed = isNaN(n) ? 0 : n;
            }
            onLoadFailed: surface.missed = 0
        }

        Process {
            id: intruder
            command: [Quickshell.env("HOME")
                      + "/.config/hypr/scripts/lock/lock-intruder.sh"]
        }

        property bool awake: false
        function poke() {
            surface.awake = true;
            doze.restart();
        }
        Timer {
            id: doze
            interval: 30000
            onTriggered: {
                if (surface.entry === "" && !pam.active)
                    surface.awake = false;
                else
                    doze.restart();
            }
        }

        property real gather: 0
        property real dawn: 0
        property real dim: surface.failed ? 1 : 0
        Behavior on dim { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }

        Connections {
            target: view.host
            ignoreUnknownSignals: true
            function onLockedChanged() {
                if (!view.host.locked) return;
                surface.awake = false;
                surface.gather = 0;
                surface.dawn = 0;
            }
        }

        LockFace {
            anchors.fill: parent
            live: view.host.locked
            fail: surface.dim
            open: surface.dawn
            gather: surface.gather
            beads: Math.min(18, surface.entry.length)
            Behavior on beads { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

            line: {
                const a = [];
                if (Weather.ready) a.push(Math.round(Weather.temp) + "°");
                if (Keyboard.code !== "") a.push(Keyboard.code.toUpperCase());
                if (surface.hasBattery) a.push(surface.batteryPct + "%" + (surface.charging ? " +" : ""));
                return a.join("   ·   ");
            }
            bad: surface.failed || sink.capsOn
            word: sink.capsOn && !surface.failed ? "Caps Lock"
                : surface.failed && surface.attempts > 1 ? surface.notice + "  ·  " + surface.attempts
                : surface.notice !== "" ? surface.notice
                : pam.message !== "" && pam.active ? pam.message
                : I18n.t("lock.prompt")
            wordK: surface.failed || sink.capsOn || surface.notice !== "" ? 1
                : surface.awake && surface.entry === "" ? 1 : 0
            Behavior on wordK { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
        }

        SequentialAnimation {
            id: failRun
            PauseAnimation { duration: 900 }
            ScriptAction {
                script: {
                    surface.entry = "";
                    sink.text = "";
                    sink.forceActiveFocus();
                }
            }
        }

        SequentialAnimation {
            id: okRun
            NumberAnimation { target: surface; property: "gather"; to: 1; duration: 360; easing.type: Easing.InOutCubic }
            NumberAnimation { target: surface; property: "dawn"; from: 0; to: 1; duration: 740; easing.type: Easing.InOutSine }
            ScriptAction {
                script: {
                    view.host.unlocked();
                    view.host.locked = false;
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: surface.awake ? Qt.ArrowCursor : Qt.BlankCursor
            property point last: Qt.point(-1, -1)
            onPositionChanged: (m) => {
                if (last.x >= 0 && (Math.abs(m.x - last.x) + Math.abs(m.y - last.y)) > 6)
                    surface.poke();
                last = Qt.point(m.x, m.y);
            }
            onClicked: { surface.poke(); sink.forceActiveFocus(); }
        }

        TextInput {
            id: sink
            x: -10000
            width: 10
            focus: true
            enabled: !pam.active
            echoMode: TextInput.NoEcho
            property bool capsOn: false
            onTextChanged: {
                surface.entry = text;
                if (text !== "") {
                    surface.failed = false;
                    surface.notice = "";
                }
                surface.poke();
            }
            onEnabledChanged: if (sink.enabled) sink.forceActiveFocus()
            Keys.onReturnPressed: surface.submit()
            Keys.onEnterPressed: surface.submit()
            Keys.onEscapePressed: { sink.text = ""; surface.awake = false; }
            Keys.onPressed: event => {
                surface.poke();
                if (event.text.length === 1 && event.text.toLowerCase() !== event.text.toUpperCase())
                    sink.capsOn = event.text === event.text.toUpperCase()
                        && (event.modifiers & Qt.ShiftModifier) === 0;
            }
            Component.onCompleted: forceActiveFocus()
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 34
            spacing: 8
            opacity: 1 - surface.dawn

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: surface.missed > 0
                text: I18n.t("lock.missed") + surface.missed + " " + surface.missedWord(surface.missed)
                color: Qt.rgba(1, 1, 1, 0.50)
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: 13
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: Media.has && Media.label !== ""
                width: Math.min(implicitWidth, surface.width * 0.5)
                elide: Text.ElideRight
                text: (Media.title === "" ? Media.label : Media.title) + (Media.artist !== "" ? "  ·  " + Media.artist : "")
                color: Qt.rgba(1, 1, 1, Media.playing ? 0.62 : 0.36)
                font.family: Fonts.display
                font.pixelSize: 14
            }
        }
    }
}
