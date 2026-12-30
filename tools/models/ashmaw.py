"""Ashmaw, the Crystal Fiend: an obsidian demon whose belly is a furnace with teeth, and crystal grown over everything."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import eyes
from golem import shine

LAYERS.clear()  # golem.py is only borrowed for its crystal paint
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
ROCK, HIDE, GEM = "2e2536", "7c2130", "46d2ff"
rng = np.random.default_rng(31)
LO, HI = (-3.7, -2.6, -0.05), (3.7, 2.9, 8.8)
b = Clay(LO, HI, 0.037, ROCK)
b.add(ball((0, 0.2, 3.1), (1.0, 0.8, 0.6)), 0.1)
b.add(ball((0, 0.25, 4.0), (1.25, 0.95, 0.9)), 0.3)
b.add(ball((0, 0.0, 5.35), (1.85, 1.25, 1.15)), 0.4)
b.add(ball((0, 0.6, 6.0), (1.6, 0.95, 0.85)), 0.35)
b.add(ball((0.8, -0.75, 5.65), (0.85, 0.5, 0.55)), 0.15, None, True)
b.add(ball((1.95, 0.1, 6.0), (0.9, 0.82, 0.8)), 0.2, None, True)
SH, EL, WR = (2.1, 0.08, 5.8), (2.7, 0.3, 4.3), (2.85, -0.45, 3.0)
b.add(limb(SH, EL, 0.62, 0.45), 0.12, None, True)
b.add(limb(EL, WR, 0.5, 0.46), 0.1, None, True)
b.add(ball((2.8, -0.02, 3.75), (0.6, 0.6, 0.7)), 0.12, None, True)
b.add(ball((2.88, -0.58, 2.6), (0.46, 0.52, 0.5)), 0.12, None, True)
FING = [((2.62, -0.95, 2.45), (2.48, -1.25, 2.1), (2.5, -1.12, 1.7)), ((2.9, -0.97, 2.35), (2.9, -1.27, 1.95), (2.9, -1.12, 1.55)),
        ((3.18, -0.75, 2.42), (3.3, -0.98, 2.05), (3.26, -0.85, 1.68)), ((2.5, -0.6, 2.62), (2.16, -0.92, 2.42), (2.08, -1.1, 2.08))]
for p, q, r in FING:
    b.add(limb(p, q, 0.24, 0.21), 0.06, None, True)
    b.add(limb(q, r, 0.21, 0.16), 0.03, None, True)
HIP, KN, AN = (0.75, 0.1, 3.0), (1.15, -0.5, 2.0), (1.15, 0.5, 1.0)
b.add(limb(HIP, KN, 0.68, 0.5), 0.15, None, True)
b.add(limb(KN, AN, 0.48, 0.32), 0.1, None, True)
b.add(limb(AN, (1.15, -0.1, 0.4), 0.33, 0.3), 0.08, None, True)
b.add(ball((1.15, -0.3, 0.25), (0.48, 0.6, 0.26)), 0.1, None, True)
for x in (0.85, 1.15, 1.45):
    b.add(limb((x, -0.65, 0.24), (x * 1.0, -1.0, 0.12), 0.18, 0.06), 0.04, None, True)
b.cut(box((0, 0, -0.55), (5, 5, 0.55), 0.01), 0.01)
TAIL = [(0, 0.8, 3.1), (0.15, 1.5, 2.4), (0.6, 2.0, 1.6), (1.3, 2.1, 1.05), (2.0, 1.9, 1.0), (2.5, 1.6, 1.35)]
for i in range(5):
    b.add(limb(TAIL[i], TAIL[i + 1], 0.42 - 0.06 * i, 0.36 - 0.06 * i), 0.06)
# ---- the maw: a furnace mouth from hip to hip
MC = V(0, -0.72, 4.35)
b.add(ball((0, -0.55, 4.5), (1.45, 0.95, 0.85)), 0.25)
line = lambda x: 4.62 + 0.3 * np.abs(x) ** 1.5 * 0.5
b.cut(ball((0, -1.15, 4.5), (1.24, 0.98, 0.6)), 0.06, "ff7a1e")
# ---- head: a small horned skull, sunk between the shoulders
b.add(limb((0, 0.05, 6.2), (0, -0.65, 6.7), 0.68, 0.5), 0.2)
b.add(ball((0, -0.85, 7.05), (0.58, 0.62, 0.52)), 0.1)
b.add(limb((0, -1.1, 6.9), (0, -1.68, 6.62), 0.38, 0.22), 0.1)
b.add(limb((0.3, -1.0, 6.72), (0.18, -1.55, 6.4), 0.18, 0.12), 0.1, None, True)
b.add(ball((0, -1.25, 6.4), (0.3, 0.45, 0.16)), 0.06)
b.add(limb((0.08, -1.42, 7.14), (0.62, -0.95, 7.42), 0.13, 0.1), 0.06, None, True)
b.cut(ball((0.3, -1.33, 7.0), (0.19, 0.17, 0.12), rot(0, -22)), 0.04, "120a14", True)
b.cut(limb((0.09, -1.88, 6.74), (0.1, -1.6, 6.8), 0.05, 0.03), 0.02, "ff8a2a", True)
for i in range(6):
    u0, u1 = -1 + i / 3, -1 + (i + 1) / 3
    q = lambda u: (u * 0.33, -1.82 + 0.6 * u * u, 6.52 + 0.03 * math.cos(u * 9))
    b.cut(limb(q(u0), q(u1), 0.075, 0.075), 0.02, "3a0f0c")
b.add(limb((0.26, -1.55, 6.7), (0.5, -1.02, 6.66), 0.09, 0.13), 0.06, None, True)  # cheekbones
for i in range(10):  # the upper lip of the maw, thick enough to hold its teeth
    q = lambda i: (math.sin(math.radians(-80 + 16 * i)) * 1.34, -0.62 - math.cos(math.radians(-80 + 16 * i)) * 0.92, 5.12 + 0.1 * abs(math.sin(math.radians(-80 + 16 * i))))
    b.add(limb(q(i), q(i + 1), 0.2, 0.2), 0.08, ROCK)
P = b.pts()
b.d += (np.abs(noise(P, 1.9, 2) - 0.5) * 0.14 - 0.02) * (P[..., 1] > -1.2)  # chipped stone


def cracks(p, k, off):
    return np.abs(noise(p + 0.12 * noise(p, 6)[:, None], k, off) - 0.5) / k


def skin(p, c, n):
    f = noise(p, 3) * 0.4 + noise(p, 13) * 0.22
    rock_ = np.linalg.norm(c - rgb(ROCK), axis=1) < 0.02
    d = np.linalg.norm((p - MC) * V(0.75, 1, 1.1), axis=1)
    hide = np.clip(1.7 - d + (noise(p, 2, 3) - 0.5), 0, 1) * 0.8
    k = np.where(rock_[:, None], rgb(ROCK) + (rgb(HIDE) - rgb(ROCK)) * hide[:, None], c)
    k = k * (0.65 + f + 0.4 * np.clip(n[:, 2], 0, 1))[:, None]
    near = np.clip(1.25 - d / 4.2, 0.25, 1)  # cracks widen towards the furnace
    e = cracks(p, 1.7, 5)
    glow, core = np.clip(1 - e / (0.06 * near), 0, 1) * rock_, np.clip(1 - e / (0.02 * near), 0, 1) * rock_
    k = k + (rgb("d8401a") - k) * (glow * 0.8)[:, None]
    k = k + (rgb("ffc85a") - k) * core[:, None]
    inside = np.linalg.norm(c - rgb("ff7a1e"), axis=1) < 0.35
    heat = np.clip((p[:, 1] + 1.45) * 1.4, 0, 1)[:, None]
    return np.where((inside & ~rock_)[:, None], (rgb("d8330c") * (1 - heat) + rgb("ffdf6a") * heat) * (0.7 + 0.5 * noise(p, 6))[:, None], k)


b.mesh("Skin", skin, 0.55)
eyes("Eyes", (0.29, -1.2, 6.99), 0.11, "e8fcff", "19b4f0", "19b4f0", 0.0)


# ---- lower jaw of the maw: its own piece, so it can drop open
def bowl(p):
    q = p - V(0, -0.72, 4.42)
    r = np.sqrt((q[..., 0] / 1.5) ** 2 + (q[..., 1] / 1.18) ** 2 + (q[..., 2] / 1.05) ** 2)
    return np.maximum.reduce([(r - 1) * 1.1, (0.82 - r) * 1.1, q[..., 2] + 0.22 - 0.16 * np.abs(q[..., 0]) + 0.05 * np.sin(p[..., 0] * 9), q[..., 1] - 0.55])


j = Clay((-1.9, -2.3, 3.0), (1.9, 0.5, 4.9), 0.028, ROCK)
j.add((bowl, V(-1.7, -2.1, 3.1), V(1.7, 0.4, 4.7)), 0.01)
j.d += (np.abs(noise(j.pts(), 1.9, 2) - 0.5) * 0.12 - 0.02)
for s_ in (1, -1):  # tusk roots of stone along the lip
    j.add(limb((1.3 * s_, -0.85, 4.15), (1.62 * s_, -0.95, 4.55), 0.2, 0.05), 0.06)


def jaw(p, c, n):
    q = p - V(0, -0.72, 4.42)
    inw = np.einsum("ij,ij->i", n, q * V(0.5, 1, 1)) < 0.05
    k = skin(p, c, n)
    heat = np.clip(1 - (p[:, 2] - 3.5) / 0.9, 0, 1)[:, None]
    return np.where(inw[:, None], (rgb("c22a0c") * (1 - heat) + rgb("ffd45a") * heat) * (0.7 + 0.5 * noise(p, 6))[:, None], k)


j.mesh("JawStone", jaw, 0.6)
jt = Clay((-1.9, -2.3, 3.6), (1.9, 0.3, 5.4), 0.024, GEM)
ut = Clay((-1.9, -2.3, 3.8), (1.9, 0.3, 5.7), 0.024, GEM)
for i in range(9):
    a = math.radians(-74 + 148 * i / 8)
    big = (i % 2 == 0) * 0.28 + 0.34
    p0 = V(math.sin(a) * 1.36, -0.72 - math.cos(a) * 1.06, 4.06 + 0.16 * abs(math.sin(a) * 1.36))
    jt.add(gem(p0, p0 + V(-math.sin(a) * 0.06, 0.05, big + 0.1), 0.17, 0.65, 5, i), 0.004)
    a = math.radians(-66 + 132 * i / 8)
    p0 = V(math.sin(a) * 1.3, -0.66 - math.cos(a) * 0.92, 5.0 + 0.1 * abs(math.sin(a)))
    ut.add(gem(p0, p0 + V(0, -0.05, -(0.75 - big * 0.55)), 0.16, 0.65, 5, i), 0.004)
jt.mesh("JawTeeth", shine("0a4f86", "5fdcff", 3.9, 4.8), 0.1)
ut.mesh("MawTeeth", shine("0a4f86", "5fdcff", 4.2, 5.2), 0.1)

# ---- crystal: horns, shoulders, spine, gauntlets, tail
G_ = Clay((-4.2, -3.0, 0.7), (4.2, 3.4, 9.9), 0.036, GEM)


def spike(a, d, L, r, turn=0.0):
    a, d = V(*a), V(*d)
    d = d / np.linalg.norm(d)
    G_.add(gem(a - d * 0.2, a + d * L, r, 0.4, 6, turn), 0.004)


for s_ in (1, -1):
    for i, (a, d, L, r) in enumerate((((1.75, 0.15, 6.5), (0.35, 0.05, 1), 1.9, 0.36), ((2.25, 0.1, 6.4), (0.75, 0.0, 0.8), 1.35, 0.3), ((1.4, 0.45, 6.6), (0.05, 0.35, 1), 1.3, 0.27), ((2.6, -0.1, 6.1), (1, -0.15, 0.4), 0.95, 0.24), ((2.0, -0.45, 6.4), (0.45, -0.5, 0.8), 0.8, 0.2), ((2.1, 0.65, 6.2), (0.6, 0.8, 0.6), 1.0, 0.24))):
        spike(V(*a) * V(s_, 1, 1), V(*d) * V(s_, 1, 1), L * (1 if s_ > 0 else 0.82), r, i)
    for i, (x, z_, L) in enumerate(((3.1, 4.35, 0.95), (3.2, 3.9, 0.8), (3.2, 3.45, 0.6))):  # elbows
        spike((x * s_, 0.25, z_), (0.55 * s_, 0.75, 0.55), L, 0.2, i)
    spike((1.35 * s_, -0.85, 2.05), (0.15 * s_, -0.6, 0.7), 0.6, 0.18)
for i, (y, z_, d, L, r) in enumerate(((1.1, 6.55, (0, 0.65, 1), 1.55, 0.32), (1.45, 5.9, (0, 1, 0.7), 1.3, 0.3), (1.35, 5.1, (0, 1, 0.35), 1.0, 0.26), (1.15, 4.3, (0, 1, 0.2), 0.75, 0.22))):
    spike((0, y, z_), d, L, r, i)
    for s_ in (1, -1):
        spike((0.55 * s_, y - 0.1, z_ - 0.15), V(*d) + V(0.55 * s_, 0, 0), L * 0.62, r * 0.72, i + 0.5)
for i, (q, d) in enumerate((((0.6, 2.1, 1.85), (0.1, 0.7, 0.8)), ((1.35, 2.2, 1.25), (0.1, 0.6, 0.8)), ((2.0, 2.0, 1.15), (0.2, 0.4, 0.9)))):
    spike(q, d, 0.55, 0.16, i)
for d, L in (((0.7, -0.3, 0.7), 1.0), ((0.9, 0.2, 0.3), 0.7), ((0.3, -0.5, 0.9), 0.75)):  # tail club
    spike((2.5, 1.6, 1.35), d, L, 0.24)
G_.mesh("Crystals", shine("083a78", "3fd0ff", 1.5, 8.6), 0.08, 0, 0.12)
# four horns: two swept back like a bull's, two like a crown
hn = Clay((-2.4, -2.0, 6.7), (2.4, 0.9, 9.6), 0.026, GEM)
for s_ in (1, -1):
    H = [V(0.42 * s_, -0.75, 7.35), V(0.95 * s_, -0.65, 7.65), V(1.4 * s_, -0.8, 8.1), V(1.55 * s_, -1.15, 8.65), V(1.4 * s_, -1.45, 9.15)]
    for i in range(4):
        d = (H[i + 1] - H[i]) / np.linalg.norm(H[i + 1] - H[i])
        hn.add(gem(H[i] - d * 0.08, H[i + 1] + d * (0.12 if i < 3 else 0.3), 0.27 - 0.045 * i, 0.12 if i < 3 else 0.9, 6, i), 0.02)
    hn.add(gem((0.22 * s_, -0.6, 7.35), (0.42 * s_, -0.35, 8.45), 0.16, 0.7, 6), 0.004)
hn.add(gem((0, -1.12, 7.35), (0, -1.1, 8.15), 0.15, 0.7, 6), 0.004)
hn.mesh("Horns", shine("083a78", "6fe2ff", 7.2, 9.1), 0.08, 0, 0.15)
cw = Clay((-3.9, -2.2, 0.5), (3.9, 0.2, 2.8), 0.026, GEM)
for p, q, r in FING:
    d = V(*r) - V(*q)
    d = d / np.linalg.norm(d) + V(0, 0.12, 0)
    for s_ in (1, -1):
        m_ = V(s_, 1, 1)
        cw.add(gem((V(*r) - d * 0.12) * m_, (V(*r) + d * 0.85) * m_, 0.17, 0.75, 5), 0.004)
fg = Clay((-0.6, -2.1, 6.1), (0.6, -1.0, 6.9), 0.014, "bff2ff")
for i in range(5):  # fangs in the small head too
    a = (i - 2) * 0.55
    p0 = V(math.sin(a) * 0.3, -1.32 - math.cos(a) * 0.46, 6.62)
    fg.add(gem(p0, p0 + V(0, -0.03, -0.24 - 0.07 * (i % 2)), 0.06, 0.8, 5, i), 0.004)
fg.mesh("Fangs", None, 0.1)
cw.mesh("Claws", shine("083a78", "5fdcff", 0.6, 2.4), 0.08)
RIG = dict(
    root=(0, 0.02, 3.6),
    joints=dict(Waist=(0, 0.1, 3.5), Neck=(0, -0.45, 6.45), Shoulder=(1.9, 0.08, 5.9), Elbow=EL, Wrist=WR, Hip=HIP, Knee=KN, Ankle=AN, Jaw=(0, -0.05, 3.95)),
    own=dict(LowerTorso=[((-0.45, 0.05, 2.95), (0.45, 0.05, 2.95), 0.75), ((0.1, 1.3, 2.5), (0.6, 2.0, 1.6), 0.55), ((0.6, 2.0, 1.6), (2.0, 1.95, 1.0), 0.6), ((2.2, 1.8, 1.1), (2.8, 1.5, 1.8), 0.7)], UpperTorso=[((0, 0, 4.4), (0, 0.3, 5.8), 1.5)],
             Head=[((0, -0.85, 6.8), (0, -0.9, 7.4), 0.6), ((0, -1.6, 6.55), (0, -1.0, 6.8), 0.45)],
             UpperArm=[(SH, EL, 0.6)], LowerArm=[(EL, WR, 0.56)], Hand=[(WR, (2.9, -1.05, 1.8), 0.42), ((2.4, -0.75, 2.7), (1.95, -1.1, 1.7), 0.34)],
             UpperLeg=[(HIP, KN, 0.6)], LowerLeg=[(KN, AN, 0.44)], Foot=[(AN, (1.15, -0.4, 0.15), 0.4)], Jaw=[((-0.9, -1.2, 3.7), (0.9, -1.2, 3.7), 0.6)]),
    only=dict(Eyes=("Head",), Horns=("Head",), Fangs=("Head",), JawStone=("Jaw",), JawTeeth=("Jaw",), MawTeeth=("UpperTorso",)), tris=25000, size=2048, vox=0.032, face_vox=0.02, weight=dict(Jaw=1.5, Head=0.8), pad=dict(Head=2.3, UpperTorso=2.7, LowerTorso=1.5, UpperArm=2.6, LowerArm=1.6, Hand=1.3, LowerLeg=1.2), face=-1.0)
VIEWS = dict(views=[(-24, 3), (150, 14), (-14, 0, (0, -0.8, 5.9), 9.5)], look=(0, -0.2, 4.6), dist=24, size=(640, 640))
