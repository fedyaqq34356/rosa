pragma Singleton

import Quickshell
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property var marks: [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 15, 20, 25, 30, 40, 45, 50, 60, 90, 120]
    readonly property real first: 46
    readonly property real notch: 19

    property bool pulling: false
    property real pull: 0
    property int timerId: -1
    property bool falling: false
    property bool shown: false

    property int from: -1
    property real zero: 0
    readonly property bool same: root.from >= 0 && root.mark === root.from
    readonly property int mark: root.from >= 0 ? Math.min(root.marks.length - 1, root.from + Math.max(0, Math.floor((root.pull - root.zero) / root.notch)))
        : root.pull < root.first ? -1
        : Math.min(root.marks.length - 1, Math.floor((root.pull - root.first) / root.notch))
    readonly property int minutes: root.mark < 0 ? 0 : root.marks[root.mark]
    onMarkChanged: if (root.pulling && root.mark >= 0) Sfx.tapAlt()

    readonly property var timer: root.timerId < 0 ? null : (Timers.items.find(t => t.id === root.timerId) ?? null)
    readonly property bool hanging: root.timer !== null
    readonly property bool alone: root.hanging && Timers.running <= (root.timer.running ? 1 : 0)
    readonly property real share: root.timer ? Timers.progress(root.timer) : 0
    readonly property int left: root.timer ? Timers.left(root.timer) : 0

    function grab(at) {
        if (root.falling) return;
        root.from = -1;
        root.zero = at ?? 0;
        root.pull = root.zero;
        if (at !== undefined && root.timer) {
            const m = Math.ceil(root.left / 60), i = root.marks.findIndex(x => x >= m);
            root.from = i < 0 ? root.marks.length - 1 : i;
        }
        root.pulling = true;
    }
    function move(y) { if (root.pulling) root.pull = Math.max(0, y); }
    function release() {
        if (!root.pulling) return;
        const m = root.minutes, same = root.same;
        root.pulling = false;
        root.from = -1;
        if (m <= 0 || same) return;
        if (root.timer) Timers.cancel(root.timerId);
        root.timerId = Timers.start(m * 60, "", true);
    }
    function cancel() {
        root.pulling = false;
        root.from = -1;
        if (root.timer) Timers.cancel(root.timerId);
        root.timerId = -1;
    }
    function toggle() { if (root.timer) Timers.toggle(root.timerId); }

    function adopt() {
        if (root.timerId >= 0 || root.pulling || root.falling) return;
        const t = Timers.items.find(t => t.hung && !t.ringing);
        if (t) root.timerId = t.id;
    }
    Component.onCompleted: root.adopt()
    Connections { target: Timers; function onItemsChanged() { root.adopt(); } }

    onTimerChanged: Qt.callLater(root.settle)
    function settle() {
        if (root.timerId < 0) return;
        if (root.timer && root.timer.ringing) { root.falling = !root.pulling; root.timerId = -1; }
        else if (!root.timer) root.timerId = -1;
    }
}
