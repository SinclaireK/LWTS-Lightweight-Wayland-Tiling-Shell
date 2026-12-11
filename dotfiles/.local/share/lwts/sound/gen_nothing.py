#!/usr/bin/env python3
"""Nothing-style pack (v4): the only reference found (Inverse interview with Nothing's sound studio): "weird blips and crackles".
So each event = a short blip (square-ish tone with a quick pitch drop, 400-1200 Hz, 20-60 ms) and, for some, a soft crackle
(noise burst through a one-pole low-pass, 8-15 ms). No melody, no arpeggio. Lossless 16-bit PCM WAV content under .oga names.
Run: python3 -I gen_nothing.py -> ~/.local/share/sounds/lwts/nothing-<name>.oga and manifest-nothing.tsv (not wired yet)."""
import sys, os as _os; sys.path.insert(0, _os.path.dirname(_os.path.abspath(__file__)))
import common
import math, os, random

R = 32000
OUT = _os.path.expanduser("~/.local/share/sounds/lwts")
TAU = 2 * math.pi
rnd = random.Random(7)


def blip(f0, f1, dur, peak=1.0, decay=0.02):
    """square-ish blip: sine + odd harmonic with a fast exponential pitch drop from f0 to f1"""
    n = int(R * dur); out = []; ph = 0.0; a = int(R * 0.002)
    for i in range(n):
        t = i / R
        f = f1 + (f0 - f1) * math.exp(-t / (decay * 1.5))
        ph += TAU * f / R
        s = math.sin(ph) + 0.25 * math.sin(3 * ph)
        env = (i / a if i < a else 1.0) * math.exp(-t / decay)
        out.append(peak * env * s * 0.8)
    return out


def crackle(dur, peak=0.3):
    """noise burst, one-pole low-pass (soft, no hiss)"""
    n = int(R * dur); out = []; y = 0.0; k = 0.25
    for i in range(n):
        env = math.exp(-(i / R) / (dur * 0.35))
        y += k * (rnd.uniform(-1, 1) - y)
        out.append(peak * env * y)
    return out


def place(parts):
    end = max(int(s * R) + len(x) for s, x in parts)
    buf = [0.0] * end
    for s, x in parts:
        o = int(s * R)
        for i, v in enumerate(x):
            buf[o + i] += v
    fade = int(R * 0.008)
    for i in range(min(fade, end)):
        buf[end - 1 - i] *= i / fade
    return buf


S = {
    "nothing-notify":  place([(0.00, blip(1000, 700, 0.05)), (0.08, blip(1200, 900, 0.04, 0.8))]),
    "nothing-warn":    place([(0.00, blip(500, 300, 0.06)), (0.04, crackle(0.012, 0.25)), (0.12, blip(420, 260, 0.07, 0.8))]),
    "nothing-plug":    place([(0.00, blip(600, 900, 0.04)), (0.06, crackle(0.01, 0.2)), (0.10, blip(900, 1100, 0.05, 0.9))]),
    "nothing-unplug":  place([(0.00, blip(1100, 800, 0.04)), (0.06, crackle(0.01, 0.2)), (0.10, blip(800, 550, 0.05, 0.9))]),
    "nothing-tick":    place([(0.00, blip(900, 800, 0.02, 0.5, 0.008))]),
    "nothing-capture": place([(0.00, crackle(0.02, 0.35)), (0.02, blip(500, 330, 0.05))]),
    "nothing-login":   place([(0.00, blip(400, 300, 0.10, 0.6, 0.04)), (0.12, crackle(0.02, 0.2)), (0.16, blip(600, 450, 0.08, 0.5))]),
    "nothing-open":    place([(0.00, blip(600, 900, 0.035, 0.8))]),
    "nothing-close":   place([(0.00, blip(900, 600, 0.035, 0.8))]),
    "nothing-ws":      place([(0.00, blip(800, 780, 0.02, 0.5, 0.008))]),
    "nothing-monitor": place([(0.00, blip(500, 480, 0.03, 0.6)), (0.07, blip(900, 880, 0.03, 0.5))]),
    # session events (added 2026-12-01): lock engaged = a blip down into a crackle, unlock = blip up, overview = two soft dots
    "nothing-lock":     place([(0.00, blip(700, 420, 0.07, 0.7)), (0.08, crackle(0.012, 0.22))]),
    "nothing-unlock":   place([(0.00, blip(450, 700, 0.06, 0.7)), (0.07, blip(700, 900, 0.04, 0.5))]),
    "nothing-check":    place([(0.00, blip(900, 1000, 0.025, 0.6, 0.01))]),
    "nothing-add":      place([(0.00, blip(600, 780, 0.03, 0.6, 0.012))]),
    "nothing-trash":    place([(0.00, blip(800, 420, 0.05, 0.6)), (0.03, crackle(0.012, 0.18))]),
    "nothing-empty":    place([(0.00, blip(700, 380, 0.07, 0.6)), (0.06, crackle(0.02, 0.2)), (0.14, blip(380, 300, 0.05, 0.4))]),
    "nothing-resize":   place([(0.00, blip(560, 620, 0.015, 0.4, 0.006))]),
    "nothing-overview": place([(0.00, blip(640, 630, 0.03, 0.5)), (0.06, blip(760, 750, 0.03, 0.45))]),
}

PEAK_DB = {"nothing-empty": -17.0, "nothing-check": -19.0, "nothing-add": -19.0, "nothing-trash": -17.0, "nothing-resize": -22.0, "nothing-lock": -16.0, "nothing-unlock": -16.0, "nothing-overview": -19.0, "nothing-login": -14.0, "nothing-warn": -15.0, "nothing-capture": -17.0, "nothing-tick": -22.0, "nothing-ws": -20.0, "nothing-monitor": -19.0}
DEFAULT_PEAK_DB = -16.0


def write_lossless(path, samples, peak_db):
    g = 10 ** (peak_db / 20) / max(1e-9, max(abs(v) for v in samples))
    common._wav(path, [v * g for v in samples], R)


os.makedirs(OUT, exist_ok=True)
for name, smp in S.items():
    write_lossless(f"{OUT}/{name}.oga", smp, PEAK_DB.get(name, DEFAULT_PEAK_DB))
open(OUT + "/manifest-nothing.tsv", "w").write("".join(f"nothing\tphrase\t{k}\n" for k in S))
print(len(S), "sounds ->", OUT)
