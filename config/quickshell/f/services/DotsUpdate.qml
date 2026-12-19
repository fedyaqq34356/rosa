pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    id: root

    property bool available: false
    property int commits: 0
    property real bytes: 0
    property int files: 0
    property bool busy: false
    property bool shellFix: false
    property string peekedSha: ""

    readonly property string script: Quickshell.env("HOME") + "/.local/bin/rosa-update"

    function refresh() {
        if (root.busy)
            return;
        root.busy = true;
        check.running = true;
    }

    function open() {
        Quickshell.execDetached(["env", "ROSA_LANG=" + Prefs.language, root.script, "gui"]);
    }

    function size() {
        if (root.shellFix && root.commits === 0)
            return Prefs.language === "ru" ? "починка" : "fix";
        const b = root.bytes;
        if (b >= 1048576)
            return (b / 1048576).toFixed(1) + " MB";
        if (b >= 1024)
            return Math.round(b / 1024) + " KB";
        return Math.round(b) + " B";
    }

    Process {
        id: check
        command: [root.script, "--check"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    root.commits = r.commits || 0;
                    root.bytes = r.bytes || 0;
                    root.files = r.files || 0;
                    root.available = !!r.available;
                    root.shellFix = !!r.shell;
                } catch (e) {
                    root.available = false;
                }
            }
        }
        onExited: root.busy = false
    }

    Timer {
        interval: 20 * 1000
        running: true
        onTriggered: root.refresh()
    }

    Process {
        id: peek
        command: [root.script, "--peek"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (r.new && r.sha !== root.peekedSha) {
                        root.peekedSha = r.sha || "";
                        root.refresh();
                    }
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 60 * 1000
        running: true
        repeat: true
        onTriggered: {
            if (!root.busy && !peek.running)
                peek.running = true;
        }
    }

    Timer {
        interval: 30 * 60 * 1000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    IpcHandler {
        target: "dotsUpdate"
        function refresh(): void { root.refresh(); }
        function open(): void { root.open(); }
        function status(): string {
            return root.available ? root.commits + " " + root.size() : "none";
        }
    }
}
