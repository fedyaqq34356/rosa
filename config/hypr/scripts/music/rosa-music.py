import json
import os
import random
import socket
import socketserver
import subprocess
import sys
import threading
import time

RUN = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
SOCK = os.path.join(RUN, "rosa-music.sock")
MPV_SOCK = os.path.join(RUN, "rosa-music-mpv.sock")
DATA = os.path.expanduser("~/.local/share/rosa-music")
LIKES = os.path.join(DATA, "likes.json")
LISTS = os.path.join(DATA, "playlists.json")
BUS = "org.mpris.MediaPlayer2.rosa"
PATH = "/org/mpris/MediaPlayer2"
ROOT_IF = "org.mpris.MediaPlayer2"
PLAYER_IF = "org.mpris.MediaPlayer2.Player"
WATCH = "https://music.youtube.com/watch?v="
ART = os.path.expanduser("~/.cache/rosa-music/art")

def art_file(t):
    if not t or not t.get("id") or not t.get("art"):
        return None
    return os.path.join(ART, t["id"] + ".jpg")

def fetch_art(t, done):
    path = art_file(t)
    if not path or os.path.exists(path):
        return
    try:
        import urllib.request
        os.makedirs(ART, exist_ok=True)
        req = urllib.request.Request(t["art"], headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(req, timeout=10) as r:
            data = r.read()
        tmp = path + ".part"
        with open(tmp, "wb") as f:
            f.write(data)
        os.replace(tmp, path)
        done()
    except Exception:
        pass

def art_of(thumbs):
    if not thumbs:
        return ""
    url = max(thumbs, key=lambda t: t.get("width", 0)).get("url", "")
    if "=w" in url:
        url = url.split("=w")[0] + "=w544-h544-l90-rj"
    return url

def secs(text):
    if not text:
        return 0
    n = 0
    for p in str(text).split(":"):
        try:
            n = n * 60 + int(p)
        except ValueError:
            return 0
    return n

def track_of(r):
    vid = r.get("videoId")
    if not vid:
        return None
    artists = ", ".join(a.get("name", "") for a in (r.get("artists") or []) if a.get("name"))
    album = r.get("album") or {}
    return {
        "id": vid,
        "title": r.get("title", ""),
        "artist": artists,
        "album": album.get("name", "") if isinstance(album, dict) else "",
        "art": art_of(r.get("thumbnails") or r.get("thumbnail")),
        "dur": r.get("duration_seconds") or secs(r.get("length") or r.get("duration")),
    }

class Likes:
    def __init__(self):
        self.lock = threading.Lock()
        os.makedirs(DATA, exist_ok=True)
        try:
            with open(LIKES) as f:
                self.items = json.load(f)
        except (OSError, ValueError):
            self.items = []

    def save(self):
        tmp = LIKES + ".tmp"
        with open(tmp, "w") as f:
            json.dump(self.items, f, ensure_ascii=False)
        os.replace(tmp, LIKES)

    @staticmethod
    def same(a, b):
        if a.get("id") and b.get("id"):
            return a["id"] == b["id"]
        return (a.get("title", "").lower() == b.get("title", "").lower()
                and a.get("artist", "").lower() == b.get("artist", "").lower())

    def has(self, t):
        with self.lock:
            return any(self.same(x, t) for x in self.items)

    def toggle(self, t):
        with self.lock:
            hit = [x for x in self.items if self.same(x, t)]
            if hit:
                self.items = [x for x in self.items if not self.same(x, t)]
                on = False
            else:
                keep = {k: t.get(k, "") for k in ("id", "title", "artist", "album", "art", "dur")}
                keep["at"] = int(time.time())
                self.items.insert(0, keep)
                on = True
            self.save()
            return on

    def fill(self, t):
        with self.lock:
            changed = False
            for x in self.items:
                if not x.get("id") and self.same(x, t):
                    x.update({"id": t["id"], "art": x.get("art") or t.get("art", "")})
                    changed = True
            if changed:
                self.save()

    def all(self):
        with self.lock:
            return list(self.items)

class Lists:
    def __init__(self):
        self.lock = threading.Lock()
        try:
            with open(LISTS) as f:
                self.items = json.load(f)
        except (OSError, ValueError):
            self.items = []

    def save(self):
        tmp = LISTS + ".tmp"
        with open(tmp, "w") as f:
            json.dump(self.items, f, ensure_ascii=False)
        os.replace(tmp, LISTS)

    def find(self, name):
        key = name.strip().lower()
        for x in self.items:
            if x["name"].lower() == key:
                return x
        return None

    def add(self, name, t):
        with self.lock:
            pl = self.find(name)
            if not pl:
                pl = {"name": name.strip(), "tracks": [], "at": int(time.time())}
                self.items.insert(0, pl)
            if not any(Likes.same(x, t) for x in pl["tracks"]):
                pl["tracks"].append({k: t.get(k, "") for k in ("id", "title", "artist", "album", "art", "dur")})
            self.save()
            return len(pl["tracks"])

    def remove(self, name, t):
        with self.lock:
            pl = self.find(name)
            if not pl:
                return -1
            pl["tracks"] = [x for x in pl["tracks"] if not Likes.same(x, t)]
            if not pl["tracks"]:
                self.items.remove(pl)
            self.save()
            return len(pl["tracks"])

    def drop(self, name):
        with self.lock:
            pl = self.find(name)
            if pl:
                self.items.remove(pl)
                self.save()

    def tracks(self, name):
        with self.lock:
            pl = self.find(name)
            return list(pl["tracks"]) if pl else []

GAINS = os.path.join(DATA, "gains.json")
SETTINGS = os.path.join(DATA, "settings.json")
TARGET = -9.0

class Norm:
    def __init__(self, p):
        self.p = p
        self.lock = threading.Lock()
        try:
            with open(GAINS) as f:
                self.gains = json.load(f)
        except (OSError, ValueError):
            self.gains = {}
        try:
            with open(SETTINGS) as f:
                self.on = bool(json.load(f).get("norm", True))
        except (OSError, ValueError):
            self.on = True
        self.id = None
        self.sum = 0.0
        self.n = 0
        self.gain = 0.0
        self.want = 0.0
        self.started = 0.0
        self.saved = False

    def chain(self):
        return "@meter:lavfi=[ebur128=metadata=1],@vol:lavfi=[volume=1.0],@lim:lavfi=[alimiter=limit=0.94:attack=4:release=60:level=disabled]"

    def setup(self):
        self.p.mpv.set("af", self.chain())
        threading.Thread(target=self.loop, daemon=True).start()

    def track(self, t):
        with self.lock:
            self.id = t.get("id") if t else None
            self.sum = 0.0
            self.n = 0
            self.saved = False
            self.started = time.time()
            known = self.gains.get(self.id) if self.id else None
            self.want = known if (known is not None and self.on) else (self.gain if self.on else 0.0)
            if known is not None and self.on:
                self.gain = known
                self.apply(known)

    def apply(self, g):
        self.p.mpv.send(["af-command", "vol", "volume", "%.4f" % (10 ** (g / 20))], wait=False)

    def set_on(self, on):
        self.on = on
        try:
            with open(SETTINGS, "w") as f:
                json.dump({"norm": on}, f)
        except OSError:
            pass
        with self.lock:
            known = self.gains.get(self.id) if self.id else None
            self.want = (known if known is not None else self.want) if on else 0.0
        return {"ok": True, "norm": on}

    def loop(self):
        while True:
            time.sleep(0.4)
            try:
                self.tick()
            except Exception:
                pass

    def tick(self):
        if not self.id or self.p.paused or self.p.idle:
            return
        md = self.p.mpv.get("af-metadata/meter") or {}
        m = md.get("lavfi.r128.M")
        try:
            m = float(m)
        except (TypeError, ValueError):
            m = None
        with self.lock:
            if m is not None and m > -50 and time.time() - self.started > 1.0:
                self.sum += 10 ** (m / 10)
                self.n += 1
            if self.on and self.n >= 12:
                loud = 10 * __import__("math").log10(self.sum / self.n)
                self.want = max(-8.0, min(7.0, TARGET - loud))
                if self.n >= 50 and not self.saved and self.id:
                    self.gains[self.id] = round(self.want, 2)
                    self.saved = True
                    try:
                        tmp = GAINS + ".tmp"
                        with open(tmp, "w") as f:
                            json.dump(self.gains, f)
                        os.replace(tmp, GAINS)
                    except OSError:
                        pass
            want = self.want if self.on else 0.0
            if abs(want - self.gain) > 0.05:
                step = max(-0.35, min(0.35, want - self.gain))
                self.gain += step
                self.apply(self.gain)

class Mpv:
    def __init__(self, on_event):
        self.on_event = on_event
        self.lock = threading.Lock()
        self.req = 0
        self.waiting = {}
        self.sock = None
        self.proc = None

    def start(self):
        try:
            os.unlink(MPV_SOCK)
        except OSError:
            pass
        cmd = ["mpv", "--no-config", "--idle=yes", "--no-video", "--no-terminal",
               "--load-scripts=no", "--input-ipc-server=" + MPV_SOCK,
               "--ytdl-format=bestaudio/best", "--cache=yes", "--prefetch-playlist=yes",
               "--gapless-audio=weak", "--audio-client-name=Rosa Music",
               "--ao=" + os.environ.get("ROSA_MUSIC_AO", "pipewire,pulse,alsa")]
        self.proc = subprocess.Popen(cmd, stdin=subprocess.DEVNULL,
                                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(100):
            try:
                s = socket.socket(socket.AF_UNIX)
                s.connect(MPV_SOCK)
                self.sock = s
                break
            except OSError:
                time.sleep(0.05)
        if not self.sock:
            raise SystemExit("mpv did not start")
        threading.Thread(target=self.read, daemon=True).start()
        for i, p in enumerate(("pause", "playlist-pos", "time-pos", "idle-active", "duration")):
            self.send(["observe_property", i + 1, p], wait=False)

    def read(self):
        buf = b""
        while True:
            chunk = self.sock.recv(65536)
            if not chunk:
                os._exit(0)
            buf += chunk
            while b"\n" in buf:
                line, buf = buf.split(b"\n", 1)
                try:
                    msg = json.loads(line)
                except ValueError:
                    continue
                rid = msg.get("request_id")
                if rid in self.waiting:
                    box = self.waiting.pop(rid)
                    box.append(msg)
                    box[0].set()
                elif "event" in msg:
                    self.on_event(msg)

    def send(self, command, wait=True):
        with self.lock:
            self.req += 1
            rid = self.req
            box = [threading.Event()]
            if wait:
                self.waiting[rid] = box
            self.sock.sendall(json.dumps({"command": command, "request_id": rid}).encode() + b"\n")
        if not wait:
            return None
        if not box[0].wait(3):
            self.waiting.pop(rid, None)
            return None
        return box[1].get("data") if box[1].get("error") == "success" else None

    def get(self, prop):
        return self.send(["get_property", prop])

    def set(self, prop, value):
        return self.send(["set_property", prop, value])

class Player:
    def __init__(self):
        from ytmusicapi import YTMusic
        self.yt = YTMusic()
        self.likes = Likes()
        self.lists = Lists()
        self.norm = Norm(self)
        self.loop = "None"
        self.source = "radio"
        self.queue = []
        self.pos = -1
        self.paused = True
        self.idle = True
        self.duration = 0
        self.gen = 0
        self.lock = threading.Lock()
        self.mpris = None
        self.mpv = Mpv(self.event)
        self.mpv.start()
        self.norm.setup()

    def current(self):
        with self.lock:
            if 0 <= self.pos < len(self.queue):
                return self.queue[self.pos]
        return None

    def event(self, msg):
        if msg.get("event") != "property-change":
            return
        name, data = msg.get("name"), msg.get("data")
        if name == "pause":
            self.paused = bool(data)
        elif name == "idle-active":
            self.idle = bool(data)
        elif name == "duration":
            self.duration = data or 0
        elif name == "playlist-pos":
            with self.lock:
                if isinstance(data, int) and data >= 0:
                    self.pos = data
            if isinstance(data, int) and data >= 0:
                self.pad()
                self.norm.track(self.current())
        elif name == "time-pos":
            return
        if self.mpris:
            self.mpris.changed()

    def search(self, q):
        q = q.strip()
        if not q:
            return []
        out, seen = [], set()
        try:
            rows = self.yt.search(q, filter="songs", limit=12)
        except Exception:
            rows = []
        for r in rows:
            t = track_of(r)
            if t and t["id"] not in seen:
                seen.add(t["id"])
                out.append(t)
        return out[:12]

    def resolve(self, t):
        if t.get("id"):
            return t
        hits = self.search((t.get("artist", "") + " " + t.get("title", "")).strip())
        if not hits:
            return None
        hit = dict(hits[0])
        if t.get("art"):
            hit["art"] = hit.get("art") or t["art"]
        self.likes.fill(hit)
        return hit

    def radio(self, t, gen):
        try:
            rows = self.yt.get_watch_playlist(t["id"], limit=30, radio=True).get("tracks", [])
        except Exception:
            rows = []
        more = [x for x in (track_of(r) for r in rows) if x and x["id"] != t["id"]]
        with self.lock:
            if gen != self.gen:
                return
            have = {x["id"] for x in self.queue}
            more = [x for x in more if x["id"] not in have]
            self.queue.extend(more)
        for x in more:
            self.mpv.send(["loadfile", WATCH + x["id"], "append"], wait=False)
        self.ahead(self.pos)
        if self.mpris:
            self.mpris.changed()

    def load(self, t):
        self.mpv.send(["loadfile", WATCH + t["id"], "replace"])

    def ahead(self, at):
        return

    def prep(self, t):
        return {"ok": True}

    def pad(self):
        if self.source != "radio" or self.loop != "None":
            return
        with self.lock:
            left = len(self.queue) - 1 - self.pos
            seed = self.queue[-1] if self.queue else None
            gen = self.gen
        if seed and left < 3:
            threading.Thread(target=self.radio, args=(seed, gen), daemon=True).start()

    def play(self, t, likes=False):
        t = self.resolve(t)
        if not t:
            return {"ok": False}
        self.source = "radio"
        with self.lock:
            self.gen += 1
            gen = self.gen
            self.queue = [t]
            self.pos = 0
        self.load(t)
        self.mpv.set("pause", False)
        self.ahead(0)
        if likes:
            rest = [x for x in self.likes.all() if x.get("id") and x["id"] != t["id"]]
            random.shuffle(rest)
            with self.lock:
                self.queue.extend(rest)
            for x in rest:
                self.mpv.send(["loadfile", WATCH + x["id"], "append"], wait=False)
        threading.Thread(target=self.radio, args=(t, gen), daemon=True).start()
        if self.mpris:
            self.mpris.changed()
        return {"ok": True, "track": t}

    def play_list(self, name, start=None):
        if name == "\u2665":
            rows = [x for x in self.likes.all()]
        else:
            rows = self.lists.tracks(name)
        if not rows:
            return {"ok": False}
        if start:
            at = next((i for i, x in enumerate(rows) if Likes.same(x, start)), 0)
            rows = rows[at:] + rows[:at]
        first = self.resolve(rows[0])
        if not first:
            return {"ok": False}
        self.source = "list"
        with self.lock:
            self.gen += 1
            gen = self.gen
            self.queue = [first]
            self.pos = 0
        self.load(first)
        self.mpv.set("pause", False)

        def rest():
            for x in rows[1:]:
                x = self.resolve(x)
                with self.lock:
                    if gen != self.gen:
                        return
                    if not x:
                        continue
                    self.queue.append(x)
                self.mpv.send(["loadfile", WATCH + x["id"], "append"], wait=False)
                if len(self.queue) == 2:
                    self.ahead(0)
            if self.mpris:
                self.mpris.changed()

        threading.Thread(target=rest, daemon=True).start()
        if self.mpris:
            self.mpris.changed()
        return {"ok": True, "track": first}

    def set_loop(self, mode):
        if mode not in ("None", "Playlist", "Track"):
            mode = {"None": "Playlist", "Playlist": "Track", "Track": "None"}[self.loop]
        self.loop = mode
        self.mpv.set("loop-file", "inf" if mode == "Track" else "no")
        self.mpv.set("loop-playlist", "inf" if mode == "Playlist" else "no")
        if mode == "None":
            self.pad()
        if self.mpris:
            self.mpris.changed()
        return {"ok": True, "loop": mode}

    def list_add(self, name, t):
        t = t or self.current()
        if not t or not name.strip():
            return {"ok": False}
        if not t.get("id"):
            t = self.resolve(t) or t
        return {"ok": True, "count": self.lists.add(name, t)}

    def list_remove(self, name, t):
        t = t or self.current()
        if not t:
            return {"ok": False}
        return {"ok": True, "count": self.lists.remove(name, t)}

    def toggle(self):
        if self.current():
            self.mpv.send(["cycle", "pause"])

    def like(self, t):
        if not t:
            t = self.current()
        if not t:
            return {"ok": False}
        on = self.likes.toggle(t)
        if on and not t.get("id"):
            threading.Thread(target=self.resolve, args=(t,), daemon=True).start()
        return {"ok": True, "liked": on}

    def state(self):
        t = self.current()
        return {"track": t, "paused": self.paused, "liked": bool(t and self.likes.has(t))}

class Mpris:
    def __init__(self, player):
        import dbus
        import dbus.service
        from dbus.mainloop.glib import DBusGMainLoop
        from gi.repository import GLib
        DBusGMainLoop(set_as_default=True)
        self.GLib = GLib
        self.dbus = dbus
        self.p = player
        bus = dbus.SessionBus()
        self.name = dbus.service.BusName(BUS, bus)
        outer = self

        class Obj(dbus.service.Object):
            @dbus.service.method(ROOT_IF)
            def Raise(self):
                pass

            @dbus.service.method(ROOT_IF)
            def Quit(self):
                die(outer.p)

            @dbus.service.method(PLAYER_IF)
            def PlayPause(self):
                outer.p.toggle()

            @dbus.service.method(PLAYER_IF)
            def Play(self):
                outer.p.mpv.set("pause", False)

            @dbus.service.method(PLAYER_IF)
            def Pause(self):
                outer.p.mpv.set("pause", True)

            @dbus.service.method(PLAYER_IF)
            def Stop(self):
                outer.p.mpv.set("pause", True)

            @dbus.service.method(PLAYER_IF)
            def Next(self):
                outer.p.mpv.send(["playlist-next", "force"])

            @dbus.service.method(PLAYER_IF)
            def Previous(self):
                tp = outer.p.mpv.get("time-pos") or 0
                if tp > 4 or outer.p.pos <= 0:
                    outer.p.mpv.send(["seek", 0, "absolute"])
                else:
                    outer.p.mpv.send(["playlist-prev", "force"])

            @dbus.service.method(PLAYER_IF, in_signature="x")
            def Seek(self, offset):
                outer.p.mpv.send(["seek", offset / 1e6, "relative"])
                self.Seeked(outer.position())

            @dbus.service.method(PLAYER_IF, in_signature="ox")
            def SetPosition(self, track, position):
                outer.p.mpv.send(["seek", position / 1e6, "absolute"])
                self.Seeked(position)

            @dbus.service.method(PLAYER_IF, in_signature="s")
            def OpenUri(self, uri):
                pass

            @dbus.service.signal(PLAYER_IF, signature="x")
            def Seeked(self, position):
                pass

            @dbus.service.method(dbus.PROPERTIES_IFACE, in_signature="ss", out_signature="v")
            def Get(self, iface, prop):
                return outer.props(iface)[prop]

            @dbus.service.method(dbus.PROPERTIES_IFACE, in_signature="s", out_signature="a{sv}")
            def GetAll(self, iface):
                return outer.props(iface)

            @dbus.service.method(dbus.PROPERTIES_IFACE, in_signature="ssv")
            def Set(self, iface, prop, value):
                if prop == "LoopStatus":
                    outer.p.set_loop(str(value))
                elif prop == "Volume":
                    outer.p.mpv.set("volume", max(0.0, min(1.5, float(value))) * 100)

            @dbus.service.signal(dbus.PROPERTIES_IFACE, signature="sa{sv}as")
            def PropertiesChanged(self, iface, changed, invalidated):
                pass

        self.obj = Obj(bus, PATH)
        self.last = None

    def position(self):
        return self.dbus.Int64(int((self.p.mpv.get("time-pos") or 0) * 1e6))

    def metadata(self):
        d = self.dbus
        t = self.p.current()
        if not t:
            return d.Dictionary({"mpris:trackid": d.ObjectPath("/org/mpris/MediaPlayer2/TrackList/NoTrack")},
                                signature="sv")
        length = self.p.duration or t.get("dur") or 0
        path = art_file(t)
        if path and os.path.exists(path):
            art = "file://" + path
        else:
            art = t.get("art", "")
            if path:
                threading.Thread(target=fetch_art, args=(t, self.refresh), daemon=True).start()
        return d.Dictionary({
            "mpris:trackid": d.ObjectPath("/org/rosa/track/%d" % max(0, self.p.pos)),
            "xesam:title": t.get("title", ""),
            "xesam:artist": d.Array([t.get("artist", "")], signature="s"),
            "xesam:album": t.get("album", ""),
            "xesam:url": WATCH + t["id"],
            "mpris:artUrl": art,
            "mpris:length": d.Int64(int(length * 1e6)),
        }, signature="sv")

    def status(self):
        if not self.p.current() or self.p.idle:
            return "Stopped"
        return "Paused" if self.p.paused else "Playing"

    def props(self, iface):
        d = self.dbus
        if iface == ROOT_IF:
            return {
                "CanQuit": True, "CanRaise": False, "HasTrackList": False,
                "Identity": "Rosa Music", "DesktopEntry": "",
                "SupportedUriSchemes": d.Array([], signature="s"),
                "SupportedMimeTypes": d.Array([], signature="s"),
            }
        has = self.p.current() is not None
        return {
            "PlaybackStatus": self.status(),
            "LoopStatus": self.p.loop,
            "Rate": 1.0, "MinimumRate": 1.0, "MaximumRate": 1.0,
            "Shuffle": False,
            "Metadata": self.metadata(),
            "Volume": (self.p.mpv.get("volume") or 100) / 100.0,
            "Position": self.position(),
            "CanGoNext": has, "CanGoPrevious": has, "CanPlay": has, "CanPause": has,
            "CanSeek": has, "CanControl": True,
        }

    def changed(self):
        self.GLib.idle_add(self.emit)

    def refresh(self):
        self.last = None
        self.changed()

    def emit(self):
        snap = (self.status(), self.p.pos, (self.p.current() or {}).get("id"), round(self.p.duration or 0),
                self.p.loop)
        if snap != self.last:
            self.last = snap
            self.obj.PropertiesChanged(PLAYER_IF, {
                "PlaybackStatus": self.status(),
                "LoopStatus": self.p.loop,
                "Metadata": self.metadata(),
                "CanGoNext": True, "CanGoPrevious": True, "CanPlay": True,
                "CanPause": True, "CanSeek": True,
            }, [])
        return False

    def run(self):
        self.GLib.MainLoop().run()

class Handler(socketserver.StreamRequestHandler):
    def handle(self):
        line = self.rfile.readline()
        try:
            req = json.loads(line)
            out = dispatch(self.server.player, req)
        except Exception as e:
            out = {"ok": False, "error": str(e)}
        self.wfile.write(json.dumps(out, ensure_ascii=False).encode() + b"\n")

def die(p):
    try:
        p.mpv.proc.terminate()
    except Exception:
        pass
    os._exit(0)

def dispatch(p, req):
    cmd = req.get("cmd")
    if cmd == "search":
        return {"ok": True, "q": req.get("q", ""), "tracks": p.search(req.get("q", ""))}
    if cmd == "play":
        return p.play(req.get("track") or {}, bool(req.get("likes")))
    if cmd == "like":
        return p.like(req.get("track"))
    if cmd == "prep":
        return p.prep(req.get("track"))
    if cmd == "list":
        return p.play_list(req.get("name", ""), req.get("track"))
    if cmd == "add":
        return p.list_add(req.get("name", ""), req.get("track"))
    if cmd == "remove":
        return p.list_remove(req.get("name", ""), req.get("track"))
    if cmd == "drop":
        p.lists.drop(req.get("name", ""))
        return {"ok": True}
    if cmd == "loop":
        return p.set_loop(req.get("mode", ""))
    if cmd == "norm":
        mode = req.get("mode", "")
        return p.norm.set_on(mode != "off" if mode else not p.norm.on)
    if cmd == "toggle":
        p.toggle()
        return {"ok": True}
    if cmd == "state":
        return p.state()
    if cmd == "ping":
        return {"ok": True}
    if cmd == "quit":
        die(p)
    return {"ok": False, "error": "unknown"}

class Server(socketserver.ThreadingMixIn, socketserver.UnixStreamServer):
    daemon_threads = True

def serve():
    try:
        os.unlink(SOCK)
    except OSError:
        pass
    p = Player()
    srv = Server(SOCK, Handler)
    srv.player = p
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    m = Mpris(p)
    p.mpris = m
    m.run()

def ask(req, start=True):
    for i in range(80):
        try:
            s = socket.socket(socket.AF_UNIX)
            s.settimeout(20)
            s.connect(SOCK)
            s.sendall(json.dumps(req).encode() + b"\n")
            data = b""
            while not data.endswith(b"\n"):
                chunk = s.recv(65536)
                if not chunk:
                    break
                data += chunk
            return data.decode().strip()
        except (FileNotFoundError, ConnectionRefusedError):
            if not start:
                return json.dumps({"ok": False, "error": "down"})
            if i == 0:
                subprocess.Popen([sys.executable, os.path.abspath(__file__), "serve"],
                                 stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                 stderr=subprocess.DEVNULL, start_new_session=True)
            time.sleep(0.1)
    return json.dumps({"ok": False, "error": "timeout"})

def main():
    args = sys.argv[1:]
    if not args:
        print("usage: rosa-music serve|search Q|play JSON|likes JSON|like [JSON]|list NAME [JSON]|add NAME [JSON]|remove NAME [JSON]|drop NAME|loop [None|Playlist|Track]|norm [on|off]|toggle|state|quit")
        return
    cmd = args[0]
    if cmd == "serve":
        serve()
        return
    if cmd == "search":
        print(ask({"cmd": "search", "q": " ".join(args[1:])}))
    elif cmd in ("play", "likes"):
        print(ask({"cmd": "play", "track": json.loads(args[1]), "likes": cmd == "likes"}))
    elif cmd == "like":
        print(ask({"cmd": "like", "track": json.loads(args[1]) if len(args) > 1 else None}))
    elif cmd in ("list", "add", "remove", "drop"):
        req = {"cmd": cmd, "name": args[1] if len(args) > 1 else ""}
        if len(args) > 2:
            req["track"] = json.loads(args[2])
        print(ask(req))
    elif cmd == "prep":
        print(ask({"cmd": "prep", "track": json.loads(args[1])}, start=False))
    elif cmd == "loop":
        print(ask({"cmd": "loop", "mode": args[1] if len(args) > 1 else ""}))
    elif cmd == "norm":
        print(ask({"cmd": "norm", "mode": args[1] if len(args) > 1 else ""}))
    elif cmd == "quit":
        print(ask({"cmd": "quit"}, start=False))
    else:
        print(ask({"cmd": cmd}))

if __name__ == "__main__":
    main()
