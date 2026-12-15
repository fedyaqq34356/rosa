#!/usr/bin/env python3
import colorsys
import json
import os
import re
import subprocess
import sys
import urllib.parse
import urllib.request

HERE = os.path.dirname(os.path.abspath(__file__))
CATALOG = os.path.join(HERE, "store-catalog.json")
AUR_RPC = "https://aur.archlinux.org/rpc/v5/"
ICONS = "/usr/share/icons/Papirus/64x64/apps/"
COLOR_CACHE = os.path.expanduser("~/.cache/store-colors.json")
ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]|\r")

def out(obj):
    sys.stdout.write(json.dumps(obj, ensure_ascii=False) + "\n")
    sys.stdout.flush()

def sh(cmd):
    return subprocess.run(cmd, capture_output=True, text=True).stdout

def sync_db():
    res = {}
    for line in sh(["pacman", "-Sl"]).splitlines():
        parts = line.split()
        if len(parts) >= 3:
            res[parts[1]] = (parts[0], parts[2])
    return res

def local_db():
    res = {}
    for line in sh(["pacman", "-Q"]).splitlines():
        parts = line.split()
        if len(parts) == 2:
            res[parts[0]] = parts[1]
    return res

def desktops(pkgs):
    if not pkgs:
        return {}
    found = {}
    for line in sh(["pacman", "-Ql", *pkgs]).splitlines():
        pkg, _, path = line.partition(" ")
        if path.startswith("/usr/share/applications/") and path.endswith(".desktop"):
            found.setdefault(pkg, []).append(os.path.basename(path)[:-8])
    res = {}
    for pkg, ids in found.items():
        ids.sort(key=lambda i: ("startcenter" not in i, len(i)))
        res[pkg] = ids[0]
    return res

def catalog():
    with open(CATALOG, encoding="utf-8") as f:
        return json.load(f)

def guess_icon(pkg):
    return re.sub(r"-(bin|git|appimage|desktop)$", "", pkg)

def icon_color(icon):
    path = os.path.realpath(ICONS + icon + ".svg")
    if not icon or "/" in icon or not os.path.exists(path):
        return ""
    png = subprocess.run(["rsvg-convert", "-w", "32", "-h", "32", path], capture_output=True).stdout
    raw = subprocess.run(["magick", "png:-", "-depth", "8", "rgba:-"], input=png, capture_output=True).stdout
    bins = [[0.0, 0.0, 0.0, 0.0] for _ in range(24)]
    for i in range(0, len(raw) - 3, 4):
        r, g, b, a = (x / 255 for x in raw[i:i + 4])
        if a < 0.6:
            continue
        h, s, v = colorsys.rgb_to_hsv(r, g, b)
        if s < 0.25 or v < 0.2:
            continue
        w, k = s * v, int(h * 24) % 24
        bins[k] = [bins[k][0] + r * w, bins[k][1] + g * w, bins[k][2] + b * w, bins[k][3] + w]
    if sum(x[3] for x in bins) < 4:
        return ""
    best = max(range(24), key=lambda k: bins[k][3] + 0.6 * (bins[k - 1][3] + bins[(k + 1) % 24][3]))
    ks = [best - 1, best, (best + 1) % 24]
    w = sum(bins[k][3] for k in ks)
    h, s, v = colorsys.rgb_to_hsv(*(sum(bins[k][j] for k in ks) / w for j in range(3)))
    s, v = min(1, max(0.5, s * 1.1)), min(0.98, max(0.72, v))
    return "#%02x%02x%02x" % tuple(round(x * 255) for x in colorsys.hsv_to_rgb(h, s, v))

def colorize(apps):
    try:
        with open(COLOR_CACHE, encoding="utf-8") as f:
            cache = json.load(f)
    except Exception:
        cache = {}
    dirty = False
    for a in apps:
        if a.get("color") or a.get("src") == "flathub":
            continue
        icon = a.get("icon", "")
        if icon not in cache:
            cache[icon] = icon_color(icon)
            dirty = True
        a["color"] = cache[icon]
    if dirty:
        try:
            os.makedirs(os.path.dirname(COLOR_CACHE), exist_ok=True)
            with open(COLOR_CACHE + ".tmp", "w", encoding="utf-8") as f:
                json.dump(cache, f)
            os.replace(COLOR_CACHE + ".tmp", COLOR_CACHE)
        except OSError:
            pass
    return apps

