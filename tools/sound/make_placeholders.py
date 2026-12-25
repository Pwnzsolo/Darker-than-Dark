#!/usr/bin/env python3
"""Makes the placeholder fight and footstep sounds (rows 1-22 of docs/sound/SOUND_LIST.md).

hit_flesh is an ElevenLabs clip in assets/sounds/source, with its other takes re-pitched from that clip.
The rest are built from filtered noise and ringing tones. Fixed seeds, so a rerun gives the same sounds.
Needs numpy, scipy, soundfile and ffmpeg. Run from the repository root: python3 tools/sound/make_placeholders.py
"""
import subprocess
import sys
import zlib
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import butter, resample, sosfilt

SR = 44100
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/sounds"
SRC = OUT / "source"
rng = np.random.default_rng(0)


def n(sec):
    return int(sec * SR)


def ts(sec):
    return np.arange(n(sec)) / SR


def noise(sec):
    return rng.standard_normal(n(sec))


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, min(hi, 20000)], "band", fs=SR, output="sos"), x)


def unit(x):
    return x / (np.abs(x).max() + 1e-12)


def burst(sec, lo, hi, decay, attack=0.001):
    """Noise that starts at once and dies away; decay is the time to fall to 1/e."""
    t = ts(sec)
    return unit(band(noise(sec), lo, hi)) * np.minimum(t / attack, 1) * np.exp(-t / decay)


def ring(sec, partials):
    """Struck object: partials are (frequency, level, decay)."""
    t = ts(sec)
    return unit(sum(a * np.exp(-t / d) * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) for f, a, d in partials)) * np.minimum(t / 0.0007, 1)


def thump(sec, f0, f1, decay):
    """Low body hit whose pitch drops from f0 to f1."""
    t = ts(sec)
    f = f1 + (f0 - f1) * np.exp(-t / 0.025)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / decay) * np.minimum(t / 0.0015, 1)


def whoosh(sec, f_lo, f_hi, peak=0.4, width=0.8):
    """Air moving past: noise swept up then down in pitch and level."""
    t = np.linspace(0, 1, n(sec))
    shape = np.where(t < peak, np.sin(np.pi / 2 * t / peak) ** 2, np.cos(np.pi / 2 * (np.maximum(t, peak) - peak) / (1 - peak)).clip(0) ** 1.6)
    centres = np.geomspace(f_lo, f_hi, 7)
    pos = shape * 6
    x = noise(sec)
    y = sum(unit(band(x, c * (1 - width / 3), c * (1 + width / 2), 1)) * np.exp(-((pos - i) ** 2) / 1.2) for i, c in enumerate(centres))
    return unit(y * shape)


def mix(*parts):
    """parts are (start seconds, level, samples)."""
    out = np.zeros(max(n(s) + len(x) for s, _, x in parts))
    for s, a, x in parts:
        out[n(s):n(s) + len(x)] += a * x
    return out


def scatter(count, start, end, make, lo=0.15, hi=0.6):
    return [(rng.uniform(start, end), rng.uniform(lo, hi), make()) for _ in range(count)]


def j(v, amount=0.08):
    return v * rng.uniform(1 - amount, 1 + amount)


def metal(sec, base, decay, count=9, tilt=0.8):
    ratios = [1, 1.52, 2.03, 2.76, 3.41, 4.13, 5.4, 6.27, 7.9][:count]
    return ring(sec, [(j(base * r, 0.015), tilt**i, decay / (1 + 0.35 * i)) for i, r in enumerate(ratios)])


def wood(sec, base, decay=0.03):
    return ring(sec, [(j(base * r, 0.03), a, decay / (1 + i * 0.5)) for i, (r, a) in enumerate([(1, 1), (1.83, 0.6), (2.71, 0.4), (3.9, 0.25)])])


def clip(name, ratio=1.0):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(SRC / name), "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)
    return resample(x, int(len(x) / ratio))


# --- the cues -------------------------------------------------------------------------------------------------

def swing_light(i):
    return mix((0, 1, whoosh(j(0.34), j(500), j(4200), 0.42)), (0.03, 0.3, whoosh(0.26, 2500, j(8500), 0.45)))


