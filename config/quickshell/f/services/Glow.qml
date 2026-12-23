pragma Singleton

import Quickshell
import Quickshell.Hyprland
import QtQuick
import "root:/design"
import "root:/services"

Singleton {
    id: root

    readonly property string budget: {
        if (Prefs.glow === "full" || Prefs.glow === "calm") return Stage.gaming ? "still" : Prefs.glow;
        return Stage.gaming ? "still" : Power.present && !Power.plugged ? "calm" : "full";
    }
    readonly property bool moving: root.budget === "full"
    readonly property bool lit: root.budget !== "still"

    property var embers: []
    readonly property var quietApps: Prefs.quietApps
    function quietApp(app) { return root.quietApps.indexOf((app || "").toLowerCase()) >= 0; }
    function isQuiet(e) {
        if (!Prefs.quietLight || e.critical) return false;
        const l = e.live;
        return root.quietApp(e.app) || !!l && l.urgency === 0;
    }
    function ember(e) {
        const next = root.embers.slice();
        const i = next.findIndex(o => o.app === e.app);
        const one = { app: e.app, icon: e.icon, hue: NotifHistory.appColor(e.app), list: (i >= 0 ? next[i].list : []).concat([e]).slice(-5) };
        if (i >= 0) next[i] = one; else next.push(one);
        root.embers = next.slice(-4);
        cool.restart();
        if (e.live) e.live.closed.connect(() => root.snuff(e));
    }
    function snuff(e) {
        if (!root.embers.some(o => o.list.indexOf(e) >= 0)) return;
        root.embers = root.embers.map(o => Object.assign({}, o, { list: o.list.filter(x => x !== e) })).filter(o => o.list.length);
    }
    Connections {
        target: Prefs
        function onWorkLightChanged() { if (!Prefs.workLight) root.works = []; }
        function onBeaconChanged() { if (!Prefs.beacon) root.call = null; }
        function onQuietLightChanged() { if (!Prefs.quietLight) root.embers = []; }
    }
    function pour() {
        const all = root.embers;
        root.embers = [];
        const out = [];
        for (const o of all) for (const e of o.list) out.push(e);
        return out;
    }
    function hushApp(app) {
        const k = (app || "").toLowerCase();
        if (k === "") return false;
        const was = root.quietApp(k);
        Prefs.set("quietApps", was ? root.quietApps.filter(a => a !== k) : root.quietApps.concat([k]));
        return !was;
    }
    Timer { id: cool; interval: 45 * 60000; onTriggered: root.embers = [] }

    readonly property var next: Prefs.timeThread ? Reminders.soon : null
    readonly property real hourLeft: {
        if (!root.next) return -1;
        const ms = root.next.at - Reminders.now;
        return ms > 0 && ms <= 3600000 ? ms / 3600000 : -1;
    }

    property var call: null
    property bool shown: false
    function bare(a) { return ("" + a).replace(/^0x/, "").toLowerCase(); }
    function raise(addr) {
        if (!Prefs.beacon || !root.lit) return;
        const t = Hyprland.toplevels.values.find(o => root.bare(o.address) === root.bare(addr));
        const here = Hyprland.focusedWorkspace;
        if (!t || !t.workspace || !here || t.workspace.id === here.id || t.workspace.id < 1) return;
        const cls = t.wayland ? t.wayland.appId : t.lastIpcObject ? t.lastIpcObject.class : "";
        root.call = { addr: root.bare(addr), side: t.workspace.id > here.id ? 1 : -1, ws: t.workspace.id, cls: cls || "" };
        fade.restart();
    }
    Timer { id: fade; interval: 60000; onTriggered: root.call = null }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "urgent") root.raise(e.data);
            else if (root.call && (e.name === "activewindowv2" || e.name === "closewindow") && root.bare(e.data) === root.call.addr) root.call = null;
            else if (root.call && e.name === "workspacev2") {
                const id = parseInt(e.data);
                if (id === root.call.ws) root.call = null;
                else root.call = Object.assign({}, root.call, { side: root.call.ws > id ? 1 : -1 });
            }
        }
    }

    signal dawned()
    function greet() {
        const day = Qt.formatDate(new Date(), "yyyy-MM-dd");
        if (!Prefs.loaded || !Prefs.dawn || Prefs.dawnDay === day || new Date().getHours() < 4 || IslandBus.locked) return;
        Prefs.set("dawnDay", day);
        if (root.lit) wake.restart();
    }
    Timer { id: wake; interval: 1600; onTriggered: root.dawned() }
    Connections { target: Prefs; function onLoadedChanged() { root.greet(); } }
    Connections { target: IslandBus; function onLockedChanged() { root.greet(); } }
    Component.onCompleted: root.greet()

    property var works: []
    function workOn(id, addr) {
        if (!Prefs.workLight || !addr) return;
        root.works = root.works.filter(w => w.id !== id).concat([{ id: id, addr: root.bare(addr), at: Date.now(), end: "" }]).slice(-6);
    }
    function workOff(id, code) {
        const w = root.works.find(o => o.id === id);
        if (!w) return;
        const seen = Date.now() - w.at > 4000 && code !== 130 && code !== 148;
        root.works = root.works.filter(o => o !== w).concat(seen ? [Object.assign({}, w, { end: code === 0 ? "ok" : "bad" })] : []);
    }
    function workGone(w) { root.works = root.works.filter(o => o.id !== w.id); }
}
