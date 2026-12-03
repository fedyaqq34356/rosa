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

    function start() {
        if (root.showing || !root.count)
            return;
        root.ms = 0;
        root.out = 0;
        root.slot = 0;
        root.itemT = 0;
        root.showing = true;
        IslandBus.watch += 1;
        Sfx.swoosh();
        intro.restart();
        findMusic.running = true;
    }

    function next() {
        if (outro.running)
            return;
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
        command: ["sh", "-c", "for e in mp3 ogg opus m4a flac; do f=\"${XDG_CONFIG_HOME:-$HOME/.config}/rosa/whatsnew.$e\"; [ -f \"$f\" ] && { echo \"$f\"; break; }; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = this.text.trim();
                const src = f ? "file://" + f : WhatsNew.music;
                if (!src || !root.showing || !Prefs.sfxEnabled) return;
                music.source = src;
                music.play();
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
        running: WhatsNew.pending && !root.showing && !Stage.gaming
        onTriggered: root.start()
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
        readonly property real cardH: 320 + 382 * win.vidK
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

        RectangularShadow {
            x: win.cx - width / 2
            y: win.cy - height / 2
            width: win.bodyW + 140
            height: win.bodyH + 120
            radius: height / 2
            blur: 120
            color: Colors.alpha(Colors.accent, 0.20 * root.grow * (1 - root.shrink) * breath.v)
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
                border.color: Qt.rgba(1, 1, 1, 0.10 * win.openK)
                clip: true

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
                        opacity: root.headIn
                        scale: 0.94 + 0.06 * root.headIn
                        layer.enabled: root.headIn < 0.999
                        layer.effect: MultiEffect {
                            autoPaddingEnabled: true
                            blurEnabled: true
                            blurMax: 24
                            blur: 1 - root.headIn
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "ROSA" + (WhatsNew.date ? "  ·  " + Qt.formatDate(new Date(WhatsNew.date + "T12:00:00"), "d MMMM").toUpperCase() : "")
                            color: Colors.alpha(Colors.accent, 0.9)
                            font.family: Fonts.mono
                            font.pixelSize: Fonts.tiny
                            font.weight: Font.DemiBold
                            font.letterSpacing: 4 + 6 * (1 - root.headIn)
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: WhatsNew.title || I18n.t("fresh.title")
                            color: "white"
                            font.family: Fonts.display
                            font.pixelSize: 34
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
                        opacity: Math.pow(win.vidK, 4) * root.bodyIn * (frame.hasFrame && root.vid ? 1 : 0)
                        scale: 0.94 + 0.06 * win.vidK
                        Behavior on opacity {
                            NumberAnimation { duration: 600; easing.type: Easing.OutCubic }
                        }

                        property string shown: ""
                        readonly property string want: root.showing && root.ms >= 1800 ? (root.cur.video || "") : ""
                        onWantChanged: {
                            if (clip.want !== "")
                                Qt.callLater(() => { clip.shown = clip.want; frame.hasFrame = false; });
                            else if (!root.showing)
                                clip.shown = "";
                        }

                        MediaPlayer {
                            id: player
                            source: clip.shown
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
                                maskSource: clipMask
                            }
                        }

                        QtObject {
                            id: frame
                            property bool hasFrame: false
                        }
                        Connections {
                            target: vo.videoSink
                            function onVideoFrameChanged() {
                                if (!frame.hasFrame) frame.hasFrame = true;
                            }
                        }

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
                        height: 110
                        opacity: root.bodyIn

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
                                maximumLineCount: 3
                                elide: Text.ElideRight
                                color: Qt.rgba(1, 1, 1, 0.92)
                                font.family: Fonts.display
                                font.pixelSize: Fonts.larger
                                lineHeight: 1.12
                            }
                        }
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
