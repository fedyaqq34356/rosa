import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: plate

    property color color: "white"
    property real radius: 0
    property PlateEdge border: PlateEdge {}

    readonly property bool solid: plate.color.a > 0.8 && plate.peak(plate.color) < 0.35
    readonly property real fillK: plate.color.a * plate.peak(plate.color)
    readonly property real edgeK: plate.border.width > 0
        ? plate.border.color.a * plate.peak(plate.border.color) : 0
    readonly property real glowK: Math.min(1, Math.max(plate.fillK * 3.6, plate.edgeK * 1.1))
    readonly property color hue: {
        const c = plate.edgeK * 0.3 > plate.fillK ? plate.border.color : plate.color;
        return Qt.rgba(c.r, c.g, c.b, 1);
    }

    function peak(c) { return Math.max(c.r, c.g, c.b); }

    readonly property real keep: {
        const t = Math.max(0, Math.min(1, (plate.color.a - 0.35) / 0.45));
        return (plate.peak(plate.color) < 0.35 ? 0.15 : 0.3) * (1 - t) + t;
    }

    Rectangle {
        anchors.fill: parent
        radius: plate.radius
        antialiasing: true
        visible: !Prefs.liquid || !plate.solid
        color: !Prefs.liquid ? plate.color
            : Colors.alpha(Qt.darker(plate.color, 1 + 0.18 * plate.keep), plate.color.a * plate.keep)
        border.width: !Prefs.liquid || plate.border.width >= 1.5 ? plate.border.width : 0
        border.color: plate.border.color
    }

    BlackGlass {
        anchors.fill: parent
        visible: Prefs.liquid && (plate.solid || opacity > 0.01)
        rad: Math.max(1, Math.min(plate.radius, width / 2, height / 2))
        body: plate.solid ? 1 : 0
        opacity: plate.solid ? 1 : Math.min(1, plate.glowK * 6)
        tint: !plate.solid ? plate.hue : plate.edgeK > 0 ? Qt.rgba(plate.border.color.r, plate.border.color.g, plate.border.color.b, 1) : Colors.accent
        lampK: plate.solid ? 0.25 : 0.12 + 0.88 * plate.glowK
        bead: plate.solid || height > 80 ? Qt.vector4d(0, 0, 0, 0)
            : Qt.vector4d(width / 2, height / 2, Math.max(1, width / 2 - 4), Math.max(1, height / 2 - 4))
        lamp: plate.solid ? Qt.vector4d(width / 2, 0, 0, 1)
                          : Qt.vector4d(width / 2, height * 0.8, 0, 0.7)
    }
}
