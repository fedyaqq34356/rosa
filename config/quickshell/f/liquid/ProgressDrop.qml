import QtQuick
import QtQuick.Shapes as S
import "root:/design"

Item {
    id: ring
    property real cx: 0
    property real cy: 0
    property real r: 24
    property real value: 1
    property real gone: 0
    opacity: 0.75 * (1 - ring.gone)

    S.Shape {
        preferredRendererType: S.Shape.CurveRenderer
        S.ShapePath {
            strokeWidth: 1.6
            strokeColor: Colors.alpha(Colors.fg, 0.55)
            fillColor: "transparent"
            capStyle: S.ShapePath.RoundCap
            PathAngleArc {
                centerX: ring.cx; centerY: ring.cy
                radiusX: ring.r; radiusY: ring.r
                startAngle: 90 - 122 * ring.value
                sweepAngle: 244 * ring.value
            }
        }
    }
}
