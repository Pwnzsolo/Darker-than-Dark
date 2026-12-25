"""The stone golem: a sleepy wall of boulders, plated in front, with the crystal that powers it bare on its back."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import eyes

ROCK, PALE, GLOW = "6a5a68", "a08f98", "4fd8f0"
rng = np.random.default_rng(5)
LO, HI = (-3.3, -2.2, -0.05), (3.3, 2.2, 7.6)
b = Clay(LO, HI, 0.034, ROCK)


def boulder(c, h, k=0.03, R=None, col=ROCK, sym=False, r=0.22):
    """A lump with flat chipped faces."""
    c, h = V(*c), V(*h)
    cuts = [(d / np.linalg.norm(d), rng.uniform(0.8, 0.95)) for d in rng.normal(size=(9, 3)).astype(np.float32)]
    f0, lo, hi = box(c, h, min(r, float(h.min()) * 0.6), R)

    def f(p):
        q = (p - c) / h
        d = f0(p)
        for n, w in cuts:
            d = np.maximum(d, (q @ n - w * float(np.abs(n).sum()) * 0.8) * float(h.min()))
        return d

    b.add((f, lo, hi), k, col, sym)


boulder((0, 0.05, 2.35), (0.85, 0.62, 0.42))
boulder((0, 0.0, 3.15), (1.0, 0.72, 0.5))
boulder((0, 0.15, 4.5), (1.65, 0.95, 1.05), r=0.4)
boulder((0.0, -0.75, 4.55), (1.25, 0.4, 0.85), R=rot(-6), col=PALE)  # chest plate
boulder((0.95, -0.72, 4.3), (0.55, 0.36, 0.6), R=rot(0, 8, 22), col=PALE, sym=True)
boulder((0, -0.72, 3.4), (0.62, 0.32, 0.36), col=PALE)
SH, EL, WR = (1.85, 0.05, 5.0), (2.25, 0.12, 3.6), (2.3, -0.2, 2.3)
boulder((1.95, 0.05, 5.05), (0.72, 0.72, 0.68), sym=True, r=0.35)
boulder((2.15, 0.08, 4.1), (0.42, 0.44, 0.5), sym=True)
boulder((2.3, -0.05, 2.95), (0.58, 0.6, 0.68), sym=True, r=0.3)
boulder((2.3, -0.3, 1.85), (0.5, 0.55, 0.42), sym=True)
for x, y in ((2.02, -0.72), (2.32, -0.78), (2.6, -0.62)):
    boulder((x, y, 1.62), (0.15, 0.2, 0.3), sym=True)
boulder((1.82, -0.5, 1.8), (0.14, 0.24, 0.17), sym=True)
HIP, KN, AN = (0.62, 0.05, 2.2), (0.78, -0.08, 1.35), (0.8, 0.02, 0.6)
boulder((0.7, 0.0, 1.78), (0.46, 0.48, 0.44), sym=True)
boulder((0.8, 0.0, 0.98), (0.42, 0.44, 0.4), sym=True)
boulder((0.82, -0.2, 0.3), (0.56, 0.74, 0.32), sym=True, r=0.18)
# ---- head: one wide block with a heavy brow and a cracked jaw
boulder((0, -0.55, 5.85), (0.72, 0.6, 0.55), r=0.25)
boulder((0, -1.0, 6.12), (0.78, 0.3, 0.2), R=rot(8), col=PALE)
boulder((0, -0.95, 5.42), (0.6, 0.34, 0.2), col=PALE)
b.cut(box((0.3, -1.12, 5.84), (0.22, 0.25, 0.13), 0.06), 0.03, "1c1620", True)
b.cut(box((0, -1.3, 5.64), (0.5, 0.2, 0.035), 0.02), 0.03, "1c1620")
b.add(box((0, -1.2, 5.8), (0.11, 0.12, 0.2), 0.05), 0.04, PALE)
for i in range(4):
    b.add(box((-0.3 + i * 0.2, -1.22, 5.63), (0.055, 0.07, 0.05), 0.02), 0.01, "d8ccd0")


def stone(p, c, n):
    f = noise(p, 2.5) * 0.35 + noise(p, 9) * 0.22 + noise(p, 30) * 0.12
    dark = np.abs(c - rgb("1c1620")).sum(1) < 0.02
    k = c * (0.62 + f)[:, None]
    a = np.abs(noise(p + 0.15 * noise(p, 5)[:, None], 1.7, 8) - 0.5) / 1.7  # glowing veins
    on = noise(p, 0.9, 2) > 0.52
    k = k + (rgb("2a8ca8") - k) * (np.clip(1 - a / 0.035, 0, 1) * on * 0.7)[:, None]
    k = k + (rgb("b6fbff") - k) * (np.clip(1 - a / 0.012, 0, 1) * on)[:, None]
    top = np.clip(n[:, 2] * 1.5 - 0.75 + (noise(p, 4, 6) - 0.5), 0, 1) * 0.35
    k = k + (rgb("c4b2bc") - k) * top[:, None]
    return np.where(dark[:, None], c, k)


b.mesh("Rock", stone, 0.88)
e = Clay((-0.7, -1.3, 5.6), (0.7, -0.7, 6.1), 0.012, GLOW)
e.add(ball((0.3, -1.05, 5.84), (0.13, 0.1, 0.1)), 0.01, None, True)
e.mesh("Eyes", lambda p, c, n: rgb("f2ffff") + (rgb("38c8f0") - rgb("f2ffff")) * np.clip(np.hypot(np.abs(p[:, :1]) - 0.3, p[:, 2:3] - 5.84) / 0.12, 0, 1), 0.2)
g = Clay((-2.4, 0.2, 3.2), (2.4, 2.4, 7.2), 0.026, GLOW)
for a, d, L, r in (((0, 0.7, 4.7), (0, 0.75, 0.75), 2.0, 0.42), ((0.5, 0.7, 4.6), (0.55, 0.8, 0.5), 1.45, 0.3), ((-0.5, 0.7, 4.75), (-0.6, 0.7, 0.6), 1.5, 0.3), ((0.15, 0.75, 4.1), (0.2, 0.95, 0.05), 1.2, 0.26),
                   ((-0.4, 0.7, 4.05), (-0.45, 0.9, -0.1), 0.95, 0.22), ((0.85, 0.5, 5.1), (0.55, 0.45, 0.9), 1.1, 0.2), ((-0.85, 0.5, 5.2), (-0.5, 0.4, 0.95), 0.95, 0.19)):
    a, d = V(*a), V(*d) / np.linalg.norm(d)
    g.add(gem(a, a + d * L, r, 0.4, 6, rng.uniform(0, 1)), 0.004)


def shine(lo, hi, z0, z1):
    L = V(0.4, 0.3, 0.86)

    def paint(p, c, n):
        t = np.clip((p[:, 2:3] - z0) / (z1 - z0), 0, 1)
        facet = 0.62 + 0.55 * np.clip(n @ L, -0.3, 1)[:, None]
        vein = np.clip((noise(p, (5, 5, 1.5), 3) - 0.6) * 4, 0, 1)[:, None] * 0.35
        return (rgb(lo) * (1 - t) + rgb(hi) * t) * facet + vein * rgb("ffffff")

    return paint


g.mesh("Crystal", shine("1f7fb8", "a8f8ff", 3.9, 6.4), 0.12)
RIG = dict(
    root=(0, 0.02, 2.8),
    joints=dict(Waist=(0, 0.05, 2.75), Neck=(0, -0.35, 5.35), Shoulder=(1.6, 0.05, 5.0), Elbow=EL, Wrist=WR, Hip=HIP, Knee=KN, Ankle=AN),
    own=dict(LowerTorso=[((-0.4, 0.05, 2.35), (0.4, 0.05, 2.35), 0.5)], UpperTorso=[((0, 0, 3.3), (0, 0.2, 4.9), 1.2)], Head=[((0, -0.8, 5.6), (0, -0.8, 6.2), 0.65)],
             UpperArm=[((1.95, 0.05, 5.1), EL, 0.6)], LowerArm=[(EL, WR, 0.55)], Hand=[(WR, (2.3, -0.55, 1.5), 0.42)],
             UpperLeg=[(HIP, KN, 0.46)], LowerLeg=[(KN, AN, 0.42)], Foot=[(AN, (0.82, -0.6, 0.2), 0.4)]),
    only=dict(Eyes=("Head",), Crystal=("UpperTorso",)), tris=11500, face=-0.9)
