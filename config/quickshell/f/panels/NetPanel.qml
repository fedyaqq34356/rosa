import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property bool shown: false
    property var screenOverride: null
    property string tab: "wifi"
    property bool graphMode: true
    property string pendingSsid: ""
    property string joining: ""
    property string lastTried: ""
    property string cursorKey: ""
    property bool collapse: false
    property string nextTab: ""
    property bool hubHot: false
    property var saved: ({})

    readonly property string mono: Fonts.mono

    function open(which) {
        if (which && root.shown) root.switchTab(which);
        else if (which) root.tab = which;
        root.shown = true;
    }

    function toggle(which) {
        if (root.shown && (!which || which === (root.nextTab || root.tab))) {
            root.close();
            return;
        }
        root.open(which);
    }

    function close() { root.shown = false; }

    function switchTab(which) {
        if (which === (root.nextTab || root.tab)) return;
        Sfx.tick();
        root.pendingSsid = "";
        root.nextTab = which;
        root.collapse = true;
        swap.restart();
    }

    Timer {
        id: swap
        interval: 300
        onTriggered: {
            root.tab = root.nextTab;
            root.nextTab = "";
            root.collapse = false;
        }
    }

    onShownChanged: {
        Sfx.panel(root.shown);
        root.pendingSsid = "";
        root.cursorKey = "";
        root.hoveredEntry = null;
        root.hubHot = false;
        if (root.shown) {
            closeDelay.stop();
            if (!Network.busy && !Network.queued) root.joining = "";
            Network.refresh();
            Network.rescan();
            Bt.refresh();
            savedProc.running = true;
        } else {
            if (swap.running) {
                swap.stop();
                root.tab = root.nextTab;
                root.nextTab = "";
                root.collapse = false;
            }
            closeDelay.restart();
        }
        Network.sampling = root.shown && root.wifiTab;
        Bt.setScanning(root.shown && !root.wifiTab);
    }

    onTabChanged: {
        root.pendingSsid = "";
        root.cursorKey = "";
        root.hoveredEntry = null;
        Network.sampling = root.shown && root.wifiTab;
        Bt.setScanning(root.shown && !root.wifiTab);
        if (root.shown && root.wifiTab) Network.rescan();
    }

    Timer { id: closeDelay; interval: 760 }

    Process {
        id: savedProc
        command: ["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const known = {};
                for (const line of text.trim().split("\n")) {
                    const f = Network.fields(line);
                    if (f.length > 1 && f[1].indexOf("wireless") >= 0) known[f[0]] = true;
                }
                root.saved = known;
            }
        }
    }

    Connections {
        target: Network
        function onBusyChanged() {
            if (Network.busy || Network.queued) return;
            root.joining = "";
            settle.restart();
        }
        function onErrorChanged() {
            if (Network.error === "" || root.lastTried === "") return;
            const known = Object.assign({}, root.saved);
            delete known[root.lastTried];
            root.saved = known;
            root.lastTried = "";
        }
    }

    Timer {
        id: settle
        interval: 400
        onTriggered: {
            if (Network.busy || root.lastTried === "") return;
            root.lastTried = "";
            if (Network.error === "") savedProc.running = true;
        }
    }

    Connections {
        target: Bt
        function onPoweredChanged() { if (Bt.powered && root.shown && !root.wifiTab) Bt.setScanning(true); }
    }

    readonly property bool wifiTab: root.tab === "wifi"
    readonly property bool towardWifi: (root.nextTab || root.tab) === "wifi"
    readonly property string error: root.wifiTab ? Network.error : Bt.error

    property color tint: root.towardWifi ? Colors.accent : Colors.accentAlt
    Behavior on tint { ColorAnimation { duration: 700; easing.type: Easing.InOutCubic } }
    property color tint2: root.towardWifi ? Colors.accentAlt : Colors.accent
    Behavior on tint2 { ColorAnimation { duration: 700; easing.type: Easing.InOutCubic } }

    readonly property bool radioOn: root.wifiTab ? Network.radio : Bt.powered
    readonly property bool live: root.wifiTab ? Network.online : Bt.connectedCount > 0
    readonly property bool canDrop: root.wifiTab ? Network.connected : Bt.primary !== null

    readonly property var allEntries: root.wifiTab
        ? (Network.radio ? Network.networks : [])
        : (Bt.powered ? Bt.devices : [])

    function waves(v) { return v >= 75 ? "󰤨" : v >= 50 ? "󰤥" : v >= 25 ? "󰤢" : "󰤟"; }

    readonly property var orbitModel: {
        const out = [];
        const wanted = root.pendingSsid || root.joining;
        const late = root.wifiTab && wanted !== ""
            ? root.allEntries.filter(e => !e.active).findIndex(e => e.ssid === wanted) >= 8 : false;
        for (const e of root.allEntries) {
            if (out.length >= 8) break;
            if (root.wifiTab) {
                if (e.active || (late && out.length === 7 && e.ssid !== wanted)) continue;
                out.push({ key: e.ssid, title: e.ssid, glyph: root.waves(e.strength),
                           weight: e.strength / 100, active: false, working: false, ref: e });
            } else {
                if (e === Bt.primary) continue;
                out.push({ key: String(e.address), title: Bt.label(e), glyph: Bt.icon(e),
                           weight: e.connected ? 1.0 : (e.paired || e.bonded) ? 0.7 : 0.3,
                           active: !!e.connected, working: e.state === 3 || e.state === 2 || !!e.pairing, ref: e });
            }
        }
        return out;
    }

    readonly property int hiddenCount:
        Math.max(0, root.allEntries.length - root.orbitModel.length - (root.canDrop ? 1 : 0))

    readonly property string hubGlyph: root.wifiTab
        ? Network.glyph
        : (Bt.primary ? Bt.icon(Bt.primary) : Bt.glyph)

    readonly property string hubTitle: {
        if (root.wifiTab)
            return Network.connected ? Network.ssid
                 : Network.wired ? "Ethernet"
                 : Network.radio ? I18n.t("net.notConnected") : I18n.t("net.wifiOff");
        if (!Bt.present) return I18n.t("net.noAdapter");
        if (!Bt.powered) return I18n.t("net.btOff");
        return Bt.primary ? Bt.label(Bt.primary) : I18n.t("net.noConnections");
    }

    readonly property string hubSub: {
        if (root.wifiTab) {
            if (!Network.connected && Network.wired)
                return Network.wiredName;
            if (!Network.connected)
                return Network.radio ? Network.networks.length + I18n.t("net.networksNearby") : "";
            const parts = [Network.strength + "%"];
            if (Network.linkRate !== "") parts.push(Network.linkRate);
            return parts.join("  ·  ");
        }
        if (!Bt.powered) return "";
        if (Bt.connectedCount > 1) return Bt.connectedCount + I18n.t("net.devicesTwo");
        if (Bt.primary)
            return Bt.primary.batteryAvailable
                ? I18n.t("net.battery") + Math.round(Bt.primary.battery * 100) + "%"
                : I18n.t("net.connected");
        return Bt.devices.length + I18n.t("net.nearby");
    }

    property var hoveredEntry: null
    readonly property var focus: root.graphMode ? root.hoveredEntry : null

    readonly property string focusTitle:
        root.focus ? (root.wifiTab ? root.focus.ssid : Bt.label(root.focus))
                   : root.hubTitle

    readonly property string focusSub: {
        const e = root.focus;
        if (!e) return root.hubHot && root.canDrop ? I18n.t("net.holdOff") : root.hubSub;

        const bits = [];
        if (root.wifiTab) {
            bits.push(I18n.t("net.signal") + e.strength + "%");
            bits.push(e.secured ? I18n.t("net.secured") : I18n.t("net.open"));
            bits.push(e.active ? I18n.t("net.tapDisconnectSelf")
                               : e.secured && !root.saved[e.ssid] ? I18n.t("net.tapAsk")
                                           : I18n.t("net.tapConnectSelf"));
        } else {
            if (e.connected) bits.push(I18n.t("net.connected"));
            else if (e.paired || e.bonded) bits.push(I18n.t("net.paired"));
            else bits.push(I18n.t("net.notPaired"));
            if (e.batteryAvailable)
                bits.push(I18n.t("net.battery") + Math.round(e.battery * 100) + "%");
            if (e.address) bits.push(String(e.address).toLowerCase());
            bits.push(e.connected ? I18n.t("net.tapDisconnect")
                                  : (e.paired || e.bonded) ? I18n.t("net.tapConnect")
                                                           : I18n.t("net.tapPair"));
        }
        return bits.join("  ·  ");
    }

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }

    function togglePower() {
        if (root.wifiTab) Network.toggleRadio();
        else Bt.togglePower();
    }

    function dropHub() {
        if (!root.canDrop) return;
        Sfx.toggleOff();
        if (root.wifiTab) Network.disconnect();
        else Bt.toggleDevice(Bt.primary);
    }

    function join(ssid, pass) {
        if (root.joining === ssid && pass === "" && Network.busy) return;
        root.joining = ssid;
        root.lastTried = ssid;
        Network.connect(ssid, pass);
    }

    function activate(entry) {
        if (!entry) return;
        Sfx.tap();
        if (!root.wifiTab) {
            Bt.toggleDevice(entry);
            return;
        }
        if (entry.active) {
            Network.disconnect();
            return;
        }
        if (entry.secured && !root.saved[entry.ssid]) {
            root.pendingSsid = entry.ssid;
            return;
        }
        root.join(entry.ssid, "");
    }

    function submitPassword(text) {
        if (root.pendingSsid === "" || text === "") return;
        root.join(root.pendingSsid, text);
        root.pendingSsid = "";
    }

    Loader {
        active: root.shown || closeDelay.running

        sourceComponent: Component {
            PanelWindow {
                id: win
                WlrLayershell.namespace: "qs-net"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: root.screenOverride || !root.shown
                    ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
                screen: root.screenOverride || Focus.screen

                anchors { top: true; bottom: true; left: true; right: true }
                exclusiveZone: -1
                color: "transparent"

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                }

                IsleScrim {
                    anchors.fill: parent
                    opacity: root.shown ? 0.22 : 0
                    Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
                }

                IsleDrip {
                    id: drip
                    anchors.fill: parent
                    open: root.shown
                    cardW: 620
                    cardH: 566
                    radius: 34
                    glow: root.tint

                    MouseArea { anchors.fill: parent }

                    Item {
                        id: keyHost
                        focus: true
                        Component.onCompleted: forceActiveFocus()
                        Keys.onPressed: event => {
                            const k = event.key;
                            event.accepted = true;
                            if (k === Qt.Key_Escape) root.close();
                            else if (k === Qt.Key_Tab || k === Qt.Key_Backtab)
                                root.switchTab(root.towardWifi ? "bt" : "wifi");
                            else if (k === Qt.Key_Right || k === Qt.Key_Down || k === Qt.Key_Left || k === Qt.Key_Up) {
                                if (!root.graphMode) return;
                                root.cursorKey = scene.moveCursor(k === Qt.Key_Right || k === Qt.Key_Down ? 1 : -1);
                                const at = scene.keys.indexOf(root.cursorKey);
                                root.hoveredEntry = at >= 0 && scene.bySlot[at] ? scene.bySlot[at].ref : null;
                            } else if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                                if (root.graphMode && root.cursorKey !== "" && !event.isAutoRepeat)
                                    root.activate(root.hoveredEntry);
                            } else event.accepted = false;
                        }
                    }

                    NetLiquid {
                        id: scene
                        width: parent.width
                        height: 432
                        running: drip.living
                        visible: opacity > 0.01
                        opacity: root.graphMode || root.pendingSsid !== "" ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }
                        enabled: root.graphMode

                        entries: root.orbitModel
                        powered: root.radioOn
                        hubLive: root.live
                        hubGlyph: root.hubGlyph
                        busy: root.wifiTab ? Network.busy : Bt.scanning
                        collapse: root.collapse || !root.shown
                        chosenKey: root.pendingSsid
                        joinKey: root.joining
                        cursorKey: root.cursorKey
                        tint: root.tint
                        tint2: root.tint2

                        onPicked: entry => root.activate(entry.ref)
                        onHubHeld: root.dropHub()
                        onBySlotChanged: {
                            const key = hoverKey || root.cursorKey;
                            const at = key === "" ? -1 : keys.indexOf(key);
                            root.hoveredEntry = at >= 0 && bySlot[at] ? bySlot[at].ref : null;
                            if (at < 0) root.cursorKey = "";
                        }
                        onHubHoverChanged: root.hubHot = hubHover
                        onHoverKeyChanged: {
                            root.cursorKey = "";
                            const at = hoverKey === "" ? -1 : keys.indexOf(hoverKey);
                            root.hoveredEntry = at >= 0 && bySlot[at] ? bySlot[at].ref : null;
                        }
                    }

                    ListView {
                        id: listView
                        x: 24
                        y: 66
                        width: parent.width - 48
                        height: root.error !== "" ? 360 : 432
                        clip: true
                        spacing: 4
                        boundsBehavior: Flickable.StopAtBounds
                        visible: opacity > 0.01
                        enabled: !root.graphMode && root.pendingSsid === ""
                        opacity: !root.graphMode && root.pendingSsid === "" ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }
                        model: root.graphMode ? [] : root.allEntries

                        delegate: NetRow {
                            required property var modelData
                            width: listView.width
                            entry: modelData
                            wifi: root.wifiTab
                            tint: root.tint
                            mono: root.mono
                            onActivated: root.activate(modelData)
                            onForgetRequested: if (!root.wifiTab) Bt.forget(modelData)
                        }
                    }

                    Plate {
                        id: power
                        x: 24
                        y: 20
                        width: 40
                        height: 22
                        radius: 11
                        color: root.radioOn ? root.alpha(root.tint, 0.55) : Qt.rgba(1, 1, 1, 0.12)
                        Behavior on color { ColorAnimation { duration: 260 } }

                        Plate {
                            width: 16
                            height: 16
                            radius: 8
                            y: 3
                            x: root.radioOn ? 21 : 3
                            color: root.radioOn ? "white" : Colors.fgDim
                            Behavior on x { NumberAnimation { duration: 280; easing.type: Easing.InOutCubic } }
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -8
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.togglePower()
                        }
                    }

                    Text {
                        anchors.verticalCenter: power.verticalCenter
                        anchors.horizontalCenter: parent.horizontalCenter
                        opacity: root.wifiTab && Network.online && !root.collapse ? 0.5 : 0
                        Behavior on opacity { NumberAnimation { duration: 300 } }
                        text: "↓ " + Network.human(Network.rxRate) + "    ↑ " + Network.human(Network.txRate)
                        color: Colors.fg
                        font.family: Fonts.display
                        font.features: { "tnum": 1 }
                        font.pixelSize: 12
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                        anchors.verticalCenter: power.verticalCenter
                        spacing: 6

                        IconButton {
                            glyph: "󰑐"
                            tint: root.tint
                            mono: root.mono
                            spinning: root.wifiTab ? Network.busy : Bt.scanning
                            tip: I18n.t("act.search")
                            onActivated: {
                                if (root.wifiTab) { Network.refresh(); Network.rescan(); }
                                else { Bt.setScanning(true); Bt.refresh(); }
                            }
                        }
                        IconButton {
                            glyph: root.graphMode ? "󰋚" : "󰝤"
                            tint: root.tint
                            mono: root.mono
                            tip: root.graphMode ? I18n.t("net.asList") : I18n.t("net.asGraph")
                            onActivated: { root.graphMode = !root.graphMode; root.cursorKey = ""; root.hoveredEntry = null; }
                        }
                    }

                    Item {
                        id: ask
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 244 + 12 * (1 - opacity)
                        width: 330
                        height: 100
                        visible: opacity > 0.01
                        enabled: root.pendingSsid !== ""
                        opacity: root.pendingSsid !== "" ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 340; easing.type: Easing.InOutCubic } }

                        Connections {
                            target: root
                            function onPendingSsidChanged() {
                                password.text = "";
                                if (root.pendingSsid !== "") password.forceActiveFocus();
                                else keyHost.forceActiveFocus();
                            }
                        }

                        Plate {
                            width: parent.width
                            height: 48
                            radius: 24
                            color: Qt.rgba(1, 1, 1, 0.09)

                            TextInput {
                                id: password
                                anchors.fill: parent
                                anchors.leftMargin: 22
                                anchors.rightMargin: 22
                                verticalAlignment: TextInput.AlignVCenter
                                horizontalAlignment: TextInput.AlignHCenter
                                color: Colors.fg
                                font.family: Fonts.display
                                font.pixelSize: 16
                                echoMode: TextInput.Password
                                passwordCharacter: "•"
                                selectByMouse: true
                                cursorVisible: activeFocus && text !== ""
                                clip: true
                                Keys.onPressed: event => {
                                    if (event.key === Qt.Key_Escape) {
                                        root.pendingSsid = "";
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        root.submitPassword(password.text);
                                        event.accepted = true;
                                    } else if (event.key === Qt.Key_Tab) event.accepted = true;
                                }
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: password.text === ""
                                text: I18n.t("polkit.password")
                                color: Colors.fgDim
                                opacity: 0.5
                                font.family: Fonts.display
                                font.pixelSize: 16
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 62
                            text: I18n.t("act.escCancel")
                            color: Colors.fgDim
                            opacity: 0.5
                            font.family: Fonts.display
                            font.pixelSize: 12
                        }
                    }

                    Column {
                        id: caption
                        y: 436
                        width: parent.width
                        spacing: 4
                        opacity: root.collapse || (listView.enabled && root.error === "") ? 0 : 1
                        Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.InOutCubic } }

                        Text {
                            x: 40
                            width: parent.width - 80
                            horizontalAlignment: Text.AlignHCenter
                            text: root.pendingSsid !== "" ? root.pendingSsid : root.focusTitle
                            color: Colors.fg
                            elide: Text.ElideRight
                            font.family: Fonts.display
                            font.pixelSize: 21
                            font.weight: Font.DemiBold
                        }
                        Text {
                            x: 40
                            width: parent.width - 80
                            horizontalAlignment: Text.AlignHCenter
                            text: root.error !== "" ? root.error : root.pendingSsid !== "" ? "" : root.focusSub
                            color: root.error !== "" ? Colors.bad : Colors.fgDim
                            opacity: 0.85
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            font.family: Fonts.display
                            font.features: { "tnum": 1 }
                            font.pixelSize: 13
                        }
                    }

                    Row {
                        id: tabs
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 512
                        spacing: 34

                        Repeater {
                            id: tabRep
                            model: [{ key: "wifi", label: "Wi-Fi" }, { key: "bt", label: "Bluetooth" }]
                            Text {
                                required property var modelData
                                readonly property bool on: (root.nextTab || root.tab) === modelData.key
                                text: modelData.label
                                color: Colors.fg
                                opacity: on ? 1 : 0.42
                                Behavior on opacity { NumberAnimation { duration: 260 } }
                                font.family: Fonts.display
                                font.pixelSize: 14
                                font.weight: Font.Medium
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -12
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.switchTab(modelData.key)
                                }
                            }
                        }
                    }
                    Rectangle {
                        readonly property Item at: tabRep.count > 1 ? tabRep.itemAt(root.towardWifi ? 0 : 1) : null
                        y: tabs.y + tabs.height + 7
                        x: at ? tabs.x + at.x + at.width / 2 - 9 : 0
                        width: 18
                        height: 3
                        radius: 1.5
                        color: root.tint
                        Behavior on x { NumberAnimation { duration: 420; easing.type: Easing.InOutCubic } }
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.rightMargin: 26
                        anchors.verticalCenter: tabs.verticalCenter
                        visible: root.hiddenCount > 0 && root.graphMode
                        text: "+" + root.hiddenCount + I18n.t("wall.inList")
                        color: Colors.fgDim
                        opacity: 0.5
                        font.family: Fonts.display
                        font.pixelSize: 12
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -8
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.graphMode = false
                        }
                    }
                }
            }
        }
    }
}
