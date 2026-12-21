import QtQuick
import "root:/design"
import "root:/services"

Item {
    id: vg

    property real level: 0
    property bool on: false
    property bool running: true

    property real t: 0
    property real presence: 0
    property real lvl: 0

    visible: (vg.on || vg.presence > 0.005) && !Stage.gaming
    onVisibleChanged: if (!vg.visible && !vg.on) vg.presence = 0

    FrameAnimation {
        running: vg.running && vg.visible
        onTriggered: {
            const dt = Math.min(0.05, frameTime);
            vg.t += dt;
            const p = vg.on ? 1 : 0;
            vg.presence += (p - vg.presence) * (1 - Math.exp(-dt * (p > vg.presence ? 7 : 4)));
            const want = Math.max(0, Math.min(1, vg.level));
            vg.lvl += (want - vg.lvl) * (1 - Math.exp(-dt * (want > vg.lvl ? 10 : 4)));
        }
    }

    ShaderEffect {
        anchors.fill: parent
        property real time: vg.t
        property real level: vg.lvl * (0.9 + 0.1 * Math.sin(vg.t * 2.2))
        property real cornerRadius: Math.min(width, height) / 2
        property real presence: vg.presence
        property vector2d size: Qt.vector2d(width, height)
        fragmentShader: "root:/design/shaders/voiceglow.frag.qsb"
    }
}
