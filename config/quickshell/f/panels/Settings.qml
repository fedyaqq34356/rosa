import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property bool shown: false
    readonly property var reapWindows: [win]
    property var screenOverride: null

    property int page: 0
    property bool goingDown: true

    WeatherHold { active: root.shown }

    function toggle() { root.shown = !root.shown; }
    function close()  { root.shown = false; }
    function open(id) {
        const i = root.pages.findIndex(p => p.id === id);
        if (i >= 0)
            root.go(i);
        root.shown = true;
    }

    function go(i) {
        i = Math.max(0, Math.min(root.pages.length - 1, i));
        if (i === root.page)
            return;
        root.goingDown = i > root.page;
        root.page = i;
        Sfx.tapAlt();
    }

    function jump(name) {
        root.close();
        Quickshell.execDetached(["sh", "-c",
            "sleep 0.28; exec hyprdo dispatch global quickshell:" + name]);
    }

    Connections {
        target: LoginTheme
        function onPreviewOpened() { root.close(); }
    }

    onShownChanged: {
        Sfx.panel(root.shown);
        if (root.shown)
            Hyprland.refreshMonitors();
    }

    readonly property var pages: [
        { id: "look",    glyph: "󰸌", title: I18n.t("set.secLook"),    hue: Colors.accent,    comp: pLook },
        { id: "login",   glyph: "󰍂", title: I18n.t("set.secLogin"),   hue: Colors.accentAlt, comp: pLogin },
        { id: "desk",    glyph: "󰇄", title: I18n.t("set.secDesk"),    hue: Colors.accentAlt, comp: pDesk },
        { id: "sound",   glyph: "󰕾", title: I18n.t("set.secSound"),   hue: Colors.good,      comp: pSound },
        { id: "screens", glyph: "󰍹", title: I18n.t("set.secScreens"), hue: Colors.warn,      comp: pScreens },
        { id: "net",     glyph: "󰖩", title: I18n.t("set.secNet"),     hue: Colors.accent,    comp: pNet },
        { id: "keys",    glyph: "󰌌", title: I18n.t("set.secKeys"),    hue: Colors.accentAlt, comp: pKeys },
        { id: "modes",   glyph: "󰔡", title: I18n.t("set.secModes"),   hue: Colors.good,      comp: pModes },
        { id: "system",  glyph: "󰍛", title: I18n.t("set.secSystem"),  hue: Colors.warn,      comp: pSystem },
        { id: "updates", glyph: "󰚰", title: I18n.t("set.secUpdates"), hue: Colors.accent,    comp: pUpdates }
    ]
    readonly property var cur: root.pages[root.page]

    HyprlandFocusGrab {
        active: root.shown && !root.screenOverride
        windows: [win]
        onCleared: root.close()
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-settings"
        WlrLayershell.layer: WlrLayer.Overlay

        screen: root.screenOverride || Focus.screen
        visible: root.shown || drip.living
        focusable: !root.screenOverride

        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"

        IsleScrim {
            anchors.fill: parent
            opacity: root.shown ? 0.26 : 0
            Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }

            MouseArea {
                anchors.fill: parent
                onClicked: root.close()
            }
        }

        IsleDrip {
            id: drip
            anchors.fill: parent
            open: root.shown
            cardW: 900
            cardH: 600
            radius: 34
            glow: root.cur.hue

            PhaseHold { active: root.shown; slow: true }

            MouseArea { anchors.fill: parent }

            FocusScope {
                anchors.fill: parent
                focus: root.shown

                Keys.onPressed: (ev) => {
                    if (ev.key === Qt.Key_Escape) {
                        root.close();
                    } else if (ev.key === Qt.Key_Down || (ev.key === Qt.Key_Tab && !(ev.modifiers & Qt.ShiftModifier))) {
                        root.go(root.page + 1);
                    } else if (ev.key === Qt.Key_Up || ev.key === Qt.Key_Backtab) {
                        root.go(root.page - 1);
                    } else if (ev.key >= Qt.Key_1 && ev.key <= Qt.Key_9) {
                        root.go(ev.key - Qt.Key_1);
                    } else {
                        return;
                    }
                    ev.accepted = true;
                }

                Item {
                    id: rail

                    x: 0
                    y: 0
                    width: 236
                    height: parent.height

                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.topMargin: 28
                        anchors.bottomMargin: 28
                        width: 1
                        color: Colors.alpha(Colors.outline, 0.14)
                    }

                    Column {
                        x: 26
                        y: 28
                        spacing: 2

                        Text {
                            text: "rosa"
                            color: Colors.fg
                            font.family: Fonts.display
                            font.pixelSize: Fonts.bigger
                            font.weight: Font.DemiBold
                            font.letterSpacing: -0.5
                        }

                        Text {
                            text: I18n.t("set.title") + (Prefs.wellbeingEnabled ? "  ·  " + Wellbeing.human(Wellbeing.total) : "")
                            color: Colors.fgDim
                            opacity: 0.55
                            font.family: Fonts.mono
                            font.features: Fonts.nums
                            font.pixelSize: Fonts.tiny
                        }
                    }

                    Item {
                        id: list

                        readonly property real itemH: 42
                        readonly property real gap: 4

                        x: 14
                        y: 104
                        width: rail.width - 28
                        height: root.pages.length * (itemH + gap)

                        readonly property real targetTop: root.page * (itemH + gap)
                        property real topEdge: list.targetTop
                        property real botEdge: list.targetTop + list.itemH
                        Behavior on topEdge { NumberAnimation { duration: root.goingDown ? 470 : 250; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }
                        Behavior on botEdge { NumberAnimation { duration: root.goingDown ? 250 : 470; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }

                        property color hue: root.cur.hue
                        Behavior on hue { ColorAnimation { duration: 420; easing.type: Easing.InOutCubic } }

                        readonly property real stretch: Math.max(0, (list.botEdge - list.topEdge) / list.itemH - 1)

                        BlackGlass {
                            x: 3 * list.stretch
                            y: list.topEdge
                            width: list.width - 6 * list.stretch
                            height: list.botEdge - list.topEdge
                            rad: 15
                            tint: list.hue
                            lampK: 1
                            lamp: Qt.vector4d(30, height / 2, 10, 1)
                            bead: Qt.vector4d(width / 2, height / 2, width / 2 - 5, height / 2 - 5)
                        }

                        Repeater {
                            model: root.pages

                            Item {
                                id: item
                                required property var modelData
                                required property int index
                                readonly property bool on: index === root.page

                                y: index * (list.itemH + list.gap)
                                width: list.width
                                height: list.itemH

                                Plate {
                                    anchors.fill: parent
                                    radius: 15
                                    color: Colors.alpha(Colors.fgDim, ih.hovered && !item.on ? 0.06 : 0)
                                    Behavior on color { ColorAnimation { duration: Motion.fast } }
                                }

                                HoverHandler { id: ih; cursorShape: Qt.PointingHandCursor }
                                TapHandler { onTapped: root.go(item.index) }

                                Text {
                                    id: ig
                                    x: 22
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: item.modelData.glyph
                                    color: item.on ? list.hue : Colors.fgDim
                                    opacity: item.on ? 1 : 0.6
                                    scale: item.on ? 1.12 : 1
                                    font.family: Fonts.glyph
                                    font.pixelSize: Fonts.medium
                                    Behavior on scale { NumberAnimation { duration: 380; easing.type: Easing.OutBack; easing.overshoot: 2.4 } }
                                    Behavior on opacity { NumberAnimation { duration: Motion.base } }
                                }

                                Text {
                                    anchors.left: ig.right
                                    anchors.leftMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: item.modelData.title
                                    color: item.on ? Colors.fg : Colors.fgDim
                                    opacity: item.on ? 1 : 0.7
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.headingSize
                                    font.weight: item.on ? Font.DemiBold : Font.Normal
                                    transform: Translate { x: item.on ? 3 : (ih.hovered ? 2 : 0); Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutCubic } } }
                                    Behavior on opacity { NumberAnimation { duration: Motion.base } }
                                }

                                Text {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: item.index + 1
                                    color: Colors.fgDim
                                    opacity: ih.hovered || item.on ? 0.4 : 0
                                    font.family: Fonts.mono
                                    font.pixelSize: Fonts.tiny
                                    Behavior on opacity { NumberAnimation { duration: Motion.base } }
                                }
                            }
                        }
                    }
                }

                Item {
                    id: stage

                    x: rail.width + 34
                    y: 26
                    width: parent.width - rail.width - 34 - 30
                    height: parent.height - 26

                    LiquidText {
                        id: title
                        y: 4
                        text: root.cur.title
                        color: Colors.fg
                        family: Fonts.display
                        pixelSize: Fonts.huge
                        weight: Font.DemiBold
                        rollDuration: 380
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: 6
                        spacing: 8

                        IconButton {
                            glyph: "󰋖"
                            tip: I18n.t("set.guide")
                            tint: Colors.accentAlt
                            onActivated: root.jump("guide")
                        }

                        IconButton {
                            glyph: "󰅖"
                            tip: I18n.t("act.close")
                            tint: Colors.fgDim
                            onActivated: root.close()
                        }
                    }

                    Item {
                        id: pagesHost
                        y: 74
                        width: parent.width
                        height: parent.height - 74

                        Repeater {
                            model: root.pages

                            Item {
                                id: slot
                                required property var modelData
                                required property int index

                                readonly property bool here: index === root.page
                                readonly property bool alive: here || opacity > 0.01

                                width: pagesHost.width
                                height: pagesHost.height
                                opacity: here ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: slot.here ? 280 : 150; easing.type: Easing.OutCubic } }

                                property real shift: here ? 0 : (index < root.page ? -26 : 26)
                                Behavior on shift { NumberAnimation { duration: 460; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }
                                transform: Translate { y: slot.shift }

                                Loader {
                                    anchors.fill: parent
                                    active: slot.alive
                                    asynchronous: false
                                    sourceComponent: slot.modelData.comp
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: pLook

        SettingsPage {
            SettingsSection {
                order: 0
                width: parent.width
                glyph: "󰏘"
                title: I18n.t("set.secTheme")

                SettingsChoice {
                    width: parent.width
                    label: I18n.t("set.design")
                    current: Prefs.design
                    options: [
                        { value: "native", label: I18n.t("set.designNative") },
                        { value: "apple", label: I18n.t("set.designApple") }
                    ]
                    onPicked: (value) => Prefs.set("design", value)
                }

                SettingsChoice {
                    width: parent.width
                    label: I18n.t("set.font")
                    current: Prefs.fontDisplay
                    options: Fonts.displayChoices
                    onPicked: (value) => Prefs.set("fontDisplay", value)
                }

                SettingsChoice {
                    width: parent.width
                    label: I18n.t("set.mascot")
                    current: Prefs.mascot
                    options: [
                        { value: "turns", label: I18n.t("set.mascotTurns") },
                        { value: "thea", label: I18n.t("set.mascotThea") },
                        { value: "crab", label: I18n.t("set.mascotCrab") }
                    ]
                    onPicked: (value) => Prefs.set("mascot", value)
                }

                SettingsChoice {
                    width: parent.width
                    label: I18n.t("set.language")
                    current: Prefs.language
                    options: [
                        { value: "en", label: "english" },
                        { value: "ru", label: "русский" }
                    ]
                    onPicked: (value) => Prefs.set("language", value)
                }
            }

            SettingsSection {
                order: 1
                width: parent.width
                glyph: "󰕰"
                title: I18n.t("set.secPanel")

                SettingsChoice {
                    width: parent.width
                    label: I18n.t("set.barPosition")
                    current: Prefs.barPosition
                    options: [
                        { value: "top", label: I18n.t("set.barTop") },
                        { value: "bottom", label: I18n.t("set.barBottom") }
                    ]
                    onPicked: (value) => Prefs.set("barPosition", value)
                }

                SettingsToggle {
                    width: parent.width
                    title: I18n.t("set.morph")
                    hint: I18n.t("set.morphHint")
                    checked: Prefs.islandMorph
                    onToggled: (value) => Prefs.set("islandMorph", value)
                }

                SettingsChoice {
                    width: parent.width
                    label: I18n.t("set.osd")
                    current: Prefs.osdStyle
                    options: [
                        { value: "island", label: I18n.t("set.osdIsland") },
                        { value: "panel", label: I18n.t("set.osdPanel") }
                    ]
                    onPicked: (value) => Prefs.set("osdStyle", value)
                }

                SettingsLink {
                    width: parent.width
                    glyph: "󰍜"
                    title: I18n.t("set.lnBar")
                    hint: I18n.t("set.lnBarHint")
                    tint: Colors.accent
                    onActivated: root.jump("barBuilder")
                }

                SettingsLink {
                    width: parent.width
                    glyph: "󰻂"
                    title: I18n.t("set.lnIsland")
                    hint: I18n.t("set.lnIslandHint")
                    tint: Colors.accentAlt
                    onActivated: root.jump("island")
                }
            }

            SettingsSection {
                order: 2
                width: parent.width
                glyph: "󰸉"
                title: I18n.t("set.secWall")

                SettingsChoice {
                    width: parent.width
                    label: I18n.t("set.wallTransition")
                    current: Prefs.wallTransition
                    options: [
                        { value: "pour", label: I18n.t("set.wtPour") },
                        { value: "ink", label: I18n.t("set.wtInk") },
                        { value: "colonies", label: I18n.t("set.wtColonies") },
                        { value: "hex", label: I18n.t("set.wtHex") },
                        { value: "ripple", label: I18n.t("set.wtRipple") },
                        { value: "random", label: I18n.t("set.wtRandom") }
                    ]
                    onPicked: (value) => Prefs.set("wallTransition", value)
                }

                SettingsLink {
                    width: parent.width
                    glyph: "󰋩"
                    title: I18n.t("set.lnWalls")
                    hint: I18n.t("set.lnWallsHint")
                    onActivated: root.jump("wallpapers")
                }
            }
        }
    }

    Component {
        id: pLogin

        SettingsPage {
            Component.onCompleted: LoginTheme.refresh()

            SettingsSection {
                order: 0
                width: parent.width
                glyph: "󰌾"
                title: I18n.t("set.secLogin")

                Text {
                    width: parent.width
                    visible: !LoginTheme.ready
                    text: I18n.t("set.loginMissing")
                    color: Colors.warn
                    wrapMode: Text.WordWrap
                    font.family: Fonts.mono
                    font.pixelSize: Fonts.small
                }

                SettingsToggle {
                    width: parent.width
                    title: I18n.t("set.loginRotate")
                    hint: I18n.t("set.loginRotateHint")
                    checked: LoginTheme.rotate
                    onToggled: (value) => LoginTheme.setRotate(value)
                }

                Item {
                    width: parent.width
                    height: LoginTheme.rotate ? orderRow.implicitHeight : 0
                    visible: height > 0.5
                    opacity: LoginTheme.rotate ? 1 : 0
                    clip: true
                    Behavior on height { NumberAnimation { duration: 380; easing.type: Easing.InOutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.InOutCubic } }

                    SettingsChoice {
                        id: orderRow
                        width: parent.width
                        label: I18n.t("set.loginOrder")
                        current: LoginTheme.mode
                        options: [
                            { value: "cycle", label: I18n.t("set.loginCycle") },
                            { value: "random", label: I18n.t("set.loginRandom") }
                        ]
                        onPicked: (value) => LoginTheme.setMode(value)
                    }
                }

                Text {
                    width: parent.width
                    visible: LoginTheme.current !== ""
                    text: I18n.t("set.loginNext") + "  ·  " + LoginTheme.label(LoginTheme.current)
                    color: Colors.fgDim
                    opacity: 0.6
                    elide: Text.ElideRight
                    font.family: Fonts.mono
                    font.pixelSize: Fonts.tiny
                }
            }

            SettingsSection {
                order: 1
                width: parent.width
                glyph: "󰋩"
                title: LoginTheme.rotate
                    ? I18n.t("set.loginPool") + "  " + LoginTheme.pool.filter((t) => LoginTheme.installed.indexOf(t) >= 0).length
                    : I18n.t("set.loginOne")

                Flow {
                    id: grid

                    readonly property int cols: width > 560 ? 3 : 2
                    readonly property real cell: (width - spacing * (cols - 1)) / cols

                    width: parent.width
                    spacing: 14

                    Repeater {
                        model: LoginTheme.installed

                        LoginTile {
                            required property string modelData
                            theme: modelData
                            rotate: LoginTheme.rotate
                            width: grid.cell
                        }
                    }
                }

                Text {
                    width: parent.width
                    text: I18n.t("set.loginTip")
                    color: Colors.fgDim
                    opacity: 0.45
                    wrapMode: Text.WordWrap
                    font.family: Fonts.mono
                    font.pixelSize: Fonts.tiny
                }
            }
        }
    }

    Component {
        id: pDesk

        SettingsPage {
            SettingsSection {
                order: 0
                width: parent.width
                glyph: "󰇄"
                title: I18n.t("set.secDesk")

                Repeater {
                    model: [
                        { key: "widgetsEnabled",      title: I18n.t("set.widgets"),  hint: I18n.t("set.widgetsHint") },
                        { key: "dockEnabled",         title: I18n.t("set.dock"),     hint: I18n.t("set.dockHint") },
                        { key: "quickActionsEnabled", title: I18n.t("set.quick"),    hint: I18n.t("set.quickHint") },
                        { key: "drawEnabled",         title: I18n.t("set.draw"),     hint: I18n.t("set.drawHint") },
                        { key: "greetingEnabled",     title: I18n.t("set.greeting"), hint: I18n.t("set.greetingHint") },
                        { key: "windowPhysics",       title: I18n.t("set.physics"),  hint: I18n.t("set.physicsHint") },
                        { key: "runes",               title: I18n.t("set.runes"),    hint: I18n.t("set.runesHint") },
                        { key: "sunLight",            title: I18n.t("set.sunLight"), hint: I18n.t("set.sunLightHint") },
                        { key: "cursorLight",         title: I18n.t("set.cursorLight"), hint: I18n.t("set.cursorLightHint") },
                        { key: "warmEvening",         title: I18n.t("set.warmEvening"), hint: I18n.t("set.warmEveningHint") },
                        { key: "undoClose",           title: I18n.t("set.undoClose"), hint: I18n.t("set.undoCloseHint") },
                        { key: "shareVeil", title: I18n.t("set.shareVeil"), hint: I18n.t("set.shareVeilHint") },
                        { key: "rescue", title: I18n.t("set.rescue"), hint: I18n.t("set.rescueHint") },
                        { key: "teasers", title: I18n.t("set.teasers"), hint: I18n.t("set.teasersHint") },
                        { key: "callHush", title: I18n.t("set.callHush"), hint: I18n.t("set.callHushHint") },
                        { key: "earsPause", title: I18n.t("set.earsPause"), hint: I18n.t("set.earsPauseHint") },
                        { key: "cleanLinks", title: I18n.t("set.cleanLinks"), hint: I18n.t("set.cleanLinksHint") },
                        { key: "beads", title: I18n.t("set.beads"), hint: I18n.t("set.beadsHint") },
                        { key: "fileFlow", title: I18n.t("set.fileFlow"), hint: I18n.t("set.fileFlowHint") },
                        { key: "phoneCalls", title: I18n.t("set.phoneCalls"), hint: I18n.t("set.phoneCallsHint") },
                        { key: "phoneCodes", title: I18n.t("set.phoneCodes"), hint: I18n.t("set.phoneCodesHint") },
                        { key: "phoneLock", title: I18n.t("set.phoneLock"), hint: I18n.t("set.phoneLockHint") },
                        { key: "liveWall",            title: I18n.t("set.liveWall"), hint: I18n.t("set.liveWallHint") }
                    ]

                    SettingsToggle {
                        required property var modelData
                        width: parent.width
                        title: modelData.title
                        hint: modelData.hint
                        checked: Prefs[modelData.key]
                        onToggled: (value) => Prefs.set(modelData.key, value)
                    }
                }
            }

            SettingsSection {
                order: 1
                width: parent.width
                glyph: "󰛨"
                title: I18n.t("light.title")

                SettingsChoice {
                    width: parent.width
                    label: I18n.t("light.budget")
                    options: [{ value: "auto", label: I18n.t("light.auto") }, { value: "full", label: I18n.t("light.full") }, { value: "calm", label: I18n.t("light.calm") }]
                    current: Prefs.glow
                    onPicked: (value) => Prefs.set("glow", value)
                }
                Repeater {
                    model: ["quietLight", "timeThread", "beacon", "windowLight", "workLight", "dawn", "prism", "caustic", "glassWeather"]
                    SettingsToggle {
                        required property string modelData
                        width: parent.width
                        title: I18n.t("light." + modelData)
                        hint: I18n.t("light." + modelData + "Hint")
                        checked: Prefs[modelData]
                        onToggled: (value) => Prefs.set(modelData, value)
                    }
                }
            }

            SettingsSection {
                order: 2
                width: parent.width
                glyph: "󰐕"
                title: I18n.t("set.secArrange")

                SettingsLink {
                    width: parent.width
                    glyph: "󰙀"
                    title: I18n.t("set.lnDesk")
                    hint: "Super+Shift+W"
                    tint: Colors.accentAlt
                    onActivated: root.jump("deskEdit")
                }
            }
        }
    }

    Component {
        id: pSound

        SettingsPage {
            SettingsSection {
                order: 0
                width: parent.width
                glyph: "󰕾"
                title: I18n.t("set.secUi")

                SettingsToggle {
                    width: parent.width
                    title: I18n.t("set.sfx")
                    hint: I18n.t("set.sfxHint")
                    checked: Prefs.sfxEnabled
                    onToggled: (value) => Prefs.set("sfxEnabled", value)
                }

                Column {
                    width: parent.width
                    spacing: 10
                    opacity: Prefs.sfxEnabled ? 1 : 0.35
                    Behavior on opacity { NumberAnimation { duration: Motion.base } }

                    Item {
                        width: parent.width
                        height: vl.implicitHeight

                        Text {
                            id: vl
                            text: I18n.t("set.volume")
                            color: Colors.fgDim
                            opacity: 0.7
                            font.family: Fonts.mono
                            font.pixelSize: Fonts.small
                        }

                        Text {
                            anchors.right: parent.right
                            text: Math.round(Prefs.sfxVolume * 100) + "%"
                            color: Colors.fg
                            font.family: Fonts.mono
                            font.features: Fonts.nums
                            font.pixelSize: Fonts.small
                        }
                    }

                    Slider {
                        width: parent.width
                        tint: Colors.good
                        value: Prefs.sfxVolume
                        onMoved: (value) => Prefs.set("sfxVolume", value)
                    }
                }

                SettingsChoice {
                    width: parent.width
                    label: I18n.t("set.tone")
                    current: Prefs.notifySound
                    options: [
                        { value: "Dew", label: "dew" },
                        { value: "Glass", label: "glass" },
                        { value: "Pebble", label: "pebble" },
                        { value: "Bloom", label: "bloom" },
                        { value: "Hush", label: "hush" },
                        { value: "Sine", label: "sine" },
                        { value: "Botanica", label: "botanica" },
                        { value: "Progress", label: "progress" }
                    ]
                    onPicked: (value) => {
                        Prefs.set("notifySound", value);
                        Sfx.notify();
                    }
                }
            }

            SettingsSection {
                order: 1
                width: parent.width
                glyph: "󰓃"
                title: I18n.t("set.secDevices")

                SettingsLink {
                    width: parent.width
                    glyph: "󰕾"
                    title: I18n.t("set.lnMixer")
                    hint: I18n.t("set.lnMixerHint")
                    tint: Colors.good
                    onActivated: root.jump("audioPanel")
                }

                SettingsLink {
                    width: parent.width
                    glyph: "󰺢"
                    title: I18n.t("set.lnEq")
                    hint: I18n.t("set.lnEqHint")
                    tint: Colors.accentAlt
                    onActivated: root.jump("eq")
                }
            }
        }
    }

    Component {
        id: pScreens

        SettingsPage {
            SettingsSection {
                order: 0
                width: parent.width
                glyph: "󰍹"
                title: I18n.t("set.secLayout")

                Item {
                    id: map
                    width: parent.width
                    height: 190

                    readonly property var mons: Hyprland.monitors.values
                    function info(m) {
                        const o = m.lastIpcObject || {};
                        const s = o.scale || m.scale || 1;
                        const t = (o.transform || 0) % 2 === 1;
                        const pw = o.width || m.width || 1920;
                        const ph = o.height || m.height || 1080;
                        return {
                            x: o.x !== undefined ? o.x : (m.x || 0),
                            y: o.y !== undefined ? o.y : (m.y || 0),
                            w: (t ? ph : pw) / s,
                            h: (t ? pw : ph) / s,
                            pw: pw, ph: ph, s: s,
                            hz: o.refreshRate ? Math.round(o.refreshRate) : 0
                        };
                    }
                    readonly property var box: {
                        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
                        for (const m of map.mons) {
                            if (m.name === "QSHOT")
                                continue;
                            const i = map.info(m);
                            x0 = Math.min(x0, i.x); y0 = Math.min(y0, i.y);
                            x1 = Math.max(x1, i.x + i.w); y1 = Math.max(y1, i.y + i.h);
                        }
                        if (x0 > x1)
                            return { x: 0, y: 0, w: 1920, h: 1080 };
                        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
                    }
                    readonly property real k: Math.min((map.width - 20) / map.box.w, (map.height - 20) / map.box.h)
                    readonly property real ox: (map.width - map.box.w * map.k) / 2
                    readonly property real oy: (map.height - map.box.h * map.k) / 2

                    Repeater {
                        model: map.mons.filter(m => m.name !== "QSHOT")

                        Plate {
                            id: mon
                            required property var modelData
                            required property int index
                            readonly property var i: map.info(modelData)
                            readonly property bool here: Hyprland.focusedMonitor && Hyprland.focusedMonitor.name === modelData.name

                            x: map.ox + (i.x - map.box.x) * map.k + 3
                            y: map.oy + (i.y - map.box.y) * map.k + 3
                            width: i.w * map.k - 6
                            height: i.h * map.k - 6
                            radius: 12
                            color: Colors.alpha(mon.here ? Colors.warn : Colors.fgDim, mon.here ? 0.16 : 0.07)
                            border.width: 1
                            border.color: Colors.alpha(mon.here ? Colors.warn : Colors.outline, mon.here ? 0.5 : 0.2)

                            opacity: 0
                            scale: 0.92
                            Component.onCompleted: pop.start()
                            ParallelAnimation {
                                id: pop
                                SequentialAnimation {
                                    PauseAnimation { duration: 160 + mon.index * 70 }
                                    ParallelAnimation {
                                        NumberAnimation { target: mon; property: "opacity"; to: 1; duration: 300 }
                                        NumberAnimation { target: mon; property: "scale"; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
                                    }
                                }
                            }

                            Column {
                                anchors.centerIn: parent
                                spacing: 2

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: mon.modelData.name
                                    color: mon.here ? Colors.warn : Colors.fg
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.medium
                                    font.weight: Font.DemiBold
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: mon.i.pw + "×" + mon.i.ph + (mon.i.hz ? "  " + mon.i.hz + "hz" : "")
                                          + (mon.i.s !== 1 ? "  ×" + mon.i.s : "")
                                    color: Colors.fgDim
                                    opacity: 0.6
                                    font.family: Fonts.mono
                                    font.features: Fonts.nums
                                    font.pixelSize: Fonts.tiny
                                }
                            }
                        }
                    }
                }

                SettingsLink {
                    width: parent.width
                    glyph: "󰍺"
                    title: I18n.t("set.lnLayout")
                    hint: "Super+Ctrl+D"
                    tint: Colors.warn
                    onActivated: root.jump("displays")
                }
            }
        }
    }

    Component {
        id: pNet

        SettingsPage {
            SettingsSection {
                order: 0
                width: parent.width
                glyph: "󰖩"
                title: I18n.t("set.secLinks")

                SettingsToggle {
                    width: parent.width
                    title: "Wi-Fi"
                    hint: Network.wired ? I18n.t("set.wired") + "  " + Network.wiredName
                        : Network.connected ? Network.ssid + "  " + Network.strength + "%"
                        : I18n.t("set.offline")
                    checked: Network.radio
                    onToggled: (value) => { if (value !== Network.radio) Network.toggleRadio(); }
                }

                SettingsToggle {
                    width: parent.width
                    title: "Bluetooth"
                    hint: !Bt.present ? I18n.t("set.btAbsent")
                        : Bt.primary ? Bt.label(Bt.primary)
                        : I18n.t("set.btNone")
                    checked: Bt.powered
                    onToggled: (value) => Bt.setPowered(value)
                }
            }

            SettingsSection {
                order: 1
                width: parent.width
                glyph: "󰒍"
                title: I18n.t("set.secMore")

                SettingsLink {
                    width: parent.width
                    glyph: "󰤨"
                    title: I18n.t("set.lnWifi")
                    hint: I18n.t("set.lnWifiHint")
                    onActivated: root.jump("wifi")
                }

                SettingsLink {
                    width: parent.width
                    glyph: "󰂯"
                    title: I18n.t("set.lnBt")
                    hint: I18n.t("set.lnBtHint")
                    value: Bt.connectedCount > 0 ? String(Bt.connectedCount) : ""
                    tint: Colors.accentAlt
                    onActivated: root.jump("bluetooth")
                }

                SettingsLink {
                    width: parent.width
                    glyph: "󰓅"
                    title: I18n.t("set.lnSpeed")
                    hint: "Super+Ctrl+S"
                    tint: Colors.good
                    onActivated: root.jump("speed")
                }
            }
        }
    }

    Component {
        id: pKeys

        SettingsPage {
            SettingsSection {
                order: 0
                width: parent.width
                glyph: "󰌌"
                title: I18n.t("set.secKeys")

                SettingsLink {
                    width: parent.width
                    glyph: "󰌌"
                    title: I18n.t("set.lnKeys")
                    hint: I18n.t("set.lnKeysHint")
                    tint: Colors.accentAlt
                    onActivated: root.jump("keys")
                }

                SettingsLink {
                    width: parent.width
                    glyph: "󰋖"
                    title: I18n.t("set.guide")
                    hint: I18n.t("set.lnGuideHint")
                    onActivated: root.jump("guide")
                }
            }

            SettingsSection {
                order: 1
                width: parent.width
                glyph: "󰘳"
                title: I18n.t("set.secMain")

                Repeater {
                    model: [
                        ["Super+D", I18n.t("set.kLaunch")],
                        ["Super+V", I18n.t("set.kClip")],
                        ["Super+Tab", I18n.t("set.kOverview")],
                        ["Super+E", I18n.t("set.kFiles")],
                        ["Super+Shift+P", I18n.t("set.kSettings")]
                    ]

                    Item {
                        required property var modelData
                        width: parent.width
                        height: 30

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData[1]
                            color: Colors.fg
                            opacity: 0.85
                            font.family: Fonts.display
                            font.pixelSize: Fonts.headingSize
                        }

                        Plate {
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            width: kt.implicitWidth + 18
                            height: 24
                            radius: 8
                            color: Colors.alpha(Colors.accentAlt, 0.10)
                            border.width: 1
                            border.color: Colors.alpha(Colors.accentAlt, 0.25)

                            Text {
                                id: kt
                                anchors.centerIn: parent
                                text: parent.parent.modelData[0]
                                color: Colors.accentAlt
                                font.family: Fonts.mono
                                font.pixelSize: Fonts.tiny
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: pModes

        SettingsPage {
            SettingsSection {
                id: modeSec
                order: 0
                width: parent.width
                glyph: "󰔡"
                title: I18n.t("mode.title")

                property string sel: Modes.active !== "" ? Modes.active : "work"
                readonly property var hues: ({
                    work: Colors.accent, game: Colors.bad, study: Colors.good,
                    cinema: Colors.accentAlt, stream: Colors.warn,
                    sport: Qt.hsla(0.53, 0.70, 0.66, 1)
                })
                readonly property color hue: modeSec.hues[modeSec.sel]

                Row {
                    id: tiles
                    width: parent.width
                    spacing: 10
                    readonly property real tileW: (width - spacing * (Modes.ids.length - 1)) / Modes.ids.length

                    Repeater {
                        model: Modes.ids

                        Item {
                            id: tile
                            required property string modelData
                            required property int index
                            readonly property bool picked: modeSec.sel === tile.modelData
                            readonly property bool live: Modes.active === tile.modelData
                            readonly property color hue: modeSec.hues[tile.modelData]

                            width: tiles.tileW
                            height: 86

                            Plate {
                                anchors.fill: parent
                                radius: 16
                                color: Colors.alpha(tile.live ? tile.hue : Colors.fgDim,
                                                    tile.live ? 0.20 : (tile.picked ? 0.10 : (tileHover.hovered ? 0.08 : 0.05)))
                                border.width: 1
                                border.color: Colors.alpha(tile.picked ? tile.hue : Colors.outline,
                                                           tile.picked ? 0.55 : 0.14)
                                Behavior on color { ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
                                Behavior on border.color { ColorAnimation { duration: 260; easing.type: Easing.OutCubic } }
                            }

                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 8
                                width: tile.live ? 18 : 0
                                height: 3
                                radius: 2
                                color: tile.hue
                                opacity: tile.live ? 1 : 0
                                Behavior on width { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }
                                Behavior on opacity { NumberAnimation { duration: 220 } }
                            }

                            Column {
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -3
                                spacing: 6

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: Modes.glyphs[tile.modelData]
                                    color: tile.live || tile.picked ? tile.hue : Colors.fgDim
                                    font.family: Fonts.glyph
                                    font.pixelSize: 22
                                    scale: tile.live ? 1.12 : 1
                                    Behavior on scale { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                                    Behavior on color { ColorAnimation { duration: 260 } }
                                }

                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: I18n.t("mode." + tile.modelData)
                                    color: tile.live || tile.picked ? Colors.fg : Colors.fgDim
                                    font.family: Fonts.display
                                    font.pixelSize: Fonts.medium
                                    Behavior on color { ColorAnimation { duration: 260 } }
                                }
                            }

                            HoverHandler { id: tileHover; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                onTapped: {
                                    if (modeSec.sel === tile.modelData) {
                                        Modes.toggle(tile.modelData);
                                    } else {
                                        modeSec.sel = tile.modelData;
                                        Sfx.pick();
                                    }
                                }
                                onDoubleTapped: Modes.toggle(tile.modelData)
                            }
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: 52

                    Column {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - goBtn.width - 20
                        spacing: 3

                        Text {
                            width: parent.width
                            text: I18n.t("mode." + modeSec.sel)
                            color: Colors.fg
                            font.family: Fonts.display
                            font.pixelSize: Fonts.headingSize
                        }

                        Text {
                            width: parent.width
                            text: Modes.active === modeSec.sel ? I18n.t("mode.liveHint") : I18n.t("mode.hint")
                            color: Colors.fgDim
                            opacity: 0.55
                            elide: Text.ElideRight
                            font.family: Fonts.mono
                            font.pixelSize: Fonts.tiny
                        }
                    }

                    Plate {
                        id: goBtn
                        readonly property bool live: Modes.active === modeSec.sel
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: goText.implicitWidth + 36
                        height: 36
                        radius: 18
                        color: goBtn.live ? Colors.alpha(modeSec.hue, goHover.hovered ? 0.30 : 0.22)
                                          : Colors.alpha(Colors.fgDim, goHover.hovered ? 0.14 : 0.08)
                        border.width: 1
                        border.color: Colors.alpha(goBtn.live ? modeSec.hue : Colors.outline, goBtn.live ? 0.6 : 0.2)
                        Behavior on color { ColorAnimation { duration: 240 } }
                        Behavior on width { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }

                        Text {
                            id: goText
                            anchors.centerIn: parent
                            text: goBtn.live ? I18n.t("mode.stop") : I18n.t("mode.start")
                            color: goBtn.live ? modeSec.hue : Colors.fg
                            font.family: Fonts.display
                            font.pixelSize: Fonts.medium
                        }

                        HoverHandler { id: goHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: Modes.toggle(modeSec.sel) }
                    }
                }

                Repeater {
                    model: ["dnd", "idle", "widgets", "dock", "sfx", "anim"]

                    SettingsChoice {
                        required property string modelData
                        width: parent.width
                        label: I18n.t("mode.k." + modelData)
                        current: Modes.get(modeSec.sel, modelData)
                        options: [
                            { value: "keep", label: I18n.t("mode.v.keep") },
                            { value: "on",   label: I18n.t("mode.v.on") },
                            { value: "off",  label: I18n.t("mode.v.off") }
                        ]
                        onPicked: (value) => Modes.setKnob(modeSec.sel, modelData, value)
                    }
                }

                SettingsChoice {
                    width: parent.width
                    label: I18n.t("mode.k.gaps")
                    current: Modes.get(modeSec.sel, "gaps")
                    options: [
                        { value: "keep",  label: I18n.t("mode.v.keep") },
                        { value: "tight", label: I18n.t("mode.v.tight") },
                        { value: "none",  label: I18n.t("mode.v.none") }
                    ]
                    onPicked: (value) => Modes.setKnob(modeSec.sel, "gaps", value)
                }

                SettingsChoice {
                    id: wallRow
                    width: parent.width
                    readonly property string path: Modes.get(modeSec.sel, "wall")
                    label: I18n.t("mode.k.wall") + (wallRow.path !== ""
                           ? "  ·  " + wallRow.path.split("/").pop() : "")
                    current: wallRow.path === "" ? "keep" : "set"
                    options: [
                        { value: "keep", label: I18n.t("mode.v.keep") },
                        { value: "set",  label: I18n.t("mode.v.wallNow") }
                    ]
                    onPicked: (value) => {
                        if (value === "keep")
                            Modes.setKnob(modeSec.sel, "wall", "");
                        else
                            wallNow.running = true;
                    }

                    Process {
                        id: wallNow
                        command: ["sh", "-c", 'cat "$HOME/.config/hypr/current-wallpaper"']
                        stdout: StdioCollector {
                            onStreamFinished: {
                                const p = this.text.trim();
                                if (p !== "")
                                    Modes.setKnob(modeSec.sel, "wall", p);
                            }
                        }
                    }
                }

                Column {
                    width: parent.width
                    spacing: 6

                    Text {
                        text: I18n.t("mode.k.apps")
                        color: Colors.fg
                        font.family: Fonts.mono
                        font.pixelSize: Fonts.small
                    }

                    Field {
                        id: appsField
                        width: parent.width
                        placeholder: I18n.t("mode.appsHint")
                        tint: modeSec.hue
                        text: ("" + Modes.get(modeSec.sel, "apps")).split("\n").join("; ")
                        onAccepted: (t) => Modes.setKnob(modeSec.sel, "apps",
                            t.split(";").map((a) => a.trim()).filter((a) => a !== "").join("\n"))
                        onFocusedChanged: if (!focused) appsField.accepted(appsField.text)
                    }
                }

                Text {
                    text: I18n.t("mode.reset")
                    color: Colors.fgDim
                    opacity: resetHover.hovered ? 0.9 : 0.45
                    font.family: Fonts.mono
                    font.pixelSize: Fonts.tiny
                    HoverHandler { id: resetHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: Modes.reset(modeSec.sel) }
                }
            }

            SettingsSection {
                order: 1
                width: parent.width
                glyph: "󰍹"
                title: I18n.t("set.secMode")

                Item {
                    width: parent.width
                    implicitHeight: Math.max(44, info.implicitHeight)
                    height: implicitHeight

                    Column {
                        id: info
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 60
                        spacing: 3

                        Text {
                            width: parent.width
                            text: I18n.t("set.serezha")
                            color: Colors.fg
                            elide: Text.ElideRight
                            font.family: Fonts.display
                            font.features: Fonts.nums
                            font.pixelSize: Fonts.headingSize
                        }

                        Text {
                            width: parent.width
                            text: I18n.t("set.serezhaHint")
                            color: Colors.bad
                            opacity: 0.8
                            wrapMode: Text.WordWrap
                            font.family: Fonts.mono
                            font.pixelSize: Fonts.tiny
                        }
                    }

                    HoldButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "󰐥"
                        tip: I18n.t("set.serezhaGo")
                        holdTime: 1400
                        onConfirmed: {
                            Prefs.set("serezhaMode", true);
                            root.close();
                            Quickshell.execDetached(["sh", "-c",
                                "sleep 0.3; exec \"$HOME/.local/bin/serezha-mode\" on"]);
                        }
                    }
                }
            }
        }
    }

    Component {
        id: pSystem

        SettingsPage {
            SettingsSection {
                order: 0
                width: parent.width
                glyph: "󰓙"
                title: I18n.t("doc.title")

                SettingsLink {
                    width: parent.width
                    glyph: Doctor.busy ? "󰔟" : Doctor.done && !Doctor.broken && Doctor.sick.length === 0 ? "󰄬" : "󰓙"
                    title: Doctor.busy ? I18n.t("doc.busy") : I18n.t("doc.check")
                    hint: Doctor.busy ? (Doctor.found.length > 0 ? Doctor.found[Doctor.found.length - 1][I18n.lang === "ru" ? "ru" : "en"] : "")
                        : Doctor.broken ? I18n.t("doc.broken")
                        : !Doctor.done ? I18n.t("doc.hint")
                        : Doctor.sick.length === 0 ? I18n.t("doc.fine").replace("%1", Doctor.seen)
                        : I18n.t("doc.some").replace("%1", Doctor.sick.length).replace("%2", Doctor.seen)
                    tint: Doctor.done && !Doctor.broken && Doctor.sick.length === 0 ? Colors.good : Colors.accent
                    onActivated: Doctor.check()
                }
                Repeater {
                    model: ScriptModel { values: Doctor.sick; objectProp: "id" }
                    SettingsLink {
                        required property var modelData
                        width: parent.width
                        glyph: modelData.level === "bad" ? "󰅙" : "󰀦"
                        title: modelData[I18n.lang === "ru" ? "ru" : "en"]
                        hint: modelData.fix
                        tint: modelData.level === "bad" ? Colors.bad : Colors.warn
                        onActivated: Doctor.mend(modelData)
                    }
                }
            }

            SettingsSection {
                order: 0
                width: parent.width
                glyph: "󰍛"
                title: I18n.t("set.secSystem")

                Repeater {
                    model: [
                        { key: "wellbeingEnabled", title: I18n.t("set.screentime"), hint: I18n.t("set.screentimeHint") },
                        { key: "polkitEnabled",    title: I18n.t("set.polkit"),     hint: I18n.t("set.polkitHint") },
                        { key: "idleEnabled",      title: I18n.t("set.idle"),       hint: I18n.t("set.idleHint") }
                    ]

                    SettingsToggle {
                        required property var modelData
                        width: parent.width
                        title: modelData.title
                        hint: modelData.hint
                        checked: Prefs[modelData.key]
                        onToggled: (value) => Prefs.set(modelData.key, value)
                    }
                }

                Item {
                    width: parent.width
                    height: 40

                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            text: I18n.t("set.clearStats")
                            color: Colors.fg
                            opacity: 0.85
                            font.family: Fonts.display
                            font.pixelSize: Fonts.headingSize
                        }

                        Text {
                            text: Wellbeing.human(Wellbeing.total)
                            color: Colors.warn
                            opacity: 0.8
                            font.family: Fonts.mono
                            font.features: Fonts.nums
                            font.pixelSize: Fonts.tiny
                        }
                    }

                    HoldButton {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        glyph: "󰩹"
                        tip: I18n.t("set.clearStats")
                        onConfirmed: Wellbeing.clear()
                    }
                }
            }

            SettingsSection {
                order: 1
                width: parent.width
                glyph: "󰹑"
                title: I18n.t("set.secShot")

                SettingsToggle {
                    width: parent.width
                    title: I18n.t("set.shotSave")
                    hint: Prefs.shotSave ? I18n.t("set.shotSaveOn") : I18n.t("set.shotSaveOff")
                    checked: Prefs.shotSave
                    onToggled: (value) => Prefs.set("shotSave", value)
                }
            }

            SettingsSection {
                order: 2
                width: parent.width
                glyph: "󰋚"
                title: I18n.t("set.secBlackbox")

                SettingsToggle {
                    width: parent.width
                    title: I18n.t("set.blackbox")
                    hint: Blackbox.on ? I18n.t("set.blackboxOn") : I18n.t("set.blackboxOff")
                    checked: Blackbox.on
                    onToggled: (value) => Blackbox.set(value)
                    Component.onCompleted: Blackbox.refresh()
                }
                SettingsToggle {
                    width: parent.width
                    title: I18n.t("seen.title")
                    hint: I18n.t(Prefs.seen ? "seen.onHint" : "seen.offHint")
                    checked: Prefs.seen
                    onToggled: (value) => Prefs.set("seen", value)
                }
                SettingsLink {
                    width: parent.width
                    glyph: "󰧧"
                    title: I18n.t("seen.wipe")
                    hint: I18n.t("seen.wipeHint")
                    onActivated: Seen.forget()
                }
            }

            SettingsSection {
                order: 2
                width: parent.width
                glyph: "󰖐"
                title: I18n.t("set.weather")

                SettingsToggle {
                    width: parent.width
                    title: I18n.t("set.weather")
                    hint: I18n.t("set.weatherHint")
                    checked: Prefs.weatherEnabled
                    onToggled: (value) => Prefs.set("weatherEnabled", value)
                }

                Column {
                    width: parent.width
                    spacing: 6
                    opacity: Prefs.weatherEnabled ? 1 : 0.35
                    Behavior on opacity { NumberAnimation { duration: Motion.base } }

                    Item {
                        width: parent.width
                        height: we.implicitHeight

                        Text {
                            id: we
                            text: I18n.t("set.weatherEvery")
                            color: Colors.fgDim
                            opacity: 0.7
                            font.family: Fonts.mono
                            font.pixelSize: Fonts.small
                        }

                        Text {
                            anchors.right: parent.right
                            text: Prefs.weatherEveryMin + I18n.t("set.minShort")
                            color: Colors.fg
                            font.family: Fonts.mono
                            font.features: Fonts.nums
                            font.pixelSize: Fonts.small
                        }
                    }

                    Slider {
                        width: parent.width
                        enabled: Prefs.weatherEnabled
                        tint: Colors.warn
                        value: (Prefs.weatherEveryMin - 15) / 165
                        onMoved: (value) => Prefs.set("weatherEveryMin", Math.round(15 + value * 165))
                    }
                }

                Column {
                    width: parent.width
                    spacing: 8

                    Item {
                        width: parent.width
                        height: pl.implicitHeight

                        Text {
                            id: pl
                            text: I18n.t("set.place")
                            color: Colors.fgDim
                            opacity: 0.7
                            font.family: Fonts.mono
                            font.pixelSize: Fonts.small
                        }

                        Text {
                            anchors.right: parent.right
                            width: Math.min(implicitWidth, parent.width - pl.implicitWidth - 20)
                            text: Weather.ready && Weather.city !== ""
                                ? Weather.city.toLowerCase() + "  " + Math.round(Weather.temp) + "°"
                                : I18n.t("set.placeHint")
                            color: Weather.ready ? Colors.warn : Colors.fgDim
                            opacity: Weather.ready ? 0.9 : 0.45
                            elide: Text.ElideRight
                            font.family: Fonts.mono
                            font.pixelSize: Fonts.tiny
                        }
                    }

                    Field {
                        width: parent.width
                        height: 40
                        placeholder: I18n.t("set.placeInput")
                        mono: Fonts.mono
                        text: Prefs.weatherPlace
                        onAccepted: (value) => {
                            Prefs.set("weatherPlace", value.trim());
                            Sfx.tapAlt();
                        }
                    }
                }
            }
        }
    }

    Component {
        id: pUpdates

        SettingsPage {
            SettingsSection {
                order: 0
                width: parent.width
                glyph: "󰚰"
                title: I18n.t("set.secUpdates")

                SettingsLink {
                    width: parent.width
                    glyph: "󰣇"
                    title: "rosa"
                    hint: DotsUpdate.busy ? I18n.t("set.checking")
                        : DotsUpdate.shellFix && DotsUpdate.commits === 0 ? I18n.t("set.rosaFix")
                        : DotsUpdate.available ? I18n.t("set.rosaNew") + " " + DotsUpdate.commits
                        : I18n.t("set.rosaFresh")
                    value: DotsUpdate.available ? "󰁝" : ""
                    tint: DotsUpdate.available ? Colors.good : Colors.accent
                    onActivated: {
                        if (DotsUpdate.available) {
                            root.close();
                            DotsUpdate.open();
                        } else {
                            DotsUpdate.refresh();
                        }
                    }
                }

                SettingsLink {
                    width: parent.width
                    glyph: "󰂺"
                    title: I18n.t("set.chapter")
                    hint: "Theia 5.0"
                    onActivated: {
                        root.close();
                        WhatsNew.chapterPlay("5.0");
                    }
                }

                SettingsLink {
                    width: parent.width
                    glyph: "󰏖"
                    title: I18n.t("set.pkgs")
                    hint: Updates.busy || !Updates.ready ? I18n.t("set.checking")
                        : Updates.count > 0 ? I18n.t("set.pkgsCount") + " " + Updates.count
                        : I18n.t("set.pkgsFresh")
                    value: Updates.ready && Updates.count > 0 ? String(Updates.count) : ""
                    tint: Colors.accentAlt
                    onActivated: Updates.refresh()
                }
            }
        }
    }
}
