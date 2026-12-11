#!/usr/bin/env python3
"""LWTS 8-bit pack (v3): triangle waves in a low register (about 146-590 Hz), short arpeggios, amplitude quantised to 5 bits
(a light 8-bit grain, no bright partials). Lossless 16-bit PCM WAV content under .oga names. Peaks -14..-22 dBFS.
Run: python3 -I gen_lwts8.py -> ~/.local/share/sounds/lwts/lwts8-<name>.oga and manifest-lwts8.tsv (not yet wired in Sounds.qml)."""
import sys, os as _os; sys.path.insert(0, _os.path.dirname(_os.path.abspath(__file__)))
import common
import math, os

R = 32000
OUT = _os.path.expanduser("~/.local/share/sounds/lwts")
TAU = 2 * math.pi
D3, A3, D4, FS4, A4, D5 = 146.83, 220.0, 293.66, 369.99, 440.0, 587.33
LEVELS = 16          # 5-bit amplitude steps


def tri(phase):
    return 2 / math.pi * math.asin(math.sin(phase))


def note(f, dur, attack=0.004, tau=0.09, peak=1.0):
    n = int(R * dur); a = max(1, int(R * attack)); out = []
    ph = 0.0
    for i in range(n):
        ph += TAU * f / R
        env = (i / a if i < a else 1.0) * math.exp(-(i / R) / tau)
        v = peak * env * tri(ph)
        out.append(round(v * LEVELS) / LEVELS)    # 5-bit quantisation
    return out


def place(parts):
    end = max(int(s * R) + len(x) for s, x in parts)
    buf = [0.0] * end
    for s, x in parts:
        o = int(s * R)
        for i, v in enumerate(x):
            buf[o + i] += v
    fade = int(R * 0.01)
    for i in range(min(fade, end)):
        buf[end - 1 - i] *= i / fade
    return buf


S = {
    "lwts8-notify": place([(0.00, note(D4, 0.14, tau=0.05)), (0.09, note(A4, 0.18, tau=0.06, peak=0.8))]),
    "lwts8-warn":   place([(0.00, note(A3, 0.18, tau=0.07)), (0.14, note(D3, 0.26, tau=0.10, peak=0.8))]),
    "lwts8-plug":   place([(0.00, note(D4, 0.10, tau=0.05)), (0.06, note(FS4, 0.10, tau=0.05, peak=0.9)), (0.12, note(A4, 0.20, tau=0.08, peak=0.8))]),
    "lwts8-unplug": place([(0.00, note(A4, 0.10, tau=0.05)), (0.06, note(FS4, 0.10, tau=0.05, peak=0.9)), (0.12, note(D4, 0.20, tau=0.08, peak=0.8))]),
    "lwts8-tick":   place([(0.00, note(A4, 0.03, tau=0.012, peak=0.5))]),
    "lwts8-capture": place([(0.00, note(A3, 0.05, tau=0.02)), (0.05, note(D3, 0.07, tau=0.025, peak=0.8))]),
    "lwts8-login":  place([(0.00, note(D3, 0.30, tau=0.14, peak=0.6)), (0.08, note(A3, 0.30, tau=0.14, peak=0.6)),
                          (0.16, note(D4, 0.30, tau=0.14, peak=0.5)), (0.24, note(FS4, 0.40, tau=0.18, peak=0.5))]),
    "lwts8-open":   place([(0.00, note(D4, 0.07, tau=0.03, peak=0.8)), (0.05, note(A4, 0.08, tau=0.03, peak=0.7))]),
    "lwts8-close":  place([(0.00, note(A4, 0.07, tau=0.03, peak=0.8)), (0.05, note(D4, 0.08, tau=0.03, peak=0.7))]),
    "lwts8-ws":     place([(0.00, note(FS4, 0.05, tau=0.02, peak=0.5))]),
    "lwts8-monitor": place([(0.00, note(A3, 0.05, tau=0.02, peak=0.6)), (0.07, note(A4, 0.06, tau=0.02, peak=0.5))]),
}

PEAK_DB = {"lwts8-login": -14.0, "lwts8-warn": -15.0, "lwts8-capture": -17.0, "lwts8-tick": -22.0, "lwts8-ws": -20.0, "lwts8-monitor": -19.0}
DEFAULT_PEAK_DB = -16.0


def write_lossless(path, samples, peak_db):
    g = 10 ** (peak_db / 20) / max(1e-9, max(abs(v) for v in samples))
    common._wav(path, [v * g for v in samples], R)


os.makedirs(OUT, exist_ok=True)
for name, smp in S.items():
    write_lossless(f"{OUT}/{name}.oga", smp, PEAK_DB.get(name, DEFAULT_PEAK_DB))
open(OUT + "/manifest-lwts8.tsv", "w").write("".join(f"lwts8\tphrase\t{k}\n" for k in S))
print(len(S), "sounds ->", OUT)
