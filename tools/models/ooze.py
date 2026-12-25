"""The ooze cube: a wobbling block of see-through slime with everything it has ever eaten floating inside."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

JELLY, DEEP, BONE = "62d86a", "1f8f5a", "eadfc2"
rng = np.random.default_rng(4)
LO, HI = (-3.0, -3.0, -0.05), (3.0, 3.0, 5.2)
j = Clay(LO, HI, 0.035, JELLY)


def cube(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    sag = 1 + 0.1 * np.clip((2.6 - z) / 2.6, 0, 1) ** 2
    q = np.stack([np.abs(x) / sag, np.abs(y) / sag, np.abs(z - 2.25)], -1) - V(1.55, 1.55, 1.75)
    wob = 0.07 * np.sin(x * 2.3 + z * 1.7) + 0.06 * np.sin(y * 2.7 - z * 2.1 + 1) + 0.05 * np.sin(x * 3.1 + y * 2.2)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - 0.48 + wob


j.add((cube, V(-2.5, -2.5, 0), V(2.5, 2.5, 4.8)), 0.01)
for i in range(17):  # puddled skirt
    a = i * math.tau / 17 + rng.uniform(-0.1, 0.1)
    k_ = 1 / max(abs(math.cos(a)), abs(math.sin(a)))
    r = 2.0 * min(k_, 1.22)
    j.add(ball((math.sin(a) * r, math.cos(a) * r, 0.14), (rng.uniform(0.3, 0.55), rng.uniform(0.3, 0.55), rng.uniform(0.15, 0.24))), 0.22)
for i in range(16):  # drips down the sides
    side, u, z1, L = i % 4, rng.uniform(-1.4, 1.4), rng.uniform(3.4, 4.1), rng.uniform(0.7, 1.8)
    if side == 0 and abs(u) < 1.15:
        continue
    f = [(u, -1, 0), (1, u, 1), (u, 1, 0), (-1, u, 1)][side]
    at = lambda z: j.snap((f[0], f[1] * 2.0, z) if f[2] == 0 else (f[0] * 2.0, f[1], z))[0]
    for t in range(6):
        j.add(limb(at(z1 - L * t / 6), at(z1 - L * (t + 1) / 6), 0.1 + 0.012 * t, 0.112 + 0.012 * t), 0.09)
    j.add(ball(at(z1 - L), (0.2, 0.2, 0.25)), 0.08)
for i in range(6):  # blisters on top
    j.add(ball((rng.uniform(-1.3, 1.3), rng.uniform(-1.2, 1.3), 4.42), (rng.uniform(0.14, 0.34),) * 3), 0.08)
for i in range(8):  # a wide, wobbly mouth
    u0, u1 = -1 + i / 4, -1 + (i + 1) / 4
    q = lambda u: j.snap((u * 0.75, -2.1, 1.95 + 0.22 * u * u + 0.07 * math.sin(u * 5)))[0]
    j.cut(limb(q(u0), q(u1), 0.17, 0.17), 0.08, "0f5a3c")
j.cut(ball((0.8, -1.72, 3.1), 0.42), 0.08)
j.cut(ball((-0.72, -1.72, 2.95), 0.32), 0.08)


def jelly(p, c, n):
    edge = np.clip((p[:, 2] - 0.4) / 4, 0, 1)[:, None]
    base = rgb(DEEP) + (rgb("8af07a") - rgb(DEEP)) * edge ** 0.8
    c = np.where((np.abs(c - rgb(JELLY)).sum(1) < 0.05)[:, None], base, c)
    bub = noise(p, 3.2, 5)
    return c * (0.85 + 0.25 * noise(p, 2))[:, None] + rgb("d8ff9a") * np.clip((bub - 0.72) * 3, 0, 0.4)[:, None]


j.mesh("Jelly", jelly, 0.08)
# ---- its eyes ride on the surface, one bigger than the other
e = Clay((-1.4, -2.7, 2.3), (1.6, -1.0, 3.9), 0.014, "f6f3e4")
EYES = ((V(0.8, -1.78, 3.1), 0.4), (V(-0.72, -1.76, 2.95), 0.29))
for c_, r_ in EYES:
    e.add(ball(c_, r_), 0.001)


def iris(p, c, n):
    for (c_, r_), look in zip(EYES, ((-0.12, -0.05), (0.14, 0.06))):
        near = np.linalg.norm(p - c_, axis=1) < r_ * 1.2
        d = np.hypot(p[:, 0] - c_[0] - look[0] * r_, p[:, 2] - c_[2] - look[1] * r_) / r_
        front = near & (p[:, 1] < c_[1])
        c = np.where((front & (d < 0.58))[:, None], rgb("ffb02e") * (1 - d[:, None] * 0.5), c)
        c = np.where((front & (d > 0.5) & (d < 0.6))[:, None], rgb("7a3a10"), c)
        c = np.where((front & (d < 0.3))[:, None], rgb("0a0506"), c)
        g = np.hypot(p[:, 0] - c_[0] - 0.2 * r_, p[:, 2] - c_[2] - 0.3 * r_) / r_
        c = np.where((front & (g < 0.13))[:, None], V(1, 1, 1), c)
    return c


e.mesh("Eyes", iris, 0.1)
# ---- supper: a skull, bones, a sword, a boot and some coins
s = Clay((-1.7, -1.5, 0.3), (1.7, 1.5, 4.2), 0.02, BONE)
R = rot(-15, 14, 28)
O = V(-0.45, -0.45, 1.45)
at = lambda x, y, z: O + R @ V(x, y, z)
s.add(ball(O, (0.44, 0.5, 0.42), R), 0.04)
s.add(box(at(0, -0.24, -0.36), (0.24, 0.24, 0.2), 0.08, R), 0.08)
for d in (1, -1):
    s.cut(ball(at(0.17 * d, -0.45, -0.03), (0.13, 0.16, 0.13), R), 0.03, "2a2420")
s.cut(ball(at(0, -0.52, -0.2), (0.05, 0.1, 0.07), R), 0.02, "2a2420")
for i in range(5):
    s.cut(limb(at(-0.18 + 0.09 * i, -0.52, -0.44), at(-0.18 + 0.09 * i, -0.52, -0.58), 0.014, 0.014), 0.01, "2a2420")
for a, b_ in (((0.55, 0.5, 3.4), (1.2, -0.2, 3.75)), ((-1.1, 0.4, 2.7), (-0.6, 0.8, 3.5)), ((-0.2, 0.7, 0.75), (0.7, 0.9, 0.95))):
    s.add(limb(a, b_, 0.075, 0.075), 0.02)
    w = V(*b_) - V(*a)
    o = np.cross(w, V(0, 1, 0.3)); o = o / np.linalg.norm(o) * 0.08
    for q in (a, b_):
        s.add(ball(V(*q) + o, 0.1), 0.03), s.add(ball(V(*q) - o, 0.1), 0.03)
s.mesh("Bones", lambda p, c, n: c * (0.7 + 0.4 * noise(p, 9))[:, None], 0.6)
w = Clay((-1.7, -1.5, 0.3), (1.7, 1.5, 4.2), 0.018, "aab4c4")
A, Z = V(1.0, -0.35, 0.8), V(0.15, 0.25, 3.3)
D = (Z - A) / np.linalg.norm(Z - A)
side = np.cross(D, V(0, 1, 0)); side /= np.linalg.norm(side)
for t in np.linspace(-0.09, 0.09, 5):
    w.add(limb(A + D * 0.6 + side * t, Z - D * abs(t) * 2.5 + side * t * 0.4, 0.04, 0.025), 0.03)
w.add(limb(A + D * 0.55 - side * 0.34, A + D * 0.55 + side * 0.34, 0.065, 0.065), 0.02, "c9983a")
w.add(limb(A + D * 0.05, A + D * 0.55, 0.06, 0.06), 0.01, "5a3520")
w.add(ball(A, 0.11), 0.02, "c9983a")
for i in range(9):
    q = V(rng.uniform(-1.3, 1.3), rng.uniform(-1.2, 1.1), rng.uniform(0.6, 3.7))
    T = rot(*rng.uniform(0, 180, 3))
    w.add(ball(q, (0.17, 0.17, 0.045), T), 0.001, "e2b23e")
w.mesh("Metal", None, 0.35, 0.9)
b = Clay((-1.6, -0.6, 2.4), (0.0, 1.0, 4.0), 0.02, "7a4a2c")
T = rot(35, 20, 40)
C = V(-0.75, 0.2, 3.35)
bt = lambda x, y, z: C + T @ V(x, y, z)
b.add(limb(bt(0, 0.1, 0.38), bt(0, 0.1, -0.1), 0.2, 0.17), 0.03)
b.add(limb(bt(0, 0.08, -0.16), bt(0, -0.3, -0.2), 0.17, 0.15), 0.08)
b.cut(limb(bt(0, 0.1, 0.62), bt(0, 0.1, 0.15), 0.17, 0.14), 0.01, "2c1a10")
b.add(box(bt(0, -0.1, -0.33), (0.16, 0.36, 0.04), 0.03, T), 0.01, "2c1a10")
b.mesh("Boot", lambda p, c, n: c * (0.6 + 0.6 * noise(p, 9))[:, None], 0.7)
RIG = dict(
    root=(0, 0, 2.25), joints=dict(Waist=(0, 0, 0.4), Neck=(0, -1.0, 2.6), Shoulder=(1, 0, 3), Elbow=(1, 0, 2), Wrist=(1, 0, 1), Hip=(0.5, 0, 1), Knee=(0.5, 0, 0.6), Ankle=(0.5, 0, 0.3)),
    solo=dict(LowerTorso=("Jelly",), UpperTorso=("Bones", "Metal", "Boot"), Head=("Eyes",)), clear=dict(LowerTorso=0.38), own={}, only={}, tris=9000, face=-1.8)
