"""Mossback, the Troll King: so old that a hill grows on his back, with a crown of stolen swords and a tree for a club."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import eyes

SKIN, DARK, PALE, MOSS, STONE = "5f8a7c", "35564f", "b3c4a2", "6f9a2f", "8a8a84"
rng = np.random.default_rng(21)
LO, HI = (-3.9, -2.9, -0.05), (3.9, 3.1, 8.4)
b = Clay(LO, HI, 0.038, SKIN)
b.add(ball((0, 0.15, 2.5), (1.2, 0.95, 0.65)), 0.1)
b.add(ball((0, -0.4, 3.35), (1.5, 1.35, 1.1)), 0.35)  # a king's gut
b.add(ball((0, 0.1, 4.9), (1.75, 1.15, 1.2)), 0.45)
b.add(ball((0, 0.75, 5.5), (1.75, 1.05, 1.0)), 0.4)
b.add(ball((0.72, -0.62, 4.95), (0.85, 0.42, 0.45)), 0.3, sym=True)
b.add(ball((1.95, 0.1, 5.45), (0.9, 0.85, 0.85)), 0.25, sym=True)
SH, EL, WR = (2.1, 0.08, 5.25), (2.75, 0.15, 3.75), (2.85, -0.5, 2.4)
b.add(limb(SH, EL, 0.7, 0.5), 0.15, sym=True)
b.add(limb(EL, WR, 0.56, 0.5), 0.12, sym=True)
b.add(ball((2.85, -0.12, 3.1), (0.68, 0.68, 0.78)), 0.15, sym=True)
b.add(ball((2.85, -0.6, 2.02), (0.44, 0.52, 0.48)), 0.12, sym=True)
for p, q, r in (((2.62, -0.98, 1.9), (2.52, -1.24, 1.6), (2.62, -1.02, 1.3)), ((2.88, -1.0, 1.82), (2.88, -1.28, 1.48), (2.9, -1.02, 1.2)), ((3.14, -0.82, 1.86), (3.22, -1.04, 1.54), (3.14, -0.84, 1.28)), ((2.5, -0.62, 2.08), (2.22, -0.92, 1.92), (2.24, -1.12, 1.66))):
    b.add(limb(p, q, 0.23, 0.215), 0.06, None, True)
    b.add(limb(q, r, 0.22, 0.18), 0.03, None, True)
    b.add(ball(tuple(V(*r) + V(0, -0.14, -0.04)), (0.12, 0.08, 0.13)), 0.01, "33332c", True)
HIP, KN, AN = (0.8, 0.1, 2.45), (1.1, -0.2, 1.5), (1.1, 0.08, 0.6)
b.add(limb(HIP, KN, 0.68, 0.54), 0.15, sym=True)
b.add(limb(KN, AN, 0.55, 0.46), 0.1, sym=True)
b.add(ball((1.12, -0.25, 0.32), (0.56, 0.76, 0.34)), 0.12, sym=True)
for x in (0.76, 1.12, 1.48):
    b.add(ball((x, -0.95 + abs(x - 1.12) * 0.3, 0.24), (0.21, 0.25, 0.22)), 0.04, None, True)
    b.add(ball((x, -1.16 + abs(x - 1.12) * 0.3, 0.3), (0.14, 0.07, 0.12)), 0.01, "33332c", True)
# ---- head: low, long-jawed, with a drooping nose and a cross little frown
b.add(limb((0, -0.1, 5.7), (0, -1.0, 5.95), 0.75, 0.62), 0.2)
b.add(ball((0, -1.25, 6.28), (0.76, 0.72, 0.64)), 0.12)
b.add(ball((0, -1.6, 5.74), (0.78, 0.6, 0.45)), 0.14)
b.add(limb((0.02, -2.02, 6.4), (0.7, -1.62, 6.68), 0.19, 0.15), 0.07, "557a5e", True)  # brows
b.cut(ball((0.33, -1.93, 6.27), (0.2, 0.15, 0.13)), 0.05, DARK, True)
b.add(limb((0, -1.8, 6.34), (0, -2.42, 5.92), 0.17, 0.31), 0.08, "86a48a")
b.add(ball((0.22, -2.28, 5.88), (0.17, 0.2, 0.15)), 0.05, "86a48a", True)
b.cut(ball((0.13, -2.52, 5.78), (0.07, 0.08, 0.06)), 0.02, DARK, True)
for i in range(8):
    u0, u1 = -1 + i / 4, -1 + (i + 1) / 4
    q = lambda u: b.snap((u * 0.6, -2.3 + 0.35 * u * u, 5.6 - 0.1 * u * u))[0]
    b.cut(limb(q(u0), q(u1), 0.075, 0.075), 0.03, "33191c")
b.add(limb((0.46, -2.02, 5.5), (0.62, -2.26, 6.12), 0.14, 0.02), 0.02, "ecdfba", True)
b.add(limb((0.2, -2.2, 5.52), (0.22, -2.3, 5.8), 0.08, 0.02), 0.02, "ecdfba", True)
b.add(limb((0.72, -1.05, 6.28), (1.5, -0.8, 6.42), 0.2, 0.05), 0.1, None, True)  # long torn ears
b.cut(limb((0.88, -1.17, 6.32), (1.32, -0.98, 6.42), 0.1, 0.03), 0.03, "9a7a72", True)
b.cut(ball((1.2, -0.9, 6.27), (0.09, 0.3, 0.09)), 0.02)


def skin(p, c, n):
    f = noise(p, 3) * 0.35 + noise(p, 11) * 0.2
    base = np.linalg.norm(c - rgb(SKIN), axis=1) < 0.02
    c = c * (0.68 + f)[:, None]
    belly = np.clip((-n[:, 1] - 0.3) * 2, 0, 1) * np.clip((1.75 - np.abs(p[:, 0]) + 0.5 * noise(p, 3)) * 1.6, 0, 1) * np.clip((5.3 - p[:, 2]) * 1.4, 0, 1) * (p[:, 2] > 2.3)
    c = c + (rgb(PALE) * (0.7 + f)[:, None] - c) * (belly * 0.6)[:, None]
    c = np.where((noise(p, 5, 4) > 0.8)[:, None], c * V(0.72, 0.8, 0.72), c)
    scar = (np.abs(np.abs(p[:, 0] * 0.8 + p[:, 2] - 4.2) % 0.4 - 0.2) < 0.035) & (np.abs(p[:, 0] - 0.75) < 0.55) & (np.abs(p[:, 2] - 3.6) < 0.5) & (n[:, 1] < 0)
    c = np.where(scar[:, None], rgb("c58d7c"), c)
    paint = base & (np.abs(p[:, 0]) > 2.3) & (np.abs((p[:, 2] - 4.5) % 0.42 - 0.2) < 0.075) & (p[:, 2] > 4.0) & (p[:, 2] < 5.0)
    c = np.where((paint & (noise(p, 9) > 0.32))[:, None], rgb("d9b54a") * (0.6 + f)[:, None], c)  # war paint
    top = np.clip(n[:, 2] * 1.6 + (n[:, 1] > 0) * 0.6 - 0.7 + (noise(p, 4, 7) - 0.5) * 1.6, 0, 1) * (p[:, 2] > 4.2) * (p[:, 1] > -0.7)
    return c + (rgb(MOSS) * (0.5 + 0.8 * noise(p, 18))[:, None] - c) * (top * 0.9)[:, None]


b.mesh("Skin", skin, 0.75)
eyes("Eyes", (0.33, -1.83, 6.27), 0.125, "ffe96a", "d8701a", "f4ecc8", 0.26)

# ---- moss beard and mane
f = Clay((-1.9, -2.9, 3.4), (1.9, 0.6, 7.2), 0.03, "55762a")
for i in range(44):
    a = -1.35 + 2.7 * (i * 0.618 % 1)
    q = b.snap((math.sin(a) * 0.85, -1.55 - math.cos(a) * 0.62, 5.42 - 0.3 * (i % 3) / 2))[0]
    f.tuft(q, (math.sin(a) * 0.45 + rng.uniform(-0.2, 0.2), -0.3 + 0.12 * (i % 3), -1), 0.6 + 0.8 * math.cos(a) ** 2 + rng.uniform(-0.2, 0.25), 0.11, ("86ab3e", "4c6b24", "6a8f30")[i % 3], bend=(0, 0.25, -0.4), k=0.05)
f.mesh("Beard", lambda p, c, n: c * (0.5 + 0.8 * noise(p, (14, 14, 4)))[:, None], 0.95)

# ---- the hill on his back: boulders, turf, a crooked tree, toadstools and a looted banner
hill = Clay((-2.9, -0.2, 4.0), (2.9, 3.05, 8.4), 0.034, STONE)
for cx, cy, cz, sx, sy, sz, rx, ry, rz in ((0.0, 1.5, 5.9, 1.0, 0.7, 0.75, 20, 8, 10), (-1.25, 1.2, 5.75, 0.75, 0.62, 0.6, 10, -18, 30), (1.25, 1.25, 5.7, 0.72, 0.6, 0.62, 14, 20, -25), (0.5, 1.75, 5.0, 0.75, 0.5, 0.6, 30, 5, 15), (-0.65, 1.75, 5.05, 0.7, 0.5, 0.55, 25, -8, -20), (-0.35, 1.2, 6.65, 0.6, 0.55, 0.42, 5, 12, 40), (2.0, 0.6, 6.05, 0.5, 0.5, 0.32, 0, 28, 15), (-2.0, 0.6, 6.05, 0.5, 0.5, 0.32, 0, -28, -15)):
    hill.add(box((cx, cy, cz), (sx, sy, sz), 0.16, rot(rx, ry, rz)), 0.05)
hill.d += (noise(hill.pts(), 3.2) - 0.5) * 0.13


def rock(p, c, n):
    k = c * (0.55 + 0.45 * noise(p, 4) + 0.2 * noise(p, 24))[:, None]
    k = np.where((np.abs(noise(p, 2.3, 8) - 0.5) < 0.018)[:, None], k * 0.45, k)
    t = np.clip(n[:, 2] * 2.4 - 0.75 + (noise(p, 4, 7) - 0.5) * 1.5, 0, 1)
    return k + (rgb("7dac34") * (0.5 + 0.75 * noise(p, 20))[:, None] - k) * t[:, None]


for i in range(60):  # turf hanging over the stones
    q, n_ = hill.snap((rng.uniform(-2.1, 2.1), rng.uniform(0.5, 1.9), rng.uniform(5.7, 7.2)))
    if n_[2] > 0.3 and q[2] > 5.4:
        hill.tuft(q, (n_[0] * 0.6, n_[1] * 0.6 + 0.1, 0.5 if i % 3 else -0.6), rng.uniform(0.22, 0.42), 0.055, "6d9a2c" if i % 2 else "93bb45")
hill.mesh("Hill", rock, 0.9)
tr = Clay((-1.9, 0.2, 6.2), (1.2, 3.0, 8.4), 0.026, "5d4331")
T = [(-0.45, 1.25, 6.7), (-0.6, 1.35, 7.15), (-0.42, 1.45, 7.5), (-0.62, 1.5, 7.9)]
for p, q, r0, r1 in zip(T, T[1:], (0.2, 0.15, 0.11), (0.15, 0.11, 0.05)):
    tr.add(limb(p, q, r0, r1), 0.04)
for p, q in (((-0.58, 1.35, 7.15), (-1.15, 1.5, 7.55)), ((-0.42, 1.45, 7.45), (0.1, 1.5, 7.75)), ((-0.5, 1.45, 7.65), (-0.95, 1.6, 8.0))):
    tr.add(limb(p, q, 0.08, 0.035), 0.03)
for cx, cy, cz, r in ((-1.2, 1.5, 7.65, 0.36), (0.18, 1.5, 7.82, 0.34), (-0.6, 1.5, 7.98, 0.33), (-0.98, 1.65, 7.95, 0.28), (-0.2, 1.65, 7.95, 0.27)):
    tr.add(ball((cx, cy, cz), (r, r, r * 0.72)), 0.04, "c9622a")
tr.d += np.where(tr.pts()[..., 2] > 7.4, (noise(tr.pts(), 9) - 0.5) * 0.16, 0)
tr.mesh("Tree", lambda p, c, n: c * (0.5 + 0.55 * noise(p, 13) + 0.45 * np.clip(n[:, 2], 0, 1))[:, None], 0.9)
m = Clay((-2.6, 0.0, 4.8), (2.6, 2.9, 8.0), 0.024, "efe4cb")
for X, Y, Z, hgt, r in ((1.2, 1.0, 6.4, 0.65, 0.42), (1.65, 0.95, 6.3, 0.4, 0.27), (0.75, 1.15, 6.6, 0.38, 0.22), (-1.6, 1.0, 6.35, 0.5, 0.32), (-1.95, 0.7, 6.4, 0.3, 0.2), (1.3, 1.75, 5.6, 0.25, 0.24)):
    q, n_ = hill.snap((X, Y, Z))
    t = q + V(n_[0] * 0.15, n_[1] * 0.2, hgt)
    m.add(ball(t, (r, r, r * 0.72)), 0.01, "3fc7b4")
    m.cut(box(t - V(0, 0, r * 0.95), (r * 1.2, r * 1.2, r * 0.75), 0.02), 0.03, "efe4cb")
    m.add(limb(q - V(0, 0, 0.1), t, r * 0.4, r * 0.3), 0.03, "efe4cb")
    for j in range(7):
        a, w_ = j * 2.4, 0.25 + 0.09 * j
        m.add(ball(t + V(math.cos(a) * w_ * r, math.sin(a) * w_ * r, r * 0.72 * math.sqrt(max(0, 1 - w_ * w_))), r * 0.15), 0.004, "d8fff2")
m.mesh("Mushrooms", lambda p, c, n: c * (0.75 + 0.35 * noise(p, 12))[:, None], 0.4, 0, 0.35)

# ---- crown: an iron hoop with stolen swords for points
g = Clay((-1.4, -2.4, 5.0), (1.4, 0.1, 8.4), 0.021, "e0a93e")
C0, TILT = V(0.04, -1.2, 6.82), rot(-10, 7)
at = lambda a, r, z: C0 + TILT @ V(math.sin(a) * r, -math.cos(a) * r, z)
for i in range(32):
    a0, a1 = i * math.pi / 16, (i + 1) * math.pi / 16
    for zz in (-0.1, 0.0, 0.1):
        g.add(limb(at(a0, 0.64, zz), at(a1, 0.64, zz), 0.075, 0.075), 0.02)
for i in range(7):
    a = i * 2 * math.pi / 7
    L = (1.0, 0.68, 0.85, 0.6, 0.72, 0.9, 0.66)[i]
    lean = 0.12 * math.sin(i * 2.1)
    p0, p1 = at(a, 0.66, 0.02), at(a + lean, 0.8, 0.12 + L)
    w_ = (p1 - p0) / np.linalg.norm(p1 - p0)
    side = np.cross(w_, at(a, 1.6, 0) - C0)
    side /= np.linalg.norm(side)
    g.add(limb(p0, p0 + (p1 - p0) * 0.8, 0.085, 0.075), 0.01, "c7ced8")
    g.add(limb(p0 + (p1 - p0) * 0.8, p1, 0.075, 0.006), 0.01, "c7ced8")
    g.add(limb(p0 + w_ * 0.2 - side * 0.2, p0 + w_ * 0.2 + side * 0.2, 0.045, 0.045), 0.01, "a8752c")
g.add(ball(at(0, 0.72, 0.02), (0.14, 0.08, 0.14)), 0.01, "3be07a")
g.add(ring((0, -2.62 + 0.3, 5.66), 0.15, 0.035, rot(80, 0, 0)), 0.005)  # nose ring
g.mesh("Crown", lambda p, c, n: c * (0.55 + 0.6 * noise(p, 7) + 0.15 * noise(p, 30))[:, None], 0.32, 0.9)


# ---- kilt of hides, a round shield for a buckle, skulls on a rope
def cloth(p):
    X, Y, Z = p[..., 0], p[..., 1], p[..., 2]
    a = np.arctan2(X, -Y)
    t = np.clip((2.9 - Z) / 1.6, 0, 1)
    r = np.hypot(X / 1.15, Y - 0.0) - (1.3 + 0.12 * t + 0.04 * np.sin(a * 11) * t)
    gap = 1.25 + 0.7 * np.clip(np.abs(np.sin(a)) * 1.4 - 0.35, 0, 1)
    return np.maximum.reduce([np.abs(r) - 0.06, Z - 2.9, (gap + (noise(p, (5, 5, 1)) - 0.5) * 0.6 - Z) * 0.8])


k = Clay((-2.0, -2.0, 0.6), (2.0, 2.0, 3.3), 0.032, "7a2f2a")
k.add((cloth, V(-1.9, -1.9, 0.7), V(1.9, 1.9, 3.0)), 0.01)
k.mesh("Hide", lambda p, c, n: np.where((np.abs((np.arctan2(p[:, 0], -p[:, 1]) * 3.2) % 1 - 0.5) < 0.07)[:, None], rgb("d9a848"), c) * (0.45 + 0.55 * noise(p, (9, 9, 3)) + 0.25 * noise(p, 26))[:, None], 0.95)
r_ = Clay((-2.1, -2.3, 1.9), (2.1, 2.0, 5.6), 0.026, "c2a878")
for i in range(40):
    a0, a1 = i * math.pi / 20, (i + 1) * math.pi / 20
    q = lambda a, w_: (math.sin(a) * 1.55, -math.cos(a) * 1.36, 2.82 + 0.06 * math.sin(a * 20 + w_))
    r_.add(limb(q(a0, 0), q(a1, 0), 0.11, 0.11), 0.01, "8a6a40")
r_.add(ball((0, -1.5, 2.78), (0.62, 0.16, 0.62)), 0.02, "8b2f2a")
r_.add(ring((0, -1.55, 2.78), 0.58, 0.085, rot(90, 0, 0)), 0.01, "b9bec6")
r_.add(ball((0, -1.68, 2.78), (0.2, 0.14, 0.2)), 0.01, "b9bec6")
for a in range(4):
    e = V(math.cos(a * math.pi / 2 + 0.78), 0, math.sin(a * math.pi / 2 + 0.78))
    r_.add(limb(V(0, -1.64, 2.78) + e * 0.2, V(0, -1.62, 2.78) + e * 0.52, 0.05, 0.05), 0.01, "e0a93e")
for s_, zz, sc in ((1, 2.3, 1.0), (-1, 2.36, 0.85)):  # skulls at the hips
    o = V(1.15 * s_, -1.22, zz)
    r_.add(ball(o, V(0.24, 0.25, 0.24) * sc), 0.03, "eadfc4")
    r_.add(box(o + V(0, -0.1, -0.22) * sc, (0.13 * sc, 0.13 * sc, 0.1 * sc), 0.03), 0.04, "eadfc4")
    for e in (1, -1):
        r_.cut(ball(o + V(0.09 * e, -0.22, 0.0) * sc, 0.07 * sc), 0.01, "1c1412")
    r_.add(limb(o + V(0, 0, 0.2), (1.15 * s_, -1.05, 2.85), 0.05, 0.05), 0.02)
r_.mesh("Belt", lambda p, c, n: c * (0.55 + 0.45 * noise(p, 8) + 0.2 * noise(p, 26))[:, None], 0.7)

# ---- the club: half a tree with a gravestone roped to it (his right hand is at -x)
cl = Clay((-4.1, -6.4, 0.6), (-1.6, 0.9, 4.7), 0.034, "6b4a32")
A0, A1 = V(-2.86, 0.55, 1.62), V(-2.86, -5.0, 2.75)
way = (A1 - A0) / np.linalg.norm(A1 - A0)
cl.add(limb(A0, A0 + way * 2.6, 0.2, 0.24), 0.04)
cl.add(limb(A0 + way * 2.4, A1, 0.26, 0.62), 0.12)
cl.add(ball(A1, (0.66, 0.5, 0.66)), 0.1)
cl.d += (noise(cl.pts(), (7, 1.6, 7)) - 0.5) * 0.12
for q, d in (((-0.5, -3.6, 2.5), (-0.55, -0.1, 0.35)), ((0.45, -4.3, 2.7), (0.5, -0.25, 0.3)), ((0.1, -4.9, 2.2), (0.1, -0.5, -0.5))):
    q = V(-2.86 + q[0], q[1], q[2])
    cl.add(limb(q, q + V(*d), 0.17, 0.09), 0.08)
cl.add(box(A0 + way * 4.5 + V(0, 0, 0.62), (0.52, 0.78, 0.26), 0.12, rot(-11, 0, 0)), 0.02, "9a9a94")  # gravestone
cl.add(ball(A0 + way * 5.3 + V(0, 0, 0.62), (0.52, 0.42, 0.26), rot(-11, 0, 0)), 0.03, "9a9a94")
for dy in (3.95, 4.9):
    o = A0 + way * dy
    for i in range(18):
        a0, a1 = i * math.pi / 9, (i + 1) * math.pi / 9
        q = lambda a: o + V(math.cos(a) * 0.68, 0, math.sin(a) * 0.8 + 0.16)
        for off in (-0.09, 0.09):
            cl.add(limb(q(a0) + way * off, q(a1) + way * off, 0.075, 0.075), 0.01, "c9b07e")
for i in range(5):
    a = i * 1.3
    o = A0 + way * (5.3 + 0.12 * (i % 2)) + V(math.cos(a) * 0.55, 0, math.sin(a) * 0.55 - 0.05)
    cl.add(limb(o, o + V(math.cos(a) * 0.45, -0.18, math.sin(a) * 0.45), 0.09, 0.01), 0.02, "aeb4bd")


def wood(p, c, n):
    k_ = c * (0.5 + 0.6 * noise(p, (9, 2, 9)) + 0.2 * noise(p, 26))[:, None]
    grey = np.linalg.norm(c - rgb("9a9a94"), axis=1) < 0.03
    rune = grey & (n[:, 2] > 0.7) & ((np.abs(p[:, 0] + 2.86) < 0.06) | (np.abs(p[:, 1] + 3.75) < 0.06)) & (np.abs(p[:, 0] + 2.86) < 0.26)
    k_ = np.where(rune[:, None], rgb("35332f"), k_)
    t = np.clip(n[:, 2] * 1.8 - 0.9 + (noise(p, 4, 7) - 0.5) * 1.6, 0, 1) * 0.8
    return k_ + (rgb(MOSS) * (0.5 + 0.8 * noise(p, 18))[:, None] - k_) * t[:, None]


cl.mesh("Club", wood, 0.9)
A0, A1 = tuple(map(float, A0)), tuple(map(float, A1))
RIG = dict(
    root=(0, 0.02, 3.1),
    joints=dict(Waist=(0, 0.05, 3.1), Neck=(0, -0.75, 5.85), Shoulder=(1.95, 0.08, 5.4), Elbow=EL, Wrist=WR, Hip=HIP, Knee=KN, Ankle=AN, Club=(-2.86, -0.65, 1.9)),
    own=dict(LowerTorso=[((-0.45, 0.05, 2.5), (0.45, 0.05, 2.5), 0.9)], UpperTorso=[((0, 0, 3.8), (0, 0.4, 5.4), 1.45)], Head=[((0, -1.4, 5.85), (0, -1.3, 6.6), 0.7)],
             UpperArm=[(SH, EL, 0.65)], LowerArm=[(EL, WR, 0.6)], Hand=[(WR, (2.85, -1.05, 1.4), 0.42)],
             UpperLeg=[(HIP, KN, 0.62)], LowerLeg=[(KN, AN, 0.52)], Foot=[(AN, (1.12, -0.9, 0.25), 0.42)], Club=[(A0, A1, 0.6)]),
    only=dict(Eyes=("Head",), Beard=("Head",), Crown=("Head",), Hill=("UpperTorso",), Tree=("UpperTorso",), Mushrooms=("UpperTorso",), Hide=("LowerTorso",), Belt=("LowerTorso",), Club=("Club",)),
    tris=25000, size=2048, vox=0.032, face_vox=0.021, weight=dict(LowerTorso=1.9, Club=1.3, Head=0.8), pad=dict(Head=2.3, UpperTorso=2.7, LowerTorso=1.6, UpperArm=1.4, LowerArm=1.2, Hand=1.1, Club=1.3), face=-1.4)
VIEWS = dict(views=[(-32, 6), (150, 14), (-18, 3, (0, -1.0, 6.1), 7.5)], look=(0, -0.6, 3.9), dist=21, size=(640, 640))
