import Quickshell.Widgets
import QtQuick
import "root:/design"
import "root:/services"

Rectangle {
    property string label: ""
    width: kc.implicitWidth + 14
    height: 20
    radius: 6
    color: Colors.alpha(Colors.fgDim, 0.08)
    border.width: 1
    border.color: Colors.alpha(Colors.fgDim, 0.18)
    Text {
        id: kc
        anchors.centerIn: parent
        text: parent.label
        color: Colors.fg
        opacity: 0.8
        font.family: Fonts.mono
        font.pixelSize: Fonts.tiny
    }
}
