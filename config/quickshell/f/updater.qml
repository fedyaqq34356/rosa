import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects

ShellRoot {
    id: root

    readonly property string engine: Quickshell.env("UPD_ENGINE") || (Quickshell.env("HOME") + "/.local/bin/rosa-update")
    readonly property string base: Quickshell.env("UPD_ROOT") || (Quickshell.env("HOME") + "/.config/quickshell/f")
    readonly property string screenName: Quickshell.env("UPD_SCREEN") || ""
    readonly property string demo: Quickshell.env("UPD_DEMO") || ""
    readonly property string action: Quickshell.env("UPD_ACTION") || ""
    readonly property bool ru: (Quickshell.env("UPD_LANG") || "").indexOf("ru") === 0
    readonly property string display: "Adwaita Sans"
    readonly property string mono: "JetBrainsMono Nerd Font"

    property color cBg: "#1f0f0d"
    property color cBgAlt: "#5c403c"
    property color cFg: "#fbdcd7"
    property color cFgDim: "#e5bdb8"
    property color cOutline: "#ac8884"
    property color cAccent: "#ffb4a9"
    property color cAccentAlt: "#fbbb5d"
    property color cAccentText: "#690002"
    property color cBad: "#ffb4ab"

    property string mode: "checking"
    property var info: null
    property string phase: ""
    property real progress: 0
    property string failWhy: ""
    property string failPhase: ""
    property string logPath: ""
    property bool asking: false
    property bool wrongPass: false
    property string pass: ""
    property var logLines: []
    property bool showLog: false
    property bool shown: false
    property real doneAt: 0
    property int later: 0

    readonly property var phaseOrder: ["fetch", "stage", "snapshot", "apply", "install", "packages", "doctor", "files", "theme", "reload", "health"]
    readonly property var phaseProgress: ({
        fetch: 0.10, stage: 0.22, snapshot: 0.32, apply: 0.40, install: 0.46,
        packages: 0.52, doctor: 0.60, files: 0.68, theme: 0.80, reload: 0.88, health: 0.94,
        restore: 0.45, auth: 0.43
    })
    readonly property var phaseWords: root.ru ? ({
        fetch: "скачиваю новую версию",
        stage: "проверяю её в стороне",
        snapshot: "запоминаю, как было",
        apply: "переключаюсь на неё",
        install: "ставлю",
        packages: "смотрю пакеты",
        doctor: "пересобираю оболочку",
        files: "раскладываю файлы",
        theme: "крашу под обои",
        reload: "перезапускаю оболочку",
        health: "жду, пока оболочка проснётся",
        restore: "возвращаю файлы",
        auth: "нужен пароль, дальше без вопросов"
    }) : ({
        fetch: "downloading the new version",
        stage: "testing it on the side",
        snapshot: "remembering how things were",
        apply: "switching to it",
        install: "installing",
        packages: "checking packages",
        doctor: "rebuilding the shell",
        files: "laying out the files",
        theme: "painting it from the wallpaper",
        reload: "restarting the shell",
        health: "waiting for the shell to wake up",
        restore: "putting the files back",
        auth: "one password, then no more questions"
    })

    function tr(r, e) { return root.ru ? r : e; }
    function title(t) {
        if (!t) return "";
        const s = root.ru ? (t.ru || t.en || "") : (t.en || t.ru || "");
        return s;
    }
    function headTitle(t) {
        const s = root.title(t);
        const i = s.indexOf(" · ");
        return i > 0 ? s.slice(0, i) : s;
    }
    function tagline(t) {
        const s = root.title(t);
        const i = s.indexOf(" · ");
        return i > 0 ? s.slice(i + 3) : "";
    }
    function shortVer(t) {
        const s = root.title(t);
        const m = s.match(/[0-9]+(\.[0-9]+)*/);
        return m ? m[0] : s;
    }
    function human(b) {
        if (b >= 1048576) return (b / 1048576).toFixed(1) + (root.ru ? " МБ" : " MB");
        if (b >= 1024) return Math.round(b / 1024) + (root.ru ? " КБ" : " KB");
        return Math.round(b) + (root.ru ? " Б" : " B");
    }
    function plural(n, one, few, many) {
        const a = n % 10, b = n % 100;
        if (a === 1 && b !== 11) return one;
        if (a >= 2 && a <= 4 && (b < 12 || b > 14)) return few;
        return many;
    }

    readonly property string headline: {
        switch (root.mode) {
        case "checking": return root.tr("Смотрю, что нового", "Looking for news");
        case "ready": return root.info && root.info.shell && !root.info.to
                            ? root.tr("Оболочку нужно починить", "The shell needs a fix")
                            : root.tr("Вышла ", "Here comes ") + root.headTitle(root.info && root.info.to ? root.info.to.title : null);
        case "latest": return root.tr("Всё свежее", "All fresh");
        case "skipped": return root.tr("Обновление отложено", "Update on hold");
        case "offline": return root.tr("Не достучаться до GitHub", "GitHub is out of reach");
        case "running": return root.tr("Ставлю ", "Installing ") + (root.info && root.info.to ? root.headTitle(root.info.to.title) : "rosa");
        case "done": return root.headTitle(root.info && root.info.to ? root.info.to.title : null) + root.tr(" уже с тобой", " is here");
        case "fail": return root.tr("Обновление споткнулось", "The update stumbled");
        case "rolling": return root.tr("Возвращаю как было", "Turning back time");
        case "rolled": return root.tr("Вернул ", "Back to ") + root.headTitle(root.info && root.info.rollback ? root.info.rollback.title : (root.info ? root.info.from.title : null));
        case "busy": return root.tr("Обновление уже идёт", "Already updating");
        }
        return "";
    }

    readonly property string subline: {
        const i = root.info;
        switch (root.mode) {
        case "checking": return root.tr("пара секунд", "a couple of seconds");
        case "ready":
            if (!i || !i.to) return root.tr("Qt обновился, а оболочка собрана под старый: пересоберу её", "Qt moved on and the shell was built for the old one: I'll rebuild it");
            return (root.tagline(i.to.title) ? root.tagline(i.to.title) + "  ·  " : "")
                   + i.files + " " + root.tr(root.plural(i.files, "файл", "файла", "файлов"), i.files === 1 ? "file" : "files")
                   + "  ·  " + root.human(i.bytes)
                   + (i.later > 0 ? "  ·  " + root.tr("дальше ещё " + i.later, i.later + " more after it") : "");
        case "latest": return root.tr("у тебя ", "you run ") + root.title(i ? i.from.title : null);
        case "skipped": return root.tr("ты откатил его, поставлю со следующей версией", "you rolled it back, it waits for the next release");
        case "offline": return root.tr("проверь интернет и загляни ещё раз", "check the connection and look again");
        case "running": return root.phaseWords[root.phase] || root.tr("начинаю", "starting");
        case "done": return root.later > 0 ? root.tr("следующее ждёт на кнопке в баре", "the next one waits on the bar button")
                                            : root.tr("окно закроется само", "this window closes by itself");
        case "fail": return root.tr("на шаге «", "at «") + (root.phaseWords[root.failPhase] || root.failPhase) + root.tr("»: ", "»: ") + root.failWhy;
        case "rolling": return root.phaseWords[root.phase] || root.phaseWords.restore;
        case "rolled": return root.tr("новую версию пропущу до следующего выпуска", "I'll skip that version until the next release");
        case "busy": return root.tr("подожди, пока закончится то окно", "wait for the other window to finish");
        }
        return "";
    }

    readonly property real bloomTarget: {
        switch (root.mode) {
        case "checking": return 0.03 + 0.03 * Math.sin(clock.t * 2.0);
        case "ready": return 0.08;
        case "latest": return 1.0;
        case "skipped": return 0.30;
        case "offline": return 0.12;
        case "running": return 0.10 + root.progress * 0.80;
        case "done": return 1.0;
        case "fail": return Math.max(0.3, 0.10 + root.progress * 0.80);
        case "rolling": return 0.04;
        case "rolled": return 0.55;
        case "busy": return 0.3;
        }
        return 0.2;
    }
    readonly property real glowTarget: root.mode === "running" || root.mode === "rolling" ? 0.85
                                     : root.mode === "done" ? 1.0
                                     : root.mode === "ready" ? 0.25 : 0.0
    readonly property real wiltTarget: root.mode === "fail" ? 1.0 : root.mode === "offline" ? 0.35 : 0.0

    function emitPass() {
        if (!root.asking || root.pass === "")
            return;
        job.write(root.pass + "\n");
        root.asking = false;
        root.lastAnswer = Date.now();
        root.answeredPid = root.askPid;
    }
    property real lastAnswer: 0
    property int askPid: 0
    property int answeredPid: -1

    function handle(o) {
        switch (o.ev) {
        case "phase":
            root.phase = o.id;
            const p = root.phaseProgress[o.id];
            if (p !== undefined && p > root.progress) root.progress = p;
            break;
        case "log":
            const l = root.logLines.slice(-60);
            l.push(o.t);
            root.logLines = l;
            if (root.phase === "packages" || root.phase === "files")
                root.progress = Math.min(root.progress + 0.002, (root.phaseProgress[root.phase] || 0) + 0.07);
            break;
        case "ask":
            root.askPid = o.pid || 0;
            if (root.pass !== "" && (o.pid ? o.pid !== root.answeredPid : Date.now() - root.lastAnswer > 4000)) {
                job.write(root.pass + "\n");
                root.lastAnswer = Date.now();
                root.answeredPid = root.askPid;
            } else {
                root.wrongPass = root.pass !== "";
                root.pass = "";
                root.asking = true;
            }
            break;
        case "busy":
            root.mode = "busy";
            break;
        case "done":
            root.asking = false;
            root.pass = "";
            root.progress = 1;
            root.later = o.later || 0;
            if (o.kind === "rollback") {
                root.mode = "rolled";
            } else if (o.kind === "latest") {
                root.mode = "latest";
            } else {
                root.mode = "done";
                burst.restart();
                autoClose.start();
            }
            break;
        case "fail":
            root.asking = false;
            root.pass = "";
            root.failWhy = o.why || "";
            root.failPhase = o.phase || "";
            root.logPath = o.log || "";
            root.mode = "fail";
            break;
        }
    }

    function start() {
        if (root.demo !== "") return demoPlay();
        const force = root.mode === "skipped";
        root.mode = "running";
        root.phase = "";
        root.progress = 0.04;
        root.logLines = [];
        job.command = [root.engine, "run", "--json"].concat(force ? ["--force"] : []);
        job.running = true;
    }

    function rollback() {
        if (root.demo !== "") { root.mode = "rolling"; root.phase = "restore"; root.progress = 0.45; demoRoll.start(); return; }
        root.mode = "rolling";
        root.phase = "restore";
        root.progress = 0.05;
        root.logLines = [];
        job.command = [root.engine, "rollback", "--json"];
        job.running = true;
    }

    function leave() {
        if (root.mode === "running" || root.mode === "rolling")
            return;
        root.shown = false;
        quit.start();
    }

    Timer { id: quit; interval: 900; onTriggered: Qt.quit() }
    Timer { id: autoClose; interval: 6500; onTriggered: root.leave() }

    FileView {
        id: palette
        path: Quickshell.env("HOME") + "/.cache/matugen/colors.json"
        onLoaded: {
            try {
                const p = JSON.parse(text());
                if (p.bg) root.cBg = p.bg;
                if (p.bgAlt) root.cBgAlt = p.bgAlt;
                if (p.fg) root.cFg = p.fg;
                if (p.fgDim) root.cFgDim = p.fgDim;
                if (p.outline) root.cOutline = p.outline;
                if (p.accent) root.cAccent = p.accent;
                if (p.accentAlt) root.cAccentAlt = p.accentAlt;
                if (p.accentText) root.cAccentText = p.accentText;
                if (p.bad) root.cBad = p.bad;
            } catch (e) {}
        }
    }

    Process {
        id: infoProc
        command: [root.engine, "info"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.info = JSON.parse(text);
                } catch (e) {
                    root.mode = "offline";
                    return;
                }
                const i = root.info;
                if (i.available) root.mode = "ready";
                else if (i.skipped) root.mode = "skipped";
                else if (i.error === "offline") root.mode = "offline";
                else root.mode = "latest";
            }
        }
    }

    Process {
        id: job
        stdinEnabled: true
        stdout: SplitParser {
            onRead: (line) => {
                try { root.handle(JSON.parse(line)); } catch (e) {}
            }
        }
        onExited: (code) => {
            if (root.mode === "running" || root.mode === "rolling") {
                root.failWhy = root.tr("процесс обновления оборвался", "the update process stopped") + " (" + code + ")";
                root.failPhase = root.phase;
                root.mode = "fail";
            }
        }
    }

    FrameAnimation {
        id: clock
        property real t: 0
        property real bloom: 0
        property real glow: 0
        property real wilt: 0
        property real spin: 0
        running: true
        onTriggered: {
            const dt = Math.min(frameTime, 0.05);
            t += dt;
            const k = 1 - Math.exp(-dt * 2.2);
            bloom += (root.bloomTarget - bloom) * k;
            glow += (root.glowTarget - glow) * (1 - Math.exp(-dt * 1.6));
            wilt += (root.wiltTarget - wilt) * (1 - Math.exp(-dt * 1.3));
            spin += dt * (0.06 + glow * 0.22) * (1 - wilt);
        }
    }

    NumberAnimation {
        id: burst
        target: rose
        property: "burst"
        from: 0
        to: 1
        duration: 1600
        easing.type: Easing.OutCubic
    }

    Component.onCompleted: {
        if (root.demo !== "") {
            demoSetup();
        } else {
            infoProc.running = true;
        }
        openDelay.start();
    }
    Timer { id: openDelay; interval: 60; onTriggered: root.shown = true }

    property var demoSteps: ["fetch", "stage", "snapshot", "apply", "install", "packages", "files", "theme", "reload", "health"]
    property int demoIdx: 0
    function demoSetup() {
        root.info = {
            available: true, commits: 9, files: 48, bytes: 1288490, later: 0, shell: false,
            from: { rev: "e2520d8", title: { ru: "rosa 2.3.2", en: "rosa 2.3.2" } },
            to: { rev: "5f1c0aa", title: { ru: "rosa 2.4", en: "rosa 2.4" }, date: "2026-12-10", items: [
                { g: "󰚰", ru: "Новое окно обновления: роза распускается, пока ставится версия", en: "A new update window: a rose opens while the version installs" },
                { g: "󰁯", ru: "Откат одной кнопкой, если что-то пошло не так", en: "One button rolls back when something goes wrong" },
                { g: "󰌾", ru: "Пароль sudo спрашивается прямо в окне, без терминала", en: "The sudo password is asked right in the window" }
            ] },
            rollback: { rev: "e2520d8", title: { ru: "rosa 2.3.2", en: "rosa 2.3.2" } }
        };
        const d = root.demo.split(":");
        const m = d[0];
        if (m === "checking" || m === "seq" || m === "auto" || m === "autofail") { root.mode = "checking"; if (m !== "checking") demoCheck.start(); return; }
        if (m === "running") {
            root.mode = "running";
            root.phase = d[1] || "files";
            root.progress = root.phaseProgress[root.phase] || 0.5;
            root.logLines = ["  ✓ quickshell matches Qt", ":: Deploying the configuration", "  ✓ islandd built", "  ✓ files installed (backup: ~/.config/dotfiles-backup-20261210-191502)"];
            return;
        }
        if (m === "ask") {
            root.mode = "running"; root.phase = "packages"; root.progress = 0.52; root.asking = true;
            root.wrongPass = d[1] === "wrong"; root.pass = d[1] === "typed" ? "hunter22" : "";
            return;
        }
        if (m === "fail") { root.mode = "fail"; root.phase = "files"; root.progress = 0.68; root.failPhase = "files"; root.failWhy = root.tr("установщик завершился с ошибкой (1)", "the installer exited with an error (1)"); return; }
        if (m === "done") { root.mode = "done"; root.progress = 1; burst.restart(); return; }
        root.mode = m;
    }
    function demoPlay() {
        root.mode = "running";
        root.progress = 0.04;
        root.demoIdx = 0;
        demoTick.start();
    }
    Timer { id: demoCheck; interval: 2200; onTriggered: { root.mode = "ready"; if (root.demo === "auto" || root.demo === "autofail") demoGo.start(); } }
    Timer { id: demoGo; interval: 2600; onTriggered: root.start() }
    Timer { id: demoRb; interval: 3000; onTriggered: root.rollback() }
    Timer {
        id: demoTick
        interval: 1300
        repeat: true
        onTriggered: {
            if (root.demo === "autofail" && root.demoIdx === 7) {
                stop();
                root.handle({ ev: "fail", phase: "files", why: root.tr("установщик завершился с ошибкой (1)", "the installer exited with an error (1)") });
                demoRb.start();
                return;
            }
            if (root.demoIdx >= root.demoSteps.length) {
                stop();
                root.handle({ ev: "done", kind: "update" });
                return;
            }
            root.handle({ ev: "phase", id: root.demoSteps[root.demoIdx] });
            root.handle({ ev: "log", t: ":: " + root.demoSteps[root.demoIdx] });
            root.demoIdx++;
        }
    }
    Timer { id: demoRoll; interval: 3200; onTriggered: root.handle({ ev: "done", kind: "rollback" }) }

    PanelWindow {
        id: win

        screen: Quickshell.screens.find((s) => s.name === root.screenName) || Quickshell.screens[0]
        WlrLayershell.namespace: "rosa-updater"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Quickshell.env("UPD_NOFOCUS") ? WlrKeyboardFocus.None : (root.mode === "running" || root.mode === "rolling") && !root.asking
                                     ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"

        readonly property bool busy: root.mode === "running" || root.mode === "rolling"
        mask: Region { item: win.busy && !root.asking ? card : full }

        Item { id: full; anchors.fill: parent }

        Rectangle {
            id: scrim
            anchors.fill: parent
            color: "black"
            opacity: root.shown ? (win.busy && !root.asking ? 0.0 : 0.32) : 0
            Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
            MouseArea {
                anchors.fill: parent
                enabled: !win.busy
                onClicked: root.leave()
            }
        }

        Item {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onPressed: (e) => {
                if (root.asking) return;
                if (e.key === Qt.Key_Escape) { root.leave(); e.accepted = true; }
                else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && primary.visible && primary.enabled) { primary.act(); e.accepted = true; }
            }
        }

        Item {
            id: card
            width: 452
            height: 612
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: root.shown ? 0 : 26
            opacity: root.shown ? 1 : 0
            scale: root.shown ? 1 : 0.955
            Behavior on anchors.verticalCenterOffset { NumberAnimation { duration: 760; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 560; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 760; easing.type: Easing.OutCubic } }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                hoverEnabled: true
                onWheel: (w) => w.accepted = true
            }

            RectangularShadow {
                anchors.fill: body
                radius: body.radius
                blur: 60
                spread: -6
                offset: Qt.vector2d(0, 22)
                color: Qt.rgba(0, 0, 0, 0.55)
            }

            Rectangle {
                id: body
                anchors.fill: parent
                radius: 36
                color: root.cBg
                border.width: 1
                border.color: Qt.rgba(root.cFg.r, root.cFg.g, root.cFg.b, 0.07)
                clip: true

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.05 + clock.glow * 0.04) }
                        GradientStop { position: 0.55; color: "transparent" }
                    }
                }

                Row {
                    x: 28
                    y: 26
                    spacing: 8
                    Rectangle {
                        width: 7; height: 7; radius: 3.5
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.mode === "fail" ? root.cBad : root.cAccent
                        opacity: 0.55 + 0.45 * Math.abs(Math.sin(clock.t * (win.busy ? 2.4 : 0.9)))
                    }
                    Text {
                        text: "rosa"
                        color: root.cFg
                        font.family: root.display
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        font.letterSpacing: 0.4
                    }
                    Text {
                        text: root.tr("обновление", "update")
                        color: root.cFgDim
                        opacity: 0.55
                        font.family: root.display
                        font.pixelSize: 15
                    }
                }

                Row {
                    id: verChip
                    anchors.right: parent.right
                    anchors.rightMargin: 26
                    y: 24
                    spacing: 7
                    visible: opacity > 0.01
                    opacity: root.info && root.info.to && (root.mode === "ready" || root.mode === "running" || root.mode === "done" || root.mode === "fail") ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 500 } }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.shortVer(root.info ? root.info.from.title : null)
                        color: root.cFgDim
                        opacity: root.mode === "done" ? 0.3 : 0.6
                        font.family: root.mono
                        font.pixelSize: 12
                        font.strikeout: root.mode === "done"
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "→"
                        color: root.cFgDim
                        opacity: 0.4
                        font.family: root.mono
                        font.pixelSize: 12
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: toVer.implicitWidth + 16
                        height: 22
                        radius: 11
                        color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, root.mode === "done" ? 0.28 : 0.14)
                        Behavior on color { ColorAnimation { duration: 600 } }
                        Text {
                            id: toVer
                            anchors.centerIn: parent
                            text: root.shortVer(root.info && root.info.to ? root.info.to.title : null)
                            color: root.cAccent
                            font.family: root.mono
                            font.pixelSize: 12
                            font.weight: Font.Bold
                        }
                    }
                }

                ShaderEffect {
                    id: rose
                    width: 340
                    height: 340
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 40
                    property real time: clock.t
                    property real bloom: clock.bloom
                    property real glow: clock.glow
                    property real wilt: clock.wilt
                    property real burst: 0
                    property real spin: clock.spin
                    property real px: 2.0 / width
                    readonly property real hue: root.cAccent.hslHue
                    readonly property real sat: Math.min(1, root.cAccent.hslSaturation * 0.8 + 0.2)
                    property color petal: Qt.hsla(hue, sat, 0.64, 1)
                    property color deep: Qt.hsla((hue + 0.97) % 1, sat * 0.9, 0.15, 1)
                    property color light: Qt.hsla((hue + 0.02) % 1, Math.min(1, sat + 0.1), 0.86, 1)
                    property color bad: root.cBad
                    fragmentShader: "file://" + root.base + "/design/shaders/rosebloom.frag.qsb"
                    scale: root.shown ? 1 : 0.8
                    Behavior on scale { NumberAnimation { duration: 1100; easing.type: Easing.OutCubic } }
                }

                Item {
                    id: headBox
                    x: 32
                    width: parent.width - 64
                    y: 386
                    height: 66

                    property string cur: root.headline
                    property string sub: root.subline
                    onCurChanged: swapHead.restart()

                    Text {
                        id: headText
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: headBox.cur
                        color: root.cFg
                        font.family: root.display
                        font.pixelSize: 25
                        font.weight: Font.DemiBold
                        font.letterSpacing: -0.3
                        fontSizeMode: Text.HorizontalFit
                        minimumPixelSize: 18
                        elide: Text.ElideRight
                    }

                    Text {
                        id: subText
                        anchors.top: headText.bottom
                        anchors.topMargin: 8
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        text: headBox.sub
                        color: root.mode === "fail" ? root.cBad : root.cFgDim
                        opacity: 0.78
                        font.family: root.display
                        font.pixelSize: 14
                        lineHeight: 1.12
                        Behavior on color { ColorAnimation { duration: 500 } }
                    }

                    SequentialAnimation {
                        id: swapHead
                        ParallelAnimation {
                            NumberAnimation { target: headText; property: "opacity"; from: 0; to: 1; duration: 520; easing.type: Easing.OutCubic }
                            NumberAnimation { target: headText; property: "y"; from: 10; to: 0; duration: 620; easing.type: Easing.OutCubic }
                        }
                    }
                }

                Item {
                    id: track
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: Math.max(470, headBox.y + subText.y + subText.height + 18)
                    width: 260
                    height: 4
                    opacity: win.busy || root.mode === "done" || root.mode === "fail" ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 600 } }
                    Rectangle {
                        anchors.fill: parent
                        radius: 2
                        color: Qt.rgba(root.cFg.r, root.cFg.g, root.cFg.b, 0.08)
                    }
                    Rectangle {
                        id: fillBar
                        height: parent.height
                        radius: 2
                        width: Math.max(height, parent.width * shownProgress)
                        property real shownProgress: root.progress
                        Behavior on shownProgress { NumberAnimation { duration: 1100; easing.type: Easing.OutCubic } }
                        color: root.mode === "fail" ? root.cBad : root.cAccent
                        Behavior on color { ColorAnimation { duration: 600 } }
                        Rectangle {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18; height: 18; radius: 9
                            color: parent.color
                            opacity: win.busy ? 0.18 + 0.12 * Math.sin(clock.t * 3) : 0
                        }
                    }
                }

                Item {
                    id: newsBox
                    x: 36
                    width: parent.width - 72
                    y: 466
                    height: 58
                    readonly property var items: root.info && root.info.to ? (root.info.to.items || []) : []
                    property int idx: 0
                    opacity: root.mode === "ready" && items.length > 0 && !root.showLog ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 500 } }

                    Timer {
                        interval: 4200
                        repeat: true
                        running: newsBox.visible && newsBox.items.length > 1
                        onTriggered: newsSwap.restart()
                    }

                    SequentialAnimation {
                        id: newsSwap
                        NumberAnimation { target: newsRow; property: "opacity"; to: 0; duration: 380; easing.type: Easing.InCubic }
                        ScriptAction { script: newsBox.idx = (newsBox.idx + 1) % newsBox.items.length }
                        ParallelAnimation {
                            NumberAnimation { target: newsRow; property: "opacity"; to: 1; duration: 520; easing.type: Easing.OutCubic }
                            NumberAnimation { target: newsRow; property: "x"; from: 14; to: 0; duration: 620; easing.type: Easing.OutCubic }
                        }
                    }

                    Row {
                        id: newsRow
                        width: parent.width
                        spacing: 14
                        readonly property var it: newsBox.items[newsBox.idx] || ({})
                        Rectangle {
                            width: 38; height: 38; radius: 19
                            color: Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.12)
                            Text {
                                anchors.centerIn: parent
                                text: newsRow.it.g || "✦"
                                color: root.cAccent
                                font.family: root.mono
                                font.pixelSize: 17
                            }
                        }
                        Text {
                            width: newsRow.width - 52
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.ru ? (newsRow.it.ru || newsRow.it.en || "") : (newsRow.it.en || newsRow.it.ru || "")
                            color: root.cFg
                            opacity: 0.85
                            wrapMode: Text.WordWrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            font.family: root.display
                            font.pixelSize: 13
                            lineHeight: 1.1
                        }
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: newsRow.bottom
                        anchors.topMargin: 12
                        spacing: 5
                        visible: newsBox.items.length > 1
                        Repeater {
                            model: newsBox.items.length
                            Rectangle {
                                required property int index
                                height: 4
                                radius: 2
                                width: index === newsBox.idx ? 16 : 4
                                color: root.cFg
                                opacity: index === newsBox.idx ? 0.55 : 0.18
                                Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.InOutCubic } }
                                Behavior on opacity { NumberAnimation { duration: 500 } }
                            }
                        }
                    }
                }

                Item {
                    id: logBox
                    x: 32
                    width: parent.width - 64
                    y: 486
                    height: 54
                    clip: true
                    opacity: (win.busy || root.mode === "fail") && !root.asking ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 500 } }
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        maskEnabled: true
                        maskSource: logMask
                    }
                    Column {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        spacing: 2
                        Repeater {
                            model: root.logLines.slice(-4)
                            Text {
                                required property string modelData
                                width: logBox.width
                                horizontalAlignment: Text.AlignHCenter
                                text: modelData
                                elide: Text.ElideMiddle
                                color: root.cFgDim
                                opacity: 0.5
                                font.family: root.mono
                                font.pixelSize: 11
                            }
                        }
                    }
                }
                Item {
                    id: logMask
                    width: logBox.width
                    height: logBox.height
                    visible: false
                    layer.enabled: true
                    Rectangle {
                        anchors.fill: parent
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.7; color: "white" }
                        }
                    }
                }

                Item {
                    id: passBox
                    x: 32
                    width: parent.width - 64
                    y: 484
                    height: 50
                    opacity: root.asking ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.OutCubic } }
                    onVisibleChanged: if (visible) passInput.forceActiveFocus()

                    Rectangle {
                        id: passField
                        anchors.fill: parent
                        radius: 25
                        color: Qt.rgba(root.cFg.r, root.cFg.g, root.cFg.b, 0.06)
                        border.width: 1
                        border.color: root.wrongPass ? root.cBad : Qt.rgba(root.cAccent.r, root.cAccent.g, root.cAccent.b, 0.35 + 0.2 * Math.sin(clock.t * 2.2))
                        Behavior on border.color { ColorAnimation { duration: 400 } }

                        Text {
                            x: 20
                            anchors.verticalCenter: parent.verticalCenter
                            text: "󰌾"
                            color: root.wrongPass ? root.cBad : root.cAccent
                            font.family: root.mono
                            font.pixelSize: 17
                        }

                        Text {
                            x: 50
                            anchors.verticalCenter: parent.verticalCenter
                            visible: root.pass.length === 0
                            text: root.wrongPass ? root.tr("не подошёл, ещё раз", "that wasn't it, try again")
                                                 : root.tr("пароль для системных файлов", "password for system files")
                            color: root.wrongPass ? root.cBad : root.cFgDim
                            opacity: 0.55
                            font.family: root.display
                            font.pixelSize: 14
                        }

                        Row {
                            x: 52
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7
                            Repeater {
                                model: Math.min(root.pass.length, 22)
                                Rectangle {
                                    id: dotItem
                                    required property int index
                                    width: 8; height: 8; radius: 4
                                    color: root.cFg
                                    scale: 0
                                    Component.onCompleted: scale = 1
                                    Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                }
                            }
                        }

                        Rectangle {
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.verticalCenter: parent.verticalCenter
                            width: 38; height: 38; radius: 19
                            color: root.pass.length > 0 ? root.cAccent : Qt.rgba(root.cFg.r, root.cFg.g, root.cFg.b, 0.08)
                            Behavior on color { ColorAnimation { duration: 300 } }
                            Text {
                                anchors.centerIn: parent
                                text: "→"
                                color: root.pass.length > 0 ? root.cAccentText : root.cFgDim
                                font.family: root.mono
                                font.pixelSize: 16
                                font.weight: Font.Bold
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.emitPass() }
                        }
                    }

                    TextInput {
                        id: passInput
                        width: 1; height: 1
                        opacity: 0
                        echoMode: TextInput.Password
                        text: root.pass
                        onTextEdited: { root.pass = text; root.wrongPass = false; }
                        Keys.onReturnPressed: root.emitPass()
                        Keys.onEnterPressed: root.emitPass()
                    }
                }

                Item {
                    id: actions
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - 76
                    width: parent.width - 64
                    height: 48
                    opacity: win.busy ? 0 : 1
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 450 } }

                    Rectangle {
                        id: primary
                        visible: primary.shownText !== ""
                        anchors.left: parent.left
                        anchors.right: secondary.visible ? secondary.left : parent.right
                        anchors.rightMargin: secondary.visible ? 10 : 0
                        height: parent.height
                        radius: height / 2
                        color: root.mode === "fail" ? root.cBad : root.cAccent
                        clip: true
                        scale: pma.pressed ? 0.975 : 1
                        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                        Behavior on color { ColorAnimation { duration: 500 } }

                        function act() {
                            switch (root.mode) {
                            case "ready": case "skipped": root.start(); break;
                            case "fail": if (root.info && root.info.rollback || root.demo !== "") root.rollback(); else root.leave(); break;
                            case "offline": root.mode = "checking"; infoProc.running = true; break;
                            default: root.leave();
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: "white"
                            opacity: pma.containsMouse ? 0.12 : 0
                            Behavior on opacity { NumberAnimation { duration: 200 } }
                        }

                        Rectangle {
                            id: sheen
                            width: 90
                            height: parent.height
                            radius: height / 2
                            x: parent.height / 2 - width / 2 + (parent.width - parent.height) * Math.min(1, ((clock.t * 0.3) % 1.8) / 1.0)
                            opacity: 0.2 * Math.sin(Math.PI * Math.min(1, ((clock.t * 0.3) % 1.8) / 1.0))
                            visible: root.mode === "ready"
                            gradient: Gradient {
                                orientation: Gradient.Horizontal
                                GradientStop { position: 0; color: "transparent" }
                                GradientStop { position: 0.5; color: "white" }
                                GradientStop { position: 1; color: "transparent" }
                            }
                            layer.enabled: false
                        }

                        readonly property string liveText: {
                            switch (root.mode) {
                            case "ready": return root.info && !root.info.to ? root.tr("Починить", "Fix it") : root.tr("Обновить", "Update");
                            case "skipped": return root.tr("Всё равно поставить", "Install anyway");
                            case "fail": return root.tr("Вернуть как было", "Roll back");
                            case "offline": return root.tr("Ещё раз", "Try again");
                            case "checking": return "";
                            case "running": case "rolling": return "";
                            default: return root.tr("Закрыть", "Close");
                            }
                        }
                        property string shownText: ""
                        onLiveTextChanged: if (!win.busy) shownText = liveText
                        Component.onCompleted: shownText = liveText
                        Connections {
                            target: win
                            function onBusyChanged() { if (!win.busy) { primary.shownText = primary.liveText; secondary.shownText = secText.liveText; } }
                        }

                        Text {
                            id: primaryText
                            anchors.centerIn: parent
                            text: primary.shownText
                            color: root.mode === "fail" ? "#2a0a08" : root.cAccentText
                            font.family: root.display
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: pma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: primary.act()
                        }
                    }

                    Rectangle {
                        id: secondary
                        property string shownText: ""
                        visible: shownText !== ""
                        anchors.right: parent.right
                        width: secText.implicitWidth + 40
                        height: parent.height
                        radius: height / 2
                        color: Qt.rgba(root.cFg.r, root.cFg.g, root.cFg.b, sma.containsMouse ? 0.10 : 0.06)
                        Behavior on color { ColorAnimation { duration: 200 } }
                        Text {
                            id: secText
                            anchors.centerIn: parent
                            text: secondary.shownText
                            readonly property string liveText: root.mode === "ready" ? root.tr("Позже", "Later")
                                : root.mode === "fail" ? root.tr("Лог", "Log")
                                : (root.mode === "latest" && root.info && root.info.rollback) ? root.tr("Откатить", "Roll back")
                                : ""
                            onLiveTextChanged: if (!win.busy) secondary.shownText = liveText
                            Component.onCompleted: secondary.shownText = liveText
                            color: root.cFg
                            opacity: 0.8
                            font.family: root.display
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: sma
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.mode === "fail") Quickshell.execDetached(["xdg-open", root.logPath]);
                                else if (root.mode === "latest") root.rollback();
                                else root.leave();
                            }
                        }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height - 48
                    visible: win.busy && !root.asking
                    text: root.tr("можно работать дальше, окно не мешает", "keep working, this window stays out of the way")
                    color: root.cFgDim
                    opacity: 0.35
                    font.family: root.display
                    font.pixelSize: 12
                }
            }
        }
    }
}
