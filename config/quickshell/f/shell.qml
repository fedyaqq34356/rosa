import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import "root:/bar"
import "root:/design"
import "root:/desk"
import "root:/overlays"
import "root:/panels"
import "root:/services"
import "root:/liquid"

ShellRoot {
    id: root

    Connections {
        target: Quickshell
        function onReloadCompleted() { Quickshell.inhibitReloadPopup(); }
        function onReloadFailed(error) { Quickshell.inhibitReloadPopup(); }
    }

    PwObjectTracker {
        objects: {
            const list = [];
            if (Pipewire.defaultAudioSink) list.push(Pipewire.defaultAudioSink);
            if (Pipewire.defaultAudioSource) list.push(Pipewire.defaultAudioSource);
            return list;
        }
    }

    Process {
        id: micTarget
        command: ["sh", "-c", ""]
    }

    function setMicTarget(vol) {
        const pct = Math.round(Math.max(0, Math.min(1, vol)) * 100);
        micTarget.command = [
            Quickshell.env("HOME") + "/.config/hypr/scripts/audio/mic-target.sh",
            String(pct)
        ];
        micTarget.running = true;
    }

    Bar {
        panels: ({
            media: mediaL,
            calendar: calendarL,
            net: netL,
            notifCenter: notifCenterL,
            timer: timerL,
            audio: audioPanelL
        })
    }
    Osd {}
    Notifications {}
    FullscreenFlash {}
    FileView {
        path: Quickshell.env("HOME") + "/.local/share/rosa-personal/Personal.qml"
        printErrors: false
        watchChanges: false
        onLoaded: {
            const c = Qt.createComponent("file://" + path);
            if (c.status === Component.Ready) c.createObject(root);
        }
    }
    RecordingBadge {}

    LazyLoader { id: launcherL; loading: true; Launcher {} }
    LazyLoader { id: clipboardL; loading: true; Clipboard {} }
    LazyLoader { id: wallpapersL; WallpaperPicker {} }
    LazyLoader { id: audioPanelL; AudioPanel {} }
    LazyLoader { id: powerMenuL; PowerMenu {} }
    LazyLoader { id: netL; NetPanel {} }
    LazyLoader { id: overviewL; Overview {} }
    LazyLoader { id: notifCenterL; loading: true; NotifCenter {} }
    LazyLoader { id: filesL; Files {} }
    LazyLoader { id: explorerL; loading: true; Explorer {} }
    LazyLoader { id: printL; PrintPanel {} }
    LazyLoader { id: mediaL; MediaPanel {} }
    LazyLoader { id: calendarL; loading: true; Calendar {} }
    LazyLoader { id: sysRingsL; SysRings {} }
    LazyLoader { id: procsL; Procs {} }
    LazyLoader { id: speedL; Speed {} }
    LazyLoader { id: storeL; Store {} }
    LazyLoader { id: inkL; Ink {} }
    LazyLoader { id: batteryL; BatteryPanel {} }
    LazyLoader { id: displaysL; Displays {} }
    LazyLoader { id: timerL; TimerPanel {} }
    LazyLoader { id: settingsL; Settings {} }
    LazyLoader { id: guideL; Guide {} }
    LazyLoader { id: keysL; Hotkeys {} }
    LazyLoader { id: eqL; Eq {} }
    LazyLoader { id: barBuilderL; BarBuilder {} }
    LazyLoader { id: islandL; IslandPanel {} }
    LazyLoader { id: aulaL; AulaPanel {} }

    Instantiator {
        model: [wallpapersL, filesL, printL, sysRingsL, procsL, speedL, storeL, inkL, batteryL,
                displaysL, timerL, settingsL, guideL, keysL, eqL, barBuilderL, islandL, aulaL]
        delegate: PanelReaper {
            required property var modelData
            loader: modelData
        }
    }

    readonly property var launcher: launcherL.item
    readonly property var clipboard: clipboardL.item
    readonly property var wallpapers: wallpapersL.item
    readonly property var audioPanel: audioPanelL.item
    readonly property var powerMenu: powerMenuL.item
    readonly property var net: netL.item
    readonly property var overview: overviewL.item
    readonly property var notifCenter: notifCenterL.item
    readonly property var files: filesL.item
    readonly property var printPanel: printL.item
    readonly property var media: mediaL.item
    readonly property var calendar: calendarL.item
    readonly property var sysRings: sysRingsL.item
    readonly property var timer: timerL.item
    readonly property var settings: settingsL.item
    readonly property var guide: guideL.item
    readonly property var eq: eqL.item
    readonly property var barBuilder: barBuilderL.item
    readonly property var islandPanel: islandL.item
    readonly property var aulaPanel: aulaL.item
    readonly property bool eqBoot: Equalizer.available

    Lock {
        id: lock
        onUnlocked: Emergence.launch()
    }

    Binding { target: IslandBus; property: "locked"; value: lock.locked }
    Binding { target: Warmth; property: "armed"; value: true }
    Binding { target: Handy; property: "armed"; value: true }
    Binding { target: Veil; property: "armed"; value: true }
    Binding { target: Rescue; property: "armed"; value: true }
    Binding { target: Teaser; property: "armed"; value: true }
    GlobalShortcut { name: "veilMark"; onPressed: Veil.mark() }
    WallPour {}
    LazyLoader { id: captionsL; active: Hear.on || Hear.shown; Captions {} }
    LazyLoader { id: dictationL; active: Dictate.mode !== "ask" && (Dictate.busy || Dictate.note !== "") || Dictate.shown; Dictation {} }
    GlobalShortcut { name: "dictateOn"; onPressed: Dictate.begin() }
    GlobalShortcut { name: "dictateOff"; onPressed: Dictate.finish() }
    GlobalShortcut { name: "dictateCancel"; onPressed: Dictate.cancel() }
    GlobalShortcut { name: "dictate"; onPressed: Dictate.toggle() }
    IpcHandler {
        target: "dictate"
        function toggle(): void { Dictate.toggle(); }
        function cancel(): void { Dictate.cancel(); }
        function state(): string { return Dictate.phase; }
    }
    GlobalShortcut { name: "captions"; onPressed: Hear.toggle() }
    GlobalShortcut { name: "relayout"; onPressed: Handy.relayout() }
    LazyLoader { id: recallL; active: Hear.recall || Hear.recallShown; Recall {} }
    GlobalShortcut { name: "recall"; onPressed: if (!IslandBus.locked) Hear.recall = !Hear.recall }
    LazyLoader { id: timerDropL; active: Droplet.pulling || Droplet.hanging || Droplet.falling || Droplet.shown; TimerDrop {} }
    LazyLoader { id: beadsL; active: Beads.items.count > 0 || Beads.shown; BeadString {} }
    GlobalShortcut { name: "beads"; onPressed: Beads.paste() }
    LazyLoader { id: vesselsL; active: Prefs.fileFlow && !Stage.gaming && (Islandd.flow !== null || Islandd.flowShown); Vessels {} }
    LazyLoader { active: Glow.call !== null || Glow.shown; Beacon {} }
    LazyLoader { active: Glow.works.length > 0; WorkGlow {} }
    LazyLoader { active: Beam.mode === "find" || Beam.mode === "stage" || (Beam.shown && Beam.last === "light"); SpotLight {} }
    LazyLoader { id: dropL; active: Beam.mode === "pick" || (Beam.shown && Beam.last === "pick"); InkDrop {} }
    LazyLoader { active: Seen.open || Seen.shown; SeenDrum {} }
    GlobalShortcut { name: "seen"; onPressed: Seen.toggle() }
    GlobalShortcut { name: "beam"; onPressed: Beam.find() }
    GlobalShortcut { name: "stage"; onPressed: Beam.stage() }
    GlobalShortcut { name: "inkpick"; onPressed: Beam.pick() }
    LazyLoader { id: leadL; active: Lead.phase !== "idle" || Lead.shown; LeadRay {} }
    LazyLoader { id: gazeL; active: Gaze.phase !== "idle" || Gaze.shown; GazeLens {} }
    GlobalShortcut { name: "gaze"; onPressed: Gaze.begin("look") }
    GlobalShortcut { name: "tongue"; onPressed: Gaze.begin("tongue") }
    LazyLoader { id: cutL; active: Slice.phase !== "idle" || Slice.shown; CutSeam {} }
    LazyLoader { id: shelfL; active: Shelf.books.length > 0; ShelfEdge {} }
    GlobalShortcut { name: "shelve"; onPressed: Shelf.put() }
    GlobalShortcut { name: "shelveDrop"; onPressed: Shelf.dropped(); onReleased: Shelf.dropped() }
    LazyLoader { id: starsL; active: Stars.phase !== "idle" || Stars.shown; StarSky {} }
    GlobalShortcut { name: "stars"; onPressed: Stars.toggle() }
    LazyLoader { id: portalL; active: Portal.phase !== "idle" || Portal.shown; PortalRing {} }
    GlobalShortcut { name: "portal"; onPressed: Portal.toggle() }
    GlobalShortcut { name: "leadOn"; onPressed: Lead.begin(false) }
    GlobalShortcut { name: "leadOff"; onPressed: Lead.release() }
    GlobalShortcut { name: "leadCancel"; onPressed: Lead.cancel() }
    GlobalShortcut { name: "lead"; onPressed: Lead.begin(true) }
    Connections { target: Lead; function onWantSettings(page) { panelDo(settingsL, p => p.open(page)); } }
    GlobalShortcut { name: "remindOn"; onPressed: Dictate.begin("remind") }
    GlobalShortcut { name: "remindVoice"; onPressed: Dictate.remind() }
    IpcHandler {
        target: "captions"
        function toggle(): void { Hear.toggle(); }
        function on(): void { Hear.on = true; }
        function off(): void { Hear.on = false; }
        function state(): string { return Hear.on ? (Hear.ready ? "live" : "starting") : "off"; }
    }
    LazyLoader { id: sportL; active: Modes.active === "sport" || (sportL.item && sportL.item.reveal > 0); SportPlayer {} }

    IpcHandler {
        target: "diag"
        function phase(): string { return "holders=" + Phase.holders; }
        function cava(): string {
            return "watchers=" + Cava.watchers + " active=" + Cava.active;
        }
        function weather(): string {
            return "watchers=" + Weather.watchers
                 + " wanted=" + Weather.wanted
                 + " everyMin=" + (Weather.every / 60000)
                 + " age=" + (Weather.fetchedAt > 0
                     ? Math.round((Date.now() - Weather.fetchedAt) / 1000) + "s"
                     : "never");
        }
    }

    IpcHandler {
        target: "aula"

        function toggle(): void { panelDo(aulaL, p => p.toggle()); }
        function open(): void { panelDo(aulaL, p => p.shown = true); }
        function close(): void { if (aulaL.item) aulaL.item.close(); }
        function mode(key: string): void { Aula.setMode(key); }
        function color(hex: string): void { Aula.setColor(hex); }
        function brightness(level: int): void { Aula.setBrightness(level); }
        function light(): void { Aula.setOn(!Aula.on); }
        function battery(level: int): void { Aula.hwBattery = level; }
        function mouse(level: int): void { Mouse.liveBattery = level; }
        function preset(name: string): void {
            const i = (Aula.presets || []).findIndex(p => p.name === name);
            if (i >= 0)
                Aula.loadPreset(i);
        }
        function state(): string {
            return "connection=" + Aula.connection + " ready=" + Aula.ready
                 + " mode=" + Aula.mode + " on=" + Aula.on + " error=" + Aula.error;
        }
    }

    IpcHandler {
        target: "printing"

        function file(path: string): string {
            if (!path)
                return "нужен путь к файлу";
            panelDo(printL, p => p.open(path));
            return "ок";
        }

        function open(): string {
            panelDo(printL, p => p.toggle());
            return "ок";
        }
    }

    Process {
        running: true
        command: [Quickshell.env("HOME") + "/.local/bin/qs-solo"]
    }

    Connections {
        target: LoginTheme
        function onPreviewClosed() { panelDo(settingsL, p => p.open("login")); }
    }

    function panelDo(loader, fn) {
        if (loader.item) {
            fn(loader.item);
            return;
        }
        loader.active = true;
        Qt.callLater(() => {
            if (loader.item)
                fn(loader.item);
        });
    }
    Process { id: roundingProc }

    function pushWindowRounding() {
        roundingProc.running = false;
        roundingProc.command = [
            "sh", "-c",
            "printf '$winRounding = %s\\n' \"$1\" "
                + "> \"$HOME/.config/hypr/config/shape.conf\" && "
                + "hyprdo keyword decoration:rounding \"$1\"",
            "sh", String(Shape.window)
        ];
        roundingProc.running = true;
    }

    Connections {
        target: Prefs
        function onCornerRadiusChanged() { root.pushWindowRounding(); }
    }

    Component.onCompleted: { root.pushWindowRounding(); Seen.armed = true; Mouse.found; Quickshell.execDetached(["sh", "-c", 'rm -f "$XDG_RUNTIME_DIR"/rosa-card-*.png "$XDG_RUNTIME_DIR"/rosa-eye-*.ppm "$XDG_RUNTIME_DIR"/rosa-livetext-*.ppm']); }

    LaunchDrop {}
    Greeting {}
    Fresh {}
    Chapter {}
    readonly property bool nightOn: Night.loaded
    LazyLoader { active: Night.loaded; source: Qt.resolvedUrl("trip/Start.qml") }
    LensScan {}
    ShotPin { id: pins }
    Drops { rescue: true }
    LiveText {}
    GlassLens {}
    Melt {}
    PhoneCall {}
    Connections { target: Phone; function onPhoto(path) { pins.open(path); } }
    TermDrop { onTorn: (path, x, y) => pins.open(path, x, y) }
    Rune {}
    PocketShelf {}
    TrashPanel {}
    TrashSwirl {}
    DlRiver {}

    PowerSheet { id: powerSheet }

    Dim {}

    LazyLoader {
        id: islandHubL
        active: IslandConfig.s("enabled")
        Island {}
    }

    LazyLoader {
        active: Prefs.liveWall
        LiveWall {}
    }

    LazyLoader {
        id: deskLoader
        active: Prefs.widgetsEnabled
        Desk {}
    }

    LazyLoader {
        id: dockLoader
        active: Prefs.dockEnabled
        Dock {}
    }

    LazyLoader {
        id: drawLoader
        active: Prefs.drawEnabled
        Draw {}
    }

    SnakeGame { id: snakeGame }

    IpcHandler {
        target: "snake"
        function toggle(): void { snakeGame.toggle(); }
        function open(): void { snakeGame.open(); }
        function close(): void { snakeGame.close(); }
    }

    PongGame { id: pongGame }
    SandGame { id: sandGame }
    PaintGame { id: paintGame }
    DropsGame { id: dropsGame }

    IpcHandler {
        target: "dropsgame"
        function toggle(): void { dropsGame.toggle(); }
        function open(): void { dropsGame.open(); }
        function close(): void { dropsGame.close(); }
    }

    IpcHandler {
        target: "pong"
        function toggle(): void { pongGame.toggle(); }
        function open(): void { pongGame.open(); }
        function close(): void { pongGame.close(); }
    }

    IpcHandler {
        target: "sand"
        function toggle(): void { sandGame.toggle(); }
        function open(): void { sandGame.open(); }
        function close(): void { sandGame.close(); }
    }

    IpcHandler {
        target: "paint"
        function toggle(): void { paintGame.toggle(); }
        function open(): void { paintGame.open(); }
        function close(): void { paintGame.close(); }
    }

    LazyLoader {
        id: quickLoader
        active: Prefs.quickActionsEnabled

        Quick {
            draw: drawLoader.item
            dock: dockLoader.item
            desk: deskLoader.item
            timerLoader: timerL
            snake: snakeGame
            pong: pongGame
            sand: sandGame
            paint: paintGame
            drops: dropsGame
        }
    }

    LazyLoader {
        active: Prefs.polkitEnabled
        Polkit {}
    }

    Binding {
        target: Wellbeing
        property: "paused"
        value: lock.locked || Idle.screenOff
    }

    readonly property int notesOpen: Notes.count
    readonly property bool byeReady: Bye.shown

    GlobalShortcut {
        appid: "quickshell"
        name: "launcher"
        onPressed: panelDo(launcherL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "music"
        onPressed: panelDo(launcherL, p => p.toggleMusic())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "aula"
        onPressed: panelDo(aulaL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "dnd"
        onPressed: {
            Dnd.toggle();
            Feedback.flash(Dnd.active ? "󰂛" : "󰂚", 0, false,
                      Dnd.active ? I18n.t("notif.dnd") : I18n.t("notif.dndOff"), true);
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "notifCenter"
        onPressed: panelDo(notifCenterL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "files"
        onPressed: panelDo(filesL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "explorer"
        onPressed: panelDo(explorerL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "print"
        onPressed: panelDo(printL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "launcherCalc"
        onPressed: panelDo(launcherL, p => p.toggleCalc())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "clipboard"
        onPressed: panelDo(clipboardL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "wallpapers"
        onPressed: panelDo(wallpapersL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "volumeUp"
        onPressed: {
            const a = Pipewire.defaultAudioSink?.audio;
            if (!a) return;
            a.muted = false;
            if (a.volume >= 0.999) {
                Sfx.limit();
                return;
            }
            a.volume = Math.min(1, a.volume + 0.05);
            Sfx.tick();
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "volumeDown"
        onPressed: {
            const a = Pipewire.defaultAudioSink?.audio;
            if (!a) return;
            if (a.volume <= 0.001) {
                Sfx.limit();
                return;
            }
            a.volume = Math.max(0, a.volume - 0.05);
            Sfx.tick();
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "volumeMute"
        onPressed: {
            const a = Pipewire.defaultAudioSink?.audio;
            if (!a) return;
            a.muted = !a.muted;
            Sfx.flip(!a.muted);
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "overview"
        onPressed: panelDo(overviewL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "media"
        onPressed: islandHubL.item ? islandHubL.item.toggleMedia()
                                : panelDo(mediaL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "sport"
        onPressed: Modes.toggle("sport")
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "calendar"
        onPressed: panelDo(calendarL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "sysRings"
        onPressed: panelDo(sysRingsL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "procs"
        onPressed: panelDo(procsL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "pocket"
        onPressed: Pocket.toggle()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "trash"
        description: "Trash: open the bin"
        onPressed: Trash.shown = !Trash.shown
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "trashQuick"
        description: "Trash: empty without a window"
        onPressed: Trash.quick()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "speed"
        onPressed: panelDo(speedL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "ink"
        description: "Ink notebook"
        onPressed: panelDo(inkL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "store"
        description: "Store: install apps"
        onPressed: panelDo(storeL, p => p.toggle())
    }

    Connections {
        target: IslandBus
        function onSysOpen() { panelDo(sysRingsL, p => { p.shown = true; }); }
        function onProcsOpen() { panelDo(procsL, p => p.openHeaviest()); }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "battery"
        onPressed: if (Power.present) panelDo(batteryL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "displays"
        onPressed: panelDo(displaysL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "mediaToggle"
        onPressed: Media.toggle()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "mediaNext"
        onPressed: Media.next()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "mediaPrev"
        onPressed: Media.previous()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "wifi"
        onPressed: panelDo(netL, p => p.toggle("wifi"))
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "bluetooth"
        onPressed: panelDo(netL, p => p.toggle("bt"))
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "powerMenu"
        onPressed: powerSheet.toggle()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "powerMenuClassic"
        onPressed: panelDo(powerMenuL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "brightnessUp"
        onPressed: {
            if (Brightness.available) { Brightness.change(0.05); Sfx.tick(); }
            else Feedback.flash("󰃞", 0, false, I18n.t("bar.noBacklight"));
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "brightnessDown"
        onPressed: {
            if (Brightness.available) { Brightness.change(-0.05); Sfx.tick(); }
            else Feedback.flash("󰃞", 0, false, I18n.t("bar.noBacklight"));
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "audioPanel"
        onPressed: panelDo(audioPanelL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "micUp"
        onPressed: {
            const a = Pipewire.defaultAudioSource?.audio;
            if (a) {
                a.muted = false;
                a.volume = Math.min(1, a.volume + 0.05);
                setMicTarget(a.volume);
                Sfx.tick();
            }
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "micDown"
        onPressed: {
            const a = Pipewire.defaultAudioSource?.audio;
            if (a) {
                a.volume = Math.max(0, a.volume - 0.05);
                setMicTarget(a.volume);
                Sfx.tick();
            }
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "micMute"
        onPressed: {
            const a = Pipewire.defaultAudioSource?.audio;
            if (!a) return;
            a.muted = !a.muted;
            Sfx.flip(!a.muted);
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "settings"
        onPressed: panelDo(settingsL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "timer"
        onPressed: panelDo(timerL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "timerDismiss"
        onPressed: {
            if (Timers.anyRinging)
                Timers.dismissAll();
            else if (Timers.soonest)
                Timers.toggle(Timers.soonest.id);
            else
                panelDo(timerL, p => p.open("count"));
        }
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "eq"
        onPressed: panelDo(eqL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "guide"
        onPressed: panelDo(guideL, p => p.open())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "keys"
        onPressed: panelDo(keysL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "deskEdit"
        onPressed: if (deskLoader.item) deskLoader.item.toggle()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "barBuilder"
        onPressed: panelDo(barBuilderL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "island"
        onPressed: panelDo(islandL, p => p.toggle())
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "draw"
        onPressed: if (drawLoader.item) drawLoader.item.toggle()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "snake"
        onPressed: snakeGame.toggle()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "pong"
        onPressed: pongGame.toggle()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "sand"
        onPressed: sandGame.toggle()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "paint"
        onPressed: paintGame.toggle()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "dropsgame"
        onPressed: dropsGame.toggle()
    }

    GlobalShortcut {
        appid: "quickshell"
        name: "dock"
        onPressed: if (dockLoader.item) dockLoader.item.toggle()
    }
}
