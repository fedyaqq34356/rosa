import QtQuick

Item {
    id: glass

    property int form: 0
    property real cx: width / 2
    property real cy: height / 2
    property real rad: 200
    property color tone: "#f894b8"
    property color tone2: "#8f7cff"
    property real fill: 0
    property real wing: 1
    property real lum: 1
    property real shade: 1
    property real mx: 0
    property real my: 0
    property real t: 0
    property int morphMs: 1500
    property real cap: 1080
    property Item clipItem: null
    property rect clipAt: Qt.rect(0, 0, 1, 1)
    property real clipK: 0

    property int was: 0
    property int now: 0
    property real m: 1
    property real turn: 0

    onFormChanged: glass.go()
    Component.onCompleted: { glass.was = glass.form; glass.now = glass.form; }

    function go() {
        if (glass.form === glass.now)
            return;
        if (flow.running && glass.m < 0.5) {
            if (glass.form === glass.was) {
                const k = 1 - glass.m;
                glass.was = glass.now;
                glass.now = glass.form;
                glass.m = k;
                flow.from = k;
                flow.restart();
                return;
            }
            glass.now = glass.form;
            flow.from = glass.m;
            flow.restart();
            return;
        }
        if (flow.running) {
            glass.next = true;
            return;
        }
        glass.was = glass.now;
        glass.now = glass.form;
        flow.from = 0;
        flow.restart();
    }
    property bool next: false

    NumberAnimation {
        id: flow
        target: glass
        property: "m"
        to: 1
        duration: glass.morphMs
        easing.type: Easing.InOutSine
        onFinished: {
            glass.next = false;
            glass.go();
        }
    }

    Behavior on tone { ColorAnimation { duration: 1400; easing.type: Easing.InOutSine } }
    Behavior on tone2 { ColorAnimation { duration: 1400; easing.type: Easing.InOutSine } }

    readonly property real k: Math.min(1, glass.cap / Math.max(1, glass.height * Screen.devicePixelRatio)) * Screen.devicePixelRatio

    Item { id: blank; width: 1; height: 1; visible: false }
    ShaderEffectSource { id: film; visible: false; sourceItem: glass.clipItem || blank; live: glass.clipItem !== null; smooth: true }

    ShaderEffect {
        anchors.fill: parent
        blending: true
        layer.enabled: Math.abs(glass.k - Screen.devicePixelRatio) > 0.01
        layer.smooth: true
        layer.textureSize: Qt.size(Math.round(width * glass.k), Math.round(height * glass.k))
        fragmentShader: glass.form > 18 ? "root:/design/shaders/chapter5.frag.qsb" : "root:/design/shaders/chapter.frag.qsb"

        property vector2d size: Qt.vector2d(width, height)
        property vector2d at: Qt.vector2d(glass.cx, glass.cy)
        property vector2d tilt: Qt.vector2d(glass.mx, glass.my)
        property vector4d tone: Qt.vector4d(glass.tone.r, glass.tone.g, glass.tone.b, 1)
        property vector4d tone2: Qt.vector4d(glass.tone2.r, glass.tone2.g, glass.tone2.b, 1)
        property real rad: glass.rad
        property real t: glass.t
        property real from: glass.was
        property real to: glass.now
        property real m: glass.m
        property real fill: glass.fill
        property real wing: glass.wing
        property real lum: glass.lum
        property real turn: glass.turn
        property real shade: glass.shade
        property real clipK: glass.clipItem ? glass.clipK : 0
        property vector4d clipAt: Qt.vector4d(glass.clipAt.x, glass.clipAt.y, Math.max(1, glass.clipAt.width), Math.max(1, glass.clipAt.height))
        property var clip: film
    }
}
