pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick

Singleton {
    id: root

    property bool paired: false
    property bool near: false
    property string name: ""
    property int charge: -1
    property bool charging: false

    property bool ringing: false
    property string who: ""
    property var notes: []
    property bool seen: false

    signal photo(string path)
    signal given(bool ok)
    signal hungUp()

    readonly property var refuse: root.find(root.notes, /отклон|сброс|заверш|відхил|decline|reject|dismiss call|hang/i)
    readonly property var quiet: root.find(root.notes, /mute|звук|тих|без зв/i)

    function find(notes, re) {
        for (const n of notes) {
            const a = n && n.actions ? n.actions.find(x => re.test(x.text)) : null;
            if (a)
                return a;
        }
        return null;
    }

    function mine(n) {
        return /kdeconnect|kde connect/i.test((n.desktopEntry || "") + " " + (n.appName || ""));
    }

    function event(n) {
        return n && n.hints && n.hints["x-kde-eventId"] ? String(n.hints["x-kde-eventId"]) : "";
    }

    function plain(s) {
        return String(s || "").replace(/<[^>]*>/g, "").replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'")
            .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&").trim();
    }

    function guise(n) {
        if (!n || !root.mine(n) || root.event(n) !== "notification")
            return null;
        const app = String(n.summary || "").trim(), body = root.plain(n.body);
        const m = /^([^\n]{1,60}?): ([\s\S]+)$/.exec(body);
        const entry = root.entryOf(app);
        const own = entry && entry.icon ? entry.icon : "";
        return {
            app: app, entry: entry,
            icon: own !== "" ? own : Quickshell.iconPath("smartphone", true) !== "" ? "smartphone" : "kdeconnect",
            summary: m ? m[1] : app,
            body: m ? m[2] : body
        };
    }

    readonly property var apps: DesktopEntries.applications.values
    readonly property var tops: ToplevelManager.toplevels.values

    function entryOf(app) {
        const key = app.toLowerCase();
        if (key.length < 3)
            return null;
        const list = root.apps;
        return list.find(e => (e.name || "").toLowerCase() === key)
            || list.find(e => (e.id || "").toLowerCase().split(/[.\-_]/).includes(key)) || null;
    }

    function open(entry) {
        const ids = [entry.id, entry.startupClass].filter(x => x).map(x => x.toLowerCase());
        return root.tops.some(t => ids.includes((t.appId || "").toLowerCase()));
    }

    property var fresh: []

    function twin(g) {
        const now = Date.now();
        return (g.entry && root.open(g.entry))
            || root.fresh.some(f => now - f.at < 120000 && f.who === g.summary && f.body === g.body);
    }

    function take(n) {
        if (!root.mine(n)) {
            root.fresh = [{ who: root.plain(n.summary), body: root.plain(n.body), at: Date.now() }].concat(root.fresh).slice(0, 12);
            return "";
        }
        const g = root.guise(n);
        const text = (n.summary || "") + "\n" + (n.body || "");
        const calls = root.event(n) === "callReceived"
                   || g !== null && root.ringing && /incoming call|входящ|вхідн/i.test(text);
        if (calls && Prefs.phoneCalls) {
            root.notes = [n].concat(root.notes);
            n.closed.connect(() => {
                root.notes = root.notes.filter(x => x !== n);
                if (root.notes.length === 0)
                    calm.restart();
            });
            if (!root.ringing)
                root.ring(root.plain(n.body || n.summary).replace(/^(incoming call from|входящий (звонок|вызов) от|вхідний (дзвінок|виклик) від)\s*:?\s*/i, ""));
            return "call";
        }
        if (g === null)
            return "";
        if (Prefs.phoneCodes)
            root.sniff(text);
        return root.twin(g) ? "drop" : "";
    }

    function all(re, text) {
        const out = [];
        for (let m = re.exec(text); m !== null; m = re.exec(text)) {
            out.push(m);
            re.lastIndex = m[0] === "" ? re.lastIndex + 1 : m.index + Math.max(1, m[0].length - 1);
        }
        return out;
    }

    function code(text) {
        const key = /(^|[^a-zа-яёіїєґ])(код|кода|кодом|code|otp|pin|пін|пин|парол[а-яёіїєґ]*|password|passcode|verification|підтвердж[а-яёіїєґ]*|подтвержд[а-яёіїєґ]*)(?![a-zа-яёіїєґ])/gi;
        const words = root.all(key, text).map(m => [m.index + m[1].length, m.index + m[0].length]);
        const nums = root.all(/(^|\bG-|[^\d+.,:\/-])(\d{3}[ -]\d{3}|\d{4,8})(?![\d.,:\/-]*\d)/g, text);
        let code = "", best = 1e9;
        for (const m of nums) {
            const a = m.index + m[1].length, b = a + m[2].length;
            for (const w of words) {
                const gap = a >= w[1] ? text.slice(w[1], a) : text.slice(b, w[0]);
                const far = gap.length + (/[.!?\n]/.test(gap) ? 40 : 0);
                if (far < best) {
                    best = far;
                    code = m[2].replace(/\D/g, "");
                }
            }
        }
        return code;
    }

    function sniff(text) {
        const code = root.code(text);
        if (code === "")
            return "";
        Quickshell.execDetached(["wl-copy", "--sensitive", "--", code]);
        IslandBus.finished("\u{f011c}", code);
        return code;
    }

    property real deafTill: 0

    function ring(who) {
        if (Date.now() < root.deafTill)
            return;
        root.who = who;
        root.ringing = true;
        calm.stop();
        fuse.restart();
    }

    function stop() {
        fuse.stop();
        root.ringing = false;
        root.who = "";
    }

    function hangUp() {
        if (!root.refuse)
            return;
        root.refuse.invoke();
        root.hungUp();
        root.stop();
    }

    function hush() {
        if (root.quiet)
            root.quiet.invoke();
        root.deafTill = Date.now() + 30000;
        root.stop();
    }

    function give(urls) {
        const list = (urls || []).map(u => u.toString()).filter(u => u.startsWith("file://"));
        if (list.length === 0 || !root.near || !bridge.running)
            return false;
        bridge.write(JSON.stringify({ give: list }) + "\n");
        return true;
    }

    function hear(line) {
        let m = null;
        try { m = JSON.parse(line); } catch (e) { return; }
        if (m.kind === "state") {
            root.paired = m.paired;
            root.near = m.near;
            root.name = m.name;
            root.charge = m.charge;
            root.charging = m.charging;
            if (m.near)
                root.seen = true;
        } else if (m.kind === "call") {
            if (m.event === "callReceived") {
                if (Prefs.phoneCalls)
                    root.ring(m.name || m.number);
            } else {
                root.deafTill = 0;
                root.stop();
            }
        } else if (m.kind === "file") {
            const path = decodeURIComponent(("" + m.url).replace(/^file:\/\//, ""));
            if (/\.(jpe?g|png|webp|gif|bmp)$/i.test(path))
                root.photo(path);
            else
                IslandBus.finished("\u{f011c}", path.split("/").pop());
        } else if (m.kind === "given") {
            root.given(m.ok);
        }
    }

    Timer { id: calm; interval: 1200; onTriggered: if (root.notes.length === 0) root.stop() }
    Timer { id: fuse; interval: 60000; onTriggered: root.stop() }

    Process {
        id: bridge
        running: true
        command: ["python3", Quickshell.shellPath("services/phone.py")]
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root.hear(line) }
        onExited: code => {
            root.near = false;
            if (code !== 3)
                again.restart();
        }
    }
    Timer { id: again; interval: 8000; onTriggered: bridge.running = true }

    property bool gone: false
    onNearChanged: {
        root.gone = false;
        if (root.near)
            away.stop();
        else if (root.seen)
            away.restart();
    }
    Timer { id: away; interval: 45000; onTriggered: root.gone = true }
    IdleMonitor { id: still; enabled: Prefs.phoneLock; timeout: 60; respectInhibitors: true }
    readonly property bool left: Prefs.phoneLock && root.gone && still.isIdle && !IslandBus.locked
    onLeftChanged: if (root.left) {
        root.gone = false;
        root.seen = false;
        Quickshell.execDetached([Quickshell.env("HOME") + "/.config/hypr/scripts/lock/lock.sh"]);
    }
}
