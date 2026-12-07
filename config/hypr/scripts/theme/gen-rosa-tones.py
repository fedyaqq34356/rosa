#!/usr/bin/env python3
import math
import random
import struct
import wave
from pathlib import Path

OUT_DIR = Path.home() / ".local/share/sounds/f/tones"
RATE = 48000
TAU = 2 * math.pi

def hz(name: str) -> float:
    names = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6,
             "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
    return 440.0 * 2 ** ((names[name[:-1]] + 12 * (int(name[-1]) - 4) - 9) / 12)

def blank(sec: float) -> list[float]:
    return [0.0] * int(sec * RATE)

def env(t: float, attack: float, decay: float, dur: float = 0.0) -> float:
    a = min(1.0, t / attack) if attack > 0 else 1.0
    a = a * a * (3 - 2 * a)
    tail = 1.0
    if dur > 0:
        r = (dur - t) / min(0.06, dur * 0.3)
        tail = max(0.0, min(1.0, r))
    return a * math.exp(-decay * t) * tail

def partials(buf, start, dur, freq, amp, parts, attack=0.004, decay=6.0):
    n0 = int(start * RATE)
    for i in range(int(dur * RATE)):
        k = n0 + i
        if k >= len(buf):
            break
        t = i / RATE
        s = 0.0
        for mult, gain, extra in parts:
            s += gain * math.exp(-extra * t) * math.sin(TAU * freq * mult * t)
        buf[k] += s * env(t, attack, decay, dur) * amp

def drop(buf, start, f0, f1, glide, dur, amp, decay):
    n0 = int(start * RATE)
    phase = 0.0
    for i in range(int(dur * RATE)):
        k = n0 + i
        if k >= len(buf):
            break
        t = i / RATE
        g = min(1.0, t / glide)
        f = f0 * (f1 / f0) ** (1 - (1 - g) ** 3)
        phase += TAU * f / RATE
        buf[k] += math.sin(phase) * env(t, 0.002, decay, dur) * amp

def room(buf, taps=((0.041, 0.20), (0.073, 0.14), (0.118, 0.09), (0.176, 0.05))):
    dry = list(buf)
    for delay, gain in taps:
        off = int(delay * RATE)
        for i in range(off, len(buf)):
            buf[i] += dry[i - off] * gain

def soften(buf, k=0.35):
    y = 0.0
    for i in range(len(buf)):
        y += k * (buf[i] - y)
        buf[i] = y

def fade(buf, sec=0.08):
    n = int(sec * RATE)
    for i in range(n):
        buf[-1 - i] *= i / n

def finish(buf, peak):
    soften(buf, 0.55)
    top = max(abs(v) for v in buf) or 1.0
    for i in range(len(buf)):
        buf[i] *= peak / top
    fade(buf)
    return buf

def write(path: Path, buf):
    path.parent.mkdir(parents=True, exist_ok=True)
    data = bytearray()
    for v in buf:
        data += struct.pack("<h", int(max(-1.0, min(1.0, v)) * 32767))
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(bytes(data))

def dew():
    b = blank(0.9)
    drop(b, 0.000, 1750, 880, 0.045, 0.5, 0.8, 9.0)
    drop(b, 0.115, 2300, 1320, 0.035, 0.45, 0.45, 11.0)
    room(b)
    return finish(b, 0.60)

def glass():
    b = blank(1.5)
    bell = ((1.0, 1.0, 0.0), (2.76, 0.32, 2.5), (5.40, 0.12, 6.0), (8.93, 0.04, 9.0))
    partials(b, 0.00, 1.4, hz("E6"), 0.55, bell, decay=3.6)
    partials(b, 0.13, 1.3, hz("B6"), 0.40, bell, decay=4.2)
    room(b)
    return finish(b, 0.55)

def pebble():
    b = blank(0.75)
    wood = ((1.0, 1.0, 0.0), (3.99, 0.30, 18.0), (9.9, 0.06, 40.0))
    partials(b, 0.00, 0.6, hz("C6"), 0.6, wood, attack=0.002, decay=11.0)
    partials(b, 0.09, 0.6, hz("G6"), 0.5, wood, attack=0.002, decay=12.0)
    room(b, ((0.033, 0.16), (0.061, 0.08)))
    return finish(b, 0.60)

def bloom():
    b = blank(1.6)
    pad = ((1.0, 1.0, 0.0), (2.0, 0.22, 1.5), (3.0, 0.06, 3.0))
    for i, n in enumerate(("A5", "C#6", "E6", "A6")):
        partials(b, 0.045 * i, 1.5, hz(n), 0.32 - 0.04 * i, pad, attack=0.035, decay=3.0)
    room(b)
    return finish(b, 0.50)

def hush():
    b = blank(0.4)
    rnd = random.Random(7)
    for i in range(int(0.012 * RATE)):
        b[i] += (rnd.random() * 2 - 1) * (1 - i / (0.012 * RATE)) * 0.25
    partials(b, 0.0, 0.35, hz("E5"), 0.5, ((1.0, 1.0, 0.0), (2.0, 0.15, 8.0)), attack=0.003, decay=16.0)
    return finish(b, 0.38)

TONES = {"Dew": dew, "Glass": glass, "Pebble": pebble, "Bloom": bloom, "Hush": hush}

def main():
    for name, make in TONES.items():
        write(OUT_DIR / f"{name}.wav", make())
    print("wrote", ", ".join(TONES), "to", OUT_DIR)

if __name__ == "__main__":
    main()