def flat_db():
    res = {}
    for line in sh(["flatpak", "list", "--app", "--columns=application,installation,version"]).splitlines():
        parts = line.split("\t")
        if parts and parts[0]:
            res[parts[0]] = (parts[1] if len(parts) > 1 else "user", parts[2] if len(parts) > 2 else "")
    return res

def flathub_search(q):
    req = urllib.request.Request("https://flathub.org/api/v2/search", method="POST",
                                 data=json.dumps({"query": q}).encode(),
                                 headers={"Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=6) as r:
            hits = json.load(r).get("hits", [])
    except Exception:
        return []
    hits.sort(key=lambda h: -(h.get("installs_last_month") or 0))
    return [
        {"pkg": h["app_id"], "name": h.get("name") or h["app_id"], "icon": h.get("icon") or "",
         "en": h.get("summary") or "", "ru": h.get("summary") or "", "src": "flathub",
         "votes": h.get("installs_last_month") or 0}
        for h in hits[:8] if h.get("app_id") and h.get("type", "desktop-application") == "desktop-application"
    ]

def decorate(apps, sync, local):
    flat = None
    for a in apps:
        if a.get("src") == "flathub":
            if flat is None:
                flat = flat_db()
            a["installed"] = a["pkg"] in flat
            a["ver"] = flat[a["pkg"]][1] if a["pkg"] in flat else a.get("ver", "")
            a["desktop"] = a["pkg"] if a["installed"] else ""
    apps_native = [a for a in apps if a.get("src") != "flathub"]
    inst = [a["pkg"] for a in apps_native if a["pkg"] in local]
    desk = desktops(inst)
    for a in apps_native:
        p = a["pkg"]
        a["src"] = sync[p][0] if p in sync else "aur"
        a["installed"] = p in local
        a["ver"] = local.get(p) or (sync[p][1] if p in sync else a.get("ver", ""))
        a["desktop"] = desk.get(p, "")
    return apps

def cmd_list():
    sync, local = sync_db(), local_db()
    out({"t": "list", "apps": decorate(catalog(), sync, local)})

def aur_search(q):
    url = AUR_RPC + "search/" + urllib.parse.quote(q) + "?by=name-desc"
    try:
        with urllib.request.urlopen(url, timeout=6) as r:
            data = json.load(r)
    except Exception:
        return []
    rows = sorted(data.get("results", []), key=lambda r: -(r.get("Popularity") or 0))
    return [
        {"pkg": r["Name"], "name": r["Name"], "icon": guess_icon(r["Name"]),
         "en": r.get("Description") or "", "ru": r.get("Description") or "",
         "ver": r.get("Version", ""), "votes": r.get("NumVotes", 0)}
        for r in rows[:12]
    ]

def repo_search(q):
    rows, cur = [], None
    for line in sh(["pacman", "-Ss", "--", q]).splitlines():
        if not line.startswith(" "):
            head = line.split()
            if not head or "/" not in head[0]:
                continue
            name = head[0].split("/", 1)[1]
            cur = {"pkg": name, "name": name, "icon": guess_icon(name), "en": "", "ru": "",
                   "ver": head[1] if len(head) > 1 else ""}
            rows.append(cur)
        elif cur is not None:
            cur["en"] = cur["ru"] = line.strip()
    ql = q.lower()
    rows.sort(key=lambda r: (r["pkg"] != ql, not r["pkg"].startswith(ql), ql not in r["pkg"], len(r["pkg"])))
    return rows[:20]

def cmd_search(q):
    from concurrent.futures import ThreadPoolExecutor
    q = q.strip()
    ql = q.lower()
    pool = ThreadPoolExecutor(max_workers=2)
    f_aur = pool.submit(aur_search, q)
    f_flat = pool.submit(flathub_search, q)
    sync, local = sync_db(), local_db()
    cat = catalog()
    hits = [a for a in cat if ql in a["name"].lower() or ql in a["pkg"]]
    hits += [a for a in cat if a not in hits and (ql in a["en"].lower() or ql in a["ru"].lower())]
    seen = {a["pkg"] for a in hits}
    repo = [r for r in repo_search(q) if not r["pkg"].endswith(("-debug", "-docs"))]

    def merge(rows):
        for row in rows:
            if row["pkg"] not in seen:
                seen.add(row["pkg"])
                hits.append(row)

    merge(repo[:12])
    if hits:
        out({"t": "search", "q": q, "partial": True, "apps": decorate([dict(a) for a in hits[:40]], sync, local)})
    merge(f_flat.result())
    merge(repo[12:])
    merge(f_aur.result())
    out({"t": "search", "q": q, "partial": False, "apps": colorize(decorate(hits[:40], sync, local))})

def run(cmd, total_hint, span=1.0):
    env = dict(os.environ, LC_ALL="C", LANG="C")
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            stdin=subprocess.DEVNULL, text=True, env=env, bufsize=1)
    total, dl, ins, last = total_hint, 0, 0, ""
    building = False
    for raw in proc.stdout:
        line = ANSI.sub("", raw).strip()
        if not line:
            continue
        last = line
        m = re.match(r"Packages \((\d+)\)", line)
        if m:
            total = max(1, int(m.group(1)))
            out({"t": "step", "ph": "resolve", "v": line[:80], "p": span * (0.08)})
            continue
        if "==> Making package" in line or "==> Starting build()" in line:
            building = True
            out({"t": "step", "ph": "build", "v": line[4:80], "p": span * (0.25)})
            continue
        if building and line.startswith("==> Finished making"):
            building = False
            out({"t": "step", "ph": "build", "v": line[4:80], "p": span * (0.6)})
            continue
        if re.search(r"\bdownloading\b", line):
            dl += 1
            out({"t": "step", "ph": "download", "v": line[:80], "p": span * (0.1 + 0.45 * min(1, dl / total))})
            continue
        m = re.search(r"\((\s*\d+)/(\d+)\) (installing|upgrading|reinstalling|removing) (\S+)", line)
        if m:
            ins = int(m.group(1))
            out({"t": "step", "ph": "remove" if m.group(3) == "removing" else "install",
                 "v": m.group(3) + " " + m.group(4), "p": span * (0.6 + 0.38 * ins / int(m.group(2)))})
            continue
        out({"t": "log", "v": line[:120]})
    code = proc.wait()
    return code, last

def run_flat(action, app):
    if action == "install":
        cmd = ["flatpak", "install", "--user", "-y", "--noninteractive", "flathub", app]
    else:
        scope = flat_db().get(app, ("user", ""))[0]
        cmd = ["flatpak", "uninstall", "-y", "--noninteractive", "--" + ("system" if scope == "system" else "user"), app]
    out({"t": "step", "ph": "download" if action == "install" else "remove", "v": "flathub", "p": 0.04})
    env = dict(os.environ, LC_ALL="C", LANG="C")
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            stdin=subprocess.DEVNULL, env=env)
    buf, last, k, n = b"", "", 1, 1
    while True:
        ch = proc.stdout.read(1)
        if not ch:
            break
        if ch not in (b"\r", b"\n"):
            buf += ch
            continue
        line = ANSI.sub("", buf.decode("utf-8", "replace")).strip()
        buf = b""
        if not line:
            continue
        last = line
        m = re.search(r"(\d+)/(\d+)", line)
        if m and int(m.group(2)) < 50:
            k, n = int(m.group(1)), max(1, int(m.group(2)))
        pc = re.search(r"(\d{1,3})%", line)
        frac = (k - 1 + (int(pc.group(1)) / 100 if pc else 0)) / n
        out({"t": "step", "ph": "download" if action == "install" else "remove",
             "v": re.sub(r"[\u2580-\u259f]+", "", line)[:80].strip(), "p": 0.05 + 0.9 * min(1, frac)})
    code = proc.wait()
    flat = flat_db()
    ok = (app in flat) if action == "install" else (app not in flat)
    if not ok:
        out({"t": "error", "v": last[:160] or ("exit " + str(code))})
        return
    out({"t": "done", "action": action, "pkg": app, "ver": flat.get(app, ("", ""))[1], "desktop": app if action == "install" else ""})

