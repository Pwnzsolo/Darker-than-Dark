"""The troll: a mossy bridge-sitter, all shoulders and fists, with a tiny temper-filled head and mushrooms on its back."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import eyes

SKIN, DARK, PALE, MOSS = "6f8f96", "46606c", "a9bdb0", "6c8a35"
rng = np.random.default_rng(12)
LO, HI = (-3.2, -2.4, -0.05), (3.2, 2.0, 8.2)
b = Clay(LO, HI, 0.034, SKIN)
b.add(ball((0, 0.1, 2.6), (0.95, 0.78, 0.6)), 0.1)
b.add(ball((0, -0.2, 3.35), (1.1, 1.0, 0.95)), 0.3)  # gut
b.add(ball((0, 0.05, 4.8), (1.4, 0.95, 1.1)), 0.4)
b.add(ball((0, 0.5, 5.5), (1.35, 0.72, 0.8)), 0.35)
b.add(ball((0.6, -0.5, 5.0), (0.75, 0.32, 0.36)), 0.35, sym=True)
b.add(ball((1.5, 0.1, 5.4), (0.72, 0.68, 0.72)), 0.25, sym=True)
SH, EL, WR = (1.65, 0.08, 5.25), (2.15, 0.2, 3.7), (2.2, -0.35, 2.3)
b.add(limb(SH, EL, 0.56, 0.4), 0.15, sym=True)
b.add(limb(EL, WR, 0.46, 0.4), 0.12, sym=True)
b.add(ball((2.2, -0.05, 3.05), (0.52, 0.52, 0.66)), 0.15, sym=True)
b.add(ball((2.2, -0.45, 1.9), (0.36, 0.44, 0.42)), 0.12, sym=True)
for p, q, r in (((2.02, -0.75, 1.75), (1.92, -0.95, 1.4), (1.92, -0.82, 1.08)), ((2.24, -0.72, 1.65), (2.26, -0.9, 1.25), (2.24, -0.76, 0.95)), ((2.46, -0.5, 1.7), (2.54, -0.6, 1.32), (2.5, -0.48, 1.04)), ((1.92, -0.45, 1.95), (1.62, -0.68, 1.75), (1.54, -0.78, 1.48))):
    b.add(limb(p, q, 0.2, 0.185), 0.06, None, True)
    b.add(limb(q, r, 0.19, 0.16), 0.03, None, True)
    b.add(ball(tuple(V(*r) + V(0, -0.12, -0.06)), (0.1, 0.07, 0.11)), 0.01, "3a3a34", True)
HIP, KN, AN = (0.62, 0.08, 2.5), (0.86, -0.2, 1.5), (0.86, 0.08, 0.55)
b.add(limb(HIP, KN, 0.56, 0.42), 0.15, sym=True)
b.add(limb(KN, AN, 0.43, 0.36), 0.1, sym=True)
b.add(ball((0.88, -0.2, 0.28), (0.45, 0.62, 0.3)), 0.12, sym=True)
for x in (0.6, 0.88, 1.16):
    b.add(ball((x, -0.78 + abs(x - 0.88) * 0.3, 0.2), (0.17, 0.2, 0.18)), 0.04, None, True)
    b.add(ball((x, -0.95 + abs(x - 0.88) * 0.3, 0.25), (0.11, 0.06, 0.1)), 0.01, "3a3a34", True)
# ---- head sunk between the shoulders
b.add(limb((0, 0.0, 5.7), (0, -0.7, 6.05), 0.6, 0.5), 0.2)
b.add(ball((0, -0.85, 6.35), (0.62, 0.6, 0.55)), 0.12)
b.add(ball((0, -1.1, 5.92), (0.58, 0.46, 0.36)), 0.12)  # underslung jaw
b.add(limb((0.05, -1.38, 6.55), (0.52, -1.14, 6.62), 0.13, 0.11), 0.1, None, True)
b.cut(ball((0.26, -1.4, 6.36), (0.17, 0.13, 0.11)), 0.05, DARK, True)
b.add(limb((0, -1.3, 6.4), (0, -1.78, 6.12), 0.13, 0.23), 0.08, "8a9c92")  # drooping nose
b.add(ball((0.17, -1.68, 6.08), (0.13, 0.15, 0.11)), 0.05, "8a9c92", True)
b.cut(ball((0.1, -1.86, 6.0), (0.05, 0.06, 0.05)), 0.02, DARK, True)
for i in range(8):
    u0, u1 = -1 + i / 4, -1 + (i + 1) / 4
    q = lambda u: b.snap((u * 0.44, -1.6 + 0.25 * u * u, 5.86 - 0.08 * u * u))[0]
    b.cut(limb(q(u0), q(u1), 0.06, 0.06), 0.03, "33191c")
b.add(limb((0.33, -1.46, 5.8), (0.42, -1.62, 6.16), 0.095, 0.02), 0.02, "e9dcb8")
b.add(limb((-0.33, -1.46, 5.8), (-0.4, -1.58, 5.98), 0.095, 0.055), 0.02, "e9dcb8")  # one broken tusk
b.add(ball((0.72, -0.72, 6.3), (0.26, 0.09, 0.2), rot(0, -25, 20)), 0.08, None, True)
b.cut(ball((0.76, -0.82, 6.31), (0.17, 0.06, 0.12), rot(0, -25, 20)), 0.03, "8a7a72", True)


def skin(p, c, n):
    f = noise(p, 3) * 0.35 + noise(p, 11) * 0.2
    c = c * (0.68 + f)[:, None]
    belly = np.clip((-n[:, 1] - 0.4) * 2, 0, 1) * (np.abs(p[:, 0]) < 1.1) * (p[:, 2] > 2.4) * (p[:, 2] < 5.4)
    c = c + (rgb(PALE) * (0.7 + f)[:, None] - c) * (belly * 0.55)[:, None]
    wart = noise(p, 6, 4) > 0.8
    c = np.where(wart[:, None], c * V(0.72, 0.8, 0.72), c)
    top = np.clip(n[:, 2] * 1.6 + (n[:, 1] > 0) * 0.5 - 0.7 + (noise(p, 4, 7) - 0.5) * 1.6, 0, 1) * (p[:, 2] > 4.2)
    return c + (rgb(MOSS) * (0.5 + 0.8 * noise(p, 18))[:, None] - c) * (top * 0.9)[:, None]


for i in range(46):  # moss clumps over the back and shoulders
    X, Z = rng.uniform(-1.9, 1.9), rng.uniform(4.9, 6.3)
    q, n_ = b.snap((X, 0.9, Z))
    if n_[2] > -0.1 and q[2] > 4.6 and q[1] > 0.05:
        b.add(ball(q, (rng.uniform(0.1, 0.24), 0.14, 0.09)), 0.06, MOSS)
        if i % 2:
            b.tuft(q, (0, 0.3, -1), rng.uniform(0.25, 0.55), 0.06, "587329", bend=(0, 0, -0.4))
b.mesh("Skin", skin, 0.78)
eyes("Eyes", (0.26, -1.3, 6.36), 0.105, "ffdf5a", "c8641a", "f0e6c6", 0.3)
m = Clay((-1.9, -0.4, 5.0), (1.9, 1.7, 7.8), 0.02, "e9ddc4")
for X, Y, Z, hgt, r in ((0.75, 0.75, 6.0, 0.6, 0.32), (1.12, 0.62, 5.95, 0.36, 0.2), (0.45, 0.95, 5.85, 0.3, 0.16), (-0.95, 0.7, 6.0, 0.42, 0.24)):
    q, n_ = b.snap((X, Y, Z))
    t = q + V(n_[0] * 0.2, n_[1] * 0.25, hgt)
    m.add(limb(q - V(0, 0, 0.08), t, r * 0.34, r * 0.26), 0.02)
    m.add(ball(t, (r, r, r * 0.72)), 0.01, "c8452f")
    m.cut(box(t - V(0, 0, r * 0.95), (r * 1.2, r * 1.2, r * 0.75), 0.02), 0.03, "e9ddc4")
    m.add(limb(q - V(0, 0, 0.08), t, r * 0.4, r * 0.32), 0.03, "e9ddc4")
    for j in range(7):
        a, w = j * 2.4, 0.25 + 0.09 * j
        s_ = V(math.cos(a) * w * r, math.sin(a) * w * r, r * 0.72 * math.sqrt(max(0, 1 - w * w)))
        m.add(ball(t + s_, r * 0.15), 0.004, "fff4da")
m.mesh("Mushrooms", lambda p, c, n: c * (0.75 + 0.35 * noise(p, 12))[:, None], 0.5)


def cloth(p):
    X, Y, Z = p[..., 0], p[..., 1], p[..., 2]
    a = np.arctan2(X, -Y)
    t = np.clip((2.95 - Z) / 1.6, 0, 1)
    r = np.hypot(X / 1.12, Y - 0.0) - (0.98 + 0.12 * t + 0.03 * np.sin(a * 11) * t)
    gap = 1.55 + 0.75 * np.clip(np.abs(np.sin(a)) * 1.4 - 0.35, 0, 1)
    hem = gap + (noise(p, (5, 5, 1)) - 0.5) * 0.55
    return np.maximum.reduce([np.abs(r) - 0.055, Z - 2.95, (hem - Z) * 0.8])


k = Clay((-1.7, -1.7, 1.0), (1.7, 1.6, 3.3), 0.028, "7a5a38")
k.add((cloth, V(-1.6, -1.6, 1.1), V(1.6, 1.5, 3.0)), 0.01)
k.mesh("Hide", lambda p, c, n: c * (0.5 + 0.55 * noise(p, (9, 9, 3)) + 0.25 * noise(p, 26))[:, None], 0.95)
r_ = Clay((-1.7, -1.7, 2.5), (1.7, 1.6, 3.3), 0.022, "c2a878")
for i in range(48):
    a0, a1 = i * math.pi / 24, (i + 1) * math.pi / 24
    f = lambda a, w: (math.sin(a) * 1.16, -math.cos(a) * 1.04, 2.88 + 0.045 * math.sin(a * 24 + w))
    r_.add(limb(f(a0, 0), f(a1, 0), 0.075, 0.075), 0.01)
    r_.add(limb(f(a0, 3.1), f(a1, 3.1), 0.07, 0.07), 0.01, "a88c5c")
r_.add(ball((0.35, -1.12, 2.86), (0.17, 0.13, 0.16)), 0.03)
r_.add(limb((0.35, -1.16, 2.84), (0.5, -1.2, 2.3), 0.065, 0.08), 0.02)
r_.add(limb((0.33, -1.16, 2.84), (0.27, -1.22, 2.4), 0.065, 0.08), 0.02)
r_.mesh("Rope", lambda p, c, n: c * (0.55 + 0.6 * noise(p, 22))[:, None], 0.95)
RIG = dict(
    root=(0, 0.02, 3.1),
    joints=dict(Waist=(0, 0.05, 3.1), Neck=(0, -0.45, 5.95), Shoulder=(1.5, 0.08, 5.35), Elbow=EL, Wrist=WR, Hip=HIP, Knee=KN, Ankle=AN),
    own=dict(LowerTorso=[((-0.35, 0.05, 2.55), (0.35, 0.05, 2.55), 0.75)], UpperTorso=[((0, 0, 3.7), (0, 0.3, 5.3), 1.2)], Head=[((0, -0.9, 6.0), (0, -0.95, 6.6), 0.55)],
             UpperArm=[(SH, EL, 0.55)], LowerArm=[(EL, WR, 0.48)], Hand=[(WR, (2.2, -0.75, 1.2), 0.35)],
             UpperLeg=[(HIP, KN, 0.5)], LowerLeg=[(KN, AN, 0.42)], Foot=[(AN, (0.88, -0.7, 0.2), 0.32)]),
    only=dict(Eyes=("Head",), Mushrooms=("UpperTorso",), Hide=("LowerTorso",), Rope=("LowerTorso",)), tris=11500, face=-0.95)
