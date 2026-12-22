import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Particles

Scope {
    id: root

    property string onlyScreen: ""
    property bool silent: false
    property bool showing: false
    property real t: 0

    readonly property string dir: Quickshell.env("HOME") + "/.local/share/rosa-personal"
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/rosa"
    readonly property int winStart: 9 * 60
    readonly property int winLen: 14 * 60 + 30
    readonly property int gap: 150
    readonly property var hits: [0.0, 0.56, 1.12]

    property var st: ({ v: 2, day: "", at: [], done: [] })

    function today() { return Qt.formatDate(new Date(), "yyyy-MM-dd"); }
    function nowMin() { const d = new Date(); return d.getHours() * 60 + d.getMinutes() + d.getSeconds() / 60; }

    function pickCount() {
        const r = Math.random();
        return r < 0.55 ? 0 : r < 0.9 ? 1 : 2;
    }

    function plan(day) {
        const n = root.pickCount();
        const free = root.winLen - root.gap * Math.max(0, n - 1);
        const b = [];
        for (let i = 0; i < n; i++) b.push(Math.random() * free);
        b.sort((x, y) => x - y);
        const at = b.map((v, i) => Math.round((root.winStart + v + root.gap * i) * 60) / 60);
        const now = root.nowMin();
        return { v: 2, day: day, at: at, done: at.map(m => m < now - 2) };
    }

    function save() {
        stateFile.setText(JSON.stringify(root.st));
    }

    function tick() {
        const day = root.today();
        if (root.showing) return;
        if (root.st.day !== day || root.st.v !== 2) { root.st = root.plan(day); root.save(); return; }
        const now = root.nowMin();
        for (let i = 0; i < root.st.at.length; i++) {
            if (root.st.done[i]) continue;
            if (now >= root.st.at[i] && now < root.st.at[i] + 2) {
                const s = root.st; s.done[i] = true; root.st = s; root.save();
                root.fire();
                return;
            }
            if (now >= root.st.at[i] + 2) { const s = root.st; s.done[i] = true; root.st = s; root.save(); }
        }
    }

    function fire() {
        root.t = 0;
        root.showing = true;
        run.restart();
        if (!root.silent) sound.running = true;
    }

    function close() {
        if (!root.showing || root.t > 4.6) return;
        run.stop();
        out.restart();
    }

    function slam(t0, len) {
        if (root.t < t0) return 0;
        return Math.min(1, (root.t - t0) / len);
    }
    function back(x) {
        const c = 2.2;
        return 1 + (c + 1) * Math.pow(x - 1, 3) + c * Math.pow(x - 1, 2);
    }
    readonly property real shake: {
        let a = 0;
        for (const h of root.hits) if (root.t >= h) a += 34 * Math.exp(-(root.t - h) * 8);
        return a;
    }
    readonly property real fade: root.t < 4.5 ? 1 : Math.max(0, 1 - (root.t - 4.5) / 0.6)

    NumberAnimation {
        id: run
        target: root
        property: "t"
        from: 0
        to: 5.2
        duration: 5200
        onFinished: root.showing = false
    }
    NumberAnimation {
        id: out
        target: root
        property: "t"
        to: 5.2
        duration: 300
        onFinished: root.showing = false
    }

    Process {
        id: sound
        command: ["bash", "-c",
            "s=@DEFAULT_AUDIO_SINK@; v=$(wpctl get-volume $s | awk '{print $2}'); m=$(wpctl get-volume $s | grep -c MUTED);"
            + " top=1.0; wpctl inspect $s 2>/dev/null | grep -qiE 'headphone|headset|bluez|earbud' && top=0.65;"
            + " wpctl set-mute $s 0; wpctl set-volume $s $top;"
            + " pw-play \"$1\"; wpctl set-volume $s \"$v\"; [ \"$m\" = 1 ] && wpctl set-mute $s 1; true",
            "ho", root.dir + "/ho.ogg"]
    }

    FileView {
        id: stateFile
        path: root.stateDir + "/ny.json"
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const v = JSON.parse(text());
                if (v && typeof v.day === "string" && Array.isArray(v.at) && Array.isArray(v.done)) root.st = v;
            } catch (e) {}
        }
    }

    Process {
        running: true
        command: ["mkdir", "-p", root.stateDir]
    }

    Process {
        id: extra
        command: ["sh", root.dir + "/sync.sh"]
        onExited: code => { if (code === 0) extraTimer.stop(); }
    }
    Timer {
        id: extraTimer
        interval: 60000
        running: root.onlyScreen === ""
        repeat: true
        onTriggered: { interval = 1800000; if (!extra.running) extra.running = true; }
    }
    Timer {
        interval: 15000
        running: root.onlyScreen === ""
        repeat: true
        triggeredOnStart: false
        onTriggered: root.tick()
    }

    Variants {
        model: root.showing ? Quickshell.screens.filter(s => root.onlyScreen === "" || s.name === root.onlyScreen) : []

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "rosa-ny"
            WlrLayershell.keyboardFocus: root.onlyScreen === "" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Item {
                anchors.fill: parent
                focus: true
                opacity: root.fade
                Keys.onEscapePressed: root.close()

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                }

                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: "#e3182f" }
                        GradientStop { position: 0.6; color: "#a30c1f" }
                        GradientStop { position: 1.0; color: "#5c0612" }
                    }
                }

                Item {
                    id: stage
                    width: parent.width
                    height: parent.height
                    x: root.shake * Math.sin(root.t * 91)
                    y: root.shake * 0.7 * Math.cos(root.t * 77)

                    Text {
                        id: santa
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.08
                        text: "🎅"
                        font.family: "Noto Color Emoji"
                        font.pixelSize: Math.round(parent.height * 0.36)
                        readonly property real k: root.slam(0, 0.24)
                        readonly property real bump: {
                            let b = 0;
                            for (let i = 1; i < root.hits.length; i++)
                                if (root.t >= root.hits[i]) b += 0.14 * Math.exp(-(root.t - root.hits[i]) * 10);
                            return b;
                        }
                        scale: (k < 1 ? 3.4 - 2.4 * root.back(k) : 1) + bump + 0.03 * Math.sin(root.t * 9)
                        rotation: 6 * Math.sin(root.t * 7)
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.52
                        spacing: parent.width * 0.025
                        Repeater {
                            model: 3
                            Text {
                                required property int index
                                readonly property real k: root.slam(root.hits[index], 0.16)
                                text: "ХО!"
                                color: "white"
                                style: Text.Outline
                                styleColor: "#5c0612"
                                font.pixelSize: Math.round(win.height * 0.17)
                                font.weight: Font.Black
                                opacity: k > 0 ? 1 : 0
                                scale: k < 1 ? 2.8 - 1.8 * root.back(k) : 1
                                rotation: [-9, 5, -4][index]
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height * 0.74 + 30 * (1 - k)
                        readonly property real k: root.slam(1.7, 0.5)
                        opacity: k
                        text: {
                            const d = root.today().slice(5);
                            if (d >= "12-15") return "Глеб, с наступающим! 🎄";
                            if (d <= "01-15") return "Глеб, с Новым годом! 🎄";
                            return "Глеб, ХО-ХО-ХО! 🎅";
                        }
                        color: "white"
                        style: Text.Outline
                        styleColor: "#5c0612"
                        font.pixelSize: Math.round(win.height * 0.08)
                        font.weight: Font.Bold
                    }
                }

                ParticleSystem {
                    id: snow
                    anchors.fill: parent
                    running: root.showing
                }
                Emitter {
                    system: snow
                    anchors.top: parent.top
                    width: parent.width
                    height: 1
                    emitRate: 160
                    lifeSpan: 4200
                    size: 14
                    sizeVariation: 10
                    velocity: AngleDirection { angle: 90; angleVariation: 18; magnitude: 380; magnitudeVariation: 160 }
                    acceleration: PointDirection { y: 60; xVariation: 40 }
                }
                Emitter {
                    id: burst
                    system: snow
                    x: parent.width / 2
                    y: parent.height * 0.3
                    width: 1
                    height: 1
                    enabled: false
                    lifeSpan: 2600
                    size: 18
                    sizeVariation: 12
                    velocity: AngleDirection { angle: 0; angleVariation: 180; magnitude: 1100; magnitudeVariation: 600 }
                    acceleration: PointDirection { y: 900 }
                }
                ItemParticle {
                    system: snow
                    fade: true
                    delegate: Rectangle {
                        width: 12
                        height: 12
                        radius: 6
                        color: "white"
                        opacity: 0.92
                    }
                }
                Timer { interval: 40; running: true; onTriggered: burst.burst(320) }

                Rectangle {
                    anchors.fill: parent
                    color: "white"
                    opacity: Math.max(0, 1 - root.t / 0.14)
                    visible: opacity > 0
                }
            }
        }
    }
}
