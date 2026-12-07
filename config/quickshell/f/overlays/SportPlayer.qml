import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property var screenOverride: null
    property bool preview: false

    readonly property bool want: root.preview || Modes.active === "sport"
    readonly property bool subs: Modes.get("sport", "subs") !== "off"
    readonly property bool lyricsOn: root.subs && Lyrics.has

    readonly property var views: ["cover", "vinyl", "orbit", "stage", "poster", "aura", "bars", "timer"]
    readonly property var viewGlyphs: ["󰋩", "󰀥", "󰐷", "󰨖", "󰥶", "󰖙", "󰄨", "󰔛"]
    readonly property int view: Math.max(0, Math.min(7, parseInt(Modes.get("sport", "view")) || 0))

    function setView(i) {
        const v = ((i % 8) + 8) % 8;
        if (v !== root.view)
            Modes.setKnob("sport", "view", "" + v);
    }

    property real reveal: 0
    property bool leaving: false
    property bool ready: false
    onWantChanged: root.go()
    Component.onCompleted: { root.go(); Qt.callLater(() => root.ready = true); }

    function go() {
        enterAnim.stop();
        leaveAnim.stop();
        if (root.want) {
            root.leaving = false;
            root.scr = Focus.screen;
            root.grabbed = true;
            root.startedAt = Date.now();
            root.awake = true;
            idle.restart();
            enterAnim.from = root.reveal;
            enterAnim.start();
        } else if (root.reveal > 0) {
            root.leaving = true;
            leaveAnim.from = root.reveal;
            leaveAnim.start();
        }
    }

    NumberAnimation {
        id: enterAnim
        target: root; property: "reveal"
        to: 1; duration: 1600
    }
    NumberAnimation {
        id: leaveAnim
        target: root; property: "reveal"
        to: 0; duration: 760
        onFinished: root.leaving = false
    }

    function seg(a, b) {
        const t = Math.max(0, Math.min(1, (root.reveal - a) / (b - a)));
        return root.leaving ? t * t * (3 - 2 * t) : 1 - Math.pow(1 - t, 4);
    }

    function exit() {
        if (root.preview)
            return;
        Modes.off();
    }

    function toggleSubs() {
        Modes.setKnob("sport", "subs", root.subs ? "off" : "on");
    }

    property double startedAt: Date.now()
    property double now: Date.now()
    Timer {
        interval: 1000; repeat: true
        running: root.want
        triggeredOnStart: true
        onTriggered: root.now = Date.now()
    }

    function span(ms) {
        const t = Math.max(0, Math.floor(ms / 1000));
        const h = Math.floor(t / 3600), m = Math.floor(t / 60) % 60, s = t % 60;
        const p = (n) => n < 10 ? "0" + n : "" + n;
        return (h > 0 ? h + ":" + p(m) : p(m)) + ":" + p(s);
    }

    property bool awake: true
    Timer {
        id: idle
        interval: 3200
        onTriggered: if (Media.playing) root.awake = false
    }
    function poke() {
        root.awake = true;
        idle.restart();
    }

    property bool mouse: false
    property bool overTop: false
    Timer {
        id: mouseIdle
        interval: 2600
        onTriggered: if (!root.overTop) root.mouse = false
    }
    function wake() {
        root.mouse = true;
        mouseIdle.restart();
        root.poke();
    }

    property bool holding: false
    readonly property bool needHold: root.want && !root.preview
    onNeedHoldChanged: root.hold()
    function hold() {
        if (root.needHold === root.holding)
            return;
        root.holding = root.needHold;
        if (root.holding) {
            Cava.hold();
            Lyrics.watchers++;
        } else {
            Cava.release();
            Lyrics.watchers = Math.max(0, Lyrics.watchers - 1);
        }
    }
    Component.onDestruction: if (root.holding) { Cava.release(); Lyrics.watchers = Math.max(0, Lyrics.watchers - 1); }

    property real pos: 0
    FrameAnimation {
        running: root.want && root.lyricsOn && Media.playing
        onTriggered: root.pos = Lyrics.now()
    }

    ArtTint { id: tint; fallback: Colors.accent }
    readonly property color hue: tint.color

    property var scr: null

    readonly property string cleanTitle: {
        const t = Media.title.replace(/\s*[\(\[][^\)\]]*[\)\]]/g, "").replace(/\s+-\s+.*$/, "").trim();
        return t !== "" ? t : Media.title;
    }
    readonly property string feat: {
        const m = Media.title.match(/[\(\[]\s*(?:feat\.?|ft\.?|with)\s+([^\)\]]+)[\)\]]/i);
        return m ? m[1].trim() : "";
    }
    readonly property string byline: root.feat !== "" ? Media.artist + "  ·  " + root.feat : Media.artist

    property bool grabbed: true
    HyprlandFocusGrab {
        active: root.want && root.grabbed && !root.screenOverride
        windows: winL.item ? [winL.item] : []
        onCleared: root.grabbed = false
    }

    component LyricList: Item {
        id: ll
        property real px: 46
        property bool centered: false
        property var fade: [1, 0.46, 0.26, 0.12]
        property real anchorAt: 0.40
        property real gap: 26
        property real s: 1
        clip: true

        ListView {
            id: lv
            anchors.fill: parent
            model: Lyrics.lines
            interactive: false
            spacing: ll.gap
            currentIndex: Math.max(0, Lyrics.index)
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: ll.height * ll.anchorAt
            preferredHighlightEnd: ll.height * ll.anchorAt
            highlightMoveDuration: 900
            highlightMoveVelocity: -1
            highlightFollowsCurrentItem: true
            cacheBuffer: 600

            delegate: Item {
                id: row
                required property var modelData
                required property int index
                readonly property bool active: index === Lyrics.index
                readonly property int dist: Math.abs(index - Math.max(0, Lyrics.index))
                width: lv.width
                height: flow.childrenRect.height

                opacity: active ? 1 : (ll.fade[Math.min(ll.fade.length - 1, Math.max(1, dist))] || 0)
                scale: active ? 1 : 0.9
                transformOrigin: ll.centered ? Item.Center : Item.Left
                Behavior on opacity { NumberAnimation { duration: 800; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 1000; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }

                layer.enabled: !active && dist > 0 && opacity > 0.02
                layer.effect: MultiEffect { blurEnabled: true; blur: Math.min(1, row.dist * 0.3); blurMax: 18 }

                Flow {
                    id: flow
                    width: parent.width
                    x: ll.centered ? Math.max(0, (parent.width - childrenRect.width) / 2) : 0
                    spacing: ll.px * 0.28

                    Repeater {
                        model: row.modelData.words

                        Item {
                            id: word
                            required property var modelData
                            readonly property real fill: !row.active ? (row.index < Lyrics.index ? 1 : 0)
                                : Math.max(0, Math.min(1, (root.pos - modelData.t) / Math.max(0.05, modelData.e - modelData.t)))
                            width: dim.implicitWidth
                            height: dim.implicitHeight

                            Item {
                            width: word.width
                            height: word.height
                            y: row.active ? -Math.sin(word.fill * Math.PI) * ll.px * 0.08 : 0
                            scale: row.active ? 1 + Math.sin(word.fill * Math.PI) * 0.04 : 1

                            Text {
                                id: dim
                                text: word.modelData.text
                                color: Qt.rgba(1, 1, 1, row.active ? 0.32 : 0.9)
                                font.family: Fonts.display
                                font.pixelSize: ll.px
                                font.weight: Font.Bold
                            }

                            Item {
                                visible: row.active
                                width: dim.width * word.fill
                                height: dim.height
                                clip: true
                                Text {
                                    text: word.modelData.text
                                    color: "white"
                                    font: dim.font
                                    layer.enabled: word.fill > 0 && word.fill < 1
                                    layer.effect: MultiEffect {
                                        shadowEnabled: true
                                        shadowColor: Qt.rgba(root.hue.r, root.hue.g, root.hue.b, 0.95)
                                        shadowBlur: 0.7
                                        shadowHorizontalOffset: 0
                                        shadowVerticalOffset: 0
                                    }
                                }
                            }
                            }
                        }
                    }
                }
            }
        }

        Row {
            x: ll.centered ? (ll.width - width) / 2 : 0
            y: ll.fade.length > 1 && ll.fade[1] > 0 ? ll.height * ll.anchorAt - ll.px * 1.1 : ll.height * ll.anchorAt + ll.px * 0.3
            spacing: ll.px * 0.3
            visible: opacity > 0.01
            opacity: Lyrics.index < 0 && Media.playing ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 600 } }

            Repeater {
                model: 3
                Rectangle {
                    id: dot
                    required property int index
                    width: ll.px * 0.3; height: width; radius: width / 2
                    color: "white"
                    property real b: 0
                    SequentialAnimation on b {
                        loops: Animation.Infinite
                        running: ll.visible && Lyrics.index < 0
                        PauseAnimation { duration: dot.index * 220 }
                        NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                        NumberAnimation { to: 0; duration: 700; easing.type: Easing.InOutSine }
                        PauseAnimation { duration: (2 - dot.index) * 220 }
                    }
                    opacity: 0.3 + 0.7 * b
                    scale: 0.8 + 0.35 * b
                }
            }
        }
    }

    component Swap: Item {
        id: sw
        property string text: ""
        property string shown: ""
        property color color: "white"
        property real size: 20
        property int weight: Font.Normal
        property string family: Fonts.display
        property real spacing: 0
        property int align: Text.AlignHCenter
        property int lines: 1
        property real out: 0
        implicitHeight: label.implicitHeight
        height: implicitHeight
        Component.onCompleted: sw.shown = sw.text
        onTextChanged: swapOut.restart()

        SequentialAnimation {
            id: swapOut
            NumberAnimation { target: sw; property: "out"; to: 1; duration: 260; easing.type: Easing.InCubic }
            ScriptAction { script: sw.shown = sw.text }
            NumberAnimation { target: sw; property: "out"; to: 0; duration: 760; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo }
        }

        Text {
            id: label
            width: parent.width
            text: sw.shown
            color: sw.color
            font.family: sw.family
            font.pixelSize: sw.size
            font.weight: sw.weight
            font.letterSpacing: sw.spacing + sw.out * 6
            horizontalAlignment: sw.align
            elide: Text.ElideRight
            wrapMode: sw.lines > 1 ? Text.WordWrap : Text.NoWrap
            maximumLineCount: sw.lines
            lineHeight: sw.lines > 1 ? 0.92 : 1
            opacity: 1 - sw.out
            transform: Translate { y: sw.out * 18 }
            layer.enabled: sw.out > 0.01
            layer.effect: MultiEffect { blurEnabled: true; blur: sw.out; blurMax: 24 }
        }
    }

    Loader {
        id: winL
        active: root.ready && (root.want || root.reveal > 0.001)
            && (!root.preview || !!root.screenOverride)
        property bool safe: false
        onLoaded: {
            const w = winL.item;
            winL.safe = !root.preview || (!!w && !!w.screen && !!root.screenOverride
                                          && w.screen.name === root.screenOverride.name);
            if (root.preview)
                console.log("SPORT screen", w && w.screen ? w.screen.name : "none", "safe", winL.safe);
        }
        onActiveChanged: if (!winL.active) winL.safe = false

        sourceComponent: Component {
            PanelWindow {
                id: win
                visible: winL.safe
                WlrLayershell.namespace: "qs-sport"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: root.want && !root.screenOverride
                    ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
                screen: root.screenOverride || root.scr || Focus.screen
                anchors { top: true; bottom: true; left: true; right: true }
                exclusiveZone: -1
                color: "transparent"

                Item {
                    id: stage
                    anchors.fill: parent
                    focus: true
                    Component.onCompleted: Qt.callLater(() => stage.forceActiveFocus())

                    readonly property real s: Math.min(width / 1920, height / 1080)
                    readonly property real ww: width
                    readonly property real hh: height

                    Keys.onEscapePressed: root.exit()
                    Keys.onSpacePressed: { root.poke(); Media.toggle(); }
                    Keys.onLeftPressed: { root.poke(); if (Media.hasPosition) Media.seekTo((Media.player.position - 5) / Media.player.length); }
                    Keys.onRightPressed: { root.poke(); if (Media.hasPosition) Media.seekTo((Media.player.position + 5) / Media.player.length); }
                    Keys.onPressed: (e) => {
                        root.poke();
                        if (e.key === Qt.Key_C || e.key === Qt.Key_S) { root.toggleSubs(); e.accepted = true; }
                        else if (e.key === Qt.Key_V || e.key === Qt.Key_Tab) { root.setView(root.view + 1); e.accepted = true; }
                        else if (e.key >= Qt.Key_1 && e.key <= Qt.Key_8) { root.setView(e.key - Qt.Key_1); e.accepted = true; }
                        else if (e.key === Qt.Key_N) { Media.next(); e.accepted = true; }
                        else if (e.key === Qt.Key_P) { Media.previous(); e.accepted = true; }
                    }

                    property real mx: 0.5
                    property real my: 0.5
                    Behavior on mx { NumberAnimation { duration: 1400; easing.type: Easing.OutCubic } }
                    Behavior on my { NumberAnimation { duration: 1400; easing.type: Easing.OutCubic } }

                    readonly property int v: root.view === 3 && !root.lyricsOn ? 0 : root.view

                    component Amt: Item {
                        visible: false
                        property bool on: false
                        property bool soft: false
                        property real value: on ? 1 : 0
                        Behavior on value {
                            SequentialAnimation {
                                PauseAnimation { duration: soft && on ? 650 : 0 }
                                NumberAnimation { duration: soft ? 1500 : 1200; easing.type: Easing.Bezier; easing.bezierCurve: soft ? [0.3, 0.0, 0.2, 1.0, 1, 1] : Motion.expo }
                            }
                        }
                    }
                    Amt { id: aCover; on: stage.v === 0 }
                    Amt { id: aVinyl; on: stage.v === 1 }
                    Amt { id: aOrbit; on: stage.v === 2 }
                    Amt { id: aStage; on: stage.v === 3 }
                    Amt { id: aSide; soft: stage.soft; on: stage.v === 0 && stage.lyr }
                    Amt { id: aSub; soft: stage.soft; on: [1, 2, 6, 7].indexOf(stage.v) >= 0 && stage.lyr }
                    Amt { id: aPoster; on: stage.v === 4 }
                    Amt { id: aAura; on: stage.v === 5 }
                    Amt { id: aBars; on: stage.v === 6 }
                    Amt { id: aTimer; on: stage.v === 7 }
                    readonly property real solo: Math.min(1, aStage.value + aPoster.value + aAura.value + aTimer.value)

                    readonly property real diskSize: hh * 0.46
                    readonly property real tSize: [
                        stage.lyr ? hh * 0.36 : hh * 0.44,
                        diskSize * 0.40,
                        hh * 0.27,
                        hh * 0.105,
                        hh * 0.70,
                        Math.max(ww, hh) * 1.05,
                        hh * 0.15,
                        hh * 0.105
                    ][v]
                    readonly property real tCx: [
                        stage.lyr ? ww * 0.27 : ww * 0.5,
                        ww * 0.5,
                        ww * 0.5,
                        64 * s + hh * 0.0525,
                        ww * 0.06 + hh * 0.35,
                        ww * 0.5,
                        ww * 0.5,
                        64 * s + hh * 0.0525
                    ][v]
                    readonly property real tCy: [
                        stage.lyr ? hh * 0.43 : hh * 0.40,
                        hh * 0.35,
                        hh * 0.36,
                        hh - 64 * s - hh * 0.0525,
                        hh * 0.46,
                        hh * 0.5,
                        hh * 0.19,
                        hh - 64 * s - hh * 0.0525
                    ][v]
                    readonly property real tRound: v === 1 || v === 2 || v === 6 ? 1 : 0

                    property bool soft: false
                    property bool lyr: false
                    Timer {
                        id: softT
                        interval: 2400
                        onTriggered: stage.soft = false
                        Component.onCompleted: stage.lyr = root.lyricsOn
                    }
                    Connections {
                        target: root
                        function onLyricsOnChanged() { stage.soft = true; softT.restart(); stage.lyr = root.lyricsOn; }
                    }
                    property real cSize: tSize
                    property real cCx: tCx
                    property real cCy: tCy
                    property real cRound: tRound
                    Behavior on cSize { NumberAnimation { duration: stage.soft ? 1600 : 1300; easing.type: Easing.Bezier; easing.bezierCurve: stage.soft ? [0.4, 0.0, 0.15, 1.0, 1, 1] : Motion.expo } }
                    Behavior on cCx { NumberAnimation { duration: stage.soft ? 1600 : 1300; easing.type: Easing.Bezier; easing.bezierCurve: stage.soft ? [0.4, 0.0, 0.15, 1.0, 1, 1] : Motion.expo } }
                    Behavior on cCy { NumberAnimation { duration: stage.soft ? 1600 : 1300; easing.type: Easing.Bezier; easing.bezierCurve: stage.soft ? [0.4, 0.0, 0.15, 1.0, 1, 1] : Motion.expo } }
                    Behavior on cRound { NumberAnimation { duration: 1100; easing.type: Easing.InOutCubic } }

                    readonly property real objR: Math.max(cSize / 2, aVinyl.value * diskSize / 2,
                                                         aOrbit.value * (cSize / 2 + 70 * s))

                    property real spin: 0
                    NumberAnimation on spin {
                        id: spinAnim
                        from: 0; to: 360
                        duration: 5200
                        loops: Animation.Infinite
                        running: win.visible && aVinyl.value > 0.001 && !Stage.gaming
                        paused: spinAnim.running && !Media.playing
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton
                        cursorShape: root.awake ? Qt.ArrowCursor : Qt.BlankCursor
                        onPositionChanged: (m) => {
                            stage.mx = m.x / width;
                            stage.my = m.y / height;
                            root.wake();
                        }
                        onPressed: { root.grabbed = true; stage.forceActiveFocus(); root.poke(); }
                        onDoubleClicked: Media.toggle()
                        onWheel: (w) => { root.poke(); root.setView(root.view + (w.angleDelta.y < 0 ? 1 : -1)); }
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: "#000000"
                        opacity: root.seg(0, 0.35)
                    }

                    Item {
                        id: back
                        anchors.fill: parent
                        opacity: root.seg(0.05, 0.65)
                        clip: true

                        property string shownArt: ""
                        property string prevArt: ""
                        property real swap: 1
                        readonly property string wantArt: Media.art
                        onWantArtChanged: back.take()
                        Component.onCompleted: back.shownArt = back.wantArt

                        function take() {
                            if (back.wantArt === back.shownArt)
                                return;
                            back.prevArt = back.shownArt;
                            back.shownArt = back.wantArt;
                            back.swap = 0;
                            backSwap.stop();
                            if (back.shownArt === "" || backNext.status === Image.Ready)
                                backSwap.restart();
                        }

                        NumberAnimation {
                            id: backSwap
                            target: back; property: "swap"
                            to: 1; duration: 2200
                            easing.type: Easing.InOutSine
                            onFinished: back.prevArt = ""
                        }

                        property real drift: 0
                        NumberAnimation on drift {
                            from: 0; to: Math.PI * 2
                            duration: 64000
                            loops: Animation.Infinite
                            running: win.visible && !Stage.gaming
                        }

                        Item {
                            id: kb
                            width: parent.width * 1.3
                            height: parent.height * 1.3
                            x: (parent.width - width) / 2 + Math.cos(back.drift) * parent.width * 0.05 - (stage.mx - 0.5) * 40 * stage.s
                            y: (parent.height - height) / 2 + Math.sin(back.drift * 2) * parent.height * 0.04 - (stage.my - 0.5) * 30 * stage.s
                            scale: 1.0 + 0.06 * Math.sin(back.drift * 3) + aStage.value * 0.08
                            rotation: Math.sin(back.drift) * 2.5

                            Image {
                                id: backPrev
                                anchors.fill: parent
                                source: back.prevArt
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 360
                                visible: false
                            }
                            MultiEffect {
                                anchors.fill: parent
                                source: backPrev
                                visible: back.prevArt !== "" && back.swap < 0.999
                                opacity: 1 - back.swap
                                blurEnabled: true; blur: 1.0; blurMax: 64
                                saturation: 0.55; brightness: -0.12
                            }

                            Image {
                                id: backNext
                                anchors.fill: parent
                                source: back.shownArt
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 360
                                visible: false
                                onStatusChanged: if (status === Image.Ready && back.swap < 1 && !backSwap.running)
                                                     backSwap.restart()
                            }
                            MultiEffect {
                                anchors.fill: parent
                                source: backNext
                                visible: back.shownArt !== ""
                                opacity: back.swap
                                scale: 1.12 - 0.12 * back.swap
                                blurEnabled: true; blur: 1.0; blurMax: 64
                                saturation: 0.55 + aOrbit.value * 0.2; brightness: -0.12 - aStage.value * 0.08
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: root.hue
                            opacity: back.shownArt === "" ? 0.22 : 0.10
                            Behavior on color { ColorAnimation { duration: 1600 } }
                        }

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.62) }
                                GradientStop { position: 0.28; color: Qt.rgba(0, 0, 0, 0.30) }
                                GradientStop { position: 0.70; color: Qt.rgba(0, 0, 0, 0.42) }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.88) }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            opacity: aSide.value
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.10) }
                                GradientStop { position: 0.42; color: Qt.rgba(0, 0, 0, 0.0) }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.45) }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: "black"
                            opacity: aStage.value * 0.28
                        }

                        Grain { anchors.fill: parent; amount: 0.05 }
                    }

                    Item {
                        id: aura
                        anchors.fill: parent
                        opacity: aAura.value * root.seg(0.1, 0.8)
                        visible: opacity > 0.005
                        clip: true

                        Image {
                            id: auraImg
                            anchors.centerIn: parent
                            width: Math.max(parent.width, parent.height) * 1.08
                            height: width
                            source: Media.art
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            sourceSize.width: 1600
                            scale: 1.02 + 0.06 * (0.5 + 0.5 * Math.sin(back.drift * 2))
                            x: (parent.width - width) / 2 - (stage.mx - 0.5) * 50 * stage.s
                            y: (parent.height - height) / 2 - (stage.my - 0.5) * 36 * stage.s + Math.sin(back.drift) * 30 * stage.s
                        }

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.55) }
                                GradientStop { position: 0.35; color: Qt.rgba(0, 0, 0, 0.10) }
                                GradientStop { position: 0.62; color: Qt.rgba(0, 0, 0, 0.35) }
                                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.92) }
                            }
                        }
                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.6) }
                                GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 0.0) }
                            }
                        }
                        Grain { anchors.fill: parent; amount: 0.06 }
                    }

                    Item {
                        id: orbit
                        readonly property real enter: root.seg(0.2, 0.9)
                        x: stage.cCx
                        y: stage.cCy
                        opacity: aOrbit.value * orbit.enter
                        visible: opacity > 0.01
                        scale: 0.7 + 0.3 * aOrbit.value
                        readonly property int rays: 120
                        readonly property real r0: stage.cSize / 2 + 18 * stage.s

                        property real turn: 0
                        NumberAnimation on turn {
                            from: 0; to: 360; duration: 90000
                            loops: Animation.Infinite
                            running: orbit.visible && !Stage.gaming
                        }

                        Repeater {
                            model: orbit.rays
                            Item {
                                required property int index
                                rotation: index * 360 / orbit.rays + orbit.turn * 0.15
                                readonly property real level: {
                                    const src = Cava.smooth;
                                    const m = src ? src.length : 0;
                                    if (m === 0) return 0;
                                    const half = orbit.rays / 2;
                                    const p = index < half ? index / half : (orbit.rays - index) / half;
                                    const f = p * (m - 1);
                                    const a = Math.floor(f), b = Math.min(m - 1, a + 1);
                                    return src[a] + (src[b] - src[a]) * (f - a);
                                }
                                Rectangle {
                                    id: ray
                                    readonly property real lv: parent.level
                                    x: -width / 2
                                    y: -orbit.r0 - height
                                    width: 4 * stage.s
                                    height: 6 * stage.s + ray.lv * 90 * stage.s
                                    radius: width / 2
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.15 + ray.lv * 0.6) }
                                        GradientStop { position: 1.0; color: Qt.rgba(root.hue.r, root.hue.g, root.hue.b, 0.9) }
                                    }
                                }
                            }
                        }

                        Repeater {
                            model: 72
                            Rectangle {
                                required property int index
                                readonly property real a: (index / 72 * 360 - orbit.turn) * Math.PI / 180
                                readonly property real rr: orbit.r0 + 120 * stage.s
                                x: Math.cos(a) * rr - width / 2
                                y: Math.sin(a) * rr - height / 2
                                width: (index % 6 === 0 ? 5 : 2.5) * stage.s
                                height: width
                                radius: width / 2
                                color: "white"
                                opacity: index % 6 === 0 ? 0.45 : 0.18
                            }
                        }

                        Repeater {
                            id: rings
                            model: 4
                            Rectangle {
                                id: ring
                                required property int index
                                property real t: 1
                                width: (stage.cSize + 20 * stage.s) * (1 + ring.t * 0.9)
                                height: width
                                x: -width / 2
                                y: -height / 2
                                radius: width / 2
                                color: "transparent"
                                border.width: 2 * stage.s * (1 - ring.t) + 0.5
                                border.color: root.hue
                                opacity: (1 - ring.t) * 0.7
                                NumberAnimation on t { id: ringAnim; running: false; from: 0; to: 1; duration: 1400; easing.type: Easing.OutCubic }
                                function fire() { ringAnim.restart(); }
                            }
                        }
                        property int nextRing: 0
                        Connections {
                            target: Beat
                            enabled: orbit.visible
                            function onHit() {
                                const it = rings.itemAt(orbit.nextRing);
                                if (it) it.fire();
                                orbit.nextRing = (orbit.nextRing + 1) % 4;
                            }
                        }
                    }

                    Item {
                        id: vinyl
                        readonly property real enter: root.seg(0.15, 0.9)
                        width: stage.diskSize
                        height: width
                        x: stage.cCx - width / 2 + (stage.mx - 0.5) * 18 * stage.s
                        y: stage.cCy - height / 2 + (stage.my - 0.5) * 12 * stage.s
                        opacity: aVinyl.value * vinyl.enter
                        visible: opacity > 0.01
                        scale: 0.55 + 0.45 * aVinyl.value

                        RectangularShadow {
                            anchors.fill: parent
                            radius: width / 2
                            color: Qt.rgba(0, 0, 0, 0.7)
                            blur: 80 * stage.s
                            offset.y: 26 * stage.s
                        }
                        RectangularShadow {
                            anchors.fill: parent
                            anchors.margins: parent.width * 0.1
                            radius: width / 2
                            color: Qt.rgba(root.hue.r, root.hue.g, root.hue.b, 0.45)
                            blur: 140 * stage.s
                            spread: 20 * stage.s
                        }

                        Item {
                            anchors.fill: parent
                            rotation: stage.spin

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: "#09090b"
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.08)
                            }
                            Repeater {
                                model: 22
                                Rectangle {
                                    required property int index
                                    anchors.centerIn: parent
                                    width: vinyl.width * (0.96 - index * 0.025)
                                    height: width
                                    radius: width / 2
                                    color: "transparent"
                                    border.width: 1
                                    border.color: Qt.rgba(1, 1, 1, index % 3 === 0 ? 0.07 : 0.03)
                                }
                            }
                            Rectangle {
                                x: parent.width / 2 - width / 2
                                y: parent.height * 0.06
                                width: 3 * stage.s; height: parent.height * 0.08
                                radius: width / 2
                                color: Qt.rgba(1, 1, 1, 0.06)
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            rotation: 35 + (stage.mx - 0.5) * 30
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.0) }
                                GradientStop { position: 0.40; color: Qt.rgba(1, 1, 1, 0.04) }
                                GradientStop { position: 0.50; color: Qt.rgba(1, 1, 1, 0.10) }
                                GradientStop { position: 0.60; color: Qt.rgba(1, 1, 1, 0.04) }
                                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
                            }
                        }

                        Item {
                            id: arm
                            x: vinyl.width * 0.93
                            y: -vinyl.height * 0.04
                            width: 1; height: 1
                            rotation: Media.playing ? 24 : 2
                            Behavior on rotation { NumberAnimation { duration: 1200; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }

                            Rectangle {
                                x: -width / 2; y: -height / 2
                                width: 34 * stage.s; height: width; radius: width / 2
                                color: "#1c1c20"
                                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.12)
                            }
                            Rectangle {
                                x: -width / 2
                                width: 6 * stage.s
                                height: vinyl.height * 0.56
                                radius: width / 2
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: "#7c7c84" }
                                    GradientStop { position: 0.5; color: "#e4e4ea" }
                                    GradientStop { position: 1.0; color: "#6c6c74" }
                                }
                            }
                            Rectangle {
                                x: -width / 2 - 6 * stage.s
                                y: vinyl.height * 0.56 - 6 * stage.s
                                width: 22 * stage.s; height: 40 * stage.s
                                radius: 4 * stage.s
                                rotation: 18
                                color: "#d8d8de"
                            }
                        }
                    }

                    Item {
                        id: hero
                        readonly property real enter: root.seg(0.12, 0.85)
                        width: stage.cSize
                        height: stage.cSize
                        x: stage.cCx - width / 2 + (stage.mx - 0.5) * 18 * stage.s
                        y: stage.cCy - height / 2 + (1 - hero.enter) * 70 * stage.s + (stage.my - 0.5) * 12 * stage.s
                        opacity: hero.enter * (1 - aAura.value)
                        visible: opacity > 0.005
                        rotation: stage.spin * aVinyl.value
                        scale: (0.82 + 0.18 * hero.enter) * (Media.playing ? 1 : (aVinyl.value > 0.5 ? 1 : 0.94))
                               * (1 + Beat.pulse * (0.014 + aOrbit.value * 0.03))
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

                        readonly property real rad: Motion.mix(Math.min(28 * stage.s, width * 0.12), width / 2, stage.cRound)

                        transform: [
                            Rotation {
                                origin.x: hero.width / 2; origin.y: hero.height / 2
                                axis { x: 0; y: 1; z: 0 }
                                angle: ((stage.mx - 0.5) * 10 + (1 - hero.enter) * -24) * (1 - aVinyl.value)
                            },
                            Rotation {
                                origin.x: hero.width / 2; origin.y: hero.height / 2
                                axis { x: 1; y: 0; z: 0 }
                                angle: -(stage.my - 0.5) * 8 * (1 - aVinyl.value)
                            }
                        ]

                        RectangularShadow {
                            anchors.fill: parent
                            anchors.margins: parent.width * 0.06
                            radius: hero.rad
                            color: Qt.rgba(root.hue.r, root.hue.g, root.hue.b, 0.65 * (1 - aVinyl.value))
                            blur: 120 * stage.s
                            spread: 24 * stage.s
                            offset.y: 30 * stage.s
                        }
                        RectangularShadow {
                            anchors.fill: parent
                            radius: hero.rad
                            color: Qt.rgba(0, 0, 0, 0.55)
                            blur: 60 * stage.s * (1 - aStage.value * 0.6)
                            offset.y: 22 * stage.s * (1 - aVinyl.value)
                        }

                        ClippingRectangle {
                            id: coverBox
                            anchors.fill: parent
                            radius: hero.rad
                            color: Qt.rgba(0.08, 0.08, 0.09, 0.9)

                            property string cur: ""
                            property string old: ""
                            property real swap: 1
                            readonly property string wantArt: Media.art
                            onWantArtChanged: coverBox.take()
                            Component.onCompleted: coverBox.cur = coverBox.wantArt

                            function take() {
                                if (coverBox.wantArt === coverBox.cur)
                                    return;
                                coverBox.old = coverBox.cur;
                                coverBox.cur = coverBox.wantArt;
                                coverBox.swap = 0;
                                coverSwap.stop();
                                if (coverBox.cur === "" || coverNew.status === Image.Ready)
                                    coverSwap.restart();
                            }

                            NumberAnimation {
                                id: coverSwap
                                target: coverBox; property: "swap"
                                to: 1; duration: 1100
                                easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo
                                onFinished: coverBox.old = ""
                            }

                            Image {
                                anchors.fill: parent
                                source: coverBox.old
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 900
                                visible: coverBox.old !== ""
                                opacity: 1 - coverBox.swap
                                scale: 1 - 0.08 * coverBox.swap
                            }

                            Image {
                                id: coverNew
                                anchors.fill: parent
                                source: coverBox.cur
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize.width: 900
                                visible: coverBox.cur !== "" && status === Image.Ready
                                opacity: coverBox.swap
                                scale: 1.14 - 0.14 * coverBox.swap
                                onStatusChanged: if (status === Image.Ready && coverBox.swap < 1 && !coverSwap.running)
                                                     coverSwap.restart()
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: !coverNew.visible
                                text: "󰎈"
                                color: Colors.fgDim
                                opacity: 0.35
                                font.family: Fonts.glyph
                                font.pixelSize: parent.width * 0.26
                            }

                            Rectangle {
                                anchors.fill: parent
                                opacity: 1 - aVinyl.value
                                gradient: Gradient {
                                    orientation: Gradient.Horizontal
                                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.0) }
                                    GradientStop { position: 0.5 + (stage.mx - 0.5) * 0.8; color: Qt.rgba(1, 1, 1, 0.07) }
                                    GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.0) }
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: hero.rad
                                color: "transparent"
                                border.width: 1
                                border.color: Qt.rgba(1, 1, 1, 0.10)
                            }
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: Math.max(8, parent.width * 0.09)
                            height: width
                            radius: width / 2
                            color: "#0b0b0d"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.2)
                            opacity: aVinyl.value
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: root.awake ? Qt.PointingHandCursor : Qt.BlankCursor
                            onClicked: Media.toggle()
                        }

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.22
                            height: width
                            radius: width / 2
                            color: Qt.rgba(0, 0, 0, 0.42)
                            rotation: -hero.rotation
                            opacity: Media.playing || aVinyl.value > 0.5 ? 0 : 1
                            scale: Media.playing ? 1.3 : 1
                            Behavior on opacity { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 520; easing.type: Easing.OutCubic } }
                            Text {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: parent.width * 0.04
                                text: "󰐊"
                                color: "white"
                                font.family: Fonts.glyph
                                font.pixelSize: parent.width * 0.5
                            }
                        }
                    }

                    Column {
                        id: titles
                        readonly property real enter: root.seg(0.3, 1.0)
                        width: Math.max(stage.cSize * 1.5, 620 * stage.s)
                        x: stage.cCx - width / 2
                        y: stage.cCy + stage.objR + 40 * stage.s + (1 - titles.enter) * 40 * stage.s
                        opacity: titles.enter * (1 - stage.solo)
                        visible: opacity > 0.01
                        spacing: 8 * stage.s

                        Swap {
                            width: parent.width
                            text: Media.title !== "" ? root.cleanTitle : I18n.t("bar.nothingPlaying")
                            color: "white"
                            size: Motion.mix(46, 38, Math.min(1, aSide.value + aVinyl.value + aOrbit.value)) * stage.s
                            weight: Font.Bold
                            spacing: -0.5
                        }
                        Swap {
                            width: parent.width
                            text: root.byline
                            color: Qt.rgba(1, 1, 1, 0.62)
                            size: 22 * stage.s
                            weight: Font.Medium
                        }
                    }

                    Column {
                        id: mini
                        x: stage.cCx + stage.cSize / 2 + 22 * stage.s + (1 - Math.min(1, aStage.value + aTimer.value)) * 30 * stage.s
                        anchors.verticalCenter: hero.verticalCenter
                        width: stage.ww * 0.3
                        opacity: Math.min(1, aStage.value + aTimer.value)
                        visible: opacity > 0.01
                        spacing: 4 * stage.s
                        Swap {
                            width: parent.width
                            text: root.cleanTitle
                            color: "white"
                            size: 22 * stage.s
                            weight: Font.Bold
                            align: Text.AlignLeft
                        }
                        Swap {
                            width: parent.width
                            text: root.byline
                            color: Qt.rgba(1, 1, 1, 0.6)
                            size: 16 * stage.s
                            align: Text.AlignLeft
                        }
                    }

                    Loader {
                        id: sideL
                        readonly property real enter: root.seg(0.4, 1.0)
                        active: aSide.value > 0.005
                        x: stage.ww * 0.47 + (1 - aSide.value) * 260 * stage.s
                        width: stage.ww * 0.46
                        y: stage.hh * 0.08
                        height: stage.hh * 0.70
                        opacity: Math.pow(aSide.value, 3) * sideL.enter
                        sourceComponent: Component { LyricList {
                            s: stage.s
                            px: 46 * stage.s
                            gap: 26 * stage.s
                            anchorAt: 0.42
                            fade: [1, 0.46, 0.24, 0.10, 0]
                        } }
                    }

                    Loader {
                        id: bigL
                        readonly property real enter: root.seg(0.4, 1.0)
                        active: aStage.value > 0.005
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: stage.ww * 0.80
                        y: stage.hh * 0.06 + (1 - aStage.value) * 80 * stage.s
                        height: stage.hh * 0.72
                        opacity: Math.pow(aStage.value, 2) * bigL.enter
                        scale: 0.92 + 0.08 * aStage.value
                        sourceComponent: Component { LyricList {
                            s: stage.s
                            px: 84 * stage.s
                            gap: 36 * stage.s
                            centered: true
                            anchorAt: 0.38
                            fade: [1, 0.30, 0.10, 0]
                        } }
                    }

                    Loader {
                        id: subL
                        readonly property real enter: root.seg(0.5, 1.0)
                        active: aSub.value > 0.005
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: stage.ww * 0.74
                        y: stage.hh * 0.745 + (1 - aSub.value) * 40 * stage.s
                        height: 110 * stage.s
                        opacity: aSub.value * subL.enter
                        sourceComponent: Component { LyricList {
                            s: stage.s
                            px: 40 * stage.s
                            gap: 160 * stage.s
                            centered: true
                            anchorAt: 0.0
                            fade: [1, 0]
                        } }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: stage.hh * 0.75
                        visible: opacity > 0.01
                        opacity: (root.subs && !Lyrics.has && Media.has && [0, 4, 5].indexOf(stage.v) < 0 ? 0.45 : 0) * root.seg(0.5, 1)
                        Behavior on opacity { NumberAnimation { duration: 500 } }
                        text: I18n.t("sport.noLyrics")
                        color: "white"
                        font.family: Fonts.display
                        font.pixelSize: 18 * stage.s
                    }

                    Item {
                        id: poster
                        readonly property real enter: root.seg(0.35, 1.0)
                        x: stage.ww * 0.06 + stage.hh * 0.70 + 70 * stage.s + (1 - aPoster.value) * 120 * stage.s
                        y: stage.hh * 0.11
                        width: stage.ww - x - stage.ww * 0.05
                        height: stage.hh * 0.70
                        opacity: Math.pow(aPoster.value, 2) * poster.enter
                        visible: opacity > 0.01

                        Text {
                            id: posterNo
                            text: "N°" + (Media.has && Media.player.trackNumber > 0 ? Media.player.trackNumber : "01")
                            color: root.hue
                            font.family: Fonts.mono
                            font.pixelSize: 18 * stage.s
                            font.letterSpacing: 4 * stage.s
                            Behavior on color { ColorAnimation { duration: 1600 } }
                        }

                        Swap {
                            id: posterTitle
                            anchors.top: posterNo.bottom
                            anchors.topMargin: 18 * stage.s
                            width: parent.width
                            text: root.cleanTitle.toUpperCase()
                            color: "white"
                            size: (root.cleanTitle.length > 28 ? 72 : 96) * stage.s
                            lines: 3
                            weight: Font.Black
                            spacing: -2
                            align: Text.AlignLeft
                        }

                        Rectangle {
                            id: posterRule
                            anchors.top: posterTitle.bottom
                            anchors.topMargin: 22 * stage.s
                            width: parent.width * aPoster.value
                            height: 2 * stage.s
                            color: Qt.rgba(1, 1, 1, 0.35)
                        }

                        Swap {
                            id: posterBy
                            anchors.top: posterRule.bottom
                            anchors.topMargin: 18 * stage.s
                            width: parent.width
                            text: root.byline
                            color: Qt.rgba(1, 1, 1, 0.75)
                            size: 28 * stage.s
                            weight: Font.Medium
                            align: Text.AlignLeft
                        }

                        Loader {
                            anchors.top: posterBy.bottom
                            anchors.topMargin: 40 * stage.s
                            anchors.bottom: parent.bottom
                            width: parent.width
                            active: aPoster.value > 0.005 && root.lyricsOn
                            sourceComponent: Component { LyricList {
                                s: stage.s
                                px: 32 * stage.s
                                gap: 18 * stage.s
                                anchorAt: 0.25
                                fade: [1, 0.4, 0.16, 0]
                            } }
                        }
                    }

                    Item {
                        id: auraText
                        readonly property real enter: root.seg(0.4, 1.0)
                        x: stage.ww * 0.06 - (1 - aAura.value) * 60 * stage.s
                        width: stage.ww * 0.55
                        y: stage.hh * 0.30
                        height: stage.hh * 0.50
                        opacity: Math.pow(aAura.value, 2) * auraText.enter
                        visible: opacity > 0.01

                        Loader {
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.bottom: auraTitle.top
                            anchors.bottomMargin: 30 * stage.s
                            active: aAura.value > 0.005 && root.lyricsOn
                            sourceComponent: Component { LyricList {
                                s: stage.s
                                px: 40 * stage.s
                                gap: 20 * stage.s
                                anchorAt: 0.62
                                fade: [1, 0.35, 0.12, 0]
                            } }
                        }

                        Swap {
                            id: auraTitle
                            anchors.bottom: auraBy.top
                            anchors.bottomMargin: 6 * stage.s
                            width: parent.width
                            text: root.cleanTitle
                            color: "white"
                            size: 64 * stage.s
                            weight: Font.Bold
                            spacing: -1
                            align: Text.AlignLeft
                        }
                        Swap {
                            id: auraBy
                            anchors.bottom: parent.bottom
                            width: parent.width
                            text: root.byline
                            color: Qt.rgba(1, 1, 1, 0.7)
                            size: 24 * stage.s
                            align: Text.AlignLeft
                        }
                    }

                    Item {
                        id: eq
                        readonly property real enter: root.seg(0.3, 1.0)
                        readonly property int n: 56
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: stage.ww * 0.86
                        y: stage.hh * 0.54 - height / 2
                        height: stage.hh * 0.32
                        opacity: aBars.value * eq.enter
                        visible: opacity > 0.01
                        scale: 0.85 + 0.15 * aBars.value

                        Row {
                            anchors.centerIn: parent
                            spacing: (eq.width - eq.n * 14 * stage.s) / (eq.n - 1)
                            Repeater {
                                model: eq.n
                                Item {
                                    id: col
                                    required property int index
                                    width: 14 * stage.s
                                    height: eq.height
                                    readonly property real lv: {
                                        const src = Cava.smooth;
                                        const m = src ? src.length : 0;
                                        if (m === 0) return 0;
                                        const half = eq.n / 2;
                                        const p = index < half ? (half - 1 - index) / (half - 1) : (index - half) / (half - 1);
                                        const f = p * (m - 1);
                                        const a = Math.floor(f), b = Math.min(m - 1, a + 1);
                                        return src[a] + (src[b] - src[a]) * (f - a);
                                    }
                                    Rectangle {
                                        anchors.centerIn: parent
                                        width: parent.width
                                        height: Math.max(width, (0.04 + col.lv * 0.96) * col.height)
                                        radius: width / 2
                                        gradient: Gradient {
                                            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.95) }
                                            GradientStop { position: 0.5; color: Qt.rgba(root.hue.r, root.hue.g, root.hue.b, 0.95) }
                                            GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0.95) }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        id: clockFace
                        readonly property real enter: root.seg(0.35, 1.0)
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: stage.hh * 0.16 + (1 - aTimer.value) * 60 * stage.s
                        width: stage.ww * 0.8
                        height: stage.hh * 0.52
                        opacity: Math.pow(aTimer.value, 2) * clockFace.enter
                        visible: opacity > 0.01

                        Rectangle {
                            anchors.centerIn: bigTime
                            width: bigTime.implicitHeight * 1.9
                            height: width
                            radius: width / 2
                            color: "transparent"
                            border.width: 2 * stage.s
                            border.color: Qt.rgba(root.hue.r, root.hue.g, root.hue.b, 0.25 + Beat.pulse * 0.5)
                            scale: 1 + Beat.pulse * 0.05
                            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: bigTime.top
                            anchors.bottomMargin: 10 * stage.s
                            text: I18n.t("sport.workout").toUpperCase()
                            color: Qt.rgba(1, 1, 1, 0.55)
                            font.family: Fonts.mono
                            font.pixelSize: 18 * stage.s
                            font.letterSpacing: 8 * stage.s
                        }

                        Text {
                            id: bigTime
                            anchors.centerIn: parent
                            text: root.span(root.now - root.startedAt)
                            color: "white"
                            font.family: Fonts.mono
                            font.features: Fonts.nums
                            font.pixelSize: 210 * stage.s
                            font.weight: Font.Bold
                            scale: 1 + Beat.pulse * 0.015
                            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                shadowEnabled: true
                                shadowColor: Qt.rgba(root.hue.r, root.hue.g, root.hue.b, 0.8)
                                shadowBlur: 1.0
                                shadowHorizontalOffset: 0
                                shadowVerticalOffset: 0
                            }
                        }

                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.top: bigTime.bottom
                            anchors.topMargin: 14 * stage.s
                            text: Qt.formatTime(new Date(root.now), "HH:mm")
                            color: Qt.rgba(1, 1, 1, 0.6)
                            font.family: Fonts.display
                            font.features: Fonts.nums
                            font.pixelSize: 34 * stage.s
                            font.weight: Font.Medium
                        }
                    }

                    Item {
                        id: spectrum
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 160 * stage.s
                        opacity: root.seg(0.35, 1.0) * 0.9 * (1 - aOrbit.value * 0.7) * (1 - aBars.value)
                        readonly property int n: 64

                        Row {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: (spectrum.width - spectrum.n * 6 * stage.s) / (spectrum.n - 1)
                            Repeater {
                                model: spectrum.n
                                Rectangle {
                                    required property int index
                                    readonly property real level: {
                                        const src = Cava.smooth;
                                        const m = src ? src.length : 0;
                                        if (m === 0) return 0;
                                        const half = spectrum.n / 2;
                                        const p = index < half ? (half - 1 - index) / (half - 1) : (index - half) / (half - 1);
                                        const f = p * (m - 1);
                                        const a = Math.floor(f), b = Math.min(m - 1, a + 1);
                                        return src[a] + (src[b] - src[a]) * (f - a);
                                    }
                                    width: 6 * stage.s
                                    height: 4 * stage.s + level * 130 * stage.s
                                    radius: width / 2
                                    anchors.bottom: parent.bottom
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Qt.rgba(root.hue.r, root.hue.g, root.hue.b, 0.65) }
                                        GradientStop { position: 1.0; color: Qt.rgba(root.hue.r, root.hue.g, root.hue.b, 0.0) }
                                    }
                                }
                            }
                        }
                    }

                    Item {
                        id: transport
                        readonly property real enter: root.seg(0.45, 1.0)
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: stage.ww * (0.62 - 0.20 * Math.min(1, aStage.value + aTimer.value))
                        height: 140 * stage.s
                        y: stage.hh * 0.845 + (1 - transport.enter) * 50 * stage.s + (root.awake ? 0 : 26 * stage.s)
                        opacity: transport.enter * (root.awake ? 1 : 0.0)
                        visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                        Behavior on y { enabled: !enterAnim.running && !leaveAnim.running; NumberAnimation { duration: 800; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }

                        Item {
                            id: bar
                            width: parent.width
                            height: 24 * stage.s
                            visible: Media.hasPosition

                            Wavy {
                                anchors.fill: parent
                                value: Media.progress
                                wavy: Media.playing
                                thickness: 4 * stage.s
                                waveAmp: 3.5 * stage.s
                                waveLength: 38 * stage.s
                                period: 2200
                                color: "white"
                                trackColor: Qt.rgba(1, 1, 1, 0.18)
                                animationDuration: 1000
                                easingType: Easing.Linear
                            }

                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -10
                                cursorShape: Qt.PointingHandCursor
                                onClicked: (m) => Media.seekTo((m.x - 10) / bar.width)
                            }

                            Text {
                                anchors.top: parent.bottom
                                anchors.topMargin: 8 * stage.s
                                anchors.left: parent.left
                                text: Media.has ? Media.clock(Media.player.position) : "0:00"
                                color: Qt.rgba(1, 1, 1, 0.6)
                                font.family: Fonts.mono
                                font.features: Fonts.nums
                                font.pixelSize: 15 * stage.s
                            }
                            Text {
                                anchors.top: parent.bottom
                                anchors.topMargin: 8 * stage.s
                                anchors.right: parent.right
                                text: Media.hasPosition ? "-" + Media.clock(Media.player.length - Media.player.position) : ""
                                color: Qt.rgba(1, 1, 1, 0.6)
                                font.family: Fonts.mono
                                font.features: Fonts.nums
                                font.pixelSize: 15 * stage.s
                            }
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 50 * stage.s
                            spacing: 40 * stage.s

                            component Btn: Item {
                                id: btn
                                property string glyph: ""
                                property bool big: false
                                property bool on: true
                                signal hit
                                width: (big ? 60 : 44) * stage.s
                                height: width
                                anchors.verticalCenter: parent.verticalCenter
                                opacity: on ? 1 : 0.25
                                scale: tap.pressed ? 0.88 : 1
                                Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }

                                Rectangle {
                                    anchors.fill: parent
                                    radius: width / 2
                                    color: Qt.rgba(1, 1, 1, hov.hovered ? 0.08 : 0.0)
                                    Behavior on color { ColorAnimation { duration: 260 } }
                                }
                                Text {
                                    anchors.centerIn: parent
                                    text: btn.glyph
                                    color: "white"
                                    opacity: btn.big ? 0.92 : (hov.hovered ? 0.9 : 0.5)
                                    font.family: Fonts.glyph
                                    font.pixelSize: (btn.big ? 34 : 22) * stage.s
                                    Behavior on opacity { NumberAnimation { duration: 260 } }
                                }
                                HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                                TapHandler { id: tap; enabled: btn.on; onTapped: btn.hit() }
                            }

                            Btn { glyph: "󰒮"; on: Media.canPrev; onHit: Media.previous() }
                            Btn { glyph: Media.playing ? "󰏤" : "󰐊"; big: true; on: Media.canToggle; onHit: Media.toggle() }
                            Btn { glyph: "󰒭"; on: Media.canNext; onHit: Media.next() }
                        }
                    }

                    Item {
                        id: top
                        readonly property real enter: root.seg(0.5, 1.0)
                        x: 56 * stage.s
                        y: 40 * stage.s - (1 - top.enter) * 30 * stage.s - (root.mouse ? 0 : 16 * stage.s)
                        width: stage.ww - 112 * stage.s
                        height: 44 * stage.s
                        opacity: top.enter * (root.mouse ? 1 : 0.0)
                        visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
                        Behavior on y { enabled: !enterAnim.running && !leaveAnim.running; NumberAnimation { duration: 700; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }

                        HoverHandler { onHoveredChanged: { root.overTop = hovered; root.wake(); } }

                        component Ghost: Item {
                            id: gh
                            property string glyph: ""
                            property real rest: 0.4
                            signal hit
                            width: 34 * stage.s
                            height: width
                            anchors.verticalCenter: parent.verticalCenter
                            scale: ghTap.pressed ? 0.88 : 1
                            Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } }
                            Text {
                                anchors.centerIn: parent
                                text: gh.glyph
                                color: "white"
                                opacity: ghHov.hovered ? 0.95 : gh.rest
                                font.family: Fonts.glyph
                                font.pixelSize: 17 * stage.s
                                Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                            }
                            HoverHandler { id: ghHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler { id: ghTap; onTapped: gh.hit() }
                        }

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 10 * stage.s
                            opacity: 0.55

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Modes.glyphs.sport
                                color: "white"
                                font.family: Fonts.glyph
                                font.pixelSize: 15 * stage.s
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.span(root.now - root.startedAt)
                                color: "white"
                                font.family: Fonts.mono
                                font.features: Fonts.nums
                                font.pixelSize: 16 * stage.s
                            }
                        }

                        Item {
                            id: switcher
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.verticalCenter: parent.verticalCenter
                            height: 34 * stage.s
                            width: viewRow.width

                            Row {
                                id: viewRow
                                anchors.centerIn: parent
                                spacing: 6 * stage.s

                                Repeater {
                                    id: viewRep
                                    model: root.views

                                    Item {
                                        id: vb
                                        required property string modelData
                                        required property int index
                                        readonly property bool cur: root.view === index
                                        width: 30 * stage.s
                                        height: 34 * stage.s

                                        Text {
                                            anchors.centerIn: parent
                                            text: root.viewGlyphs[vb.index]
                                            color: "white"
                                            opacity: vb.cur ? 0.95 : (vbHov.hovered ? 0.7 : 0.28)
                                            font.family: Fonts.glyph
                                            font.pixelSize: 15 * stage.s
                                            Behavior on opacity { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                                        }
                                        HoverHandler { id: vbHov; cursorShape: Qt.PointingHandCursor }
                                        TapHandler { onTapped: root.setView(vb.index) }
                                    }
                                }
                            }

                            Rectangle {
                                id: pill
                                readonly property Item target: viewRep.count > root.view ? viewRep.itemAt(root.view) : null
                                property real cx: target ? viewRow.x + target.x + target.width / 2 : 0
                                Behavior on cx { NumberAnimation { duration: 620; easing.type: Easing.Bezier; easing.bezierCurve: Motion.expo } }
                                width: 4 * stage.s
                                height: width
                                radius: width / 2
                                x: cx - width / 2
                                y: parent.height + 2 * stage.s
                                color: "white"
                                opacity: 0.8
                            }

                            Text {
                                id: viewName
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height + 14 * stage.s
                                text: I18n.t("sport.view." + root.views[root.view])
                                color: "white"
                                font.family: Fonts.display
                                font.pixelSize: 13 * stage.s
                                font.letterSpacing: 1.5 * stage.s
                                property real show: 0
                                opacity: show * 0.5
                                Connections {
                                    target: root
                                    function onViewChanged() { nameFlash.restart(); }
                                }
                                SequentialAnimation {
                                    id: nameFlash
                                    NumberAnimation { target: viewName; property: "show"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                                    PauseAnimation { duration: 1100 }
                                    NumberAnimation { target: viewName; property: "show"; to: 0; duration: 700; easing.type: Easing.InOutCubic }
                                }
                            }
                        }

                        Row {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6 * stage.s

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: Qt.formatTime(new Date(root.now), "HH:mm")
                                color: "white"
                                opacity: 0.5
                                font.family: Fonts.display
                                font.features: Fonts.nums
                                font.pixelSize: 16 * stage.s
                                rightPadding: 10 * stage.s
                            }

                            Ghost {
                                glyph: "󰨖"
                                rest: root.subs ? 0.85 : 0.28
                                onHit: root.toggleSubs()
                            }
                            Ghost {
                                glyph: "󰅖"
                                rest: 0.4
                                onHit: root.exit()
                            }
                        }
                    }
                }
            }
        }
    }
}
