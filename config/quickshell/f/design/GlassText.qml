import QtQuick
import "root:/design"

Item {
    id: gt

    property string text: ""
    property real pixelSize: 56
    property int weight: Font.Bold
    property string family: Fonts.display
    property real swell: 1
    property real t: 0
    property color tint: Colors.accent
    property color tint2: Colors.accentAlt
    readonly property real pad: Math.ceil(gt.pixelSize * 0.5)

    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight

    Item {
        id: sheet
        width: Math.ceil(label.implicitWidth) + gt.pad * 2
        height: Math.ceil(label.implicitHeight) + gt.pad * 2
        visible: false
        Text {
            id: label
            x: gt.pad
            y: gt.pad
            text: gt.text
            color: "white"
            font.family: gt.family
            font.pixelSize: gt.pixelSize
            font.weight: gt.weight
            font.letterSpacing: gt.pixelSize * 0.012
            renderType: Text.CurveRendering
        }
    }

    ShaderEffectSource {
        id: raw
        sourceItem: sheet
        width: sheet.width
        height: sheet.height
        textureSize: Qt.size(sheet.width * 2, sheet.height * 2)
        smooth: true
        visible: false
    }

    ShaderEffect {
        id: soft
        width: sheet.width
        height: sheet.height
        visible: false
        property var src: raw
        property vector2d size: Qt.vector2d(width, height)
        property real fine: gt.pixelSize * 0.013
        property real wide: gt.pixelSize * 0.058
        fragmentShader: "root:/design/shaders/glyphblur.frag.qsb"
    }

    ShaderEffectSource {
        id: field
        sourceItem: soft
        width: sheet.width
        height: sheet.height
        textureSize: Qt.size(sheet.width * 2, sheet.height * 2)
        format: ShaderEffectSource.RGBA16F
        smooth: true
        visible: false
    }

    ShaderEffect {
        x: -gt.pad
        y: -gt.pad
        width: sheet.width
        height: sheet.height
        visible: gt.swell > 0.002
        property var src: field
        property vector2d size: Qt.vector2d(width, height)
        property real t: gt.t
        property real swell: gt.swell
        property real wide: soft.wide
        property color tint: gt.tint
        property color tint2: gt.tint2
        property vector4d sun: Sun.key
        property color sunTint: Sun.tint
        fragmentShader: "root:/design/shaders/glyphglass.frag.qsb"
    }
}
