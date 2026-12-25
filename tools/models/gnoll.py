"""The gnoll: a lanky hyena raider with a bristling mane, spotted hide and stolen bits of armour."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import eyes

FUR, DARK, PALE, SPOT = "b98f58", "3d2c24", "e2cb9c", "5e4028"
rng = np.random.default_rng(8)
b = Clay((-2.2, -2.4, -0.05), (2.2, 1.6, 7.2), 0.028, FUR)
b.add(ball((0, 0.08, 2.75), (0.5, 0.42, 0.42)), 0.1)
b.add(ball((0, 0.05, 3.3), (0.46, 0.38, 0.55)), 0.25)
b.add(ball((0, 0.0, 4.15), (0.74, 0.62, 0.78)), 0.3)
b.add(ball((0, 0.32, 4.65), (0.72, 0.46, 0.5)), 0.3)  # humped shoulders
b.add(ball((0.8, 0.06, 4.55), (0.36, 0.36, 0.38)), 0.18, sym=True)
b.add(limb((0, 0.1, 4.8), (0, -0.62, 5.4), 0.44, 0.34), 0.22)
SH, EL, WR = (0.92, 0.05, 4.5), (1.24, 0.2, 3.35), (1.3, -0.28, 2.35)
b.add(limb(SH, EL, 0.3, 0.2), 0.12, sym=True)
b.add(limb(EL, WR, 0.23, 0.16), 0.08, sym=True)
b.add(ball((1.3, -0.38, 2.1), (0.16, 0.23, 0.25)), 0.1, DARK, True)
for p, q, r in (((1.23, -0.55, 2.02), (1.18, -0.7, 1.74), (1.18, -0.64, 1.5)), ((1.33, -0.48, 1.94), (1.35, -0.58, 1.6), (1.34, -0.52, 1.36)), ((1.41, -0.3, 1.95), (1.47, -0.34, 1.62), (1.46, -0.3, 1.4)), ((1.14, -0.34, 2.08), (0.96, -0.48, 1.88), (0.92, -0.54, 1.68))):
    b.add(limb(p, q, 0.09, 0.08), 0.04, DARK, True)
    b.add(limb(q, r, 0.082, 0.062), 0.02, DARK, True)
    b.add(limb(r, tuple(V(*r) + (V(*r) - V(*q)) * 0.5 + V(0, 0.03, 0)), 0.05, 0.008), 0.01, "1d1614", True)
HIP, KN, HK = (0.34, 0.04, 2.68), (0.54, -0.36, 1.72), (0.56, 0.36, 0.84)
b.add(limb(HIP, KN, 0.36, 0.23), 0.12, sym=True)
b.add(limb(KN, HK, 0.22, 0.12), 0.08, sym=True)
b.add(limb(HK, (0.58, -0.12, 0.18), 0.12, 0.15), 0.06, DARK, True)
b.add(ball((0.58, -0.28, 0.15), (0.25, 0.3, 0.15)), 0.08, DARK, True)
for x, y in ((0.42, -0.52), (0.58, -0.6), (0.75, -0.52)):
    b.add(limb((x, y + 0.16, 0.13), (x, y, 0.11), 0.11, 0.1), 0.03, DARK, True)
    b.add(limb((x, y - 0.08, 0.13), (x, y - 0.2, 0.05), 0.045, 0.008), 0.01, "1d1614", True)
b.add(limb((0, 0.42, 2.85), (0, 0.95, 2.35), 0.13, 0.12), 0.1)  # tail
for i in range(12):
    a = i * 2.4
    b.tuft((0.05 * math.cos(a), 0.85 + 0.02 * i, 2.45 - 0.03 * i), (0.3 * math.cos(a), 0.5, -0.7 + 0.2 * math.sin(a)), 0.55, 0.09, DARK)
# ---- hyena head: broad skull, blunt dark muzzle, huge round ears, a laugh full of teeth
H = ((0, -0.62, 5.45), 1.2, (0, 0.02, -0.08))
b.xf = H
b.add(ball((0, -0.82, 5.72), (0.5, 0.5, 0.45)), 0.12)
b.add(ball((0.3, -0.98, 5.5), (0.22, 0.26, 0.24)), 0.1, None, True)  # jaw muscle
b.add(limb((0, -1.1, 5.62), (0, -1.6, 5.52), 0.29, 0.22), 0.1, DARK)
b.add(limb((0, -0.95, 5.3), (0, -1.46, 5.1), 0.26, 0.17), 0.08, DARK)
b.cut(ball((0, -1.42, 5.31), (0.42, 0.58, 0.075), rot(-12)), 0.03, "4a1518")
b.add(ball((0, -1.25, 5.24), (0.13, 0.36, 0.045), rot(-12)), 0.03, "c25560")
b.add(limb((0.08, -1.24, 5.9), (0.42, -0.98, 6.06), 0.07, 0.08), 0.1, DARK, True)
b.cut(ball((0.23, -1.23, 5.8), (0.12, 0.11, 0.09)), 0.05, DARK, True)
b.add(ball((0.46, -0.6, 6.12), (0.27, 0.12, 0.33), rot(0, 28)), 0.08, None, True)
b.cut(ball((0.48, -0.75, 6.14), (0.18, 0.11, 0.24), rot(0, 28)), 0.04, "8a5548", True)
b.cut(ball((0.74, -0.62, 6.3), (0.09, 0.2, 0.09)), 0.02)
for i in range(6):
    t = i / 5
    for s_ in (1, -1):
        X, Y = s_ * (0.21 - 0.11 * t), -1.12 - 0.5 * t
        big = 1.7 if i == 4 else 1
        b.add(limb((X, Y, 5.42 - 0.02 * t), (X, Y - 0.01, 5.42 - 0.1 * big), 0.036, 0.008), 0.006, "efe4c4")
        b.add(limb((X * 0.9, Y + 0.08, 5.2 - 0.09 * t), (X * 0.9, Y + 0.07, 5.28 + 0.03 * big - 0.09 * t), 0.034, 0.008), 0.006, "efe4c4")
b.add(ball((0, -1.8, 5.62), (0.14, 0.09, 0.1)), 0.02, "15100f")
b.xf = None
for i in range(17):  # mane from brow to tail
    t = i / 16
    y0, z0 = (-0.75 + 0.95 * t / 0.5, 6.15 - 1.2 * (t / 0.5) ** 1.6) if t < 0.5 else (0.2 + 0.52 * math.sin((t - 0.5) * 3), 4.95 - 1.7 * (t - 0.5) / 0.5)
    for dx in (-0.12, 0.0, 0.12):
        b.tuft((dx, y0, z0), (dx * 2 + rng.uniform(-0.2, 0.2), 0.75, 0.8 - 0.9 * t), 0.62 - 0.18 * t, 0.1, DARK if (i + int(dx * 10)) % 3 else "7a4a2a", bend=(0, 0.3, -0.35))
for s_ in (1, -1):  # cheek ruff and forearm feathers
    for i in range(6):
        b.tuft((s_ * 0.44, -0.62 + 0.05 * i, 5.75 - 0.11 * i), (s_ * 0.55, 0.75, -0.35 - 0.08 * i), 0.5, 0.085, PALE)
    for i in range(6):
        t = i / 6
        b.tuft(tuple(V(*EL) * V(s_, 1, 1) * (1 - t) + V(*WR) * V(s_, 1, 1) * t + V(0, 0.12, 0)), (s_ * 0.2, 0.6, -0.7), 0.34, 0.08, FUR)


def fur(p, c, n):
    streak = noise(p, (14, 14, 4)) * 0.4 + noise(p, 32) * 0.15
    sp = noise(p, (4.2, 4.2, 3.6), 3)
    body = (p[:, 2] < 5.2) & (np.abs(c - rgb(FUR)).sum(1) < 0.1)
    belly = np.clip((-n[:, 1] - 0.55) * 3, 0, 1) * (np.abs(p[:, 0]) < 0.45) * (p[:, 2] > 2.4) * (p[:, 2] < 5.0)
    c = np.where((body & (sp > 0.66) & (belly < 0.2))[:, None], rgb(SPOT), c)
    c = c + (rgb(PALE) - c) * (belly * 0.75)[:, None]
    return c * (0.66 + streak)[:, None]


b.mesh("Fur", fur, 0.88)
eyes("Eyes", (0.23, -1.17, 5.79), 0.1, "ffd23c", "b8480f", "2a1a12", 0.32, xf=H)
# ---- harness, kilt, one iron shoulder, bone necklace
P = b.pts()
x, y, z = P[..., 0], P[..., 1], P[..., 2]
s = Clay((-2.2, -2.4, -0.05), (2.2, 1.6, 7.2), 0.028, "5a2f22")
s.d = np.maximum(b.d - 0.06, np.maximum.reduce([np.minimum(np.abs(z - 4.1 - x * 0.9), np.abs(z - 3.2)) - 0.12, np.abs(x) - 0.82, z - 4.95, 2.9 - z]))
s.mesh("Harness", lambda p, c, n: c * (0.7 + 0.6 * noise(p, 12))[:, None], 0.6)


def kilt(p):
    X, Y, Z = p[..., 0], p[..., 1], p[..., 2]
    t = np.clip((3.0 - Z) / 1.3, 0, 1)
    a = np.arctan2(X, -Y)
    r = np.hypot(X / 1.12, Y - 0.06) - (0.5 + 0.28 * t + 0.03 * np.sin(a * 14) * t)
    hem = 1.75 + 0.16 * np.sin(a * 7) + (noise(p, (6, 6, 1)) - 0.5) * 0.4
    return np.maximum.reduce([np.abs(r) - 0.04, Z - 3.05, (hem - Z) * 0.8])


k = Clay((-1.3, -1.3, 1.3), (1.3, 1.4, 3.3), 0.024, "8a3a2c")
k.add((kilt, V(-1.2, -1.2, 1.4), V(1.2, 1.3, 3.1)), 0.01)
k.mesh("Kilt", lambda p, c, n: np.where(((np.abs((p[:, 2] * 3.2) % 1 - 0.5) < 0.1) | (np.abs((np.arctan2(p[:, 0], -p[:, 1]) * 3) % 1 - 0.5) < 0.09))[:, None], rgb("d8a75a"), c) * (0.55 + 0.45 * noise(p, 22) + 0.3 * noise(p, 3))[:, None], 0.92)
a_ = Clay((-1.9, -0.8, 3.7), (-0.3, 0.9, 5.4), 0.02, "777c86")
for i in range(3):
    a_.add(ball((-1.04 - 0.1 * i, 0.05, 4.78 - 0.2 * i), (0.46 - 0.02 * i, 0.5, 0.3)), 0.01)
a_.d = np.maximum(a_.d, -(b.value(a_.pts()) - 0.03))
for i in range(3):
    a_.add(limb((-1.0 - 0.2 * i, 0.05, 5.0 - 0.1 * i), (-1.08 - 0.26 * i, 0.05, 5.3 - 0.14 * i), 0.07, 0.01), 0.02)
a_.mesh("Spaulder", lambda p, c, n: np.where((noise(p, 5, 2) > 0.68)[:, None], rgb("7a4a2c"), c) * (0.55 + 0.7 * noise(p, 7))[:, None], 0.42, 0.85)
u = Clay((-1.0, -1.4, 3.8), (1.0, 0.4, 5.4), 0.015, "e8dcc0")
for i in range(9):
    f = (i - 4) / 4
    q, n_ = b.snap((0.62 * f, -0.95 + 0.35 * f * f, 4.42 + 0.42 * f * f))
    u.add(limb(q + n_ * 0.06 + V(0, 0, 0.05), q + n_ * 0.08 + V(0, 0, -0.17 - 0.06 * (i % 2)), 0.05, 0.015), 0.004)
u.mesh("Bones", lambda p, c, n: c * (0.65 + 0.4 * noise(p, 12))[:, None], 0.6)
RIG = dict(
    root=(0, 0.02, 2.95),
    joints=dict(Waist=(0, 0.05, 3.15), Neck=(0, -0.2, 5.0), Shoulder=(0.88, 0.05, 4.55), Elbow=EL, Wrist=WR, Hip=HIP, Knee=KN, Ankle=HK),
    own=dict(LowerTorso=[((-0.2, 0.05, 2.75), (0.2, 0.05, 2.75), 0.42), ((0, 0.5, 2.8), (0, 1.3, 1.9), 0.25)], UpperTorso=[((0, 0, 3.7), (0, 0.1, 4.7), 0.68)],
             Head=[((0, -0.6, 5.5), (0, -1.7, 5.4), 0.5), ((0, -0.4, 5.9), (0, -0.2, 6.3), 0.45)], UpperArm=[(SH, EL, 0.3)], LowerArm=[(EL, WR, 0.22)], Hand=[(WR, (1.3, -0.55, 1.5), 0.18)],
             UpperLeg=[(HIP, KN, 0.36)], LowerLeg=[(KN, HK, 0.22)], Foot=[(HK, (0.58, -0.4, 0.12), 0.16)]),
    only=dict(Eyes=("Head",), Kilt=("LowerTorso",), Harness=("UpperTorso",), Bones=("UpperTorso",), Spaulder=("UpperTorso",)), tris=11000, face=-0.7)
