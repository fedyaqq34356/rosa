import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/reusables"
import "root:/services"

Item {
    id: face

    property bool live: true
    property real fail: 0
    property real open: 0
    property real beads: 0
    property real gather: 0
    property string line: ""
    property string word: ""
    property real wordK: 0
    property bool bad: false

    readonly property real rad: Math.min(face.height * 0.335, face.width * 0.30)
    readonly property real cx: face.width / 2
    readonly property real cy: face.height * 0.475
    readonly property real ink: (1 - face.open) * shade.k

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
        enabled: face.live
    }

    FileView {
        id: current
        path: Quickshell.env("HOME") + "/.config/hypr/current-wallpaper"
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property string wall: {
        const t = current.text().trim();
        return t !== "" ? "file://" + t : "";
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
    }

    Image {
        id: wallSrc
        anchors.fill: parent
        visible: false
        source: face.wall
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        cache: true
        smooth: true
        sourceSize.width: 480
    }
    MultiEffect {
        anchors.fill: parent
        source: wallSrc
        autoPaddingEnabled: false
        blurEnabled: true
        blurMax: 32
        blur: 1.0
        saturation: 0.15
    }
    Image {
        anchors.fill: parent
        opacity: face.open * face.open * (3 - 2 * face.open)
        visible: opacity > 0.001
        source: face.wall
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
        sourceSize.width: Math.max(1, Math.round(face.width))
    }

    ShaderEffect {
        id: shade
        anchors.fill: parent
        property vector2d size: Qt.vector2d(width, height)
        property vector2d c: Qt.vector2d(face.cx, face.cy)
        property real rad: face.rad
        property real t: 0
        property real k: 0
        property real fail: face.fail
        property real open: face.open
        property real beads: face.beads
        property real gap: 0.004 + 0.096 * (1 - face.gather)
        property real charge: Math.min(1, face.beads / 10)
        property vector4d sun: Sun.key
        property color sunTint: Sun.tint
        fragmentShader: "root:/design/shaders/eclipse.frag.qsb"

        NumberAnimation on k { from: 0; to: 1; duration: 1500; easing.type: Easing.InOutCubic }
        FrameAnimation {
            running: face.live && face.visible && !Idle.screenOff
            onTriggered: shade.t += Math.min(0.05, frameTime)
        }
    }

    Item {
        id: disc
        x: face.cx - face.rad
        y: face.cy - face.rad
        width: face.rad * 2
        height: face.rad * 2
        opacity: face.ink

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: time.top
            anchors.bottomMargin: -face.rad * 0.015
            text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
            color: Qt.rgba(1, 1, 1, 0.62)
            font.family: Fonts.display
            font.pixelSize: Math.round(face.rad * 0.062)
            font.weight: Font.Medium
        }

        Row {
            id: time
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -face.rad * 0.06
            spacing: face.rad * 0.012

            LiquidText {
                text: Qt.formatDateTime(clock.date, "HH")
                color: "white"
                family: Fonts.display
                pixelSize: Math.round(face.rad * 0.60)
                weight: Font.Medium
                rollDuration: 700
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -face.rad * 0.045
                text: ":"
                color: Qt.rgba(1, 1, 1, 0.55)
                font.family: Fonts.display
                font.pixelSize: Math.round(face.rad * 0.52)
                font.weight: Font.Medium
            }
            LiquidText {
                text: Qt.formatDateTime(clock.date, "mm")
                color: "white"
                family: Fonts.display
                pixelSize: Math.round(face.rad * 0.60)
                weight: Font.Medium
                rollDuration: 700
            }
        }

        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: time.bottom
            spacing: face.rad * 0.035

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: text !== ""
                text: face.line
                color: Qt.rgba(1, 1, 1, 0.55)
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: Math.round(face.rad * 0.052)
            }

            Text {
                readonly property var next: {
                    const now = clock.date.getTime();
                    let best = null;
                    for (const r of Reminders.items) {
                        if (r.done || r.at < now - 60000 || r.at - now > 36 * 3600000)
                            continue;
                        if (!best || r.at < best.at)
                            best = r;
                    }
                    return best;
                }
                anchors.horizontalCenter: parent.horizontalCenter
                visible: next !== null
                width: Math.min(implicitWidth, face.rad * 1.35)
                elide: Text.ElideRight
                text: next ? Qt.formatDateTime(new Date(next.at), "HH:mm") + "  " + next.title : ""
                color: Qt.lighter(Colors.warn, 1.15)
                font.family: Fonts.display
                font.features: { "tnum": 1 }
                font.pixelSize: Math.round(face.rad * 0.050)
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: face.rad * 1.80 - height / 2
            text: face.word
            color: face.bad ? Qt.lighter(Colors.bad, 1.15) : Qt.rgba(1, 1, 1, 0.50)
            opacity: face.wordK
            font.family: Fonts.display
            font.pixelSize: Math.round(face.rad * 0.046)
            Behavior on color { ColorAnimation { duration: 400 } }
        }
    }
}
