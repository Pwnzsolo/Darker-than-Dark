"""The footman: a cursed servant, stooped and hollow-eyed, still in the house livery and white gloves."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import *

SKIN, SHADE, HAIR, COAT, TROUSER, GOLD, LINEN = "8fa08c", "55655c", "3a3230", "2c3350", "3a3436", "c79a45", "d8d0be"
B = Body(sh=(0.84, -0.06, 4.62), el=(1.06, 0.0, 3.62), wr=(1.13, -0.36, 2.76), neck=(0, -0.22, 5.0))
LO, HI = (-1.9, -1.5, -0.05), (1.9, 1.4, 6.9)
b = Clay(LO, HI, 0.024, SKIN)
b.add(ball((0, 0.03, 3.1), (0.5, 0.36, 0.36)), 0.1)
b.add(ball((0, 0.0, 3.7), (0.48, 0.36, 0.5)), 0.2)
b.add(ball((0, 0.02, 4.35), (0.64, 0.44, 0.58)), 0.25)
b.add(ball((0, 0.18, 4.65), (0.66, 0.36, 0.32)), 0.2)  # stooped back
b.add(limb((0, 0.04, 4.75), (0, -0.3, 5.25), 0.2, 0.17), 0.12)
b.add(limb(B.sh, B.el, 0.2, 0.16), 0.12, None, True)
b.add(limb(B.el, B.wr, 0.16, 0.115), 0.06, None, True)
b.add(limb(B.hip, B.kn, 0.27, 0.19), 0.1, None, True)
b.add(limb(B.kn, B.an, 0.19, 0.13), 0.06, None, True)
B.hand(b)
b.d = np.maximum(b.d, 0.42 - b.pts()[..., 2])  # shoes replace the feet
# ---- head hangs forward: long face, sunken cheeks, slack jaw
H = ((0, 0, 5.6), 1.1, (0, -0.32, -0.08))
b.xf = H
b.add(ball((0, 0.02, 6.0), (0.45, 0.48, 0.46)), 0.08)
b.add(ball((0, -0.16, 5.68), (0.34, 0.31, 0.36)), 0.12)
b.add(ball((0, -0.27, 5.36), (0.21, 0.19, 0.13)), 0.1)
b.add(ball((0.29, -0.26, 5.8), (0.12, 0.12, 0.08), rot(0, -20)), 0.08, None, True)
b.cut(ball((0.35, -0.3, 5.58), (0.12, 0.15, 0.17)), 0.09, SHADE, True)
b.cut(ball((0.185, -0.49, 5.93), (0.15, 0.12, 0.125)), 0.05, "3f3a4a", True)
b.add(limb((0.04, -0.46, 6.09), (0.35, -0.33, 6.07), 0.055, 0.05), 0.06, None, True)
b.add(limb((0, -0.44, 5.98), (0, -0.6, 5.72), 0.05, 0.075), 0.06)
b.add(ball((0.06, -0.53, 5.69), 0.05), 0.04, None, True)
b.cut(ball((0, -0.47, 5.45), (0.15, 0.2, 0.085)), 0.03, "2a1518")
b.add(limb((-0.13, -0.42, 5.55), (0.13, -0.42, 5.55), 0.032, 0.032), 0.03, SHADE)
b.add(limb((-0.11, -0.42, 5.36), (0.11, -0.42, 5.36), 0.036, 0.036), 0.03, SHADE)
b.add(ball((0.47, 0.02, 5.82), (0.055, 0.13, 0.17), rot(0, 0, 25)), 0.04, None, True)
for x in (-0.05, 0.035):
    b.add(box((x, -0.43, 5.5), (0.032, 0.025, 0.04), 0.01), 0.004, "d8cfae")
b.cut(limb((0.3, -0.42, 6.22), (0.2, -0.5, 6.12), 0.02, 0.02), 0.02, "6e2a36")  # old scar
for s_ in (1, -1):  # drooping lids
    b.add(ball((0.185 * s_, -0.35, 6.0), (0.135, 0.115, 0.075), rot(0, 14 * s_)), 0.03, SHADE)
b.xf = None
skin = lambda p, c, n: c * (0.78 + 0.32 * noise(p, 5) + 0.12 * noise(p, 20))[:, None] * np.where(noise(p, 4, 8)[:, None] > 0.72, V(0.92, 0.8, 0.95), V(1, 1, 1))
b.mesh("Skin", skin, 0.65)
h = Clay((-0.9, -1.2, 5.2), (0.9, 0.7, 7.0), 0.018, HAIR)
h.xf = H
h.add(ball((0, 0.1, 6.05), (0.485, 0.48, 0.47)), 0.05)
h.cut(ball((0, -0.42, 5.82), (0.44, 0.46, 0.45)), 0.05)
h.cut(box((0, 0, 5.45), (0.7, 0.7, 0.2), 0.05), 0.05)
rng = np.random.default_rng(5)
for i in range(26):  # lank, thinning strands
    a, t = rng.uniform(-2.4, 2.4), rng.uniform(0.1, 1)
    q = V(math.sin(a) * 0.45 * t, 0.08 - math.cos(a) * 0.4 * t, 6.05 + 0.48 * math.sqrt(1 - (0.9 * t) ** 2))
    e = q + V(math.sin(a) * 0.2, -math.cos(a) * 0.14, -0.22 * t + 0.03)
    h.add(limb(q, e, 0.055, 0.012), 0.03)
h.xf = None
h.mesh("Hair", lambda p, c, n: c * (0.5 + 1.1 * noise(p, (20, 8, 8)))[:, None], 0.6)
eyes("Eyes", (0.185, -0.335, 5.93), 0.105, "f4fbff", "6fb6cc", "d9e6dd", 0.3, xf=H)
# ---- livery: tailcoat, waistcoat, bow tie, trousers, gloves, shoes
P = b.pts()
x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
torn = (noise(P, (6, 6, 1)) - 0.5) * 0.5
s = Clay(LO, HI, 0.024, LINEN)
s.d = np.maximum(b.d - 0.035, np.maximum.reduce([3.0 - z, z - 4.98 - np.clip(-y, 0, 1) * 0.3, x - 0.7]))
s.mesh("Shirt", lambda p, c, n: c * (0.6 + 0.45 * noise(p, 8))[:, None], 0.9)
v = Clay(LO, HI, 0.024, "7a1f2c")
v.d = np.maximum(b.d - 0.07, np.maximum.reduce([3.05 - z, z - 4.75, x - 0.66, np.where(y < 0, (z - 4.05) * 0.42 - x + 0.02, -1), np.where(y > 0.1, 0.3, -1)]))
v.mesh("Vest", lambda p, c, n: c * (0.6 + 0.3 * noise(p, 25) + 0.35 * noise(p, 3))[:, None], 0.8)
c = Clay(LO, HI, 0.024, COAT)
c.d = np.maximum(b.d - 0.11, np.maximum.reduce([3.0 - z, z - 4.95, x - 0.95, np.where(y < 0.1, 0.27 + np.maximum(4.1 - z, 0) * 0.22 + np.maximum(z - 4.4, 0) * 0.3 - x, -1)]))
c.add(limb(V(*B.sh) + V(-0.02, 0, 0.02), B.el, 0.285, 0.23), 0.08, None, True)
c.add(limb(B.el, tuple(V(*B.wr) + V(0, 0.08, 0.2)), 0.225, 0.2), 0.05, None, True)
c.cut(limb(tuple(V(*B.wr) + V(0, 0.05, 0.12)), tuple(V(*B.wr) + V(0.02, -0.15, -0.3)), 0.15, 0.2), 0.02, None, True)
c.cut(ball((-1.12, 0.2, 3.62), (0.16, 0.14, 0.2)), 0.04)  # elbow worn through


def tails(p):  # one short skirt on the hips: long split tails looked like a second pair of legs when it walked
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    t = np.clip((3.4 - z) / 1.9, 0, 1)
    yy = 0.36 + 0.3 * t - 0.5 * (np.abs(x) / 0.7) ** 2 * 0.5 + 0.04 * np.sin(x * 15) * t
    hem = 2.25 + np.abs(x) * 0.35 + (noise(p, (7, 7, 1)) - 0.5) * 0.3
    return np.maximum.reduce([np.abs(y - yy) - 0.05, np.abs(x) - 0.56, z - 3.5, (hem - z) * 0.8])


c.add((tails, V(-0.8, -0.2, 1.2), V(0.8, 0.9, 3.6)), 0.05)
for i in range(8):  # lapels
    t0, t1 = i / 8, (i + 1) / 8
    q = lambda t: b.snap((0.25 + 0.17 * t, -0.5, 4.0 + 0.66 * t))[0] + V(0, -0.1, 0)
    c.add(limb(q(t0), q(t1), 0.075, 0.085), 0.02, "1e2338", True)
c.mesh("Coat", lambda p, c, n: c * (0.6 + 0.35 * noise(p, 26) + 0.4 * noise(p, 2.5))[:, None], 0.85)
t = Clay(LO, HI, 0.024, TROUSER)
t.d = np.maximum(b.d - 0.06, np.maximum.reduce([z - 3.12, 0.55 - z + torn * 0.6, x - 0.82]))
t.mesh("Trousers", lambda p, c, n: c * (0.65 + 0.3 * noise(p, 26) + 0.3 * noise(p, (3, 3, 1)) + 0.25 * (np.abs((p[:, 0] * 7) % 1 - 0.5) < 0.08))[:, None], 0.9)
g = Clay((-1.7, -1.4, 1.8), (1.7, 0.4, 3.2), 0.018, "e8e2d2")
B.hand(g, 0.078, 0.15)
g.add(limb(tuple(V(*B.wr) + V(0, 0.03, 0.08)), B.wr, 0.165, 0.15), 0.03, None, True)
g.mesh("Gloves", lambda p, c, n: c * (0.55 + 0.5 * noise(p, 6))[:, None], 0.85)
m = Clay((-0.9, -1.1, 0.0), (0.9, 0.6, 5.3), 0.018, "1c1719")
m.add(ball((0.47, 0.06, 0.2), (0.19, 0.27, 0.2)), 0.06, None, True)
m.add(ball((0.49, -0.34, 0.15), (0.19, 0.32, 0.14)), 0.08, None, True)
m.add(limb((0.46, 0.09, 0.3), (0.46, 0.1, 0.52), 0.18, 0.17), 0.04, None, True)
m.add(box((0.48, -0.16, 0.04), (0.17, 0.44, 0.04), 0.035), 0.01, "0e0b0c", True)
m.mesh("Shoes", lambda p, c, n: c * (0.6 + 0.7 * noise(p, 7))[:, None], 0.35)
_y = np.linspace(-1.2, 0, 400)
TIE = _y[np.argmax(b.value(np.c_[0 * _y, _y, 0 * _y + 4.93]) < 0)] - 0.03  # against the throat, not in the air before it
k = Clay((-0.5, -1.1, 4.5), (0.5, 0.3, 5.3), 0.012, "14101a")
for s_ in (1, -1):
    k.add(ball((0.13 * s_, TIE, 4.93), (0.14, 0.05, 0.09), rot(0, 12 * s_)), 0.02)
k.add(ball((0, TIE - 0.02, 4.93), 0.05), 0.02)
k.mesh("Tie", None, 0.6)
u = Clay((-0.8, -1.0, 3.0), (0.8, 0.2, 4.6), 0.012, GOLD)
for zz in (3.3, 3.6, 3.9):
    s_, n_ = b.snap((0, -0.8, zz))
    u.add(ball(s_ + n_ * 0.08, 0.042), 0.001)
    s_, n_ = b.snap((0.4, -0.7, zz + 0.1))
    u.add(ball(s_ + n_ * 0.13, 0.05), 0.001, None, True)
u.mesh("Gold", None, 0.35, 1.0)
RIG = B.rig(head=(0, -0.4, 5.75), tris=9500, face=-0.5, only=dict(Hair=("Head",), Eyes=("Head",), Tie=("Head",), Gloves=("Hand",), Shoes=("Foot",), Vest=("UpperTorso", "LowerTorso"), Coat=("UpperTorso", "LowerTorso", "UpperArm", "LowerArm"), Gold=("UpperTorso",)))
