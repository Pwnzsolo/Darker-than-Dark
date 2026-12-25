"""The goblin: a small scavenger with enormous ears, a cooking-pot helmet and a patched leather jerkin."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import *

SKIN, SHADE, LEATHER, CLOTH, IRON = "7fa648", "4c6a30", "7a4f2e", "b0683a", "6d727c"
B = Body(sh=(0.6, -0.04, 2.5), el=(0.88, 0.08, 1.9), wr=(1.0, -0.2, 1.32), hip=(0.3, 0.02, 1.35), kn=(0.42, -0.14, 0.82), an=(0.42, 0.06, 0.28), neck=(0, -0.1, 2.78), waist=(0, 0.02, 1.62))
LO, HI = (-2.0, -1.5, -0.05), (2.0, 1.2, 4.9)
b = Clay(LO, HI, 0.02, SKIN)
b.add(ball((0, 0.04, 1.45), (0.42, 0.34, 0.28)), 0.1)
b.add(ball((0, -0.06, 1.75), (0.45, 0.42, 0.36)), 0.15)  # pot belly
b.add(ball((0, 0.02, 2.3), (0.5, 0.36, 0.42)), 0.2)
b.add(limb((0, 0.0, 2.55), (0, -0.14, 2.95), 0.19, 0.17), 0.1)
b.add(limb(B.sh, B.el, 0.155, 0.125), 0.1, None, True)
b.add(limb(B.el, B.wr, 0.14, 0.1), 0.05, None, True)
b.add(limb(B.hip, B.kn, 0.2, 0.14), 0.08, None, True)
b.add(limb(B.kn, B.an, 0.15, 0.1), 0.05, None, True)
B.hand(b, 0.068, 0.13)
b.add(ball((0.43, -0.12, 0.13), (0.17, 0.3, 0.13)), 0.08, None, True)
for x in (0.3, 0.44, 0.57):
    b.add(limb((x, -0.3, 0.12), (x + 0.01, -0.48, 0.09), 0.085, 0.07), 0.03, None, True)
    b.add(limb((x + 0.01, -0.53, 0.11), (x + 0.01, -0.62, 0.07), 0.035, 0.008), 0.01, "3b3222", True)
# ---- head: wide, low, nearly as big as the body
b.add(ball((0, -0.12, 3.42), (0.64, 0.54, 0.5)), 0.08)
b.add(ball((0, -0.3, 3.12), (0.5, 0.4, 0.27)), 0.12)
b.add(ball((0, -0.52, 2.95), (0.2, 0.16, 0.12)), 0.08)  # pointed chin
b.add(ball((0.38, -0.45, 3.26), (0.17, 0.15, 0.13)), 0.08, None, True)
b.cut(ball((0.25, -0.62, 3.47), (0.2, 0.14, 0.17)), 0.05, SHADE, True)
b.add(limb((0.07, -0.68, 3.6), (0.48, -0.47, 3.74), 0.07, 0.06), 0.06, SHADE, True)
b.add(limb((0, -0.6, 3.5), (0, -0.98, 3.24), 0.08, 0.13), 0.06)  # long nose
b.add(ball((0.09, -0.88, 3.22), (0.075, 0.09, 0.06)), 0.04, None, True)
b.add(ball((0.06, -0.9, 3.4), 0.035), 0.02, "a8bd62")  # wart
for i in range(9):  # crooked grin
    u0, u1 = -1 + i * 2 / 9, -1 + (i + 1) * 2 / 9
    q = lambda u: b.snap((u * 0.36, -0.72 + 0.16 * u * u, 3.06 + 0.12 * u * u + 0.04 * u))[0]
    b.cut(limb(q(u0), q(u1), 0.05, 0.05), 0.02, "3a1416")
for u, up, s_ in ((-0.75, 1, 0.8), (-0.4, 0, 1), (-0.1, 1, 0.7), (0.3, 0, 1.25), (0.65, 1, 0.9)):
    q, _ = b.snap((u * 0.36, -0.72 + 0.16 * u * u, 3.06 + 0.12 * u * u + 0.04 * u))
    d = 1 if up else -1
    b.add(limb(q + V(0, 0.02, -0.05 * -d), q + V(0, -0.03, -0.09 * d * s_), 0.036, 0.008), 0.004, "e6dba6")
for s_ in (1, -1):  # ears like sails, one torn
    for i in range(7):
        t = i / 6
        b.add(ball((s_ * (0.6 + 0.95 * t), -0.02 + 0.22 * t, 3.42 + 0.3 * t), (0.13, 0.055, 0.25 * (1 - t) ** 0.7 + 0.035), rot(0, -18 * s_)), 0.07)
    for i in range(5):
        t = i / 5
        b.cut(ball((s_ * (0.72 + 0.72 * t), -0.1 + 0.18 * t, 3.44 + 0.26 * t), (0.12, 0.05, 0.15 * (1 - t) + 0.02), rot(0, -18 * s_)), 0.03, "a8705a")
b.cut(ball((-1.18, 0.1, 3.42), (0.09, 0.2, 0.12)), 0.02)
b.add(ring((1.2, 0.1, 3.42), 0.085, 0.022, rot(90)), 0.004, "d8a33c")


def skin(p, c, n):
    f = noise(p, 5) * 0.35 + noise(p, 16) * 0.12
    blush = np.exp(-((np.abs(p[:, 0]) - 0.4) ** 2 + (p[:, 2] - 3.28) ** 2) / 0.03) * (p[:, 1] < -0.3)
    tip = np.exp(-((p[:, 1] + 1.0) ** 2 + (p[:, 2] - 3.24) ** 2) / 0.02)
    c = c * (0.76 + f)[:, None] * np.where(noise(p, 4, 9)[:, None] > 0.74, V(0.8, 0.9, 0.7), V(1, 1, 1))
    return c + (rgb("b86a4a") - c) * np.clip(0.45 * blush + 0.45 * tip, 0, 0.6)[:, None]


b.mesh("Skin", skin, 0.6)
eyes("Eyes", (0.25, -0.5, 3.47), 0.145, "ffe45a", "e08a1a", "f4ecc8", 0.42)
# ---- jerkin, trousers, belt, wraps
P = b.pts()
x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
rag = (noise(P, (7, 7, 1)) - 0.5) * 0.35
t = Clay(LO, HI, 0.02, "5a4a3c")
t.d = np.maximum(b.d - 0.05, np.maximum.reduce([z - 1.62, 0.72 - z + rag, x - 0.72]))
t.mesh("Trousers", lambda p, c, n: c * (0.6 + 0.35 * noise(p, 24) + 0.4 * noise(p, 3))[:, None], 0.92)
c = Clay(LO, HI, 0.02, LEATHER)
c.d = np.maximum(b.d - 0.085, np.maximum.reduce([1.3 - z + rag * 0.5, z - 2.68, x - 0.72, np.where(y < 0, 0.05 + np.maximum(z - 2.1, 0) * 0.35 - x, -1)]))


def leather(p, c, n):
    f = noise(p, 9) * 0.4 + noise(p, 30) * 0.18
    patch = (p[:, 0] > 0.12) & (p[:, 0] < 0.4) & (p[:, 2] > 1.75) & (p[:, 2] < 2.08) & (p[:, 1] < 0)
    edge = patch & ((np.abs(p[:, 0] - 0.26) > 0.115) | (np.abs(p[:, 2] - 1.915) > 0.14)) & (np.sin((p[:, 0] + p[:, 2]) * 70) > 0)
    c = np.where(patch[:, None], rgb("4f7a78"), c)
    return np.where(edge[:, None], rgb("e4d3a0"), c * (0.6 + f)[:, None])


c.mesh("Jerkin", leather, 0.75)
s = Clay(LO, HI, 0.02, CLOTH)
s.d = np.maximum(b.d - 0.055, np.maximum.reduce([1.5 - z, z - 2.72, x - 0.68]))
s.mesh("Shirt", lambda p, c, n: c * (0.6 + 0.4 * noise(p, 6) + 0.15 * noise(p, 30))[:, None], 0.92)
k = Clay(LO, HI, 0.02, "3e2718")
k.d = np.maximum(b.d - 0.13, np.maximum(np.abs(z - 1.55 + 0.06 * P[..., 0]) - 0.07, x - 0.66))
k.add(box((-0.45, -0.2, 1.36), (0.14, 0.13, 0.17), 0.07), 0.03, "5e3b22")
k.add(box((-0.46, -0.28, 1.44), (0.15, 0.08, 0.07), 0.04), 0.01, "4a2d1a")
k.mesh("Belt", lambda p, c, n: c * (0.7 + 0.6 * noise(p, 14))[:, None], 0.6)
w = Clay(LO, HI, 0.02, "cbb993")
band = lambda v, n_: 0.02 * np.sin(v * n_)
w.d = np.maximum(b.d - 0.035 - band(z + x * 0.4, 60), np.minimum(np.maximum(np.abs(z - 0.45) - 0.2, x - 0.75), np.maximum.reduce([np.abs(z - 1.55 + (x - 0.95) * 0.3) - 0.2, 0.8 - x])))
w.mesh("Wraps", lambda p, c, n: c * (0.55 + 0.5 * noise(p, 10))[:, None], 0.95)
u = Clay((-0.4, -0.9, 1.3), (0.4, 0, 2.2), 0.012, "d8a33c")
q, n_ = b.snap((0, -0.8, 1.55))
u.add(ring(q + n_ * 0.12, 0.09, 0.025, rot(90)), 0.004)
u.mesh("Buckle", None, 0.35, 1.0)
# ---- a cooking pot for a helmet, dented and tilted
h = Clay((-1.0, -1.0, 3.3), (1.0, 0.9, 4.9), 0.018, IRON)
h.xf = ((0, 0, 3.7), 1.0, (0.03, 0, -0.02))
T = rot(6, 7)
h.add(ball((0, 0.0, 3.76), (0.69, 0.64, 0.6), T), 0.02)
h.cut(ball((0, 0.0, 3.72), (0.62, 0.57, 0.53), T), 0.02)
h.cut(box((0, 0, 3.32), (1.2, 1.2, 0.42), 0.02, T), 0.02)
h.add(ring((0, 0.0, 3.76), 0.665, 0.05, T), 0.03)
h.cut(ball((0.42, -0.42, 4.24), (0.2, 0.2, 0.16)), 0.1)
for i in range(8):
    a0, a1 = math.pi * i / 8, math.pi * (i + 1) / 8
    h.add(limb((0.72 + 0.14 * math.sin(a0), 0.13 * math.cos(a0), 3.84), (0.72 + 0.14 * math.sin(a1), 0.13 * math.cos(a1), 3.84), 0.032, 0.032), 0.01)
for i in range(3):
    h.add(ball(V(-0.16 + 0.16 * i, 0, 4.36 - 0.02 * abs(i - 1)), 0.045), 0.01)


def iron(p, c, n):
    f = noise(p, 6)
    c = c * (0.55 + 0.6 * f + 0.15 * noise(p, (3, 3, 40)))[:, None]
    return np.where((noise(p, 5, 5) + 0.25 * noise(p, 25) > 0.78)[:, None], rgb("7a4a2c") * (0.7 + 0.5 * f)[:, None], c)


h.mesh("Pot", iron, 0.45, 0.85)
RIG = B.rig(head=(0, -0.15, 3.4), tris=9000, face=-0.4, only=dict(Eyes=("Head",), Pot=("Head",), Jerkin=("UpperTorso", "LowerTorso"), Shirt=("UpperTorso", "LowerTorso"), Belt=("LowerTorso",), Buckle=("LowerTorso",)))
RIG["root"] = (0, 0.02, 1.95)
RIG["own"].update(LowerTorso=[((-0.12, 0.02, 1.4), (0.12, 0.02, 1.4), 0.32)], UpperTorso=[((0, 0, 1.95), (0, 0, 2.45), 0.46)],
                  Head=[((0, -0.12, 3.15), (0, -0.12, 3.9), 0.6), ((-1.5, 0.1, 3.6), (1.5, 0.1, 3.6), 0.2)])
