import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: hand

    property bool open: false
    property bool seen: false
    property real mx: 0
    property real my: 0
    readonly property bool over: hand.open && hand.seen && hand.hit(hand.mx, hand.my)
    property real level: 0
    readonly property bool busy: pour.running

    function hit(x, y) {
        return hand.open && x > -14 && x < hand.width + 24 && y > -24 && y < hand.height + 30;
    }
    function swallow() { pour.restart(); }

    width: 98
    height: 192
    visible: rise.value > 0.004
    onVisibleChanged: if (!hand.visible) hand.level = 0

    MorphSpring {
        id: rise
        target: hand.open || pour.running ? 1 : 0
        response: 0.55
        damping: 0.86
        closeMs: 380
    }
    property real lean: hand.over ? 1 : 0
    Behavior on lean { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

    SequentialAnimation {
        id: pour
        NumberAnimation { target: hand; property: "level"; from: 0; to: 1; duration: 820; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 260 }
    }

    Item {
        anchors.fill: parent
        opacity: Math.min(1, rise.value * 1.6)
        transform: [
            Rotation { origin.x: 0; origin.y: hand.height; angle: -14 * (1 - rise.value) + 3 * hand.lean },
            Translate { x: -118 * (1 - rise.value) + 5 * hand.lean; y: 10 * (1 - rise.value) }
        ]

        Rectangle {
            anchors.fill: parent
            radius: 22
            color: "#000000"
            border.width: 1.5
            border.color: Colors.alpha(hand.over || pour.running ? Colors.accent : Colors.fg, hand.over || pour.running ? 0.85 : 0.24)
            Behavior on border.color { ColorAnimation { duration: 260 } }
        }
        Item {
            id: glass
            anchors.fill: parent
            anchors.margins: 6
            clip: true
            Rectangle {
                width: parent.width
                height: parent.height
                radius: 16
                y: parent.height * (1 - Math.max(hand.level, 0.16 * hand.lean))
                color: Colors.accent
                opacity: 0.8
            }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 13
            width: 22
            height: 6
            radius: 3
            color: Colors.alpha(Colors.fg, 0.22)
        }
        Text {
            anchors.centerIn: parent
            width: parent.width - 20
            text: Phone.name
            color: hand.level > 0.5 ? Colors.bg : Colors.fg
            Behavior on color { ColorAnimation { duration: 200 } }
            font.family: Fonts.display
            font.pixelSize: 12
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
        }
    }
}
