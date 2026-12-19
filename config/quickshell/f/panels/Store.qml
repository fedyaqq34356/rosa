import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes as Vec
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property bool shown: false
    property var screenOverride: null
    property var pinScreen: null
    readonly property var winScreen: root.screenOverride || root.pinScreen || Focus.screen

    property var catalog: []
    property var results: []
    property string query: ""
    property bool searching: false
    property bool qOn: false
    property string resultsQ: ""
    property int cat: 0

    property int cursor: 0
    property real pos: 0
    property real trail: 0
    property bool snapping: false
    property real fade: 1

    property var job: null
    property string note: ""
    property var marked: ({})
    readonly property var markedList: Object.keys(root.marked).map(k => root.marked[k])
    readonly property int markedN: root.markedList.length

    readonly property bool waiting: root.count === 0 && (lister.running || root.searching)
    property bool loadShown: false
    Timer { id: loadDelay; interval: 220; onTriggered: if (root.waiting) { root.loadShown = true; loadHold.restart(); } }
    Timer { id: loadHold; interval: 1300; onTriggered: if (!root.waiting) loadOff.restart() }
    Timer { id: loadOff; interval: 420; onTriggered: if (!root.waiting) root.loadShown = false }
    onWaitingChanged: {
        if (root.waiting) {
            loadDelay.restart();
            loadOff.stop();
        } else {
            loadDelay.stop();
            if (!loadHold.running)
                loadOff.restart();
        }
    }

    signal celebrate(string pkg)
    signal reshuffled()

    readonly property QtObject pal: QtObject {
        readonly property color accent: "#8f7cff"
        readonly property color alt: "#47e5c8"
        readonly property color bad: "#ff5f87"
        readonly property color fg: "#f4f2ff"
        readonly property color dim: "#a7a3c4"
        readonly property color glass: "#1c1a2c"
    }

    readonly property var cats: ["all", "web", "chat", "media", "create", "office", "code", "games", "system"]
    readonly property string script: Quickshell.env("HOME") + "/.config/hypr/scripts/system/store.py"
    readonly property bool ru: Prefs.language === "ru"

    readonly property var view: {
        if (root.qOn)
            return root.results;
        const c = root.cats[root.cat];
        return c === "all" ? root.catalog : root.catalog.filter(a => a.cat === c);
    }
    readonly property int count: root.view.length
    readonly property bool wrap: root.count > 4
    readonly property int index: root.count ? ((root.cursor % root.count) + root.count) % root.count : -1
    readonly property var hero: root.index >= 0 ? root.view[root.index] : null
    readonly property real settle: 1 - Math.min(1, Math.abs(root.pos - root.cursor) * 1.6)
    readonly property bool busy: root.job !== null && !root.job.end
    readonly property bool stale: root.searching && root.qOn && root.query.trim() !== "" && root.resultsQ !== root.query.trim() && root.count > 0
    property bool authDemo: false
    readonly property bool authing: (PolkitBus.active && PolkitBus.claimed) || root.authDemo
    signal authFailed()
    Binding { target: PolkitBus; property: "claimed"; value: root.shown && root.busy && root.screenOverride === null }
    Connections {
        target: PolkitBus
        function onFailed() { if (PolkitBus.claimed) root.authFailed(); }
    }

    readonly property bool heroBusy: root.busy && root.hero !== null && root.job.pkg === root.hero.pkg

    Behavior on pos {
        enabled: !root.snapping
        NumberAnimation { duration: 680; easing.type: Easing.OutCubic }
    }
    Behavior on trail {
        enabled: !root.snapping
        NumberAnimation { duration: 1250; easing.type: Easing.OutCubic }
    }

    function toggle() { root.shown = !root.shown; }
    function close() { root.shown = false; }

    function t(k) { return I18n.t("store." + k); }

    function desc(a) {
        if (!a)
            return "";
        return (root.ru ? a.ru : a.en) || a.en || "";
    }

    function colorOf(a) {
        if (!a)
            return root.pal.accent;
        if (a.color)
            return Qt.color(a.color);
        let h = 0;
        const s = a.pkg || a.name || "";
        for (let i = 0; i < s.length; i++)
            h = (h * 31 + s.charCodeAt(i)) % 3600;
        return Qt.hsla(h / 3600, 0.58, 0.62, 1);
    }

    function toggleMark(a) {
        if (!a || root.busy)
            return;
        const m = Object.assign({}, root.marked);
        if (m[a.pkg] !== undefined) {
            delete m[a.pkg];
            Sfx.toggleOff();
        } else {
            if (a.installed) {
                root.say(root.t("installed"));
                return;
            }
            m[a.pkg] = a;
            Sfx.tick();
        }
        root.marked = m;
    }

    function installMarked() {
        const list = root.markedList.filter(a => !a.installed);
        if (!list.length) {
            root.marked = {};
            return;
        }
        root.job = { pkg: "", pkgs: list.map(a => a.pkg), name: list.length + " " + root.t("apps"), action: "install",
                     p: 0, ph: "auth", line: "", end: false, ok: false, err: "" };
        Sfx.fill();
        runner.command = [root.script, "install-many"].concat(list.map(a => a.pkg + ":" + (a.src === "flathub" ? "flathub" : "native")));
        runner.running = true;
    }

    function inJob(pkg) {
        const j = root.job;
        return j !== null && (j.pkg === pkg || (j.pkgs !== undefined && j.pkgs.indexOf(pkg) >= 0));
    }

    function icon(a) {
        if (!a)
            return "";
        if (a.icon && a.icon.startsWith("http"))
            return a.icon;
        for (const n of [a.icon, a.pkg, a.desktop]) {
            if (!n)
                continue;
            const p = Quickshell.iconPath(n, true);
            if (p !== "")
                return p;
        }
        return Quickshell.iconPath("package-x-generic");
    }

    function relOf(i) {
        const n = root.count;
        if (!root.wrap)
            return i - root.pos;
        let r = ((i - root.pos) % n + n) % n;
        if (r > n / 2)
            r -= n;
        return r;
    }

    function slotX(r) {
        const a = Math.abs(r);
        const s = r < 0 ? -1 : 1;
        return s * (a <= 1 ? a * 156 : 156 + (a - 1) * 96);
    }

    function step(d) {
        if (root.count < 2 || swap.running)
            return;
        if (root.wrap) {
            root.cursor += d;
        } else {
            const c = Math.max(0, Math.min(root.count - 1, root.cursor + d));
            if (c === root.cursor)
                return;
            root.cursor = c;
        }
        charge.reset();
        root.pos = root.cursor;
        root.trail = root.cursor;
        Sfx.tick();
    }

    function stepCat(d) {
        if (root.query !== "")
            return;
        root.reset(() => { root.cat = (root.cat + d + root.cats.length) % root.cats.length; });
        Sfx.tick();
    }

    property var pending: null
    function reset(change) {
        root.pending = change || null;
        swap.restart();
    }

    SequentialAnimation {
        id: swap
        NumberAnimation { target: root; property: "fade"; to: 0; duration: 160; easing.type: Easing.InCubic }
        ScriptAction {
            script: {
                if (root.pending)
                    root.pending();
                root.pending = null;
                charge.reset();
                root.snapping = true;
                root.cursor = 0;
                root.pos = 0;
                root.trail = 0;
                root.snapping = false;
                root.reshuffled();
            }
        }
        NumberAnimation { target: root; property: "fade"; to: 1; duration: 200; easing.type: Easing.OutCubic }
    }

    function patch(pkg, fields) {
        const fix = list => list.map(a => a.pkg === pkg ? Object.assign({}, a, fields) : a);
        root.catalog = fix(root.catalog);
        root.results = fix(root.results);
    }

    function act() {
        const a = root.hero;
        if (!a || swap.running)
            return;
        if (root.markedN > 0 && !root.busy) {
            root.installMarked();
            return;
        }
        if (root.busy) {
            if (!root.heroBusy)
                root.say(root.t("wait"));
            return;
        }
        if (a.installed) {
            if (a.desktop !== "") {
                Quickshell.execDetached(a.src === "flathub" ? ["flatpak", "run", a.desktop] : ["gtk-launch", a.desktop]);
                Sfx.isleOk();
                root.close();
            } else {
                root.say(root.t("noWindow"));
            }
            return;
        }
        root.run("install", a);
    }

    function run(action, a) {
        root.job = { pkg: a.pkg, name: a.name, action: action, p: 0, ph: "auth", line: "", end: false, ok: false, err: "" };
        Sfx.fill();
        runner.command = [root.script, action, a.pkg, a.src === "flathub" ? "flathub" : ""];
        runner.running = true;
    }

    function setJob(fields) {
        root.job = Object.assign({}, root.job, fields);
    }

    function say(s) {
        root.note = s;
        noteTimer.restart();
        Sfx.toggleOff();
    }

    function feed(line) {
        let d;
        try { d = JSON.parse(line); } catch (e) { return; }
        if (d.t === "list") {
            const first = root.catalog.length === 0;
            root.catalog = d.apps;
            if (first) {
                root.snapping = true;
                root.cursor = 0;
                root.pos = 0;
                root.trail = 0;
                root.snapping = false;
                root.reshuffled();
            }
        } else if (d.t === "search") {
            if (d.q !== root.query.trim())
                return;
            if (root.resultsQ === d.q && root.results.length) {
                root.results = d.apps;
                if (!d.partial)
                    root.searching = false;
                return;
            }
            root.reset(() => {
                root.results = d.apps;
                root.resultsQ = d.q;
                if (!d.partial)
                    root.searching = false;
            });
        }
    }

    function feedJob(line) {
        let d;
        try { d = JSON.parse(line); } catch (e) { return; }
        if (!root.job)
            return;
        if (d.t === "step") {
            root.setJob({ p: Math.max(root.job.p, d.p), ph: d.ph, line: d.v || root.job.line });
        } else if (d.t === "log") {
            root.setJob({ line: d.v });
        } else if (d.t === "item") {
            root.patch(d.pkg, { installed: true, desktop: d.desktop || "", ver: d.ver || "" });
            const m = Object.assign({}, root.marked);
            delete m[d.pkg];
            root.marked = m;
            root.celebrate(d.pkg);
        } else if (d.t === "done") {
            root.setJob({ p: 1, end: true, ok: true, ph: "done" });
            if (d.pkg !== "")
                root.patch(d.pkg, { installed: d.action === "install", desktop: d.desktop || "", ver: d.ver || "" });
            Sfx.isleOk();
            if (d.pkg !== "")
                root.celebrate(d.pkg);
            if (!root.shown)
                Quickshell.execDetached(["notify-send", "-a", "Store", "-i", root.icon({ pkg: d.pkg }),
                                         root.job.name, d.action === "install" ? root.t("installed") : root.t("removed")]);
            jobClear.restart();
        } else if (d.t === "error") {
            root.setJob({ end: true, ok: false, ph: "error", err: d.v === "auth" ? root.t("authFail") : d.v === "partial" ? root.t("partial") : d.v });
            Sfx.isleFail();
            jobClear.restart();
        }
    }

    Timer { id: noteTimer; interval: 2200; onTriggered: root.note = "" }
    Timer { id: jobClear; interval: 2600; onTriggered: if (root.job && root.job.end) root.job = null }

    Timer {
        id: debounce
        interval: 320
        onTriggered: {
            const q = root.query.trim();
            if (q === "")
                return;
            searcher.running = false;
            searcher.q = q;
            searcher.command = [root.script, "search", q];
            searcher.running = true;
        }
    }

    onQueryChanged: {
        const q = root.query.trim();
        debounce.stop();
        if (q === "") {
            root.searching = false;
            if (root.qOn)
                root.reset(() => { root.results = []; root.resultsQ = ""; root.qOn = false; });
            return;
        }
        root.searching = true;
        if (!root.qOn)
            root.reset(() => { root.qOn = true; });
        debounce.restart();
    }

    Process {
        id: lister
        command: [root.script, "list"]
        stdout: SplitParser { onRead: line => root.feed(line) }
    }

    Process {
        id: searcher
        property string q: ""
        stdout: SplitParser { onRead: line => root.feed(line) }
        onExited: if (searcher.q === root.query.trim()) root.searching = false
    }

    Process {
        id: runner
        stdout: SplitParser { onRead: line => root.feedJob(line) }
        onExited: (code) => {
            if (root.job && !root.job.end) {
                root.setJob({ end: true, ok: false, ph: "error", err: "exit " + code });
                Sfx.isleFail();
                jobClear.restart();
            }
        }
    }

    QtObject {
        id: charge
        property real p: 0

        function start() {
            const a = root.hero;
            if (!a || !a.installed || root.busy || swap.running)
                return;
            fill.restart();
        }
        function stop() {
            if (fill.running) {
                fill.stop();
                drain.restart();
            }
        }
        function reset() {
            fill.stop();
            drain.stop();
            charge.p = 0;
        }
    }

    NumberAnimation {
        id: fill
        target: charge
        property: "p"
        to: 1
        duration: 900
        easing.type: Easing.Linear
        onFinished: {
            charge.p = 0;
            if (root.hero)
                root.run("remove", root.hero);
        }
    }
    NumberAnimation { id: drain; target: charge; property: "p"; to: 0; duration: 260; easing.type: Easing.OutCubic }

    onShownChanged: {
        Sfx.panel(root.shown);
        if (root.shown) {
            if (!closeDelay.running)
                root.pinScreen = root.screenOverride || Focus.screen;
            closeDelay.stop();
            root.query = "";
            lister.running = true;
        } else {
            charge.reset();
            closeDelay.restart();
        }
    }

    Timer { id: closeDelay; interval: 760 }

    Loader {
        active: root.shown || closeDelay.running

        sourceComponent: Component {
            PanelWindow {
                id: win
                WlrLayershell.namespace: "qs-store"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: root.screenOverride ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand
                screen: root.winScreen

                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }

                exclusiveZone: -1
                color: "transparent"

                readonly property var a: root.hero
                readonly property bool mine: win.a !== null && root.inJob(win.a.pkg)
                readonly property real jp: win.mine && root.job && !root.job.end ? root.job.p : 0
                property real sp: win.jp
                Behavior on sp { NumberAnimation { duration: root.job && root.job.end ? 1100 : 700; easing.type: Easing.InOutCubic } }

                property real badMix: win.mine && root.job && root.job.ph === "error" ? 1 : 0
                Behavior on badMix { NumberAnimation { duration: 500; easing.type: Easing.InOutCubic } }
                readonly property real dangerMix: Math.min(1, charge.p * 2.5)
                property color heroColor: root.colorOf(win.a)
                Behavior on heroColor { ColorAnimation { duration: 520; easing.type: Easing.InOutCubic } }
                readonly property color tone: Colors.mix(Colors.mix(win.heroColor, root.pal.bad, win.dangerMix), root.pal.bad, win.badMix)
                property real loadA: root.loadShown ? 1 : 0
                Behavior on loadA { NumberAnimation { duration: 1100; easing.type: Easing.InOutCubic } }

                property real burst: 1
                property real spin: 0
                property real intro: 0
                property real ripple: 1
                property real dip: 0
                property real glint: 0
                property real forge: win.mine && root.busy ? 1 : 0
                Behavior on forge { NumberAnimation { duration: 900; easing.type: Easing.InOutCubic } }
                property real ringP: win.mine && root.job ? root.job.p : 0
                Behavior on ringP { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
                property real rush: 0
                property bool warm: false
                Timer { interval: 600; running: win.ready; onTriggered: { win.warm = true; warmOff.restart(); } }
                Timer { id: warmOff; interval: 120; onTriggered: win.warm = false }
                FrameAnimation {
                    running: win.forge > 0.001
                    onTriggered: {
                        const ph = root.job ? root.job.ph : "";
                        win.rush += frameTime * win.forge * (ph === "install" || ph === "remove" ? 1.6 : ph === "build" ? 1.0 : ph === "download" ? 0.7 : 0.15);
                    }
                }
                NumberAnimation { id: burstAnim; target: win; property: "burst"; from: 0; to: 1; duration: 1500; easing.type: Easing.Linear }
                SequentialAnimation {
                    id: spinAnim
                    NumberAnimation { target: win; property: "spin"; from: 0; to: 1; duration: 1100; easing.type: Easing.InOutCubic }
                    ScriptAction { script: win.spin = 0 }
                }
                NumberAnimation { id: introAnim; target: win; property: "intro"; from: 0; to: 1; duration: 1050; easing.type: Easing.Linear }
                property bool ready: false
                Timer { interval: 320; running: true; onTriggered: { win.ready = true; if (!root.loadShown) introAnim.restart(); } }
                function reveal() {
                    if (root.loadShown) {
                        introAnim.stop();
                        win.intro = 0;
                    } else if (win.ready) {
                        introAnim.restart();
                    }
                }
                SequentialAnimation {
                    id: settleAnim
                    ScriptAction { script: { win.ripple = 0; rippleAnim.restart(); } }
                    ParallelAnimation {
                        NumberAnimation { target: win; property: "glint"; from: 0; to: 1; duration: 820; easing.type: Easing.InOutSine }
                        SequentialAnimation {
                            NumberAnimation { target: win; property: "dip"; from: 0; to: 1; duration: 140; easing.type: Easing.OutQuad }
                            NumberAnimation { target: win; property: "dip"; to: 0; duration: 900; easing.type: Easing.OutCubic }
                        }
                    }
                }
                NumberAnimation { id: rippleAnim; target: win; property: "ripple"; from: 0; to: 1; duration: 1500; easing.type: Easing.Linear }
                Timer { id: dropWait; interval: 240; onTriggered: if (root.shown && root.count && !root.loadShown) settleAnim.restart() }
                Connections {
                    target: root
                    function onCelebrate(pkg) {
                        if (win.a && win.a.pkg === pkg) {
                            burstAnim.restart();
                            spinAnim.restart();
                        }
                    }
                    function onCursorChanged() { dropWait.restart(); }
                    function onReshuffled() { win.reveal(); }
                    function onLoadShownChanged() {
                        if (root.loadShown) {
                            introAnim.stop();
                            win.intro = 0;
                        } else if (win.ready) {
                            introAnim.restart();
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.close()
                }

                IsleScrim {
                    anchors.fill: parent
                    opacity: root.shown ? 0.22 : 0
                    Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
                }

                Rectangle {
                    anchors.fill: parent
                    color: "black"
                    opacity: drip.shown
                }

                Forge {
                    id: forgeFx
                    anchors.fill: parent
                    visible: win.forge > 0.001 || (win.burst > 0 && win.burst < 1) || win.warm
                    opacity: drip.shown
                    readonly property point at: {
                        drip.cy;
                        drip.shownH;
                        win.height;
                        return stage.mapToItem(win.contentItem, stage.width / 2, stage.height * 0.553);
                    }
                    center: Qt.vector2d(forgeFx.at.x, forgeFx.at.y)
                    time: drip.t
                    rush: win.rush
                    prog: win.ringP
                    energy: win.forge
                    burst: win.burst
                    tileR: 74 * drip.k
                    colA: win.tone
                    colB: Qt.lighter(win.tone, 1.45)
                    colC: Colors.mix(win.tone, root.pal.alt, 0.55)
                }

                IsleDrip {
                    id: drip
                    anchors.fill: parent
                    open: root.shown
                    readonly property var scr: root.winScreen
                    cardW: drip.scr ? drip.scr.width : 1920
                    cardH: (drip.scr ? drip.scr.height : 1080) - (drip.isle ? IslandBus.isleY + drip.pillH + drip.gap + 6 : 47 + drip.gap)
                    response: 0.42
                    radius: 0
                    glow: win.tone

                    MouseArea {
                        anchors.fill: parent
                        onWheel: (wheel) => root.step(wheel.angleDelta.y < 0 || wheel.angleDelta.x < 0 ? 1 : -1)
                    }

                    property real t: 0
                    FrameAnimation {
                        running: drip.living
                        onTriggered: drip.t += frameTime
                    }
                    readonly property real beat: 0.5 + 0.5 * Math.sin(drip.t * 2 * Math.PI / 6)
                    readonly property real cy: stage.y + stage.height * 0.553
                    readonly property real k: stage.height / 300
                    readonly property real fk: Math.min(1.5, Math.max(1, drip.k * 0.75))

                    TextInput {
                        id: pass
                        width: 1
                        height: 1
                        opacity: 0
                        echoMode: TextInput.Password
                        property string err: ""
                        onTextChanged: if (pass.text !== "") pass.err = ""
                        Connections {
                            target: root
                            function onAuthingChanged() {
                                pass.text = "";
                                pass.err = "";
                                if (root.authing)
                                    pass.forceActiveFocus();
                                else
                                    search.forceActiveFocus();
                            }
                            function onAuthFailed() {
                                pass.err = root.t("authWrong");
                                pass.text = "";
                                authShake.restart();
                                Sfx.critical();
                            }
                        }
                        Keys.onPressed: (event) => {
                            const k = event.key;
                            if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                                if (pass.text !== "") {
                                    Sfx.tapAlt();
                                    if (root.authDemo)
                                        root.authFailed();
                                    else
                                        PolkitBus.submit(pass.text);
                                    if (!root.authDemo)
                                        pass.text = "";
                                }
                                event.accepted = true;
                            } else if (k === Qt.Key_Escape) {
                                PolkitBus.cancel();
                                event.accepted = true;
                            }
                        }
                    }

                    TextInput {
                        id: search
                        width: 1
                        height: 1
                        opacity: 0
                        focus: true
                        text: root.query
                        onTextChanged: root.query = search.text
                        Connections {
                            target: root
                            function onQueryChanged() {
                                if (search.text !== root.query)
                                    search.text = root.query;
                            }
                        }
                        Component.onCompleted: forceActiveFocus()

                        Keys.onPressed: (event) => {
                            const k = event.key;
                            if (k === Qt.Key_Return || k === Qt.Key_Enter) {
                                if (!event.isAutoRepeat)
                                    root.act();
                                event.accepted = true;
                            } else if (k === Qt.Key_Delete) {
                                if (!event.isAutoRepeat)
                                    charge.start();
                                event.accepted = true;
                            } else if (k === Qt.Key_Space && (search.text === "" || (event.modifiers & Qt.ControlModifier))) {
                                if (!event.isAutoRepeat)
                                    root.toggleMark(root.hero);
                                event.accepted = true;
                            } else if (k === Qt.Key_Escape) {
                                if (search.text !== "")
                                    search.text = "";
                                else if (root.markedN > 0 && !root.busy)
                                    root.marked = {};
                                else
                                    root.close();
                                event.accepted = true;
                            } else if (k === Qt.Key_Left) {
                                root.step(-1);
                                event.accepted = true;
                            } else if (k === Qt.Key_Right) {
                                root.step(1);
                                event.accepted = true;
                            } else if (k === Qt.Key_Tab || k === Qt.Key_Down) {
                                root.stepCat(1);
                                event.accepted = true;
                            } else if (k === Qt.Key_Backtab || k === Qt.Key_Up) {
                                root.stepCat(-1);
                                event.accepted = true;
                            }
                        }
                        Keys.onReleased: (event) => {
                            if (event.key === Qt.Key_Delete && !event.isAutoRepeat) {
                                charge.stop();
                                event.accepted = true;
                            }
                        }
                    }

                    Text {
                        id: head
                        anchors.top: parent.top
                        anchors.topMargin: 22
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.query !== "" ? root.query : root.t("type")
                        color: root.query !== "" ? Colors.alpha(root.pal.fg, 0.9) : Colors.alpha(root.pal.dim, 0.32 + 0.12 * drip.beat)
                        font.family: Fonts.mono
                        font.pixelSize: Math.round(Fonts.small * drip.fk)
                        font.letterSpacing: root.query !== "" ? 1 : 3
                        Behavior on color { ColorAnimation { duration: 240 } }

                        Rectangle {
                            anchors.left: parent.right
                            anchors.leftMargin: 3
                            anchors.verticalCenter: parent.verticalCenter
                            width: 1.5
                            height: parent.height
                            radius: 1
                            color: root.pal.accent
                            visible: root.query !== ""
                            opacity: 0.3 + 0.7 * (0.5 + 0.5 * Math.sin(drip.t * 5))
                        }
                    }

                    Text {
                        anchors.top: parent.top
                        anchors.topMargin: 22
                        anchors.right: parent.right
                        anchors.rightMargin: 26
                        visible: root.count > 1
                        text: (root.index + 1) + " / " + root.count
                        color: Colors.alpha(root.pal.dim, 0.3)
                        font.family: Fonts.mono
                        font.features: Fonts.nums
                        font.pixelSize: Math.round(Fonts.tiny * drip.fk)
                    }

                    Rectangle {
                        anchors.left: parent.left
                        anchors.leftMargin: 28
                        anchors.top: parent.top
                        anchors.topMargin: 27
                        width: 7
                        height: 7
                        radius: 3.5
                        color: root.pal.accent
                        visible: root.busy && !win.mine
                        opacity: 0.4 + 0.6 * drip.beat
                    }

                    Loader {
                        anchors.fill: parent
                        active: win.loadA > 0.002
                        sourceComponent: Component {
                            StoreLoad {
                                t: drip.t
                                load: win.loadA
                                mesh: stage.mesh
                                glass: root.pal.glass
                                c1: root.pal.alt
                                c2: root.pal.accent
                                c3: root.pal.bad
                            }
                        }
                    }

                    StoreStage {
                        id: stage
                        x: 0
                        y: parent.height * 0.07
                        width: parent.width
                        height: parent.height * 0.6
                        store: root
                        t: drip.t
                        sp: win.sp
                        hold: charge.p
                        spin: win.spin
                        intro: win.intro
                        dip: win.dip
                        tone: win.tone
                        tone2: Colors.mix(root.pal.alt, root.pal.bad, win.badMix)
                        glass: root.pal.glass
                        bad: root.pal.bad
                        glint: win.glint
                        load: win.loadA
                        solo: win.forge
                        clear: Math.max(win.forge, win.burst > 0 && win.burst < 1 ? Math.min(1, (1 - win.burst) * 1.6) : 0)
                        live: win.ready
                        tiltLive: false
                        property real dim: root.stale ? 0.28 : 1
                        Behavior on dim { NumberAnimation { duration: 380; easing.type: Easing.InOutCubic } }
                        opacity: root.fade * dim
                        onTapped: (i, mods) => {
                            const r = root.relOf(i);
                            if (mods & Qt.ControlModifier)
                                root.toggleMark(root.view[i]);
                            else if (Math.abs(r) < 0.5)
                                root.act();
                            else
                                root.step(Math.round(r));
                        }
                    }

                    Item {
                        id: splash
                        anchors.fill: parent
                        opacity: 1 - win.loadA
                        readonly property real hx: parent.width / 2
                        readonly property real hy: stage.y + stage.height * 0.553
                        readonly property real floorY: stage.y + stage.height * 0.833

                        Repeater {
                            model: 3
                            delegate: Vec.Shape {
                                required property int index
                                readonly property real b: Math.max(0, Math.min(1, (win.ripple - index * 0.16) / 0.7))
                                readonly property real rx: (70 + 170 * (1 - Math.pow(1 - b, 3))) * drip.k
                                anchors.fill: parent
                                visible: b > 0 && b < 1
                                preferredRendererType: Vec.Shape.CurveRenderer
                                Vec.ShapePath {
                                    fillColor: "transparent"
                                    strokeWidth: 1.6 * (1 - b) + 0.4
                                    strokeColor: Colors.alpha(Qt.lighter(win.tone, 1.3), 0.55 * (1 - b))
                                    PathAngleArc {
                                        centerX: splash.hx; centerY: splash.floorY
                                        radiusX: rx; radiusY: rx * 0.085
                                        startAngle: 0; sweepAngle: 360
                                    }
                                }
                            }
                        }

                        Rectangle {
                            width: 30
                            height: 30
                            radius: 15
                            x: splash.hx + 58 * drip.k
                            y: splash.hy + 34 * drip.k
                            color: root.pal.alt
                            border.width: 2
                            border.color: "black"
                            readonly property bool lit: win.a !== null && win.a.installed && !win.mine && root.settle > 0.9
                            scale: lit ? 1 : 0
                            Behavior on scale { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }
                            CheckMark {
                                anchors.centerIn: parent
                                width: 15
                                height: 15
                                color: "black"
                                checked: parent.lit
                            }
                        }
                    }
                    Column {
                        id: info
                        y: stage.y + stage.height * 0.947 + 10 * (1 - root.settle)
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(parent.width - 150, 900)
                        spacing: 6
                        opacity: root.settle * root.fade * stage.dim * (1 - win.loadA)

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: win.a ? win.a.name : ""
                            color: root.pal.fg
                            font.family: Fonts.display
                            font.pixelSize: Math.round((Fonts.huge - 4) * Math.min(1.7, Math.max(1, drip.k)))
                            font.weight: Font.DemiBold
                            font.letterSpacing: 2 * (1 - root.settle)
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            text: root.authing ? (pass.err !== "" ? pass.err : root.t("authAsk") + " " + (root.job ? root.job.name : ""))
                                : win.mine && root.job && !root.job.end ? root.t("ph." + root.job.ph) + (root.job.ph === "auth" ? "" : "  " + Math.round(win.ringP * 100) + "%") : root.desc(win.a)
                            color: root.authing && pass.err !== "" ? Colors.alpha(root.pal.bad, 0.9) : Colors.alpha(root.pal.dim, 0.72)
                            Behavior on color { ColorAnimation { duration: 260 } }
                            font.family: Fonts.display
                            font.pixelSize: Math.round(Fonts.medium * Math.min(1.35, Math.max(1, drip.k)))
                        }

                        Item { width: 1; height: 6 }

                        Item {
                            id: lock
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: root.authing
                            width: capsule.width
                            height: capsule.height
                            property real sx: 0
                            SequentialAnimation {
                                id: authShake
                                NumberAnimation { target: lock; property: "sx"; to: -14; duration: 55 }
                                NumberAnimation { target: lock; property: "sx"; to: 11; duration: 65 }
                                NumberAnimation { target: lock; property: "sx"; to: -6; duration: 60 }
                                NumberAnimation { target: lock; property: "sx"; to: 0; duration: 90 }
                            }

                            Rectangle {
                                id: capsule
                                x: lock.sx
                                readonly property real u: drip.fk
                                readonly property color c: pass.err !== "" ? root.pal.bad : win.tone
                                height: Math.round(44 * u)
                                width: Math.max(Math.round(260 * u), dots.width + Math.round(64 * u))
                                Behavior on width { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                radius: height / 2
                                color: Colors.alpha(Colors.mix(root.pal.glass, capsule.c, 0.18), 0.85)
                                border.width: 1.5
                                border.color: Colors.alpha(Qt.lighter(capsule.c, 1.3), 0.35 + 0.35 * drip.beat)
                                Behavior on border.color { ColorAnimation { duration: 260 } }

                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    radius: height / 2
                                    color: "transparent"
                                    border.width: 6
                                    border.color: Colors.alpha(capsule.c, 0.10 + 0.10 * drip.beat)
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: Math.round(18 * capsule.u)
                                    text: "\u{f033e}"
                                    color: Colors.alpha(Qt.lighter(capsule.c, 1.3), 0.85)
                                    font.family: Fonts.mono
                                    font.pixelSize: Math.round(Fonts.medium * capsule.u)
                                }

                                Text {
                                    anchors.centerIn: parent
                                    visible: pass.text === ""
                                    text: root.t("password")
                                    color: Colors.alpha(root.pal.dim, 0.35 + 0.15 * drip.beat)
                                    font.family: Fonts.mono
                                    font.pixelSize: Math.round(Fonts.small * capsule.u)
                                    font.letterSpacing: 3
                                }

                                Row {
                                    id: dots
                                    anchors.centerIn: parent
                                    spacing: Math.round(9 * capsule.u)
                                    Repeater {
                                        model: Math.min(pass.text.length, 24)
                                        delegate: Rectangle {
                                            required property int index
                                            width: Math.round(10 * capsule.u)
                                            height: width
                                            radius: width / 2
                                            color: Qt.lighter(capsule.c, 1.35)
                                            scale: 0
                                            opacity: 0.75 + 0.25 * Math.sin(drip.t * 4 + index * 0.7)
                                            Component.onCompleted: popIn.start()
                                            NumberAnimation on scale { id: popIn; running: false; from: 0; to: 1; duration: 320; easing.type: Easing.OutCubic }
                                            Rectangle {
                                                anchors.centerIn: parent
                                                width: parent.width * 2.4
                                                height: width
                                                radius: width / 2
                                                color: Colors.alpha(capsule.c, 0.18)
                                                z: -1
                                            }
                                        }
                                    }
                                }

                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    x: pass.text === "" ? parent.width / 2 + Math.round(70 * capsule.u) : dots.x + dots.width + Math.round(8 * capsule.u)
                                    width: 1.5
                                    height: parent.height * 0.42
                                    radius: 1
                                    color: Qt.lighter(capsule.c, 1.3)
                                    visible: pass.text !== ""
                                    opacity: 0.3 + 0.7 * (0.5 + 0.5 * Math.sin(drip.t * 5))
                                }
                            }
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 8
                            visible: !root.authing

                            Repeater {
                                model: win.a ? [win.a.src === "aur" ? "AUR" : win.a.src === "flathub" ? "Flathub" : win.a.src, win.a.ver].filter(s => s) : []
                                delegate: Rectangle {
                                    required property var modelData
                                    readonly property bool aur: modelData === "AUR"
                                    height: Math.round(22 * drip.fk)
                                    width: chipText.implicitWidth + 18 * drip.fk
                                    radius: Shape.chip
                                    color: Colors.alpha(aur ? root.pal.alt : root.pal.fg, 0.08)
                                    border.width: 1
                                    border.color: Colors.alpha(aur ? root.pal.alt : root.pal.fg, 0.08)
                                    Text {
                                        id: chipText
                                        anchors.centerIn: parent
                                        text: modelData
                                        color: Colors.alpha(aur ? root.pal.alt : root.pal.dim, 0.8)
                                        font.family: Fonts.mono
                                        font.pixelSize: Math.round(Fonts.tiny * drip.fk)
                                        font.letterSpacing: 1
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: drip.cy - height / 2
                        visible: root.count === 0 && !root.waiting && win.loadA < 0.01
                        text: root.query !== "" ? root.t("nothing") : ""
                        color: Colors.alpha(root.pal.dim, 0.4 + 0.3 * drip.beat)
                        font.family: Fonts.mono
                        font.pixelSize: Math.round(Fonts.small * drip.fk)
                        font.letterSpacing: 3
                    }

                    Text {
                        id: hint
                        anchors.bottom: cats.top
                        anchors.bottomMargin: 16
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - 80
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        text: {
                            if (root.note !== "")
                                return root.note;
                            if (root.authing)
                                return root.t("hintAuth");
                            if (root.stale)
                                return root.t("searching").toLowerCase();
                            const j = root.job;
                            if (j && win.mine) {
                                if (j.ph === "error") return j.err;
                                if (j.ph === "done") return j.action === "install" ? root.t("installed") : root.t("removed");
                                if (j.ph === "auth") return root.t("auth");
                                return j.line;
                            }
                            if (j && !j.end && j.pkgs)
                                return root.t("busyWith") + " " + j.name + " · " + Math.round(j.p * 100) + "%";
                            if (root.markedN > 0)
                                return root.markedN + " " + root.t("marked") + " · " + root.t("hintMany");
                            if (j && !j.end)
                                return root.t("busyWith") + " " + j.name + " · " + Math.round(j.p * 100) + "%";
                            if (!win.a)
                                return "";
                            if (win.a.installed)
                                return win.a.desktop !== "" ? root.t("hintOpen") : root.t("hintRemove");
                            return root.t("hintInstall");
                        }
                        color: root.note !== "" || win.badMix > 0.5 ? Colors.alpha(root.pal.bad, 0.85)
                             : win.mine && root.job && root.job.ph === "done" ? Colors.alpha(root.pal.alt, 0.9)
                             : win.mine ? Colors.alpha(Qt.lighter(win.tone, 1.2), 0.9) : Colors.alpha(root.pal.dim, 0.4)
                        font.family: Fonts.mono
                        font.pixelSize: Math.round(Fonts.tiny * drip.fk)
                        font.letterSpacing: 1.5
                        opacity: 1 - win.loadA
                        Behavior on color { ColorAnimation { duration: 260 } }
                    }

                    Item {
                        id: cats
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 22
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: catRow.width
                        height: 22
                        opacity: root.query === "" ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 260 } }

                        Rectangle {
                            id: pill
                            readonly property Item at: catRep.count > root.cat ? catRep.itemAt(root.cat) : null
                            x: at ? at.x - 10 : 0
                            width: at ? at.width + 20 : 0
                            y: -4
                            height: catRow.height + 8
                            radius: height / 2
                            color: Colors.alpha(root.pal.accent, 0.14)
                            border.width: 1
                            border.color: Colors.alpha(root.pal.accent, 0.22)
                            Behavior on x { NumberAnimation { duration: 460; easing.type: Easing.OutCubic } }
                            Behavior on width { NumberAnimation { duration: 460; easing.type: Easing.OutCubic } }
                        }

                        Row {
                            id: catRow
                            spacing: 18
                            Repeater {
                                id: catRep
                                model: root.cats
                                delegate: Text {
                                    required property var modelData
                                    required property int index
                                    text: root.t("cat." + modelData)
                                    color: index === root.cat ? root.pal.fg
                                         : catHover.hovered ? Colors.alpha(root.pal.dim, 0.75) : Colors.alpha(root.pal.dim, 0.32)
                                    font.family: Fonts.mono
                                    font.pixelSize: Math.round(Fonts.tiny * drip.fk)
                                    font.letterSpacing: 1.5
                                    Behavior on color { ColorAnimation { duration: 260 } }
                                    HoverHandler { id: catHover; cursorShape: Qt.PointingHandCursor }
                                    TapHandler { onTapped: root.stepCat(index - root.cat) }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
