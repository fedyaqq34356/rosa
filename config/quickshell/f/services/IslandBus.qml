pragma Singleton

import Quickshell
import QtQuick

Singleton {
    id: root

    signal failed(string glyph, string text)
    signal finished(string glyph, string text)

    property bool searching: false
    property string searchScreen: ""
    property string query: ""
    property int cursor: 0
    property string mode: "app"
    property string calc: ""
    property string hint: ""
    property string hintGlyph: ""
    property color hue: "#ffffff"
    property bool hueOn: false

    readonly property int searchW: 600
    readonly property int searchH: 44

    property var finder: null
    property real findH: 0
    property var seekWin: null

    signal keyed(int dir)
    signal nomatch()

    property real isleX: 0
    property real isleY: 0
    property real isleW: 0
    property real isleH: 0
    property real isleR: 0
    property string isleScreen: ""
    property int watch: 0
    property real veil: 0

    property real reach: 0

    property string gameScreen: ""

    property var holdOwner: null
    property real holdW: 0
    property real holdH: 0
    property real holdK: 0
    property real holdR: 28
    property real holdTone: 0
    property real holdMax: 0
    property real restW: 110
    signal holdFreed()
    signal ripple(real x, real y, real amp)
    property var handOwner: null
    function letGo(owner) {
        if (root.handOwner !== owner) return;
        root.handOwner = null;
        root.handOn = false;
        root.handDown = false;
    }
    property bool handOn: false
    property bool handDown: false
    property real handX: 0
    property real handY: 0
    property real holdLean: 0
    property color holdGlow: "#ffffff"
    function hold(owner, w, h, k, r, tone, maxH) {
        const t = tone === undefined ? k : tone;
        if (k > 0.002 || t > 0.002) {
            root.holdOwner = owner;
            root.holdW = w;
            root.holdH = h;
            root.holdR = r;
            root.holdK = k;
            root.holdTone = t;
            root.holdMax = maxH === undefined ? h : maxH;
        } else if (root.holdOwner === owner) {
            root.holdK = 0;
            root.holdTone = 0;
            root.holdOwner = null;
            root.holdFreed();
        }
    }
    property var reachMap: ({})
    function reachFrom(owner, w, g) {
        const key = "" + owner;
        const v = Math.min(380, 0.42 * Math.max(0, w - 260)) * Math.pow(Math.max(0, Math.min(1.15, g)), 0.6);
        if (v > 0.5) root.reachMap[key] = v;
        else delete root.reachMap[key];
        let m = 0;
        for (const k in root.reachMap) m = Math.max(m, root.reachMap[k]);
        if (Math.abs(m - root.reach) > 0.3 || m === 0) root.reach = m;
    }
    property bool locked: false
    property bool crabDemo: false
    property string dlText: ""

    signal launching(var info)
    signal dropOff(var info)
    signal dropFly(var info)
    property bool dropAway: false
    onSearchingChanged: if (root.searching) root.dropAway = false

    property bool pourReady: false
    property bool pouring: false
    signal wallPour(string path, string screen, real x, real y)

    signal wallApplied(string path, color tone)

    signal calendarAt(real ms)
    signal sysOpen()
    signal procsOpen()
}
