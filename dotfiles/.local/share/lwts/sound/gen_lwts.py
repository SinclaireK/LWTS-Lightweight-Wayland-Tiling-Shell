#!/usr/bin/env python3
"""LWTS pack v2: plain sine notes, no glides, no octave partial, no noise. Stored lossless (FLAC in an .oga container) so no
lossy-codec smear on short clips. Notes in D major (D4 A4 D5 F#5 A5). Peak per sound, the frequent events quietest.
Run: python3 -I gen_lwts.py -> ~/.local/share/sounds/lwts/lwts-<name>.oga and manifest-lwts.tsv (read by Sounds.qml)."""
import sys, os as _os; sys.path.insert(0, _os.path.dirname(_os.path.abspath(__file__)))
import common
import math, os

R = 32000
OUT = _os.path.expanduser("~/.local/share/sounds/lwts")
TAU = 2 * math.pi
D4, A4, D5, FS5, A5 = 293.66, 440.0, 587.33, 739.99, 880.0


def note(f, dur, attack=0.012, tau=0.09, peak=1.0):
    """A sine with a soft attack and an exponential release. No harmonics, no glide."""
    n = int(R * dur); a = max(1, int(R * attack))
    return [peak * (i / a if i < a else 1.0) * math.exp(-(i / R) / tau) * math.sin(TAU * f * i / R) for i in range(n)]


def place(parts):
    end = max(int(s * R) + len(x) for s, x in parts)
    buf = [0.0] * end
    for s, x in parts:
        o = int(s * R)
        for i, v in enumerate(x):
            buf[o + i] += v
    fade = int(R * 0.015)
    for i in range(min(fade, end)):
        buf[end - 1 - i] *= i / fade
    return buf


S = {
    "lwts-notify":  place([(0.00, note(D5, 0.22, tau=0.07)), (0.08, note(A5, 0.28, tau=0.09, peak=0.8))]),
    "lwts-warn":    place([(0.00, note(A4, 0.26, tau=0.10)), (0.16, note(D4, 0.36, tau=0.14, peak=0.8))]),
    "lwts-plug":    place([(0.00, note(D5, 0.18, tau=0.07)), (0.07, note(FS5, 0.18, tau=0.07, peak=0.9)), (0.14, note(A5, 0.28, tau=0.10, peak=0.8))]),
    "lwts-unplug":  place([(0.00, note(A5, 0.18, tau=0.07)), (0.07, note(FS5, 0.18, tau=0.07, peak=0.9)), (0.14, note(D5, 0.28, tau=0.10, peak=0.8))]),
    "lwts-tick":    place([(0.00, note(A5, 0.06, tau=0.02, peak=0.5))]),
    "lwts-capture": place([(0.00, note(A4, 0.14, tau=0.05))]),
    "lwts-login":   place([(0.00, note(D4, 0.60, attack=0.08, tau=0.30, peak=0.6)), (0.04, note(A4, 0.60, attack=0.08, tau=0.30, peak=0.5)),
                          (0.08, note(D5, 0.60, attack=0.08, tau=0.28, peak=0.4))]),
    "lwts-open":    place([(0.00, note(D5, 0.12, tau=0.05, peak=0.8)), (0.07, note(A5, 0.12, tau=0.05, peak=0.7))]),
    "lwts-close":   place([(0.00, note(A5, 0.12, tau=0.05, peak=0.8)), (0.07, note(D5, 0.12, tau=0.05, peak=0.7))]),
    "lwts-ws":      place([(0.00, note(FS5, 0.08, tau=0.03, peak=0.5))]),
    "lwts-monitor": place([(0.00, note(A4, 0.07, tau=0.03, peak=0.6)), (0.09, note(A5, 0.08, tau=0.03, peak=0.5))]),
}

PEAK_DB = {"lwts-login": -14.0, "lwts-warn": -15.0, "lwts-capture": -17.0, "lwts-tick": -22.0, "lwts-ws": -20.0, "lwts-monitor": -19.0}
DEFAULT_PEAK_DB = -16.0


def write_lossless(path, samples, peak_db):
    """16-bit PCM WAV content under the .oga name (Sounds.qml paths end in .oga; libsndfile reads it by content). No lossy codec."""
    g = 10 ** (peak_db / 20) / max(1e-9, max(abs(v) for v in samples))
    common._wav(path, [v * g for v in samples], R)


os.makedirs(OUT, exist_ok=True)
for name, smp in S.items():
    write_lossless(f"{OUT}/{name}.oga", smp, PEAK_DB.get(name, DEFAULT_PEAK_DB))
open(OUT + "/manifest-lwts.tsv", "w").write("".join(f"lwts\tphrase\t{k}\n" for k in S))
print(len(S), "sounds ->", OUT)
