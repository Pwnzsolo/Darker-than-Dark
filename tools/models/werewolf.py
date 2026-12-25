"""The groundskeeper: a cursed werewolf still wearing the waistcoat and keys of the house."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

FUR, DARK, PALE, SKIN = "5b4a45", "382d2e", "9c8a78", "2b2224"
rng = np.random.default_rng(3)
reset()

b = Clay((-2.4, -2.5, -0.05), (2.5, 1.9, 7.1), 0.029, FUR)
# ---- torso: heavy chest, tucked waist, hunched neck
b.add(ball((0, 0.05, 2.8), (0.68, 0.52, 0.5)), 0.1)
b.add(ball((0, 0.02, 3.35), (0.6, 0.48, 0.6)), 0.3)
b.add(ball((0, 0.0, 4.25), (0.98, 0.74, 0.82)), 0.35)
b.add(ball((0.42, -0.5, 4.38), (0.5, 0.3, 0.4)), 0.15, sym=True)
b.add(ball((0, 0.38, 4.75), (0.95, 0.5, 0.55)), 0.3)
b.add(ball((1.02, 0.08, 4.72), (0.5, 0.48, 0.5)), 0.2, sym=True)
b.add(limb((0, 0.05, 4.95), (0, -0.55, 5.45), 0.62, 0.5), 0.25)
# ---- arms
SH, EL, WR = (1.18, 0.08, 4.62), (1.55, 0.22, 3.42), (1.62, -0.22, 2.35)
b.add(limb(SH, EL, 0.42, 0.29), 0.15, sym=True)
b.add(ball((1.33, -0.08, 4.12), (0.3, 0.3, 0.44)), 0.12, sym=True)
b.add(limb(EL, WR, 0.31, 0.23), 0.1, sym=True)
b.add(ball((1.58, 0.05, 3.08), (0.35, 0.36, 0.48)), 0.12, sym=True)
b.add(ball((1.62, -0.33, 2.05), (0.2, 0.28, 0.3)), 0.12, SKIN, True)
FINGERS = [((1.55, -0.55, 1.98), (1.5, -0.72, 1.66), (1.5, -0.66, 1.4)),
           ((1.66, -0.45, 1.88), (1.68, -0.56, 1.5), (1.67, -0.5, 1.24)),
           ((1.74, -0.24, 1.88), (1.8, -0.28, 1.52), (1.79, -0.24, 1.27)),
           ((1.44, -0.3, 2.0), (1.24, -0.46, 1.8), (1.2, -0.52, 1.58))]
for p, q, r in FINGERS:
    b.add(limb(p, q, 0.115, 0.1), 0.05, SKIN, True)
    b.add(limb(q, r, 0.105, 0.085), 0.03, SKIN, True)
# ---- wolf legs: thigh, knee forward, hock back, long foot
HIP, KN, HK, BALL_ = (0.45, 0.02, 2.72), (0.66, -0.36, 1.72), (0.68, 0.4, 0.82), (0.7, -0.12, 0.2)
b.add(limb(HIP, KN, 0.5, 0.32), 0.15, sym=True)
b.add(limb(KN, HK, 0.31, 0.17), 0.1, sym=True)
b.add(ball((0.67, 0.08, 1.4), (0.27, 0.32, 0.4)), 0.12, sym=True)
b.add(limb(HK, BALL_, 0.17, 0.2), 0.08, DARK, True)
b.add(ball((0.7, -0.32, 0.17), (0.33, 0.36, 0.18)), 0.1, DARK, True)
TOES = [(0.48, -0.62), (0.7, -0.72), (0.92, -0.62)]
for x, y in TOES:
    b.add(limb((x, y + 0.2, 0.16), (x, y, 0.13), 0.14, 0.13), 0.04, DARK, True)
# ---- head
HEAD = ((0, -0.62, 5.45), 1.2, (0, 0.1, -0.16))
b.xf = HEAD
b.add(ball((0, -0.86, 5.72), (0.53, 0.56, 0.48)), 0.12)
b.add(limb((0, -1.18, 5.6), (0, -1.86, 5.47), 0.33, 0.19), 0.12, PALE)
b.add(ball((0, -1.3, 5.74), (0.16, 0.5, 0.12), rot(8)), 0.1, FUR)
b.add(ball((0.17, -1.72, 5.4), (0.15, 0.24, 0.14)), 0.06, PALE, True)
b.add(limb((0, -0.95, 5.25), (0, -1.62, 5.07), 0.3, 0.14), 0.08, PALE)
b.add(limb((0.1, -1.3, 5.9), (0.46, -1.02, 6.12), 0.06, 0.085), 0.14, DARK, True)
b.cut(ball((0.25, -1.33, 5.82), (0.13, 0.12, 0.085), rot(0, -16)), 0.05, SKIN, True)
b.cut(ball((0, -1.6, 5.245), (0.4, 0.72, 0.085), rot(-10)), 0.03, "4a1518")
b.add(ball((0, -1.35, 5.17), (0.13, 0.42, 0.05), rot(-10)), 0.03, "b0474f")
b.add(limb((0.3, -0.72, 6.02), (0.54, -0.6, 6.72), 0.23, 0.04), 0.08, DARK, True)
b.cut(limb((0.33, -0.95, 6.1), (0.54, -0.74, 6.6), 0.13, 0.02), 0.04, "8a5a55", True)
b.cut(limb((0.62, -0.7, 6.36), (0.72, -0.7, 6.36), 0.05, 0.05), 0.03, "8a5a55")  # notch in one ear

b.add(limb((0.12, -1.355, 5.875), (0.4, -1.2, 6.0), 0.05, 0.05), 0.03, SKIN, True)  # upper lid
b.add(limb((0.14, -1.37, 5.735), (0.4, -1.22, 5.76), 0.04, 0.04), 0.04, SKIN, True)  # lower lid
b.xf = None

# ---- fur locks, laid like tiles from the bottom up
def locks(points, way, length, r, cols, lift=0.55, bend=(0, 0, -0.45), sym=True):
    for p in points:
        s, n = b.snap(p)
        w = V(*way) + n * lift + V(*(rng.normal(0, 0.12, 3)))
        L = length * rng.uniform(0.75, 1.25)
        b.tuft(s - n * r * 0.4, w, L, r * rng.uniform(0.85, 1.15), cols[rng.integers(len(cols))], bend, sym=sym)

F3 = [FUR, FUR, DARK, "6d5a52"]
for row, z in enumerate((4.45, 4.75, 5.05)):  # collar of fur, back and sides
    locks([(math.sin(a) * 1.0, math.cos(a) * 0.95 + 0.1, z) for a in np.linspace(0.1, 2.1, 7)], (0, 0.15, -1), 0.5, 0.15, F3)
for z, y, L in ((5.05, 0.75, 0.75), (5.25, 0.6, 0.75), (5.45, 0.45, 0.7), (5.65, 0.3, 0.65), (5.85, 0.1, 0.55)):  # mane
    locks([(x, y - x * x * 0.5, z - x * 0.12) for x in (0.02, 0.22, 0.44, 0.64)], (0, 0.75, -0.75), L, 0.17, [DARK, FUR, "4a3a38"], 0.35)
b.xf = None
locks([(0.05, y, z) for y, z in ((-0.95, 6.15), (-0.7, 6.2), (-0.4, 6.1), (-0.15, 5.95))], (0, 1, 0.1), 0.5, 0.13, [DARK], 0.45, (0, 0.2, -0.4))
locks([(0.62, -0.7, z) for z in (5.15, 5.35, 5.6, 5.8)], (0.75, 0.55, -0.45), 0.5, 0.13, [PALE, FUR], 0.3)
locks([(0.42, -0.7, 5.12), (0.25, -0.85, 5.0), (0.1, -0.95, 5.0)], (0.15, 0.1, -1), 0.45, 0.12, [PALE], 0.3)
locks([(x, -0.75, z) for x, z in ((0.14, 4.75), (0.36, 4.8), (0.12, 4.5), (0.3, 4.52), (0.1, 4.25))], (0, -0.05, -1), 0.42, 0.13, [PALE, "85746a"], 0.35)
locks([(1.45, 0.3, z) for z in (4.95, 4.7, 4.4)] + [(1.5, 0.0, 4.75), (1.6, 0.05, 4.45), (1.3, 0.45, 4.6)], (0.25, 0.1, -1), 0.48, 0.14, F3, 0.45)
locks([(1.55, 0.5, z) for z in (3.75, 3.5, 3.2)] + [(1.85, 0.2, z) for z in (3.35, 3.0, 2.7)] + [(1.6, 0.2, 2.75), (1.4, 0.2, 3.0)], (0.1, 0.45, -1), 0.45, 0.12, F3, 0.45)
locks([(1.72, -0.4, 2.5), (1.5, -0.4, 2.5), (1.8, -0.15, 2.5), (1.6, 0.0, 2.45)], (0, -0.1, -1), 0.32, 0.1, [DARK], 0.35)
locks([(0.68, 0.4, z) for z in (1.6, 1.35, 1.1)] + [(0.9, 0.2, 1.35), (0.5, 0.3, 1.3), (0.9, 0.1, 1.1)], (0, 0.5, -1), 0.42, 0.11, F3, 0.4)
locks([(0.55, -0.3, 0.42), (0.85, -0.3, 0.42), (0.7, -0.35, 0.44)], (0, -0.6, -0.5), 0.25, 0.09, [DARK], 0.3)
# ---- tail
T = [(0, 0.5, 2.85), (0, 0.95, 2.6), (0, 1.25, 2.15), (0, 1.35, 1.6)]
for i, (p, q) in enumerate(zip(T, T[1:])):
    b.add(limb(p, q, (0.15, 0.24, 0.24)[i], (0.24, 0.24, 0.1)[i]), 0.08)
for p in T[1:]:
    for a in np.linspace(0, 5.4, 7):
        b.tuft(V(*p) + V(math.cos(a), math.sin(a) * 0.6, 0) * 0.13, V(math.cos(a) * 0.45, math.sin(a) * 0.4 + 0.15, -1), 0.6, 0.14, F3[int(a) % 4], (0, 0, -0.2))


def fur(p, c, n):
    """Fine strands, darker in the hollows and lighter on the tips and the front."""
    s = noise(p, (15, 15, 2.4)) * 0.55 + noise(p, (27, 27, 4.5), 9) * 0.45
    s = np.clip((s - 0.5) * 1.9 + 0.5, 0, 1)
    big = noise(p, 1.6, 30)
    c = c * (0.62 + 0.72 * s + 0.25 * (big - 0.5))[:, None]
    up = np.clip(n[:, 2] * 0.5 + 0.5, 0, 1)
    return c * (0.82 + 0.3 * up)[:, None]


q = b.pts()
b.d -= (noise(q, (9, 9, 1.7)) - 0.5) * 0.055 * (np.abs(b.d) < 0.3) * np.clip((q[..., 2] - 0.4) * 3, 0, 1) * np.where((q[..., 1] < -1.25) | ((q[..., 1] < -0.3) & (q[..., 2] < 2.3)), 0.15, 1)
del q
body = b.mesh("Fur", fur, 0.85)

# ---- clothes: layers over the body with torn edges
jag = lambda p, s=5: (noise(p, (s, s, 0.6)) - 0.5) * 0.5 + np.abs(((np.arctan2(p[..., 1], p[..., 0]) * 5) % 1) - 0.5) * 0.18
smooth = Clay((-2.5, -2.3, -0.05), (2.5, 1.9, 7.1), 0.029)
smooth.add(ball((0, 0.05, 2.8), (0.72, 0.56, 0.5)), 0.1)
smooth.add(ball((0, 0.02, 3.35), (0.64, 0.52, 0.6)), 0.3)
smooth.add(ball((0, 0.0, 4.25), (1.03, 0.78, 0.84)), 0.35)
smooth.add(ball((0.42, -0.5, 4.38), (0.52, 0.34, 0.42)), 0.15, sym=True)
smooth.add(ball((0, 0.38, 4.75), (0.98, 0.54, 0.55)), 0.3)
smooth.add(limb(HIP, KN, 0.53, 0.37), 0.12, sym=True)
smooth.add(limb(KN, HK, 0.36, 0.2), 0.1, sym=True)


def vest(p):
    x, y, z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    top = z - 5.0
    hem = 2.95 - z + jag(p) * 0.8
    arm = 0.62 - np.hypot((z - 4.72) * 0.85, y - 0.02)
    arm = np.where(x > 0.6, arm, -1)
    gap = np.where(y < 0, 0.16 + np.maximum(z - 3.6, 0) * 0.42 - x, -1)
    return np.maximum.reduce([top, hem, arm, gap])


wool = lambda p, c, n: c * (0.72 + 0.4 * noise(p, 26) + 0.22 * noise(p, 2.5))[:, None] * np.where(np.abs((p[:, 0] * 5.5) % 1 - 0.5) < 0.07, 1.55, 1.0)[:, None]
v = smooth.shell(0.06, vest, "5a2430")
v.mesh("Waistcoat", wool, 0.9)


def breeches(p):
    z = p[..., 2]
    return np.maximum(z - 3.0, 1.35 - z + jag(p, 4) * 1.2)


t = smooth.shell(0.05, breeches, "3d4150")
t.cut(ball((0.86, -0.62, 2.1), (0.2, 0.3, 0.12), rot(0, 20)), 0.03)
t.cut(ball((-0.62, -0.7, 1.85), (0.17, 0.3, 0.09), rot(0, -25)), 0.03)
t.mesh("Breeches", lambda p, c, n: c * (0.7 + 0.35 * noise(p, 24) + 0.3 * noise(p, (3, 3, 1.2)))[:, None], 0.92)

g = Clay((-2.0, -2.3, 0.0), (2.0, 1.6, 5.8), 0.022, "4b2f1f")
strap = smooth.shell(0.12, lambda p: np.abs(p[..., 2] - 2.98) - 0.1, "4b2f1f")
strap.mesh("Belt", lambda p, c, n: c * (0.75 + 0.45 * noise(p, 14))[:, None], 0.55)
m = Clay((-1.4, -1.6, 1.8), (1.4, 0.6, 5.2), 0.016, "c79a45")
m.add(box((0, -0.68, 2.98), (0.17, 0.05, 0.15), 0.03), 0.001).cut(box((0, -0.68, 2.98), (0.1, 0.12, 0.08), 0.02), 0.01)
for z, x in ((3.35, 0.235), (3.62, 0.25), (3.9, 0.34)):
    s, n = smooth.snap((x, -0.9, z))
    m.add(ball(s + n * 0.08, 0.055), 0.001)
m.add(ring((0.62, -0.62, 2.66), 0.17, 0.022, rot(90, 0, 25)), 0.001)
for k, a in enumerate((-22, 4, 28)):
    o = V(0.62 + k * 0.05 - 0.05, -0.66 - 0.02 * k, 2.5)
    e = o + V(math.sin(math.radians(a)) * 0.4, -0.02, -0.42)
    m.add(limb(o, e, 0.026, 0.024), 0.001)
    m.add(ring(o, 0.06, 0.022, rot(90, 0, 10)), 0.001)
    m.add(box(e + V(0.05, 0, 0.05), (0.06, 0.02, 0.05), 0.01), 0.001)
m.mesh("Brass", lambda p, c, n: c * (0.7 + 0.5 * noise(p, 11))[:, None], 0.35, 1.0)

# ---- neckerchief
k = Clay((-1.5, -1.9, 3.7), (1.5, 1.2, 5.6), 0.022, "b5822f")
N = 26
for i in range(N):
    a0, a1 = (2 * math.pi * j / N for j in (i, i + 1))
    P = lambda a: (math.sin(a) * 0.74, -0.28 - math.cos(a) * 0.66, 4.98 - 0.13 * math.cos(a))
    for up, out, r in ((0.09, -0.03, 0.075), (0, 0.03, 0.085), (-0.1, 0.05, 0.07)):  # three folds of cloth
        o = lambda a: V(*P(a)) + V(math.sin(a) * out, -math.cos(a) * out, up + 0.03 * math.sin(a * 5 + up * 40))
        k.add(limb(o(a0), o(a1), r, r), 0.035)
k.add(ball((0, -1.0, 4.82), (0.15, 0.13, 0.13)), 0.05)
for s_, L in ((1, 0.3), (-1, 0.36)):  # two flat, creased ends
    k.add(ball((0.13 * s_, -1.03, 4.78 - L), (0.14, 0.045, L), rot(-6, -17 * s_)), 0.05)
    k.add(limb((0.05 * s_, -1.06, 4.72), (0.17 * s_, -1.1, 4.8 - L * 1.5), 0.03, 0.045), 0.04)
    k.cut(limb((0.17 * s_, -1.12, 4.4), (0.24 * s_, -1.12, 4.78 - L * 2.1), 0.02, 0.05), 0.04)
k.mesh("Neckerchief", lambda p, c, n: c * (0.72 + 0.5 * noise(p, (5, 5, 9)))[:, None], 0.9)

# ---- claws and teeth
h = Clay((-2.1, -2.5, 0.0), (2.1, 0.4, 5.9), 0.019, "e9dcc0")
for p, q, r in FINGERS:
    d = V(*r) - V(*q)
    d /= np.linalg.norm(d)
    a = V(*r) + d * 0.0
    h.add(limb(a, a + d * 0.17 + V(0, -0.03, 0), 0.07, 0.05), 0.02, "3a3134", True)
    h.add(limb(a + d * 0.17 + V(0, -0.03, 0), a + d * 0.34 + V(0, 0.02, 0), 0.05, 0.008), 0.02, "3a3134", True)
for x, y in TOES:
    h.add(limb((x, y - 0.08, 0.17), (x, y - 0.33, 0.04), 0.075, 0.012), 0.02, "3a3134", True)
h.xf = HEAD
for x, y, z, L, r in ((0.13, -1.93, 5.35, 0.27, 0.055), (0.2, -1.76, 5.33, 0.13, 0.042), (0.235, -1.62, 5.33, 0.15, 0.045), (0.26, -1.47, 5.32, 0.12, 0.045), (0.05, -1.99, 5.36, 0.1, 0.035)):
    h.add(limb((x, y, z), (x * 0.98, y - 0.01, z - L * 0.85), r * 0.78, 0.006), 0.01, sym=True)
for x, y, z, L, r in ((0.1, -1.68, 5.12, 0.24, 0.05), (0.17, -1.52, 5.14, 0.11, 0.042), (0.2, -1.38, 5.16, 0.11, 0.042), (0.035, -1.72, 5.12, 0.09, 0.033)):
    h.add(limb((x, y, z), (x * 1.08, y - 0.02, z + L * 0.8), r * 0.78, 0.006), 0.01, sym=True)
h.mesh("Claws", lambda p, c, n: c * (0.6 + 0.35 * noise(p, 9))[:, None], 0.35)

w = Clay((-0.7, -2.6, 5.0), (0.7, -0.9, 6.2), 0.014, SKIN)
w.xf = HEAD
w.add(ball((0, -2.03, 5.57), (0.17, 0.13, 0.12)), 0.01)
w.cut(ball((0.08, -2.13, 5.55), 0.045), 0.02, sym=True)
w.mesh("Nose", None, 0.25)
e = Clay((-0.6, -1.8, 5.3), (0.6, -1.0, 6.1), 0.01, "ffb52e")
e.xf = HEAD
e.add(ball((0.245, -1.235, 5.815), 0.12), 0.001, "ffb52e", True)


def iris(p, c, n):
    p = (p - V(*HEAD[2]) - V(*HEAD[0])) / HEAD[1] + V(*HEAD[0])
    q = p - np.where(p[:, :1] > 0, V(0.25, -1.37, 5.815), V(-0.25, -1.37, 5.815))
    r = np.hypot(q[:, 0], q[:, 2])
    c = rgb("ffe45c") * (1 - np.clip(r / 0.11, 0, 1))[:, None] + rgb("f07a10") * np.clip(r / 0.11, 0, 1)[:, None]
    return np.where((np.hypot(q[:, 0] * 1.25, q[:, 2]) < 0.03)[:, None], rgb("120808"), c)


e.mesh("Eyes", iris, 0.12, 0, 0.35)

# joints and the segments that own the skin around them; +x is the left side
RIG = dict(
    root=(0, 0.02, 2.95),
    joints=dict(Waist=(0, 0.02, 3.2), Neck=(0, -0.35, 5.15), Shoulder=(1.1, 0.06, 4.7), Elbow=EL, Wrist=WR, Hip=HIP, Knee=KN, Ankle=HK),
    own=dict(
        LowerTorso=[((-0.25, 0.05, 2.8), (0.25, 0.05, 2.8), 0.5), ((0, 0.6, 2.8), (0, 1.3, 1.8), 0.3)],
        UpperTorso=[((0, 0, 3.8), (0, 0.1, 4.75), 0.85)],
        Head=[((0, -0.6, 5.55), (0, -1.6, 5.4), 0.5), ((0, -0.4, 5.9), (0, -0.5, 6.4), 0.4)],
        UpperArm=[(SH, EL, 0.42)], LowerArm=[(EL, WR, 0.3)], Hand=[(WR, (1.6, -0.5, 1.5), 0.2)],
        UpperLeg=[(HIP, KN, 0.48)], LowerLeg=[(KN, HK, 0.28)], Foot=[(HK, (0.7, -0.5, 0.15), 0.18)],
    ),
    only=dict(Waistcoat=("UpperTorso",), Neckerchief=("UpperTorso",), Belt=("LowerTorso",), Nose=("Head",), Eyes=("Head",)),
    tris=11000,
)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(OUT, "werewolf.blend")), compress=True)
    shot(os.path.join(OUT, "werewolf"), [(-28, 6), (160, 12), (-22, 4, (0, -0.9, 5.4), 6.5)], (0, -0.2, 3.3), 15.5)
    print("verts", sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH"))
