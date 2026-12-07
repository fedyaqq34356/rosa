import QtQuick

Flickable {
    id: pg
    default property alias body: col.data
    clip: true
    contentWidth: width
    contentHeight: col.implicitHeight + 28
    boundsBehavior: Flickable.StopAtBounds
    flickDeceleration: 2400
    maximumFlickVelocity: 3200

    Column {
        id: col
        width: pg.width
        spacing: 22
    }
}
