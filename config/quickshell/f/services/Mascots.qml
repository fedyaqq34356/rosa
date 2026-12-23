pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    property bool odd: Math.floor(Date.now() / 86400000) % 2 === 1
    property double swapped: 0
    readonly property string who: Prefs.mascot === "thea" || Prefs.mascot === "crab"
        ? Prefs.mascot : root.odd ? "thea" : "crab"

    function turn() {
        const now = Date.now();
        if (now - root.swapped < 20000)
            return;
        root.swapped = now;
        root.odd = !root.odd;
    }
}
