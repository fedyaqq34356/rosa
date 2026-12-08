import Quickshell
import QtQuick

Timer {
    id: reaper

    required property LazyLoader loader
    readonly property var it: loader.item

    interval: 90000
    running: loader.active && !!it && !it.shown && it.busy !== true

    property Item holder: Item {}

    function detach() {
        const wins = it && it.reapWindows ? it.reapWindows : [];
        let n = 0;
        for (let i = 0; i < wins.length; i++) {
            const ci = wins[i] ? wins[i].contentItem : null;
            if (!ci)
                continue;
            const kids = [];
            for (let j = 0; j < ci.children.length; j++)
                kids.push(ci.children[j]);
            for (const k of kids)
                k.parent = reaper.holder;
            n += kids.length;
        }
        return n;
    }

    onTriggered: {
        if (!it || it.shown || it.busy === true)
            return;
        detach();
        Qt.callLater(() => {
            if (reaper.it && !reaper.it.shown)
                reaper.loader.active = false;
        });
    }
}
