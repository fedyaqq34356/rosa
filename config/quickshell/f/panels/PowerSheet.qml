import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"

Scope {
    id: root

    property string phase: "closed"
    property int selected: 0
    property var screenOverride: null
    property var pending: null

    readonly property var actions: [
        { key: "l", glyph: "󰌾", label: I18n.t("power.lock"), sub: I18n.t("power.lockSub"), tint: Colors.accent, farewell: false,
          run: ["/bin/sh", "-c", Quickshell.env("HOME") + "/.config/hypr/scripts/lock/lock.sh"] },
        { key: "s", glyph: "󰒲", label: I18n.t("power.sleep"), sub: I18n.t("power.sleepSub"), tint: Qt.hsla(0.63, 0.62, 0.76, 1), farewell: false,
          run: ["loginctl", "suspend"] },
        { key: "e", glyph: "󰗽", label: I18n.t("power.logout"), sub: I18n.t("power.logoutSub"), tint: Colors.accentAlt, farewell: true,
          run: ["hyprdo", "dispatch", "exit"] },
        { key: "r", glyph: "󰜉", label: I18n.t("power.reboot"), sub: I18n.t("power.warn"), tint: Colors.warn, farewell: true,
          run: ["loginctl", "reboot"] },
        { key: "p", glyph: "󰐥", label: I18n.t("power.shutdown"), sub: I18n.t("power.warn"), tint: Colors.bad, farewell: true,
          run: ["loginctl", "poweroff"] }
    ]

    function toggle() { phase === "open" ? close() : open(); }

    function open() {
        if (phase === "open" || phase === "firing" || phase === "held")
            return;
        Night.arm();
        selected = 0;
        dir = 1;
        now = new Date();
        phase = "open";
        uptime.running = true;
        Sfx.panel(true);
    }

    function close() {
        if (phase !== "open")
            return;
        phase = "closing";
        Sfx.panel(false);
    }

    property int dir: 1
    function select(i) {
        if (i === selected)
            return;
        dir = i > selected ? 1 : -1;
        selected = i;
    }

    property bool resumed: false
    onSelectedChanged: if (phase === "open" && !pending && actions[selected].key === "p" && Night.hook()) phase = "held"
    Connections {
        target: Night
        function onDarkChanged() { if (Night.dark && root.phase === "held") { root.pending = null; root.phase = "closed"; } }
        function onBusyChanged() { if (!Night.busy && root.phase === "held") { if (root.pending) { root.phase = "firing"; return; } root.resumed = true; root.phase = "open"; root.resumed = false; } }
    }

    function fire(i) {
        if (phase !== "open")
            return;
        pending = actions[i];
        selected = i;
        if (actions[i].key === "p" && Night.hook(actions[i].run)) {
            phase = "held";
            return;
        }
        phase = "firing";
        Sfx.tapAlt();
    }

    Process { id: runner }

    Timer {
        id: hideLater
        interval: 700
        onTriggered: if (root.phase === "firing") root.phase = "closed"
    }

    function finish() {
        const a = pending;
        pending = null;
        if (!a) {
            phase = "closed";
            return;
        }
        if (a.farewell) {
            phase = "closed";
            Sfx.sessionExit();
            Bye.run(a.run);
        } else {
            runner.command = a.run;
            runner.running = true;
            hideLater.restart();
        }
    }

    property string uptimeText: ""
    property date now: new Date()
    Timer {
        interval: 1000
        repeat: true
        running: root.phase === "open"
        onTriggered: root.now = new Date()
    }
    Process {
        id: uptime
        command: ["uptime", "-p"]
        stdout: StdioCollector {
            onStreamFinished: root.uptimeText = text.trim().replace(/^up\s+/, "")
        }
    }

    property real p: 0
    Behavior on p {
        NumberAnimation {
            duration: root.phase === "open" ? 420 : 300
            easing.type: root.phase === "open" ? Easing.OutCubic : Easing.InCubic
        }
    }
    onPhaseChanged: {
        if (phase === "open")
            p = 1;
        else if (phase === "closing")
            p = 0;
        else if (phase === "closed")
            p = 0;
        if (phase === "firing") {
            fade.restart();
        } else if (phase === "open") {
            fade.stop();
            fx = 0;
            if (!resumed)
                introAnim.restart();
        }
    }
    onPChanged: if (phase === "closing" && p === 0) phase = "closed"

    property real fx: 0
    property color tint: actions[selected].tint
    Behavior on tint { ColorAnimation { duration: 750; easing.type: Easing.InOutSine } }
    property real intro: 0
    NumberAnimation {
        id: introAnim
        target: root; property: "intro"
        from: 0; to: 1; duration: 1100
        easing.type: Easing.OutQuint
    }
    property real breath: 0
    SequentialAnimation on breath {
        running: root.phase === "open" || root.phase === "held"
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 3200; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: 3200; easing.type: Easing.InOutSine }
    }
    NumberAnimation {
        id: fade
        target: root; property: "fx"
        from: 0; to: 1; duration: 900
        easing.type: Easing.InOutCubic
        onFinished: root.finish()
    }
    PanelWindow {
        id: win
        WlrLayershell.namespace: "qs-power"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: (root.phase === "open" || root.phase === "held") && !root.screenOverride ? WlrKeyboardFocus.Exclusive
                                                          : WlrKeyboardFocus.None
        screen: root.screenOverride ?? Focus.screen
        visible: root.phase !== "closed"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"

        Item {
            id: stage
            anchors.fill: parent
            focus: true

            readonly property int count: root.actions.length
            readonly property bool firing: root.phase === "firing"

            Keys.onPressed: e => {
                if (root.phase !== "open")
                    return;
                const k = e.key;
                const n = stage.count;
                if (k === Qt.Key_Escape) {
                    root.close();
                } else if (k === Qt.Key_Left || k === Qt.Key_H || k === Qt.Key_Backtab) {
                    root.select((root.selected + n - 1) % n);
                } else if (k === Qt.Key_Right || k === Qt.Key_Tab) {
                    root.select((root.selected + 1) % n);
                } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
                    root.fire(root.selected);
                } else {
                    const t = e.text.toLowerCase();
                    const i = root.actions.findIndex(a => a.key === t);
                    if (i < 0)
                        return;
                    root.fire(i);
                }
                e.accepted = true;
            }

            Connections {
                target: root
                function onPhaseChanged() {
                    if (root.phase === "open")
                        stage.forceActiveFocus();
                }
            }

            Item {
                anchors.fill: parent

                Rectangle {
                    anchors.fill: parent
                    color: Qt.alpha(Colors.bg, 0.68)
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Colors.shadow(0.35) }
                        GradientStop { position: 0.35; color: Colors.shadow(0.0) }
                        GradientStop { position: 0.65; color: Colors.shadow(0.0) }
                        GradientStop { position: 1.0; color: Colors.shadow(0.45) }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: Colors.shadow(0.30) }
                        GradientStop { position: 0.25; color: Colors.shadow(0.0) }
                        GradientStop { position: 0.75; color: Colors.shadow(0.0) }
                        GradientStop { position: 1.0; color: Colors.shadow(0.30) }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
                property real acc: 0
                onWheel: w => {
                    if (root.phase !== "open")
                        return;
                    acc += w.angleDelta.y !== 0 ? w.angleDelta.y : w.angleDelta.x;
                    if (Math.abs(acc) < 120)
                        return;
                    const n = stage.count;
                    root.select(Math.max(0, Math.min(n - 1, root.selected + (acc > 0 ? -1 : 1))));
                    acc = 0;
                }
            }

            Item {
                id: scene
                anchors.fill: parent
                opacity: Math.min(1, root.p * 1.6)

                Item {
                    id: aura
                    width: 260
                    height: 110
                    x: stage.width / 2 - width / 2
                    y: figure.y + figure.height / 2 - height / 2
                    scale: (3.6 + 0.35 * root.breath) * (0.55 + 0.45 * root.intro) * (1 + 3 * root.fx)
                    opacity: (0.30 + 0.10 * root.breath) * root.intro + 0.35 * root.fx
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width
                        height: parent.height
                        radius: height / 2
                        color: root.tint
                        layer.enabled: true
                        layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 64 }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * 0.45
                        height: parent.height * 0.4
                        radius: height / 2
                        color: Qt.lighter(root.tint, 1.25)
                        opacity: 0.8
                        layer.enabled: true
                        layer.effect: MultiEffect { blurEnabled: true; blur: 1.0; blurMax: 48 }
                    }
                }

                Item {
                    id: figure
                    width: 330
                    height: 330
                    x: stage.width / 2 - width / 2
                    y: stage.height / 2 - height / 2 - 60 + 28 * (1 - root.p)

                    property int fromIdx: 0
                    property int toIdx: 0
                    property real mt: 1.5
                    property real fdir: 1
                    property real time: 0

                    Connections {
                        target: root
                        function onSelectedChanged() {
                            let start = 0;
                            if (figure.mt < 1 && root.selected === figure.fromIdx) {
                                figure.fromIdx = figure.toIdx;
                                start = 1 - figure.mt;
                            } else {
                                figure.fromIdx = figure.mt < 0.5 ? figure.fromIdx : figure.toIdx;
                            }
                            figure.toIdx = root.selected;
                            figure.fdir = root.dir;
                            morph.from = start;
                            morph.duration = 1150 * (1.5 - start) / 1.5;
                            morph.restart();
                        }
                        function onPhaseChanged() {
                            if (root.phase === "open") {
                                morph.stop();
                                figure.fromIdx = root.selected;
                                figure.toIdx = root.selected;
                                figure.mt = 1.5;
                            }
                        }
                    }
                    NumberAnimation {
                        id: morph
                        target: figure; property: "mt"
                        from: 0; to: 1.5; duration: 1150
                        easing.type: Easing.Linear
                    }
                    FrameAnimation {
                        running: root.phase !== "closed"
                        onTriggered: figure.time += frameTime
                    }

                    scale: (0.86 + 0.14 * root.intro) * (1 + 0.5 * root.fx)
                    opacity: stage.firing ? 1 - root.fx : 1

                    ShaderEffect {
                        anchors.fill: parent
                        anchors.margins: -70
                        fragmentShader: Qt.resolvedUrl("../design/shaders/powergoo.frag.qsb")
                        blending: true
                        property vector2d size: Qt.vector2d(width, height)
                        property real ia: figure.fromIdx
                        property real ib: figure.toIdx
                        property real t: figure.mt < 1 ? (1 - Math.cos(Math.PI * figure.mt)) / 2 : figure.mt
                        property real dir: figure.fdir
                        property real time: figure.time
                        property real flood: -0.22 * (1 - root.intro) + 0.5 * root.fx
                        property color colA: root.actions[figure.fromIdx].tint
                        property color colB: root.actions[figure.toIdx].tint
                    }

                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: 40
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.fire(root.selected)
                    }
                }

                Item {
                    id: caption
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: figure.y + figure.height + 6
                    width: 640
                    height: 30
                    opacity: stage.firing ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    property int shownIdx: 0
                    property int leavingIdx: -1
                    property real t: 1
                    property real leaveFrom: 1

                    Connections {
                        target: root
                        function onSelectedChanged() {
                            caption.leaveFrom = caption.t;
                            caption.leavingIdx = caption.shownIdx;
                            caption.shownIdx = root.selected;
                            swap.restart();
                        }
                        function onPhaseChanged() {
                            if (root.phase === "open") {
                                caption.shownIdx = root.selected;
                                caption.leavingIdx = -1;
                                caption.t = 1;
                            }
                        }
                    }
                    NumberAnimation {
                        id: swap
                        target: caption; property: "t"
                        from: 0; to: 1; duration: 520
                        easing.type: Easing.OutCubic
                    }

                    Column {
                        readonly property int idx: caption.leavingIdx
                        width: caption.width
                        spacing: 8
                        opacity: caption.leaveFrom * (1 - caption.t)
                        y: -8 * caption.t
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: parent.idx >= 0 ? root.actions[parent.idx].label : ""
                            font.family: Fonts.display
                            font.pixelSize: Fonts.larger
                            font.weight: Font.Normal
                            font.letterSpacing: 0.8
                            color: Colors.fg
                            opacity: 0.8
                        }
                    }
                    Column {
                        readonly property int idx: caption.shownIdx
                        width: caption.width
                        spacing: 8
                        opacity: caption.t
                        y: 8 * (1 - caption.t)
                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: parent.idx >= 0 ? root.actions[parent.idx].label : ""
                            font.family: Fonts.display
                            font.pixelSize: Fonts.larger
                            font.weight: Font.Normal
                            font.letterSpacing: 0.8
                            color: Colors.fg
                            opacity: 0.8
                        }
                    }
                }

                Item {
                    id: pager
                    readonly property real dot: 6
                    readonly property real step: 30
                    readonly property real r: 4.5
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: caption.y + caption.height + 26
                    width: (stage.count - 1) * step + dot
                    height: 20
                    opacity: stage.firing ? 0 : root.intro
                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    readonly property real targetX: dot / 2 + root.selected * step
                    readonly property bool live: root.phase === "open"
                    property real headX: targetX
                    property real tailX: targetX
                    property real tailHW: 9
                    Behavior on headX {
                        enabled: pager.live
                        NumberAnimation { duration: 340; easing.type: Easing.OutCubic }
                    }
                    Behavior on tailX {
                        enabled: pager.live
                        NumberAnimation { duration: 560; easing.type: Easing.InOutCubic }
                    }

                    property bool snapped: false
                    readonly property real gap: Math.abs(headX - tailX)
                    onGapChanged: {
                        if (gap > 54) snapped = true;
                        else if (gap < 4) snapped = false;
                    }
                    property real neck: snapped ? 0 : 1
                    Behavior on neck { NumberAnimation { duration: 140; easing.type: Easing.OutQuad } }

                    Repeater {
                        model: stage.count
                        Rectangle {
                            required property int index
                            x: index * pager.step
                            y: pager.height / 2 - height / 2
                            width: pager.dot
                            height: pager.dot
                            radius: width / 2
                            color: Colors.fg
                            opacity: 0.18
                        }
                    }

                    ShaderEffect {
                        anchors.fill: parent
                        anchors.margins: -18
                        fragmentShader: Qt.resolvedUrl("../design/shaders/wsgoo.frag.qsb")
                        blending: true
                        property vector2d size: Qt.vector2d(width, height)
                        property real cy: height / 2
                        property real r: pager.r
                        property real headX: pager.headX + 18
                        property real headHW: 9
                        property real tailX: pager.tailX + 18
                        property real tailHW: pager.tailHW
                        property real goo: 3.2
                        property real neck: pager.neck
                        property real glowK: 1.4
                        property color color: root.tint
                    }
                }

            }

            Rectangle {
                anchors.fill: parent
                color: "black"
                opacity: stage.firing ? Math.max(0, (root.fx - 0.25) / 0.75) : 0
            }
        }
    }

    IpcHandler {
        target: "power"
        function toggle(): string { root.toggle(); return root.phase; }
        function close(): string { root.close(); return root.phase; }
    }
}
