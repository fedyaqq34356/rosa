import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtMultimedia
import "root:/design"
import "root:/services"

Scope {
    id: root

    property var screenOverride: null
    property bool silent: false
    property bool showing: false
    property bool leaving: false
    property bool fromFile: false
    property string version: ""
    property var pages: []
    property var got: []
    property string face: ""
    property int at: 0
    property bool ready: false
    property var kept: null

    property var seen: []
    property bool seenLoaded: false

    readonly property var page: root.pages[root.at] || null
    readonly property int last: root.pages.length - 1
    readonly property bool done: root.pages.length > 0 && root.got.length === root.pages.length && root.got.every(v => v >= 1)
    readonly property bool full: {
        const mon = Focus.screen ? Hyprland.monitorFor(Focus.screen) : null;
        const ws = mon ? mon.activeWorkspace : null;
        return ws ? ws.hasFullscreen : false;
    }
    readonly property bool quiet: !IslandBus.locked && !Stage.gaming && !root.full

    function pick(o) { return o ? (o[Prefs.language] || o.en || o.ru || "").replace(/(^|\s)([^\s]{1,2}) /g, "$1$2\u00a0") : ""; }
    function clipOf(p) {
        const c = p && p.clip ? p.clip : "";
        const n = typeof c === "string" ? c : (c[Prefs.language] || c.en || "");
        return n === "" ? "" : "file://" + Quickshell.shellPath("assets/chapters/" + root.version + "/" + n + ".mp4");
    }
    function needMs(p) {
        const words = (root.pick(p.h) + " " + root.pick(p.b)).split(/\s+/).filter(w => w !== "").length;
        return Math.max(p.clip ? 30000 : 2000, words * 300);
    }

    function open(version, fromFile) {
        if (root.showing || IslandBus.locked || !/^[0-9.]+$/.test(version))
            return;
        root.version = version;
        root.fromFile = fromFile;
        book.path = "";
        book.path = Quickshell.shellPath("assets/chapters/" + version + ".json");
    }
    function begin(raw) {
        let d = null;
        try { d = JSON.parse(raw); } catch (e) {}
        if (!d || !Array.isArray(d.pages) || !d.pages.length) {
            root.missing();
            return;
        }
        root.face = d.face || "";
        root.pages = d.pages;
        const was = root.fromFile && root.kept && root.kept.version === root.version && root.kept.got.length === d.pages.length ? root.kept : null;
        root.kept = null;
        root.got = was ? was.got : d.pages.map(() => root.fromFile ? 0 : 1);
        root.at = was ? was.at : 0;
        root.leaving = false;
        root.ready = false;
        win.held = root.screenOverride || Focus.screen;
        root.showing = true;
        IslandBus.watch += 1;
        settle.restart();
    }
    function missing() {
        if (root.fromFile)
            WhatsNew.chapter = "";
    }
    Timer { id: settle; interval: 60; onTriggered: { root.ready = true; if (!root.silent) Sfx.swoosh(); } }

    function go(i) {
        const n = Math.max(0, Math.min(root.last, i));
        if (n === root.at || root.leaving)
            return;
        root.at = n;
        if (!root.silent)
            Sfx.tap();
    }
    function close() {
        if (!root.showing || root.leaving)
            return;
        if (!root.done) {
            const first = root.got.findIndex(v => v < 1);
            if (first === root.at)
                nudge.restart();
            else
                root.go(first);
            return;
        }
        root.leave();
    }
    function leave() {
        if (!root.showing || root.leaving)
            return;
        root.leaving = true;
        if (!root.silent)
            Sfx.swoosh();
        away.restart();
    }
    function finish() {
        if (!root.showing)
            return;
        root.showing = false;
        root.ready = false;
        root.leaving = false;
        IslandBus.watch = Math.max(0, IslandBus.watch - 1);
        if (root.fromFile)
            WhatsNew.seen();
        if (!root.silent && root.fromFile && root.seen.indexOf(root.version) === -1) {
            root.seen = root.seen.concat([root.version]);
            memory.setText(JSON.stringify(root.seen));
        }
        win.out = 0;
    }

    FileView {
        id: book
        printErrors: false
        onLoaded: root.begin(book.text())
        onLoadFailed: root.missing()
    }
    FileView {
        id: memory
        path: WhatsNew.readPath
        printErrors: false
        onLoaded: {
            try { const l = JSON.parse(memory.text()); if (Array.isArray(l)) root.seen = l; } catch (e) {}
            root.seenLoaded = true;
        }
        onLoadFailed: root.seenLoaded = true
    }

    Connections {
        target: WhatsNew
        function onChapterPlay(version) { root.open(version, false); }
    }

    Timer {
        interval: 1200
        repeat: true
        running: WhatsNew.pending && WhatsNew.chapter !== "" && !root.showing && root.seenLoaded
        onTriggered: {
            if (root.seen.indexOf(WhatsNew.chapter) !== -1)
                WhatsNew.seen();
            else if (root.quiet && Night.ahead)
                Night.open();
            else if (root.quiet && !film.running)
                film.running = true;
        }
    }
    Process {
        id: film
        command: ["pgrep", "-x", "rosa-film"]
        onExited: code => {
            if (code !== 0 && root.quiet && !Night.ahead && WhatsNew.pending && WhatsNew.chapter !== "")
                root.open(WhatsNew.chapter, true);
        }
    }

    Connections {
        target: IslandBus
        function onLockedChanged() {
            if (!IslandBus.locked || !root.showing)
                return;
            root.kept = root.fromFile ? { version: root.version, got: root.got, at: root.at } : null;
            away.stop();
            root.showing = false;
            root.ready = false;
            root.leaving = false;
            win.out = 0;
            IslandBus.watch = Math.max(0, IslandBus.watch - 1);
        }
    }

    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (root.showing && !Quickshell.screens.some(s => s === win.held))
                win.held = Focus.screen;
        }
    }

    NumberAnimation {
        id: away
        target: win
        property: "out"
        from: 0
        to: 1
        duration: 1500
        onFinished: root.finish()
    }

    PanelWindow {
        id: win

        property var held: null
        property real out: 0
        property real t: 0
        property real wheel: 0
        property real wheelAt: 0

        screen: win.held || Focus.screen
        visible: root.showing
        color: "transparent"
        exclusiveZone: -1
        anchors { top: true; bottom: true; left: true; right: true }
        WlrLayershell.namespace: "qs-chapter"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.showing && !root.screenOverride ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        readonly property real k: Math.min(win.width / 1920, win.height / 1080)
        readonly property bool cover: root.at === 0
        readonly property bool finale: root.at === root.last
        readonly property bool mid: win.cover || win.finale
        readonly property bool filmed: !!(root.page && root.page.clip)
        readonly property string titleFace: root.face === "cormorant" && cormorant.status === FontLoader.Ready ? cormorant.name : Fonts.display
        readonly property bool serif: root.face === "cormorant"

        readonly property bool isleHere: IslandBus.isleW > 4 && win.screen && IslandBus.isleScreen === win.screen.name
        readonly property real isleX: win.isleHere ? IslandBus.isleX + IslandBus.isleW / 2 : win.width / 2
        readonly property real isleY: win.isleHere ? IslandBus.isleY + IslandBus.isleH / 2 : 22

        function ease(v, a, b) {
            const x = Math.max(0, Math.min(1, (v - a) / (b - a)));
            return x * x * x * (x * (x * 6 - 15) + 10);
        }
        readonly property real fly: win.ease(win.out, 0.12, 0.92)
        readonly property real veil: root.ready ? 1 - win.ease(win.out, 0.35, 1) : 0

        property real shadeIn: root.ready ? 1 : 0
        Behavior on shadeIn { NumberAnimation { duration: 1100; easing.type: Easing.InOutSine } }
        property real bodyIn: root.ready ? 1 : 0
        Behavior on bodyIn { NumberAnimation { duration: 2200; easing.type: Easing.OutCubic } }

        property real gx: win.width * (win.mid ? 0.5 : win.filmed ? 0.865 : 0.715)
        property real gy: win.height * (win.cover ? 0.30 : win.finale ? (win.serif ? 0.375 : 0.35) : win.filmed ? 0.715 : 0.5)
        property real gr: win.k * (win.cover ? 165 : win.finale ? (win.serif ? 185 : 222) : win.filmed ? 205 : 285)
        Behavior on gx { enabled: win.shadeIn > 0; NumberAnimation { duration: 1500; easing.type: Easing.InOutCubic } }
        Behavior on gy { enabled: win.shadeIn > 0; NumberAnimation { duration: 1500; easing.type: Easing.InOutCubic } }
        Behavior on gr { enabled: win.shadeIn > 0; NumberAnimation { duration: 1500; easing.type: Easing.InOutCubic } }

        property real lift: 0
        SequentialAnimation {
            id: nudge
            NumberAnimation { target: win; property: "lift"; to: 1; duration: 420; easing.type: Easing.InOutSine }
            NumberAnimation { target: win; property: "lift"; to: 0; duration: 900; easing.type: Easing.InOutSine }
        }

        property real level: root.got[root.at] || 0
        Behavior on level { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
        property real spread: win.finale && root.showing ? 1 : 0
        Behavior on spread { NumberAnimation { duration: 3200; easing.type: Easing.InOutCubic } }

        FrameAnimation {
            running: root.showing
            onTriggered: win.t += Math.min(frameTime, 0.05)
        }
        Timer {
            id: reading
            interval: 100
            repeat: true
            running: root.showing && root.ready && !root.leaving && words.settled && (root.got[root.at] || 0) < 1
            onTriggered: {
                const g = root.got.slice();
                g[root.at] = Math.min(1, g[root.at] + 100 / root.needMs(root.page));
                if (g[root.at] > 0.995)
                    g[root.at] = 1;
                root.got = g;
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "#050407"
            opacity: win.shadeIn * win.veil
        }

        Item {
            id: reel
            readonly property string src: root.showing ? root.clipOf(words.shown) : ""
            property real a: 0
            readonly property real k: reel.a * words.a * (1 - win.ease(win.out, 0, 0.3))
            width: Math.round(900 * win.k)
            height: Math.round(width * 9 / 16)
            x: Math.round(win.width * 0.665 - width / 2)
            y: Math.round(win.height * 0.435 - height / 2 + 26 * win.k * (1 - words.a))
            opacity: reel.k
            visible: reel.src !== ""
            onSrcChanged: { reel.a = 0; }
            Behavior on a { enabled: reel.a === 0; NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }

            ClippingRectangle {
                id: frame
                anchors.fill: parent
                radius: 30 * win.k
                color: "#0a090d"
                Loader {
                    anchors.fill: parent
                    active: reel.src !== ""
                    sourceComponent: Item {
                        VideoOutput { id: screen; anchors.fill: parent; fillMode: VideoOutput.PreserveAspectCrop }
                        MediaPlayer {
                            id: player
                            source: reel.src
                            videoOutput: screen
                            loops: MediaPlayer.Infinite
                            onSourceChanged: player.play()
                            onPositionChanged: if (player.position > 0 && reel.a === 0) reel.a = 1
                            Component.onCompleted: player.play()
                        }
                    }
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: frame.radius
                color: "transparent"
                border.width: 1
                border.color: Qt.rgba(1, 1, 1, 0.10)
            }
        }

        ChapterGlass {
            anchors.fill: parent
            clipItem: reel.visible ? frame : null
            clipAt: Qt.rect(reel.x, reel.y, reel.width, reel.height)
            clipK: reel.k
            form: root.page ? root.page.form : 0
            tone: root.page ? root.page.tone : "#f894b8"
            tone2: root.page ? root.page.tone2 : "#8f6cff"
            cx: win.gx + (win.isleX - win.gx) * win.fly
            cy: win.gy + (win.isleY - win.gy) * win.fly - 60 * win.k * (1 - win.bodyIn)
            rad: Math.max(2, win.gr * (1 - 0.95 * win.fly) * (0.86 + 0.14 * win.bodyIn) * (1 + 0.05 * win.lift))
            fill: win.level
            wing: win.spread
            lum: win.bodyIn * (1 - win.ease(win.out, 0.86, 1)) * (1 + 0.25 * win.lift)
            shade: 0
            t: win.t
            mx: pointer.fx
            my: pointer.fy
        }

        Item {
            id: words

            property var shown: null
            property int num: 0
            property bool settled: false
            readonly property bool first: words.num === 0
            readonly property bool final: words.num === root.last
            property real a: 0
            anchors.fill: parent
            opacity: words.a * (1 - win.ease(win.out, 0, 0.3))

            function turn() {
                words.settled = false;
                swap.restart();
            }
            Connections {
                target: root
                function onAtChanged() { words.turn(); }
                function onReadyChanged() {
                    if (!root.ready) {
                        swap.stop();
                        words.a = 0;
                        words.settled = false;
                        return;
                    }
                    words.shown = root.page;
                    words.num = root.at;
                    enter.restart();
                }
            }
            SequentialAnimation {
                id: enter
                PauseAnimation { duration: 900 }
                NumberAnimation { target: words; property: "a"; to: 1; duration: 1100; easing.type: Easing.OutCubic }
                ScriptAction { script: words.settled = true }
            }
            SequentialAnimation {
                id: swap
                ScriptAction { script: enter.stop() }
                NumberAnimation { target: words; property: "a"; to: 0; duration: 320; easing.type: Easing.InOutSine }
                ScriptAction { script: { words.shown = root.page; words.num = root.at; } }
                PauseAnimation { duration: 260 }
                NumberAnimation { target: words; property: "a"; to: 1; duration: 720; easing.type: Easing.OutCubic }
                ScriptAction { script: words.settled = true }
            }

            Column {
                visible: words.first
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.50 + 24 * win.k * (1 - words.a)
                spacing: 26 * win.k

                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: name.width
                    height: name.height

                    Text {
                        id: name
                        text: root.pages.length ? root.pick(root.pages[0].h) : ""
                        color: win.serif ? "#f3f1ee" : "#f894b8"
                        font.family: win.serif ? win.titleFace : leckerli.status === FontLoader.Ready ? leckerli.name : Fonts.display
                        font.pixelSize: Math.round((win.serif ? 176 : 132) * win.k)
                    }
                    Text {
                        visible: !win.serif
                        anchors.left: name.right
                        anchors.leftMargin: 14 * win.k
                        anchors.baseline: name.baseline
                        anchors.baselineOffset: -52 * win.k
                        text: root.version
                        color: "#ffd9e6"
                        font.family: damion.status === FontLoader.Ready ? damion.name : Fonts.display
                        font.pixelSize: Math.round(78 * win.k)
                    }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 760 * win.k
                    horizontalAlignment: Text.AlignHCenter
                    text: words.first && words.shown ? root.pick(words.shown.b) : ""
                    wrapMode: Text.Wrap
                    color: Qt.rgba(1, 1, 1, 0.70)
                    font.family: Fonts.display
                    font.pixelSize: Math.max(14, Math.round(25 * win.k))
                    lineHeight: 1.4
                }
            }

            Column {
                visible: !words.first && !words.final
                readonly property bool filmed: !!(words.shown && words.shown.clip)
                id: chapter
                x: parent.width * (chapter.filmed ? 0.065 : 0.105)
                width: parent.width * (chapter.filmed ? 0.325 : 0.40)
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: 26 * win.k * (1 - words.a)
                spacing: 34 * win.k

                Text {
                    width: parent.width
                    text: words.shown ? root.pick(words.shown.h) : ""
                    wrapMode: Text.WordWrap
                    color: "#f6f1f4"
                    font.family: win.titleFace
                    font.pixelSize: Math.round((chapter.filmed ? 76 : 82) * win.k)
                    font.weight: win.serif ? Font.Medium : Font.Bold
                    font.letterSpacing: (win.serif ? -0.8 : -2.2) * win.k
                    lineHeight: win.serif ? 0.9 : 0.98
                }
                Text {
                    width: Math.min(parent.width, 690 * win.k)
                    text: words.shown ? root.pick(words.shown.b) : ""
                    wrapMode: Text.WordWrap
                    color: Qt.rgba(1, 1, 1, 0.74)
                    font.family: Fonts.display
                    font.pixelSize: Math.max(chapter.filmed ? 13 : 15, Math.round((chapter.filmed ? 23 : 27) * win.k))
                    lineHeight: 1.42
                }
                Text {
                    visible: text !== ""
                    text: words.shown && words.shown.keys ? words.shown.keys.join(" + ") : ""
                    color: words.shown ? words.shown.tone : "white"
                    font.family: Fonts.mono
                    font.pixelSize: Math.max(13, Math.round(24 * win.k))
                    topPadding: 6 * win.k
                }
            }

            Column {
                visible: words.final
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height * 0.60 + 24 * win.k * (1 - words.a)
                spacing: 24 * win.k

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: words.shown ? root.pick(words.shown.h) : ""
                    color: "#f6f1f4"
                    font.family: win.titleFace
                    font.pixelSize: Math.round((win.serif ? 104 : 82) * win.k)
                    font.weight: win.serif ? Font.Medium : Font.Bold
                    font.letterSpacing: (win.serif ? -0.8 : -2.2) * win.k
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: words.shown ? root.pick(words.shown.b) : ""
                    color: Qt.rgba(1, 1, 1, 0.70)
                    font.family: Fonts.display
                    font.pixelSize: Math.max(14, Math.round(25 * win.k))
                }
            }
        }

        FontLoader { id: leckerli; source: "root:/assets/fonts/LeckerliOne-Regular.ttf" }
        FontLoader { id: cormorant; source: "root:/assets/fonts/CormorantGaramond.ttf" }
        FontLoader { id: damion; source: "root:/assets/fonts/Damion-Regular.ttf" }

        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            property real fx: 0
            property real fy: 0
            Behavior on fx { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
            Behavior on fy { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
            onPositionChanged: ev => {
                pointer.fx = (ev.x / win.width - 0.5) * 2;
                pointer.fy = (ev.y / win.height - 0.5) * 2;
            }
            onClicked: root.at < root.last ? root.go(root.at + 1) : root.close()
            onWheel: ev => {
                const now = Date.now();
                const d = ev.angleDelta.y !== 0 ? ev.angleDelta.y : ev.pixelDelta.y * 3;
                if (now - win.wheelAt < 650 || d === 0)
                    return;
                win.wheel = win.wheel * d < 0 ? d : win.wheel + d;
                if (Math.abs(win.wheel) < 90)
                    return;
                root.go(root.at + (win.wheel < 0 ? 1 : -1));
                win.wheel = 0;
                win.wheelAt = now;
            }
        }

        Rectangle {
            id: button
            readonly property bool on: root.done && win.finale && !root.leaving
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height * 0.82
            width: label.implicitWidth + 84 * win.k
            height: Math.max(40, 66 * win.k)
            radius: height / 2
            readonly property color tint: win.serif && root.page ? root.page.tone : "#f894b8"
            color: press.containsMouse ? (win.serif ? Qt.lighter(button.tint, 1.12) : "#ffb3cd") : button.tint
            Behavior on color { ColorAnimation { duration: 220 } }
            opacity: button.on ? 1 : 0
            visible: opacity > 0.01
            Behavior on opacity { NumberAnimation { duration: root.leaving ? 260 : 900; easing.type: Easing.InOutSine } }
            Text {
                id: label
                anchors.centerIn: parent
                text: I18n.t("chapter.close")
                color: win.serif ? "#08121a" : "#1d0a12"
                font.family: Fonts.display
                font.pixelSize: Math.max(15, Math.round(25 * win.k))
                font.weight: Font.DemiBold
            }
            MouseArea {
                id: press
                anchors.fill: parent
                hoverEnabled: true
                enabled: button.on
                cursorShape: Qt.PointingHandCursor
                onClicked: root.close()
            }
        }

        FocusScope {
            anchors.fill: parent
            focus: true
            Keys.onPressed: ev => {
                ev.accepted = true;
                if (ev.key === Qt.Key_Escape) {
                    if (!ev.isAutoRepeat)
                        panic.restart();
                    return;
                }
                if (ev.isAutoRepeat)
                    return;
                if ([Qt.Key_Right, Qt.Key_Down, Qt.Key_Space, Qt.Key_PageDown].includes(ev.key))
                    root.go(root.at + 1);
                else if ([Qt.Key_Left, Qt.Key_Up, Qt.Key_PageUp, Qt.Key_Backspace].includes(ev.key))
                    root.go(root.at - 1);
                else if (ev.key === Qt.Key_Return || ev.key === Qt.Key_Enter)
                    root.at < root.last ? root.go(root.at + 1) : root.close();
            }
            Keys.onReleased: ev => {
                if (ev.key !== Qt.Key_Escape || ev.isAutoRepeat)
                    return;
                ev.accepted = true;
                if (panic.running) {
                    panic.stop();
                    root.close();
                }
            }
        }
        Timer { id: panic; interval: 3000; onTriggered: root.leave() }
    }
}
