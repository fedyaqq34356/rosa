import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"
import "melt.js" as Lab

Scope {
    id: root

    property var screenOverride: null
    property string sample: ""
    property string phase: ""
    readonly property bool alive: root.phase !== ""
    property var forms: []
    property int at: 0
    property bool netBusy: false
    property bool netBad: false
    property int session: 0
    readonly property var form: root.forms.length > 0 ? root.forms[root.at] : null

    function begin() {
        if (root.alive)
            return;
        win.held = Focus.screen;
        root.forms = [];
        root.at = 0;
        root.netBad = false;
        root.session += 1;
        win.reset();
        root.phase = "ask";
        if (root.sample !== "")
            root.take(root.sample);
        else
            paste.running = true;
    }

    function take(text) {
        if (root.phase !== "ask")
            return;
        if (text.trim() === "") {
            IslandBus.failed("󰅌", I18n.t("melt.empty"));
            root.over();
            return;
        }
        root.forms = Lab.kinds(text);
        root.phase = "on";
        win.pour(text);
    }

    function shift(dir) {
        if (root.phase !== "on" || root.forms.length < 2)
            return;
        root.at = (root.at + dir + root.forms.length) % root.forms.length;
        win.dir = dir;
        if (root.form.id === "tr" && root.form.text === "") {
            linger.restart();
            return;
        }
        Sfx.tick();
        win.pour(root.form.text);
    }

    function ask() {
        if (root.netBusy)
            return;
        root.netBad = false;
        root.netBusy = true;
        const src = root.forms[0].text.slice(0, 1800);
        const to = Lab.cyrillic(src) ? "en" : I18n.lang === "en" ? "en" : "ru";
        net.text = src;
        net.session = root.session;
        net.command = ["curl", "-s", "-m", "6", "--data-urlencode", "q@-",
            "https://translate.googleapis.com/translate_a/single?client=gtx&sl=auto&dt=t&tl=" + to];
        net.running = true;
    }

    function finish() {
        if (root.phase === "ask") {
            root.over();
            return;
        }
        if (root.phase !== "on")
            return;
        const f = root.form;
        if (!f || f.text === "") {
            IslandBus.failed("", I18n.t("melt.notyet"));
            root.cancel();
            return;
        }
        root.phase = "bye";
        if (root.at !== 0)
            Quickshell.execDetached(["wl-copy", "--", f.text]);
        shoot.restart();
        win.leave(true);
    }

    function cancel() {
        if (root.phase === "ask") {
            root.over();
            return;
        }
        if (root.phase !== "on")
            return;
        root.phase = "bye";
        win.leave(false);
    }

    function over() {
        root.phase = "";
        root.forms = [];
        Hyprland.dispatch('hl.dsp.submap("reset")');
    }

    Timer {
        id: linger
        interval: 350
        onTriggered: if (root.phase === "on" && root.form.id === "tr" && root.form.text === "") root.ask()
    }

    Timer {
        id: shoot
        interval: 110
        onTriggered: if (root.sample === "") Wins.run('local w = hl.get_active_window() if w then local c = (w.class or ""):lower() local t = c:find("kitty") or c:find("rosa%-term") or c:find("alacritty") or c:find("foot") or c:find("wezterm") or c:find("ghostty") or c:find("konsole") hl.dispatch(hl.dsp.send_shortcut({ mods = t and "CTRL SHIFT" or "CTRL", key = "code:55", window = "address:" .. w.address })) end')
    }

    Process {
        id: paste
        command: ["sh", "-c", "wl-paste -n -t 'text/plain;charset=utf-8' 2>/dev/null || wl-paste -n -t text/plain 2>/dev/null || wl-paste -n -t UTF8_STRING 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: root.take(this.text) }
    }

    Process {
        id: net
        property string text: ""
        property int session: 0
        stdinEnabled: true
        onStarted: { write(net.text); stdinEnabled = false; }
        stdout: StdioCollector {
            onStreamFinished: {
                if (net.session !== root.session)
                    return;
                let out = "";
                try { out = JSON.parse(this.text)[0].map(p => p[0] || "").join(""); } catch (e) {}
                if (!root.alive)
                    return;
                const i = root.forms.findIndex(f => f.id === "tr");
                if (out === "" || i === -1) {
                    root.netBad = true;
                    return;
                }
                const list = root.forms.slice();
                list[i] = { id: "tr", text: out };
                root.forms = list;
                if (root.at === i && root.phase === "on") {
                    Sfx.tick();
                    win.pour(out);
                }
            }
        }
        onExited: {
            net.stdinEnabled = true;
            root.netBusy = false;
            if (net.session !== root.session)
                linger.restart();
        }
    }

    GlobalShortcut { appid: "quickshell"; name: "meltOn"; onPressed: root.begin() }
    GlobalShortcut { appid: "quickshell"; name: "meltOff"; onPressed: root.finish() }
    GlobalShortcut { appid: "quickshell"; name: "meltCancel"; onPressed: root.cancel() }

    IpcHandler {
        target: "melt"
        function begin(): void { root.begin(); }
        function shift(dir: int): void { root.shift(dir); }
        function cancel(): void { root.cancel(); }
        function state(): string { return root.phase + " " + root.at + " " + root.forms.map(f => f.id).join(","); }
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-melt"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        property var held: null
        screen: root.screenOverride || win.held || Focus.screen
        visible: root.alive
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region { item: root.phase === "on" ? pad : null }

        property int dir: 1
        property real k: 1
        property real t: 0
        property real veil: 0
        property real fall: 0
        property real wait: 0

        function reset() {
            melt.stop();
            leaving.stop();
            a.text = "";
            b.text = "";
            win.k = 1;
            win.fall = 0;
            win.dir = 1;
        }

        function cap(text) {
            const s = text.replace(/\t/g, "    ").replace(/\r/g, "");
            return s.length > 1400 ? s.slice(0, 1400) + "…" : s;
        }

        function pour(text) {
            if (win.k > 0.5) {
                a.text = b.text;
                a.font.pixelSize = b.font.pixelSize;
                win.k = 0;
            }
            b.text = win.cap(text);
            b.font.pixelSize = win.sizeFor(b.text);
            melt.from = win.k;
            melt.duration = 880 * (1 - win.k * 0.6);
            melt.restart();
        }

        function sizeFor(s) {
            const rows = s.split("\n");
            const wide = Math.max(...rows.map(r => r.length));
            const soft = rows.reduce((n, r) => n + Math.max(1, Math.ceil(r.length / 46)), 0);
            const byRows = 380 / (soft * 1.3);
            const byWide = soft === rows.length ? 900 / Math.max(1, wide * 0.56) : 34;
            return Math.round(Math.max(15, Math.min(64, byRows, Math.max(26, byWide))));
        }

        function leave(paste) {
            melt.stop();
            a.text = b.text;
            a.font.pixelSize = b.font.pixelSize;
            b.text = "";
            win.k = 0;
            leaving.paste = paste;
            leaving.restart();
        }

        NumberAnimation { id: melt; target: win; property: "k"; to: 1; easing.type: Easing.InOutSine }
        ParallelAnimation {
            id: leaving
            property bool paste: true
            NumberAnimation { target: win; property: "k"; from: 0; to: 1; duration: 420; easing.type: Easing.InOutSine }
            NumberAnimation { target: win; property: "fall"; from: 0; to: leaving.paste ? 1 : 0; duration: 420; easing.type: Easing.InCubic }
            onFinished: root.over()
        }

        FrameAnimation {
            running: root.alive
            onTriggered: {
                const dt = Math.min(0.05, frameTime);
                win.t += dt;
                win.veil += ((root.phase === "on" ? 1 : 0) - win.veil) * (1 - Math.exp(-dt * (root.phase === "on" ? 9 : 12)));
                win.wait += ((root.netBusy ? 1 : 0) - win.wait) * (1 - Math.exp(-dt * 6));
            }
        }

        Rectangle { anchors.fill: parent; color: "#000000"; opacity: 0.62 * win.veil }

        component Ink: Item {
            property alias text: words.text
            property alias font: words.font
            readonly property real tall: words.height
            width: stage.width
            height: stage.height
            visible: false
            Text {
                id: words
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width - 120)
                height: Math.min(implicitHeight, parent.height - 60)
                horizontalAlignment: words.text.indexOf("\n") !== -1 ? Text.AlignLeft : Text.AlignHCenter
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                elide: Text.ElideRight
                textFormat: Text.PlainText
                color: "#ffffff"
                font.family: Fonts.display
                font.weight: Font.Medium
                font.pixelSize: 40
            }
        }
        Item {
            id: stage
            width: Math.min(win.width - 80, 1100)
            height: 520
            anchors.horizontalCenter: parent.horizontalCenter
            y: (win.height - height) / 2 + 46 * win.fall

            Ink { id: a }
            Ink { id: b }
            ShaderEffectSource { id: ta; sourceItem: a; visible: false; live: true; smooth: true }
            ShaderEffectSource { id: tb; sourceItem: b; visible: false; live: true; smooth: true }

            ShaderEffect {
                anchors.fill: parent
                property var srcA: ta
                property var srcB: tb
                property vector2d size: Qt.vector2d(width, height)
                property real k: win.k
                property real dir: win.dir
                property real t: win.t
                property real breath: 0.35 + 1.5 * win.wait
                property color color: "#ffffff"
                property color tint: Colors.accent
                fragmentShader: "root:/design/shaders/melttext.frag.qsb"
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: stage.y + stage.height / 2 + Math.max(a.tall, b.tall) / 2 + 34
            text: root.form ? I18n.t(root.netBad && root.form.id === "tr" ? "melt.offline" : "melt." + root.form.id) : ""
            color: Qt.rgba(1, 1, 1, 0.62)
            opacity: win.veil
            font.family: Fonts.display
            font.pixelSize: Fonts.medium
        }

        MouseArea {
            id: pad
            anchors.fill: parent
            enabled: root.phase === "on"
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property real acc: 0
            onWheel: e => {
                pad.acc += e.angleDelta.y;
                if (Math.abs(pad.acc) < 100)
                    return;
                root.shift(pad.acc > 0 ? -1 : 1);
                pad.acc = 0;
            }
            onClicked: e => { if (e.button === Qt.RightButton) root.cancel(); }
        }
    }
}