def hit_flesh(i):
    return clip("elevenlabs_sword_hit.mp3", [1, 1.09, 0.92, 0.85][i])


def swing_heavy(i):
    return mix((0, 1, whoosh(0.7, j(130), j(900), 0.45)), (0.04, 0.35, whoosh(0.55, 500, j(2600), 0.5)))


def bow_shot(i):
    twang = ring(0.35, [(j(145), 1, 0.07), (j(291), 0.6, 0.05), (j(440), 0.35, 0.035), (j(880), 0.2, 0.02)])
    return mix((0, 0.8, burst(0.05, 900, 6000, 0.008)), (0, 0.9, twang), (0, 0.5, wood(0.15, j(420))), (0.015, 0.5, whoosh(0.35, 1200, j(5500), 0.15)))


def hit_bone(i):
    crack = [(0, 1, burst(0.05, 1500, 9000, 0.006)), (0, 0.9, wood(0.15, j(950), 0.022)), (0, 0.5, thump(0.15, 190, 110, 0.04))]
    return mix(*crack, *scatter(6, 0.05, 0.3, lambda: wood(0.09, rng.uniform(900, 2300), 0.014)))


def hit_stone(i):
    parts = [(0, 1, burst(0.06, 2000, 12000, 0.006)), (0, 0.8, metal(0.35, j(1750), 0.05, 6)), (0, 0.7, thump(0.15, 230, 130, 0.03)), (0, 0.6, burst(0.15, 400, 2200, 0.02))]
    return mix(*parts, *scatter(9, 0.05, 0.4, lambda: burst(0.03, 1800, 7000, 0.005), 0.05, 0.25))


def hit_slime(i):
    def blob(f, sec):
        t = ts(sec)
        return np.sin(2 * np.pi * np.cumsum(f * (1 + 1.3 * t / sec)) / SR) * np.sin(np.pi * t / sec) ** 0.7
    parts = [(0, 1, burst(0.12, 250, 1800, 0.03)), (0, 0.8, thump(0.2, 170, 70, 0.06))]
    return mix(*parts, *[(rng.uniform(0.03, 0.3), rng.uniform(0.3, 0.7), blob(rng.uniform(180, 520), rng.uniform(0.03, 0.08))) for _ in range(6)])


def hit_ghost(i):
    chime = ring(0.6, [(j(1320), 1, 0.2), (j(1985), 0.6, 0.16), (j(2970), 0.35, 0.11), (j(1328), 0.7, 0.2)])
    return mix((0, 1, burst(0.55, 1500, 8000, 0.13, 0.006)), (0, 0.5, whoosh(0.5, 400, 2400, 0.15)), (0.01, 0.4, chime))


def block(i):
    return mix((0, 0.9, burst(0.06, 700, 6000, 0.009)), (0, 1, wood(0.3, j(210), 0.055)), (0, 0.8, thump(0.25, 160, 85, 0.06)), (0, 0.4, metal(0.5, j(830), 0.1)))


def perfect_block(i):
    return mix((0, 0.8, burst(0.04, 3000, 14000, 0.006)), (0, 1, metal(1.2, j(1180, 0.05), 0.42)), (0, 0.5, metal(1.2, j(1890, 0.05), 0.3)), (0, 0.4, thump(0.15, 200, 120, 0.03)))


def guard_break(i):
    splinters = scatter(12, 0.02, 0.3, lambda: burst(0.05, 900, 5000, 0.009), 0.15, 0.6)
    rattle = scatter(7, 0.15, 0.7, lambda: metal(0.2, rng.uniform(700, 1500), 0.05), 0.08, 0.3)
    return mix((0, 1, burst(0.12, 400, 7000, 0.02)), (0, 1, wood(0.4, j(150), 0.08)), (0, 1, thump(0.35, 150, 60, 0.1)), *splinters, *rattle)


def fall(weight, plates, spread):
    return [(0, 1, thump(0.4, 130, weight, 0.1)), (0, 0.7, burst(0.2, 150, 1500, 0.04)), (0.09, 0.6, thump(0.3, 120, weight * 1.1, 0.07)),
            *scatter(plates, 0, spread, lambda: metal(0.2, rng.uniform(600, 1900), 0.045), 0.1, 0.4)]


