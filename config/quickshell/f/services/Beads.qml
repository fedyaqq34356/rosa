pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property ListModel items: ListModel {}
    property int count: 0
    property bool shown: false
    property string last: ""
    property double lastAt: 0
    property double deafUntil: 0
    property int seq: 0
    readonly property int most: 12

    function deaf() { return put.running || Date.now() < root.deafUntil; }

    function copied() {
        if (!Prefs.beads || root.deaf()) return;
        take.running = false;
        take.running = true;
    }
    function add(text) {
        const now = Date.now();
        if (text.trim() === "" || text.length > 200000) return;
        if (text === root.last) { root.lastAt = now; return; }
        if (root.count > 0) root.put_(text);
        else if (root.last !== "" && now - root.lastAt < 25000) { root.put_(root.last); root.put_(text); }
        root.last = text;
        root.lastAt = now;
    }
    function put_(text) {
        if (root.count >= root.most) root.drop(root.first(), 1);
        root.items.append({ id: ++root.seq, text: text, gone: 0, turn: 0 });
        root.count++;
        keep.restart();
    }
    function at(id) { for (let i = 0; i < root.items.count; i++) if (root.items.get(i).id === id) return i; return -1; }
    function first() { for (let i = 0; i < root.items.count; i++) if (root.items.get(i).gone === 0) return root.items.get(i).id; return -1; }
    function drop(id, how) {
        const i = root.at(id);
        if (i < 0 || root.items.get(i).gone !== 0) return;
        root.items.setProperty(i, "gone", how);
        root.count--;
        if (root.count === 0) { root.last = ""; keep.stop(); }
    }
    function forget(id) { const i = root.at(id); if (i >= 0) root.items.remove(i); }
    function clear(how) {
        let n = 0;
        for (let i = 0; i < root.items.count; i++) if (root.items.get(i).gone === 0) root.items.setProperty(i, "turn", n++);
        for (let i = 0; i < root.items.count; i++) root.drop(root.items.get(i).id, how);
        root.last = "";
    }
    function paste() {
        if (root.count === 0 || put.running || IslandBus.locked) return;
        const out = [];
        for (let i = 0; i < root.items.count; i++) if (root.items.get(i).gone === 0) out.push(root.items.get(i).text.replace(/\n+$/, ""));
        put.text = out.join("\n");
        put.running = true;
    }

    property bool held: false
    onHeldChanged: if (!root.held && root.count > 0) keep.restart()
    Timer { id: keep; interval: 60000; onTriggered: if (!root.held) root.clear(1) }

    Process {
        id: take
        command: ["timeout", "2", "wl-paste", "-n", "--type", "text"]
        stdout: StdioCollector { onStreamFinished: root.add(this.text) }
    }
    Process {
        id: put
        property string text: ""
        property bool sent: false
        command: [Dictate.dir + "/rosa-paste"]
        stdinEnabled: true
        onStarted: { put.sent = false; put.write(put.text); put.stdinEnabled = false; }
        stdout: SplitParser { onRead: line => { root.deafUntil = Date.now() + 2500; if (line === "sent") { put.sent = true; root.clear(2); } } }
        onExited: { put.stdinEnabled = true; put.text = ""; root.deafUntil = Date.now() + 1500; }
    }
}
