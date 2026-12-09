import QtQuick

Item {
    id: cell

    property string value: "0"
    property alias font: probe.font
    property color color: "white"

    property string shown: ""
    property string leaving: ""
    property real roll: 1

    implicitWidth: probe.implicitWidth
    implicitHeight: probe.implicitHeight
    clip: false

    Text {
        id: probe
        visible: false
        text: "0"
    }

    onValueChanged: {
        if (cell.shown === "") {
            cell.shown = cell.value;
            return;
        }
        if (cell.value === cell.shown)
            return;
        cell.leaving = cell.shown;
        cell.shown = cell.value;
        cell.roll = 0;
        rollAnim.restart();
    }

    Component.onCompleted: cell.shown = cell.value

    NumberAnimation {
        id: rollAnim
        target: cell
        property: "roll"
        from: 0
        to: 1
        duration: 900
        easing.type: Easing.InOutCubic
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: -cell.height * 0.35 * cell.roll
        text: cell.leaving
        font: probe.font
        color: cell.color
        opacity: (1 - cell.roll) * (cell.roll < 1 ? 1 : 0)
        scale: 1 - 0.08 * cell.roll
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        y: cell.height * 0.35 * (1 - cell.roll)
        text: cell.shown
        font: probe.font
        color: cell.color
        opacity: cell.roll
        scale: 0.92 + 0.08 * cell.roll
    }
}
