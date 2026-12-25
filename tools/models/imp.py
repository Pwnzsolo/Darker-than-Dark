"""The imp: a round-bellied little fire thrower with bat wings, stubby horns and a grin too big for its face."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import *

SKIN, DARK, BELLY, WING, HORN = "c8402f", "5e1a22", "f0a259", "4a1c34", "4a3a3c"
B = Body(sh=(0.5, 0.0, 2.35), el=(0.8, 0.1, 1.85), wr=(0.98, -0.2, 1.4), hip=(0.3, 0.02, 1.25), kn=(0.42, -0.16, 0.8), an=(0.42, 0.08, 0.3), neck=(0, -0.06, 2.6), waist=(0, 0.02, 1.6))
b = Clay((-1.7, -1.4, -0.05), (1.7, 1.3, 5.0), 0.02, SKIN)
b.add(ball((0, 0.04, 1.38), (0.42, 0.36, 0.3)), 0.1)
b.add(ball((0, -0.12, 1.7), (0.5, 0.48, 0.42)), 0.15)
b.add(ball((0, 0.02, 2.2), (0.44, 0.34, 0.38)), 0.2)
b.add(limb((0, 0.0, 2.45), (0, -0.06, 2.8), 0.18, 0.18), 0.1)
b.add(limb(B.sh, B.el, 0.15, 0.115), 0.1, None, True)
b.add(limb(B.el, B.wr, 0.13, 0.1), 0.05, None, True)
b.add(limb(B.hip, B.kn, 0.21, 0.13), 0.08, None, True)
b.add(limb(B.kn, B.an, 0.14, 0.1), 0.05, None, True)
B.hand(b, 0.07, 0.13)
for f in B.fingers:
    d = V(*f[2]) - V(*f[1])
    b.add(limb(f[2], V(*f[2]) + d * 0.55, 0.05, 0.008), 0.01, HORN, True)
b.add(ball((0.43, -0.1, 0.13), (0.17, 0.28, 0.13)), 0.08, None, True)
for x in (0.32, 0.44, 0.56):
    b.add(limb((x, -0.28, 0.12), (x, -0.45, 0.1), 0.085, 0.07), 0.03, None, True)
    b.add(limb((x, -0.48, 0.13), (x, -0.64, 0.05), 0.05, 0.008), 0.01, HORN, True)
# ---- head
b.add(ball((0, -0.1, 3.3), (0.68, 0.58, 0.56)), 0.06)
b.add(ball((0, -0.28, 3.0), (0.52, 0.42, 0.28)), 0.12)
b.add(ball((0.42, -0.4, 3.14), (0.17, 0.15, 0.14)), 0.1, None, True)
b.cut(ball((0.26, -0.62, 3.4), (0.21, 0.14, 0.2)), 0.05, DARK, True)
b.add(limb((0.11, -0.66, 3.57), (0.46, -0.5, 3.7), 0.065, 0.05), 0.06, DARK, True)
b.add(ball((0, -0.72, 3.18), (0.1, 0.09, 0.07)), 0.05)
b.cut(ball((0.045, -0.81, 3.17), 0.025), 0.01, DARK, True)
q = lambda u, dz=0: b.snap((u * 0.44, -0.72 + 0.2 * u * u, 2.94 + 0.2 * u * u + dz))[0]
for i in range(12):
    b.cut(limb(q(-1 + i / 6), q(-1 + (i + 1) / 6), 0.075 - 0.02 * abs(i - 5.5) / 5.5, 0.07 - 0.02 * abs(i - 5.5) / 5.5), 0.02, "2e0c12")
for i in range(7):
    u = -0.63 + i * 0.21
    p = q(u)
    big = 1.5 if i in (1, 5) else 1.0
    b.add(limb(p + V(0, 0.02, 0.07), p + V(0, -0.03, 0.07 - 0.1 * big), 0.036, 0.008), 0.004, "f6ead0")
    if i % 2:
        b.add(limb(p + V(0.06, 0.02, -0.07), p + V(0.06, -0.03, 0.01), 0.032, 0.008), 0.004, "f6ead0")
for s in (1, -1):  # ears
    for i in range(6):
        t = i / 5
        b.add(ball((s * (0.62 + 0.55 * t), 0.0 + 0.16 * t, 3.3 + 0.18 * t), (0.11, 0.05, 0.19 * (1 - t) ** 0.7 + 0.03), rot(0, -16 * s)), 0.06)
    for i in range(4):
        t = i / 4
        b.cut(ball((s * (0.7 + 0.4 * t), -0.07 + 0.13 * t, 3.32 + 0.15 * t), (0.1, 0.045, 0.1 * (1 - t) + 0.02), rot(0, -16 * s)), 0.03, "e88a5c")
for i in range(8):  # spine frill
    t = i / 7
    b.add(limb((0, 0.38 - 0.05 * t, 1.5 + 1.1 * t), (0, 0.62 - 0.1 * t, 1.62 + 1.15 * t), 0.07, 0.01), 0.03, DARK)
T = [(0, 0.3, 1.35), (0.08, 0.72, 1.1), (0.42, 1.0, 0.98), (0.82, 1.08, 1.15), (1.1, 1.0, 1.5), (1.12, 0.95, 1.9)]
for i in range(5):
    b.add(limb(T[i], T[i + 1], 0.13 - 0.018 * i, 0.112 - 0.018 * i), 0.04)


def skin(p, c, n):
    f = noise(p, 5) * 0.35 + noise(p, 16) * 0.12
    front = np.clip((-n[:, 1] - 0.3) * 2, 0, 1) * (np.abs(p[:, 0]) < 0.42 - 0.12 * np.abs(p[:, 2] - 1.8)) * (p[:, 2] > 1.25) * (p[:, 2] < 2.5)
    c = c * (0.78 + f)[:, None]
    ribs = 0.86 + 0.14 * np.clip(np.sin(p[:, 2] * 34) * 3, -1, 1)
    c = c + (rgb(BELLY) * (ribs * (0.8 + f))[:, None] - c) * front[:, None]
    ends = np.clip((1.75 - p[:, 2]) * 2.2, 0, 1) * (np.abs(p[:, 0]) > 0.75) + np.clip((0.6 - p[:, 2]) * 2.2, 0, 1)
    return c + (rgb(DARK) - c) * np.clip(ends, 0, 0.75)[:, None]


b.mesh("Skin", skin, 0.55)
eyes("Eyes", (0.26, -0.48, 3.4), 0.165, "fff27a", "f08a1a", "fbe9b0", 0.4)
h = Clay((-1.1, -1.0, 3.5), (1.1, 0.6, 4.9), 0.016, HORN)
for s in (1, -1):
    H = [(0.3, -0.12, 3.72), (0.5, -0.14, 4.02), (0.6, -0.26, 4.32), (0.52, -0.42, 4.55)]
    H = [(s * x, y, z) for x, y, z in H]
    for i in range(3):
        h.add(limb(H[i], H[i + 1], 0.145 - 0.043 * i, 0.105 - 0.045 * i), 0.03)
    for i in range(5):
        t = i / 5
        c_ = V(*H[0]) + (V(*H[1]) - V(*H[0])) * t * 1.6
        h.add(ring(c_, 0.13 - 0.02 * i * 0.6, 0.022, rot(0, 28 * s)), 0.03)
h.mesh("Horns", lambda p, c, n: (c * (0.7 + 0.5 * noise(p, 12))[:, None]) + (rgb("f2a04a") - c) * np.clip((p[:, 2:3] - 4.2) * 2.2, 0, 0.8), 0.4)
k = Clay((0.6, 0.5, 1.6), (1.6, 1.4, 2.9), 0.016, "ff9a2e")  # flame at the tail's tip
for x, z, r in ((1.12, 2.08, 0.21), (1.02, 2.26, 0.13), (1.23, 2.24, 0.12)):
    k.add(ball((x, 0.95, z), (r, r, r * 1.3)), 0.07)
for x0, x1, z0, z1, w in ((1.12, 1.16, 2.2, 2.75, 0.14), (1.02, 0.93, 2.3, 2.56, 0.08), (1.23, 1.33, 2.28, 2.5, 0.08)):
    k.add(limb((x0, 0.95, z0), (x1, 0.93, z1), w, 0.01), 0.05)
k.mesh("Flame", lambda p, c, n: rgb("fff08a") * np.clip(1 - (p[:, 2:3] - 1.95) * 1.7, 0, 1) + rgb("ff5a14") * np.clip((p[:, 2:3] - 1.95) * 1.7, 0, 1), 0.7)


def wing(p):  # a scalloped sheet between long finger bones, swept back
    X, Y, Z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    sheet = np.abs(Y - 0.3 - 0.34 * (X - 0.15) + 0.06 * np.sin(X * 9)) * 0.94 - 0.022
    top = 2.35 + 1.25 * np.sin(np.clip((X - 0.1) / 1.45, 0, 1) * 1.9)
    bot = 1.95 + 0.55 * np.clip((X - 0.1) / 1.45, 0, 1) + 0.28 * np.abs(np.sin((X - 0.1) * 6.2)) + 0.75 * np.clip((X - 0.1) / 1.48, 0, 1) ** 6
    return np.maximum.reduce([sheet, (Z - top) * 0.6, (bot - Z) * 0.6, X - 1.58, 0.12 - X])


w = Clay((-1.75, 0.1, 1.7), (1.75, 1.2, 4.0), 0.018, WING)
w.add((wing, V(-1.6, 0.15, 1.8), V(1.6, 1.1, 3.8)), 0.01)
Y = lambda x: 0.3 + 0.34 * (x - 0.15) - 0.06 * math.sin(x * 9)
tp = lambda x: 2.35 + 1.25 * math.sin(min(max((x - 0.1) / 1.45, 0), 1) * 1.9)
for i in range(7):
    x0, x1 = 0.14 + i * 0.2, 0.14 + (i + 1) * 0.2
    w.add(limb((x0, Y(x0), tp(x0)), (x1, Y(x1), tp(x1)), 0.075 - 0.006 * i, 0.07 - 0.006 * i), 0.03, "a83234", True)
for x0, x1, z1 in ((0.95, 0.62, 2.25), (1.2, 1.12, 2.45), (1.4, 1.52, 2.62)):
    w.add(limb((x0, Y(x0), tp(x0)), (x1, Y(x1), z1), 0.045, 0.02), 0.03, "a83234", True)
w.add(limb((1.15, Y(1.15), tp(1.15)), (1.2, Y(1.2) - 0.05, tp(1.15) + 0.26), 0.05, 0.008), 0.02, "e8d8b8", True)
w.mesh("Wings", lambda p, c, n: c * (0.7 + 0.5 * noise(p, 5) + 0.25 * noise(p, 20))[:, None], 0.6)
RIG = B.rig(head=(0, -0.12, 3.3), tris=10000, face=-0.4, only=dict(Eyes=("Head",), Horns=("Head",), Wings=("UpperTorso",), Flame=("LowerTorso",)))
RIG["root"] = (0, 0.02, 1.9)
RIG["own"].update(LowerTorso=[((-0.12, 0.02, 1.35), (0.12, 0.02, 1.35), 0.34), ((0.05, 0.6, 1.2), (0.5, 1.0, 1.0), 0.35), ((0.5, 1.0, 1.0), (1.12, 0.98, 1.7), 0.35), ((1.12, 0.98, 1.7), (1.12, 0.95, 2.6), 0.35)], UpperTorso=[((0, 0, 1.85), (0, 0, 2.35), 0.46)],
                  Head=[((0, -0.12, 3.0), (0, -0.12, 3.9), 0.6), ((-1.2, 0.1, 3.4), (1.2, 0.1, 3.4), 0.2)])