def knocked_down(i):
    return mix(*fall(j(52), 9, 0.4))


def slammed(i):
    grit = scatter(26, 0.12, 0.85, lambda: burst(0.03, 1200, 6500, 0.005), 0.03, 0.18)
    return mix(*fall(j(45), 5, 0.2), (0, 0.8, burst(0.3, 200, 3500, 0.05)), *grit)


def shoved(i):
    return mix((0, 1, thump(0.25, 150, j(80), 0.06)), (0, 0.6, burst(0.08, 300, 2500, 0.018)), (0, 0.5, metal(0.35, j(520), 0.07)), *scatter(3, 0.04, 0.2, lambda: metal(0.15, rng.uniform(900, 1700), 0.03), 0.1, 0.25))


def rooted(i):
    links = [(0.028 * k + rng.uniform(0, 0.01), 0.3 + 0.05 * k, metal(0.2, rng.uniform(1300, 2600), 0.04)) for k in range(12)]
    return mix(*links, (0.36, 1, metal(0.6, 640, 0.13)), (0.36, 0.9, thump(0.25, 150, 75, 0.06)), (0.36, 0.7, burst(0.06, 1000, 8000, 0.01)))


def backstab(i):
    return mix((0, 0.45, whoosh(0.12, 1500, 6000, 0.6)), (0.07, 0.6, metal(0.3, j(2300), 0.05, 5)), (0.07, 0.8, burst(0.08, 1200, 8000, 0.012)), (0.075, 1, thump(0.35, 170, j(58), 0.1)), (0.08, 0.6, burst(0.15, 200, 1400, 0.035)))


def wind_up(i):
    sec = 0.75
    t = ts(sec)
    f = 1500 + 1700 * (t / sec) ** 1.5
    scrape = sum(np.sin(2 * np.pi * np.cumsum(f * r * (1 + 0.01 * band(noise(sec), 20, 90))) / SR) * a for r, a in [(1, 1), (1.47, 0.6), (2.09, 0.4)])
    scrape = unit(scrape * (0.5 + 0.5 * unit(np.abs(band(noise(sec), 30, 200))))) * (0.25 + 0.75 * t / sec) * np.minimum((sec - t) / 0.06, 1)
    creak = scatter(14, 0, 0.3, lambda: wood(0.05, rng.uniform(320, 520), 0.01), 0.3, 0.7)
    return mix((0, 0.4, scrape), (0, 0.3, unit(band(noise(sec), 2500, 9000)) * (t / sec) * np.minimum((sec - t) / 0.06, 1)), *creak)


def step(heel, toe_at):
    return [(0, 1, heel()), (toe_at, 0.5, heel())]


def step_stone(i):
    def heel():
        return mix((0, 0.8, thump(0.12, 190, j(95), 0.025)), (0, 0.7, burst(0.05, 900, 4500, 0.008)), (0, 0.4, wood(0.06, j(700), 0.01)))
    return mix(*step(heel, rng.uniform(0.07, 0.11)), *scatter(7, 0.01, 0.17, lambda: burst(0.02, 2500, 8000, 0.004), 0.04, 0.15))


def step_wood(i):
    def heel():
        return mix((0, 1, wood(0.2, j(165, 0.12), 0.045)), (0, 0.6, thump(0.15, 140, 80, 0.04)), (0, 0.35, burst(0.04, 700, 3500, 0.007)))
    base = j(430, 0.25)
    creak = [(0.1 + 0.011 * k, 0.05 + 0.1 * rng.random(), wood(0.04, base * (1 + 0.015 * k), 0.008)) for k in range(12)] if i % 2 else []
    return mix(*step(heel, rng.uniform(0.08, 0.12)), *creak)


def step_carpet(i):
    def heel():
        return mix((0, 1, thump(0.15, 110, j(65), 0.035)), (0, 0.5, burst(0.12, 200, 1600, 0.03, 0.004)))
    return mix(*step(heel, rng.uniform(0.09, 0.12)), (0.02, 0.12, burst(0.2, 900, 3500, 0.06, 0.02)))


def step_grass(i):
    blades = scatter(34, 0, 0.24, lambda: burst(0.035, 2000, 9500, 0.007, 0.002), 0.1, 0.5)
    return mix((0, 0.8, thump(0.12, 120, j(70), 0.03)), (0, 0.5, burst(0.2, 1200, 6000, 0.05, 0.004)), *blades)


