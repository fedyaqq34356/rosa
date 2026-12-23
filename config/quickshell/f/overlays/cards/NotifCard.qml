import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/overlays"
import "root:/reusables"
import "root:/services"

Item {
    id: card
    readonly property Item hero: mark
    readonly property real heroRadius: mark.face ? mark.width / 2 : 12
    property string notifApp: ""
    property string notifBody: ""
    property string notifSummary: ""
    property string notifImage: ""
    property string notifIcon: ""
    property color tint: Colors.accent
    property int count: 1
    property var msgs: []
    property bool critical: false

    readonly property bool expanded: card.near && !card.replying

    readonly property bool picture: avatar.status === Image.Ready && avatar.implicitHeight > 0
        && Math.abs(avatar.implicitWidth / avatar.implicitHeight - 1) > 0.22
    readonly property real picH: card.picture ? 128 : 0

    readonly property real wantH: Math.max(mark.height, chatModel.count > 1 ? appName.height + sender.height + words.spacing * 2 + chat.goal : words.implicitHeight)
        + (card.picture ? card.picH + 12 : 0)
        + (card.toolsH + 10) * card.toolsShow + 4
    property int page: 0
    property int total: 1

    property var live: null
    property bool tools: false
    property bool replying: false
    property bool near: true

    Timer {
        interval: 6000
        running: card.replying && !card.near && field.text === ""
        onTriggered: card.reply(false)
    }

    signal reply(bool on)
    signal done()

    readonly property var acts: {
        const a = card.live ? card.live.actions : null;
        const out = [];
        for (let i = 0; a && i < a.length; i++) {
            if (!a[i].text || a[i].text === "" || a[i].identifier === "default"
                || a[i].identifier === "inline-reply")
                continue;
            out.push(a[i]);
        }
        return out;
    }

    readonly property bool canReply: !!card.live && card.live.hasInlineReply === true
    readonly property bool hasTools: card.canReply || card.acts.length > 0

    readonly property real toolsH: 30
    property real toolsShow: card.tools && card.hasTools ? 1 : 0
    Behavior on toolsShow { NumberAnimation { duration: Motion.base; easing.type: Easing.OutCubic } }

    readonly property string iconSrc:
        card.notifIcon === "" ? ""
        : card.notifIcon.startsWith("/") ? "file://" + card.notifIcon
        : card.notifIcon.startsWith("file:") || card.notifIcon.startsWith("image:")
          ? card.notifIcon : Quickshell.iconPath(card.notifIcon, true)

    function openDefault() {
        const a = card.live ? card.live.actions : null;
        for (let i = 0; a && i < a.length; i++) {
            if (a[i].identifier === "default") {
                a[i].invoke();
                card.done();
                return;
            }
        }
    }

    function send() {
        const t = field.text.trim();
        if (t === "" || !card.live)
            return;
        card.live.sendInlineReply(t);
        card.sentText = t;
        field.text = "";
        card.sending = true;
        card.reply(false);
        sendFly.restart();
    }

    property bool sending: false
    property string sentText: ""
    property real flyP: 0

    SequentialAnimation {
        id: sendFly
        NumberAnimation { target: card; property: "flyP"; from: 0; to: 1; duration: 720; easing.type: Easing.InCubic }
        ScriptAction { script: { card.sending = false; card.done(); } }
    }

    Item {
        id: sentLayer
        anchors.fill: parent
        z: 50
        visible: card.sending

        Plate {
            id: sentBubble
            readonly property real lift: card.flyP
            readonly property real startY: tray.y + (tray.height - height) / 2
            readonly property real endY: -height - 22

            anchors.right: parent.right
            width: Math.min(sentLabel.implicitWidth + 26, parent.width * 0.78)
            height: Math.max(26, sentLabel.implicitHeight + 12)
            radius: 13
            color: card.tint
            y: startY + (endY - startY) * lift
            opacity: 1 - Math.max(0, (lift - 0.55) / 0.45)
            transform: Scale {
                origin.x: sentBubble.width
                origin.y: sentBubble.height
                xScale: 1 - 0.10 * Math.sin(Math.PI * Math.min(1, sentBubble.lift * 1.6)) + 0.06 * sentBubble.lift
                yScale: 1 + 0.12 * Math.sin(Math.PI * Math.min(1, sentBubble.lift * 1.6)) - 0.10 * sentBubble.lift
            }

            RectangularShadow {
                z: -1
                anchors.fill: parent
                radius: parent.radius
                blur: 18
                color: Colors.alpha(card.tint, 0.55)
            }

            Rectangle {
                width: 9
                height: 9
                rotation: 45
                radius: 2
                color: card.tint
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.bottom: parent.bottom
                anchors.bottomMargin: -3
                opacity: 1 - Math.min(1, sentBubble.lift * 3)
            }

            Text {
                id: sentLabel
                anchors.centerIn: parent
                width: Math.min(implicitWidth, sentBubble.width - 26)
                text: card.sentText
                color: "white"
                elide: Text.ElideRight
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: 13
                font.weight: Font.Medium
            }
        }
    }

    PhaseHold { active: card.visible; slow: true }

    property real enter: 1
    NumberAnimation {
        id: enterRun
        target: card; property: "enter"
        from: 0; to: 1; duration: 900
        easing.type: Easing.OutCubic
    }
    onVisibleChanged: if (card.visible) enterRun.restart()
    Component.onCompleted: {
        enterRun.restart();
        card.syncChat();
    }

    Rectangle {
        anchors.fill: parent
        anchors.margins: -11
        radius: Math.max(0, IslandConfig.s("radius") - 1)
        color: "transparent"
        antialiasing: true
        border.width: 1.6
        border.color: Colors.bad
        visible: card.critical
        property real p: 0.3
        opacity: p
        SequentialAnimation on p {
            running: card.critical && card.visible
            loops: Animation.Infinite
            paused: running && Stage.gaming
            NumberAnimation { to: 0.85; duration: 900; easing.type: Easing.InOutSine }
            NumberAnimation { to: 0.25; duration: 1100; easing.type: Easing.InOutSine }
        }
    }

    Item {
        id: top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Math.max(mark.height, words.implicitHeight)
        y: Math.max(0, (card.height - (card.toolsH + 10) * card.toolsShow
                        - card.picH - (card.picture ? 12 : 0) - top.height) / 2)
        transform: [
            Translate { id: pageShift },
            Translate { y: 10 * (1 - card.enter) },
            Scale { id: pageScale; origin.x: top.width / 2; yScale: pageScale.xScale }
        ]
        opacity: Math.min(1, card.enter * 1.4)

        TapHandler {
            enabled: !card.replying
            onTapped: (point) => {
                const p = chat.mapFromItem(top, point.position.x, point.position.y);
                const m = mark.mapFromItem(top, point.position.x, point.position.y);
                if (chatModel.count > 1 && (p.x >= 0 && p.y >= 0 && p.y <= chat.height + 8 || badge.contains(badge.mapFromItem(mark, m.x, m.y))))
                    card.spilled = !card.spilled;
                else
                    card.openDefault();
            }
        }

        Item {
            id: mark
            anchors.left: parent.left
            anchors.top: parent.top
            width: 42
            height: 42

            readonly property bool face: card.notifImage !== "" && avatar.status === Image.Ready && !card.picture
            readonly property bool logo: !mark.face && card.iconSrc !== ""
                                         && logoImg.status === Image.Ready

            scale: 0.5
            Component.onCompleted: mark.scale = 1
            Behavior on scale { Spring {} }

            Plate {
                anchors.fill: parent
                visible: !mark.face && !mark.logo
                radius: 12
                color: Qt.darker(card.tint, 1.15)

                Text {
                    anchors.centerIn: parent
                    text: NotifHistory.appLetter(card.notifApp)
                    color: "white"
                    font.family: Fonts.display
                    font.features: { "tnum": 1 }
                    font.pixelSize: 19
                    font.weight: Font.Bold
                }
            }

            IconImage {
                id: logoImg
                anchors.fill: parent
                visible: mark.logo
                source: card.iconSrc
                asynchronous: true
            }

            ClippingRectangle {
                anchors.fill: parent
                visible: mark.face
                radius: width / 2
                color: "transparent"

                Image {
                    id: avatar
                    anchors.fill: parent
                    source: card.notifImage
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 360
                    sourceSize.height: 360
                    asynchronous: true
                    smooth: true
                }
            }

            Rectangle {
                visible: mark.face && card.iconSrc !== ""
                width: 20
                height: 20
                radius: 6
                x: parent.width - width + 4
                y: parent.height - height + 4
                color: "black"

                IconImage {
                    anchors.fill: parent
                    anchors.margins: 1.5
                    source: card.iconSrc
                    asynchronous: true
                }
            }

            Plate {
                id: badge
                visible: card.count > 1
                height: 18
                width: Math.max(height, countText.implicitWidth + 10)
                radius: height / 2
                x: parent.width - width + 6
                y: -6
                color: card.tint
                border.width: 2
                border.color: "black"

                Text {
                    id: countText
                    anchors.centerIn: parent
                    text: card.count > 99 ? "99+" : card.count
                    color: "white"
                    font.family: Fonts.display
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    font.features: { "tnum": 1 }
                }

                Behavior on scale { Spring {} }
                Behavior on color { ColorAnimation { duration: Motion.slow } }
            }
        }

        Column {
            id: words
            anchors.left: mark.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.top: parent.top
            anchors.topMargin: words.implicitHeight < mark.height ? (mark.height - words.implicitHeight) / 2 : 0
            spacing: 2

            Text {
                id: appName
                width: parent.width
                text: card.notifApp + "  ·  " + I18n.t("isle.now")
                color: Colors.alpha(Colors.fg, 0.45)
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: 11
                font.letterSpacing: 0.2
                elide: Text.ElideRight
            }

            Text {
                id: sender
                width: parent.width
                text: card.notifSummary
                color: Colors.fg
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: 14
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }

            Text {
                id: bodyText
                width: parent.width
                visible: bodyText.text !== "" && chatModel.count <= 1
                text: card.notifBody
                color: Colors.alpha(Colors.fg, 0.68)
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: 12
                lineHeight: 1.15
                wrapMode: Text.WordWrap
                elide: Text.ElideRight
                maximumLineCount: card.expanded ? 6 : 2
                transform: Translate { id: bodyShift }
            }

            Item {
                id: chat
                width: parent.width
                visible: chatModel.count > 1
                height: flow.height + 3 + (chatModel.count > 1 ? 7 * (1 - chat.k) : 0)
                property real k: card.spilled ? 1 : 0
                Behavior on k { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }
                readonly property real goal: {
                    if (chatModel.count < 2) return chat.height;
                    let h = 3 + (card.spilled ? 0 : 7);
                    for (let i = 0; i < drops.count; i++) {
                        const d = drops.itemAt(i);
                        if (d && (d.last || card.spilled)) h += d.full;
                    }
                    return h;
                }

                Repeater {
                    model: Math.max(0, Math.min(2, chatModel.count - 1))
                    delegate: Rectangle {
                        required property int index
                        readonly property Item face: drops.count > 0 ? drops.itemAt(drops.count - 1) : null
                        z: -1 - index
                        x: 8 + index * 8
                        width: Math.max(12, (face ? face.wide : 40) - x * 2)
                        height: 12
                        radius: 6
                        y: 3 + flow.height - 4 - height + 3.5 * (index + 1) * (1 - chat.k)
                        color: Qt.tint("#000000", Colors.alpha(card.tint, 0.26 - 0.10 * index))
                        opacity: 1 - chat.k
                    }
                }

                Column {
                    id: flow
                    y: 3
                    width: parent.width
                    Repeater {
                        id: drops
                        model: chatModel
                        delegate: Item {
                            id: bubble
                            required property string t
                            required property int index
                            readonly property bool last: bubble.index === chatModel.count - 1
                            readonly property real full: bubbleText.height + 14
                            readonly property real wide: Math.min(chat.width, bubbleText.implicitWidth + 22)
                            property bool born: false
                            property real p: bubble.born && (bubble.last || card.spilled) ? 1 : 0
                            Component.onCompleted: bubble.born = true
                            Behavior on p {
                                SequentialAnimation {
                                    PauseAnimation { duration: bubble.last ? 0 : Math.min(240, (card.spilled ? chatModel.count - 1 - bubble.index : bubble.index) * 40) }
                                    NumberAnimation { duration: 560; easing.type: Easing.InOutCubic }
                                }
                            }
                            width: chat.width
                            height: bubble.full * bubble.p
                            visible: bubble.p > 0.001

                            Rectangle {
                                width: bubble.wide * (0.72 + 0.28 * bubble.p)
                                height: Math.max(0, (bubble.full - 4) * bubble.p)
                                radius: Math.min(13, height / 2)
                                color: Qt.tint("#000000", bubble.last ? Colors.alpha(card.tint, 0.20) : Qt.rgba(1, 1, 1, 0.09))
                                border.width: bubble.last ? 1 : 0
                                border.color: Colors.alpha(card.tint, 0.32)
                                Behavior on color { ColorAnimation { duration: 420 } }
                            }
                            Text {
                                id: bubbleText
                                x: 11
                                y: 5 * bubble.p
                                width: chat.width - 22
                                opacity: Math.max(0, bubble.p * 2.2 - 1.2)
                                text: bubble.t
                                color: Colors.alpha(Colors.fg, bubble.last ? 0.92 : 0.76)
                                font.family: Fonts.display
                                font.features: { "tnum": 1 }
                                font.pixelSize: 12
                                wrapMode: Text.WordWrap
                                elide: Text.ElideRight
                                maximumLineCount: bubble.last ? (card.expanded ? (card.spilled && chatModel.count > 4 ? 3 : 5) : 2) : chatModel.count > 4 ? 1 : 2
                            }
                        }
                    }
                }
            }
        }
    }

    property bool spilled: false
    readonly property string chatKey: card.notifApp + "\n" + card.notifSummary
    onChatKeyChanged: card.spilled = false
    Timer { interval: 5000; running: card.spilled && !card.near; onTriggered: card.spilled = false }

    ListModel { id: chatModel }

    onMsgsChanged: card.syncChat()

    function syncChat() {
        const m = card.msgs && card.msgs.length > 0 ? card.msgs : [card.notifBody];
        const n = chatModel.count;
        if (n > 0 && m.length >= 2 && chatModel.get(n - 1).t === m[m.length - 2]) {
            chatModel.append({ t: m[m.length - 1] });
            while (chatModel.count > 8)
                chatModel.remove(0);
            return;
        }
        chatModel.clear();
        for (const x of m.slice(-8))
            chatModel.append({ t: x });
    }

    ClippingRectangle {
        id: pic
        visible: card.picture
        anchors.left: parent.left
        anchors.right: parent.right
        y: top.y + top.height + 12
        height: card.picH
        radius: 16
        color: Qt.rgba(1, 1, 1, 0.05)
        opacity: card.enter

        Image {
            anchors.fill: parent
            source: card.picture ? card.notifImage : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: 720
            smooth: true
        }
    }

    Item {
        id: tray
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: card.toolsH
        visible: card.toolsShow > 0.01 && !card.sending
        opacity: Math.min(1, card.toolsShow * 1.4)
        transform: [
            Translate { y: 10 * (1 - card.toolsShow) },
            Scale {
                origin.x: tray.width / 2
                origin.y: tray.height
                xScale: 0.82 + 0.18 * card.toolsShow
                yScale: 0.25 + 0.75 * card.toolsShow
            }
        ]

        Row {
            anchors.fill: parent
            spacing: 6
            visible: !card.replying

            readonly property int n: (card.canReply ? 1 : 0) + card.acts.length
            readonly property real each: n > 0 ? (width - spacing * (n - 1)) / n : 0

            NotifKey {
                visible: card.canReply
                width: parent.each
                height: parent.height
                tint: card.tint
                lead: true
                label: I18n.t("isle.reply")
                onHit: card.reply(true)
            }

            Repeater {
                model: card.acts
                NotifKey {
                    required property var modelData
                    width: parent.each
                    height: parent.height
                    tint: card.tint
                    label: modelData.text
                    onHit: {
                        modelData.invoke();
                        card.done();
                    }
                }
            }
        }

        Plate {
            anchors.fill: parent
            visible: card.replying
            radius: height / 2
            color: Colors.alpha(Colors.fg, 0.10)
            border.width: 1
            border.color: Colors.alpha(card.tint, 0.55)

            TextInput {
                id: field
                anchors.left: parent.left
                anchors.right: sendKey.left
                anchors.leftMargin: 14
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                color: Colors.fg
                selectionColor: Colors.alpha(card.tint, 0.5)
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: 13
                clip: true

                Keys.onReturnPressed: card.send()
                Keys.onEnterPressed: card.send()
                Keys.onEscapePressed: card.reply(false)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: field.text === ""
                    text: card.live && card.live.inlineReplyPlaceholder
                          ? card.live.inlineReplyPlaceholder : I18n.t("isle.replyHint")
                    color: Colors.alpha(Colors.fg, 0.35)
                    font: field.font
                }
            }

            Plate {
                id: sendKey
                anchors.right: parent.right
                anchors.rightMargin: 3
                anchors.verticalCenter: parent.verticalCenter
                width: parent.height - 6
                height: width
                radius: width / 2
                color: field.text.trim() === "" ? Colors.alpha(Colors.fg, 0.15) : card.tint
                scale: sendTap.pressed ? 0.88 : 1
                Behavior on color { ColorAnimation { duration: Motion.fast } }
                Behavior on scale { Spring {} }

                Text {
                    anchors.centerIn: parent
                    text: "󰁝"
                    color: "white"
                    font.family: Fonts.glyph
                    font.pixelSize: 14
                }

                TapHandler { id: sendTap; onTapped: card.send() }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
        }
    }

    property string pendingBody: ""

    onCountChanged: {
        if (card.count <= 1)
            return;
        badge.scale = 1.45;
        badge.scale = 1;
    }

    onNotifBodyChanged: {
        if (card.count <= 1) {
            bodyText.text = card.notifBody;
            return;
        }
        card.pendingBody = card.notifBody;
        swap.restart();
    }

    SequentialAnimation {
        id: swap
        ParallelAnimation {
            NumberAnimation { target: bodyText; property: "opacity"; to: 0; duration: 180; easing.type: Easing.InOutCubic }
            NumberAnimation { target: bodyShift; property: "y"; to: -5; duration: 180; easing.type: Easing.InOutCubic }
        }
        ScriptAction {
            script: {
                bodyText.text = card.pendingBody;
                card.pendingBody = "";
                bodyShift.y = 7;
            }
        }
        ParallelAnimation {
            NumberAnimation { target: bodyText; property: "opacity"; to: 1; duration: 420; easing.type: Easing.OutCubic }
            NumberAnimation { target: bodyShift; property: "y"; to: 0; duration: 520; easing.type: Easing.OutCubic }
        }
    }

    property int lastPage: 0
    onPageChanged: {
        const dir = card.page > card.lastPage ? 1 : -1;
        card.lastPage = card.page;
        pageIn.dir = dir;
        pageIn.restart();
    }

    ParallelAnimation {
        id: pageIn
        property int dir: 1
        NumberAnimation { target: pageShift; property: "y"; from: 12 * pageIn.dir; to: 0; duration: 520; easing.type: Easing.OutCubic }
        NumberAnimation { target: pageScale; property: "xScale"; from: 0.97; to: 1; duration: 520; easing.type: Easing.OutCubic }
    }

    onReplyingChanged: {
        if (card.replying)
            Qt.callLater(() => field.forceActiveFocus());
        else
            field.text = "";
    }
}
