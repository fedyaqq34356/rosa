import Quickshell
import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: rim
    property real radius: 14
    property real k: 1
    property color hue: "#000000"
    property real amb: 0
    readonly property int pad: 46
    property real guard: 0
    property color guardHue: "#ff9f0a"
    Behavior on guard { NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }
    Behavior on guardHue { ColorAnimation { duration: 700 } }

    readonly property var embers: Glow.embers
    property real burn: Glow.hourLeft
    property real thread: Glow.hourLeft >= 0 && Glow.lit ? 1 : 0
    property real lastBurn: 1
    onBurnChanged: if (rim.burn >= 0) rim.lastBurn = rim.burn
    Behavior on thread { NumberAnimation { duration: 1400; easing.type: Easing.InOutSine } }
    Behavior on lastBurn { NumberAnimation { duration: 900; easing.type: Easing.InOutSine } }
    Behavior on hue { ColorAnimation { duration: 700; easing.type: Easing.InOutSine } }
    Behavior on amb { NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }

    property real dawnX: 0
    property real dawnK: 0
    ParallelAnimation {
        id: sunrise
        NumberAnimation { target: rim; property: "dawnX"; from: 0; to: 1; duration: 3600; easing.type: Easing.InOutSine }
        SequentialAnimation {
            NumberAnimation { target: rim; property: "dawnK"; from: 0; to: 1; duration: 700; easing.type: Easing.OutSine }
            PauseAnimation { duration: 1700 }
            NumberAnimation { target: rim; property: "dawnK"; to: 0; duration: 1200; easing.type: Easing.InOutSine }
        }
    }
    Connections { target: Glow; function onDawned() { sunrise.restart(); } }

    property bool open: false
    property real prismX: 0
    property real prismK: 0
    property real pool: rim.open && Prefs.caustic && Glow.lit ? 1 : 0
    Behavior on pool { NumberAnimation { duration: rim.open ? 1200 : 260; easing.type: Easing.InOutSine } }
    onOpenChanged: if (rim.open && Prefs.prism && Glow.lit) split.restart(); else if (!rim.open) { split.stop(); rim.prismK = 0; }
    SequentialAnimation {
        id: split
        PauseAnimation { duration: 240 }
        ParallelAnimation {
            NumberAnimation { target: rim; property: "prismX"; from: 0; to: 1; duration: 1500; easing.type: Easing.InOutSine }
            SequentialAnimation {
                NumberAnimation { target: rim; property: "prismK"; from: 0; to: 1; duration: 350; easing.type: Easing.OutSine }
                PauseAnimation { duration: 650 }
                NumberAnimation { target: rim; property: "prismK"; to: 0; duration: 500; easing.type: Easing.InOutSine }
            }
        }
    }

    component Coal: QtObject {
        id: coal
        required property int n
        readonly property var o: rim.embers[coal.n] ?? null
        property color tone: "#ffffff"
        property real lit: coal.o ? 1 : 0
        property real spot: (coal.n - (Math.max(1, rim.embers.length) - 1) / 2) * 22
        onOChanged: if (coal.o) coal.tone = coal.o.hue
        Component.onCompleted: if (coal.o) coal.tone = coal.o.hue
        Behavior on lit { NumberAnimation { duration: 900; easing.type: Easing.InOutSine } }
        Behavior on spot { NumberAnimation { duration: 600; easing.type: Easing.InOutCubic } }
        readonly property vector4d at: Qt.vector4d(coal.spot, rim.height / 2 + 1, coal.lit, 0)
        readonly property vector4d ink: Qt.vector4d(coal.tone.r, coal.tone.g, coal.tone.b, 1)
    }
    Coal { id: q0; n: 0 }
    Coal { id: q1; n: 1 }
    Coal { id: q2; n: 2 }
    Coal { id: q3; n: 3 }
    readonly property real coals: q0.lit + q1.lit + q2.lit + q3.lit

    ShaderEffect {
        id: fx
        x: -rim.pad; y: -rim.pad
        width: rim.width + rim.pad * 2; height: rim.height + rim.pad * 2
        opacity: rim.k
        visible: rim.k > 0.01 && (rim.coals > 0.004 || rim.thread > 0.004 || rim.dawnK > 0.004 || rim.amb > 0.004 || rim.prismK > 0.004 || rim.pool > 0.004 || rim.guard > 0.004)
        blending: true
        property real rad: Math.min(rim.radius, rim.height / 2)
        property real t: 0
        NumberAnimation on t {
            running: fx.visible && Glow.moving && (rim.coals > 0.004 || rim.thread > 0.004 || rim.pool > 0.004)
            loops: Animation.Infinite; from: 0; to: 2 * Math.PI; duration: 7000
        }
        property real amb: rim.amb
        property vector2d half_: Qt.vector2d(rim.width / 2, rim.height / 2)
        property vector2d view: Qt.vector2d(width, height)
        property vector2d at: Qt.vector2d(-width / 2, -height / 2)
        property vector2d pad: Qt.vector2d(rim.pad, 0)
        property vector4d hue: Qt.vector4d(rim.hue.r, rim.hue.g, rim.hue.b, 1)
        property vector4d burn: Qt.vector4d(rim.lastBurn, rim.thread, rim.prismX, rim.prismK)
        property vector4d dawn: Qt.vector4d(rim.dawnX, rim.dawnK, rim.pool, 0)
        property vector4d run: Qt.vector4d(0, 0, rim.guard, 0)
        property vector4d runHue: Qt.vector4d(rim.guardHue.r, rim.guardHue.g, rim.guardHue.b, 1)
        property vector4d e0: q0.at
        property vector4d e1: q1.at
        property vector4d e2: q2.at
        property vector4d e3: q3.at
        property vector4d c0: q0.ink
        property vector4d c1: q1.ink
        property vector4d c2: q2.ink
        property vector4d c3: q3.ink
        fragmentShader: Quickshell.shellPath("design/shaders/rimlight.frag.qsb")
    }
}
