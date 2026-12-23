import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "root:/design"
import "root:/services"

Item {
    id: stage

    property bool catching: false
    property bool over: false
    property real px: width / 2
    property real py: height / 2
    property bool living: true

    readonly property color tone: stage.catching ? Colors.accent : Colors.accentAlt
    readonly property int tileW: 100
    readonly property int gap: 14

    ListModel { id: pile }

    function find(path) {
        for (let i = 0; i < pile.count; i++)
            if (pile.get(i).path === path)
                return i;
        return -1;
    }

    function sync() {
        const want = Pocket.items;
        for (let i = pile.count - 1; i >= 0; i--) {
            const p = pile.get(i).path;
            if (!want.some(w => w.path === p))
                pile.remove(i);
        }
        for (let i = 0; i < want.length; i++) {
            const cur = stage.find(want[i].path);
            if (cur < 0)
                pile.insert(i, { path: want[i].path, name: want[i].name });
            else if (cur !== i)
                pile.move(cur, i, 1);
        }
        if (Pocket.fresh >= 0)
            Qt.callLater(() => list.positionViewAtEnd());
    }

    Connections {
        target: Pocket
        function onItemsChanged() { stage.sync(); }
    }
    Component.onCompleted: stage.sync()

    property real t: 0
    property real bx: stage.width / 2
    property real by: stage.height / 2
    property real vx: 0
    property real vy: 0
    property bool gulping: false
    property real eat: 0

    function slotX(i) {
        return list.x + i * (stage.tileW + stage.gap) - list.contentX + stage.tileW / 2;
    }

    function gulp(x, y) {
        stage.bx = x;
        stage.by = y;
        stage.gulping = true;
        eatAnim.restart();
        burst.at(x, y);
    }

    SequentialAnimation {
        id: eatAnim
        NumberAnimation { target: stage; property: "eat"; from: 0; to: 1; duration: 720; easing.type: Easing.InOutCubic }
        ScriptAction { script: { stage.gulping = false; stage.eat = 0; } }
    }

    readonly property real tx: stage.gulping
        ? stage.slotX(Math.max(0, Pocket.fresh))
        : stage.over ? Math.max(40, Math.min(stage.width - 40, stage.px)) : stage.width / 2
    readonly property real ty: stage.gulping
        ? list.y + 50
        : stage.over ? Math.max(40, Math.min(stage.height - 30, stage.py)) : stage.height / 2 - 6

    FrameAnimation {
        running: stage.living && (stage.catching || stage.gulping || blob.opacity > 0.01)
        paused: running && Stage.gaming
        onTriggered: {
            const dt = Math.min(0.05, frameTime);
            stage.t += dt;
            const k = 1 - Math.exp(-dt * (stage.gulping ? 7 : 10));
            const nx = stage.bx + (stage.tx - stage.bx) * k;
            const ny = stage.by + (stage.ty - stage.by) * k;
            const s = 1 - Math.exp(-dt * 8);
            stage.vx += ((nx - stage.bx) / Math.max(dt, 0.001) - stage.vx) * s;
            stage.vy += ((ny - stage.by) / Math.max(dt, 0.001) - stage.vy) * s;
            stage.bx = nx;
            stage.by = ny;
        }
    }

    property real catchK: stage.catching ? 1 : 0
    Behavior on catchK { NumberAnimation { duration: 520; easing.type: Easing.InOutCubic } }
    property real overK: stage.over ? 1 : 0
    Behavior on overK { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }

    Row {
        id: head
        x: 28
        y: 22
        spacing: 10
        opacity: 1 - 0.7 * stage.catchK

        Text {
            text: I18n.t("pocket.title")
            color: Colors.fg
            font.family: Fonts.display
            font.pixelSize: Fonts.large
            font.weight: Font.DemiBold
        }
        Text {
            text: Pocket.count > 0 ? Pocket.count : ""
            color: Colors.alpha(Colors.fgDim, 0.6)
            font.family: Fonts.mono
            font.pixelSize: Fonts.medium
            font.features: Fonts.nums
        }
    }

    Text {
        anchors.right: clear.left
        anchors.rightMargin: 16
        anchors.verticalCenter: clear.verticalCenter
        visible: Pocket.count > 0
        opacity: (1 - stage.catchK) * 0.9
        text: I18n.t("pocket.hint")
        color: Colors.alpha(Colors.fgDim, 0.4)
        font.family: Fonts.display
        font.pixelSize: Fonts.tiny
    }

    Plate {
        id: clear
        anchors.right: parent.right
        anchors.rightMargin: 24
        y: 20
        height: 28
        width: clearText.implicitWidth + 26
        radius: 14
        visible: Pocket.count > 0
        opacity: 1 - stage.catchK
        color: clearHover.hovered ? Colors.alpha(Colors.bad, 0.16) : Colors.alpha(Colors.fg, 0.06)
        Behavior on color { ColorAnimation { duration: 220 } }

        Text {
            id: clearText
            anchors.centerIn: parent
            text: I18n.t("pocket.clear")
            color: clearHover.hovered ? Colors.bad : Colors.fgDim
            font.family: Fonts.display
            font.pixelSize: Fonts.small
            Behavior on color { ColorAnimation { duration: 220 } }
        }
        HoverHandler { id: clearHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: { Sfx.tap(); Pocket.clear(); } }
    }

    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 70
        spacing: 6
        opacity: Pocket.count === 0 ? 1 - stage.catchK : 0
        Behavior on opacity { NumberAnimation { duration: 360; easing.type: Easing.InOutCubic } }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "󱊔"
            color: Colors.alpha(Colors.accentAlt, 0.55)
            font.family: Fonts.glyph
            font.pixelSize: 44
            transform: Translate { y: 3 * Math.sin(stage.t * 1.3) }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: I18n.t("pocket.empty")
            color: Colors.fg
            font.family: Fonts.display
            font.pixelSize: Fonts.medium
            font.weight: Font.Medium
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: I18n.t("pocket.emptySub")
            color: Colors.alpha(Colors.fgDim, 0.55)
            font.family: Fonts.display
            font.pixelSize: Fonts.small
        }
    }

    ListView {
        id: list
        y: 66
        height: 132
        readonly property real fullW: Math.max(0, pile.count * (stage.tileW + stage.gap) - stage.gap)
        width: Math.min(stage.width - 48, list.fullW)
        x: (stage.width - list.width) / 2
        Behavior on width { NumberAnimation { duration: 460; easing.type: Easing.InOutCubic } }
        orientation: ListView.Horizontal
        spacing: stage.gap
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: pile
        interactive: false
        opacity: 1 - 0.75 * stage.catchK
        layer.enabled: stage.catchK > 0.02
        layer.effect: MultiEffect {
            blurEnabled: true
            blurMax: 32
            blur: stage.catchK * 0.8
        }

        Behavior on contentX {
            enabled: !wheel.active
            NumberAnimation { duration: 420; easing.type: Easing.OutCubic }
        }

        WheelHandler {
            id: wheel
            property bool active: false
            onWheel: ev => {
                const d = ev.angleDelta.y !== 0 ? ev.angleDelta.y : ev.angleDelta.x;
                const max = Math.max(0, list.contentWidth - list.width);
                list.contentX = Math.max(0, Math.min(max, list.contentX - d));
            }
        }

        add: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 520; easing.type: Easing.OutCubic }
                NumberAnimation { property: "scale"; from: 0.35; to: 1; duration: 640; easing.type: Easing.OutCubic }
            }
        }
        remove: Transition {
            ParallelAnimation {
                NumberAnimation { property: "opacity"; to: 0; duration: 340; easing.type: Easing.InCubic }
                NumberAnimation { property: "scale"; to: 0.5; duration: 380; easing.type: Easing.InCubic }
                NumberAnimation { property: "y"; to: -30; duration: 380; easing.type: Easing.InCubic }
            }
        }
        displaced: Transition {
            NumberAnimation { properties: "x"; duration: 460; easing.type: Easing.InOutCubic }
        }

        delegate: Item {
            id: tile
            required property string path
            required property string name
            required property int index

            width: stage.tileW
            height: 132

            readonly property bool img: Pocket.isImage(tile.path)
            readonly property color hue: Pocket.hue(tile.path)
            property real lift: hov.hovered && !ma.drag.active ? 1 : 0
            Behavior on lift { NumberAnimation { duration: 280; easing.type: Easing.OutCubic } }
            property url snap

            Drag.active: ma.drag.active
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
            Drag.proposedAction: Qt.CopyAction
            Drag.mimeData: ({ "text/uri-list": Pocket.uri(tile.path) + "\r\n", "text/plain": tile.path })
            Drag.imageSource: tile.snap
            Drag.hotSpot.x: 40
            Drag.hotSpot.y: 40
            Drag.onActiveChanged: {
                if (Drag.active) {
                    Pocket.dragOut = true;
                    Pocket.shown = false;
                }
            }
            Drag.onDragFinished: dropAction => {
                Pocket.dragOut = false;
                Pocket.dragIn = false;
                proxy.x = 0;
                proxy.y = 0;
                if (dropAction !== Qt.IgnoreAction)
                    Pocket.remove(tile.path);
            }

            Item { id: proxy }

            RectangularShadow {
                x: face.x
                y: face.y + 8
                width: face.width
                height: face.height
                radius: 22
                blur: 34
                spread: -4
                color: Colors.alpha(tile.hue, 0.45)
                opacity: tile.lift
                visible: opacity > 0.01
            }

            Item {
                id: face
                width: stage.tileW
                height: stage.tileW
                y: 4 - 6 * tile.lift
                scale: 1 + 0.03 * tile.lift

                Rectangle {
                    anchors.fill: parent
                    radius: 22
                    color: Colors.mix(Colors.bg, tile.hue, 0.13 + 0.05 * tile.lift)
                    border.width: 1
                    border.color: Colors.alpha(tile.hue, 0.16 + 0.2 * tile.lift)
                }

                Text {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -4
                    visible: !tile.img || pic.status !== Image.Ready
                    text: Pocket.glyph(tile.path)
                    color: tile.hue
                    font.family: Fonts.glyph
                    font.pixelSize: 38
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 12
                    visible: !tile.img
                    text: Pocket.ext(tile.path).toUpperCase()
                    color: Colors.alpha(tile.hue, 0.7)
                    font.family: Fonts.mono
                    font.pixelSize: 9
                    font.letterSpacing: 1.5
                }

                ClippingRectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: 21
                    color: "transparent"
                    visible: tile.img

                    Image {
                        id: pic
                        anchors.fill: parent
                        source: tile.img ? Pocket.uri(tile.path) : ""
                        sourceSize: Qt.size(220, 220)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        smooth: true
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 380 } }
                    }
                }
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                y: stage.tileW + 12
                width: stage.tileW + 4
                horizontalAlignment: Text.AlignHCenter
                text: tile.name
                elide: Text.ElideMiddle
                color: Colors.alpha(Colors.fg, 0.62 + 0.38 * tile.lift)
                font.family: Fonts.display
                font.pixelSize: Fonts.tiny
            }

            HoverHandler { id: hov; cursorShape: ma.drag.active ? Qt.ClosedHandCursor : Qt.PointingHandCursor }

            MouseArea {
                id: ma
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                drag.target: proxy
                drag.threshold: 6
                onPressed: mouse => {
                    if (mouse.button === Qt.LeftButton)
                        face.grabToImage(r => { tile.snap = r.url; }, Qt.size(80, 80));
                }
                onClicked: mouse => {
                    if (Pocket.dragIn && !Pocket.shown) {
                        Pocket.dragIn = false;
                        return;
                    }
                    if (mouse.button === Qt.MiddleButton) {
                        Pocket.shown = false;
                        Portal.open([tile.path], -1, -1);
                        return;
                    }
                    if (mouse.button === Qt.RightButton) {
                        Sfx.tapAlt();
                        Pocket.remove(tile.path);
                        return;
                    }
                    Sfx.tap();
                    Quickshell.execDetached(["xdg-open", tile.path]);
                    Pocket.shown = false;
                }
            }
        }
    }

    Item {
        id: rings
        anchors.fill: parent
        opacity: stage.catchK * (1 - stage.eat)
        visible: opacity > 0.01

        Repeater {
            model: 3
            Rectangle {
                required property int index
                readonly property real ph: ((stage.t * 0.42) + index / 3) % 1
                x: stage.bx - width / 2
                y: stage.by - height / 2
                width: 70
                height: 70
                radius: 35
                color: "transparent"
                border.width: 1.5
                border.color: Colors.alpha(stage.tone, 0.55)
                scale: 0.9 + 2.6 * ph
                opacity: Math.pow(1 - ph, 1.6) * (0.55 + 0.45 * stage.overK)
            }
        }
    }

    Item {
        id: blob
        x: stage.bx
        y: stage.by
        opacity: Math.min(1, stage.catchK * 1.4 + (stage.gulping ? 1 : 0)) * (1 - Math.pow(stage.eat, 2))
        visible: opacity > 0.01

        readonly property real speed: Math.sqrt(stage.vx * stage.vx + stage.vy * stage.vy)
        readonly property real pull: Math.min(0.45, blob.speed / 1600)
        readonly property real ang: Math.atan2(stage.vy, stage.vx) * 180 / Math.PI
        readonly property real size: (54 + 18 * stage.overK) * (1 - 0.75 * stage.eat)

        Rectangle {
            id: halo
            width: blob.size * 3
            height: width
            radius: width / 2
            x: -width / 2
            y: -height / 2
            color: Colors.alpha(stage.tone, 0.16 + 0.12 * stage.overK)
            layer.enabled: true
            layer.effect: MultiEffect {
                blurEnabled: true
                blurMax: 64
                blur: 1
            }
        }

        Item {
            rotation: blob.ang

            Rectangle {
                id: core
                readonly property real wob: 0.05 * Math.sin(stage.t * 2.3)
                width: blob.size * (1 + blob.pull + core.wob)
                height: blob.size * (1 - blob.pull * 0.45 - core.wob)
                radius: height / 2
                x: -width / 2 - blob.pull * 10
                y: -height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Colors.mix(stage.tone, Colors.accentAlt, 0.5) }
                    GradientStop { position: 1.0; color: stage.tone }
                }
            }
        }

        Rectangle {
            width: blob.size * 0.36
            height: blob.size * 0.2
            radius: height / 2
            x: -blob.size * 0.26
            y: -blob.size * 0.3
            rotation: -24
            color: Qt.rgba(1, 1, 1, 0.38)
            opacity: 1 - blob.pull * 1.5
        }

        Text {
            anchors.centerIn: parent
            text: "󰄠"
            color: Colors.alpha(Colors.bg, 0.85)
            font.family: Fonts.glyph
            font.pixelSize: blob.size * 0.42
            opacity: 1 - stage.eat
        }
    }

    Item {
        id: burst
        property real ox: 0
        property real oy: 0
        property real k: 1
        function at(x, y) {
            burst.ox = x;
            burst.oy = y;
            burstAnim.restart();
        }
        NumberAnimation { id: burstAnim; target: burst; property: "k"; from: 0; to: 1; duration: 900; easing.type: Easing.OutCubic }

        Rectangle {
            x: burst.ox - width / 2
            y: burst.oy - height / 2
            width: 80 + 260 * burst.k
            height: width
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: Colors.alpha(Colors.accent, 0.7)
            opacity: 1 - burst.k
            visible: burst.k < 1
        }
    }

    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        text: I18n.t(stage.over ? "pocket.drop" : "pocket.empty")
        color: Colors.alpha(Colors.fg, 0.75)
        font.family: Fonts.display
        font.pixelSize: Fonts.small
        font.weight: Font.Medium
        opacity: stage.catchK * (1 - stage.eat)
    }
}
