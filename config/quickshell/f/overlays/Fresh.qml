import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import QtMultimedia
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property bool showing: false
    property string screenName: ""
    property real ms: 0
    property real out: 0
    property int slot: 0
    property real itemT: 0
    readonly property int count: WhatsNew.items.length
    readonly property var cur: WhatsNew.items[root.slot] || ({ g: "", t: "", video: "" })
    readonly property bool vid: root.cur.video !== undefined && root.cur.video !== ""
    readonly property int itemMs: root.vid ? 9000 : 4200

    property int relShown: 0
    property real relK: 1
    readonly property int relWant: root.cur.rel || 0
    readonly property var relMeta: WhatsNew.releases[root.relShown]
        || ({ title: WhatsNew.title, date: WhatsNew.date })
    onRelWantChanged: {
        if (root.showing && root.relWant !== root.relShown)
            relSwap.restart();
        else if (!root.showing)
            root.relShown = root.relWant;
    }
    SequentialAnimation {
        id: relSwap
        NumberAnimation { target: root; property: "relK"; to: 0; duration: 280; easing.type: Easing.InCubic }
        ScriptAction { script: root.relShown = root.relWant }
        NumberAnimation { target: root; property: "relK"; to: 1; duration: 620; easing.type: Easing.OutCubic }
    }

    function ease(v, a, b) {
        const x = Math.max(0, Math.min(1, (v - a) / (b - a)));
        return x * x * x * (x * (x * 6 - 15) + 10);
    }
    function mix(a, b, t) { return a + (b - a) * t; }

    readonly property real fall: Math.max(0, Math.min(1, root.ms / 820))
    readonly property real veilIn: root.ease(root.ms, 0, 700)
    readonly property real land: root.ease(root.ms, 760, 1000)
    readonly property real grow: root.ease(root.ms, 860, 1750)
    readonly property real ring1: root.ease(root.ms, 800, 1900)
    readonly property real ring2: root.ease(root.ms, 980, 2300)
    readonly property real headIn: root.ease(root.ms, 1350, 2150)
    readonly property real bodyIn: root.ease(root.ms, 1800, 2500)
    readonly property real shrink: root.ease(root.out, 0, 0.45)
    readonly property real flyUp: root.ease(root.out, 0.30, 1.0)

    property var cueMap: null
    readonly property bool cueMode: root.cueMap !== null && Prefs.sfxEnabled
    property real songT: 0
    property real refPos: 0
    property real refAt: 0
    property bool songStarted: false
    property int skip: 0
    property real beatK: 0
    property real dropK: 0
    property real dropT: 0
    property var starts: []
    property real specT: 0
    property string specData: ""
    property int specFps: 30
    property int specBands: 0
    property int specBase: 40
    property real specLevels: 63
    onCueMapChanged: {
        const sp = root.cueMap && root.cueMap.spectrum;
        const ok = !!(sp && typeof sp.data === "string" && sp.bands > 0);
        root.specData = ok ? sp.data : "";
        root.specBands = ok ? sp.bands : 0;
        root.specFps = ok && sp.fps > 0 ? sp.fps : 30;
        root.specBase = ok && sp.base > 0 ? sp.base : 40;
        root.specLevels = ok && sp.levels > 0 ? sp.levels : 63;
    }
    function level(band) {
        if (!root.specBands)
            return 0;
        const f = root.specT * root.specFps;
        const i = Math.floor(f);
        const n = Math.floor(root.specData.length / root.specBands);
        if (i < 0 || i + 1 >= n)
            return 0;
        const a = root.specData.charCodeAt(i * root.specBands + band) - root.specBase;
        const b = root.specData.charCodeAt((i + 1) * root.specBands + band) - root.specBase;
        return Math.max(0, Math.min(1, (a + (b - a) * (f - i)) / root.specLevels));
    }
    property bool cueDone: false
    readonly property int count0: WhatsNew.items.filter(it => (it.rel || 0) === 0).length

    function cueAt(k) {
        const c = root.cueMap.cues;
        return k < c.length ? c[k] : c[c.length - 1] + (k - c.length + 1) * 3.0;
    }

    function planSlots() {
        const out = [];
        let k = 0;
        for (const it of WhatsNew.items) {
            out.push(k);
            k += it.video ? 2 : 1;
        }
        out.push(k);
        root.starts = out;
    }

    function syncTick(dt) {
        if (music.playbackState === MediaPlayer.PlayingState) {
            const p = music.position / 1000;
            const now = Date.now() / 1000;
            if (!root.songStarted || p !== root.refPos) {
                root.refPos = p;
                root.refAt = now;
            }
            root.songT = root.refPos + (now - root.refAt);
            root.songStarted = true;
        } else if (root.songStarted) {
            root.songT += dt;
        } else {
            return;
        }
        const t = root.songT;
        const c = root.cueMap;
        intro.stop();
        item.stop();
        const c0 = c.cues[0];
        root.ms = t < c0 ? Math.min(2499, t / c0 * 2500) : 2500;

        const ph = ((t - c.phase) / c.beat) % 1;
        root.beatK = t < c0 ? 0 : Math.exp(-(ph < 0 ? ph + 1 : ph) * 5) * (t >= c.drop ? 1 : 0.35);
        root.dropK = t >= c.drop ? Math.exp(-(t - c.drop) * 1.4) : 0;
        root.dropT = t >= c.drop ? Math.min(1, (t - c.drop) / 1.8) : 0;
        root.specT = t;

        if (t < c0)
            return;
        let i = 0;
        while (i + 1 < root.count && root.cueAt(root.starts[i + 1]) <= t)
            i++;
        i = Math.min(root.count0, i + root.skip);
        if (i >= root.count0 || t >= root.cueAt(root.starts[root.count0])) {
            if (root.count0 >= root.count) {
                root.close();
                return;
            }
            root.cueDone = true;
            root.beatK = 0;
            root.dropK = 0;
            musicDown.restart();
            root.slot = root.count0;
            root.itemT = 0;
            item.restart();
            return;
        }
        const a = root.cueAt(root.starts[i]);
        const b = root.cueAt(root.starts[i + 1]);
        if (root.slot !== i)
            root.slot = i;
        root.itemT = root.skip > 0 ? Math.min(1, root.itemT + dt / Math.max(0.5, b - a))
                                   : Math.max(0, Math.min(1, (t - a) / Math.max(0.1, b - a)));
    }

    FrameAnimation {
        running: root.showing && root.cueMode && !root.cueDone && !outro.running
        onTriggered: root.syncTick(Math.min(frameTime, 0.05))
    }

    Timer {
        id: introWait
        interval: 700
        onTriggered: if (!root.songStarted) intro.restart()
    }

    function start() {
        if (root.showing || !root.count)
            return;
        root.ms = 0;
        root.out = 0;
        root.slot = 0;
        root.itemT = 0;
        relSwap.stop();
        root.relShown = 0;
        root.relK = 1;
        root.songT = 0;
        root.songStarted = false;
        root.skip = 0;
        root.cueDone = false;
        root.beatK = 0;
        root.dropK = 0;
        root.dropT = 0;
        root.planSlots();
        root.showing = true;
        IslandBus.watch += 1;
        Sfx.swoosh();
        findMusic.running = true;
        if (Prefs.sfxEnabled)
            introWait.restart();
        else
            intro.restart();
    }

    function next() {
        if (outro.running)
            return;
        if (root.cueMode && root.songStarted && !root.cueDone) {
            if (root.slot + 1 >= root.count) {
                root.close();
                return;
            }
            Sfx.tap();
            root.skip += 1;
            root.itemT = 0;
            return;
        }
        if (root.slot + 1 >= root.count) {
            root.close();
            return;
        }
        Sfx.tap();
        root.slot += 1;
        item.restart();
    }

    function close() {
        if (!root.showing || outro.running)
            return;
        item.stop();
        Sfx.swoosh();
        outro.restart();
        musicUp.stop();
        musicDown.restart();
    }

    function finish() {
        music.stop();
        music.source = "";
        root.showing = false;
        IslandBus.watch = Math.max(0, IslandBus.watch - 1);
        WhatsNew.seen();
    }

    Process {
        id: findMusic
        command: ["sh", "-c", "for e in mp3 ogg opus m4a flac; do f=\"${XDG_CONFIG_HOME:-$HOME/.config}/rosa/whatsnew.$e\"; [ -f \"$f\" ] && { echo \"$f\"; c=\"${f%.*}.cues.json\"; [ -f \"$c\" ] && cat \"$c\"; break; }; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n");
                const f = (lines[0] || "").trim();
                root.cueMap = null;
                if (f) {
                    try {
                        const m = JSON.parse(lines.slice(1).join("\n"));
                        if (m && m.cues && m.cues.length && m.beat > 0)
                            root.cueMap = m;
                    } catch (e) {}
                } else {
                    root.cueMap = WhatsNew.cues;
                }
                const src = f ? "file://" + f : WhatsNew.music;
                if (!src || !root.showing || !Prefs.sfxEnabled) return;
                music.source = src;
                music.loops = root.cueMap ? 1 : MediaPlayer.Infinite;
                music.play();
                if (root.cueMap)
                    musicOut.volume = Math.min(0.8, 0.5 * Prefs.sfxVolume / 0.55);
                else
                    musicUp.restart();
            }
        }
    }
    AudioOutput { id: musicOut; volume: 0 }
    MediaPlayer {
        id: music
        audioOutput: musicOut
        loops: MediaPlayer.Infinite
    }
    NumberAnimation {
        id: musicUp
        target: musicOut; property: "volume"
        from: 0; to: Math.min(0.8, 0.5 * Prefs.sfxVolume / 0.55); duration: 2200
        easing.type: Easing.InOutSine
    }
    NumberAnimation {
        id: musicDown
        target: musicOut; property: "volume"
        to: 0; duration: 1000
        easing.type: Easing.InOutSine
    }

    Connections {
        target: WhatsNew
        function onPlay() { root.start(); }
    }

    Timer {
        interval: 3500
        repeat: true
        running: WhatsNew.pending && WhatsNew.chapter === "" && !root.showing && !Stage.gaming
        onTriggered: filmProbe.running = true
    }

    Process {
        id: filmProbe
        command: ["pgrep", "-x", "rosa-film"]
        onExited: (code) => {
            if (code !== 0 && WhatsNew.pending && WhatsNew.chapter === "" && !root.showing && !Stage.gaming)
                root.start();
        }
    }

    NumberAnimation {
        id: intro
        target: root; property: "ms"
        from: 0; to: 2500; duration: 2500
        onFinished: item.restart()
    }

    NumberAnimation {
        id: item
        target: root; property: "itemT"
        from: 0; to: 1; duration: root.itemMs
        paused: running && win.hovered
        onFinished: root.next()
    }

    NumberAnimation {
        id: outro
        target: root; property: "out"
        from: 0; to: 1; duration: 1050
        onFinished: root.finish()
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-fresh"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.showing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

        screen: {
            if (root.screenName !== "")
                for (const s of Quickshell.screens)
                    if (s.name === root.screenName) return s;
            return Focus.screen;
        }
        visible: root.showing
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"

        property bool hovered: cardHover.hovered

        readonly property bool isleHere: IslandBus.isleW > 4
            && (IslandBus.isleScreen === "" || (win.screen && IslandBus.isleScreen === win.screen.name))
        readonly property real srcX: win.isleHere ? IslandBus.isleX + IslandBus.isleW / 2 : win.width / 2
        readonly property real srcY: win.isleHere ? IslandBus.isleY + IslandBus.isleH / 2 : 24
        readonly property real cx: win.width / 2
        readonly property real cy: win.height / 2 - 20

        property real vidK: root.vid ? 1 : 0
        Behavior on vidK {
            NumberAnimation { duration: 900; easing.type: Easing.InOutCubic }
        }
        readonly property real cardW: 560 + 180 * win.vidK
        readonly property real cardH: 320 + 382 * win.vidK + titleTx.extra + stage.extra
        readonly property real dropD: 22

        readonly property real fallY: root.mix(win.srcY, win.cy, root.fall * root.fall)
        readonly property real dropY: root.out > 0 ? root.mix(win.cy, win.srcY, root.flyUp) : win.fallY
        readonly property real speed: root.out > 0
            ? Math.sin(Math.PI * root.flyUp) : (root.ms < 820 ? root.fall * root.fall : 0)
        readonly property real squash: Math.sin(Math.PI * root.land) * (1 - root.grow)

        readonly property real openK: root.grow * (1 - root.shrink)
        readonly property real bodyW: root.mix(win.dropD * (1 - 0.30 * win.speed + 0.55 * win.squash), win.cardW, win.openK)
        readonly property real bodyH: root.mix(win.dropD * (1 + 1.1 * win.speed - 0.40 * win.squash), win.cardH, win.openK)

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: root.close()
            Keys.onSpacePressed: root.next()
            Keys.onRightPressed: root.next()
            Keys.onReturnPressed: root.next()
        }

        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
        }

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: 0.58 * root.veilIn * (1 - root.ease(root.out, 0.25, 1.0))
        }

        Rectangle {
            readonly property real k: root.out > 0
                ? root.ease(root.out, 0.55, 0.85) * (1 - root.ease(root.out, 0.9, 1.0))
                : 1 - root.ease(root.ms, 120, 520)
            visible: root.showing && k > 0.01
            x: win.srcX - width / 2
            y: win.srcY
            width: 3 * k
            height: Math.max(0, win.dropY - win.srcY - win.bodyH / 2 + 2)
            radius: width / 2
            color: Colors.accent
            opacity: 0.8 * k
        }

        Repeater {
            model: 2
            Rectangle {
                required property int index
                readonly property real t: index === 0 ? root.ring1 : root.ring2
                visible: t > 0.001 && t < 0.999
                width: 60 + (index === 0 ? 760 : 1100) * t
                height: width * 0.62
                x: win.cx - width / 2
                y: win.cy - height / 2
                radius: height / 2
                color: "transparent"
                border.width: 1.5
                border.color: Colors.alpha(Colors.accent, (index === 0 ? 0.55 : 0.30) * (1 - t))
            }
        }

        Repeater {
            model: 2
            Rectangle {
                required property int index
                readonly property real t: Math.max(0, Math.min(1, root.dropT * 1.15 - index * 0.15))
                readonly property real e: 1 - Math.pow(1 - t, 3)
                visible: root.showing && t > 0.001 && t < 0.999
                width: win.cardW + (index === 0 ? 1400 : 2000) * e
                height: win.cardH + (index === 0 ? 900 : 1300) * e
                x: win.cx - width / 2
                y: win.cy - height / 2
                radius: Math.min(width, height) / 2
                color: "transparent"
                border.width: 2 - index * 0.6
                border.color: Colors.alpha(Colors.accent, (index === 0 ? 0.6 : 0.35) * (1 - t))
            }
        }

        Item {
            id: cava
            readonly property int n: root.specBands
            readonly property real barW: 9
            readonly property real gap: 5
            readonly property real maxH: Math.min(170, win.height * 0.16)
            property real k: root.showing && root.cueMode && root.songStarted && !root.cueDone && root.out === 0 ? 1 : 0
            Behavior on k {
                NumberAnimation { duration: 900; easing.type: Easing.InOutSine }
            }
            visible: cava.n > 0 && cava.k > 0.002
            width: cava.n * 2 * (cava.barW + cava.gap) - cava.gap
            height: cava.maxH + 20
            x: win.cx - width / 2
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18
            opacity: cava.k * root.veilIn
            layer.enabled: cava.visible
            layer.effect: MultiEffect {
                autoPaddingEnabled: true
                shadowEnabled: true
                shadowColor: Colors.alpha(Colors.accent, 0.9)
                shadowBlur: 0.9
                shadowVerticalOffset: 0
                shadowHorizontalOffset: 0
                blurMax: 40
            }

            Repeater {
                model: cava.n * 2
                Rectangle {
                    required property int index
                    readonly property int band: index < cava.n ? cava.n - 1 - index : index - cava.n
                    readonly property real v: root.level(band)
                    readonly property real edge: 1 - 0.35 * Math.pow(band / Math.max(1, cava.n - 1), 2)
                    x: index * (cava.barW + cava.gap)
                    width: cava.barW
                    height: cava.barW + (cava.maxH - cava.barW) * v * edge * (0.85 + 0.15 * root.beatK)
                    anchors.bottom: parent.bottom
                    radius: cava.barW / 2
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Colors.lightTone }
                        GradientStop { position: 0.35; color: Colors.accent }
                        GradientStop { position: 1.0; color: Colors.alpha(Colors.accentAlt, 0.55) }
                    }
                }
            }
        }

        RectangularShadow {
            x: win.cx - width / 2
            y: win.cy - height / 2
            width: win.bodyW + 140
            height: win.bodyH + 120
            radius: height / 2
            blur: 120
            color: Colors.alpha(Colors.accent, (0.20 * breath.v + 0.22 * root.beatK + 0.35 * root.dropK)
                                               * root.grow * (1 - root.shrink))
            QtObject {
                id: breath
                property real v: 1
                SequentialAnimation on v {
                    running: root.showing
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.6; duration: 3200; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1.0; duration: 3200; easing.type: Easing.InOutSine }
                }
            }
        }

        Item {
            id: card
            x: win.cx - width / 2
            y: win.dropY - height / 2
            width: win.bodyW
            height: win.bodyH
            visible: root.showing && root.ms > 0
            opacity: 1 - root.ease(root.out, 0.92, 1.0)

            HoverHandler { id: cardHover }
            MouseArea {
                anchors.fill: parent
                onClicked: root.next()
            }

            RectangularShadow {
                anchors.fill: parent
                radius: Math.min(width, height) / 2 * (1 - win.openK) + 36 * win.openK
                blur: 30
                spread: 1
                color: Colors.alpha(Colors.accent, 0.55 - 0.35 * win.openK)
            }

            Rectangle {
                id: shell
                anchors.fill: parent
                radius: Math.min(width, height) / 2 * (1 - win.openK) + 36 * win.openK
                color: Qt.tint(Colors.accent, Qt.rgba(0.04, 0.04, 0.05, win.openK * 0.94))
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, (0.10 + 0.16 * root.beatK) * win.openK)
                clip: true

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Colors.lightTone
                    opacity: 0.16 * root.dropK * win.openK
                    visible: opacity > 0.003
                }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.10) }
                        GradientStop { position: 0.45; color: Qt.rgba(1, 1, 1, 0.0) }
                    }
                }

                Rectangle {
                    readonly property real t: root.ease(root.ms, 1500, 2500)
                    visible: t > 0.001 && t < 0.999
                    width: 140
                    height: parent.height * 2
                    rotation: 22
                    x: -width + (parent.width + width * 2) * t
                    y: -parent.height / 2
                    opacity: Math.sin(Math.PI * t) * 0.9
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                        GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0.07) }
                        GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
                    }
                }

                Item {
                    anchors.fill: parent
                    opacity: 1 - root.ease(root.out, 0, 0.25)
                    visible: root.headIn > 0.001

                    Column {
                        id: head
                        anchors.top: parent.top
                        anchors.topMargin: 34
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 4
                        readonly property real k: Math.min(root.headIn, root.relK)
                        opacity: head.k
                        scale: 0.94 + 0.06 * head.k
                        layer.enabled: head.k < 0.999
                        layer.effect: MultiEffect {
                            autoPaddingEnabled: true
                            blurEnabled: true
                            blurMax: 24
                            blur: 1 - head.k
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "ROSA"
                                + (root.relMeta.date ? "  ·  " + Qt.formatDate(new Date(root.relMeta.date + "T12:00:00"), "d MMMM").toUpperCase() : "")
                                + (WhatsNew.releases.length > 1 ? "  ·  " + (root.relShown + 1) + "/" + WhatsNew.releases.length : "")
                            color: Colors.alpha(Colors.accent, 0.9)
                            font.family: Fonts.mono
                            font.pixelSize: Fonts.tiny
                            font.weight: Font.DemiBold
                            font.letterSpacing: 4 + 6 * (1 - root.headIn)
                        }
                        TextMetrics {
                            id: titleM
                            text: titleTx.text
                            font.family: Fonts.display
                            font.pixelSize: 34
                            font.weight: Font.Light
                            font.letterSpacing: 0.4
                        }
                        Text {
                            id: titleTx
                            readonly property real avail: win.cardW - 72
                            readonly property bool fits: titleM.advanceWidth <= avail
                            readonly property real extra: Math.max(0, height - 46)
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(implicitWidth, avail)
                            horizontalAlignment: Text.AlignHCenter
                            text: root.relMeta.title || I18n.t("fresh.title")
                            color: "white"
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            lineHeight: 1.05
                            font.family: Fonts.display
                            font.pixelSize: fits ? 34 : 27
                            font.weight: Font.Light
                            font.letterSpacing: 0.4 + 5 * (1 - root.headIn)
                        }
                    }

                    Item {
                        id: clip
                        anchors.top: head.bottom
                        anchors.topMargin: 24
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 640
                        height: 360
                        visible: win.vidK > 0.01
                        opacity: Math.pow(win.vidK, 4) * root.bodyIn
                        scale: 0.94 + 0.06 * win.vidK

                        property int front: 0
                        readonly property var layers: [la, lb]
                        readonly property string want: root.showing ? (root.cur.video || "") : ""
                        readonly property string upcoming: {
                            const n = WhatsNew.items[root.slot + 1];
                            return root.showing && n && n.video ? n.video : "";
                        }
                        onWantChanged: Qt.callLater(clip.sync)
                        onUpcomingChanged: Qt.callLater(clip.preload)

                        function sync() {
                            if (!root.showing) {
                                fadeIn.stop();
                                la.drop();
                                lb.drop();
                                return;
                            }
                            if (clip.want === "") {
                                clip.preload();
                                return;
                            }
                            const F = clip.layers[clip.front];
                            if (F.src === clip.want)
                                return;
                            const B = clip.layers[1 - clip.front];
                            fadeIn.stop();
                            if (B.src !== clip.want)
                                B.load(clip.want, false);
                            else
                                B.go();
                            clip.front = 1 - clip.front;
                            if (B.hasFrame)
                                clip.reveal(B);
                        }
                        function reveal(L) {
                            if (L !== clip.layers[clip.front] || fadeIn.running && fadeIn.target === L)
                                return;
                            L.k = 0;
                            fadeIn.target = L;
                            fadeIn.restart();
                        }
                        function preload() {
                            if (!root.showing || fadeIn.running || clip.upcoming === "")
                                return;
                            const B = clip.layers[1 - clip.front];
                            if (B.src !== clip.upcoming && clip.layers[clip.front].src !== clip.upcoming)
                                B.load(clip.upcoming, true);
                        }

                        NumberAnimation {
                            id: fadeIn
                            property: "k"
                            from: 0; to: 1; duration: 700
                            easing.type: Easing.InOutSine
                            onFinished: {
                                clip.layers[1 - clip.front].drop();
                                clip.preload();
                            }
                        }

                        component ClipLayer: Item {
                            id: lay
                            anchors.fill: parent
                            property Item mask
                            property string src: ""
                            property bool hasFrame: false
                            property bool armed: false
                            property real k: 0
                            signal ready()
                            opacity: lay.k
                            function load(s, hold) {
                                mp.stop();
                                lay.k = 0;
                                lay.hasFrame = false;
                                lay.armed = hold;
                                lay.src = s;
                            }
                            function go() {
                                lay.armed = false;
                                mp.play();
                            }
                            function drop() {
                                mp.stop();
                                lay.armed = false;
                                lay.k = 0;
                                lay.hasFrame = false;
                                lay.src = "";
                            }
                            MediaPlayer {
                                id: mp
                                source: lay.src
                                loops: MediaPlayer.Infinite
                                videoOutput: vo
                                onSourceChanged: if (source != "") play()
                            }
                            VideoOutput {
                                id: vo
                                anchors.fill: parent
                                fillMode: VideoOutput.PreserveAspectCrop
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    maskEnabled: true
                                    maskSource: lay.mask
                                }
                            }
                            Connections {
                                target: vo.videoSink
                                function onVideoFrameChanged() {
                                    if (lay.hasFrame || lay.src === "")
                                        return;
                                    lay.hasFrame = true;
                                    if (lay.armed)
                                        mp.pause();
                                    lay.ready();
                                }
                            }
                        }

                        ClipLayer { id: la; mask: clipMask; z: clip.front === 0 ? 1 : 0; onReady: clip.reveal(la) }
                        ClipLayer { id: lb; mask: clipMask; z: clip.front === 1 ? 1 : 0; onReady: clip.reveal(lb) }

                        Rectangle {
                            id: clipMask
                            anchors.fill: parent
                            radius: 18
                            color: "black"
                            visible: false
                            layer.enabled: true
                        }

                        Rectangle {
                            anchors.fill: parent
                            z: 2
                            radius: 18
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.12)
                        }
                    }

                    Item {
                        id: stage
                        anchors.top: head.bottom
                        anchors.topMargin: 26 + (360 + 6) * win.vidK
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 80
                        height: 110 + stage.extra
                        opacity: root.bodyIn

                        readonly property real extra: Math.max(0, stage.tallest + 24 - 110)
                        readonly property real tallest: {
                            let m = 0;
                            for (let i = 0; i < meas.count; i++) {
                                const it = meas.itemAt(i);
                                if (it) m = Math.max(m, it.height);
                            }
                            return m;
                        }
                        Repeater {
                            id: meas
                            model: WhatsNew.items
                            Text {
                                required property var modelData
                                visible: false
                                width: stage.width - 86
                                text: modelData.t || ""
                                wrapMode: Text.WordWrap
                                maximumLineCount: 6
                                font.family: Fonts.display
                                font.pixelSize: Fonts.larger
                                lineHeight: 1.12
                            }
                        }

                        readonly property var cur: root.cur
                        readonly property real inK: root.ease(root.itemT * root.itemMs, 0, 650)
                        readonly property real outK: root.slot + 1 < root.count
                            ? root.ease(root.itemT * root.itemMs, root.itemMs - 480, root.itemMs) : 0
                        readonly property real k: stage.inK * (1 - stage.outK)

                        Row {
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 14 * (1 - stage.inK) - 12 * stage.outK
                            spacing: 22
                            opacity: stage.k
                            layer.enabled: stage.k < 0.999
                            layer.effect: MultiEffect {
                                autoPaddingEnabled: true
                                blurEnabled: true
                                blurMax: 20
                                blur: 1 - stage.k
                            }

                            Item {
                                width: 64
                                height: 64
                                anchors.verticalCenter: parent.verticalCenter

                                Rectangle {
                                    anchors.fill: parent
                                    radius: 32
                                    color: Colors.alpha(Colors.accent, 0.16)
                                    border.width: 1
                                    border.color: Colors.alpha(Colors.accent, 0.35)
                                    scale: 0.96 + 0.06 * breath.v
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: stage.cur.g
                                    color: Colors.accent
                                    font.family: Fonts.mono
                                    font.pixelSize: 28
                                }
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.min(implicitWidth, stage.width - 86)
                                text: stage.cur.t
                                wrapMode: Text.WordWrap
                                maximumLineCount: 6
                                elide: Text.ElideRight
                                color: Qt.rgba(1, 1, 1, 0.92)
                                font.family: Fonts.display
                                font.pixelSize: Fonts.larger
                                lineHeight: 1.12
                            }
                        }
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 26
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 28
                        visible: root.cueMode && !!root.cueMap.credit
                        text: "♪  " + (root.cueMap && root.cueMap.credit ? root.cueMap.credit : "")
                        color: Qt.rgba(1, 1, 1, 0.38)
                        font.family: Fonts.display
                        font.pixelSize: Fonts.small
                        opacity: root.bodyIn
                    }

                    Row {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 26
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 14
                        opacity: root.bodyIn * (root.count > 1 ? 1 : 0)

                        Wavy {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 180
                            height: 12
                            value: root.itemT
                            animate: false
                            wavy: root.showing && !win.hovered
                            thickness: 2.5
                            waveAmp: 2
                            waveLength: 18
                            color: Colors.accent
                            trackColor: Qt.rgba(1, 1, 1, 0.12)
                        }
                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: (root.slot + 1) + " / " + root.count
                            color: Qt.rgba(1, 1, 1, 0.5)
                            font.family: Fonts.mono
                            font.features: { "tnum": 1 }
                            font.pixelSize: Fonts.small
                        }
                    }
                }
            }
        }
    }
}
