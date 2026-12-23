pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "root:/services"

Singleton {
    id: root

    readonly property bool sfxEnabled: adapter.sfxEnabled
    readonly property real sfxVolume: Math.max(0, Math.min(1, adapter.sfxVolume))
    readonly property string notifySound: adapter.notifySound
    readonly property string language: adapter.language
    readonly property string fontDisplay: adapter.fontDisplay
    readonly property string design: adapter.design === undefined ? "native" : adapter.design
    readonly property bool apple: root.design === "apple"
    readonly property bool liquid: true
    readonly property bool islandMorph: adapter.islandMorph === undefined ? true : adapter.islandMorph
    readonly property string weatherPlace: adapter.weatherPlace
    readonly property bool weatherEnabled:
        adapter.weatherEnabled === undefined ? true : adapter.weatherEnabled
    readonly property int weatherEveryMin:
        adapter.weatherEveryMin === undefined ? 60 : adapter.weatherEveryMin
    readonly property string barPosition: adapter.barPosition
    readonly property bool shotSave: adapter.shotSave === undefined ? true : adapter.shotSave
    readonly property string wallTransition: adapter.wallTransition || "pour"
    onShotSaveChanged: root.syncShot()
    onLoadedChanged: if (root.loaded) { root.syncShot(); root.syncPhysics(); root.syncRunes(); }
    readonly property bool liveWall: adapter.liveWall === true
    readonly property bool windowPhysics: adapter.windowPhysics === undefined ? true : adapter.windowPhysics
    onWindowPhysicsChanged: root.syncPhysics()
    function syncPhysics() {
        Quickshell.execDetached(["sh", "-c",
            'd="$HOME/.config/rosa"; mkdir -p "$d" && printf %s "$1" > "$d/physics"',
            "sh", root.windowPhysics ? "1" : "0"]);
    }
    readonly property bool runes: adapter.runes === undefined ? true : adapter.runes
    readonly property bool phoneCalls: adapter.phoneCalls === undefined ? true : adapter.phoneCalls
    readonly property bool phoneCodes: adapter.phoneCodes === undefined ? true : adapter.phoneCodes
    readonly property bool phoneLock: adapter.phoneLock === undefined ? true : adapter.phoneLock
    readonly property string mascot: adapter.mascot === undefined ? "turns" : adapter.mascot
    readonly property bool sunLight: adapter.sunLight === undefined ? true : adapter.sunLight
    readonly property bool warmEvening: adapter.warmEvening === undefined ? true : adapter.warmEvening
    readonly property bool cursorLight: adapter.cursorLight === undefined ? true : adapter.cursorLight
    readonly property bool shareVeil: adapter.shareVeil === undefined ? true : adapter.shareVeil
    readonly property bool rescue: adapter.rescue === undefined ? true : adapter.rescue
    readonly property bool teasers: adapter.teasers === undefined ? true : adapter.teasers
    readonly property bool callHush: adapter.callHush === undefined ? true : adapter.callHush
    readonly property bool earsPause: adapter.earsPause === undefined ? true : adapter.earsPause
    readonly property bool cleanLinks: adapter.cleanLinks === undefined ? true : adapter.cleanLinks
    readonly property bool beads: adapter.beads === undefined ? true : adapter.beads
    readonly property bool fileFlow: adapter.fileFlow === undefined ? true : adapter.fileFlow
    readonly property string glow: adapter.glow === undefined ? "auto" : adapter.glow
    readonly property bool quietLight: adapter.quietLight === undefined ? true : adapter.quietLight
    readonly property var quietApps: adapter.quietApps || []
    readonly property bool timeThread: adapter.timeThread === undefined ? true : adapter.timeThread
    readonly property bool beacon: adapter.beacon === undefined ? true : adapter.beacon
    readonly property bool windowLight: adapter.windowLight === undefined ? true : adapter.windowLight
    readonly property bool workLight: adapter.workLight === undefined ? true : adapter.workLight
    readonly property bool dawn: adapter.dawn === undefined ? true : adapter.dawn
    readonly property bool glassWeather: adapter.glassWeather === undefined ? true : adapter.glassWeather
    readonly property bool prism: adapter.prism === undefined ? true : adapter.prism
    readonly property bool caustic: adapter.caustic === undefined ? true : adapter.caustic
    readonly property bool seen: adapter.seen === undefined ? false : adapter.seen
    readonly property string dawnDay: adapter.dawnDay || ""
    readonly property bool undoClose: adapter.undoClose === undefined ? true : adapter.undoClose
    onRunesChanged: root.syncRunes()
    function syncRunes() {
        Quickshell.execDetached(["sh", "-c",
            'd="$HOME/.config/rosa"; mkdir -p "$d" && printf %s "$1" > "$d/runes"',
            "sh", root.runes ? "1" : "0"]);
    }
    function syncShot() {
        Quickshell.execDetached(["sh", "-c",
            'd="${XDG_STATE_HOME:-$HOME/.local/state}/f"; mkdir -p "$d" && printf %s "$1" > "$d/shot-save"',
            "sh", root.shotSave ? "1" : "0"]);
    }
    readonly property string osdStyle: adapter.osdStyle
    readonly property bool barAtTop: adapter.barPosition !== "bottom"

    readonly property real uiScale: adapter.uiScale === undefined ? 1.0 : adapter.uiScale
    readonly property var monitorScales: adapter.monitorScales
    readonly property int cornerRadius:
        adapter.cornerRadius === undefined ? 12 : adapter.cornerRadius

    readonly property bool widgetsEnabled: adapter.widgetsEnabled
    readonly property bool quickActionsEnabled: adapter.quickActionsEnabled
    readonly property bool drawEnabled: adapter.drawEnabled
    readonly property bool wellbeingEnabled: adapter.wellbeingEnabled
    readonly property bool polkitEnabled: adapter.polkitEnabled
    readonly property bool dockEnabled: adapter.dockEnabled
    readonly property bool serezhaMode: adapter.serezhaMode

    readonly property bool guideSeen: adapter.guideSeen
    readonly property bool greetingEnabled: adapter.greetingEnabled
    readonly property bool idleEnabled: adapter.idleEnabled
    readonly property int idleLockSec: adapter.idleLockSec
    readonly property int idleScreenOffSec: adapter.idleScreenOffSec
    readonly property int idleDimLeadSec:
        adapter.idleDimLeadSec === undefined ? 45 : adapter.idleDimLeadSec

    readonly property string timerSound: adapter.timerSound
    readonly property real timerVolume: Math.max(0, Math.min(1, adapter.timerVolume))
    readonly property bool timerLoop: adapter.timerLoop
    readonly property int timerRingSec: adapter.timerRingSec
    readonly property bool timerTicking: adapter.timerTicking
    readonly property int timerTickSec: adapter.timerTickSec
    readonly property bool timerHalfway: adapter.timerHalfway
    readonly property bool timerNotify: adapter.timerNotify
    readonly property int timerSnoozeSec: adapter.timerSnoozeSec
    readonly property string timerCommand: adapter.timerCommand

    readonly property bool loaded: view.loaded

    function set(key, value) {
        if (adapter[key] === value)
            return;
        adapter[key] = value;
        view.writeAdapter();
    }

    function toggle(key) {
        root.set(key, !adapter[key]);
    }

    FileView {
        id: view

        property bool loaded: false

        path: Quickshell.statePath("config.json")
        watchChanges: true
        onFileChanged: view.reload()
        onLoaded: view.loaded = true
        onLoadFailed: (error) => {
            if (error === FileViewError.FileNotFound) {
                view.writeAdapter();
                view.loaded = true;
            }
        }

        JsonAdapter {
            id: adapter

            property bool sfxEnabled: true
            property real sfxVolume: 0.55
            property string notifySound: "Sine"
            property bool windowPhysics: true
            property bool runes: true
            property bool undoClose: true
            property bool callHush: true
            property bool rescue: true
            property bool teasers: true
            property bool shareVeil: true
            property bool earsPause: true
            property bool cleanLinks: true
            property bool beads: true
            property bool fileFlow: true
            property string glow: "auto"
            property bool quietLight: true
            property var quietApps: []
            property bool timeThread: true
            property bool beacon: true
            property bool windowLight: true
            property bool workLight: true
            property bool dawn: true
            property bool glassWeather: true
            property bool prism: true
            property bool caustic: true
            property bool seen: false
            property string dawnDay: ""
            property string mascot: "turns"
            property bool sunLight: true
            property bool cursorLight: true
            property bool warmEvening: true
            property bool phoneCalls: true
            property bool phoneCodes: true
            property bool phoneLock: true
            property bool liveWall: false
            property string language: "en"
            property string fontDisplay: "Adwaita Sans"
            property string design: "native"
            property bool islandMorph: true
            property string weatherPlace: ""
            property bool weatherEnabled: true
            property bool shotSave: true
            property string wallTransition: "pour"
            property int weatherEveryMin: 60
            property string barPosition: "top"
            property string osdStyle: "island"

            property real uiScale: 1.0
            property var monitorScales: ({})

            property int cornerRadius: 12

            property bool widgetsEnabled: true
            property bool quickActionsEnabled: true
            property bool drawEnabled: true
            property bool wellbeingEnabled: true
            property bool polkitEnabled: true
            property bool dockEnabled: true

            property bool serezhaMode: false

            property bool guideSeen: false
            property bool greetingEnabled: true

            property bool idleEnabled: true
            property int idleLockSec: 3000
            property int idleScreenOffSec: 3300
            property int idleDimLeadSec: 45

            property string timerSound: "chime"
            property real timerVolume: 0.8
            property bool timerLoop: true
            property int timerRingSec: 120
            property bool timerTicking: true
            property int timerTickSec: 5
            property bool timerHalfway: false
            property bool timerNotify: true
            property int timerSnoozeSec: 300
            property string timerCommand: ""
        }
    }
}
