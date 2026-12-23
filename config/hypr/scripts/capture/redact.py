#!/usr/bin/env python3
import json
import os
import re
import subprocess
import sys

from PIL import Image, ImageDraw

HOME_USER = re.compile(r"(?<=/home/)[\w.-]+", re.I)
RULES = [
    re.compile(r"[\w.+-]+\s?@\s?[\w-]+(?:\.[\w-]+)+"),
    re.compile(r"\bUA\s?\d{2}(?:\s?\d){25}\b", re.I),
    re.compile(r"\bsk-[\w-]{12,}|\bgh[pousr]_\w{12,}|\bgithub_pat_\w{12,}|\bxox[baprs]-[\w-]{10,}|\bAKIA\w{12,}|\b\d{8,10}:[\w-]{30,}|\beyJ[\w.-]{16,}"),
    HOME_USER,
]
LABEL = re.compile(r"\b(?:password|passwd|пароль|token|токен|secret|api[ _-]?key|pin|пін|пин|cvv2?|ssid|логин|логін|login|username)\b\s*[:=]\s*(\S+)", re.I)
DIGITS = re.compile(r"(?<![\w.,:/])\+?\(?\d(?:[\s().-]{0,2}\d){8,18}(?![\w/])")
IP = re.compile(r"(?<![\d.])(?:\d{1,3}\.){3}\d{1,3}(?![\d.])")
LONG = re.compile(r"(?<![\w/.-])[A-Za-z0-9_-]{24,}(?![\w/.-])")
DATE = re.compile(r"^(?:\d{4}[-. ]\d{2}[-. ]\d{2}|\d{2}[-. ]\d{2}[-. ]\d{4})(?:\D|$)")

def luhn(d):
    s = 0
    for i, c in enumerate(reversed(d)):
        v = int(c) * (1 + i % 2)
        s += v - 9 if v > 9 else v
    return s % 10 == 0

def spans(line):
    out = [m.span() for r in RULES for m in r.finditer(line)]
    out += [m.span(1) for m in LABEL.finditer(line)]
    for m in DIGITS.finditer(line):
        d = re.sub(r"\D", "", m.group())
        phone = 10 <= len(d) <= 13 and not DATE.match(m.group()) and (m.group()[0] in "+(0" or len(d) in (11, 12) and d[0] in "378")
        if phone or 13 <= len(d) <= 19 and luhn(d):
            out.append(m.span())
    for m in IP.finditer(line):
        p = [int(v) for v in m.group().split(".")]
        if max(p) < 256 and p[0] not in (0, 127, 255):
            out.append(m.span())
    for m in LONG.finditer(line):
        t = m.group()
        if re.search(r"\d", t) and re.search(r"[A-Za-z]", t):
            out.append(m.span())
    return out

def rows(words):
    got = []
    for w in sorted(words, key=lambda w: w[1] + w[3] / 2):
        mid = w[1] + w[3] / 2
        row = next((r for r in got if abs(r[0] - mid) < max(r[1], w[3]) * 0.5), None)
        if row:
            row[2].append(w)
        else:
            got.append([mid, w[3], [w]])
    return [sorted(r[2]) for r in got]

def find(words):
    boxes = []
    for row in rows(words):
        parts, cur = [], []
        for w in row:
            if cur and w[0] - (cur[-1][0] + cur[-1][2]) > 3 * max(w[3], cur[-1][3]):
                parts.append(cur)
                cur = []
            cur.append(w)
        for part in parts + [cur]:
            line, at = "", []
            for w in part:
                line += " " if line else ""
                at.append((len(line), len(line) + len(w[4]), w))
                line += w[4]
            for a, b in spans(line):
                hit = [(s, e, w) for s, e, w in at if s < b and e > a]
                x0 = min(w[0] + w[2] * max(0, a - s) / (e - s) for s, e, w in hit)
                x1 = max(w[0] + w[2] * min(e - s, b - s) / (e - s) for s, e, w in hit)
                y0 = min(w[1] for _, _, w in hit)
                y1 = max(w[1] + w[3] for _, _, w in hit)
                p = max(3, (y1 - y0) * 0.22)
                boxes.append((x0 - p, y0 - p, x1 + p, y1 + p))
    return boxes

def merge(boxes):
    out = []
    for b in sorted(boxes):
        for i, o in enumerate(out):
            if b[0] <= o[2] and b[2] >= o[0] and b[1] <= o[3] and b[3] >= o[1]:
                out[i] = (min(o[0], b[0]), min(o[1], b[1]), max(o[2], b[2]), max(o[3], b[3]))
                break
        else:
            out.append(b)
    return out

def main():
    src, dst = sys.argv[1], sys.argv[2]
    im = Image.open(src).convert("RGB")
    run = subprocess.run(
        [sys.executable, os.path.join(os.path.dirname(os.path.realpath(__file__)), "livetext.py"), src, f"0,0,{im.width},{im.height}"],
        capture_output=True, text=True)
    words, end = [], False
    for line in run.stdout.splitlines():
        j = json.loads(line)
        words += j.get("words", [])
        end = end or j.get("end", False)
    if run.returncode or not end:
        sys.exit("text was not read")
    boxes = merge(find(words))
    draw = ImageDraw.Draw(im)
    for x0, y0, x1, y1 in boxes:
        r = [max(0, int(x0)), max(0, int(y0)), min(im.width - 1, int(x1) + 1), min(im.height - 1, int(y1) + 1)]
        edge = im.crop((r[0], r[1], r[2] + 1, r[1] + 1)).resize((1, 1), Image.BOX).getpixel((0, 0))
        k = 26 if sum(edge) < 384 else -34
        draw.rounded_rectangle(r, radius=(r[3] - r[1]) * 0.28, fill=tuple(max(0, min(255, c + k)) for c in edge))
    if boxes:
        im.save(dst)
    print(len(boxes))

if __name__ == "__main__":
    main()
