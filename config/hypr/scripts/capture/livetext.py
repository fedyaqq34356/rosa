#!/usr/bin/env python3
import json
import os
import re
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor, as_completed

from PIL import Image, ImageChops, ImageFilter

CYR = re.compile("(?<=[а-яіїєґ])[1!|](?=[а-яіїєґ])", re.I)
BANDS = 10
LAP = 26
SCALE = 2

def say(**kw):
    print(json.dumps(kw, ensure_ascii=False), flush=True)

def flat(im):
    g = im.convert("L")
    back = g.resize((max(1, g.width // 8), max(1, g.height // 8)), Image.BILINEAR)
    back = back.filter(ImageFilter.MedianFilter(15)).resize(g.size, Image.BILINEAR)
    d = ImageChops.difference(g, back)
    return d.point([255 - min(255, int(v * 2.6)) for v in range(256)])

def langs():
    out = subprocess.run(["tesseract", "--list-langs"], capture_output=True, text=True).stdout.split("\n")
    have = [x for x in ("rus", "ukr", "eng") if x in out]
    return "+".join(have) or "eng"

def read(im, top, lo, hi, last, lang):
    pic = flat(im)
    pic = pic.resize((pic.width * SCALE, pic.height * SCALE), Image.LANCZOS)
    head = f"P5 {pic.width} {pic.height} 255\n".encode()
    env = dict(os.environ, OMP_THREAD_LIMIT="1")
    out = subprocess.run(
        ["tesseract", "-", "-", "-l", lang, "--psm", "11", "--dpi", "192", "tsv"],
        input=head + pic.tobytes(), capture_output=True, env=env).stdout.decode("utf-8", "replace")
    words = []
    for row in out.split("\n")[1:]:
        c = row.split("\t")
        if len(c) < 12 or c[0] != "5":
            continue
        text = c[11].strip()
        x, y, w, h = (int(v) / SCALE for v in c[6:10])
        y += top
        mid = y + h / 2
        if mid < lo or (mid >= hi and not last):
            continue
        if not any(ch.isalnum() for ch in text) or float(c[10]) < 38 or h < 5 or h > 160:
            continue
        text = CYR.sub("і", text)
        words.append([round(x, 1), round(y, 1), round(w, 1), round(h, 1), text])
    return words

def main():
    shot = sys.argv[1]
    area = None
    if len(sys.argv) > 2 and "," in sys.argv[2]:
        area = [int(v) for v in sys.argv[2].split(",")]
    elif len(sys.argv) > 2:
        subprocess.run(["grim", "-t", "ppm", "-o", sys.argv[2], shot], check=True)
    im = Image.open(shot).convert("RGB")
    im.load()
    if area:
        x, y, w, h = area
        im = im.crop((max(0, x), max(0, y), min(im.width, x + w), min(im.height, y + h)))
    say(shot=shot, w=im.width, h=im.height)
    lang = langs()
    bands = BANDS if im.height > 420 else 1
    step = im.height / bands
    done = {}
    sent = 0
    with ThreadPoolExecutor(max(2, (os.cpu_count() or 4) - 2)) as pool:
        jobs = {}
        for i in range(bands):
            lo, hi = round(i * step), round((i + 1) * step)
            top = max(0, lo - LAP)
            part = im.crop((0, top, im.width, min(im.height, hi + LAP)))
            jobs[pool.submit(read, part, top, lo, hi, i == bands - 1, lang)] = (i, hi)
        for job in as_completed(jobs):
            i, hi = jobs[job]
            done[i] = (hi, job.result())
            while sent in done:
                say(upto=done[sent][0], words=done[sent][1])
                sent += 1
    say(end=True)

main()
