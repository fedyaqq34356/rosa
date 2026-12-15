pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: bus

    property var agent: null
    readonly property var flow: bus.agent ? bus.agent.flow : null
    readonly property bool active: bus.agent !== null && bus.agent.isActive
    property bool claimed: false
    property string error: ""
    signal failed()

    function submit(text) {
        if (bus.flow)
            bus.flow.submit(text);
    }

    function cancel() {
        if (bus.flow)
            bus.flow.cancelAuthenticationRequest();
    }
}
