#!/usr/bin/env python3
"""night/guard.py : звук и проверка момента для ночного показа.

  check [off|desk] печатает "ok" или причину, почему сейчас нельзя
  hold PID         на колонках 100 %, в наушниках 80 % (или NIGHT_SOFT), всё чужое уходит в пустой выход;
                   живёт, пока открыт stdin, потом возвращает всё как было
  restore          вернуть звук, если прошлый показ оборвался
"""
import fcntl, glob, json, os, re, select, signal, subprocess, sys

RUN = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
KEPT = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "rosa")
STATE = os.path.join(KEPT, "night-audio.json")
VOID = "rosa_night_void"
LOUD = 100
try:
    SOFT = max(10, min(80, int(os.environ.get("NIGHT_SOFT") or 80)))
except ValueError:
    SOFT = 45
BUSY = re.compile(r"^(qs-(launcher|overview|power|gtavi-power|settings|islandsettings|store|guide|keys|audio|aula|barbuilder|battery"
                  r"|calendar|clipboard|displays|eq|explorer|files|ink|media|net|notifcenter|notifdeck|print|procs|speed|sysrings"
                  r"|timer|wallpapers|office|polkit|recall|trash|draw|paint|pong|snake|sand|dropterm|call|brain|chapter|film"
                  r"|greeting|fresh|lens|gtavi|bye|night)|rosa-updater|rofi|wofi|launcher|fuzzel|walker|wlogout)$")
IGNORE = re.compile(r"cava|quickshell|peak|easyeffects|pavucontrol|pwvucontrol|^capture\.|_aec_|echo.?cancel", re.I)
FILTER = re.compile(r"shell_eq|echo.?cancel|_aec_|filter-chain|easyeffects", re.I)
CALL = re.compile(r"\bmeet\b|\bzoom\b|\bteams\b|webex|jitsi|whereby|skype|huddle|\b(voice|video) call\b|звонок|созвон|дзвінок", re.I)
EARS = re.compile(r"head(set|phone)|hands.?free|ear.?(bud|phone|pod)|\bbuds\b|airpods|pulse.?elite", re.I)
ENV = dict(os.environ, LC_ALL="C")

def run(*a):
    return subprocess.run(a, capture_output=True, text=True, env=ENV, timeout=8)

def pactl(*a):
    return run("pactl", *map(str, a))

def listed(kind):
    try:
        return json.loads(pactl("-f", "json", "list", kind).stdout or "[]")
    except ValueError:
        return []

def names(s):
    p = s.get("properties", {})
    return " ".join(str(p.get(k, "")) for k in ("node.name", "media.name", "application.name"))

def level(s):
    v = [int(c["value_percent"].rstrip("%")) for c in s.get("volume", {}).values()]
    return max(v) if v else 0

def hardware(sinks, default):
    """Настоящий выход: у эквалайзера и прочих фильтров берём то, куда они играют."""
    by = {s["name"]: s for s in sinks}
    s = by.get(default)
    if s and FILTER.search(s["name"]):
        stem = re.sub(r"[._]?(input|sink)$", "", s["name"])
        for i in listed("sink-inputs"):
            if str(i.get("properties", {}).get("node.name", "")).startswith(stem):
                t = next((x for x in sinks if x["index"] == i["sink"]), None)
                if t:
                    return t
        s = next((x for x in sinks if x["name"].startswith(("alsa_output", "bluez_output"))), s)
    return s

def ears(s):
    """Наушники или колонки. Не уверены: считаем наушниками, так тише."""
    p = s.get("properties", {})
    port = next((x for x in s.get("ports", []) if x["name"] == s.get("active_port")), {})
    kind = " ".join([port.get("name", ""), str(port.get("type", "")), str(p.get("device.form_factor", "")),
                     str(p.get("device.description", "")), s.get("description", ""), s["name"]])
    if EARS.search(kind):
        return True
    return not re.search(r"speaker|line|hdmi|displayport|\btv\b|internal|soundbar", kind, re.I)

def desk():
    """На столе в фокусе ни окна, ни открытой панели. Спрятанный special-стол не считается."""
    try:
        m = next(x for x in json.loads(run("hyprctl", "monitors", "-j").stdout) if x["focused"])
        if (m.get("specialWorkspace") or {}).get("name"):
            return "открыт special-стол"
        for c in json.loads(run("hyprctl", "clients", "-j").stdout):
            if c.get("mapped", True) and (c["workspace"]["id"] == m["activeWorkspace"]["id"] or c.get("pinned") and c.get("monitor") == m["id"]):
                return "на столе окно"
        for v in json.loads(run("hyprctl", "layers", "-j").stdout).values():
            for n in ("2", "3"):
                for x in v["levels"].get(n, []):
                    if BUSY.search(x["namespace"]):
                        return "открыта панель " + x["namespace"]
    except (ValueError, KeyError, StopIteration):
        return "стол не виден"
    return "ok"

