pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property var ids: ["work", "game", "study", "cinema", "stream", "sport"]
    readonly property var glyphs: ({
        work: "󰃖", game: "󰊗", study: "󰑴", cinema: "󰿎", stream: "󰄀", sport: "󰑮"
    })
    readonly property var knobs: ["dnd", "idle", "widgets", "dock", "sfx", "anim", "gaps", "wall", "apps"]

    readonly property var defaults: ({
        work:   { dnd: "keep", idle: "on",  widgets: "keep", dock: "keep", sfx: "keep", anim: "keep", gaps: "keep",  wall: "", apps: "" },
        game:   { dnd: "on",   idle: "off", widgets: "off",  dock: "off",  sfx: "off",  anim: "off",  gaps: "none",  wall: "", apps: "" },
        study:  { dnd: "on",   idle: "on",  widgets: "off",  dock: "keep", sfx: "off",  anim: "keep", gaps: "keep",  wall: "", apps: "" },
        cinema: { dnd: "on",   idle: "off", widgets: "off",  dock: "off",  sfx: "off",  anim: "keep", gaps: "none",  wall: "", apps: "" },
        stream: { dnd: "on",   idle: "off", widgets: "keep", dock: "keep", sfx: "off",  anim: "keep", gaps: "keep",  wall: "", apps: "" },
        sport:  { dnd: "on",   idle: "off", widgets: "off",  dock: "off",  sfx: "off",  anim: "keep", gaps: "keep",  wall: "", apps: "", subs: "on", view: "0" }
    })

    property string active: ""
    property var modes: ({})
    property var snap: null
    readonly property bool loaded: file.loaded

    function get(id, knob) {
        const m = root.modes[id];
        if (m && m[knob] !== undefined)
            return m[knob];
        const d = root.defaults[id];
        return d ? d[knob] : "keep";
    }

    function setKnob(id, knob, value) {
        const all = Object.assign({}, root.modes);
        const m = Object.assign({}, all[id] || {});
        m[knob] = value;
        all[id] = m;
        root.modes = all;
        root.save();
        if (root.active === id && knob !== "apps" && knob !== "subs" && knob !== "view")
            root.apply(id, false);
    }

    function reset(id) {
        const all = Object.assign({}, root.modes);
        delete all[id];
        root.modes = all;
        root.save();
        if (root.active === id)
            root.apply(id, false);
    }

    function toggle(id) {
        if (root.active === id)
            root.off();
        else
            root.on(id);
    }

    function on(id) {
        if (root.ids.indexOf(id) < 0)
            return;
        if (root.snap === null) {
            snapper.pending = id;
            snapper.running = true;
            return;
        }
        root.active = id;
        root.apply(id, true);
        root.save();
        IslandBus.finished(root.glyphs[id], I18n.t("mode.on." + id));
    }

    function off() {
        if (root.active === "")
            return;
        const was = root.active;
        root.restore();
        root.active = "";
        root.snap = null;
        root.save();
        IslandBus.finished(root.glyphs[was], I18n.t("mode.off"));
    }

    function apply(id, launch) {
        if (!root.snap)
            return;
        const s = root.snap;
        const b = (k) => {
            const v = root.get(id, k);
            return v === "keep" ? s[k] : v === "on";
        };
        Dnd.active = b("dnd");
        Dnd.sync();
        Prefs.set("idleEnabled", b("idle"));
        Prefs.set("widgetsEnabled", b("widgets"));
        Prefs.set("dockEnabled", b("dock"));
        Prefs.set("sfxEnabled", b("sfx"));

        const anim = root.get(id, "anim");
        const gaps = root.get(id, "gaps");
        root.hypr([
            ["animations:enabled", anim === "keep" ? s.anim : (anim === "on" ? "true" : "false")],
            ["general:gaps_in", gaps === "keep" ? s.gapsIn : gaps === "tight" ? "2" : "0"],
            ["general:gaps_out", gaps === "keep" ? s.gapsOut : gaps === "tight" ? "4" : "0"]
        ]);

        const wall = root.get(id, "wall");
        root.wallpaper(wall !== "" ? wall : s.wall);

        if (launch) {
            const apps = ("" + root.get(id, "apps")).split("\n")
                .map((a) => a.trim()).filter((a) => a !== "");
            for (const a of apps)
                Quickshell.execDetached(["sh", "-c", "setsid -f " + a + " >/dev/null 2>&1"]);
        }
    }

    function restore() {
        const s = root.snap;
        if (!s)
            return;
        Dnd.active = s.dnd;
        Dnd.sync();
        Prefs.set("idleEnabled", s.idle);
        Prefs.set("widgetsEnabled", s.widgets);
        Prefs.set("dockEnabled", s.dock);
        Prefs.set("sfxEnabled", s.sfx);
        root.hypr([
            ["animations:enabled", s.anim],
            ["general:gaps_in", s.gapsIn],
            ["general:gaps_out", s.gapsOut]
        ]);
        root.wallpaper(s.wall);
    }

    property string lastWall: ""

    function wallpaper(path) {
        if (!path || path === root.lastWall)
            return;
        root.lastWall = path;
        Quickshell.execDetached(["sh", "-c",
            'cur=$(cat "$HOME/.config/hypr/current-wallpaper" 2>/dev/null); ' +
            '[ "$cur" = "$1" ] || [ ! -f "$1" ] || exec "$HOME/.config/hypr/scripts/wallpaper/set-wallpaper.sh" "$1"',
            "sh", path]);
    }

    function hypr(pairs) {
        const cmd = pairs.map((p) => 'hyprdo keyword ' + p[0] + ' "' + ("" + p[1]).replace(/[^0-9a-z ]/gi, "") + '"').join("; ");
        Quickshell.execDetached(["sh", "-c", cmd + " >/dev/null 2>&1"]);
    }

    Process {
        id: snapper
        property string pending: ""
        command: ["sh", "-c",
            'g() { hyprctl getoption "$1" -j 2>/dev/null | jq -r \'.css // .int // .bool | tostring\' 2>/dev/null | cut -d" " -f1; }; ' +
            'printf "%s\\n%s\\n%s\\n%s\\n" "$(g general:gaps_in)" "$(g general:gaps_out)" "$(g animations:enabled)" ' +
            '"$(cat "$HOME/.config/hypr/current-wallpaper" 2>/dev/null)"']
        stdout: StdioCollector {
            onStreamFinished: {
                const l = this.text.split("\n");
                const num = (v, d) => /^[0-9]+$/.test(v || "") ? v : d;
                root.snap = {
                    dnd: Dnd.active,
                    idle: Prefs.idleEnabled,
                    widgets: Prefs.widgetsEnabled,
                    dock: Prefs.dockEnabled,
                    sfx: Prefs.sfxEnabled,
                    gapsIn: num(l[0], "4"),
                    gapsOut: num(l[1], "8"),
                    anim: l[2] === "false" ? "false" : "true",
                    wall: (l[3] || "").trim()
                };
                root.lastWall = root.snap.wall;
                const id = snapper.pending;
                snapper.pending = "";
                if (id !== "")
                    root.on(id);
            }
        }
    }

    Timer {
        id: flush
        interval: 400
        onTriggered: root.writeNow()
    }

    function save() { flush.restart(); }

    function writeNow() {
        flush.stop();
        store.active = root.active;
        store.modes = root.modes;
        store.snap = root.snap;
        file.writeAdapter();
    }

    FileView {
        id: file
        path: Quickshell.statePath("modes.json")

        onLoaded: {
            root.modes = store.modes || ({});
            root.snap = store.snap || null;
            root.active = root.snap && root.ids.indexOf(store.active) >= 0 ? store.active : "";
            if (root.active !== "") {
                root.lastWall = "";
                const s = root.snap;
                const anim = root.get(root.active, "anim");
                const gaps = root.get(root.active, "gaps");
                root.hypr([
                    ["animations:enabled", anim === "keep" ? s.anim : (anim === "on" ? "true" : "false")],
                    ["general:gaps_in", gaps === "keep" ? s.gapsIn : gaps === "tight" ? "2" : "0"],
                    ["general:gaps_out", gaps === "keep" ? s.gapsOut : gaps === "tight" ? "4" : "0"]
                ]);
            }
        }

        onLoadFailed: (error) => {
            if (error === FileViewError.FileNotFound)
                root.save();
        }

        JsonAdapter {
            id: store
            property string active: ""
            property var modes: ({})
            property var snap: null
        }
    }

    IpcHandler {
        target: "modes"
        function set(id: string): void { root.on(id); }
        function toggle(id: string): void { root.toggle(id); }
        function off(): void { root.off(); }
        function current(): string { return root.active; }
    }
}
