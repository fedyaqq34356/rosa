pragma Singleton

import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import "root:/services"

Singleton {
    id: root

    property bool armed: false
    property bool test: false
    readonly property var apps: ["telegram", "ayugram", "64gram", "signal", "whatsapp", "zapzap", "viber", "element", "keepass", "bitwarden",
        "1password", "proton.?pass", "enpass", "seahorse", "thunderbird", "geary", "evolution", "betterbird"]
    readonly property var titles: ["private browsing", "incognito", "inprivate", "приватн", "инкогнито", "інкогніто", "анонімн", "bitwarden", "1password"]
    readonly property var layers: ["qs-notifications", "qs-notifcenter", "qs-notifdeck", "qs-clipboard", "qs-ink", "qs-dictation", "qs-recall", "qs-seen", "qs-captions",
        "qs-calendar", "qs-lead", "qs-gaze", "qs-portal", "qs-sentry", "qs-stars", "qs-cut", "qs-shelf", "qs-beacon", "qs-work", "qs-beads", "qs-vessels", "qs-polkit", "qs-pocket", "qs-net"]

    readonly property bool choosing: Hyprland.toplevels.values.some(t => /hyprland-share-picker/i.test(t.wayland?.appId ?? ""))
    readonly property bool streaming: Pipewire.nodes.values.some(n => n && /^xdph-streaming/.test(n.name || ""))
    readonly property bool sharing: root.choosing || root.streaming || root.test
    property bool on: false

    property var marked: []
    onMarkedChanged: if (root.known) book.setText(JSON.stringify({ of: root.session, list: root.marked }))
    property bool known: false
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? ""
    FileView {
        id: book
        path: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/rosa-veil.json"
        blockLoading: true
        printErrors: false
    }
    function recall() {
        if (root.known) return;
        try {
            const o = JSON.parse(book.text());
            if (o.of === root.session && Array.isArray(o.list)) root.marked = o.list.filter(a => /^0x[0-9a-f]+$/.test(a));
        } catch (e) {}
        root.known = true;
    }
    function isMarked(addr) { return root.marked.indexOf(Wins.clean(addr)) >= 0; }

    onSharingChanged: root.settle()
    onArmedChanged: {
        if (!root.armed) return;
        root.recall();
        root.settle();
        if (!root.on) root.apply();
    }
    readonly property bool wanted: Prefs.shareVeil
    onWantedChanged: root.settle()

    function settle() {
        if (root.armed && root.wanted && root.sharing) {
            linger.stop();
            if (!root.on) { root.on = true; root.apply(); }
        } else if (root.on)
            linger.restart();
    }
    Timer { id: linger; interval: 2500; onTriggered: { root.on = false; root.apply(); } }

    function quote(s) { return '"' + s.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"'; }

    function apply() {
        const v = root.on ? "true" : "false";
        const any = list => root.quote("(?i).*(" + list.join("|") + ").*");
        const rim = 'border_color = "rgba(ffd9a0cc) rgba(ffffff22) 45deg", ';
        let code = 'if not ROSA_VEIL then ROSA_VEIL = {'
            + ' hl.window_rule({ name = "rosa-veil-app", match = { class = ' + any(root.apps) + ' }, ' + rim + 'no_screen_share = true }),'
            + ' hl.window_rule({ name = "rosa-veil-title", match = { title = ' + any(root.titles) + ' }, ' + rim + 'no_screen_share = true }),'
            + ' hl.layer_rule({ name = "rosa-veil-layer", match = { namespace = "^(' + root.layers.join("|") + ')$" }, no_screen_share = true }) } end '
            + 'for _, r in ipairs(ROSA_VEIL) do r:set_enabled(' + v + ') end ';
        for (const a of root.marked)
            code += root.prop(a, root.on);
        Quickshell.execDetached(["hyprctl", "eval", code]);
    }

    function prop(addr, hide) {
        return 'pcall(hl.dispatch, hl.dsp.window.set_prop({ window = "address:' + addr + '", prop = "no_screen_share", value = "' + (hide ? "1" : "unset") + '" })) ';
    }

    function mark() {
        const a = Wins.active;
        if (a === "") return;
        const had = root.isMarked(a);
        root.marked = had ? root.marked.filter(x => x !== a) : root.marked.concat([a]);
        if (root.on)
            Quickshell.execDetached(["hyprctl", "eval", root.prop(a, !had)]);
        IslandBus.finished(had ? "\u{f0208}" : "\u{f0209}", I18n.t(had ? "veil.shown" : "veil.hidden"));
    }

    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "configreloaded" && root.on)
                root.apply();
            else if (e.name === "closewindow" && root.marked.length > 0)
                root.marked = root.marked.filter(x => x !== Wins.clean(e.data));
        }
    }
}
