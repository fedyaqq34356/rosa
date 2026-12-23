import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes as Vec
import "root:/design"
import "root:/reusables"
import "root:/services"

Item {
    id: pill

    property color tint: Colors.accent
    property string kind: ""
    property string flashKind: ""
    property string flashGlyph: ""
    property string flashText: ""
    property real flashFraction: -1
    property string notifApp: ""
    property string notifIconUrl: ""
    property string clipImage: ""
    property bool miniMedia: false
    property color mediaTint: Colors.accent
    property real beat: 0
    property int stacked: 0
    property int deskDir: 0
    property real maxWidth: 0

    readonly property Item markItem: mark
    readonly property Item artItem: miniArt
    property real markVeil: 1
    property real artVeil: 1

    readonly property bool flashing: pill.flashKind !== ""
    readonly property bool deskFlash: pill.flashKind === "desk"
    readonly property bool osdFlash: pill.flashKind === "osd"
    readonly property bool notifFlash: pill.flashKind === "notif"
    readonly property bool thumbFlash:
        (pill.flashKind === "clip" || pill.flashKind === "shot") && pill.clipImage !== ""

    readonly property int inner: Math.max(12, pill.height - 8)

    implicitHeight: height

    SystemClock { id: tick; precision: SystemClock.Minutes }

    readonly property int crabIdleSec: 90
    property bool userIdle: false
    property bool crabGreet: false
    readonly property bool crabOn: (pill.userIdle || pill.crabGreet || IslandBus.crabDemo) && pill.visible && !pill.flashing
                                   && !Stage.gaming && !Idle.screenOff && !IslandBus.locked
                                   && !Jarvis.active
    readonly property bool hideClock: pill.flashing || pill.crabOn

    IdleMonitor {
        enabled: !IslandBus.locked
        timeout: pill.crabIdleSec
        respectInhibitors: true
        onIsIdleChanged: {
            if (!isIdle && crab.running && !crab.dancing) {
                pill.crabGreet = true;
                crabGreetT.restart();
            }
            pill.userIdle = isIdle;
        }
    }

    Timer {
        id: crabGreetT
        interval: 1050
        onTriggered: pill.crabGreet = false
    }

    TextMetrics {
        id: clockEm
        font.family: Fonts.mono
        font.features: { "tnum": 1 }
        font.pixelSize: 13
        font.weight: Font.DemiBold
        text: "00:00"
    }

    TextMetrics {
        id: textEm
        font.family: Fonts.display
        font.features: { "tnum": 1 }
        font.pixelSize: 13
        font.weight: Font.DemiBold
        text: pill.flashText
    }

    TextMetrics {
        id: pctEm
        font.family: Fonts.mono
        font.features: { "tnum": 1 }
        font.pixelSize: 12
        font.weight: Font.DemiBold
        text: "100%"
    }

    readonly property bool keysFlash: pill.flashKind === "keys"
    readonly property var langs: ({
        EN: { flag: "🇺🇸", name: "English" },
        US: { flag: "🇺🇸", name: "English" },
        RU: { flag: "🇷🇺", name: "Русский" },
        UA: { flag: "🇺🇦", name: "Українська" },
        DE: { flag: "🇩🇪", name: "Deutsch" },
        FR: { flag: "🇫🇷", name: "Français" },
        PL: { flag: "🇵🇱", name: "Polski" }
    })
    readonly property var lang: pill.langs[pill.flashText]
        || { flag: "", name: pill.flashText }

    TextMetrics {
        id: langEm
        font.family: Fonts.display
        font.features: { "tnum": 1 }
        font.pixelSize: 12
        font.weight: Font.Bold
        font.letterSpacing: 1.2
        text: "WW"
    }

    readonly property var keyCodes: Keyboard.codes.length > 0 ? Keyboard.codes
                                                              : [pill.flashText]
    readonly property int keyGap: 14
    readonly property int langPad: 4
    readonly property real keysW:
        pill.keyCodes.length * langEm.width + (pill.keyCodes.length - 1) * pill.keyGap + 2 * pill.langPad

    readonly property int meterW: Feedback.channel === "source" ? 58 : 0
    readonly property bool hasMeter: pill.osdFlash && pill.flashFraction >= 0

    readonly property real capText: 300
    readonly property real textW: Math.min(textEm.width + 2, pill.capText)

    readonly property var deskList:
        Hyprland.workspaces ? Hyprland.workspaces.values : []
    readonly property int deskCount: pill.deskList.length
    readonly property int dotW: 6
    readonly property int dotGap: 12
    readonly property real desksW: pill.deskCount > 0
        ? pill.deskCount * pill.dotW + (pill.deskCount - 1) * pill.dotGap
        : 0

    readonly property int deskIndex: {
        const f = Hyprland.focusedWorkspace;
        if (!f)
            return 0;
        for (let i = 0; i < pill.deskList.length; i++) {
            if (pill.deskList[i] && pill.deskList[i].id === f.id)
                return i;
        }
        return 0;
    }

    readonly property real markW: pill.inner

    TextMetrics {
        id: deskEm
        font.family: Fonts.mono
        font.features: { "tnum": 1 }
        font.pixelSize: 13
        font.weight: Font.Bold
        text: pill.deskFlash ? pill.flashText : ""
    }
    readonly property real deskNumW: 0

    readonly property int split: 22
    readonly property real pctW: pctEm.width * 1.06

    readonly property bool pctOnly:
        pill.osdFlash && pill.flashFraction >= 0
        && pill.flashText === Feedback.percent(pill.flashFraction)

    readonly property bool hasStack: pill.flashing && pill.stacked > 0
    readonly property real stackW:
        pill.hasStack ? Math.round(pill.inner * 0.86) : 0

    readonly property real eventW: {
        if (!pill.flashing)
            return 0;
        let w;
        if (pill.deskFlash) {
            w = pill.desksW + 20 + pill.deskNumW;
        } else {
            w = pill.keysFlash ? 0 : pill.markW + pill.split;
            if (pill.keysFlash)
                w += pill.keysW;
            else if (!pill.pctOnly)
                w += pill.textW;
            if (pill.hasMeter)
                w += (pill.pctOnly ? 0 : 10) + pill.meterW + 10 + pill.pctW;
        }
        if (pill.hasStack)
            w += 8 + pill.stackW;
        return w;
    }

    readonly property int sideRoom:
        pill.miniMedia ? Math.round(pill.inner + 14) : 0

    readonly property real coreW: Math.max(clockEm.width, pill.eventW)

    implicitWidth: pill.coreW + pill.sideRoom * 2 + 24

    readonly property real textRoom: {
        if (pill.maxWidth <= 0)
            return pill.textW;
        let room = pill.maxWidth - 24 - pill.sideRoom * 2 - pill.markW - pill.split;
        if (pill.hasMeter && !pill.pctOnly)
            room -= 10 + pill.meterW + 10 + pill.pctW;
        if (pill.hasStack)
            room -= 8 + pill.stackW;
        return Math.max(16, Math.min(pill.textW, room));
    }

    SequentialAnimation {
        id: pop
        NumberAnimation {
            target: mark; property: "scale"
            to: 1.14; duration: 140
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: mark; property: "scale"
            to: 1.0; duration: 300
            easing.type: Easing.InOutSine
        }
    }

    onFlashTextChanged: if (pill.flashing && !pill.osdFlash) pop.restart()
    onFlashKindChanged: {
        if (pill.notifFlash)
            sweep.restart();
    }

    Connections {
        target: Feedback
        function onPulseChanged() { waveMark.ripple(); }
    }

    Item {
        anchors.fill: parent

        VoiceGlow {
            anchors.fill: parent
            on: pill.osdFlash && Feedback.showBar && IslandConfig.s("siriRing")
            level: Feedback.flat ? 0.12 : 0.32 + 0.68 * Feedback.value
        }

        Item {
            id: fill

            readonly property real frac:
                Math.max(0, Math.min(1, pill.flashFraction))
            readonly property bool on: pill.osdFlash && pill.flashFraction >= 0

            x: -13
            width: pill.width + 26
            height: pill.height
            anchors.verticalCenter: parent.verticalCenter

            opacity: fill.on ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }

            MorphSpring {
                id: front
                springBack: true
                response: 0.72
                damping: 0.9
                epsilon: 0.2
                target: fill.frac * fill.width
            }

            property real slosh: 0
            FrameAnimation {
                running: fill.visible
                onTriggered: {
                    const want = Math.min(4.5, Math.abs(front.velocity) / 110);
                    const k = want > fill.slosh ? 1 - Math.exp(-frameTime * 5) : 1 - Math.exp(-frameTime * 1.6);
                    fill.slosh += (want - fill.slosh) * k;
                }
            }

            property real phase: 0
            NumberAnimation on phase {
                running: fill.visible
                loops: Animation.Infinite
                paused: running && Stage.gaming
                from: 0; to: Math.PI * 2
                duration: 2800
            }

            readonly property real amp: 0.9 + fill.slosh
            Water {
                anchors.fill: parent
                axis: 1
                level: Math.max(0, front.value)
                phase1: fill.phase
                amp1: fill.amp
                waves1: 0.85
                nearColor: pill.tint
                nearAlpha: 0.42
                farColor: pill.tint
                farAlpha: 0.16
                crestColor: Qt.lighter(pill.tint, 1.35)
                crestAlpha: 0.9
                crestWidth: 1.6
            }
        }

        Rectangle {
            id: sweep

            readonly property real span: Math.max(60, pill.maxWidth * 0.55)

            width: sweep.span
            height: pill.height
            anchors.verticalCenter: parent.verticalCenter
            opacity: 0
            visible: opacity > 0.01

            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: "transparent" }
                GradientStop { position: 0.5; color: Colors.alpha(pill.tint, 0.3) }
                GradientStop { position: 1.0; color: "transparent" }
            }

            function restart() { run.restart(); }

            SequentialAnimation {
                id: run
                ParallelAnimation {
                    NumberAnimation {
                        target: sweep; property: "x"
                        from: -13 - sweep.span
                        to: pill.width + 13
                        duration: 620
                        easing.type: Easing.Bezier
                        easing.bezierCurve: Motion.isleContent
                    }
                    SequentialAnimation {
                        NumberAnimation {
                            target: sweep; property: "opacity"
                            to: 1; duration: 160
                        }
                        PauseAnimation { duration: 180 }
                        NumberAnimation {
                            target: sweep; property: "opacity"
                            to: 0; duration: 280
                        }
                    }
                }
            }
        }

        Item {
            id: middle
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            width: pill.coreW
            height: pill.height

            Behavior on width {
                NumberAnimation {
                    duration: Motion.isleContentMs
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Motion.isleContent
                }
            }

            LiquidText {
                id: clockText
                anchors.horizontalCenter: parent.horizontalCenter
                y: pill.flashing ? -height : pill.crabOn ? parent.height : Math.round((parent.height - height) / 2)
                text: Qt.formatDateTime(tick.date, "HH:mm")
                color: Colors.fg
                family: Fonts.mono
                pixelSize: 13
                weight: Font.DemiBold
                opacity: pill.hideClock ? 0 : 1
                scale: pill.hideClock ? 0.86 : 1

                layer.enabled: IslandConfig.s("blurSwap") && opacity < 0.99 && opacity > 0.01
                layer.smooth: true
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blurMax: 16
                    blur: Math.min(1, (1 - clockText.opacity) * 1.4)
                }

                Behavior on y {
                    SequentialAnimation {
                        PauseAnimation {
                            duration: pill.hideClock ? 0 : Motion.isleRevealDelay
                        }
                        NumberAnimation {
                            duration: pill.hideClock ? Motion.isleHideMs
                                                    : Motion.isleRevealMs
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.isleContent
                        }
                    }
                }
                Behavior on opacity {
                    SequentialAnimation {
                        PauseAnimation {
                            duration: pill.hideClock ? 0 : Motion.isleRevealDelay
                        }
                        NumberAnimation {
                            duration: pill.hideClock ? Motion.isleHideMs
                                                    : Motion.isleRevealMs
                        }
                    }
                }
                Behavior on scale {
                    SequentialAnimation {
                        PauseAnimation {
                            duration: pill.hideClock ? 0 : Motion.isleRevealDelay
                        }
                        NumberAnimation {
                            duration: pill.hideClock ? Motion.isleHideMs
                                                    : Motion.isleRevealMs
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.isleContent
                        }
                    }
                }
            }

            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: parent.width + 48
                height: parent.height
                clip: true

            Mascot {
                id: crab
                anchors.horizontalCenter: parent.horizontalCenter
                side: Math.round(pill.inner * (isCrab ? 1.7 : 1.45))
                sleepy: tick.date.getHours() < 7 && pill.userIdle
                y: pill.crabOn ? Math.round((parent.height - height) / 2) : parent.height + 2
                opacity: pill.crabOn ? 1 : 0
                visible: opacity > 0.01
                property bool visited: false
                onRunningChanged: if (running) visited = true
                onVisibleChanged: {
                    if (visible || !visited)
                        return;
                    if (pill.userIdle)
                        return;
                    visited = false;
                    Mascots.turn();
                }
                running: pill.crabOn && opacity > 0.99
                greeting: pill.crabGreet
                dancing: pill.miniMedia
                water: Rescue.water

                Behavior on opacity {
                    SequentialAnimation {
                        PauseAnimation { duration: pill.crabOn ? Motion.isleRevealDelay + 120 : 120 }
                        NumberAnimation { duration: pill.crabOn ? 420 : 300; easing.type: Easing.OutCubic }
                    }
                }
                Behavior on y {
                    SequentialAnimation {
                        PauseAnimation { duration: pill.crabOn ? Motion.isleRevealDelay + 120 : 0 }
                        NumberAnimation {
                            duration: 420
                            easing.type: pill.crabOn ? Easing.OutCubic : Easing.InCubic
                        }
                    }
                }
            }
            }

            Item {
                id: eventRow
                anchors.horizontalCenter: parent.horizontalCenter
                width: pill.maxWidth > 0
                    ? Math.min(pill.eventW,
                               Math.max(0, pill.maxWidth - 24 - pill.sideRoom * 2))
                    : pill.eventW
                height: pill.inner
                y: pill.flashing ? Math.round((parent.height - height) / 2)
                                 : parent.height
                opacity: pill.flashing ? 1 : 0
                scale: pill.flashing ? 1 : 0.86

                layer.enabled: IslandConfig.s("blurSwap") && opacity < 0.99
                layer.smooth: true
                layer.effect: MultiEffect {
                    blurEnabled: true
                    blurMax: 16
                    blur: Math.min(1, (1 - eventRow.opacity) * 1.4)
                }

                Behavior on y {
                    SequentialAnimation {
                        PauseAnimation {
                            duration: pill.flashing ? Motion.isleRevealDelay : 0
                        }
                        NumberAnimation {
                            duration: pill.flashing ? Motion.isleRevealMs
                                                    : Motion.isleHideMs
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.isleContent
                        }
                    }
                }
                Behavior on opacity {
                    SequentialAnimation {
                        PauseAnimation {
                            duration: pill.flashing ? Motion.isleRevealDelay : 0
                        }
                        NumberAnimation {
                            duration: pill.flashing ? Motion.isleRevealMs
                                                    : Motion.isleHideMs
                        }
                    }
                }
                Behavior on scale {
                    SequentialAnimation {
                        PauseAnimation {
                            duration: pill.flashing ? Motion.isleRevealDelay : 0
                        }
                        NumberAnimation {
                            duration: pill.flashing ? Motion.isleRevealMs
                                                    : Motion.isleHideMs
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.isleContent
                        }
                    }
                }

                Item {
                    id: mark
                    opacity: pill.markVeil
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !pill.deskFlash && !pill.keysFlash
                    width: visible ? pill.markW : 0
                    height: pill.inner

                    Rectangle {
                        anchors.fill: parent
                        visible: pill.notifFlash
                        radius: Math.round(height * 0.34)
                        antialiasing: true
                        color: pillIcon.visible ? "transparent" : Colors.alpha(pill.tint, 0.22)

                        IconImage {
                            id: pillIcon
                            anchors.fill: parent
                            source: pill.notifIconUrl
                            visible: pill.notifIconUrl !== "" && status === Image.Ready
                            asynchronous: true
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !pillIcon.visible
                            text: NotifHistory.appLetter(pill.notifApp)
                            color: pill.tint
                            font.family: Fonts.mono
                            font.features: { "tnum": 1 }
                            font.pixelSize: Math.max(9, Math.round(parent.height * 0.52))
                            font.weight: Font.Bold
                        }
                    }

                    IslandWave {
                        id: waveMark

                        anchors.centerIn: parent
                        visible: pill.osdFlash
                        size: pill.inner
                        tint: pill.tint
                        live: pill.osdFlash
                        channel: Feedback.channel
                        muted: Feedback.flat
                        way: Feedback.way
                        level: Feedback.value
                    }

                    Rectangle {
                        anchors.fill: parent
                        visible: pill.keysFlash
                        radius: Math.round(height * 0.3)
                        antialiasing: true
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Colors.alpha(pill.tint, 0.34) }
                            GradientStop { position: 1.0; color: Colors.alpha(pill.tint, 0.16) }
                        }
                        border.width: 1
                        border.color: Colors.alpha(pill.tint, 0.4)
                    }

                    ClippingRectangle {
                        anchors.fill: parent
                        visible: pill.thumbFlash
                        radius: Math.round(height * 0.3)
                        color: Colors.alpha(pill.tint, 0.22)

                        Image {
                            anchors.fill: parent
                            source: pill.thumbFlash ? pill.clipImage : ""
                            sourceSize.width: 64
                            sourceSize.height: 64
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                        }
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !pill.notifFlash && !pill.osdFlash && !pill.thumbFlash
                        text: pill.flashGlyph
                        color: pill.tint
                        font.family: Fonts.glyph
                        font.pixelSize: 14
                    }
                }

                Item {
                    id: desks

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pill.deskFlash
                    width: visible ? pill.desksW + 16 + pill.deskNumW : 0
                    height: pill.inner

                    readonly property real slot: pill.dotW + pill.dotGap
                    readonly property real seat:
                        pill.deskIndex * desks.slot + pill.dotW / 2

                    MorphSpring {
                        id: lead
                        springBack: true
                        response: 0.28
                        damping: 0.82
                        epsilon: 0.05
                        target: desks.seat
                    }

                    MorphSpring {
                        id: trail
                        springBack: true
                        response: 0.46
                        damping: 0.84
                        epsilon: 0.05
                        target: desks.seat
                    }

                    readonly property real capH: 8
                    readonly property real capR: 9

                    readonly property real edgeL:
                        Math.min(lead.value, trail.value) - desks.capR
                    readonly property real edgeR:
                        Math.max(lead.value, trail.value) + desks.capR
                    readonly property real stretch:
                        Math.max(0, (desks.edgeR - desks.edgeL) - desks.capR * 2)

                    Row {
                        id: dots
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: pill.dotGap

                        Repeater {
                            model: Hyprland.workspaces

                            Rectangle {
                                required property var modelData
                                required property int index

                                readonly property real cx:
                                    index * desks.slot + pill.dotW / 2
                                readonly property real side:
                                    cx < (desks.edgeL + desks.edgeR) / 2 ? -1 : 1
                                readonly property real near: Math.max(0,
                                    side < 0 ? desks.edgeL - cx : cx - desks.edgeR)
                                readonly property real touch: Math.exp(-near / 8)

                                anchors.verticalCenter: parent.verticalCenter
                                width: pill.dotW
                                height: pill.dotW
                                radius: height / 2
                                antialiasing: true
                                transform: Translate {
                                    x: side * 3.2 * touch * desks.motion
                                }
                                scale: 1 + 0.25 * touch * desks.motion
                                color: Colors.alpha(Colors.fgDim,
                                    0.3 + 0.35 * touch * desks.motion)
                            }
                        }
                    }

                    readonly property real motion:
                        Math.min(1, desks.stretch / 14)

                    property real ghostX: desks.seat
                    property int ghostDir: 0
                    property int lastIndex: pill.deskIndex

                    Connections {
                        target: pill
                        function onDeskIndexChanged() {
                            if (!pill.deskFlash) {
                                desks.lastIndex = pill.deskIndex;
                                return;
                            }
                            desks.ghostDir = pill.deskIndex > desks.lastIndex ? 1 : -1;
                            desks.ghostX = desks.lastIndex * desks.slot + pill.dotW / 2;
                            desks.lastIndex = pill.deskIndex;
                            ghostRun.restart();
                            ringLater.restart();
                        }
                    }

                    Rectangle {
                        id: ghost
                        property real t: 1
                        x: 8 + desks.ghostX - width / 2 + desks.ghostDir * 16 * ghost.t
                        anchors.verticalCenter: parent.verticalCenter
                        width: desks.capR * 2 * (1 + 0.9 * ghost.t)
                        height: desks.capH * (1 - 0.35 * ghost.t)
                        radius: height / 2
                        antialiasing: true
                        visible: ghost.t < 1
                        opacity: 0.55 * (1 - ghost.t)
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Colors.alpha(pill.tint, desks.ghostDir > 0 ? 0.0 : 1) }
                            GradientStop { position: 1.0; color: Colors.alpha(pill.tint, desks.ghostDir > 0 ? 1 : 0.0) }
                        }
                        NumberAnimation {
                            id: ghostRun
                            target: ghost; property: "t"
                            from: 0; to: 1; duration: 700
                            easing.type: Easing.OutCubic
                        }
                    }

                    Timer { id: ringLater; interval: 240; onTriggered: ringRun.restart() }
                    Rectangle {
                        id: ring
                        property real t: 1
                        anchors.verticalCenter: parent.verticalCenter
                        x: 8 + desks.seat - width / 2
                        width: desks.capR * 2 + 14 * ring.t
                        height: desks.capH + 10 * ring.t
                        radius: height / 2
                        antialiasing: true
                        color: "transparent"
                        border.width: 1.2
                        border.color: Colors.alpha(Qt.lighter(pill.tint, 1.2), 0.6 * (1 - ring.t))
                        visible: ring.t < 1
                        NumberAnimation {
                            id: ringRun
                            target: ring; property: "t"
                            from: 0; to: 1; duration: 620
                            easing.type: Easing.OutCubic
                        }
                    }

                    Rectangle {
                        x: marker.x - 3
                        y: marker.y - 3
                        width: marker.width + 6
                        height: marker.height + 6
                        radius: height / 2
                        antialiasing: true
                        color: Colors.alpha(pill.tint, 0.18)
                    }

                    Rectangle {
                        id: marker

                        x: 8 + desks.edgeL
                        width: desks.edgeR - desks.edgeL
                        height: desks.capH
                        radius: height / 2
                        antialiasing: true
                        anchors.verticalCenter: parent.verticalCenter

                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: Colors.alpha(pill.tint, 0.82) }
                            GradientStop { position: 1.0; color: pill.tint }
                        }
                    }
                }

                Row {
                    id: tailRow
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    visible: !pill.deskFlash

                    readonly property color ink: {
                        switch (pill.flashKind) {
                        case "power":
                        case "peri":
                        case "bt":
                        case "vpn":
                        case "keys":
                        case "fail":
                        case "done":
                        case "cmd":
                            return Qt.lighter(pill.tint, 1.08);
                        case "osd":
                            if (Feedback.flat)
                                return Colors.warn;
                        }
                        return Colors.fg;
                    }

                Item {
                    id: langCard
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pill.keysFlash
                    width: visible ? pill.keysW : 0
                    height: pill.inner

                    readonly property int at: Math.max(0, pill.keyCodes.indexOf(pill.flashText))
                    readonly property real slot: langEm.width + pill.keyGap
                    function px(i) { return codeRow.x + i * langCard.slot + langEm.width / 2; }

                    property string curCode: ""
                    property int fromAt: 0
                    Connections {
                        target: Keyboard
                        function onCodeChanged() {
                            const i = pill.keyCodes.indexOf(langCard.curCode);
                            langCard.fromAt = i < 0 ? 0 : i;
                            langCard.curCode = Keyboard.code;
                        }
                    }
                    Component.onCompleted: langCard.curCode = Keyboard.code

                    property real goal: langCard.px(langCard.fromAt)
                    onVisibleChanged: {
                        if (!visible)
                            return;
                        const x0 = langCard.px(langCard.fromAt);
                        langCard.goal = x0;
                        for (const s of [head, tail]) { s.land(); s.value = x0; s.velocity = 0; }
                        startFlow.restart();
                    }
                    onAtChanged: if (visible && !startFlow.running) langCard.goal = langCard.px(langCard.at)
                    Timer {
                        id: startFlow
                        interval: 160
                        onTriggered: langCard.goal = langCard.px(langCard.at)
                    }

                    MorphSpring { id: head; springBack: true; response: 0.42; damping: 0.92; epsilon: 0.03; target: langCard.goal }
                    MorphSpring { id: tail; springBack: true; response: 0.78; damping: 1.0;  epsilon: 0.03; target: langCard.goal }

                    readonly property real gap: Math.abs(head.value - tail.value)
                    property bool snapped: false
                    onGapChanged: {
                        if (gap > 24) snapped = true;
                        else if (gap < 2) snapped = false;
                    }
                    property real neck: snapped ? 0 : 1
                    Behavior on neck { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }

                    Row {
                        id: codeRow
                        x: pill.langPad
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -2
                        spacing: pill.keyGap

                        Repeater {
                            model: pill.keyCodes

                            Text {
                                id: code
                                required property string modelData
                                required property int index
                                readonly property bool on: index === langCard.at

                                width: langEm.width
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                color: code.on ? "white" : Colors.alpha(Colors.fg, 0.32)
                                scale: code.on ? 1.08 : 0.94
                                font.family: Fonts.display
                                font.features: { "tnum": 1 }
                                font.pixelSize: 12
                                font.weight: Font.Bold
                                font.letterSpacing: 1.2

                                Behavior on color { ColorAnimation { duration: 420; easing.type: Easing.InOutCubic } }
                                Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

                                property real haze: code.on ? 0 : 0.55
                                Behavior on haze { NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }
                                layer.enabled: pill.keysFlash
                                layer.effect: MultiEffect {
                                    blurEnabled: true
                                    blurMax: 10
                                    blur: code.haze
                                }
                            }
                        }
                    }

                    ShaderEffect {
                        anchors.fill: parent
                        anchors.margins: -6
                        fragmentShader: Qt.resolvedUrl("../design/shaders/wsgoo.frag.qsb")
                        blending: true
                        property vector2d size: Qt.vector2d(width, height)
                        property real cy: codeRow.y + codeRow.height + 5 + 6
                        property real r: 2.3
                        property real headX: head.value + 6
                        property real headHW: 1.2
                        property real tailX: tail.value + 6
                        property real tailHW: 1.2
                        property real goo: 3.2
                        property real neck: langCard.neck
                        property real glowK: 1
                        property color color: Qt.lighter(pill.tint, 1.15)
                    }
                }

                Marquee {
                    id: label
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !pill.deskFlash && !pill.pctOnly
                             && pill.flashKind !== "keys" && text !== ""
                    width: visible ? pill.textRoom : 0
                    height: pill.inner
                    text: pill.flashText
                    color: tailRow.ink
                    align: pill.notifFlash || pill.flashKind === "call"
                           ? Text.AlignLeft : Text.AlignRight
                    family: Fonts.display
                    pixelSize: 13
                    weight: Font.DemiBold
                    speed: 38
                    hold: 900
                    fade: 14
                    gap: 34
                    running: pill.flashing

                    Behavior on width {
                        NumberAnimation {
                            duration: Motion.isleContentMs
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.isleContent
                        }
                    }
                }

                IslandMeter {
                    id: miniMeter
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pill.hasMeter && Feedback.channel === "source"
                    width: visible ? pill.meterW : 0
                    height: 8
                    value: pill.flashFraction
                    tint: pill.tint
                    live: Feedback.channel === "source" && !Feedback.flat
                          ? MicLevel.level : -1

                    Connections {
                        target: Feedback
                        function onPulseChanged() { miniMeter.kick(); }
                    }
                }

                RollText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pill.osdFlash && pill.flashFraction >= 0
                    text: visible ? Feedback.percent(pill.flashFraction) : ""
                    color: Colors.fg
                    family: Fonts.mono
                    pixelSize: 12
                    weight: Font.DemiBold
                    rollDuration: 260
                }

                Item {
                    id: stack

                    anchors.verticalCenter: parent.verticalCenter
                    visible: pill.hasStack
                    width: visible ? pill.stackW : 0
                    height: pill.stackW
                    opacity: pill.hasStack ? 1 : 0
                    scale: pill.hasStack ? 1 : 0.6

                    Behavior on opacity {
                        NumberAnimation { duration: Motion.isleRevealMs }
                    }
                    Behavior on scale {
                        NumberAnimation {
                            duration: Motion.isleRevealMs
                            easing.type: Easing.Bezier
                            easing.bezierCurve: Motion.isleContent
                        }
                    }

                    Rectangle {
                        id: stackDisc
                        anchors.fill: parent
                        radius: height / 2
                        antialiasing: true
                        color: Colors.alpha(Colors.fgDim, 0.20)

                        Text {
                            anchors.centerIn: parent
                            text: "+" + pill.stacked
                            color: Colors.fgDim
                            font.family: Fonts.mono
                            font.features: { "tnum": 1 }
                            font.pixelSize: Math.max(8, Math.round(parent.height * 0.5))
                            font.weight: Font.Bold
                        }
                    }

                    SequentialAnimation {
                        id: stackPop
                        NumberAnimation {
                            target: stackDisc; property: "scale"
                            to: 1.18; duration: 140
                            easing.type: Easing.OutCubic
                        }
                        NumberAnimation {
                            target: stackDisc; property: "scale"
                            to: 1.0; duration: 300
                            easing.type: Easing.InOutSine
                        }
                    }

                    Connections {
                        target: pill
                        function onStackedChanged() {
                            if (pill.stacked > 0)
                                stackPop.restart();
                        }
                    }
                }
                }
            }
        }

        Item {
            id: miniArt

            anchors.left: parent.left
            anchors.leftMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            width: pill.inner
            height: pill.inner
            opacity: pill.miniMedia ? 1 : 0
            scale: (pill.miniMedia ? 1 : 0.5) * (1 + 0.06 * pill.beat)
            visible: opacity > 0.01

            layer.enabled: IslandConfig.s("blurSwap") && opacity < 0.99
                layer.smooth: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blurMax: 12
                blur: 1 - miniArt.opacity
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: pill.miniMedia ? Motion.isleRevealMs + 80 : Motion.isleHideMs
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Motion.isleContent
                }
            }

            ClippingRectangle {
                anchors.fill: parent
                opacity: pill.artVeil
                radius: Math.round(width * 0.3)
                color: Colors.alpha(pill.mediaTint, 0.28)

                Image {
                    anchors.fill: parent
                    visible: Media.art !== ""
                    source: Media.art
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    sourceSize.width: 64
                }

                Text {
                    anchors.centerIn: parent
                    visible: Media.art === ""
                    text: "󰎈"
                    color: pill.mediaTint
                    font.family: Fonts.glyph
                    font.pixelSize: Math.max(8, parent.width * 0.6)
                }
            }
        }

        IslandBars {
            id: miniBars

            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: Math.round(pill.inner * 1.1)
            height: Math.round(pill.inner * 0.8)
            tint: pill.mediaTint
            live: pill.miniMedia
            opacity: pill.miniMedia ? 1 : 0
            scale: pill.miniMedia ? 1 : 0.5
            visible: opacity > 0.01

            Behavior on opacity {
                NumberAnimation {
                    duration: pill.miniMedia ? Motion.isleRevealMs + 80 : Motion.isleHideMs
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Motion.isleContent
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: pill.miniMedia ? Motion.isleRevealMs + 80 : Motion.isleHideMs
                    easing.type: Easing.Bezier
                    easing.bezierCurve: Motion.isleContent
                }
            }
        }
    }
}