def cmd_do(action, pkg, src=""):
    if not re.fullmatch(r"[A-Za-z0-9@._+-]+", pkg):
        out({"t": "error", "v": "bad name"})
        return
    if src == "flathub":
        run_flat(action, pkg)
        return
    sync = sync_db()
    if action == "install":
        if pkg in sync:
            cmd = ["pkexec", "pacman", "-S", "--needed", "--noconfirm", "--noprogressbar", pkg]
        else:
            cmd = ["yay", "-S", "--aur", "--needed", "--noconfirm", "--noprogressbar",
                   "--answerdiff", "None", "--answerclean", "None", "--answeredit", "None",
                   "--removemake", "--sudo", "pkexec", pkg]
    elif action == "remove":
        cmd = ["pkexec", "pacman", "-Rns", "--noconfirm", "--noprogressbar", pkg]
    else:
        out({"t": "error", "v": "bad action"})
        return
    out({"t": "step", "ph": "auth", "v": "", "p": 0.02})
    code, last = run(cmd, 1)
    if code in (126, 127) and cmd[0] == "pkexec":
        out({"t": "error", "v": "auth"})
        return
    local = local_db()
    ok = (pkg in local) if action == "install" else (pkg not in local)
    if not ok:
        out({"t": "error", "v": last[:160] or ("exit " + str(code))})
        return
    desk = desktops([pkg]).get(pkg, "") if action == "install" else ""
    out({"t": "done", "action": action, "pkg": pkg, "ver": local.get(pkg, ""), "desktop": desk})

