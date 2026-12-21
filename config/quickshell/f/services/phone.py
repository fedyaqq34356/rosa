import json
import os
import sys

from gi.repository import Gio, GLib

BUS = "org.kde.kdeconnect"
ROOT = "/modules/kdeconnect"
DEV = "org.kde.kdeconnect.device"

loop = GLib.MainLoop()
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
now = {"id": "", "rest": b""}

def say(**k):
    print(json.dumps(k, ensure_ascii=False), flush=True)

def call(path, iface, method, args=None):
    return bus.call_sync(BUS, path, iface, method, args, None, 0, 4000).unpack()

def prop(path, iface, name, other):
    try:
        return call(path, "org.freedesktop.DBus.Properties", "Get", GLib.Variant("(ss)", (iface, name)))[0]
    except GLib.Error:
        return other

def look(*_):
    try:
        ids = call(ROOT, BUS + ".daemon", "devices", GLib.Variant("(bb)", (False, True)))[0]
    except GLib.Error:
        ids = []
    best = None
    for i in ids:
        path = f"{ROOT}/devices/{i}"
        if prop(path, DEV, "type", "") not in ("phone", "smartphone"):
            continue
        near = bool(prop(path, DEV, "isReachable", False))
        if best is None or near and not best[1]:
            best = (i, near)
    if best is None:
        now["id"] = ""
        say(kind="state", paired=False, near=False, name="", charge=-1, charging=False)
        return False
    now["id"] = best[0]
    path = f"{ROOT}/devices/{best[0]}"
    say(kind="state", paired=True, near=best[1], name=prop(path, DEV, "name", ""),
        charge=prop(path + "/battery", DEV + ".battery", "charge", -1),
        charging=bool(prop(path + "/battery", DEV + ".battery", "isCharging", False)))
    return False

def heard(_c, _s, path, iface, signal, args):
    a = args.unpack()
    if iface == DEV + ".telephony" and signal == "callReceived":
        say(kind="call", event=a[0], number=a[1], name=a[2])
    elif iface == DEV + ".share" and signal == "shareReceived":
        say(kind="file", url=a[0])
    elif signal in ("deviceVisibilityChanged", "deviceListChanged", "pairStateChanged", "reachableChanged") \
            or iface == DEV + ".battery" and signal == "refreshed":
        GLib.idle_add(look)

def told(fd, _cond):
    data = os.read(fd, 65536)
    if not data:
        loop.quit()
        return False
    *lines, now["rest"] = (now["rest"] + data).split(b"\n")
    for line in lines:
        obey(line)
    return True

def obey(line):
    try:
        m = json.loads(line)
        path = f"{ROOT}/devices/{now['id']}"
        if not now["id"]:
            say(kind="given", ok=False)
        elif "give" in m:
            call(path + "/share", DEV + ".share", "shareUrls", GLib.Variant("(as)", (m["give"],)))
            say(kind="given", ok=True)
    except (ValueError, GLib.Error):
        say(kind="given", ok=False)

names = bus.call_sync("org.freedesktop.DBus", "/", "org.freedesktop.DBus", "ListActivatableNames",
                      None, None, 0, 4000).unpack()[0]
if BUS not in names:
    sys.exit(3)
bus.signal_subscribe(BUS, None, None, None, None, 0, heard)
Gio.bus_watch_name_on_connection(bus, BUS, 0, lambda *_: GLib.timeout_add(600, look), lambda *_: look())
GLib.io_add_watch(sys.stdin.fileno(), GLib.IO_IN | GLib.IO_HUP, told)
look()
loop.run()
