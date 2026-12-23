pragma Singleton

import Quickshell
import QtQuick
import "root:/services"

Singleton {
    id: root

    property real forced: -1
    readonly property real minute: root.forced >= 0 ? root.forced : Weather.nowMin
    readonly property var today: Weather.forecast.length > 0 ? Weather.forecast[0] : null
    readonly property real rise: root.today && root.today.rise >= 0 ? root.today.rise : root.guess.rise
    readonly property real set: root.today && root.today.set > root.rise ? root.today.set : root.guess.set

    readonly property var guess: {
        const now = new Date();
        const start = new Date(now.getFullYear(), 0, 1);
        const n = Math.floor((now - start) / 86400000) + 1;
        const tilt = -0.4093 * Math.cos(2 * Math.PI * (n + 10) / 365);
        const half = Math.acos(-Math.tan(48 * Math.PI / 180) * Math.tan(tilt)) / Math.PI * 720;
        const noon = 735 + (start.getTimezoneOffset() - now.getTimezoneOffset());
        return root.minute < -1 ? null : { rise: Math.round(noon - half), set: Math.round(noon + half) };
    }

    readonly property bool day: root.minute >= root.rise && root.minute <= root.set
    readonly property real walk: {
        if (root.day)
            return (root.minute - root.rise) / Math.max(1, root.set - root.rise);
        const night = 1440 - (root.set - root.rise);
        return 1 - ((root.minute - root.set + 1440) % 1440) / Math.max(1, night);
    }
    readonly property real high: Math.sin(Math.PI * root.walk)
    readonly property real light: {
        const from = Math.min(Math.abs(root.minute - root.rise), Math.abs(root.minute - root.set));
        const k = Math.max(0, Math.min(1, 0.5 + (root.day ? 0.5 : -0.5) * from / 40));
        return k * k * (3 - 2 * k);
    }
    readonly property real gold: root.light * Math.exp(-Math.pow(root.high / 0.42, 2))

    readonly property bool on: Prefs.sunLight
    readonly property vector4d key: {
        if (!root.on)
            return Qt.vector4d(-0.351, -0.802, 0.481, 1);
        const x = (root.walk - 0.5) * 1.70;
        const y = -0.52 - 0.34 * root.high;
        const z = 0.46;
        const n = Math.sqrt(x * x + y * y + z * z);
        return Qt.vector4d(x / n, y / n, z / n, 0.62 + 0.38 * root.light + 0.16 * root.gold);
    }
    readonly property color tint: {
        if (!root.on)
            return Qt.rgba(1, 0.985, 0.97, 1);
        const m = (a, b, k) => a + (b - a) * k;
        const r = m(0.74, 1.0, root.light);
        const g = m(m(0.86, 0.985, root.light), 0.74, root.gold * 0.85);
        const b = m(m(1.0, 0.97, root.light), 0.46, root.gold * 0.85);
        return Qt.rgba(r, g, b, 1);
    }
}
