"""The demon brute: a bull-horned heavyweight whose charcoal hide has cracked open over the fire inside."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import eyes

SKIN, RED, HORN, IRON = "3c2b30", "a8322a", "d9c6a0", "4c4a54"
LO, HI = (-3.3, -2.2, -0.05), (3.3, 2.0, 8.6)
b = Clay(LO, HI, 0.034, RED)
b.add(ball((0, 0.1, 3.0), (0.82, 0.66, 0.55)), 0.1)
b.add(ball((0, 0.0, 3.7), (0.92, 0.7, 0.75)), 0.25)
b.add(ball((0, 0.1, 5.0), (1.45, 0.95, 1.0)), 0.35)
b.add(ball((0, 0.4, 5.7), (1.2, 0.72, 0.65)), 0.3)
b.add(ball((0.62, -0.55, 5.15), (0.72, 0.38, 0.5)), 0.12, sym=True)  # chest
for z in (4.3, 3.9, 3.5):
    b.add(ball((0.24, -0.58, z), (0.25, 0.16, 0.2)), 0.07, None, True)
b.add(ball((1.55, 0.1, 5.6), (0.72, 0.66, 0.66)), 0.18, sym=True)
SH, EL, WR = (1.7, 0.08, 5.45), (2.15, 0.25, 4.05), (2.25, -0.35, 2.8)
b.add(limb(SH, EL, 0.55, 0.4), 0.12, sym=True)
b.add(ball((1.98, -0.12, 4.85), (0.46, 0.44, 0.6)), 0.12, sym=True)
b.add(limb(EL, WR, 0.46, 0.34), 0.1, sym=True)
b.add(ball((2.24, -0.02, 3.6), (0.5, 0.48, 0.6)), 0.12, sym=True)
b.add(ball((2.26, -0.45, 2.42), (0.36, 0.42, 0.42)), 0.12, sym=True)
for p, q, r in (((2.08, -0.72, 2.25), (1.98, -0.92, 1.92), (1.98, -0.8, 1.6)), ((2.3, -0.7, 2.15), (2.32, -0.88, 1.78), (2.3, -0.74, 1.48)), ((2.52, -0.48, 2.2), (2.6, -0.58, 1.84), (2.56, -0.46, 1.56)), ((1.98, -0.45, 2.45), (1.7, -0.68, 2.28), (1.62, -0.78, 2.0))):
    b.add(limb(p, q, 0.19, 0.17), 0.06, None, True)
    b.add(limb(q, r, 0.175, 0.14), 0.03, None, True)
    d = V(*r) - V(*q)
    b.add(limb(r, V(*r) + d * 0.75, 0.13, 0.015), 0.02, "2a2024", True)
# legs bend back like a bull's and end in hooves
HIP, KN, AN = (0.55, 0.05, 2.9), (0.85, -0.42, 1.95), (0.88, 0.42, 0.95)
b.add(limb(HIP, KN, 0.58, 0.42), 0.15, sym=True)
b.add(limb(KN, AN, 0.4, 0.25), 0.1, sym=True)
b.add(limb(AN, (0.88, -0.05, 0.4), 0.27, 0.24), 0.08, sym=True)
b.add(limb((0.88, -0.12, 0.36), (0.88, -0.2, 0.05), 0.3, 0.42), 0.05, "241c20", True)
b.cut(box((0.88, -0.55, 0.15), (0.045, 0.3, 0.3), 0.02), 0.04, "120c0e", True)
b.cut(box((0, 0, -0.55), (4, 4, 0.55), 0.01), 0.01)
# ---- head: a bull's, low between the shoulders
b.add(limb((0, 0.05, 5.8), (0, -0.55, 6.25), 0.62, 0.5), 0.2)
b.add(ball((0, -0.7, 6.6), (0.6, 0.58, 0.55)), 0.12)
b.add(limb((0, -0.95, 6.45), (0, -1.55, 6.15), 0.42, 0.33), 0.12)
b.add(ball((0, -1.62, 6.2), (0.34, 0.2, 0.22)), 0.08)
b.add(ball((0, -1.2, 5.85), (0.34, 0.42, 0.2)), 0.08)  # jaw
b.cut(ball((0.16, -1.8, 6.24), (0.09, 0.1, 0.07)), 0.04, "ff8a2a", True)
b.cut(ball((0.32, -1.16, 6.66), (0.18, 0.15, 0.12)), 0.05, "1c1216", True)
b.add(limb((0.06, -1.24, 6.76), (0.56, -0.98, 6.98), 0.14, 0.12), 0.08, None, True)
for i in range(6):
    u0, u1 = -1 + i / 3, -1 + (i + 1) / 3
    q = lambda u: (u * 0.36, -1.72 + 0.5 * u * u, 5.98 + 0.05 * u * u)
    b.cut(limb(q(u0), q(u1), 0.055, 0.055), 0.03, "ff7a1e")
b.add(limb((0.27, -1.55, 5.93), (0.33, -1.68, 6.3), 0.085, 0.015), 0.02, "f0e2c2", True)
b.add(limb((0.12, -1.72, 6.02), (0.12, -1.74, 5.86), 0.05, 0.01), 0.01, "f0e2c2", True)
b.add(ball((0.7, -0.5, 6.6), (0.26, 0.08, 0.14), rot(0, 15, 15)), 0.06, None, True)
T = [(0, 0.55, 2.95), (0.1, 1.2, 2.3), (0.5, 1.6, 1.6), (1.15, 1.7, 1.3), (1.75, 1.55, 1.65), (1.95, 1.45, 2.1)]
for i in range(5):
    b.add(limb(T[i], T[i + 1], 0.24 - 0.03 * i, 0.21 - 0.03 * i), 0.05)
for s in (-1, 1):  # spade at the end of the tail
    b.add(limb((1.97, 1.43, 2.15), (1.97 + 0.26 * s, 1.43, 2.2), 0.1, 0.06), 0.05, SKIN).add(limb((1.97 + 0.26 * s, 1.43, 2.2), (2.0, 1.4, 2.75), 0.07, 0.015), 0.05, SKIN)
b.add(limb((1.97, 1.43, 2.15), (2.0, 1.4, 2.7), 0.12, 0.02), 0.06, SKIN)


def cracks(p, k, off):
    """Thin branching lines where two noises cross zero."""
    a = noise(p + 0.12 * noise(p, 6)[:, None], k, off) - 0.5
    return np.abs(a) / k


def skin(p, c, n):
    f = noise(p, 3) * 0.4 + noise(p, 12) * 0.2
    red = np.linalg.norm(c - rgb(RED), axis=1) < 0.02
    crust = np.clip((noise(p, 1.5, 3) - 0.42) * 6 + np.abs(p[:, 0]) * 0.7 - 0.9 + (n[:, 1] > 0) * 0.6 + np.clip(2.6 - p[:, 2], 0, 1), 0, 1)
    k = np.where(red[:, None], rgb(RED) + (rgb(SKIN) - rgb(RED)) * crust[:, None], c) * (0.65 + f)[:, None]
    line = np.clip(1 - cracks(p, 2.1, 5) / 0.012, 0, 1) * (crust > 0.6) * red
    glow = np.clip(1 - cracks(p, 2.1, 5) / 0.04, 0, 1) * (crust > 0.6) * red
    k = k + (rgb("d8401a") - k) * (glow * 0.7)[:, None]
    return k + (rgb("ffc04a") - k) * line[:, None]


b.mesh("Skin", skin, 0.7)
eyes("Eyes", (0.3, -1.08, 6.64), 0.1, "fff6a8", "ff9a1e", "ffb03a", 0.16)
h = Clay((-2.3, -2.3, 6.2), (2.3, 0.6, 8.6), 0.024, HORN)
for s in (1, -1):
    H = [(0.45, -0.6, 6.9), (0.95, -0.45, 7.15), (1.45, -0.55, 7.3), (1.75, -0.95, 7.55), (1.72, -1.4, 7.95), (1.55, -1.6, 8.35)]
    for i in range(5):
        a, e = V(*H[i]) * V(s, 1, 1), V(*H[i + 1]) * V(s, 1, 1)
        h.add(limb(a, e, 0.31 - 0.055 * i, 0.26 - 0.055 * i if i < 4 else 0.012), 0.05)
        if i < 3:
            for t in (0.2, 0.6):
                m = a + (e - a) * t
                h.add(ball(m, (0.09, 0.33 - 0.055 * i, 0.33 - 0.055 * i), rot(0, -20 * s, 20 * s * i)), 0.04)
h.mesh("Horns", lambda p, c, n: (rgb("4a3630") + (c - rgb("4a3630")) * np.clip((np.abs(p[:, :1]) - 0.4) * 1.1, 0, 1)) * (0.7 + 0.45 * noise(p, 7))[:, None], 0.45)
m = Clay((-1.1, -1.5, 5.4), (1.1, 1.6, 8.2), 0.026, "ff7a1e")  # mane of flame
r = np.random.default_rng(3)
for i in range(30):
    t = i / 29
    base = V(r.uniform(-0.3, 0.3), -0.75 + 1.5 * t, 7.05 - 0.9 * t * t)
    up = V(r.uniform(-0.25, 0.25), 0.55, 0.75 - 0.5 * t)
    L = r.uniform(0.45, 0.8)
    m.add(limb(base, base + up * L * 0.6, 0.2, 0.13), 0.07)
    m.add(limb(base + up * L * 0.6, base + up * L * 1.15 + V(0, 0, 0.18), 0.13, 0.01), 0.04)
m.mesh("Mane", lambda p, c, n: rgb("ffdf6a") + (rgb("e8380e") - rgb("ffdf6a")) * np.clip(np.linalg.norm(p - V(0, 0.0, 6.4), axis=1) - 0.55 + 0.4 * noise(p, 5), 0, 1)[:, None], 0.7)
# ---- iron: a spiked shoulder plate, belt, bracers with a snapped chain
P = b.pts()
x, y, z = P[..., 0], P[..., 1], P[..., 2]
i_ = Clay(LO, HI, 0.034, IRON)
wr = np.abs(z - 3.15 - 0.02 * np.abs(x)) - 0.3
i_.d = np.maximum(b.d - 0.09, np.maximum(wr, 1.6 - np.abs(x)))
i_.d = np.minimum(i_.d, np.maximum(b.d - 0.1, np.maximum(np.abs(z - 2.98) - 0.17, np.abs(x) - 1.3)))
i_.d = np.minimum(i_.d, np.maximum(b.d - 0.1, np.maximum.reduce([5.55 - z + 0.3 * (x - 1.6), 1.0 - x, -(z - 4.9)])))
for q, d in (((1.35, 0.1, 6.15), (0.0, 0.0, 0.65)), ((1.8, 0.1, 6.1), (0.3, 0, 0.55)), ((2.15, 0.1, 5.8), (0.5, 0, 0.35))):
    i_.add(limb(q, V(*q) + V(*d), 0.17, 0.012), 0.05)
i_.add(ball((0, -0.75, 2.98), (0.34, 0.16, 0.34)), 0.03, "b8863a")
i_.cut(ball((0.12, -0.9, 3.03), (0.07, 0.1, 0.07)), 0.02, "2a1c14", True)
for k in range(4):
    i_.add(ring((-2.25, -0.75, 2.95 - k * 0.24), 0.13, 0.045, rot(90, 0, 0) if k % 2 else rot(0, 90, 0)), 0.01)


def iron(p, c, n):
    f = noise(p, 6)
    c = c * (0.55 + 0.6 * f + 0.2 * noise(p, 30))[:, None]
    return np.where((noise(p, 4, 5) + 0.2 * noise(p, 25) > 0.76)[:, None], rgb("7a3e26") * (0.7 + 0.5 * f)[:, None], c)


i_.mesh("Iron", iron, 0.45, 0.8)


def cloth(p):
    X, Y, Z = p[..., 0], p[..., 1], p[..., 2]
    a = np.arctan2(X, -Y)
    t = np.clip((2.95 - Z) / 1.6, 0, 1)
    r_ = np.hypot(X / 1.12, Y) - (0.82 + 0.16 * t + 0.03 * np.sin(a * 13) * t)
    gap = 1.35 + 1.1 * np.clip(np.abs(np.sin(a)) * 1.5 - 0.5, 0, 1)
    return np.maximum.reduce([np.abs(r_) - 0.05, Z - 2.95, (gap + (noise(p, (6, 6, 1)) - 0.5) * 0.6 - Z) * 0.8])


k = Clay((-1.5, -1.5, 0.9), (1.5, 1.5, 3.2), 0.028, "5a2230")
k.add((cloth, V(-1.4, -1.4, 1.0), V(1.4, 1.4, 3.0)), 0.01)
k.mesh("Cloth", lambda p, c, n: np.where((np.abs(p[:, 2] - 1.95 - 0.1 * np.abs(np.sin(p[:, 0] * 12))) < 0.05)[:, None], rgb("d08a3a"), c * (0.6 + 0.5 * noise(p, (9, 9, 3)))[:, None]), 0.95)
RIG = dict(
    root=(0, 0.02, 3.4),
    joints=dict(Waist=(0, 0.05, 3.35), Neck=(0, -0.4, 6.1), Shoulder=(1.5, 0.08, 5.55), Elbow=EL, Wrist=WR, Hip=HIP, Knee=KN, Ankle=AN),
    own=dict(LowerTorso=[((-0.35, 0.05, 2.9), (0.35, 0.05, 2.9), 0.7), ((0.05, 1.0, 2.5), (0.5, 1.6, 1.6), 0.4), ((0.5, 1.6, 1.6), (1.75, 1.6, 1.5), 0.45), ((1.9, 1.5, 1.8), (2.0, 1.4, 2.7), 0.45)], UpperTorso=[((0, 0, 3.9), (0, 0.3, 5.5), 1.15)], Head=[((0, -0.8, 6.3), (0, -0.9, 7.0), 0.6), ((0, -1.6, 6.1), (0, -1.0, 6.4), 0.45), ((-1.5, -0.7, 7.35), (1.5, -0.7, 7.35), 0.4), ((-1.7, -1.2, 7.7), (-1.6, -1.55, 8.3), 0.4), ((1.7, -1.2, 7.7), (1.6, -1.55, 8.3), 0.4)],
             UpperArm=[(SH, EL, 0.55)], LowerArm=[(EL, WR, 0.48)], Hand=[(WR, (2.25, -0.75, 1.7), 0.35)],
             UpperLeg=[(HIP, KN, 0.5)], LowerLeg=[(KN, AN, 0.36)], Foot=[(AN, (0.88, -0.2, 0.1), 0.34)]),
    only=dict(Eyes=("Head",), Horns=("Head",), Mane=("Head",), Cloth=("LowerTorso",)), tris=13000, face=-1.1)
