import Quickshell.Widgets
import QtQuick
import "root:/design"
import "root:/services"

Text {
    id: sh
    property string label: ""
    property string key: ""
    property var ctl: null
    property color hue: Colors.accent
    readonly property bool on: sh.ctl && sh.ctl.sortBy === sh.key
    y: 6
    text: sh.label + (sh.on ? (sh.ctl.reversed ? "  󰁝" : "  󰁅") : "")
    color: sh.on ? sh.hue : Colors.fgDim
    opacity: sh.on ? 0.9 : 0.5
    font.family: Fonts.mono
    font.pixelSize: Fonts.tiny
    font.letterSpacing: 1
    TapHandler {
        onTapped: {
            if (sh.ctl.sortBy === sh.key) sh.ctl.reversed = !sh.ctl.reversed;
            else { sh.ctl.sortBy = sh.key; sh.ctl.reversed = sh.key !== "name"; }
        }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
