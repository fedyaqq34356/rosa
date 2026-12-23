pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import "root:/services"

Singleton {
    id: root

    property var books: []
    property bool shown: false
    readonly property string place: "special:shelf"
    readonly property int most: 7

    Component.onCompleted: Wins.fetch(list => root.books = list.filter(w => w.workspace.name === root.place).slice(0, root.most).map(w => root.book(w, false)))

    function book(w, fresh) {
        return { address: w.address, title: w.title || w.class, cls: w.class, ws: w.workspace.id > 0 ? "" + w.workspace.id : "", x: w.at[0], y: w.at[1], w: w.size[0], h: w.size[1], floating: w.floating, fresh: fresh, home: false };
    }
    function dropped() {
        if (once.running) return;
        once.start();
        root.put();
    }
    Timer { id: once; interval: 300 }
    function put() {
        if (IslandBus.locked) return;
        Wins.fetch(list => {
            const w = list.filter(o => o.mapped && !o.hidden && o.workspace.id > 0).sort((a, b) => a.focusHistoryID - b.focusHistoryID)[0];
            if (!w || "" + w.workspace.id !== Wins.activeWs || w.fullscreen || root.books.some(b => b.address === w.address)) return;
            if (root.books.length >= root.most) { IslandBus.failed("󰂺", I18n.t("shelf.full")); return; }
            root.books = root.books.concat([root.book(w, true)]);
        });
    }
    function stow(b) {
        Wins.ghostly(b.address, 500);
        Wins.hide(b.address, "shelf");
        b.fresh = false;
        Sfx.tapAlt();
    }
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "activespecial" && e.data.startsWith(root.place + ",")) Wins.unveil(root.place, Wins.activeWs);
            else if (e.name === "movewindowv2") {
                const p = e.data.split(",");
                if (p.slice(2).join(",") === root.place) return;
                const b = root.books.find(o => Wins.clean(o.address) === Wins.clean(p[0]));
                if (b && !b.fresh && !b.home) { Wins.solid(b.address); Wins.doze(b.address); root.drop(b); }
            }
        }
    }
    function back(b, ready) {
        b.home = true;
        Wins.ghostly(b.address, 1600);
        Wins.bringWhole(b.address, Wins.activeWs);
        Wins.focus(b.address);
        settle.jobs = settle.jobs.concat([{ b: b, ready: ready }]);
        settle.restart();
    }
    Timer {
        id: settle
        property var jobs: []
        interval: 110
        onTriggered: Wins.fetch(list => {
            const all = settle.jobs;
            settle.jobs = [];
            for (const j of all) {
                const w = list.find(o => o.address === j.b.address);
                Wins.doze(j.b.address);
                j.ready(w ? Qt.rect(w.at[0], w.at[1], w.size[0], w.size[1]) : null);
            }
        })
    }
    function drop(b) { root.books = root.books.filter(o => o !== b); }
}
