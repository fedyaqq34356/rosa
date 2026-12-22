import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property bool showing: false
    property string screenName: ""
    property alias ms: run.ms
    readonly property int total: 5700

    WeatherHold { active: root.showing }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    readonly property string part: {
        const h = clock.date.getHours();
        if (h < 5)  return "night";
        if (h < 12) return "morning";
        if (h < 18) return "day";
        if (h < 23) return "evening";
        return "night";
    }

    readonly property string line: {
        const out = [clock.date.toLocaleDateString(Qt.locale(Prefs.language === "ru" ? "ru_RU" : Prefs.language === "uk" ? "uk_UA" : "en_US"), "dddd, d MMMM").toLowerCase()];
        if (Weather.ready)
            out.push(Weather.glyph + "  " + Math.round(Weather.temp) + "°");
        const battery = UPower.displayDevice;
        if (battery && battery.isLaptopBattery)
            out.push(Math.round(battery.percentage * 100) + "%");
        if (NotifHistory.unseen > 0)
            out.push(I18n.count("plural.notification", NotifHistory.unseen));
        if (Updates.count > 0)
            out.push(Updates.count + I18n.t("notif.packages"));
        return out.join("   ·   ");
    }

    function ease(a, b) {
        const x = Math.max(0, Math.min(1, (root.ms - a) / (b - a)));
        return x * x * x * (x * (x * 6 - 15) + 10);
    }
    function mix(a, b, t) { return a + (b - a) * t; }

    function bump(a, b) { return Math.sin(Math.PI * root.ease(a, b)); }

    readonly property real gather:   root.ease(150, 1750)
    readonly property real seed:     root.ease(100, 900)
    readonly property real grow:     root.ease(900, 2050)
    readonly property real textIn:   root.ease(1500, 2500)
    readonly property real lineIn:   root.ease(1850, 2850)
    readonly property real lineOut:  root.ease(3150, 3750)
    readonly property real textOut:  root.ease(3250, 3850)
    readonly property real land:     root.ease(3450, 4750)
    readonly property real ink:      root.ease(3950, 4700)
    readonly property real reveal:   root.ease(3700, 5650)
    readonly property real handoff:  root.ease(4700, 5150)

    function show() {
        if (root.showing)
            return;
        IslandBus.veil = 1;
        IslandBus.watch += 1;
        root.ms = 0;
        root.showing = true;
        Sfx.sessionStart();
        run.start();
        rescue.restart();
    }

    function finish() {
        if (!root.showing)
            return;
        rescue.stop();
        run.stop();
        root.showing = false;
        IslandBus.veil = 0;
        IslandBus.watch = Math.max(0, IslandBus.watch - 1);
    }

    SteadyRun {
        id: run
        total: root.total
        onFinished: root.finish()
    }

    Timer {
        id: rescue
        interval: 14000
        onTriggered: root.finish()
    }

    Binding {
        target: IslandBus; property: "veil"
        value: 1 - root.handoff
        when: root.showing
    }

    FileView {
        id: marker
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/quickshell-greeted"
        blockLoading: true
        printErrors: false

        onLoadFailed: (error) => {
            if (error !== FileViewError.FileNotFound)
                return;
            marker.setText(String(Date.now()));
            if (Prefs.greetingEnabled) {
                root.show();
                blackReady.start();
            } else {
                blackMark.running = true;
            }
        }
    }

    Timer {
        id: blackReady
        interval: 160
        onTriggered: blackMark.running = true
    }

    Process {
        id: blackMark
        command: ["touch", (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qs-greet-black"]
    }

    IpcHandler {
        target: "greeting"
        function demo(): void { root.finish(); root.show(); }
        function stop(): void { run.stop(); root.finish(); }
        function hold(): void {
            run.stop();
            root.finish();
            IslandBus.veil = 1;
            IslandBus.watch += 1;
            root.ms = 0;
            root.showing = true;
        }
        function go(): void { Sfx.sessionStart(); run.start(); rescue.restart(); }
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-greeting"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        screen: {
            if (root.screenName !== "") {
                for (const s of Quickshell.screens)
                    if (s.name === root.screenName) return s;
            }
            return Focus.screen;
        }
        visible: root.showing

        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"
        mask: Region {}

        readonly property bool isleHere: IslandBus.isleW > 4
            && (IslandBus.isleScreen === "" || (win.screen && IslandBus.isleScreen === win.screen.name))
        readonly property real dstW: win.isleHere ? IslandBus.isleW : 150
        readonly property real dstH: win.isleHere ? IslandBus.isleH : 34
        readonly property real dstX: win.isleHere ? IslandBus.isleX + IslandBus.isleW / 2 : win.width / 2
        readonly property real dstY: win.isleHere ? IslandBus.isleY + IslandBus.isleH / 2 : 8 + 17

        readonly property real midX: win.width / 2
        readonly property real midY: win.height / 2 - 64
        readonly property real ball: 138

        readonly property real diag: Math.sqrt(win.width * win.width + win.height * win.height)
        readonly property real holeR: root.reveal * win.diag * 1.05

        function seedAt(i) {
            const ang = [-2.5, -0.55, 1.35][i];
            const far = [330, 390, 290][i];
            const k = 1 - root.gather;
            const turn = ang + 1.5 * root.gather;
            const r = [40, 31, 47][i] * root.seed * (1 - 0.8 * root.grow);
            return Qt.vector4d(win.midX + Math.cos(turn) * far * k,
                               win.midY + Math.sin(turn) * far * 0.62 * k,
                               -90 * k * Math.cos(i * 2.1), root.grow < 0.999 ? r : 0);
        }

        SessionDrop {
            id: drop
            anchors.fill: parent
            t: root.ms / 1000

            cx: root.mix(win.midX, win.dstX, root.land)
            cy: root.mix(win.midY, win.dstY, root.land)
            hw: root.mix(win.ball * root.grow, win.dstW / 2, root.land)
            hh: root.mix(win.ball * root.grow, win.dstH / 2, root.land) + 22 * root.bump(3450, 4750)
            rad: Math.min(drop.hw, drop.hh)
            s0: win.seedAt(0)
            s1: win.seedAt(1)
            s2: win.seedAt(2)
            fuse: 14 + 62 * root.gather * (1 - root.land)
            wob: (0.035 + 0.075 * root.bump(1000, 2500)) * (1 - root.land)
            glow: root.seed * (1 - root.land)
            ink: root.ink
            hole: Qt.vector4d(drop.cx, drop.cy, win.holeR, 620 * Math.min(1, win.holeR / 620))
            bodyA: 1 - root.handoff
        }

        GlassText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: win.midY + win.ball + 34 + 14 * (1 - root.textIn) - 10 * root.textOut
            text: I18n.t("hello." + root.part)
            pixelSize: 58
            t: root.ms / 1000
            swell: root.textIn * (1 - root.textOut)
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: win.midY + win.ball + 124 + 14 * (1 - root.lineIn) - 8 * root.lineOut
            text: root.line
            color: Qt.rgba(1, 1, 1, 0.62)
            font.family: Fonts.display
            font.pixelSize: 16
            font.letterSpacing: 0.6
            opacity: root.lineIn * (1 - root.lineOut)
            visible: opacity > 0.002
        }
    }
}
