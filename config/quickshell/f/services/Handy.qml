pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property string dir: Quickshell.env("HOME") + "/.config/hypr/scripts/tools/"
    property bool armed: false
    property double quietUntil: 0
    function hushed() { return relay.running || Date.now() < root.quietUntil; }

    property bool hushing: false
    readonly property bool talking: Prefs.callHush && Privacy.mic
    onTalkingChanged: settle.restart()
    Timer {
        id: settle
        interval: 2500
        onTriggered: {
            if (root.talking && !root.hushing && !Dnd.active) {
                root.hushing = true;
                Dnd.toggle();
            } else if (!root.talking && root.hushing) {
                root.hushing = false;
                if (Dnd.active)
                    Dnd.toggle();
            }
        }
    }
    Connections {
        target: Dnd
        function onActiveChanged() { if (!Dnd.active) root.hushing = false; }
    }

    property string sinkName: ""
    property bool sinkEars: false
    function sinkMoved() {
        const s = Pipewire.defaultAudioSink;
        if (!s)
            return;
        const was = root.sinkName, ears = root.sinkEars;
        root.sinkName = s.name;
        root.sinkEars = /blue|headphone|headset|earbud|airpod|buds|наушн/i.test(s.name + " " + (s.description || "") + " " + (s.nickname || ""));
        if (!Prefs.earsPause || !ears || root.sinkEars || was === s.name || !Media.playing || !Media.canToggle)
            return;
        if (!Pipewire.nodes.values.some(n => n && n.name === was))
            Media.toggle();
    }
    Connections {
        target: Pipewire
        function onDefaultAudioSinkChanged() { root.sinkMoved(); }
    }
    Component.onCompleted: root.sinkMoved()

    function link(text) {
        if (Prefs.cleanLinks && /^\s*https?:\/\/\S+[?&]/.test(text) && !cut.running)
            cut.running = true;
    }
    Process { id: cut; command: [root.dir + "rosa-link"] }

    function relayout() { if (!relay.running && !IslandBus.locked) relay.running = true; }
    Process {
        id: relay
        command: [root.dir + "rosa-relayout"]
        stdout: SplitParser {
            onRead: line => {
                root.quietUntil = Date.now() + 2500;
                if (line === "term")
                    IslandBus.failed("\u{f030c}", I18n.t("handy.term"));
                else if (line === "none")
                    IslandBus.failed("\u{f030c}", I18n.t("handy.none"));
            }
        }
    }
}
