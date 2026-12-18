import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import Qt.labs.folderlistmodel
import "root:/design"
import "root:/reusables"
import "root:/services"

Scope {
    id: root

    property bool shown: false
    property var screenOverride: null

    readonly property string home: Quickshell.env("HOME")
    readonly property string trashDir: root.home + "/.local/share/Trash/files"
    readonly property bool inTrash: root.dir === root.trashDir

    property string dir: root.home
    property var back: []
    property var fwd: []

    property bool hidden: false
    property bool grid: false
    property bool side: true
    property string sortBy: "name"
    property bool reversed: false

    property string filter: ""
    property var vis: []
    readonly property int count: root.filter !== "" ? root.vis.length : fm.count

    property int cur: 0
    property var marks: ({})
    property int markCount: 0
    property int anchor: -1

    property var clip: ({ paths: [], cut: false })

    property string prompt: ""
    property string promptFor: ""
    property bool help: false
    property bool menu: false
    property real menuX: 0
    property real menuY: 0
    property bool menuOnItem: false

    property int busy: 0
    property string toast: ""

    property real navAt: 0
    property int navDir: 0
    property string pendingSelect: ""

    property var places: []
    property var drives: []

    property bool pinned: false
    property bool dragging: false
    property bool pressHeld: false
    property var dragPaths: []
    property var dragGrab: null
    property string dropAt: ""
    property bool dropCopy: false
    property bool dropOutside: false
    property string springKey: ""
    property var springAct: null
    property real springT: 0

    readonly property string stageDir: root.home + "/Downloads/.drag"
    readonly property var openDirs: ["Downloads", "Desktop", "Documents", "Pictures", "Videos", "Music", "Files"]
        .map(d => root.home + "/" + d)
    property var dragUris: []

    function sandboxOk(p) {
        return root.openDirs.some(d => p.startsWith(d + "/")) && !p.startsWith(root.stageDir + "/");
    }

    readonly property string stageSh: '
        d=$1; shift
        mkdir -p -- "$d" || exit 1
        find "$d" -mindepth 1 -maxdepth 1 -mmin +360 -exec rm -rf -- {} + 2>/dev/null
        s="$d/$(date +%s%N)"; mkdir -p -- "$s"
        for p; do
            n=${p##*/}; t="$s/$n"
            if cp -al -- "$p" "$t" 2>/dev/null; then printf "%s\n" "$t"
            else rm -rf -- "$t"; printf "%s\n" "$p"; fi
        done'

    function beginDrag(paths) {
        if (root.dragging || paths.length === 0) return;
        root.menu = false;
        root.dragPaths = paths;
        root.dragging = true;
        if (paths.every(p => root.sandboxOk(p))) {
            root.dragUris = paths;
            root.launchDrag();
            return;
        }
        const st = stageProc.createObject(root, { command: ["sh", "-c", root.stageSh, "sh", root.stageDir].concat(paths) });
        st.done.connect((out) => {
            const got = out.split("\n").filter(x => x !== "");
            root.dragUris = got.length === paths.length ? got : paths;
            st.destroy();
            root.launchDrag();
        });
        st.running = true;
    }
    Component {
        id: stageProc
        Process {
            id: sp
            signal done(string out)
            stdout: StdioCollector { onStreamFinished: sp.done(this.text) }
        }
    }
    function launchDrag() {
        if (!root.dragging) return;
        ghost.grabToImage((r) => {
            if (!root.pressHeld) { root.endDrag(); return; }
            root.dragGrab = r;
            dragProxy.Drag.imageSource = r.url;
            dragProxy.Drag.hotSpot = Qt.point(22, 22);
            dragProxy.Drag.active = true;
        });
    }
    function endDrag() {
        root.dragging = false;
        root.pressHeld = false;
        root.dragGrab = null;
        root.springOver("", null);
        root.dropAt = "";
        Qt.callLater(() => dragProxy.Drag.active = false);
    }

    function springOver(key, act) {
        if (key === root.springKey) return;
        root.springKey = key;
        root.springAct = act;
        springAnim.stop();
        root.springT = 0;
        if (key !== "" && act) springAnim.start();
    }
    NumberAnimation {
        id: springAnim
        target: root; property: "springT"; from: 0; to: 1; duration: 850
        onFinished: {
            const a = root.springAct;
            root.springKey = "";
            root.springAct = null;
            root.springT = 0;
            if (a) Qt.callLater(a);
        }
    }
    function hoverDrop(path, d) {
        root.dropAt = path;
        root.dropCopy = !!d && d.proposedAction === Qt.CopyAction;
        root.dropOutside = !root.dragging;
    }
    function leaveDrop(path) {
        if (root.dropAt === path) root.dropAt = "";
    }
    function dropNamed(p) {
        if (p === root.trashDir) return I18n.t("ex.pTrash");
        if (p === root.home) return I18n.t("ex.pHome");
        if (p === "/") return "/";
        const b = root.baseOf(p);
        return root.parentOf(p) === root.home && root.placeNames[b] ? I18n.t(root.placeNames[b]) : b;
    }

    property real listW: 0
    readonly property real colSize: root.listW >= 330 ? root.listW - 96 : -1
    readonly property real colDate: root.listW >= 560 ? root.listW - 270 : -1
    readonly property real nameW: Math.max(40, (root.colDate > 0 ? root.colDate : root.colSize > 0 ? root.colSize : root.listW - 8) - 54 - 16)

    readonly property string curPath: root.pathAt(root.cur)
    readonly property bool curIsDir: root.isDirAt(root.cur)

    function toggle() { root.shown ? root.close(true) : root.show(); }
    function focusList() { sink.forceActiveFocus(); }
    function show() {
        root.shown = true;
        Qt.callLater(root.focusList);
        mounts.running = true;
        if (!helpSeen.exists)
            hintFirst.start();
    }
    function close(force) {
        if (!force) {
            if (root.menu) { root.menu = false; return; }
            if (root.help) { root.help = false; return; }
            if (root.prompt !== "") { root.cancelPrompt(); return; }
            if (root.filter !== "") { search.clear(); root.filter = ""; return; }
            if (root.markCount > 0) { root.clearMarks(); return; }
        }
        root.menu = false;
        root.help = false;
        root.prompt = "";
        root.shown = false;
    }
    function openAt(path) {
        root.cd(path, true);
        root.show();
    }

    onShownChanged: Sfx.panel(root.shown)

    function url(p) {
        return "file://" + p.split("/").map(s => encodeURIComponent(s)).join("/");
    }
    function norm(p) {
        if (p.startsWith("~"))
            p = root.home + p.substring(1);
        p = p.replace(/\/+/g, "/");
        if (p.length > 1 && p.endsWith("/"))
            p = p.substring(0, p.length - 1);
        return p === "" ? "/" : p;
    }
    function parentOf(p) {
        const i = p.lastIndexOf("/");
        return i <= 0 ? "/" : p.substring(0, i);
    }
    function baseOf(p) {
        return p.substring(p.lastIndexOf("/") + 1);
    }
    function pretty(p) {
        return p === root.home ? "~" : p.startsWith(root.home + "/") ? "~" + p.substring(root.home.length) : p;
    }

    function cd(p, push) {
        p = root.norm(p);
        if (p === root.dir)
            return;
        if (push !== false) {
            root.back = root.back.concat([root.dir]).slice(-60);
            root.fwd = [];
        }
        root.navDir = p.startsWith(root.dir === "/" ? "/" : root.dir + "/") ? 1 : -1;
        const from = root.dir;
        root.pendingSelect = from.startsWith(p === "/" ? "/" : p + "/")
            ? from.substring(p === "/" ? 1 : p.length + 1).split("/")[0] : "";
        root.filter = "";
        search.clear();
        root.clearMarks();
        root.anchor = -1;
        root.menu = false;
        root.navAt = Date.now();
        root.cur = 0;
        root.dir = p;
    }
    function up() { if (root.dir !== "/") root.cd(root.parentOf(root.dir)); }
    function goBack() {
        if (root.back.length === 0) return;
        const b = root.back.slice();
        const p = b.pop();
        root.back = b;
        root.fwd = root.fwd.concat([root.dir]);
        root.cd(p, false);
    }
    function goFwd() {
        if (root.fwd.length === 0) return;
        const f = root.fwd.slice();
        const p = f.pop();
        root.fwd = f;
        root.back = root.back.concat([root.dir]);
        root.cd(p, false);
    }

    function rowAt(i) { return root.filter !== "" ? root.vis[i] : i; }
    property int rev: 0
    function at(row, role) { root.rev; return fm.get(row, role); }
    function get(i, role) {
        if (i < 0 || i >= root.count) return undefined;
        return root.at(root.rowAt(i), role);
    }
    function pathAt(i) { const v = root.get(i, "filePath"); return v === undefined ? "" : String(v); }
    function nameAt(i) { const v = root.get(i, "fileName"); return v === undefined ? "" : String(v); }
    function isDirAt(i) { return root.get(i, "fileIsDir") === true; }

    function rebuild(keep) {
        const row = keep === true ? root.rowAt(root.cur) : -1;
        if (root.filter === "") {
            root.vis = [];
            return;
        }
        const q = root.filter.toLowerCase();
        const out = [];
        for (let i = 0; i < fm.count; i++) {
            if (String(root.at(i, "fileName")).toLowerCase().indexOf(q) >= 0)
                out.push(i);
        }
        root.vis = out;
        root.cur = Math.max(0, out.indexOf(row));
    }
    onFilterChanged: rebuildLater.restart()
    Timer { id: rebuildLater; interval: 40; onTriggered: root.rebuild() }
    Timer { id: refilterLater; interval: 40; onTriggered: root.rebuild(true) }

    property string holdPath: ""
    function restoreHold() {
        const h = root.holdPath;
        root.holdPath = "";
        if (h === "" || root.parentOf(h) !== root.dir) return;
        for (let i = 0; i < root.count; i++) {
            if (root.pathAt(i) === h) { root.cur = i; return; }
        }
    }
    function pickPending() {
        if (root.pendingSelect === "")
            return;
        for (let i = 0; i < root.count; i++) {
            if (root.nameAt(i) === root.pendingSelect) {
                root.cur = i;
                break;
            }
        }
        root.pendingSelect = "";
    }

    function move(d) {
        if (root.count === 0) return;
        root.cur = Math.max(0, Math.min(root.count - 1, root.cur + d));
    }

    function clearMarks() { root.marks = {}; root.markCount = 0; }
    function setMark(p, on) {
        const m = root.marks;
        if (on) m[p] = true; else delete m[p];
        root.marks = Object.assign({}, m);
        root.markCount = Object.keys(root.marks).length;
    }
    function toggleMark(i) {
        const p = root.pathAt(i);
        if (p !== "") root.setMark(p, !root.marks[p]);
    }
    function markRange(a, b) {
        const m = {};
        for (let i = Math.min(a, b); i <= Math.max(a, b); i++)
            m[root.pathAt(i)] = true;
        root.marks = m;
        root.markCount = Object.keys(m).length;
    }
    function markAll() {
        const m = {};
        for (let i = 0; i < root.count; i++)
            m[root.pathAt(i)] = true;
        root.marks = m;
        root.markCount = root.count;
    }
    function targets() {
        if (root.markCount > 0) return Object.keys(root.marks);
        return root.curPath !== "" ? [root.curPath] : [];
    }

    function click(i, mods) {
        root.menu = false;
        if (root.prompt === "") root.focusList();
        if (mods & Qt.ShiftModifier && root.anchor >= 0) {
            root.markRange(root.anchor, i);
        } else if (mods & Qt.ControlModifier) {
            root.toggleMark(i);
            root.anchor = i;
        } else {
            if (root.markCount > 0) root.clearMarks();
            root.anchor = i;
        }
        root.cur = i;
    }

    function activate(i) {
        if (i === undefined) i = root.cur;
        const p = root.pathAt(i);
        if (p === "") return;
        if (root.isDirAt(i)) {
            root.cd(p);
            return;
        }
        Quickshell.execDetached(["xdg-open", p]);
        root.close(true);
    }

    function say(t) { root.toast = t; toastOff.restart(); }
    Timer { id: toastOff; interval: 2600; onTriggered: root.toast = "" }

    function run(argv, done, errs) {
        root.busy++;
        const p = opProc.createObject(root, { command: argv });
        p.exited.connect((code) => {
            root.busy = Math.max(0, root.busy - 1);
            if (code !== 0) { root.pendingSelect = ""; root.say(errs && errs[code] ? errs[code] : I18n.t("ex.failed")); }
            else if (done) done();
            p.destroy();
        });
        p.running = true;
    }
    Component { id: opProc; Process {} }

    readonly property string pasteSh: '
        d=$1; mode=$2; shift 2
        for s; do
            n=${s##*/}; t="$d/$n"
            if [ -e "$t" ] || [ -L "$t" ]; then
                if [ "$mode" = mv ] && [ "${s%/*}" = "$d" ]; then continue; fi
                stem=$n; ext=""
                if [ ! -d "$s" ]; then case $n in ?*.*) stem=${n%.*}; ext=.${n##*.};; esac; fi
                i=1; while [ -e "$d/$stem ($i)$ext" ]; do i=$((i+1)); done
                t="$d/$stem ($i)$ext"
            fi
            if [ "$mode" = mv ]; then mv -n -- "$s" "$t"; else cp -a -- "$s" "$t"; fi
        done'

    function copy(cut) {
        const t = root.targets();
        if (t.length === 0) return;
        root.clip = { paths: t, cut: cut };
        root.say((cut ? I18n.t("ex.cutN") : I18n.t("ex.copiedN")) + " " + t.length);
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$@" | wl-copy -t text/uri-list', "sh"].concat(t.map(p => root.url(p))));
        root.clearMarks();
    }
    function paste() {
        if (root.clip.paths.length === 0) return;
        const cut = root.clip.cut;
        root.run(["sh", "-c", root.pasteSh, "sh", root.dir, cut ? "mv" : "cp"].concat(root.clip.paths),
                 () => root.say(I18n.t("ex.pasted")));
        if (cut) root.clip = { paths: [], cut: false };
    }
    readonly property string fetchSh: '
        d=$1; shift
        for u; do
            n=${u%%[?#]*}; n=${n%/}; n=${n##*/}
            n=$(printf "%s" "$n" | sed "s/%20/ /g; s/[^A-Za-z0-9._ ()-]/_/g")
            [ -n "$n" ] || n=download
            t="$d/$n"; i=1
            while [ -e "$t" ]; do
                case $n in ?*.*) t="$d/${n%.*} ($i).${n##*.}";; *) t="$d/$n ($i)";; esac
                i=$((i+1))
            done
            curl -fsSL --max-time 120 -o "$t" -- "$u" || { rm -f -- "$t"; exit 1; }
        done'

    function dropInto(dest, urls, copyIt) {
        const paths = [];
        const web = [];
        for (const u of urls) {
            const s = String(u);
            if (s.startsWith("file://"))
                paths.push(decodeURIComponent(s.substring(7)));
            else if (/^https?:\/\//i.test(s))
                web.push(s);
        }
        if (web.length > 0)
            root.run(["sh", "-c", root.fetchSh, "sh", dest].concat(web),
                     () => root.say(I18n.t("ex.fetchedN") + " " + web.length));
        if (dest === root.trashDir) {
            if (paths.length > 0)
                root.run(["gio", "trash", "--"].concat(paths), () => root.say(I18n.t("ex.trashedN") + " " + paths.length));
            return;
        }
        const real = paths.filter(p => p !== dest && !dest.startsWith(p + "/"));
        if (real.length === 0) return;
        root.run(["sh", "-c", root.pasteSh, "sh", dest, copyIt ? "cp" : "mv"].concat(real),
                 () => root.say((copyIt ? I18n.t("ex.copiedN") : I18n.t("ex.movedN")) + " " + real.length));
    }
    function dropEvent(dest, d) {
        const copyIt = d.proposedAction === Qt.CopyAction;
        const urls = root.dragging ? root.dragPaths.map(p => root.url(p)) : (d.hasUrls ? d.urls : []);
        root.springOver("", null);
        root.dropAt = "";
        root.dropInto(dest, urls, copyIt);
        d.accept(copyIt ? Qt.CopyAction : Qt.MoveAction);
    }
    function trash() {
        const t = root.targets();
        if (t.length === 0) return;
        if (root.inTrash) { root.ask("purge"); return; }
        root.run(["gio", "trash", "--"].concat(t), () => root.say(I18n.t("ex.trashedN") + " " + t.length));
        root.clearMarks();
    }
    function purge() {
        const t = root.targets();
        if (t.length === 0) return;
        root.run(["sh", "-c", 'f=$1; shift; for p; do rm -rf -- "$p" || exit 1; [ "${p%/*}" = "$f" ] && rm -f -- "${f%/files}/info/${p##*/}.trashinfo"; done; exit 0',
                  "sh", root.trashDir].concat(t), () => root.say(I18n.t("ex.deletedN") + " " + t.length));
        root.clearMarks();
    }
    function restore() {
        const t = root.targets();
        for (const p of t)
            root.run(["gio", "trash", "--restore", "trash:///" + encodeURIComponent(root.baseOf(p))]);
        root.clearMarks();
    }
    function terminal() { Quickshell.execDetached(["kitty", "--directory", root.dir]); root.close(true); }
    function copyPath() {
        const t = root.targets();
        if (t.length === 0) return;
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$@" | head -c -1 | wl-copy', "sh"].concat(t));
        root.say(I18n.t("ex.pathCopied"));
    }
    function extract() {
        const p = root.curPath;
        const stem = root.baseOf(p).replace(/\.(tar\.(gz|xz|bz2|zst)|tgz|txz|zip|7z|rar|tar|gz|xz|bz2|zst)$/i, "");
        root.pendingSelect = stem;
        root.run(["sh", "-c", 'd="$1/$2"; mkdir -p -- "$d" && bsdtar -xf "$3" -C "$d"', "sh", root.dir, stem, p],
                 () => root.say(I18n.t("ex.extracted")));
    }
    function compress() {
        const t = root.targets().map(p => root.baseOf(p));
        if (t.length === 0) return;
        const name = (t.length === 1 ? t[0] : root.baseOf(root.dir)) + ".zip";
        root.pendingSelect = name;
        root.run(["sh", "-c", 'cd "$1" && n="$2" && shift 2 && bsdtar -a -cf "$n" -- "$@"', "sh", root.dir, name].concat(t),
                 () => root.say(I18n.t("ex.compressed")));
        root.clearMarks();
    }

    function ask(kind) {
        root.menu = false;
        root.help = false;
        if ((kind === "rename" || kind === "purge") && root.targets().length === 0) return;
        if (kind === "new" && root.inTrash) return;
        root.prompt = kind;
        if (kind === "rename") {
            root.promptFor = root.curPath;
            promptField.text = root.baseOf(root.curPath);
            Qt.callLater(() => promptField.selectStem());
        } else if (kind === "path") {
            promptField.text = root.pretty(root.dir) + (root.dir === "/" ? "" : "/");
        } else {
            promptField.text = "";
        }
        if (kind !== "purge") {
            promptField.grab();
            promptGrab.tries = 0;
            promptGrab.restart();
        }
    }
    Timer {
        id: promptGrab
        property int tries: 0
        interval: 30
        repeat: true
        onTriggered: {
            if (root.prompt === "" || root.prompt === "purge" || promptField.focused || ++promptGrab.tries > 20) { stop(); return; }
            promptField.grab();
        }
    }
    function cancelPrompt() { root.prompt = ""; root.focusList(); }
    function commitPrompt(v) {
        const kind = root.prompt;
        root.prompt = "";
        root.focusList();
        if (kind === "purge") { root.purge(); return; }
        v = v.trim();
        if (v === "") return;
        if (kind === "rename") {
            if (v.indexOf("/") >= 0 || v === "." || v === "..") { root.say(I18n.t("ex.badName")); return; }
            const from = root.promptFor;
            const to = root.parentOf(from) + "/" + v;
            if (to === from || from === "") return;
            root.pendingSelect = v;
            root.run(["sh", "-c", 'if [ -e "$2" ] || [ -L "$2" ]; then [ "$(stat -c %i -- "$1")" = "$(stat -c %i -- "$2")" ] || exit 3; fi; mv -T -- "$1" "$2"', "sh", from, to],
                     () => root.say(I18n.t("ex.renamed")), { 3: I18n.t("ex.exists") });
        } else if (kind === "new") {
            const isDir = v.endsWith("/");
            const name = root.norm(isDir ? v.substring(0, v.length - 1) : v).replace(/^\/+/, "");
            if (name === "" || name.split("/").some(s => s === "." || s === "..")) { root.say(I18n.t("ex.badName")); return; }
            const full = root.dir === "/" ? "/" + name : root.dir + "/" + name;
            root.pendingSelect = name.split("/")[0];
            root.run(["sh", "-c", '[ -e "$2" ] || [ -L "$2" ] && exit 3; if [ "$1" = d ]; then mkdir -p -- "$2"; else mkdir -p -- "$(dirname -- "$2")" && : > "$2"; fi', "sh", isDir ? "d" : "f", full],
                     () => root.say(isDir ? I18n.t("ex.madeDir") : I18n.t("ex.madeFile")), { 3: I18n.t("ex.exists") });
        } else if (kind === "path") {
            const p = root.norm(v);
            root.run(["test", "-d", p], () => root.cd(p), { 1: I18n.t("ex.noDir") });
        }
    }

    function human(b) {
        if (b === undefined || b === null) return "";
        const u = ["B", "K", "M", "G", "T"];
        let i = 0;
        let n = Number(b);
        while (n >= 1024 && i < u.length - 1) { n /= 1024; i++; }
        return (i === 0 ? n : n.toFixed(n < 10 ? 1 : 0)) + " " + u[i];
    }
    function when(d) {
        if (!d) return "";
        const now = new Date();
        return d.getFullYear() === now.getFullYear()
            ? Qt.formatDateTime(d, "d MMM  hh:mm") : Qt.formatDateTime(d, "d MMM yyyy");
    }

    readonly property var kinds: ({
        img: /^(jpe?g|png|webp|gif|bmp|svg|avif|tiff?|ico)$/i,
        vid: /^(mp4|mkv|webm|mov|avi|m4v)$/i,
        aud: /^(mp3|flac|ogg|opus|wav|m4a|aac)$/i,
        code: /^(qml|js|ts|py|rs|go|c|cc|cpp|h|hpp|java|kt|lua|sh|zsh|fish|css|html|json|toml|ya?ml|xml|ini|conf|cfg)$/i,
        text: /^(txt|md|log|csv|rst|org|nfo)$/i,
        arc: /^(zip|tar|gz|tgz|xz|txz|bz2|zst|7z|rar)$/i,
        doc: /^(pdf|epub|djvu|docx?|odt|xlsx?|ods|pptx?)$/i
    })
    function kindOf(name, isDir) {
        if (isDir) return "dir";
        const i = name.lastIndexOf(".");
        const s = i > 0 ? name.substring(i + 1) : "";
        for (const k in root.kinds)
            if (root.kinds[k].test(s)) return k;
        return "file";
    }
    function glyphOf(k) {
        return { dir: "󰉋", img: "󰋩", vid: "󰕧", aud: "󰎆", code: "󰅩", text: "󰈙", arc: "󰗄", doc: "󰈦", file: "󰈔" }[k];
    }
    function hueOf(k) {
        return { dir: Colors.accent, img: Colors.good, vid: Colors.warn, aud: Colors.accentAlt,
                 code: Colors.accentAlt, text: Colors.fgDim, arc: Colors.warn, doc: Colors.bad, file: Colors.fgDim }[k];
    }
    function thumbOf(path) {
        return root.home + "/.cache/thumbnails/normal/" + Qt.md5(root.url(path)) + ".png";
    }

    FolderListModel {
        id: fm
        folder: root.url(root.dir)
        showDirsFirst: true
        showHidden: root.hidden
        showDotAndDotDot: false
        caseSensitive: false
        sortCaseSensitive: false
        sortField: root.sortBy === "time" ? FolderListModel.Time
                 : root.sortBy === "size" ? FolderListModel.Size
                 : root.sortBy === "type" ? FolderListModel.Type : FolderListModel.Name
        sortReversed: root.reversed
        onStatusChanged: {
            if (fm.status === FolderListModel.Loading) { root.holdPath = root.curPath; return; }
            if (fm.status !== FolderListModel.Ready) return;
            if (root.filter !== "") root.rebuild();
            root.restoreHold();
            root.pickPending();
        }
        onDataChanged: {
            root.rev++;
            if (root.filter !== "") refilterLater.restart();
            if (root.pendingSelect !== "") pickLater.restart();
        }
        onCountChanged: {
            if (root.filter !== "") refilterLater.restart();
            if (root.pendingSelect !== "") pickLater.restart();
            if (root.cur >= root.count) root.cur = Math.max(0, root.count - 1);
        }
    }
    Timer { id: pickLater; interval: 30; onTriggered: root.pickPending() }

    property string peek: ""
    property bool peekDir: false
    onCurPathChanged: peekLater.restart()
    Timer {
        id: peekLater
        interval: 90
        onTriggered: { root.peek = root.curPath; root.peekDir = root.curIsDir; }
    }

    FolderListModel {
        id: pm
        folder: root.side && root.shown && root.peekDir ? root.url(root.peek) : ""
        showDirsFirst: true
        showHidden: root.hidden
        sortCaseSensitive: false
    }

    Process {
        id: placesProc
        running: true
        command: ["sh", "-c", 'for d in "$@"; do [ -d "$d" ] && echo "$d"; done', "sh",
                  root.home, root.home + "/Desktop", root.home + "/Downloads", root.home + "/Documents",
                  root.home + "/Pictures", root.home + "/Music", root.home + "/Videos", root.home + "/Projects"]
        stdout: StdioCollector {
            onStreamFinished: root.places = this.text.split("\n").filter(s => s !== "")
        }
    }

    Process {
        id: mounts
        command: ["findmnt", "-rn", "-o", "TARGET,SIZE", "-t", "ext4,btrfs,xfs,vfat,exfat,ntfs3,ntfs,fuseblk,f2fs,iso9660"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = [];
                for (const line of this.text.split("\n")) {
                    const f = line.split(" ");
                    const t = (f[0] || "").replace(/\\x20/g, " ");
                    if (t === "" || t === "/" || t === "/home" || t.startsWith("/boot") || t === "/efi"
                        || t.startsWith("/var") || t.startsWith("/nix") || t.startsWith("/.snapshots"))
                        continue;
                    out.push({ path: t, size: f[1] || "" });
                }
                root.drives = out;
            }
        }
    }

    FileView {
        id: helpSeen
        path: Quickshell.statePath("explorer-help-seen")
        property bool exists: false
        onLoaded: helpSeen.exists = true
        printErrors: false
    }
    Timer {
        id: hintFirst
        interval: 700
        onTriggered: {
            root.help = true;
            helpSeen.setText("1");
            helpSeen.exists = true;
        }
    }

    readonly property var placeNames: ({
        "Desktop": "ex.pDesktop", "Downloads": "ex.pDownloads", "Documents": "ex.pDocuments",
        "Pictures": "ex.pPictures", "Music": "ex.pMusic", "Videos": "ex.pVideos", "Projects": "ex.pProjects"
    })
    readonly property var placeGlyphs: ({
        "Desktop": "󰇄", "Downloads": "󰉍", "Documents": "󱧶", "Pictures": "󰉏",
        "Music": "󱍙", "Videos": "󱧺", "Projects": "󰲋"
    })

    IpcHandler {
        target: "explorer"
        function toggle(): void { root.toggle(); }
        function open(path: string): void {
            let p = path;
            if (p.startsWith("file://")) p = decodeURIComponent(p.substring(7));
            root.openAt(p === "" ? root.home : p);
        }
    }

    HyprlandFocusGrab {
        active: root.shown && !root.screenOverride && !root.pinned && !root.dragging
        windows: [win]
        onCleared: root.close(true)
    }

    PanelWindow {
        id: win

        WlrLayershell.namespace: "qs-explorer"
        WlrLayershell.layer: WlrLayer.Overlay

        screen: root.screenOverride || Focus.screen
        visible: root.shown || drip.living
        focusable: !root.screenOverride
        mask: root.pinned || root.dragging ? cardMask : null

        Region { id: cardMask; item: drip.card }

        Item {
            id: dragProxy
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
            Drag.proposedAction: Qt.MoveAction
            Drag.mimeData: ({ "text/uri-list": root.dragUris.map(p => root.url(p)).join("\r\n") + "\r\n" })
            Drag.onDragFinished: root.endDrag()
        }

        Item {
            id: ghost
            x: -2000
            width: ghostRow.implicitWidth + 28
            height: 44
            readonly property string first: root.dragPaths.length > 0 ? root.dragPaths[0] : ""
            readonly property bool firstDir: ghost.first !== "" && root.dragPaths.length === 1 && root.curIsDir && root.curPath === ghost.first
            readonly property string kind: root.dragPaths.length > 1 ? "file" : root.kindOf(root.baseOf(ghost.first), ghost.firstDir)

            Rectangle {
                anchors.fill: parent
                radius: 14
                color: Colors.alpha(Colors.bg, 0.94)
                border.width: 1
                border.color: Colors.alpha(drip.glow, 0.5)
            }
            Row {
                id: ghostRow
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.dragPaths.length > 1 ? "󰈢" : root.glyphOf(ghost.kind)
                    color: root.hueOf(ghost.kind)
                    font.family: Fonts.glyph
                    font.pixelSize: Fonts.large
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 260)
                    elide: Text.ElideMiddle
                    text: root.dragPaths.length > 1 ? I18n.t("ex.dragN") + " " + root.dragPaths.length : root.baseOf(ghost.first)
                    color: Colors.fg
                    font.family: Fonts.display
                    font.pixelSize: Fonts.headingSize
                    font.weight: Font.DemiBold
                }
            }
        }

        anchors { top: true; bottom: true; left: true; right: true }
        exclusiveZone: -1
        color: "transparent"

        IsleScrim {
            anchors.fill: parent
            opacity: root.shown && !root.pinned ? 0.28 : 0
            Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.InOutCubic } }
            MouseArea { anchors.fill: parent; enabled: !root.pinned; onClicked: root.close(true) }
        }

        IsleDrip {
            id: drip
            anchors.fill: parent
            open: root.shown
            cardW: Math.min(1180, win.width - 120)
            cardH: Math.min(700, win.height - 150)
            radius: 34
            glow: root.hueOf(root.kindOf(root.baseOf(root.peek), root.peekDir))

            PhaseHold { active: root.shown; slow: true }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: root.menu = false
            }

            FocusScope {
                id: keys
                anchors.fill: parent
                focus: root.shown

                Item { id: sink; focus: true }

                Keys.onPressed: (ev) => {
                    const c = ev.modifiers & Qt.ControlModifier;
                    const s = ev.modifiers & Qt.ShiftModifier;
                    const a = ev.modifiers & Qt.AltModifier;
                    const k = ev.key;
                    const cols = root.grid ? Math.max(1, gridView.cols) : 1;
                    if (root.prompt === "purge") {
                        if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Y) root.commitPrompt("");
                        else root.cancelPrompt();
                        ev.accepted = true;
                        return;
                    }
                    if (root.prompt !== "") {
                        if (k === Qt.Key_Escape) root.cancelPrompt();
                        else if (k === Qt.Key_Return || k === Qt.Key_Enter) root.commitPrompt(promptField.text);
                        else promptField.grab();
                        ev.accepted = true;
                        return;
                    }
                    if (k === Qt.Key_Escape) root.close(false);
                    else if (k === Qt.Key_F1 || k === Qt.Key_Question || (k === Qt.Key_Slash && s)) root.help = !root.help;
                    else if (root.help) root.help = false;
                    else if (a && k === Qt.Key_Left) root.goBack();
                    else if (a && k === Qt.Key_Right) root.goFwd();
                    else if (a && k === Qt.Key_Up) root.up();
                    else if (c && k === Qt.Key_C) root.copy(false);
                    else if (c && k === Qt.Key_X) root.copy(true);
                    else if (c && k === Qt.Key_V) root.paste();
                    else if (c && k === Qt.Key_A) root.markAll();
                    else if (c && k === Qt.Key_H) root.hidden = !root.hidden;
                    else if (c && k === Qt.Key_L) root.ask("path");
                    else if (c && k === Qt.Key_F) search.grab();
                    else if (c && s && k === Qt.Key_N) root.ask("new");
                    else if (c && k === Qt.Key_1) root.grid = false;
                    else if (c && k === Qt.Key_2) root.grid = true;
                    else if (c) return;
                    else if (k === Qt.Key_Down || k === Qt.Key_J) root.move(cols);
                    else if (k === Qt.Key_Up || k === Qt.Key_K) root.move(-cols);
                    else if ((k === Qt.Key_Right && root.grid) ) root.move(1);
                    else if ((k === Qt.Key_Left && root.grid)) root.move(-1);
                    else if (k === Qt.Key_Right || k === Qt.Key_L) { if (root.curIsDir) root.activate(); }
                    else if (k === Qt.Key_Left || k === Qt.Key_H || k === Qt.Key_Backspace) root.up();
                    else if (k === Qt.Key_Return || k === Qt.Key_Enter) root.activate();
                    else if (k === Qt.Key_PageDown) root.move(10 * cols);
                    else if (k === Qt.Key_PageUp) root.move(-10 * cols);
                    else if (k === Qt.Key_Home || (k === Qt.Key_G && !s)) root.cur = 0;
                    else if (k === Qt.Key_End || (k === Qt.Key_G && s)) root.cur = Math.max(0, root.count - 1);
                    else if (k === Qt.Key_Space) { root.toggleMark(root.cur); root.move(cols === 1 ? 1 : 0); }
                    else if (k === Qt.Key_Delete && s) root.ask("purge");
                    else if (k === Qt.Key_Delete || k === Qt.Key_D) root.trash();
                    else if (k === Qt.Key_R && root.inTrash) root.restore();
                    else if (k === Qt.Key_F2 || k === Qt.Key_R) root.ask("rename");
                    else if (k === Qt.Key_A) root.ask("new");
                    else if (k === Qt.Key_Y) root.copy(false);
                    else if (k === Qt.Key_X) root.copy(true);
                    else if (k === Qt.Key_P) root.paste();
                    else if (k === Qt.Key_Period) root.hidden = !root.hidden;
                    else if (k === Qt.Key_Slash) search.grab();
                    else if (k === Qt.Key_F3 || k === Qt.Key_Tab) root.side = !root.side;
                    else if (k === Qt.Key_F4 || k === Qt.Key_T) root.terminal();
                    else if (k === Qt.Key_AsciiTilde) root.cd(root.home);
                    else if (k === Qt.Key_Menu) { root.menuOnItem = root.count > 0; root.menuX = 300; root.menuY = 200; root.menu = true; }
                    else return;
                    ev.accepted = true;
                }

                Item {
                    id: sidebar
                    width: 214
                    height: parent.height

                    Rectangle { anchors.fill: parent; color: Colors.alpha(Colors.bg, 0.22) }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top; anchors.bottom: parent.bottom
                        anchors.topMargin: 26; anchors.bottomMargin: 26
                        width: 1
                        color: Colors.alpha(Colors.outline, 0.14)
                    }

                    Flickable {
                        anchors.fill: parent
                        anchors.topMargin: 22
                        anchors.bottomMargin: 16
                        contentHeight: sideCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: sideCol
                            x: 12
                            width: sidebar.width - 24
                            spacing: 2

                            Text {
                                leftPadding: 12
                                bottomPadding: 8
                                text: I18n.t("ex.places")
                                color: Colors.fgDim
                                opacity: 0.5
                                font.family: Fonts.mono
                                font.pixelSize: Fonts.tiny
                                font.letterSpacing: 2
                            }

                            Repeater {
                                model: root.places.concat([root.trashDir])
                                ExPlaceRow {
                                    ctl: root
                                    hue: drip.glow
                                    required property var modelData
                                    readonly property string b: root.baseOf(modelData)
                                    path: modelData
                                    glyph: modelData === root.home ? "󰋜" : modelData === root.trashDir ? "󰩹" : (root.placeGlyphs[b] || "󰉋")
                                    label: modelData === root.home ? I18n.t("ex.pHome")
                                         : modelData === root.trashDir ? I18n.t("ex.pTrash")
                                         : (root.placeNames[b] ? I18n.t(root.placeNames[b]) : b)
                                }
                            }

                            Item { width: 1; height: 14 }

                            Text {
                                leftPadding: 12
                                bottomPadding: 8
                                text: I18n.t("ex.drives")
                                color: Colors.fgDim
                                opacity: 0.5
                                font.family: Fonts.mono
                                font.pixelSize: Fonts.tiny
                                font.letterSpacing: 2
                            }

                            ExPlaceRow { ctl: root; hue: drip.glow; path: "/"; glyph: "󰋊"; label: I18n.t("ex.pRoot") }

                            Repeater {
                                model: root.drives
                                ExPlaceRow {
                                    ctl: root
                                    hue: drip.glow
                                    required property var modelData
                                    path: modelData.path
                                    glyph: "󰋊"
                                    label: root.baseOf(modelData.path) || modelData.path
                                    extra: modelData.size
                                }
                            }
                        }
                    }
                }

                Item {
                    id: main
                    x: sidebar.width
                    width: parent.width - sidebar.width
                    height: parent.height

                    Item {
                        id: bar
                        x: 22
                        y: 18
                        width: parent.width - 44
                        height: 44

                        Row {
                            id: navBtns
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            ExNavBtn {
                                hue: drip.glow; glyph: "󰁍"; on: root.back.length > 0; tip: "Alt+←"; onHit: root.goBack()
                                lit: root.springKey === "nav:back"
                                DropArea {
                                    anchors.fill: parent
                                    onEntered: if (root.back.length > 0) root.springOver("nav:back", () => root.goBack())
                                    onExited: root.springOver("", null)
                                }
                            }
                            ExNavBtn {
                                hue: drip.glow; glyph: "󰁔"; on: root.fwd.length > 0; tip: "Alt+→"; onHit: root.goFwd()
                                lit: root.springKey === "nav:fwd"
                                DropArea {
                                    anchors.fill: parent
                                    onEntered: if (root.fwd.length > 0) root.springOver("nav:fwd", () => root.goFwd())
                                    onExited: root.springOver("", null)
                                }
                            }
                            ExNavBtn {
                                hue: drip.glow; glyph: "󰁝"; on: root.dir !== "/"; tip: "Alt+↑"; onHit: root.up()
                                lit: root.springKey === "nav:up"
                                DropArea {
                                    anchors.fill: parent
                                    onEntered: if (root.dir !== "/") root.springOver("nav:up", () => root.up())
                                    onExited: root.springOver("", null)
                                }
                            }
                        }

                        Item {
                            id: crumbs
                            anchors.left: navBtns.right
                            anchors.leftMargin: 14
                            anchors.right: tools.left
                            anchors.rightMargin: 14
                            height: parent.height
                            clip: true

                            readonly property var parts: {
                                const pr = root.pretty(root.dir);
                                const segs = pr.split("/").filter(s => s !== "");
                                const out = [];
                                let acc = pr.startsWith("~") ? root.home : "";
                                if (!pr.startsWith("~")) out.push({ name: "/", path: "/" });
                                for (const s of segs) {
                                    if (s === "~") { out.push({ name: "~", path: root.home }); continue; }
                                    acc = acc + "/" + s;
                                    out.push({ name: s, path: acc });
                                }
                                return out;
                            }

                            TapHandler { onDoubleTapped: root.ask("path") }

                            Row {
                                id: crumbRow
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.min(0, crumbs.width - crumbRow.width)
                                spacing: 2
                                Behavior on x { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }

                                Repeater {
                                    model: crumbs.parts
                                    Row {
                                        id: crumb
                                        required property var modelData
                                        required property int index
                                        readonly property bool last: index === crumbs.parts.length - 1
                                        spacing: 2
                                        Text {
                                            visible: crumb.index > 0 && crumbs.parts[crumb.index - 1].name !== "/"
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "/"
                                            color: Colors.fgDim
                                            opacity: 0.3
                                            font.family: Fonts.mono
                                            font.pixelSize: Fonts.medium
                                        }
                                        Rectangle {
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: ct.implicitWidth + 14
                                            height: 30
                                            radius: 10
                                            color: cdrop.containsDrag && !crumb.last ? Colors.alpha(Colors.good, 0.18)
                                                 : Colors.alpha(Colors.fgDim, ch.hovered && !crumb.last ? 0.08 : 0)
                                            HoverHandler { id: ch; cursorShape: Qt.PointingHandCursor }
                                            TapHandler { onTapped: root.cd(crumb.modelData.path) }
                                            DropArea {
                                                id: cdrop
                                                anchors.fill: parent
                                                enabled: !crumb.last
                                                onEntered: (d) => { root.hoverDrop(crumb.modelData.path, d); root.springOver("crumb:" + crumb.modelData.path, () => root.cd(crumb.modelData.path)); }
                                                onPositionChanged: (d) => root.hoverDrop(crumb.modelData.path, d)
                                                onExited: { root.leaveDrop(crumb.modelData.path); root.springOver("", null); }
                                                onDropped: (d) => root.dropEvent(crumb.modelData.path, d)
                                            }
                                            Text {
                                                id: ct
                                                anchors.centerIn: parent
                                                text: crumb.modelData.name
                                                color: crumb.last ? Colors.fg : Colors.fgDim
                                                opacity: crumb.last ? 1 : 0.65
                                                font.family: Fonts.display
                                                font.pixelSize: crumb.last ? Fonts.larger : Fonts.medium
                                                font.weight: crumb.last ? Font.DemiBold : Font.Normal
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Row {
                            id: tools
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6

                            Field {
                                id: search
                                width: search.focused || search.text !== "" ? 240 : 170
                                height: 34
                                placeholder: I18n.t("ex.find")
                                tint: Colors.accent
                                Behavior on width { NumberAnimation { duration: 360; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }
                                onTextChanged: root.filter = search.text
                                onAccepted: root.focusList()
                                Keys.onEscapePressed: { search.clear(); root.focusList(); }
                                Keys.onDownPressed: root.focusList()
                            }
                            ExNavBtn { hue: drip.glow; glyph: root.grid ? "󰕰" : "󰉹"; on: true; tip: root.grid ? I18n.t("ex.list") : I18n.t("ex.grid"); onHit: root.grid = !root.grid }
                            ExNavBtn { hue: drip.glow; glyph: root.hidden ? "󰈈" : "󰈉"; on: true; lit: root.hidden; tip: I18n.t("ex.hidden") + "  Ctrl+H"; onHit: root.hidden = !root.hidden }
                            ExNavBtn { hue: drip.glow; glyph: "󰍜"; on: true; lit: root.side; tip: I18n.t("ex.preview") + "  Tab"; onHit: root.side = !root.side }
                            ExNavBtn { hue: drip.glow; glyph: root.pinned ? "󰐃" : "󰤱"; on: true; lit: root.pinned; tip: I18n.t("ex.pin"); onHit: root.pinned = !root.pinned }
                            ExNavBtn { hue: drip.glow; glyph: "󰋖"; on: true; lit: root.help; tip: I18n.t("ex.keys") + "  ?"; onHit: root.help = !root.help }
                        }
                    }

                    Item {
                        id: body
                        x: 14
                        y: bar.y + bar.height + 12
                        width: parent.width - 28
                        height: parent.height - y - foot.height - 8

                        property real shift: 0
                        property real fade: 1
                        transform: Translate { x: body.shift }
                        opacity: body.fade

                        Connections {
                            target: root
                            function onDirChanged() {
                                slide.stop();
                                body.shift = 34 * root.navDir;
                                body.fade = 0.35;
                                slide.start();
                            }
                        }
                        ParallelAnimation {
                            id: slide
                            NumberAnimation { target: body; property: "shift"; to: 0; duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo }
                            NumberAnimation { target: body; property: "fade"; to: 1; duration: 260; easing.type: Easing.OutCubic }
                        }

                        Item {
                            id: listArea
                            width: root.side ? parent.width - 316 : parent.width
                            height: parent.height
                            Behavior on width { NumberAnimation { duration: 380; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }

                            MouseArea {
                                id: lassoMa
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                property bool on: false
                                property real x0: 0
                                property real y0: 0
                                property real cy0: 0
                                property real x1: 0
                                property real y1: 0
                                property var base: ({})
                                readonly property Flickable view: root.grid ? gridView : listView
                                readonly property real topY: root.grid ? 0 : head.height

                                function sweep() {
                                    const v = lassoMa.view;
                                    const ay = lassoMa.y0 + lassoMa.cy0 - v.contentY;
                                    const l = Math.min(lassoMa.x0, lassoMa.x1), r = Math.max(lassoMa.x0, lassoMa.x1);
                                    const t = Math.min(ay, lassoMa.y1), b = Math.max(ay, lassoMa.y1);
                                    const m = Object.assign({}, lassoMa.base);
                                    const cols = root.grid ? Math.max(1, gridView.cols) : 1;
                                    const cw = root.grid ? gridView.cellWidth : listView.width;
                                    const chh = root.grid ? gridView.cellHeight : 36;
                                    for (let i = 0; i < root.count; i++) {
                                        const ix = (i % cols) * cw + 4;
                                        const iy = lassoMa.topY + Math.floor(i / cols) * chh - v.contentY + v.originY + 4;
                                        if (ix < r && ix + cw - 8 > l && iy < b && iy + chh - 8 > t)
                                            m[root.pathAt(i)] = true;
                                    }
                                    root.marks = m;
                                    root.markCount = Object.keys(m).length;
                                }

                                onPressed: (m) => {
                                    if (m.button !== Qt.LeftButton) return;
                                    root.menu = false;
                                    if (root.prompt === "") root.focusList();
                                    lassoMa.x0 = lassoMa.x1 = m.x;
                                    lassoMa.y0 = lassoMa.y1 = m.y;
                                    lassoMa.cy0 = lassoMa.view.contentY;
                                    lassoMa.base = (m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)) ? Object.assign({}, root.marks) : {};
                                }
                                onPositionChanged: (m) => {
                                    if (!(m.buttons & Qt.LeftButton)) return;
                                    lassoMa.x1 = Math.max(0, Math.min(width, m.x));
                                    lassoMa.y1 = m.y;
                                    if (!lassoMa.on && Math.hypot(m.x - lassoMa.x0, m.y - lassoMa.y0) > 8)
                                        lassoMa.on = true;
                                    if (lassoMa.on) lassoMa.sweep();
                                }
                                onReleased: { lassoMa.on = false; lassoEdge.stop(); }
                                onCanceled: { lassoMa.on = false; lassoEdge.stop(); }
                                onClicked: (m) => {
                                    if (m.button === Qt.RightButton) {
                                        const p = mapToItem(drip.face, m.x, m.y);
                                        root.menuOnItem = false;
                                        root.menuX = p.x; root.menuY = p.y; root.menu = true;
                                    } else if (Math.hypot(m.x - lassoMa.x0, m.y - lassoMa.y0) <= 8) {
                                        root.menu = false;
                                        root.clearMarks();
                                    }
                                }

                                Timer {
                                    id: lassoEdge
                                    interval: 30
                                    repeat: true
                                    running: lassoMa.on && (lassoMa.y1 < lassoMa.topY + 24 || lassoMa.y1 > lassoMa.height - 24)
                                    onTriggered: {
                                        const v = lassoMa.view;
                                        const dy = lassoMa.y1 < lassoMa.topY + 24 ? -14 : 14;
                                        const max = Math.max(v.originY, v.originY + v.contentHeight - v.height);
                                        v.contentY = Math.max(v.originY, Math.min(max, v.contentY + dy));
                                        lassoMa.sweep();
                                    }
                                }
                            }

                            DropArea {
                                id: areaDrop
                                anchors.fill: parent
                                onEntered: (d) => root.hoverDrop(root.dir, d)
                                onPositionChanged: (d) => { if (root.dropAt === "") root.hoverDrop(root.dir, d); }
                                onExited: root.leaveDrop(root.dir)
                                onDropped: (d) => root.dropEvent(root.dir, d)
                            }

                            Item {
                                id: head
                                visible: !root.grid
                                width: parent.width
                                height: root.grid ? 0 : 28

                                ExSortHead { ctl: root; hue: drip.glow; x: 50; label: I18n.t("ex.name"); key: "name" }
                                ExSortHead { ctl: root; hue: drip.glow; visible: root.colDate > 0; x: root.colDate; label: I18n.t("ex.modified"); key: "time" }
                                ExSortHead { ctl: root; hue: drip.glow; visible: root.colSize > 0; x: root.colSize; label: I18n.t("ex.size"); key: "size" }
                            }

                            ListView {
                                id: listView
                                visible: !root.grid
                                y: head.height
                                width: parent.width
                                height: parent.height - head.height
                                onWidthChanged: root.listW = width
                                Component.onCompleted: root.listW = width
                                clip: true
                                interactive: false
                                model: root.grid ? 0 : (root.filter !== "" ? root.vis.length : fm)
                                currentIndex: root.cur
                                highlightFollowsCurrentItem: false
                                cacheBuffer: 200
                                boundsBehavior: Flickable.StopAtBounds
                                onCurrentIndexChanged: listView.positionViewAtIndex(root.cur, ListView.Contain)

                                WheelHandler {
                                    onWheel: (ev) => scroller.by(listView, -(ev.angleDelta.y || ev.pixelDelta.y) * 0.9)
                                }

                                highlight: Item {
                                    width: listView.width
                                    height: listView.height
                                    readonly property Item ci: listView.currentItem
                                    property real edgeA: ci ? ci.y : 0
                                    property real edgeB: ci ? ci.y + ci.height : 0
                                    Behavior on edgeA { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }
                                    Behavior on edgeB { NumberAnimation { duration: 190; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }
                                    Rectangle {
                                        visible: root.count > 0
                                        x: 4
                                        y: Math.min(parent.edgeA, parent.edgeB - 34)
                                        width: parent.width - 8
                                        height: Math.abs(parent.edgeB - parent.edgeA) < 34 ? 34 : Math.abs(parent.edgeB - parent.edgeA)
                                        radius: 11
                                        color: Colors.alpha(drip.glow, 0.15)
                                        border.width: 1
                                        border.color: Colors.alpha(drip.glow, 0.32)
                                    }
                                }

                                delegate: rowComp
                            }

                            GridView {
                                id: gridView
                                visible: root.grid
                                width: parent.width
                                height: parent.height
                                clip: true
                                interactive: false
                                readonly property int cols: Math.max(1, Math.floor(gridView.width / gridView.cellWidth))
                                cellWidth: Math.floor(gridView.width / Math.max(1, Math.floor(gridView.width / 128)))
                                cellHeight: 132
                                model: root.grid ? (root.filter !== "" ? root.vis.length : fm) : 0
                                currentIndex: root.cur
                                highlightFollowsCurrentItem: false
                                cacheBuffer: 264
                                onCurrentIndexChanged: gridView.positionViewAtIndex(root.cur, GridView.Contain)

                                WheelHandler {
                                    onWheel: (ev) => scroller.by(gridView, -(ev.angleDelta.y || ev.pixelDelta.y) * 0.9)
                                }

                                highlight: Rectangle {
                                    readonly property Item ci: gridView.currentItem
                                    visible: root.count > 0 && !!ci
                                    x: ci ? ci.x + 4 : 0
                                    y: ci ? ci.y + 4 : 0
                                    width: gridView.cellWidth - 8
                                    height: gridView.cellHeight - 8
                                    radius: 16
                                    color: Colors.alpha(drip.glow, 0.15)
                                    border.width: 1
                                    border.color: Colors.alpha(drip.glow, 0.32)
                                    Behavior on x { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }
                                    Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }
                                }

                                delegate: cellComp
                            }

                            Column {
                                anchors.centerIn: parent
                                visible: root.count === 0 && fm.status === FolderListModel.Ready
                                spacing: 8
                                opacity: 0.5
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.filter !== "" ? "󰍉" : "󰉖"
                                    color: Colors.fgDim
                                    font.family: Fonts.glyph
                                    font.pixelSize: 40
                                }
                                Text {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: root.filter !== "" ? I18n.t("ex.noMatch") : I18n.t("ex.empty")
                                    color: Colors.fgDim
                                    font.family: Fonts.mono
                                    font.pixelSize: Fonts.small
                                }
                            }

                            Rectangle {
                                visible: lassoMa.on
                                readonly property real ay: lassoMa.y0 + lassoMa.cy0 - lassoMa.view.contentY
                                x: Math.min(lassoMa.x0, lassoMa.x1)
                                y: Math.max(lassoMa.topY, Math.min(ay, lassoMa.y1))
                                width: Math.abs(lassoMa.x1 - lassoMa.x0)
                                height: Math.min(lassoMa.height, Math.max(ay, lassoMa.y1)) - y
                                radius: 8
                                color: Colors.alpha(drip.glow, 0.10)
                                border.width: 1
                                border.color: Colors.alpha(drip.glow, 0.55)
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: 18
                                color: Colors.alpha(Colors.good, areaDrop.containsDrag && root.dropAt === root.dir ? 0.05 : 0)
                                border.width: 2
                                border.color: Colors.alpha(Colors.good, areaDrop.containsDrag && root.dropAt === root.dir ? 0.5 : 0)
                                Behavior on color { ColorAnimation { duration: 200 } }
                                Behavior on border.color { ColorAnimation { duration: 200 } }
                            }
                        }

                        Item {
                            id: previewPane
                            x: parent.width - 300
                            width: 300
                            height: parent.height
                            opacity: root.side ? 1 : 0
                            visible: opacity > 0.01
                            Behavior on opacity { NumberAnimation { duration: 240 } }

                            Rectangle {
                                anchors.fill: parent
                                radius: 22
                                color: Colors.alpha(Colors.bgAlt, 0.22)
                                border.width: 1
                                border.color: Colors.alpha(Colors.outline, 0.10)
                            }

                            Loader {
                                anchors.fill: parent
                                anchors.margins: 16
                                active: previewPane.visible && root.peek !== ""
                                sourceComponent: previewComp
                            }
                        }
                    }

                    Item {
                        id: foot
                        x: 22
                        width: parent.width - 44
                        height: 40
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6

                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 14

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.count + " " + I18n.t("ex.items")
                                      + (root.markCount > 0 ? "  ·  " + root.markCount + " " + I18n.t("ex.marked") : "")
                                color: root.markCount > 0 ? Colors.accent : Colors.fgDim
                                opacity: 0.75
                                font.family: Fonts.mono
                                font.features: Fonts.nums
                                font.pixelSize: Fonts.tiny
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.clip.paths.length > 0
                                text: (root.clip.cut ? "󰆐 " : "󰆏 ") + root.clip.paths.length + "  ·  P / Ctrl+V"
                                color: Colors.accentAlt
                                opacity: 0.85
                                font.family: Fonts.mono
                                font.pixelSize: Fonts.tiny
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: root.busy > 0
                                text: "󰔟 " + I18n.t("ex.working")
                                color: Colors.warn
                                font.family: Fonts.mono
                                font.pixelSize: Fonts.tiny
                                SequentialAnimation on opacity {
                                    running: root.busy > 0
                                    loops: Animation.Infinite
                                    NumberAnimation { to: 0.35; duration: 500 }
                                    NumberAnimation { to: 1; duration: 500 }
                                }
                            }
                        }

                        Row {
                            id: hints
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 14

                            readonly property var list: root.toast !== "" || root.dropAt !== "" ? []
                                : root.dragging ? [["Ctrl", I18n.t("ex.hDragCopy")], ["Esc", I18n.t("ex.hDragCancel")]]
                                : root.filter !== "" ? [["Enter", I18n.t("ex.hOpen")], ["Esc", I18n.t("ex.hClear")], ["↓", I18n.t("ex.hToList")]]
                                : root.inTrash ? [["Del", I18n.t("ex.hPurge")], ["R", I18n.t("ex.hRestore")], ["?", I18n.t("ex.hAll")]]
                                : root.markCount > 0 ? [["Ctrl+C", I18n.t("ex.hCopy")], ["Ctrl+X", I18n.t("ex.hCut")], ["Del", I18n.t("ex.hTrash")], ["Esc", I18n.t("ex.hUnmark")]]
                                : root.curIsDir ? [["Enter", I18n.t("ex.hEnter")], ["Backspace", I18n.t("ex.hUp")], ["/", I18n.t("ex.hFind")], ["F2", I18n.t("ex.hRename")], ["?", I18n.t("ex.hAll")]]
                                : [["Enter", I18n.t("ex.hOpen")], ["Space", I18n.t("ex.hMark")], ["/", I18n.t("ex.hFind")], ["F2", I18n.t("ex.hRename")], ["?", I18n.t("ex.hAll")]]

                            Repeater {
                                model: hints.list
                                Row {
                                    required property var modelData
                                    spacing: 6
                                    ExKeyCap { anchors.verticalCenter: parent.verticalCenter; label: parent.modelData[0] }
                                    Text {
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: parent.modelData[1]
                                        color: Colors.fgDim
                                        opacity: 0.6
                                        font.family: Fonts.mono
                                        font.pixelSize: Fonts.tiny
                                    }
                                }
                            }

                            Text {
                                visible: root.toast !== ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: root.toast
                                color: Colors.good
                                font.family: Fonts.mono
                                font.pixelSize: Fonts.small
                            }
                        }
                    }

                    Rectangle {
                        id: dropPill
                        readonly property bool on: root.dropAt !== ""
                        property string at: ""
                        property bool copy: false
                        Connections {
                            target: root
                            function onDropAtChanged() { if (root.dropAt !== "") dropPill.at = root.dropAt; }
                            function onDropCopyChanged() { if (root.dropAt !== "") dropPill.copy = root.dropCopy; }
                        }
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: dropPill.on ? parent.height - height - 54 : parent.height - height - 34
                        width: dropCol.implicitWidth + 40
                        height: dropCol.implicitHeight + 20
                        radius: height / 2
                        color: Colors.alpha(Colors.bg, 0.96)
                        border.width: 1
                        border.color: Colors.alpha(dropPill.at === root.trashDir ? Colors.bad : Colors.good, 0.5)
                        opacity: dropPill.on ? 1 : 0
                        visible: opacity > 0.01
                        Behavior on y { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }
                        Behavior on opacity { NumberAnimation { duration: 180 } }

                        Column {
                            id: dropCol
                            anchors.centerIn: parent
                            spacing: 2
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: dropPill.at === root.trashDir ? "󰩹  " + I18n.t("ex.dropTrash")
                                    : (dropPill.copy ? "󰆏  " + I18n.t("ex.dropCopy") : "󰆐  " + I18n.t("ex.dropMove"))
                                      + " «" + root.dropNamed(dropPill.at) + "»"
                                color: Colors.fg
                                font.family: Fonts.display
                                font.pixelSize: Fonts.headingSize
                                font.weight: Font.DemiBold
                            }
                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                visible: dropPill.at !== root.trashDir
                                text: root.springKey !== "" ? I18n.t("ex.dropHold") : root.dragging ? I18n.t("ex.dropCtrl") : I18n.t("ex.dropRelease")
                                color: Colors.fgDim
                                opacity: 0.6
                                font.family: Fonts.mono
                                font.pixelSize: Fonts.tiny
                            }
                        }
                    }

                    Rectangle {
                        id: promptCard
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(560, parent.width - 80)
                        height: root.prompt === "purge" ? 92 : 104
                        y: root.prompt !== "" ? parent.height - height - 58 : parent.height + 20
                        radius: 22
                        color: Colors.alpha(Colors.bg, 0.96)
                        border.width: 1
                        border.color: Colors.alpha(root.prompt === "purge" ? Colors.bad : drip.glow, 0.35)
                        opacity: root.prompt !== "" ? 1 : 0
                        visible: root.prompt !== "" || opacity > 0.01
                        Behavior on y { NumberAnimation { duration: 420; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.expo } }
                        Behavior on opacity { NumberAnimation { duration: 200 } }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onPressed: if (root.prompt !== "purge") promptField.grab()
                        }

                        Text {
                            x: 20
                            y: 14
                            text: root.prompt === "rename" ? I18n.t("ex.qRename")
                                : root.prompt === "new" ? I18n.t("ex.qNew")
                                : root.prompt === "path" ? I18n.t("ex.qPath")
                                : root.prompt === "purge" ? I18n.t("ex.qPurge") + " " + root.targets().length + "?"
                                : ""
                            color: root.prompt === "purge" ? Colors.bad : Colors.fgDim
                            opacity: 0.85
                            font.family: Fonts.mono
                            font.pixelSize: Fonts.small
                        }

                        Text {
                            visible: root.prompt === "purge"
                            x: 20
                            y: 46
                            text: I18n.t("ex.qPurgeHint")
                            color: Colors.fgDim
                            opacity: 0.6
                            font.family: Fonts.mono
                            font.pixelSize: Fonts.tiny
                        }

                        Field {
                            id: promptField
                            visible: root.prompt !== "purge"
                            x: 14
                            y: 44
                            width: parent.width - 28
                            height: 44
                            tint: drip.glow
                            placeholder: root.prompt === "new" ? I18n.t("ex.qNewHint") : ""
                            onAccepted: (v) => root.commitPrompt(v)
                            Keys.onEscapePressed: root.cancelPrompt()
                            Keys.onReturnPressed: (ev) => ev.accepted = true
                            Keys.onEnterPressed: (ev) => ev.accepted = true
                        }
                    }
                }

                Item {
                    id: menuLayer
                    anchors.fill: parent
                    visible: root.menu

                    readonly property var entries: root.menuOnItem
                        ? (root.inTrash
                            ? [["󰑓", I18n.t("ex.mRestore"), "", () => root.restore()],
                               ["󰆴", I18n.t("ex.mPurge"), "Shift+Del", () => root.ask("purge")]]
                            : [["󰏌", I18n.t("ex.mOpen"), "Enter", () => root.activate()],
                               ["󰆏", I18n.t("ex.mCopy"), "Ctrl+C", () => root.copy(false)],
                               ["󰆐", I18n.t("ex.mCut"), "Ctrl+X", () => root.copy(true)],
                               ["󰑕", I18n.t("ex.mRename"), "F2", () => root.ask("rename")],
                               ["󰅍", I18n.t("ex.mPath"), "", () => root.copyPath()]]
                              .concat(root.kindOf(root.baseOf(root.curPath), root.curIsDir) === "arc"
                                      ? [["󰛫", I18n.t("ex.mExtract"), "", () => root.extract()]]
                                      : [["󰗄", I18n.t("ex.mZip"), "", () => root.compress()]])
                              .concat([["󰩹", I18n.t("ex.mTrash"), "Del", () => root.trash()]]))
                        : [["󰆒", I18n.t("ex.mPaste"), "Ctrl+V", () => root.paste()],
                           ["󰉗", I18n.t("ex.mNew"), "A", () => root.ask("new")],
                           ["󰆍", I18n.t("ex.mTerm"), "F4", () => root.terminal()],
                           [root.hidden ? "󰈉" : "󰈈", root.hidden ? I18n.t("ex.mHide") : I18n.t("ex.mShow"), "Ctrl+H", () => root.hidden = !root.hidden]]
                          .concat(root.inTrash ? [["󰩺", I18n.t("ex.mEmpty"), "", () => root.run(["gio", "trash", "--empty"])]] : [])

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: root.menu = false
                    }

                    Rectangle {
                        id: menuCard
                        x: Math.min(root.menuX, menuLayer.width - width - 12)
                        y: Math.min(root.menuY, menuLayer.height - height - 12)
                        width: 250
                        height: menuCol.implicitHeight + 12
                        radius: 16
                        color: Colors.alpha(Colors.bg, 0.97)
                        border.width: 1
                        border.color: Colors.alpha(drip.glow, 0.28)
                        transformOrigin: Item.TopLeft
                        scale: root.menu ? 1 : 0.9
                        opacity: root.menu ? 1 : 0
                        Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
                        Behavior on opacity { NumberAnimation { duration: 140 } }

                        Column {
                            id: menuCol
                            x: 6
                            y: 6
                            width: parent.width - 12
                            Repeater {
                                model: menuLayer.entries
                                Rectangle {
                                    required property var modelData
                                    width: menuCol.width
                                    height: 34
                                    radius: 10
                                    color: Colors.alpha(drip.glow, mh.hovered ? 0.14 : 0)
                                    HoverHandler { id: mh }
                                    TapHandler { onTapped: { root.menu = false; parent.modelData[3](); } }
                                    Text {
                                        x: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: parent.modelData[0]
                                        color: drip.glow
                                        font.family: Fonts.glyph
                                        font.pixelSize: Fonts.medium
                                    }
                                    Text {
                                        x: 40
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: parent.modelData[1]
                                        color: Colors.fg
                                        font.family: Fonts.display
                                        font.pixelSize: Fonts.headingSize
                                    }
                                    Text {
                                        anchors.right: parent.right
                                        anchors.rightMargin: 12
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: parent.modelData[2]
                                        color: Colors.fgDim
                                        opacity: 0.45
                                        font.family: Fonts.mono
                                        font.pixelSize: Fonts.tiny
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    id: helpLayer
                    anchors.fill: parent
                    opacity: root.help ? 1 : 0
                    visible: opacity > 0.01
                    Behavior on opacity { NumberAnimation { duration: 240; easing.type: Easing.OutCubic } }

                    Rectangle {
                        anchors.fill: parent
                        color: Colors.alpha(Colors.bg, 0.97)
                        MouseArea { anchors.fill: parent; onClicked: root.help = false }
                    }

                    Text {
                        x: 48
                        y: 36
                        text: I18n.t("ex.keysTitle")
                        color: Colors.fg
                        font.family: Fonts.display
                        font.pixelSize: Fonts.huge
                        font.weight: Font.DemiBold
                    }
                    Text {
                        x: 50
                        y: 84
                        text: I18n.t("ex.keysSub")
                        color: Colors.fgDim
                        opacity: 0.55
                        font.family: Fonts.mono
                        font.pixelSize: Fonts.small
                    }

                    Row {
                        x: 48
                        y: 130
                        spacing: 36

                        Repeater {
                            model: [
                                { t: I18n.t("ex.gMove"), k: [
                                    ["↑ ↓  /  J K", I18n.t("ex.kMove")], ["Enter  /  L", I18n.t("ex.kOpen")],
                                    ["Backspace  /  H", I18n.t("ex.kUp")], ["Alt+← →", I18n.t("ex.kHist")],
                                    ["Ctrl+L", I18n.t("ex.kPath")], ["~", I18n.t("ex.kHome")], ["G  /  Shift+G", I18n.t("ex.kEnds")] ] },
                                { t: I18n.t("ex.gFiles"), k: [
                                    ["Ctrl+C  /  Y", I18n.t("ex.kCopy")], ["Ctrl+X  /  X", I18n.t("ex.kCut")],
                                    ["Ctrl+V  /  P", I18n.t("ex.kPaste")], ["F2  /  R", I18n.t("ex.kRename")],
                                    ["Del  /  D", I18n.t("ex.kTrash")], ["Shift+Del", I18n.t("ex.kPurge")], ["Ctrl+Shift+N  /  A", I18n.t("ex.kNew")] ] },
                                { t: I18n.t("ex.gView"), k: [
                                    ["Space", I18n.t("ex.kMark")], ["Ctrl / Shift + click", I18n.t("ex.kMulti")],
                                    ["Ctrl+A", I18n.t("ex.kAll")], ["/  /  Ctrl+F", I18n.t("ex.kFind")],
                                    ["Ctrl+H  /  .", I18n.t("ex.kHidden")], ["Ctrl+1 / 2", I18n.t("ex.kView")],
                                    ["Tab", I18n.t("ex.kPreview")], ["F4  /  T", I18n.t("ex.kTerm")] ] }
                            ]

                            Column {
                                id: grp
                                required property var modelData
                                required property int index
                                spacing: 10
                                width: (helpLayer.width - 96 - 72) / 3

                                opacity: root.help ? 1 : 0
                                transform: Translate { y: root.help ? 0 : 16 }
                                Behavior on opacity { SequentialAnimation { PauseAnimation { duration: root.help ? 60 + grp.index * 60 : 0 } NumberAnimation { duration: 280 } } }

                                Text {
                                    text: grp.modelData.t
                                    color: drip.glow
                                    bottomPadding: 6
                                    font.family: Fonts.mono
                                    font.pixelSize: Fonts.tiny
                                    font.letterSpacing: 2
                                }

                                Repeater {
                                    model: grp.modelData.k
                                    Item {
                                        required property var modelData
                                        width: grp.width
                                        height: 26
                                        Text {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: parent.modelData[1]
                                            color: Colors.fg
                                            opacity: 0.85
                                            font.family: Fonts.display
                                            font.pixelSize: Fonts.headingSize
                                        }
                                        ExKeyCap {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            label: parent.modelData[0]
                                        }
                                    }
                                }
                            }
                        }
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 28
                        text: I18n.t("ex.keysClose")
                        color: Colors.fgDim
                        opacity: 0.5
                        font.family: Fonts.mono
                        font.pixelSize: Fonts.tiny
                    }
                }
            }
        }
    }

    QtObject {
        id: scroller
        function by(view, dy) {
            const max = Math.max(0, view.contentHeight - view.height + view.originY);
            const to = Math.max(view.originY, Math.min(view.originY + max, view.contentY + dy));
            scrollAnim.stop();
            scrollAnim.target = view;
            scrollAnim.to = to;
            scrollAnim.start();
        }
    }
    NumberAnimation { id: scrollAnim; property: "contentY"; duration: 220; easing.type: Easing.OutCubic }

    Component {
        id: rowComp
    Item {
        id: rw
        required property int index
        readonly property int row: root.filter !== "" ? (root.vis[rw.index] === undefined ? -1 : root.vis[rw.index]) : rw.index
        readonly property string name: rw.row < 0 ? "" : String(root.at(rw.row, "fileName"))
        readonly property string path: rw.row < 0 ? "" : String(root.at(rw.row, "filePath"))
        readonly property bool isDir: rw.row >= 0 && root.at(rw.row, "fileIsDir") === true
        readonly property string kind: root.kindOf(rw.name, rw.isDir)
        readonly property bool marked: !!root.marks[rw.path]
        readonly property bool cut: root.clip.cut && root.clip.paths.indexOf(rw.path) >= 0

        width: ListView.view ? ListView.view.width : 0
        height: 36

        property real enter: 0
        opacity: (rw.cut ? 0.45 : 1) * rw.enter
        transform: Translate { x: (1 - rw.enter) * 14 * root.navDir }
        Component.onCompleted: {
            if (Date.now() - root.navAt < 450 && rw.index < 24) {
                enterAnim.duration = 260;
                enterDelay.duration = rw.index * 14;
                enterSeq.start();
            } else {
                rw.enter = 1;
            }
        }
        SequentialAnimation {
            id: enterSeq
            PauseAnimation { id: enterDelay; duration: 0 }
            NumberAnimation { id: enterAnim; target: rw; property: "enter"; to: 1; easing.type: Easing.OutCubic }
        }

        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            radius: 11
            color: rw.marked ? Colors.alpha(Colors.accent, 0.12)
                 : dz.containsDrag && rw.isDir ? Colors.alpha(Colors.good, 0.16)
                 : Colors.alpha(Colors.fgDim, rma.containsMouse ? 0.05 : 0)
        }
        Rectangle {
            visible: rw.marked
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 4
            height: 14
            radius: 2
            color: Colors.accent
        }

        ExThumb {
            ctl: root
            x: 22
            width: 22
            height: 22
            anchors.verticalCenter: parent.verticalCenter
            path: rw.path
            kind: rw.kind
            size: 22
        }

        Text {
            x: 54
            width: root.nameW
            anchors.verticalCenter: parent.verticalCenter
            text: rw.name
            elide: Text.ElideMiddle
            color: Colors.fg
            opacity: rw.name.startsWith(".") ? 0.55 : 0.92
            font.family: Fonts.display
            font.pixelSize: Fonts.headingSize
        }
        Text {
            x: root.colDate
            visible: root.colDate > 0
            anchors.verticalCenter: parent.verticalCenter
            text: rw.row < 0 ? "" : root.when(root.at(rw.row, "fileModified"))
            color: Colors.fgDim
            opacity: 0.5
            font.family: Fonts.mono
            font.features: Fonts.nums
            font.pixelSize: Fonts.tiny
        }
        Text {
            x: root.colSize
            visible: root.colSize > 0
            anchors.verticalCenter: parent.verticalCenter
            text: rw.isDir || rw.row < 0 ? "" : root.human(root.at(rw.row, "fileSize"))
            color: Colors.fgDim
            opacity: 0.5
            font.family: Fonts.mono
            font.features: Fonts.nums
            font.pixelSize: Fonts.tiny
        }

        Rectangle {
            visible: root.springKey === "dir:" + rw.path
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 6
            width: (parent.width - 12) * root.springT
            height: 3
            radius: 2
            color: Colors.good
            opacity: 0.8
        }

        DropArea {
            id: dz
            anchors.fill: parent
            enabled: rw.isDir && !(rw.marked && root.dragging) && !(root.dragging && root.dragPaths.indexOf(rw.path) >= 0)
            onEntered: (d) => { root.hoverDrop(rw.path, d); const p = rw.path; root.springOver("dir:" + p, () => root.cd(p)); }
            onPositionChanged: (d) => root.hoverDrop(rw.path, d)
            onExited: { root.leaveDrop(rw.path); root.springOver("", null); }
            onDropped: (d) => root.dropEvent(rw.path, d)
        }

        MouseArea {
            id: rma
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property point p0
            onPressed: (m) => {
                if (m.button !== Qt.LeftButton) return;
                rma.p0 = Qt.point(m.x, m.y);
                root.pressHeld = true;
                if (!(rw.marked && !(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))))
                    root.click(rw.index, m.modifiers);
                else
                    root.cur = rw.index;
            }
            onReleased: (m) => {
                if (!root.dragging && m.button === Qt.LeftButton && rw.marked && root.markCount > 1
                    && !(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))
                    && Math.hypot(m.x - rma.p0.x, m.y - rma.p0.y) < 12) {
                    root.clearMarks();
                    root.anchor = rw.index;
                }
                root.pressHeld = false;
            }
            onCanceled: root.pressHeld = false
            onPositionChanged: (m) => {
                if (!(m.buttons & Qt.LeftButton) || root.dragging) return;
                if (Math.hypot(m.x - rma.p0.x, m.y - rma.p0.y) > 12)
                    root.beginDrag(rw.marked ? Object.keys(root.marks) : [rw.path]);
            }
            onClicked: (m) => {
                if (m.button === Qt.RightButton) {
                    if (!rw.marked) { root.clearMarks(); }
                    root.cur = rw.index;
                    const p = mapToItem(drip.face, m.x, m.y);
                    root.menuOnItem = true;
                    root.menuX = p.x; root.menuY = p.y; root.menu = true;
                }
            }
            onDoubleClicked: (m) => { if (m.button === Qt.LeftButton) root.activate(rw.index); }
        }
    }

    }

    Component {
        id: cellComp
    Item {
        id: cl
        required property int index
        readonly property int row: root.filter !== "" ? (root.vis[cl.index] === undefined ? -1 : root.vis[cl.index]) : cl.index
        readonly property string name: cl.row < 0 ? "" : String(root.at(cl.row, "fileName"))
        readonly property string path: cl.row < 0 ? "" : String(root.at(cl.row, "filePath"))
        readonly property bool isDir: cl.row >= 0 && root.at(cl.row, "fileIsDir") === true
        readonly property string kind: root.kindOf(cl.name, cl.isDir)
        readonly property bool marked: !!root.marks[cl.path]
        readonly property bool cut: root.clip.cut && root.clip.paths.indexOf(cl.path) >= 0

        width: GridView.view ? GridView.view.cellWidth : 0
        height: GridView.view ? GridView.view.cellHeight : 0

        property real enter: 0
        opacity: (cl.cut ? 0.45 : 1) * cl.enter
        scale: 0.92 + 0.08 * cl.enter
        Component.onCompleted: {
            if (Date.now() - root.navAt < 450 && cl.index < 30) {
                cdelay.duration = cl.index * 12;
                cseq.start();
            } else {
                cl.enter = 1;
            }
        }
        SequentialAnimation {
            id: cseq
            PauseAnimation { id: cdelay; duration: 0 }
            NumberAnimation { target: cl; property: "enter"; to: 1; duration: 300; easing.type: Easing.OutCubic }
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: 16
            color: cl.marked ? Colors.alpha(Colors.accent, 0.12)
                 : cdz.containsDrag && cl.isDir ? Colors.alpha(Colors.good, 0.16)
                 : Colors.alpha(Colors.fgDim, cma.containsMouse ? 0.05 : 0)
        }

        ExThumb {
            ctl: root
            anchors.horizontalCenter: parent.horizontalCenter
            y: 14
            width: 76
            height: 76
            path: cl.path
            kind: cl.kind
            size: 76
            glyphSize: 46
            round: 10
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 96
            width: parent.width - 16
            horizontalAlignment: Text.AlignHCenter
            text: cl.name
            elide: Text.ElideMiddle
            maximumLineCount: 2
            wrapMode: Text.WrapAnywhere
            color: Colors.fg
            opacity: 0.9
            font.family: Fonts.display
            font.pixelSize: Fonts.small
        }

        Rectangle {
            visible: root.springKey === "dir:" + cl.path
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 6
            width: (parent.width - 12) * root.springT
            height: 3
            radius: 2
            color: Colors.good
            opacity: 0.8
        }

        DropArea {
            id: cdz
            anchors.fill: parent
            enabled: cl.isDir && !(cl.marked && root.dragging) && !(root.dragging && root.dragPaths.indexOf(cl.path) >= 0)
            onEntered: (d) => { root.hoverDrop(cl.path, d); const p = cl.path; root.springOver("dir:" + p, () => root.cd(p)); }
            onPositionChanged: (d) => root.hoverDrop(cl.path, d)
            onExited: { root.leaveDrop(cl.path); root.springOver("", null); }
            onDropped: (d) => root.dropEvent(cl.path, d)
        }

        MouseArea {
            id: cma
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property point p0
            onPressed: (m) => {
                if (m.button !== Qt.LeftButton) return;
                cma.p0 = Qt.point(m.x, m.y);
                root.pressHeld = true;
                if (!(cl.marked && !(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))))
                    root.click(cl.index, m.modifiers);
                else
                    root.cur = cl.index;
            }
            onReleased: (m) => {
                if (!root.dragging && m.button === Qt.LeftButton && cl.marked && root.markCount > 1
                    && !(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier))
                    && Math.hypot(m.x - cma.p0.x, m.y - cma.p0.y) < 12) {
                    root.clearMarks();
                    root.anchor = cl.index;
                }
                root.pressHeld = false;
            }
            onCanceled: root.pressHeld = false
            onPositionChanged: (m) => {
                if (!(m.buttons & Qt.LeftButton) || root.dragging) return;
                if (Math.hypot(m.x - cma.p0.x, m.y - cma.p0.y) > 12)
                    root.beginDrag(cl.marked ? Object.keys(root.marks) : [cl.path]);
            }
            onClicked: (m) => {
                if (m.button === Qt.RightButton) {
                    if (!cl.marked) root.clearMarks();
                    root.cur = cl.index;
                    const p = mapToItem(drip.face, m.x, m.y);
                    root.menuOnItem = true;
                    root.menuX = p.x; root.menuY = p.y; root.menu = true;
                }
            }
            onDoubleClicked: (m) => { if (m.button === Qt.LeftButton) root.activate(cl.index); }
        }
    }

    }

    Component {
        id: previewComp
    Item {
        id: pv
        readonly property string path: root.peek
        readonly property string name: root.baseOf(pv.path)
        readonly property string kind: root.kindOf(pv.name, root.peekDir)
        readonly property int idx: {
            for (let i = Math.max(0, root.cur - 1); i < Math.min(root.count, root.cur + 2); i++)
                if (root.pathAt(i) === pv.path) return i;
            return -1;
        }
        readonly property var size: pv.idx >= 0 ? root.get(pv.idx, "fileSize") : 0
        readonly property var mod: pv.idx >= 0 ? root.get(pv.idx, "fileModified") : null
        readonly property bool textual: (pv.kind === "code" || pv.kind === "text") && Number(pv.size) < 262144

        Item {
            id: art
            width: parent.width
            height: pv.kind === "img" ? Math.min(parent.height - 140, 300) : (pv.textual || pv.kind === "dir" ? 0 : 150)
            visible: height > 0

            Text {
                anchors.centerIn: parent
                visible: pv.kind !== "img" || big.status !== Image.Ready
                text: root.glyphOf(pv.kind)
                color: root.hueOf(pv.kind)
                font.family: Fonts.glyph
                font.pixelSize: 76
            }

            ClippingRectangle {
                anchors.centerIn: parent
                visible: pv.kind === "img"
                width: big.paintedWidth
                height: big.paintedHeight
                radius: 14
                color: "transparent"
                opacity: big.status === Image.Ready ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 260 } }
                Image {
                    id: big
                    anchors.centerIn: parent
                    width: art.width
                    height: art.height
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    sourceSize.width: 600
                    sourceSize.height: 600
                    source: pv.kind === "img" ? root.url(pv.path) : ""
                }
            }
        }

        Column {
            id: meta
            y: art.height + (art.visible ? 14 : 0)
            width: parent.width
            spacing: 4

            Text {
                width: parent.width
                text: pv.name
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 3
                elide: Text.ElideRight
                color: Colors.fg
                font.family: Fonts.display
                font.pixelSize: Fonts.large
                font.weight: Font.DemiBold
            }
            Text {
                width: parent.width
                text: (root.peekDir ? pm.count + " " + I18n.t("ex.items") : root.human(pv.size))
                      + (pv.mod ? "  ·  " + root.when(pv.mod) : "")
                color: Colors.fgDim
                opacity: 0.6
                font.family: Fonts.mono
                font.features: Fonts.nums
                font.pixelSize: Fonts.tiny
            }
        }

        Column {
            visible: root.peekDir
            y: meta.y + meta.height + 16
            width: parent.width
            spacing: 2
            clip: true
            height: parent.height - y

            Repeater {
                model: root.peekDir ? Math.min(pm.count, 14) : 0
                Row {
                    required property int index
                    spacing: 8
                    height: 24
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.glyphOf(root.kindOf(String(pm.get(parent.index, "fileName")), pm.get(parent.index, "fileIsDir") === true))
                        color: root.hueOf(root.kindOf(String(pm.get(parent.index, "fileName")), pm.get(parent.index, "fileIsDir") === true))
                        font.family: Fonts.glyph
                        font.pixelSize: Fonts.small
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 240
                        text: String(pm.get(parent.index, "fileName"))
                        elide: Text.ElideRight
                        color: Colors.fgDim
                        opacity: 0.8
                        font.family: Fonts.display
                        font.pixelSize: Fonts.small
                    }
                }
            }
        }

        Rectangle {
            id: textBox
            visible: pv.textual
            y: meta.y + meta.height + 14
            width: parent.width
            height: parent.height - y
            radius: 12
            color: Colors.alpha(Colors.bg, 0.5)
            clip: true

            property string body: ""
            FileView {
                id: tf
                path: pv.textual ? pv.path : ""
                printErrors: false
                onPathChanged: textBox.body = ""
                onLoaded: textBox.body = tf.text().split("\n").slice(0, 60).join("\n")
            }
            Text {
                x: 12
                y: 10
                width: parent.width - 24
                text: pv.textual ? parent.body : ""
                color: Colors.fgDim
                opacity: 0.85
                wrapMode: Text.NoWrap
                elide: Text.ElideRight
                font.family: Fonts.glyph
                font.pixelSize: Fonts.tiny
                textFormat: Text.PlainText
            }
        }
    }
    }
}
