import Quickshell
import Quickshell.Wayland
import QtQuick
import "root:/design"
import "root:/services"

Scope {
    id: root

    property bool shown: false
    property var screenOverride: null
    property var page: null

    function toggle() { root.shown ? root.close() : root.shown = true; }
    function close() { root.shown = false; }

    onShownChanged: {
        Sfx.panel(root.shown);
        if (root.shown) {
            closeDelay.stop();
        } else {
            if (root.page) root.page.flush();
            closeDelay.restart();
        }
    }
    Timer { id: closeDelay; interval: 760 }

    Loader {
        active: root.shown || closeDelay.running

        sourceComponent: Component {
            PanelWindow {
                id: win
                WlrLayershell.namespace: "qs-ink"
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.keyboardFocus: root.screenOverride || !root.shown ? WlrKeyboardFocus.None : WlrKeyboardFocus.OnDemand
                screen: root.screenOverride || Focus.screen
                anchors { top: true; bottom: true; left: true; right: true }
                exclusiveZone: -1
                color: "transparent"

                MouseArea { anchors.fill: parent; onClicked: root.close() }

                IsleScrim {
                    anchors.fill: parent
                    opacity: root.shown ? 0.22 : 0
                    Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
                }

                IsleDrip {
                    id: drip
                    anchors.fill: parent
                    open: root.shown
                    cardW: 600
                    cardH: Math.max(190, Math.min(560, leaf.tall + 74))
                    radius: 34
                    glow: leaf.tone

                    MouseArea {
                        anchors.fill: parent
                        onClicked: leaf.go(book.count, -1)
                    }

                    Item {
                        id: leaf
                        width: drip.cardW
                        height: drip.shownH

                        readonly property color tone: Colors.accent
                        readonly property real tall: column.height
                        readonly property int rows: book.count
                        property int at: -1
                        property var lastDone: []
                        property real lastRing: 0
                        property bool own: false
                        property bool born: false

                        Component.onCompleted: {
                            for (const n of Notes.open)
                                book.append({ nid: n.id, body: n.text, leaving: false });
                            book.append({ nid: 0, body: "", leaving: false });
                            leaf.at = book.count - 1;
                            root.page = leaf;
                            Qt.callLater(() => { leaf.born = true; leaf.follow(); });
                        }
                        Component.onDestruction: if (root.page === leaf) root.page = null

                        function delayFor(i) { return leaf.born ? 0 : 260 + Math.min(i, 9) * 55; }
                        function close() { root.close(); }

                        function rowAt(i) { return lines.itemAt(i); }
                        function flush() {
                            for (let i = 0; i < lines.count; i++) {
                                const r = lines.itemAt(i);
                                if (!r) continue;
                                if (r.nid > 0 && !r.leaving && r.edit.text.trim() === "") Notes.finish(r.nid);
                                else r.save();
                            }
                        }

                        function save(i, text) {
                            const nid = book.get(i).nid;
                            if (text.trim() === "" && nid === 0) return;
                            let after = 0;
                            for (let j = i - 1; j >= 0 && !after; j--) after = book.get(j).nid;
                            leaf.own = true;
                            const got = Notes.write(nid, text, after);
                            leaf.own = false;
                            if (got !== nid) {
                                book.setProperty(i, "nid", got);
                                if (i === book.count - 1 && got > 0)
                                    book.append({ nid: 0, body: "", leaving: false });
                            }
                        }

                        function go(i, dir) {
                            let j = i + dir;
                            while (j >= 0 && j < book.count && book.get(j).leaving) j += dir;
                            if (j >= 0 && j < book.count) {
                                leaf.at = j;
                                rowAt(j).edit.forceActiveFocus();
                                if (dir < 0) rowAt(j).edit.cursorPosition = rowAt(j).edit.length;
                            }
                        }

                        function enter(i) {
                            rowAt(i).save();
                            if (rowAt(i).edit.text === "") return;
                            if (i + 1 < book.count && book.get(i + 1).nid !== 0)
                                book.insert(i + 1, { nid: 0, body: "", leaving: false });
                            leaf.go(i, 1);
                        }

                        function blank(i) {
                            const nid = book.get(i).nid;
                            leaf.go(i, i > 0 ? -1 : 1);
                            if (i === book.count - 1) return;
                            leaf.own = true;
                            if (nid > 0) { Notes.finish(nid); leaf.lastDone.push(nid); }
                            leaf.own = false;
                            leaf.drop(i);
                        }

                        function drop(i) {
                            const a = leaf.at;
                            book.remove(i);
                            leaf.at = Math.min(book.count - 1, a > i ? a - 1 : a);
                            if (rowAt(leaf.at)) rowAt(leaf.at).edit.forceActiveFocus();
                        }

                        function dissolve(i) {
                            const m = book.get(i);
                            if (m.leaving) return;
                            const r = rowAt(i);
                            if (r.edit.text.trim() === "") { if (m.nid > 0) leaf.blank(i); return; }
                            r.save();
                            const nid = book.get(i).nid;
                            book.setProperty(i, "leaving", true);
                            if (leaf.at === i) leaf.go(i, 1);
                            leaf.lastDone.push(nid);
                            leaf.own = true;
                            Notes.finish(nid);
                            leaf.own = false;
                        }

                        function gone(nid) {
                            for (let i = 0; i < book.count; i++)
                                if (book.get(i).nid === nid && book.get(i).leaving) { leaf.drop(i); return; }
                        }

                        function revive() {
                            const nid = leaf.lastDone.pop();
                            if (nid !== undefined) Notes.revive(nid);
                        }

                        function sync() {
                            if (leaf.own) return;
                            const open = Notes.open;
                            for (let i = 0; i < book.count; i++) {
                                const m = book.get(i);
                                if (m.nid > 0 && !m.leaving && !open.some(n => n.id === m.nid))
                                    book.setProperty(i, "leaving", true);
                            }
                            let at = 0;
                            for (const n of open) {
                                let j = 0;
                                while (j < book.count && (book.get(j).nid !== n.id || book.get(j).leaving)) j++;
                                if (j < book.count) { at = j + 1; continue; }
                                const mine = leaf.at;
                                book.insert(at, { nid: n.id, body: n.text, leaving: false });
                                if (mine >= at) leaf.at = mine + 1;
                                at++;
                            }
                        }
                        Connections { target: Notes; function onItemsChanged() { leaf.sync(); } }

                        function touched(row, x, y, diff) {
                            Qt.callLater(leaf.follow);
                            const now = Date.now();
                            if (diff === 0 || now - leaf.lastRing < 150) return;
                            leaf.lastRing = now;
                            leaf.ring(row, x, y, diff > 0 ? 0.75 : 0.45);
                        }
                        function ring(item, x, y, amp) {
                            const p = item.mapToItem(null, x, y);
                            IslandBus.ripple(p.x, p.y, amp);
                        }
                        function spill(row, x, y, r, i) {
                            const p = row.mapToItem(rain, x, y);
                            rain.let_(p.x, p.y, r, ((i * 3) % 4) * 0.05);
                        }

                        function follow() {
                            const r = rowAt(leaf.at);
                            caret.host = r;
                            if (!r) return;
                            const y = r.y + r.edit.cursorRectangle.y;
                            if (y - 8 < flick.contentY) scroll.to = Math.max(0, y - 8);
                            else if (y + 44 > flick.contentY + flick.height) scroll.to = Math.max(0, y + 44 - flick.height);
                            else return;
                            scroll.restart();
                        }
                        onAtChanged: Qt.callLater(leaf.follow)

                        ListModel { id: book }

                        Flickable {
                            id: flick
                            y: 32
                            width: parent.width
                            height: parent.height - 62
                            contentHeight: column.height
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: contentHeight > height + 1
                            clip: interactive

                            NumberAnimation { id: scroll; target: flick; property: "contentY"; duration: 320; easing.type: Easing.InOutCubic }

                            Column {
                                id: column
                                width: flick.width
                                Repeater {
                                    id: lines
                                    onItemAdded: Qt.callLater(leaf.follow)
                                    onItemRemoved: Qt.callLater(leaf.follow)
                                    model: book
                                    InkRow { width: column.width; sheet: leaf }
                                }
                            }

                            Rectangle {
                                id: caret
                                property Item host: null
                                readonly property bool nib: host !== null && host.ink.writing
                                readonly property rect r: host ? host.edit.cursorRectangle : Qt.rect(0, 0, 0, 38)
                                readonly property real cx: host ? host.edit.x + (nib ? host.ink.tip.x : r.x + 0.5) : 44
                                readonly property real cy: host ? host.y + host.edit.y + (nib ? host.ink.tip.y : r.y + r.height / 2) : 0
                                property real px: 44
                                property real py: 0
                                property real drop: nib ? 1 : 0
                                x: px - width / 2
                                y: py - height / 2
                                width: 2 + 2.6 * drop
                                height: 24 - 19.4 * drop
                                radius: width / 2
                                color: Colors.mix(leaf.tone, Qt.rgba(1, 1, 1, 1), 0.45)
                                FrameAnimation {
                                    running: root.shown && (Math.abs(caret.cx - caret.px) > 0.05 || Math.abs(caret.cy - caret.py) > 0.05)
                                    onTriggered: {
                                        const k = 1 - Math.exp(-Math.min(0.05, frameTime) * (caret.nib ? 90 : 20));
                                        const dx = caret.cx - caret.px, dy = caret.cy - caret.py;
                                        caret.px = Math.abs(dx) < 0.1 ? caret.cx : caret.px + dx * k;
                                        caret.py = Math.abs(dy) < 0.1 ? caret.cy : caret.py + dy * k;
                                    }
                                }
                                Behavior on drop { NumberAnimation { duration: 160; easing.type: Easing.InOutSine } }
                            }
                        }

                        InkDrops {
                            id: rain
                            anchors.fill: parent
                            tint: leaf.tone
                            onLanded: (x, y, v) => leaf.ring(rain, x, y - 4, Math.min(3.4, 1.6 + v / 900))
                        }
                    }
                }
            }
        }
    }
}
