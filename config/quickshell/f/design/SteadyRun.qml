import QtQuick

Item {
    id: run

    property real ms: 0
    property real total: 1000
    property int calm: 0
    property real waited: 0
    property real pace: 0.0167
    readonly property alias running: tick.running
    signal finished()

    visible: false

    function start() {
        run.ms = 0;
        run.calm = 0;
        run.waited = 0;
        run.pace = 0.0167;
        tick.running = true;
    }
    function stop() { tick.running = false; }

    FrameAnimation {
        id: tick
        running: false
        onTriggered: {
            if (run.calm < 3) {
                run.waited += frameTime * 1000;
                run.calm = frameTime < 0.024 ? run.calm + 1 : 0;
                if (run.waited < 500)
                    return;
                run.calm = 3;
            }
            run.pace += (Math.min(frameTime, 0.1) - run.pace) * 0.1;
            run.ms = Math.min(run.total, run.ms + Math.min(frameTime, Math.max(0.02, run.pace * 1.2)) * 1000);
            if (run.ms >= run.total) {
                tick.running = false;
                run.finished();
            }
        }
    }
}
