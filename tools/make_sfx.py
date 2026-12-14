#!/usr/bin/env python3
"""Synthesises Clutch's arcade sound effects as 16-bit mono WAVs (stdlib only)."""
import math
import os
import random
import struct
import sys
import wave

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), "..", "assets", "audio")
os.makedirs(OUT, exist_ok=True)
SR = 44100
random.seed(3)


def write(name, s):
    peak = max(1e-6, max(abs(x) for x in s))
    k = 0.85 / peak
    with wave.open(os.path.join(OUT, name + ".wav"), "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, x * k)) * 32767)) for x in s))


def env(i, n, a=0.005, r=None):
    t = i / SR
    d = n / SR
    r = d if r is None else r
    att = min(1.0, t / a) if a > 0 else 1.0
    return att * max(0.0, 1.0 - t / r) ** 2


def tone(f0, f1, dur, wave_fn="sine", a=0.004, vib=0.0):
    n = int(dur * SR)
    out = []
    ph = 0.0
    for i in range(n):
        f = f0 + (f1 - f0) * i / n
        f *= 1.0 + vib * math.sin(i / SR * 2 * math.pi * 6)
        ph += 2 * math.pi * f / SR
        if wave_fn == "sine":
            v = math.sin(ph)
        elif wave_fn == "square":
            v = 0.6 if math.sin(ph) > 0 else -0.6
        elif wave_fn == "tri":
            v = 2 / math.pi * math.asin(math.sin(ph))
        else:
            v = random.uniform(-1, 1)
        out.append(v * env(i, n, a))
    return out


def mix(*parts):
    n = max(len(p[1]) + int(p[0] * SR) for p in parts)
    out = [0.0] * n
    for off, s in parts:
        o = int(off * SR)
        for i, x in enumerate(s):
            out[o + i] += x
    return out


def notes(freqs, step, dur, fn="tri"):
    return mix(*[(i * step, tone(f, f, dur, fn)) for i, f in enumerate(freqs)])


write("click", tone(900, 600, 0.05, "tri"))
write("pop", tone(300, 900, 0.09, "sine"))
write("coin", mix((0, tone(988, 988, 0.08, "square")), (0.07, tone(1319, 1319, 0.25, "square"))))
write("buy", notes([523, 659, 784], 0.06, 0.18, "square"))
write("error", mix((0, tone(180, 150, 0.12, "square")), (0.13, tone(150, 120, 0.16, "square"))))
write("love", mix((0, tone(600, 900, 0.15, "sine", vib=0.02)), (0.15, tone(800, 1200, 0.2, "sine", vib=0.02))))
write("lay", mix((0, tone(500, 220, 0.12, "sine")), (0.1, tone(220, 440, 0.1, "tri"))))
write("crack", [random.uniform(-1, 1) * env(i, 2600, 0.001) for i in range(2600)])
write("hatch", mix((0, [random.uniform(-1, 1) * env(i, 5000, 0.001) for i in range(5000)]),
                   (0.08, notes([523, 659, 784, 1047], 0.07, 0.22, "tri"))))
write("grow", notes([392, 523, 659], 0.05, 0.16, "sine"))
write("clue", mix((0, tone(1319, 1319, 0.12, "sine")), (0.09, tone(1760, 1760, 0.3, "sine"))))
write("sparkle", mix(*[(i * 0.05, tone(1500 + i * 300, 1600 + i * 300, 0.18, "sine")) for i in range(6)]))
write("fanfare", mix((0, notes([523, 523, 523, 659], 0.12, 0.14, "square")), (0.5, tone(784, 784, 0.6, "square", vib=0.01)),
                     (0.5, tone(392, 392, 0.6, "tri"))))
write("sad", notes([392, 370, 349, 330], 0.16, 0.3, "tri"))
write("whoosh", [random.uniform(-1, 1) * math.sin(math.pi * i / 9000) * 0.6 for i in range(9000)])
write("day", mix((0, tone(660, 660, 0.12, "sine")), (0.1, tone(880, 880, 0.2, "sine"))))
print("sfx written to", OUT)
