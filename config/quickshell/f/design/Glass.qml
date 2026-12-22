import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"

Item {
    id: glass

    default property alias content: inner.data

    property real radius: Shape.field
    property int elevation: 1
    property color tint: Colors.surfaceFor(glass.elevation)
    property real tintOpacity: 0.72
    property color edge: Colors.outline
    property bool specular: true
    property bool grain: true
    property real grainOpacity: 0.035

    readonly property real shadowBlur: [0, 0.55, 0.80, 1.00][Math.max(0, Math.min(3, elevation))]
    readonly property real shadowAlpha: [0, 0.22, 0.32, 0.42][Math.max(0, Math.min(3, elevation))]
    readonly property int shadowDrop: [0, 5, 10, 18][Math.max(0, Math.min(3, elevation))]

    readonly property int contactDrop: [0, 2, 3, 4][Math.max(0, Math.min(3, elevation))]
    readonly property real contactAlpha: [0, 0.30, 0.40, 0.50][Math.max(0, Math.min(3, elevation))]

    readonly property real depthK: glass.tintOpacity > 0.9 ? 1
        : Math.max(glass.specular ? 0.9 : 0.6, glass.tintOpacity)

    Rectangle {
        anchors.fill: parent
        anchors.topMargin: glass.contactDrop
        anchors.bottomMargin: -glass.contactDrop
        visible: glass.elevation > 0 && Prefs.liquid && !glass.layer.enabled
        radius: glass.radius
        color: Colors.shadow(glass.contactAlpha)
        antialiasing: true
    }

    Rectangle {
        id: body
        anchors.fill: parent
        radius: glass.radius
        color: !Prefs.liquid ? Qt.rgba(0, 0, 0, 0.9)
                           : Qt.rgba(0, 0, 0, glass.depthK)
        antialiasing: true

        Behavior on color { ColorAnimation { duration: Motion.slow } }

        layer.enabled: glass.elevation > 0 && !glass.layer.enabled
            && !(glass.parent && glass.parent.layer && glass.parent.layer.enabled)
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: Prefs.apple ? Qt.rgba(0, 0, 0, 0.5) : Colors.shadow(glass.shadowAlpha)
            shadowBlur: Prefs.apple ? 1.0 : glass.shadowBlur
            shadowVerticalOffset: Prefs.apple ? glass.shadowDrop + 8 : glass.shadowDrop
        }
    }

    LiquidCard {
        anchors.fill: parent
        visible: Prefs.liquid
        radius: glass.radius
        glow: Colors.accent
        fillAlpha: 0
        sense: glass
        alive: glass.specular
    }

    Rectangle {
        anchors.fill: body
        visible: !Prefs.liquid
        radius: glass.radius
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.045) }
            GradientStop { position: 0.42; color: Qt.rgba(1, 1, 1, 0.0) }
        }
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.07)
    }

    Rectangle {
        anchors.top: body.top
        anchors.topMargin: 1
        anchors.horizontalCenter: body.horizontalCenter
        visible: !Prefs.liquid
        width: Math.max(0, body.width - glass.radius * 1.6)
        height: 1
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0.0; color: "transparent" }
            GradientStop { position: 0.5; color: Colors.light(0.26) }
            GradientStop { position: 1.0; color: "transparent" }
        }
    }

    Item {
        id: inner
        anchors.fill: parent
    }
}
