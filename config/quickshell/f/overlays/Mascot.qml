import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: pet

    property string who: Mascots.who
    property bool running: false
    property bool greeting: false
    property bool dancing: false
    property bool sleepy: false
    property real pen: 0
    property real water: 0
    property real voice: 0
    property real side: 40
    property bool flip: false
    property bool working: false

    readonly property bool isCrab: pet.who === "crab"
    readonly property bool asleep: pet.sleepy && pet.running && !pet.greeting && !pet.dancing

    width: pet.side
    height: pet.side

    property real lookX: 0
    property real lookY: 0
    property real shut: 0
    property real gaze: 1
    property real glad: 0
    property real nap: pet.asleep ? 1 : 0
    property real liftL: 0
    property real liftR: 0
    property real shift: 0
    property real rise: 0
    property real stride: 0
    property real beat: 0
    property real clock: Math.random() * 40
    property real lastX: 0
    property real drag: 0
    property int move: 0
    property double lastBeat: 0

    Behavior on lookX { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }
    Behavior on lookY { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }
    Behavior on gaze { NumberAnimation { duration: 900; easing.type: Easing.InOutSine } }
    Behavior on glad { NumberAnimation { duration: 260; easing.type: Easing.InOutSine } }
    Behavior on nap { NumberAnimation { duration: pet.greeting ? 380 : 2600; easing.type: Easing.InOutSine } }
    Behavior on liftL { NumberAnimation { duration: 300; easing.type: Easing.InOutSine } }
    Behavior on liftR { NumberAnimation { duration: 300; easing.type: Easing.InOutSine } }
    Behavior on rise { NumberAnimation { duration: 300; easing.type: Easing.InOutSine } }
    Behavior on beat { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
    Behavior on pen { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
    Behavior on water { NumberAnimation { duration: 1200; easing.type: Easing.InOutSine } }

    Timer {
        interval: 33
        repeat: true
        running: pet.running
        onTriggered: {
            pet.clock += 0.033 * (1 - 0.55 * pet.nap);
            const v = pet.shift - pet.lastX;
            pet.lastX = pet.shift;
            pet.drag += (Math.max(-1, Math.min(1, v * 0.9)) - pet.drag) * 0.22;
        }
    }

    Being {
        x: pet.shift
        y: pet.rise
        width: pet.width
        height: pet.height
        transform: Scale { origin.x: pet.width / 2; xScale: pet.flip ? -1 : 1 }
        sun: pet.flip ? Qt.vector4d(-Sun.key.x, Sun.key.y, Sun.key.z, Sun.key.w) : Sun.key
        who: pet.who
        t: pet.clock
        look: Qt.vector2d(pet.lookX, pet.lookY)
        pull: Qt.vector2d(pet.drag * (pet.isCrab ? 0.4 : 0.35), 0)
        shut: pet.shut
        gaze: pet.gaze * (1 - 0.85 * pet.nap)
        joy: pet.glad
        drowse: pet.nap
        voice: Math.max(pet.voice, pet.beat)
        water: pet.water
        pen: pet.pen
        stride: pet.stride
        lift: Qt.vector2d(pet.liftL, pet.liftR)
    }

    SequentialAnimation {
        id: blink
        property int again: 1
        loops: blink.again
        NumberAnimation { target: pet; property: "shut"; to: 1; duration: 90; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 30 }
        NumberAnimation { target: pet; property: "shut"; to: 0; duration: 190; easing.type: Easing.OutCubic }
    }

    SequentialAnimation {
        id: stroll
        property real to: 0
        property int ms: 900
        property int rest: 1200
        ParallelAnimation {
            NumberAnimation { target: pet; property: "shift"; to: stroll.to; duration: stroll.ms; easing.type: Easing.InOutSine }
            NumberAnimation { target: pet; property: "stride"; from: 0; to: 3; duration: stroll.ms; easing.type: Easing.InOutSine }
        }
        ScriptAction { script: pet.lookX = 0 }
        PauseAnimation { duration: stroll.rest }
        ScriptAction { script: pet.lookX = stroll.to > 0 ? -0.8 : 0.8 }
        PauseAnimation { duration: 260 }
        ParallelAnimation {
            NumberAnimation { target: pet; property: "shift"; to: 0; duration: stroll.ms; easing.type: Easing.InOutSine }
            NumberAnimation { target: pet; property: "stride"; from: 0; to: 3; duration: stroll.ms; easing.type: Easing.InOutSine }
        }
        ScriptAction { script: pet.lookX = 0 }
    }

    NumberAnimation { id: home; target: pet; property: "shift"; to: 0; duration: 320; easing.type: Easing.InOutSine }
    NumberAnimation { id: sway; target: pet; property: "shift"; duration: 360; easing.type: Easing.InOutSine }

    function rest() {
        blink.stop();
        stroll.stop();
        sway.stop();
        back.stop();
        pet.shut = 0; pet.lookX = 0; pet.lookY = 0; pet.gaze = 1; pet.glad = 0;
        pet.liftL = 0; pet.liftR = 0; pet.rise = 0; pet.beat = 0; pet.stride = 0;
        if (pet.shift !== 0)
            home.restart();
    }

    function act() {
        const r = pet.working ? 0 : Math.random();
        const d = Math.random() < 0.5 ? -1 : 1;
        if (r < 0.42) {
            blink.again = Math.random() < 0.2 ? 2 : 1;
            blink.restart();
        } else if (r < 0.70) {
            pet.lookX = d * (0.5 + Math.random() * 0.4);
            pet.lookY = (Math.random() - 0.6) * 0.8;
            back.interval = 1100 + Math.random() * 1200;
            back.restart();
        } else if (r < 0.88) {
            home.stop();
            pet.lookX = d * 0.8;
            stroll.to = d * pet.side * 0.24;
            stroll.rest = 700 + Math.random() * 1400;
            stroll.restart();
        } else {
            if (pet.isCrab) {
                if (d < 0) pet.liftL = 1; else pet.liftR = 1;
                pet.lookX = d * 0.6;
            } else {
                pet.gaze = 0;
            }
            back.interval = 1300;
            back.restart();
        }
    }

    function dance() {
        const now = Date.now();
        if (now - pet.lastBeat < 230)
            return;
        pet.lastBeat = now;
        pet.move = (pet.move + 1) % 8;
        const s = pet.move % 2 ? (pet.move % 4 === 1 ? -1 : 1) : 0;
        const both = pet.move === 7;
        sway.to = s * pet.side * 0.07;
        home.stop();
        sway.restart();
        pet.lookX = s * 0.6;
        pet.liftL = both || s < 0 ? 1 : 0;
        pet.liftR = both || s > 0 ? 1 : 0;
        pet.rise = both ? -pet.side * 0.05 : 0;
        pet.beat = 0.7;
        fade.restart();
    }

    function wake() {
        gap.stop();
        metro.stop();
        pet.rest();
        if (!pet.running)
            return;
        if (pet.greeting) {
            pet.glad = 1;
            pet.liftL = 1;
            pet.liftR = 1;
            pet.rise = -pet.side * 0.05;
            pet.beat = 0.6;
        } else if (pet.dancing) {
            pet.lastBeat = 0;
            metro.start();
        } else if (!pet.asleep) {
            gap.interval = 900;
            gap.restart();
        }
    }

    onRunningChanged: pet.wake()
    onDancingChanged: if (!pet.greeting) pet.wake()
    onGreetingChanged: pet.wake()
    onAsleepChanged: if (!pet.greeting) pet.wake()

    Connections {
        target: Beat
        enabled: pet.running && pet.dancing && !pet.greeting
        function onHit() { pet.dance(); }
    }

    Timer { id: metro; interval: 545; repeat: true; onTriggered: if (Date.now() - pet.lastBeat > 900) pet.dance() }
    Timer { id: fade; interval: 150; onTriggered: pet.beat = 0.15 }
    Timer {
        id: back
        onTriggered: { pet.lookX = 0; pet.lookY = 0; pet.gaze = 1; pet.liftL = 0; pet.liftR = 0; }
    }
    Timer {
        id: gap
        onTriggered: {
            if (!stroll.running && !back.running)
                pet.act();
            gap.interval = 2600 + Math.random() * 4600;
            gap.restart();
        }
    }
}