def cmd_many(items):
    native, flat = [], []
    for it in items:
        pkg, _, src = it.partition(":")
        if not re.fullmatch(r"[A-Za-z0-9@._+-]+", pkg):
            out({"t": "error", "v": "bad name"})
            return
        (flat if src == "flathub" else native).append(pkg)
    sync = sync_db()
    total = len(native) + len(flat)
    done = []
    if native:
        out({"t": "step", "ph": "auth", "v": "", "p": 0.02, "n": total})
        if all(p in sync for p in native):
            cmd = ["pkexec", "pacman", "-S", "--needed", "--noconfirm", "--noprogressbar", *native]
        else:
            cmd = ["yay", "-S", "--needed", "--noconfirm", "--noprogressbar",
                   "--answerdiff", "None", "--answerclean", "None", "--answeredit", "None",
                   "--removemake", "--sudo", "pkexec", *native]
        code, last = run(cmd, len(native), len(native) / total)
        if code in (126, 127) and cmd[0] == "pkexec":
            out({"t": "error", "v": "auth"})
            return
        local = local_db()
        ok = [p for p in native if p in local]
        desk = desktops(ok)
        for p in ok:
            out({"t": "item", "pkg": p, "ver": local[p], "desktop": desk.get(p, "")})
        done += ok
        if len(ok) < len(native) and not flat:
            out({"t": "error", "v": last[:160] or ("exit " + str(code)), "done": done})
            return
    if flat:
        out({"t": "step", "ph": "download", "v": "flathub", "p": len(native) / total, "n": total})
        cmd = ["flatpak", "install", "--user", "-y", "--noninteractive", "flathub", *flat]
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL)
        have = flat_db()
        for p in flat:
            if p in have:
                out({"t": "item", "pkg": p, "ver": have[p][1], "desktop": p})
                done.append(p)
    if len(done) < total:
        out({"t": "error", "v": "partial", "done": done})
        return
    out({"t": "done", "action": "install", "pkg": "", "pkgs": done, "ver": "", "desktop": ""})

def main():
    a = sys.argv[1:]
    if not a or a[0] == "list":
        cmd_list()
    elif a[0] == "search" and len(a) > 1:
        cmd_search(" ".join(a[1:]))
    elif a[0] == "install-many" and len(a) > 1:
        cmd_many(a[1:])
    elif a[0] in ("install", "remove") and len(a) in (2, 3):
        cmd_do(a[0], a[1], a[2] if len(a) == 3 else "")
    else:
        out({"t": "error", "v": "usage: store.py list | search Q | install PKG | remove PKG"})

if __name__ == "__main__":
    main()
