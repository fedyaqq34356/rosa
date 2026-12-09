import QtQuick

Rectangle {
    id: root

    width: 1920
    height: 1080
    color: "black"

    readonly property bool ru: /^(ru|uk|be)/.test(Qt.locale().name)
    readonly property string display: "Adwaita Sans"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property color ink: "#f4eef6"
    readonly property color rose: "#ff5c8c"
    readonly property color amber: "#ffa947"
    readonly property color bad: "#ff5a5a"

    function clamp01(x) { return Math.max(0, Math.min(1, x)); }
    function mix(a, b, t) { return a + (b - a) * t; }
    function inOut(t) { t = root.clamp01(t); return t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2; }
    function outCubic(t) { t = root.clamp01(t); return 1 - Math.pow(1 - t, 3); }
    function inCubic(t) { t = root.clamp01(t); return t * t * t; }
    function sine(t) { t = root.clamp01(t); return -(Math.cos(Math.PI * t) - 1) / 2; }
    function phase(t, a, b) { return root.clamp01((t - a) / (b - a)); }

    property real time: 0
    property real intro: 0
    property real pour: 0
    property real gather: 0
    property real failT: 0
    property real exitT: 0
    property real wideT: root.awake ? 1 : 0
    property real powerT: root.powerOpen ? 1 : 0
    property real rippleAge: 3
    property real rippleX: width / 2
    property real rippleY: height / 2
    property real rippleStrength: 0
    property real rippleBad: 0

    property bool awake: false
    property bool busy: false
    property bool powerOpen: false
    property bool done: false
    property string notice: ""
    property var now: new Date()
    property alias password: field.text

    Behavior on wideT { NumberAnimation { duration: 650; easing.type: Easing.InOutCubic } }
    Behavior on powerT { NumberAnimation { duration: 520; easing.type: Easing.InOutCubic } }

    property int sessionIndex: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    readonly property string userName: userModel.lastUser !== "" ? userModel.lastUser
        : (users.count > 0 && users.itemAt(0) ? users.itemAt(0).login : "")

    Repeater {
        id: sessions
        model: sessionModel
        delegate: Item { required property string name; readonly property string label: name }
    }

    Repeater {
        id: users
        model: userModel
        delegate: Item {
            required property string name
            required property string realName
            readonly property string login: name
            readonly property string real: realName
        }
    }

    readonly property string sessionName: {
        const it = sessions.count > root.sessionIndex ? sessions.itemAt(root.sessionIndex) : null;
        return it ? it.label : "";
    }

    readonly property string realName: {
        for (let i = 0; i < users.count; i++) {
            const it = users.itemAt(i);
            if (it && it.login === root.userName)
                return it.real !== "" ? it.real : it.login;
        }
        return root.userName;
    }

    readonly property real isleRestW: 132
    readonly property real isleWideW: 320
    readonly property real isleRestH: 36
    readonly property real islePowerH: 112
    readonly property real isleTop: 14

    readonly property real formT: root.outCubic(root.phase(root.intro, 0.16, 0.36))
    readonly property real fallT: root.outCubic(root.phase(root.intro, 0.0, 0.20))
    readonly property real exitE: root.inOut(root.exitT)

    readonly property real isleW0: root.mix(root.isleRestW, root.isleWideW, root.wideT)
    readonly property real isleH0: root.mix(root.isleRestH, root.islePowerH, root.powerT)
    readonly property real isleHW: root.mix(root.mix(7, root.isleW0 / 2, root.formT), root.width * 0.8, root.exitE)
    readonly property real isleHH: root.mix(root.mix(7, root.isleH0 / 2, root.formT), root.height * 0.8, root.exitE)
    readonly property real isleCY: root.mix(root.mix(-30, root.isleTop + root.isleH0 / 2, root.fallT), root.height / 2, root.exitE)
    readonly property real isleRad: Math.min(root.isleHH, root.mix(18, 26, root.powerT))

    readonly property real cardW: 380
    readonly property real cardH: 60
    readonly property real cardTargetY: root.height * 0.58
    readonly property real pourE: root.inOut(root.pour)
    readonly property real cardCY: root.mix(root.isleCY, root.cardTargetY, root.pourE)
    readonly property real dropSize: 20
    readonly property real spreadT: root.inOut(root.phase(root.pour, 0.62, 1.0))
    readonly property real cardHW: root.pour < 0.62
        ? root.mix(root.isleHH * 0.6, root.dropSize, root.sine(root.pour / 0.62))
        : root.mix(root.dropSize, root.cardW / 2, root.spreadT)
    readonly property real cardHH: root.pour < 0.62
        ? root.mix(root.isleHH * 0.6, root.dropSize, root.sine(root.pour / 0.62))
        : root.mix(root.dropSize, root.cardH / 2, root.outCubic(root.phase(root.pour, 0.62, 0.85)))
    readonly property real neckR: root.pour > 0.02 && root.pour < 0.74
        ? 4.2 * Math.pow(Math.sin(Math.PI * root.pour / 0.74), 0.7) : 0
    readonly property real cardShow: root.outCubic(root.phase(root.pour, 0.82, 1.0))

    readonly property real dropY: root.cardTargetY + root.mix(0, 110, root.inCubic(root.failT))
    readonly property real dropR: root.failT > 0 && root.failT < 1
        ? root.mix(7, 2, root.failT) * Math.min(1, root.failT * 8) : 0

    property real doneFade: root.done ? 1 : 0
    Behavior on doneFade { NumberAnimation { duration: 300 } }
    readonly property real clockShow: root.outCubic(root.phase(root.intro, 0.42, 0.78))
        * (1 - root.outCubic(root.phase(root.pour, 0.0, 0.45))) * (1 - root.doneFade)

    function wake() {
        if (root.done || root.intro < 0.4)
            return;
        idle.restart();
        if (!root.awake) {
            root.awake = true;
            root.pourTo(1);
        }
    }

    function rest() {
        if (root.busy || root.done)
            return;
        root.awake = false;
        root.powerOpen = false;
        field.text = "";
        root.pourTo(0);
    }

    function pourTo(v) {
        pourAnim.stop();
        pourAnim.from = root.pour;
        pourAnim.to = v;
        pourAnim.duration = Math.max(1, Math.abs(v - root.pour) * (v > root.pour ? 1500 : 1100));
        pourAnim.start();
    }

    function ripple(x, y, strength, bad) {
        root.rippleX = x;
        root.rippleY = y;
        root.rippleStrength = strength;
        root.rippleBad = bad ? 1 : 0;
        rippleAnim.restart();
    }

    function submit() {
        if (root.busy || root.done || field.text === "" || root.pour < 0.95)
            return;
        root.busy = true;
        root.notice = "";
        gatherAnim.restart();
        sddm.login(root.userName, field.text, root.sessionIndex);
    }

    function cycleSession() {
        if (sessions.count > 1)
            root.sessionIndex = (root.sessionIndex + 1) % sessions.count;
    }

    FrameAnimation {
        running: true
        onTriggered: root.time += frameTime
    }

    property bool liveClock: true

    function replay() {
        okRun.stop();
        failRun.stop();
        pourAnim.stop();
        root.done = false;
        root.busy = false;
        root.awake = false;
        root.powerOpen = false;
        root.exitT = 0;
        root.pour = 0;
        root.gather = 0;
        root.failT = 0;
        root.notice = "";
        field.text = "";
        root.intro = 0;
        introAnim.restart();
    }

    Timer {
        interval: 1000
        running: root.liveClock
        repeat: true
        onTriggered: root.now = new Date()
    }

    Timer {
        id: idle
        interval: 40000
        onTriggered: root.rest()
    }

    Timer {
        id: noticeTimer
        interval: 2800
        onTriggered: root.notice = ""
    }

    NumberAnimation on intro {
        id: introAnim
        from: 0
        to: 1
        duration: 3400
        running: true
    }

    NumberAnimation {
        id: pourAnim
        target: root
        property: "pour"
    }

    NumberAnimation {
        id: rippleAnim
        target: root
        property: "rippleAge"
        from: 0
        to: 3
        duration: 3000
    }

    NumberAnimation {
        id: gatherAnim
        target: root
        property: "gather"
        from: 0
        to: 1
        duration: 520
        easing.type: Easing.InOutCubic
    }

    SequentialAnimation {
        id: failRun
        ScriptAction { script: root.ripple(root.width / 2, root.cardTargetY, 0.9, true) }
        NumberAnimation { target: root; property: "failT"; from: 0; to: 1; duration: 1150; easing.type: Easing.Linear }
        ScriptAction { script: { field.text = ""; root.failT = 0; root.gather = 0; } }
    }

    SequentialAnimation {
        id: okRun
        ScriptAction { script: { root.done = true; root.powerOpen = false; } }
        PauseAnimation { duration: 180 }
        ScriptAction { script: root.pourTo(0) }
        PauseAnimation { duration: 900 }
        NumberAnimation { target: root; property: "exitT"; from: 0; to: 1; duration: 1100; easing.type: Easing.Linear }
    }

    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false;
            root.notice = root.ru ? "неверный пароль" : "wrong password";
            noticeTimer.restart();
            failRun.restart();
        }
        function onLoginSucceeded() {
            root.busy = false;
            okRun.restart();
        }
    }

    ShaderEffect {
        id: scene
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("shaders/scene.frag.qsb")

        property vector2d size: Qt.vector2d(width, height)
        property real t: root.time
        property real isleR: root.mix(root.isleRad, Math.min(root.width, root.height) * 0.5, root.exitE)
        property vector4d isle: Qt.vector4d(root.width / 2, root.isleCY, root.isleHW, root.isleHH)
        property vector4d card: Qt.vector4d(root.width / 2, root.cardCY, Math.max(1, root.cardHW), Math.max(1, root.cardHH))
        property vector4d drop: Qt.vector4d(root.width / 2, root.dropY, root.dropR, 0)
        property vector4d ripple: Qt.vector4d(root.rippleX, root.rippleY, root.rippleAge, root.rippleStrength)
        property real cardR: Math.min(root.cardHW, root.cardHH)
        property real neck: root.neckR
        property real k: 26
        property real hot: Math.sin(Math.PI * root.failT) * 0.9
        property real reveal: root.inOut(root.phase(root.intro, 0.30, 0.95)) * Math.hypot(root.width, root.height) * 1.15
        property real wake: root.cardShow * (1 - root.exitE)
        property real ink: root.exitE
        property real rippleBad: root.rippleBad
    }

    Item {
        id: clock
        width: parent.width
        height: 260
        y: root.height * 0.40 - 150 - 70 * root.outCubic(root.phase(root.pour, 0, 0.5))
            + 26 * (1 - root.clockShow)
        opacity: root.clockShow

        readonly property string hh: Qt.formatTime(root.now, "hh")
        readonly property string mm: Qt.formatTime(root.now, "mm")

        Row {
            id: digits
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 2

            Repeater {
                model: 5
                Item {
                    required property int index
                    width: index === 2 ? colon.implicitWidth + 18 : cell.implicitWidth
                    height: cell.implicitHeight

                    Digit {
                        id: cell
                        visible: index !== 2
                        anchors.centerIn: parent
                        value: index < 2 ? clock.hh.charAt(index) : clock.mm.charAt(index - 3)
                        color: root.ink
                        font.family: root.display
                        font.pixelSize: 168
                        font.weight: Font.Thin
                        font.features: { "tnum": 1 }
                    }

                    Text {
                        id: colon
                        visible: index === 2
                        anchors.centerIn: parent
                        anchors.verticalCenterOffset: -8
                        text: ":"
                        color: root.ink
                        opacity: 0.35 + 0.35 * (0.5 + 0.5 * Math.cos(root.time * Math.PI))
                        font.family: root.display
                        font.pixelSize: 150
                        font.weight: Font.Thin
                    }
                }
            }
        }

        Text {
            id: dateLine
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: digits.bottom
            anchors.topMargin: 2
            readonly property string full: Qt.locale().toString(root.now, "dddd · d MMMM").toLowerCase()
            readonly property int typed: Math.floor(root.phase(root.intro, 0.60, 0.92) * full.length)
            text: full.substring(0, typed) + (typed < full.length && typed > 0 ? "▍" : "")
            color: root.ink
            opacity: 0.62
            font.family: root.mono
            font.pixelSize: 15
            font.letterSpacing: 4
        }
    }

    Item {
        id: isleFace
        x: root.width / 2 - root.isleHW
        y: root.isleCY - root.isleHH
        width: root.isleHW * 2
        height: root.isleHH * 2
        opacity: root.formT * (1 - root.exitE * 3)

        Text {
            id: lockGlyph
            x: parent.width / 2 - width / 2
            y: root.isleRestH / 2 - height / 2
            text: root.busy ? "󰦝" : root.done ? "󰌿" : "󰌾"
            color: root.ink
            opacity: 0.88
            font.family: root.mono
            font.pixelSize: 15
        }

        Text {
            id: sessionLabel
            anchors.left: parent.left
            anchors.leftMargin: 20
            y: root.isleRestH / 2 - height / 2
            text: root.sessionName.toLowerCase()
            color: root.ink
            opacity: root.wideT * (sessionHover.hovered ? 1 : 0.6)
            visible: opacity > 0.01
            font.family: root.mono
            font.pixelSize: 12
            font.letterSpacing: 1
            HoverHandler { id: sessionHover; cursorShape: sessions.count > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor }
            TapHandler { onTapped: { root.wake(); root.cycleSession(); } }
        }

        Text {
            id: powerGlyph
            anchors.right: parent.right
            anchors.rightMargin: 20
            y: root.isleRestH / 2 - height / 2
            text: "󰐥"
            color: root.powerOpen ? root.rose : root.ink
            opacity: root.wideT * (powerHover.hovered || root.powerOpen ? 1 : 0.6)
            visible: opacity > 0.01
            font.family: root.mono
            font.pixelSize: 15
            Behavior on color { ColorAnimation { duration: 300 } }
            HoverHandler { id: powerHover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: { root.wake(); root.powerOpen = !root.powerOpen; } }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.isleRestH + 6 - 10 * (1 - root.powerT)
            spacing: 34
            opacity: root.outCubic(root.phase(root.powerT, 0.45, 1))
            visible: opacity > 0.01

            Repeater {
                model: [
                    { glyph: "󰐥", label: root.ru ? "выключить" : "power off", act: "off", ok: sddm.canPowerOff },
                    { glyph: "󰜉", label: root.ru ? "перезагрузить" : "restart", act: "reboot", ok: sddm.canReboot },
                    { glyph: "󰤄", label: root.ru ? "сон" : "sleep", act: "suspend", ok: sddm.canSuspend }
                ]

                Column {
                    required property var modelData
                    visible: modelData.ok
                    spacing: 6
                    opacity: hov.hovered ? 1 : 0.62

                    Behavior on opacity { NumberAnimation { duration: 200 } }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.glyph
                        color: hov.hovered ? root.rose : root.ink
                        font.family: root.mono
                        font.pixelSize: 22
                        Behavior on color { ColorAnimation { duration: 200 } }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: modelData.label
                        color: root.ink
                        font.family: root.mono
                        font.pixelSize: 10
                        font.letterSpacing: 1
                    }

                    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            if (modelData.act === "off") sddm.powerOff();
                            else if (modelData.act === "reboot") sddm.reboot();
                            else sddm.suspend();
                        }
                    }
                }
            }
        }
    }

    Text {
        id: nameLine
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.cardTargetY - root.cardH / 2 - 52 + 12 * (1 - root.cardShow)
        text: root.realName
        color: root.ink
        opacity: root.cardShow * (1 - root.exitE) * 0.92
        font.family: root.display
        font.pixelSize: 22
        font.weight: Font.Light
        font.letterSpacing: 2
    }

    Item {
        id: cardFace
        x: root.width / 2 - root.cardW / 2
        y: root.cardTargetY - root.cardH / 2
        width: root.cardW
        height: root.cardH
        opacity: root.cardShow * (root.done ? 1 - root.outCubic(root.phase(1 - root.pour, 0, 0.3)) : 1)

        Text {
            id: hint
            anchors.centerIn: parent
            readonly property string full: root.ru ? "пароль" : "password"
            readonly property int typed: Math.floor(root.phase(root.pour, 0.86, 1.0) * full.length)
            text: full.substring(0, typed)
            visible: field.text === "" && root.failT === 0
            color: root.ink
            opacity: 0.32
            font.family: root.mono
            font.pixelSize: 13
            font.letterSpacing: 5
        }

        Repeater {
            model: ListModel { id: dotsModel }

            Rectangle {
                required property int index
                readonly property real spread: (index - (field.text.length - 1) / 2) * 15
                x: cardFace.width / 2 - width / 2 + spread * (1 - root.gather)
                y: cardFace.height / 2 - height / 2
                width: 9
                height: 9
                radius: 4.5
                color: root.ink
                opacity: root.failT > 0 ? 0 : 1
                scale: root.busy ? 1 + 0.45 * root.gather * (0.5 + 0.5 * Math.sin(root.time * 5)) : grow
                property real grow: 0
                Component.onCompleted: grow = 1
                Behavior on grow { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
            }
        }

        Rectangle {
            id: go
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 36
            height: 36
            radius: 18
            color: field.text !== "" ? root.rose : Qt.rgba(1, 1, 1, 0.08)
            opacity: root.busy ? 0.4 : 1
            Behavior on color { ColorAnimation { duration: 380; easing.type: Easing.InOutCubic } }

            Text {
                anchors.centerIn: parent
                text: "󰁔"
                color: field.text !== "" ? "#1a0910" : root.ink
                font.family: root.mono
                font.pixelSize: 17
                Behavior on color { ColorAnimation { duration: 380 } }
            }

            HoverHandler { cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: root.submit() }
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.cardTargetY + root.cardH / 2 + 22
        text: root.notice !== "" ? root.notice
            : keyboard.capsLock ? "caps lock" : ""
        color: root.notice !== "" ? root.bad : root.amber
        opacity: text !== "" ? root.cardShow * 0.85 : 0
        font.family: root.mono
        font.pixelSize: 12
        font.letterSpacing: 3
        Behavior on opacity { NumberAnimation { duration: 400 } }
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        property point last: Qt.point(-1, -1)
        onPositionChanged: (mouse) => {
            if (last.x >= 0 && Math.hypot(mouse.x - last.x, mouse.y - last.y) > 8)
                root.wake();
            last = Qt.point(mouse.x, mouse.y);
        }
        onClicked: {
            root.wake();
            if (root.powerOpen)
                root.powerOpen = false;
            field.forceActiveFocus();
        }
    }

    TextInput {
        id: field
        width: 1
        height: 1
        opacity: 0
        focus: true
        echoMode: TextInput.Password
        enabled: !root.busy && !root.done
        property int lastLen: 0

        onTextChanged: {
            while (dotsModel.count < text.length)
                dotsModel.append({ k: 0 });
            while (dotsModel.count > text.length)
                dotsModel.remove(dotsModel.count - 1);
            if (text.length > lastLen) {
                root.wake();
                const spread = (text.length - 1) / 2 * 15;
                root.ripple(root.width / 2 + spread, root.cardTargetY, 0.35, false);
            }
            lastLen = text.length;
        }

        Keys.onPressed: (event) => {
            if (event.key === Qt.Key_Escape) {
                if (root.powerOpen)
                    root.powerOpen = false;
                else
                    root.rest();
                event.accepted = true;
                return;
            }
            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                if (!root.awake)
                    root.wake();
                else
                    root.submit();
                event.accepted = true;
                return;
            }
            root.wake();
            event.accepted = false;
        }
    }
}