def step_armour(i):
    rings = scatter(26, 0, 0.26, lambda: metal(0.08, rng.uniform(2600, 5200), 0.014, 5), 0.08, 0.4)
    return mix((0, 0.6, metal(0.25, j(980), 0.04, 6)), (0.09, 0.4, metal(0.2, j(1350), 0.035, 6)), (0, 0.4, burst(0.03, 1500, 7000, 0.006)), *rings)


# cue: (function, takes, longest length in seconds)
CUES = {
    "swing_light": (swing_light, 3, 0.6), "swing_heavy": (swing_heavy, 3, 0.9), "bow_shot": (bow_shot, 3, 0.7),
    "hit_flesh": (hit_flesh, 4, 0.6), "hit_bone": (hit_bone, 3, 0.55), "hit_stone": (hit_stone, 3, 0.6),
    "hit_slime": (hit_slime, 3, 0.5), "hit_ghost": (hit_ghost, 2, 0.6), "block": (block, 3, 0.6),
    "perfect_block": (perfect_block, 2, 1.3), "guard_break": (guard_break, 2, 1.0), "knocked_down": (knocked_down, 2, 0.8),
    "slammed": (slammed, 2, 1.0), "shoved": (shoved, 2, 0.6), "rooted": (rooted, 1, 1.0), "backstab": (backstab, 2, 0.7),
    "wind_up": (wind_up, 2, 0.8), "step_stone": (step_stone, 6, 0.4), "step_wood": (step_wood, 6, 0.4),
    "step_carpet": (step_carpet, 4, 0.4), "step_grass": (step_grass, 4, 0.4), "step_armour": (step_armour, 4, 0.4),
}


def level(x):
    return 10 * np.log10(np.convolve(x**2, np.ones(220) / 220, "same") + 1e-12)


def finish(x, longest, presence):
    """Lift the mid tones by presence so small speakers carry the sound, cut silence at both ends, fade, and set the loudest 50 ms to -14 dB without passing -1.5 dB peak."""
    x = band(x, 30, 19000)
    x = x + presence * band(x, 350, 6000, 1)
    e = level(x)
    first = max(0, np.where(e > e.max() - 30)[0][0] - n(0.002))
    last = np.where(e > e.max() - 45)[0][-1]
    x = x[first:min(last + n(0.02), first + n(longest))].copy()
    a, b = n(0.001), min(n(0.05), len(x) // 4)
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.cos(np.linspace(0, np.pi / 2, b))
    loud = np.sqrt(np.convolve(x**2, np.ones(n(0.05)) / n(0.05), "valid").max())
    return x * min(10 ** (-14 / 20) / loud, 10 ** (-1.5 / 20) / np.abs(x).max())


def main():
    global rng
    only = set(sys.argv[1:])
    print("file seconds onset_ms peak_db loud_db centre_hz")
    for cue, (make, takes, longest) in CUES.items():
        if only and cue not in only:
            continue
        for i in range(takes):
            rng = np.random.default_rng(zlib.crc32(f"{cue}{i}".encode()))
            path = OUT / f"{cue}_{i + 1}.mp3"
            wav = path.with_suffix(".wav")
            sf.write(wav, finish(make(i), longest, 0 if cue == "hit_flesh" else 1.5), SR, subtype="PCM_16")
            subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(wav), "-map_metadata", "-1", "-c:a", "libmp3lame", "-b:a", "160k", str(path)], check=True)
            wav.unlink()
            y, _ = sf.read(path)
            e = level(y)
            spec = np.abs(np.fft.rfft(y)) ** 2
            centre = (spec * np.fft.rfftfreq(len(y), 1 / SR)).sum() / spec.sum()
            loud = 10 * np.log10(np.convolve(y**2, np.ones(n(0.05)) / n(0.05), "valid").max())
            print(f"{path.name} {len(y) / SR:.2f} {np.where(e > e.max() - 20)[0][0] / SR * 1000:.0f} {20 * np.log10(np.abs(y).max()):.1f} {loud:.1f} {centre:.0f}")


if __name__ == "__main__":
    main()
