import Quickshell.Widgets
import QtQuick
import "root:/design"
import "root:/services"

Rectangle {
    id: nb
    property string glyph: ""
    property bool on: true
    property bool lit: false
    property string tip: ""
    property color hue: Colors.accent
    signal hit()
    width: 34
    height: 34
    radius: 11
    color: Colors.alpha(nb.lit ? nb.hue : Colors.fgDim, nb.lit ? 0.16 : (nh.hovered && nb.on ? 0.09 : 0))
    Behavior on color { ColorAnimation { duration: Motion.fast } }
    scale: nt.pressed ? 0.88 : 1
    Behavior on scale { NumberAnimation { duration: 220; easing.type: Easing.OutBack; easing.overshoot: 2 } }
    HoverHandler { id: nh; cursorShape: nb.on ? Qt.PointingHandCursor : Qt.ArrowCursor }
    TapHandler { id: nt; enabled: nb.on; onTapped: nb.hit() }
    Text {
        anchors.centerIn: parent
        text: nb.glyph
        color: nb.lit ? nb.hue : Colors.fg
        opacity: nb.on ? 0.9 : 0.25
        font.family: Fonts.glyph
        font.pixelSize: Fonts.medium
    }
}
