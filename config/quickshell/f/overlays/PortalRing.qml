import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root
    property var only: null
    readonly property bool alive: Portal.phase !== "idle" || ring.g > 0.005
    function aimAt(i) { ring.look(Math.cos(ring.place(i)) * 160, Math.sin(ring.place(i)) * 160); }
    onAliveChanged: Portal.shown = root.alive
    Component.onCompleted: { Portal.shown = root.alive; IslandBus.watch++; }
    Component.onDestruction: { Portal.shown = false; IslandBus.watch--; }

    PanelWindow {
        id: win
        screen: root.only ?? Focus.screen
        visible: true
        WlrLayershell.namespace: "qs-portal"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Portal.phase !== "idle" && !root.only && !Portal.hand ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        readonly property bool whole: Portal.phase === "open" && Portal.acts.length > 0
        mask: Region { item: Portal.phase === "idle" || Portal.hand ? null : win.whole ? all : ring }

        Item { id: all; anchors.fill: parent }

        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Portal.close()

            MouseArea {
                id: pad
                anchors.fill: parent
                hoverEnabled: win.whole
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: ring.aimed ? Qt.PointingHandCursor : Qt.ArrowCursor
                onPositionChanged: e => ring.look(e.x - ring.cx, e.y - ring.cy)
                onClicked: e => {
                    if (e.button === Qt.RightButton || !win.whole) { if (Portal.phase !== "work" || e.button === Qt.RightButton) Portal.close(); return; }
                    ring.look(e.x - ring.cx, e.y - ring.cy);
                    if (ring.aimed) Portal.run(); else Portal.close();
                }
            }

            Item {
                id: ring
                readonly property real rad: 104
                readonly property real out: 168
                width: 400; height: 400
                readonly property real cx: Math.max(210, Math.min(win.width - 210, Portal.atX < 0 ? win.width / 2 : Portal.atX))
                readonly property real cy: Math.max(250, Math.min(win.height - 210, Portal.atY < 0 ? win.height / 2 : Portal.atY))
                x: cx - width / 2
                y: cy - height / 2
                property real g: Math.max(0, life.value)
                MorphSpring { id: life; response: 0.62; damping: 1; closeMs: 420; softClose: true; target: Portal.phase !== "idle" ? 1 : 0 }

                property real aim: -Math.PI / 2
                property bool aimed: false
                function place(i) { return -Math.PI / 2 + i * 2 * Math.PI / Math.max(1, Portal.acts.length); }
                function look(x, y) {
                    const r = Math.hypot(x, y);
                    if (!win.whole || r < 34 || r > 250) { ring.aimed = false; return; }
                    const n = Portal.acts.length, w = Math.atan2(y, x);
                    Portal.pick = ((Math.round((w + Math.PI / 2) / (2 * Math.PI / n)) % n) + n) % n;
                    ring.aimed = true;
                    ring.turnTo(ring.place(Portal.pick));
                }
                function turnTo(w) {
                    let d = (w - ring.aim) % (2 * Math.PI);
                    if (d > Math.PI) d -= 2 * Math.PI; else if (d < -Math.PI) d += 2 * Math.PI;
                    swing.stop(); swing.from = ring.aim; swing.to = ring.aim + d; swing.start();
                }
                NumberAnimation { id: swing; target: ring; property: "aim"; duration: 340; easing.type: Easing.OutCubic }

                Connections {
                    target: Portal
                    function onSwallowed() { gulp.restart(); }
                }

                ShaderEffect {
                    id: hole
                    anchors.fill: parent
                    property vector2d size: Qt.vector2d(width, height)
                    property real t: 0
                    property real rad: ring.rad * ring.g
                    property real thick: 11 * Math.min(1, ring.g * 1.6)
                    property real aim: ring.aim
                    property real aimK: ring.aimed && win.whole ? 1 : 0
                    property real prog: Portal.share
                    property real busy: Portal.phase === "work" || Portal.phase === "done" ? 1 : 0
                    property real gulp: 0
                    property color tint: Colors.accent
                    property vector4d sun: Sun.key
                    property color sunTint: Sun.tint
                    opacity: Math.min(1, ring.g * 3)
                    fragmentShader: Quickshell.shellPath("design/shaders/portal.frag.qsb")
                    Behavior on aimK { NumberAnimation { duration: 420; easing.type: Easing.InOutSine } }
                    Behavior on busy { NumberAnimation { duration: 700; easing.type: Easing.InOutSine } }
                    Behavior on prog { enabled: Portal.phase === "work" || Portal.phase === "done"; SmoothedAnimation { velocity: -1; duration: 450 } }
                    NumberAnimation on t { running: root.alive; from: 0; to: 600; duration: 600000 }
                    SequentialAnimation {
                        id: gulp
                        NumberAnimation { target: hole; property: "gulp"; from: 0; to: 1; duration: 1100; easing.type: Easing.InOutSine }
                        PropertyAction { target: hole; property: "gulp"; value: 0 }
                    }
                }

                Repeater {
                    model: Portal.acts
                    delegate: Item {
                        id: bead
                        required property var modelData
                        required property int index
                        readonly property bool on: ring.aimed && Portal.pick === bead.index
                        readonly property real ang: ring.place(bead.index)
                        property real k: 0
                        property real near: bead.on && win.whole ? 1 : 0
                        readonly property bool stay: win.whole && ring.g > 0.6
                        readonly property bool sinks: Portal.phase === "work" && Portal.pick === bead.index
                        width: 46; height: 46
                        readonly property real way: Motion.mix(bead.sinks ? 0 : ring.rad, ring.out - 8 * bead.near, bead.k)
                        x: ring.width / 2 + Math.cos(bead.ang) * bead.way - width / 2
                        y: ring.height / 2 + Math.sin(bead.ang) * bead.way - height / 2
                        scale: (0.4 + 0.6 * bead.k) * (1 + 0.16 * bead.near)
                        opacity: Math.min(1, bead.k * 1.4)
                        onStayChanged: { grow.stop(); grow.to = bead.stay ? 1 : 0; pause.duration = bead.stay ? bead.index * 34 : 0; line.restart(); }
                        Component.onCompleted: if (bead.stay) bead.stayChanged()
                        SequentialAnimation {
                            id: line
                            PauseAnimation { id: pause }
                            NumberAnimation { id: grow; target: bead; property: "k"; duration: 460; easing.type: Easing.OutCubic }
                        }
                        Behavior on near { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
                        BlackGlass {
                            anchors.fill: parent
                            rad: width / 2
                            lampK: 0.15 + 0.75 * bead.near
                            lamp: Qt.vector4d(width / 2, height * 0.8, 0, 1)
                        }
                        Text {
                            anchors.centerIn: parent
                            text: root.glyphs[bead.modelData.id] || root.hints[bead.modelData.glyph_hint] || "󰐕"
                            color: "#ffffff"
                            opacity: 0.72 + 0.28 * bead.near
                            font.family: Fonts.glyph
                            font.pixelSize: 21
                        }
                    }
                }

                Item {
                    id: core
                    anchors.centerIn: parent
                    width: 156; height: 156
                    opacity: Math.max(0, Math.min(1, ring.g * 2.4 - 1.4))
                    readonly property string path: Portal.phase === "done" && Portal.out.length ? Portal.out[0] : Portal.loaded && !Portal.isText && !/^https?:/.test(Portal.inputs[0]) ? Portal.inputs[0] : ""
                    readonly property string line: Portal.phase === "done" ? I18n.t(Portal.said !== "" ? "portal.text" : "portal.ready")
                        : Portal.phase === "work" ? Math.round(hole.prog * 100) + " %"
                        : !Portal.loaded ? I18n.t("portal.drop")
                        : ring.aimed && Portal.act ? I18n.t("portal.do." + Portal.act.id) : core.label
                    readonly property string label: Portal.isText ? I18n.t("portal.words") : core.path === "" ? Portal.loaded ? I18n.t("portal.link") : ""
                        : Portal.inputs.length > 1 ? I18n.t("portal.many").arg(Portal.inputs.length) : core.path.split("/").pop()

                    Column {
                        id: mid
                        anchors.centerIn: parent
                        spacing: 8
                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 64; height: 56
                            id: sink
                            property real deep: Portal.phase === "work" ? 1 : 0
                            Behavior on deep { NumberAnimation { duration: 620; easing.type: Easing.InOutCubic } }
                            scale: 1 - 0.85 * deep
                            opacity: 1 - deep
                            rotation: 40 * deep
                            Image {
                                id: thumb
                                anchors.fill: parent
                                visible: status === Image.Ready
                                source: core.path !== "" && Pocket.isImage(core.path) ? Pocket.uri(core.path) : ""
                                sourceSize: Qt.size(192, 192)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                            }
                            Text {
                                anchors.centerIn: parent
                                visible: !thumb.visible
                                text: core.path !== "" ? Pocket.glyph(core.path) : Portal.isText ? "󰦨" : Portal.loaded ? "󰌷" : "󰇚"
                                color: Portal.loaded ? "#ffffff" : Qt.rgba(1, 1, 1, 0.6)
                                font.family: Fonts.glyph
                                font.pixelSize: 38
                            }
                        }
                        Text {
                            id: words
                            readonly property bool counts: Portal.phase === "work"
                            width: 146
                            horizontalAlignment: Text.AlignHCenter
                            text: core.line
                            opacity: words.counts ? Math.max(0, sink.deep * 2 - 1) : 1
                            color: "#ffffff"
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            font.family: Fonts.display
                            font.features: { "tnum": 1 }
                            font.pixelSize: words.counts ? 34 : 15
                            font.weight: words.counts ? Font.Light : Font.Medium
                            transform: Translate { y: words.counts ? -34 : 0 }
                        }
                    }

                    Item {
                        id: proxy
                        width: 1; height: 1
                        Drag.active: pull.drag.active
                        Drag.dragType: Drag.Automatic
                        Drag.supportedActions: Qt.CopyAction
                        Drag.mimeData: ({ "text/uri-list": Portal.out.map(p => Pocket.uri(p)).join("\r\n") })
                        Drag.onDragStarted: Portal.hand = true
                        Drag.onDragFinished: { Portal.hand = false; Portal.close(); }
                    }
                    MouseArea {
                        id: pull
                        anchors.fill: parent
                        enabled: Portal.phase === "done" && Portal.out.length > 0
                        cursorShape: Qt.OpenHandCursor
                        drag.target: proxy
                        drag.threshold: 6
                        onClicked: { Quickshell.execDetached(["xdg-open", Portal.out[0]]); Portal.close(); }
                    }
                }

                DropArea {
                    anchors.fill: parent
                    enabled: Portal.phase === "open" || Portal.phase === "done"
                    onEntered: drag => { if (drag.hasUrls && !Portal.hand) drag.accept(Qt.CopyAction); else drag.accepted = false; }
                    onDropped: drop => { drop.accept(Qt.CopyAction); Portal.drop(drop.urls); }
                }
            }
        }
    }

    readonly property var glyphs: ({ "convert-png": "󰋩", "convert-jpg": "󰋩", "convert-webp": "󰖟", gif: "󰵸", audio: "󰎆", mp3: "󰎆", frame: "󰄀", images: "󰋩", pdf: "󰈦", unpack: "󰛫", zip: "󰗄", tarzst: "󰀼" })
    readonly property var hints: ({ compress: "󰘕", convert: "󰁪", shield: "󰒃", text: "󰊄", square: "󰝤", qr: "󰐲", link: "󰌷", download: "󰇚", file: "󰈙", archive: "󰗄", volume: "󰕾", audio: "󰎆", image: "󰋩" })
}
