pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland

Singleton {
    id: root

    readonly property var live: {
        const m = Hyprland.focusedMonitor;
        if (!m)
            return null;
        for (const s of Quickshell.screens) {
            if (s.name === m.name)
                return s;
        }
        return null;
    }

    readonly property bool frozen: IslandBus.watch > 0
    property var kept: null

    function settle() {
        if (root.live && !root.frozen)
            root.kept = root.live;
    }
    onLiveChanged: root.settle()
    onFrozenChanged: root.settle()
    Component.onCompleted: root.settle()

    readonly property var screen: {
        const k = root.kept;
        if (k && Quickshell.screens.indexOf(k) >= 0)
            return k;
        return root.live;
    }
}
