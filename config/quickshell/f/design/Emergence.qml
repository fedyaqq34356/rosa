pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    signal launched()
    signal swallowed()

    function launch() { root.launched(); }
    function swallow() { root.swallowed(); }
}