def check(off=False):
    for t in listed("source-outputs"):
        if not IGNORE.search(names(t)) and not any(IGNORE.search(str(v)) for v in (t["properties"].get("node.name", ""),)):
            return "микрофон занят"
    for i in listed("sink-inputs"):
        if not off and not i.get("corked") and not FILTER.search(names(i)):
            return "играет звук"
    for fd in glob.iglob("/proc/[0-9]*/fd/*"):
        try:
            if os.readlink(fd).startswith("/dev/video"):
                return "камера занята"
        except OSError:
            pass
    try:
        for n in json.loads(run("pw-dump").stdout or "[]"):
            info = n.get("info") or {}
            if (info.get("props") or {}).get("media.class") == "Stream/Input/Video" and info.get("state") == "running":
                return "идёт показ экрана"
    except ValueError:
        pass
    try:
        for c in json.loads(run("hyprctl", "clients", "-j").stdout or "[]"):
            if CALL.search(c.get("title", "") + " " + c.get("class", "")):
                return "открыт звонок"
            if c.get("fullscreen") and not off:
                return "окно на весь экран"
    except ValueError:
        pass
    sinks = listed("sinks")
    d = pactl("get-default-sink").stdout.strip()
    s, hw = next((x for x in sinks if x["name"] == d), None), hardware(sinks, d)
    if not s or not hw:
        return "нет выхода звука"
    if s["mute"] or hw["mute"] or level(s) < 5 or level(hw) < 5:
        return "звук выключен"
    return "ok"

def port(s):
    return s.get("active_port") or "-"

def percent(s):
    return [int(c["value_percent"].rstrip("%")) for c in s["volume"].values()]

def alone():
    f = open(os.path.join(RUN, "rosa-night-audio.lock"), "w")
    try:
        fcntl.flock(f, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        f.close()
        return None
    return f

def write(st):
    os.makedirs(KEPT, exist_ok=True)
    with open(STATE + ".tmp", "w") as f:
        json.dump(st, f)
    os.replace(STATE + ".tmp", STATE)

def restore():
    try:
        st = json.load(open(STATE))
    except (OSError, ValueError):
        return
    sinks = listed("sinks")
    if not sinks:
        return
    live = {s["name"] for s in sinks}
    hw = next((s for s in sinks if s["name"] == st["hw"]), None)
    if hw and port(hw) in st["ports"]:
        volume, mute = st["ports"][port(hw)]
        a = pactl("set-sink-volume", st["hw"], *[f"{v}%" for v in volume])
        b = pactl("set-sink-mute", st["hw"], int(mute))
        if a.returncode == 0 and b.returncode == 0:
            del st["ports"][port(hw)]
    if pactl("get-default-sink").stdout.strip() in (VOID, st["hw"]) and st["default"] in live:
        pactl("set-default-sink", st["default"])
    if VOID in live:
        for i, sink in st["moved"].items():
            if sink in live:
                pactl("move-sink-input", i, sink)
        for m in pactl("list", "short", "modules").stdout.splitlines():
            if f"sink_name={VOID}" in m:
                pactl("unload-module", m.split()[0])
    st["moved"] = {}
    if st["ports"]:
        write(st)
    else:
        os.unlink(STATE)

def hold(pid):
    lock = alone()
    if not lock:
        return 1
    restore()
    sinks = listed("sinks")
    d = pactl("get-default-sink").stdout.strip()
    hw = hardware(sinks, d)
    if not hw:
        return 1
    st = dict(hw=hw["name"], default=d, moved={}, ports={port(hw): [percent(hw), hw["mute"]]})

    def save():
        write(st)

    def stop(*_):
        raise SystemExit
    for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
        signal.signal(s, stop)
    sub = None
    try:
        save()
        module = pactl("load-module", "module-null-sink", f"sink_name={VOID}",
                             "sink_properties=node.description=rosa").stdout.strip()
        if not module:
            return 1
        pactl("set-default-sink", VOID)
        mode = seen = None

        def sweep():
            nonlocal mode, seen
            now = listed("sinks")
            idx = {s["index"]: s["name"] for s in now}
            h = next((s for s in now if s["name"] == st["hw"]), None)
            if h and (ears(h), port(h)) != (mode, seen):
                mode, seen = ears(h), port(h)
                if seen not in st["ports"]:
                    st["ports"][seen] = [percent(h), h["mute"]]
                    save()
                pactl("set-sink-volume", st["hw"], f"{SOFT if mode else LOUD}%")
                pactl("set-sink-mute", st["hw"], 0)
            for i in listed("sink-inputs"):
                at = idx.get(i["sink"], "")
                if str(i["properties"].get("application.process.id", "")) == str(pid):
                    if at != st["hw"]:
                        pactl("move-sink-input", i["index"], st["hw"])
                    if i["mute"] or level(i) != 100:
                        pactl("set-sink-input-volume", i["index"], "100%")
                        pactl("set-sink-input-mute", i["index"], 0)
                elif at != VOID and not FILTER.search(names(i)):
                    if at != d:
                        st["moved"][str(i["index"])] = at
                        save()
                    pactl("move-sink-input", i["index"], VOID)

        sub = subprocess.Popen(["pactl", "subscribe"], stdout=subprocess.PIPE, env=ENV)
        sweep()
        print("ready", st["hw"], SOFT if mode else LOUD, "ears" if mode else "open", flush=True)
        while True:
            r, _, _ = select.select([sys.stdin, sub.stdout], [], [], 1.0)
            if sys.stdin in r and not os.read(0, 256):
                break
            if not os.path.exists(f"/proc/{pid}"):
                break
            if sub.stdout in r:
                got = os.read(sub.stdout.fileno(), 65536)
                if not got:
                    break
                if b"sink" in got:
                    sweep()
            if not r:
                sweep()
    finally:
        if sub:
            sub.kill()
        restore()
    return 0

if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else ""
    if cmd == "check":
        said = desk() if "desk" in sys.argv[2:] else "ok"
        print(said if said != "ok" else check("off" in sys.argv[2:]))
    elif cmd == "restore":
        lock = alone()
        if lock:
            restore()
    elif cmd == "hold":
        sys.exit(hold(sys.argv[2]))
    else:
        sys.exit(__doc__)
