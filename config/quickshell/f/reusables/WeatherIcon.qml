import QtQuick
import "root:/services"

Item {
    id: icon

    property int code: Weather.code
    property int day: -1
    property real size: 40
    property bool paused: false

    implicitWidth: Math.round(icon.size * 1.3)
    implicitHeight: Math.round(icon.size * 1.3)

    WeatherScene {
        anchors.centerIn: parent
        width: icon.width * 1.25
        height: icon.height * 1.25
        scene: false
        code: icon.code
        paused: icon.paused
        nightOverride: icon.day < 0 ? -1 : (icon.day ? 0 : 1)
    }
}
