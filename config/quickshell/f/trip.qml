import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtMultimedia
import "trip"
import "trip/plan.js" as Plan

ShellRoot {
    id: root
    readonly property string only: Quickshell.env("TRIP_SCREEN") || ""
    readonly property bool test: only !== ""
    readonly property real from: Number(Quickshell.env("TRIP_FROM") || -Plan.LEAD)
    readonly property bool ru: (Quickshell.env("TRIP_LANG") || "ru") === "ru"
    readonly property string done: Quickshell.env("TRIP_DONE") || ""
    property real s: root.from
    property real veil: 0
    property bool rolling: false
    property bool leaving: false
    property string stage: ""
    property string wall: ""
    property int frames: 0
    property int slow: 0
    property real worst: 0
    property real hz: 60
    property real q: Number(Quickshell.env("TRIP_Q")) || 1
    property int seen: 0
    property int late: 0
    function pace(ft) {
        root.seen++;
        if (ft > 1.6 / root.hz) root.late++;
        if (root.seen < root.hz * 1.5) return;
        if (root.late > root.seen * 0.08 && root.q > 0.5) {
            root.q = Math.max(0.5, root.q - 0.17);
            console.info("TRIP quality", root.q.toFixed(2));
        }
        root.seen = 0; root.late = 0;
    }
    property real mark: root.from

    function leave(ms) {
        if (root.leaving)
            return;
        root.leaving = true;
        come.stop();
        away.duration = ms;
        away.start();
    }
    NumberAnimation { id: come; target: root; property: "veil"; to: 1; duration: root.from < 0 ? 2300 : 1100; easing.type: Easing.InOutSine }
    NumberAnimation { id: away; target: root; property: "veil"; to: 0; easing.type: Easing.InOutSine; onFinished: Qt.quit() }
    Timer { interval: 6000; running: !root.rolling; onTriggered: Qt.quit() }
    Timer { interval: (Plan.END - root.from + 10) * 1000; running: root.rolling; onTriggered: Qt.quit() }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (root.stage !== "" && !Quickshell.screens.some(v => v.name === root.stage))
                Qt.quit();
        }
    }
    property bool noted: false
    function note() {
        if (root.noted || root.done === "")
            return;
        root.noted = true;
        Quickshell.execDetached(["touch", root.done]);
    }
    property real heard: -1
    property real still: 0

    Process {
        running: true
        command: ["sh", "-c", "cat \"$HOME/.config/hypr/current-wallpaper\"; echo; hyprctl monitors -j"]
        stdout: StdioCollector {
            onStreamFinished: {
                const cut = text.indexOf("\n[");
                root.wall = text.slice(0, cut).trim();
                try {
                    const m = JSON.parse(text.slice(cut));
                    const on = m.find(v => root.only ? v.name === root.only : v.focused) || m[0];
                    root.hz = Math.max(30, on.refreshRate || 60);
                    root.stage = on.name;
                } catch (e) { console.warn("TRIP", e); Qt.quit(); }
            }
        }
    }
    MediaPlayer {
        id: song
        source: root.stage !== "" ? Qt.resolvedUrl("trip/track.ogg") : ""
        audioOutput: AudioOutput { volume: root.veil; muted: root.test }
        onErrorOccurred: root.leave(400)
    }

    Variants {
        model: Quickshell.screens.filter(v => v.name === root.stage)
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            WlrLayershell.namespace: "qs-trip"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: root.test || root.leaving ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: -1
            color: "transparent"
            mask: root.leaving ? none : null
            Region { id: none }
            IdleInhibitor { window: win; enabled: !root.leaving }

            readonly property real hz: root.hz
            readonly property size fit: Qt.size(Math.round(width * root.q), Math.round(height * root.q))
            property real mx: -1
            property real my: -1
            property real lx: width * 0.55
            property real ly: height * 0.5
            property real keep: 0
            readonly property var here: Plan.cursor(root.s, width, height, [lx, ly])
            readonly property var mood: Plan.world(root.s)
            readonly property var craft: Plan.ship(root.s)
            readonly property real beat: Plan.kick(root.s)
            readonly property bool above: root.s >= Plan.CITY && root.s < Plan.HIT
            readonly property var air: Plan.fly(root.s)

            FrameAnimation {
                running: root.rolling
                onTriggered: {
                    const dt = Math.min(frameTime, 0.1);
                    root.s += dt;
                    root.still = song.position === root.heard ? root.still + dt : 0;
                    root.heard = song.position;
                    if (root.s > root.from + 3) root.note();
                    if (song.playbackState === MediaPlayer.PlayingState && root.still < 1) {
                        const off = song.position / 1000 - Plan.LEAD - root.s;
                        root.s += Math.abs(off) > 0.35 ? off : off * 0.04;
                    }
                    root.frames++;
                    if (root.s > root.from + 2) root.pace(frameTime);
                    if (frameTime > 1.6 / win.hz) root.slow++;
                    root.worst = Math.max(root.worst, frameTime);
                    if (root.test && root.s > root.mark + 4) {
                        console.info("TRIP s", root.s.toFixed(1), "frames", root.frames, "slow", root.slow, "worst", Math.round(root.worst * 1000), "off", Math.round(song.position - (root.s + Plan.LEAD) * 1000), "play", song.playbackState === MediaPlayer.PlayingState);
                        root.frames = 0; root.slow = 0; root.worst = 0; root.mark = root.s;
                    }
                    const lag = 14 - 11.8 * Plan.ease(root.s, 21, 31) * (1 - Plan.ease(root.s, Plan.HIT, Plan.HIT + 1.5)), k = 1 - Math.exp(-dt * lag);
                    const idle = win.mx < 0, tx = idle ? win.width * (0.5 + 0.22 * Math.sin(root.s * 0.9)) : win.mx, ty = idle ? win.height * (0.5 + 0.2 * Math.sin(root.s * 1.3)) : win.my;
                    const sway = Plan.ease(root.s, 23, 33) * (root.s < Plan.HIT ? 1 : 0) * win.height * 0.035;
                    win.lx += (tx + Math.sin(root.s * 1.7) * sway - win.lx) * k;
                    win.ly += (ty + Math.cos(root.s * 1.3) * sway - win.ly) * k;
                    win.keep = Math.pow(0.90, dt * 60) * Plan.ease(root.s, 22, 27);
                    if (root.s > Plan.END)
                        root.leave(450);
                }
            }

            Image {
                id: pic
                anchors.fill: parent
                visible: false
                source: root.wall !== "" ? "file://" + root.wall : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: win.width
                asynchronous: true
                onStatusChanged: if (status === Image.Ready || status === Image.Error) settle.start()
                Component.onCompleted: if (root.wall === "") settle.start()
            }
            Rectangle { id: plain; anchors.fill: parent; visible: false; gradient: Gradient { GradientStop { position: 0; color: "#3b4a5a" } GradientStop { position: 1; color: "#0d1014" } } }
            ShaderEffectSource { id: wallTex; sourceItem: pic.status === Image.Ready ? pic : plain; live: false; visible: false }
            Timer {
                id: settle
                interval: 200
                onTriggered: {
                    if (root.leaving || root.rolling)
                        return;
                    wallTex.scheduleUpdate();
                    root.rolling = true;
                    come.start();
                    song.play();
                    song.position = (root.from + Plan.LEAD) * 1000;
                }
            }

            Item {
                anchors.fill: parent
                opacity: root.veil
                focus: true
                Keys.onPressed: ev => { ev.accepted = true; if (ev.key === Qt.Key_Escape) { root.note(); root.leave(600); } }

                Item {
                id: scene
                anchors.fill: parent
                ShaderEffect {
                    id: city
                    width: parent.width; height: parent.height
                    visible: win.above
                    property var wall: wallTex
                    property real t: root.s
                    property vector2d size: Qt.vector2d(width, height)
                    property vector4d cam: Qt.vector4d(win.air.x, win.air.y, win.air.z, win.air.roll)
                    property vector4d look: Qt.vector4d(win.air.yaw, win.air.pitch, win.beat, Plan.PLAZA)
                    fragmentShader: Qt.resolvedUrl("trip/city.frag.qsb")
                }
                ShaderEffectSource { id: cityTex; sourceItem: city; hideSource: true; live: win.above; visible: false; textureSize: Qt.size(Math.round(win.width * 0.8 * root.q), Math.round(win.height * 0.8 * root.q)) }
                ShaderEffect {
                    anchors.fill: parent
                    visible: root.s > Plan.HUSH - 0.5 && (root.s < Plan.IN || root.s >= Plan.CITY)
                    readonly property real fine: (root.s < Plan.BAM || (root.s >= Plan.HIT && root.s < Plan.FIN) ? 1 : 0.7) * root.q
                    layer.enabled: fine < 1
                    layer.smooth: true
                    layer.textureSize: Qt.size(Math.round(width * fine), Math.round(height * fine))
                    property var wall: win.above ? cityTex : wallTex
                    property real t: root.s
                    property vector2d size: Qt.vector2d(width, height)
                    property vector4d a: Qt.vector4d(win.mood.breathe, win.mood.color, win.mood.melt, win.mood.smoke)
                    property vector4d b: Qt.vector4d(win.mood.fold, win.mood.night, win.mood.shock, win.mood.split)
                    property vector4d d: Qt.vector4d(win.mood.tunnel, win.mood.eyes, (win.here.x / width - 0.5) * width / height, win.here.y / height - 0.5)
                    property real turn: win.mood.spin
                    property real beat: win.beat
                    fragmentShader: Qt.resolvedUrl("trip/world.frag.qsb")
                }

                ShaderEffect {
                    readonly property real close: Plan.ease(root.s, Plan.IN + 1, Plan.DROP - 1)
                    anchors.fill: parent
                    visible: root.s >= Plan.IN && root.s < Plan.CITY
                    layer.enabled: true
                    layer.smooth: true
                    layer.textureSize: Qt.size(Math.round(width * 0.8 * root.q), Math.round(height * 0.8 * root.q))
                    property var wall: wallTex
                    property real t: root.s
                    property vector2d size: Qt.vector2d(width, height)
                    property vector4d cam: Qt.vector4d(close, Math.sin(root.s * 0.35) * 0.7, win.beat, Plan.ease(root.s, Plan.DROP, Plan.DROP + 0.5))
                    property vector4d face: Qt.vector4d(close, Math.max(1 - Plan.ease(root.s, Plan.IN + 1.6, Plan.IN + 2.6), Math.pow(Math.max(0, Math.sin(root.s * 0.95)), 60)), 0.018 * Math.sin(root.s * 1.3), 0.040)
                    fragmentShader: Qt.resolvedUrl("trip/room.frag.qsb")
                }

                Rectangle {
                    id: isle
                    visible: root.s < Plan.IN || root.s >= Plan.HIT
                    readonly property real talk: Plan.ease(root.s, 126.2, 126.9) * (1 - Plan.ease(root.s, 129.9, 130.5))
                    width: 190 + (line.implicitWidth + 64 - 190) * talk; height: 34 + 18 * talk; radius: height / 2
                    clip: true
                    Text {
                        id: line
                        anchors.centerIn: parent
                        text: root.ru ? "Ну как оно?" : "So. How was it?"
                        color: "white"; opacity: isle.talk * isle.talk
                        font.family: "Adwaita Sans"; font.weight: Font.Medium; font.pixelSize: 20
                    }
                    color: "#000000"
                    x: (parent.width - width) / 2 + win.craft.shake * 5
                    y: 5 + Math.abs(win.craft.shake) * 3
                    scale: 1 + 0.10 * win.beat * Plan.ease(root.s, Plan.BAM, Plan.BAM + 0.2)
                    opacity: root.s >= Plan.HIT ? 1 : 1 - win.craft.born
                }

                Item {
                    id: cast
                    anchors.fill: parent
                    Repeater {
                        model: [4, 2, 0, 1, 3]
                        Monkey {
                            required property int modelData
                            readonly property var m: Plan.monkey(modelData, root.s, win.width, win.height)
                            function v(a) { return Qt.vector4d(a[0], a[1], a[2], a[3]); }
                            visible: m.on
                            detail: Math.round([420, 440, 380, 560, 300][modelData] * Math.max(1, win.height / 1440) * root.q)
                            width: m.size * win.height * 1.15
                            height: width
                            x: m.x * win.width - width / 2
                            y: m.y * win.height - height / 2
                            rotation: m.rot * 180 / Math.PI
                            t: root.s + modelData * 1.7
                            hands: v(m.hands); feet: v(m.feet); head: v(m.head); eyes: v(m.eyes)
                            hue: m.hue; squash: m.squash
                        }
                    }
                    Text {
                        id: clock
                        readonly property var thief: Plan.monkey(2, root.s, win.width, win.height)
                        readonly property var hand: Plan.palm(thief, win.width, win.height, 1)
                        readonly property real k: root.s >= Plan.HIT ? 0 : Plan.ease(root.s, Plan.CLOCK - 0.1, Plan.CLOCK + 0.1)
                        text: Qt.formatTime(new Date(), "HH:mm")
                        color: "white"
                        font.family: "Adwaita Sans"; font.weight: Font.DemiBold; font.pixelSize: 15
                        scale: 1 + 1.6 * k * (root.s > Plan.IN ? 1 : 1 - Plan.ease(root.s, Plan.LIFT + 6, Plan.LIFT + 7.4))
                        rotation: k * Math.sin(root.s * 6) * 18
                        x: Plan.mix(isle.x + isle.width / 2, hand[0], k) - width / 2
                        y: Plan.mix(isle.y + isle.height / 2, hand[1], k) - height / 2
                        opacity: 1 - Math.min(1, isle.talk * 2)
                        visible: thief.on || root.s < Plan.UFO || root.s >= Plan.HIT
                    }
                    Repeater {
                        model: 10
                        Canvas {
                            required property int index
                            readonly property real a: index / 10 * 2 * Math.PI + root.s * 1.3
                            readonly property real far: win.height * win.mood.swarm * (0.085 + 0.030 * Math.sin(root.s * 1.9 + index * 1.7) + 0.035 * win.beat) * win.here.z
                            readonly property color tint: Qt.hsva(index / 10, 0.85, 1, 1)
                            width: 40; height: 52
                            x: win.here.x + Math.cos(a) * far - 4
                            y: win.here.y + Math.sin(a) * far - 3
                            scale: win.here.z * 0.62
                            rotation: win.here.r * 180 / Math.PI + Math.sin(root.s * 2 + index) * 25
                            transformOrigin: Item.TopLeft
                            opacity: Math.min(1, win.mood.swarm * 1.6) * 0.9
                            onPaint: Plan.arrow(getContext("2d"), tint, "#050506")
                        }
                    }
                    Canvas {
                        id: arrow
                        width: 40; height: 52
                        x: win.here.x - 4; y: win.here.y - 3
                        scale: win.here.z; rotation: win.here.r * 180 / Math.PI
                        transformOrigin: Item.TopLeft
                        onPaint: Plan.arrow(getContext("2d"), "#050506", "#ffffff")
                    }
                }
                ShaderEffectSource { id: castTex; sourceItem: cast; textureSize: win.fit; hideSource: true; live: true; visible: false }
                ShaderEffectSource { id: pastTex; sourceItem: trail; textureSize: win.fit; recursive: true; live: true; visible: false }
                ShaderEffect {
                    id: trail
                    anchors.fill: parent
                    property var past: pastTex
                    property var now: castTex
                    property real keep: win.keep
                    property real t: root.s
                    property vector2d size: Qt.vector2d(width, height)
                    fragmentShader: Qt.resolvedUrl("trip/echo.frag.qsb")
                }
                ShaderEffect {
                    anchors.fill: parent
                    visible: win.craft.born > 0 && root.s < Plan.IN
                    property real t: root.s
                    property vector2d size: Qt.vector2d(width, height)
                    property vector4d ship: Qt.vector4d(win.craft.x * width, win.craft.y * height, win.craft.size * height, win.craft.tilt)
                    property vector4d glow: Qt.vector4d(win.craft.born, win.craft.beam, win.beat, root.s * 0.06)
                    fragmentShader: Qt.resolvedUrl("trip/ufo.frag.qsb")
                }
                Item {
                    id: dark
                    readonly property real big: Math.min(win.height * 0.046, win.width * 0.026)
                    readonly property real late: Plan.ease(root.s, 9, 20)
                    anchors.fill: parent
                    visible: root.s < Plan.HUSH + 5
                    Rectangle { anchors.fill: parent; color: "black"; opacity: 1 - Plan.ease(root.s, Plan.HUSH, Plan.HUSH + 3.6) }
                    Words { x: (parent.width - width) / 2; y: parent.height * 0.45; size: dark.big; s: root.s; seed: 1; from: -9.4; step: 0.075; sniff: Plan.SNIFF; text: root.ru ? "Ты когда-нибудь нюхал?" : "Have you ever sniffed anything?" }
                    Words { x: (parent.width - width) / 2; y: parent.height * 0.45; size: dark.big; s: root.s; seed: 3; from: 1.2; step: 0.060; gone: 18.6; loose: dark.late * 1.15 + Plan.ease(root.s, 5.5, 9) * 0.10; text: root.ru ? "Давай посмотрим, как оно." : "Let's see what it's like." }
                }
                    Words { x: (parent.width - width) / 2; y: parent.height * 0.90; size: win.height * 0.030; s: root.s; seed: 5; from: Plan.SAY[0]; step: 0.045; gone: Plan.SAY[1] - 0.6; loose: 0.10; text: root.ru ? "Это курсор." : "This is a cursor." }
                    Words { x: (parent.width - width) / 2; y: parent.height * 0.90; size: win.height * 0.030; s: root.s; seed: 6; from: Plan.SAY[1] + 0.55; step: 0.045; gone: Plan.DROP - 0.3; loose: 0.10 + Plan.ease(root.s, Plan.SAY[1] + 4, Plan.DROP) * 0.5; text: root.ru ? "Он нажимал \"Напомнить позже\" сорок раз." : "It has pressed \"remind me later\" forty times." }
                    Words { x: parent.width * 0.10; y: parent.height * 0.24; size: win.height * 0.062; s: root.s; seed: 7; from: 97.0; step: 0.045; gone: 100.0; loose: 0.16; text: root.ru ? "Ты обновился?" : "Did you update?" }
                    Words { x: parent.width * 0.90 - width; y: parent.height * 0.32; size: win.height * 0.056; s: root.s; seed: 8; from: 100.6; step: 0.045; gone: 104.0; loose: 0.18; text: root.ru ? "Кто трогал конфиг?" : "Who touched the config?" }
                    Words { x: (parent.width - width) / 2; y: parent.height * 0.12; size: win.height * 0.070; s: root.s; seed: 9; from: 108.6; step: 0.06; gone: 111.8; loose: 0.26; text: root.ru ? "Это не баг." : "That is not a bug." }
                }
                ShaderEffectSource { id: sceneTex; sourceItem: scene; hideSource: true; live: true; visible: false }
                ShaderEffect {
                    anchors.fill: parent
                    property var scene: sceneTex
                    property real t: root.s
                    property vector2d size: Qt.vector2d(width, height)
                    property vector4d k: Qt.vector4d(win.mood.wave, win.mood.twin, win.mood.whirl, win.beat)
                    fragmentShader: Qt.resolvedUrl("trip/drunk.frag.qsb")
                }
                Rectangle { anchors.fill: parent; color: "black"; opacity: Plan.ease(root.s, Plan.CITY - 0.8, Plan.CITY - 0.05) * (1 - Plan.ease(root.s, Plan.CITY + 0.05, Plan.CITY + 1.4)) }
                Rectangle { anchors.fill: parent; color: "#d8ffe9"; opacity: root.s < Plan.HIT ? 0 : 0.85 * (1 - Plan.out(root.s, Plan.HIT, Plan.HIT + 1.3)) }
                Rectangle { anchors.fill: parent; color: "#d8ffe9"; opacity: Plan.ease(root.s, 72, Plan.IN - 0.1) * (1 - Plan.ease(root.s, Plan.IN + 0.2, Plan.IN + 1.9)) }

                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.AllButtons
                    cursorShape: root.leaving ? Qt.ArrowCursor : Qt.BlankCursor
                    onPositionChanged: ev => { win.mx = ev.x; win.my = ev.y; }
                    onWheel: ev => { ev.accepted = true; }
                }
            }
        }
    }
}
