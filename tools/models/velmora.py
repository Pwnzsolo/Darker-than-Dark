"""Countess Velmora, mistress of the mansion: bat wings, a crown of gold thorns, a masquerade mask and claws of blood."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import eyes

SKIN, SHADE, HAIR, WINE, NIGHT, GOLD = "d8cfe2", "8d7596", "cfcadb", "8e1230", "1f1729", "d2a24a"
rng = np.random.default_rng(5)
LO, HI = (-2.5, -1.9, -0.05), (2.5, 2.2, 7.6)

b = Clay(LO, HI, 0.028, SKIN)
b.add(ball((0, 0, 3.45), (0.5, 0.36, 0.4)), 0.1)
b.add(ball((0, 0, 3.95), (0.34, 0.27, 0.5)), 0.2)
b.add(ball((0, 0, 4.6), (0.56, 0.36, 0.52)), 0.25)
b.add(ball((0, 0.02, 4.94), (0.72, 0.27, 0.2)), 0.2)
b.add(limb((0, 0.03, 5.0), (0, -0.04, 5.55), 0.165, 0.145), 0.12)
SH, EL, WR = (0.78, 0.02, 4.9), (1.24, 0.16, 4.05), (1.6, -0.3, 3.3)
b.add(limb(SH, EL, 0.17, 0.13), 0.1, sym=True)
b.add(limb(EL, WR, 0.13, 0.085), 0.05, sym=True)
b.add(ball((1.66, -0.42, 3.14), (0.1, 0.14, 0.18), rot(25)), 0.06, sym=True)
FINGERS = [((1.58, -0.54, 3.06), (1.5, -0.74, 2.84), (1.5, -0.76, 2.56)),
           ((1.67, -0.55, 3.02), (1.66, -0.74, 2.76), (1.67, -0.74, 2.46)),
           ((1.75, -0.47, 3.02), (1.82, -0.61, 2.78), (1.84, -0.6, 2.5)),
           ((1.8, -0.37, 3.05), (1.94, -0.43, 2.86), (1.98, -0.41, 2.62)),
           ((1.54, -0.42, 3.18), (1.36, -0.6, 3.06), (1.31, -0.7, 2.86))]
for p, q, r in FINGERS:
    b.add(limb(p, q, 0.052, 0.045), 0.03, None, True)
    b.add(limb(q, r, 0.046, 0.034), 0.015, None, True)
# ---- face: long, sharp and cold
HEAD = ((0, 0, 5.5), 1.14, (0, 0, 0.02))
b.xf = HEAD
b.add(ball((0, 0.02, 6.0), (0.43, 0.47, 0.5)), 0.08)
b.add(ball((0, -0.17, 5.72), (0.29, 0.3, 0.34)), 0.14)
b.add(ball((0, -0.36, 5.46), (0.1, 0.1, 0.1)), 0.12)
b.add(ball((0.25, -0.28, 5.8), (0.13, 0.12, 0.07), rot(0, -30)), 0.1, sym=True)
b.cut(ball((0.19, -0.5, 5.97), (0.13, 0.1, 0.085), rot(0, -14)), 0.06, SHADE, True)
b.add(limb((0, -0.45, 5.98), (0, -0.56, 5.77), 0.036, 0.046), 0.06)
b.add(ball((0, -0.44, 5.62), (0.12, 0.05, 0.05)), 0.05)
b.add(limb((0.42, 0.02, 5.88), (0.74, 0.2, 6.24), 0.075, 0.012), 0.04, sym=True)
b.xf = None


def skin(p, c, n):
    c = c * (0.93 + 0.12 * noise(p, 6))[:, None]
    t = np.clip((3.95 - p[:, 2]) / 0.9, 0, 1) * (np.abs(p[:, 0]) > 1.1)  # forearms sink into blood-black
    c = c * (1 - t[:, None] * 0.9) + rgb("2a0814") * t[:, None] * 0.9
    vein = np.abs(noise(p, (5, 5, 2.4), 9) - 0.5) < 0.02
    return np.where((vein & (t > 0.1) & (t < 0.8))[:, None], rgb("a3122e"), c)


b.mesh("Skin", skin, 0.45)

# ---- hair: silver, swept back, falling in long waves to the hips
h = Clay((-1.2, -1.0, 3.2), (1.2, 1.7, 7.5), 0.022, HAIR)
h.xf = HEAD
h.add(ball((0, 0.1, 6.1), (0.475, 0.48, 0.48)), 0.05)
h.cut(ball((0.23, -0.45, 5.93), (0.27, 0.32, 0.37), rot(0, 10)), 0.03, sym=True)
h.cut(box((0, -0.2, 5.55), (0.7, 0.42, 0.22), 0.1), 0.05)
for i in range(17):
    a = -1.4 + i * 2.8 / 16
    s_, c_ = math.sin(a), math.cos(a)
    lock = "4a3d5e" if i in (3, 8, 13) else HAIR
    pts = [V(s_ * 0.4, -0.34 * c_ + 0.02, 6.24 + 0.1 * c_), V(s_ * 0.46, 0.02, 6.5 + 0.1 * c_ - abs(s_) * 0.15), V(s_ * 0.42, 0.5, 6.25)]
    sway = rng.uniform(-0.05, 0.05)
    for k in range(1, 7):  # waves down the back
        pts.append(V(s_ * (0.44 + 0.05 * k) + sway + 0.07 * math.sin(k * 1.7 + i), 0.55 + 0.05 * k + 0.05 * math.cos(k * 1.9 + i), 6.25 - 0.38 * k))
    n = len(pts) - 1 - (i % 3 == 0)
    for k in range(n):
        r0, r1 = (0.03, 0.09) if k == 0 else (0.1 - 0.008 * k, 0.1 - 0.008 * (k + 1))
        h.add(limb(pts[k], pts[k + 1], r0, r1 if k < n - 1 else 0.01), 0.022, lock)
h.xf = None
h.mesh("Hair", lambda p, c, n: c * (0.5 + 1.0 * noise(p, (24, 6, 3)))[:, None], 0.32)


# ---- gown: a crimson under-gown, and over it black panels cut like folded wings, open at the front
def bell(p, grow, folds, deep):
    x, y, z = p[..., 0], p[..., 1] - np.clip(3.4 - p[..., 2], 0, 4) * 0.12, p[..., 2]
    a = np.arctan2(x, -y)
    t = np.clip((3.65 - z) / 3.55, 0, 1)
    R = 0.4 + (1.02 + grow) * t**0.8 + np.cos(a * folds + noise(p, 0.6) * 4) * deep * t + np.cos(a * 23 + 1) * 0.02 * t
    return np.hypot(x, y * 1.1) - R, a, t, z


def under(p):
    r, a, t, z = bell(p, 0.0, 12, 0.08)
    hem = 0.07 + np.abs(((a * 3.2 + noise(p, 2) * 1.5) % 1) - 0.5) * 0.25
    return np.maximum.reduce([(r - 0.035) * 0.75, z - 3.6, (hem - z) * 0.8])


def over(p):
    r, a, t, z = bell(p, 0.2, 7, 0.05)
    u = (np.abs(a) / math.pi * 5.0 + 0.5) % 1  # each panel ends in a point, scalloped like a wing
    hem = 0.12 + 1.25 * (4 * (u - 0.5) ** 2) ** 0.8 * (0.45 + 0.55 * np.cos(a) ** 2)
    gap = 0.16 + 0.62 * t**0.7 - np.abs(a)
    ribs = 0.035 * np.exp(-(((u - 0.5) * 9) ** 2))
    return np.maximum.reduce([(r - 0.085 - ribs) * 0.7, z - 3.7, (hem - z) * 0.55, gap * 0.45])


g = Clay(LO, HI, 0.028, WINE)
P = b.pts()
g.d = np.maximum(b.d - 0.055, np.maximum.reduce([3.3 - P[..., 2], P[..., 2] - 4.98 + np.where(P[..., 1] < 0, (0.62 - np.abs(P[..., 0])) * 0.6, 0), np.abs(P[..., 0]) - 0.72]))
g.add((under, V(-2, -2, 0), V(2, 2.2, 3.7)), 0.06)
silk = lambda p, c, n: c * (0.5 + 0.55 * noise(p, (3, 3, 0.8)) + 0.25 * noise(p, 30))[:, None] * np.clip(0.4 + p[:, 2] / 2.8, 0.4, 1)[:, None]
g.mesh("Gown", silk, 0.4)
u_ = Clay(LO, HI, 0.045, "120c18")
def inside(p):
    r, a, t, z = bell(p, 0.0, 12, 0.08)
    return np.maximum.reduce([(r + 0.05) * 0.75, z - 3.5, 0.3 - z])


u_.add((inside, V(-2, -2, 0), V(2, 2.2, 3.6)), 0.001)  # solid, so nobody sees into an empty gown
u_.mesh("Underskirt", None, 0.9)
c = Clay(LO, HI, 0.028, NIGHT)
x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
front = np.where(y < 0.05, 0.16 + np.maximum(z - 4.0, 0) * 0.5 + np.maximum(3.9 - z, 0) * 0.35 - x, -1)
c.d = np.maximum(b.d - 0.1, np.maximum.reduce([3.25 - z, z - 4.9, front, x - 0.7]))
c.add((over, V(-2.3, -2.2, 0), V(2.3, 2.3, 3.8)), 0.05)
for s_ in (1, -1):  # shoulders of folded bat wings, three points each
    for k, (dx, dz) in enumerate(((0.5, 0.5), (0.62, 0.22), (0.6, -0.08))):
        o = V(0.78 * s_, 0.05, 4.98 - 0.05 * k)
        c.add(limb(o, o + V(dx * s_, 0.12, dz), 0.2 - 0.03 * k, 0.012), 0.05)


def collar(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    a = np.abs(np.arctan2(x, y - 0.02))
    t = np.clip((z - 4.9) / 1.3, 0, 1)
    R = 0.36 + 0.62 * t**1.2
    top = 5.35 + 0.75 * np.abs(np.cos(a * 2.6)) ** 1.6 * np.clip(a * 1.6 - 0.5, 0, 1)  # low behind, under the hair
    return np.maximum.reduce([np.abs(np.hypot(x, y - 0.02) - R) - 0.05, 4.8 - z, (z - top) * 0.5, (a - 2.1) * 0.4])


c.add((collar, V(-1.1, -0.9, 4.7), V(1.1, 1.2, 6.4)), 0.03)


def cloth(p, col, n):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    inside = (n[:, 0] * x + n[:, 1] * (y - 0.1)) < 0
    col = np.where((inside & ((z > 5.0) | (z < 3.4)))[:, None], rgb("7a1029"), col)
    dam = np.abs(np.sin(x * 9 + np.cos(z * 9))) * np.abs(np.cos(z * 7 + np.sin(x * 9)))
    return col * (0.7 + 0.35 * noise(p, 28) + 0.55 * (dam > 0.72))[:, None]


c.mesh("Coat", cloth, 0.6)

# ---- wings: long finger bones with a membrane stretched between them
W0, W1 = V(0.24, 0.42, 4.75), V(1.75, 0.95, 6.75)
TIPS = [V(4.35, 1.15, 7.05), V(4.25, 1.35, 5.2), V(3.45, 1.4, 3.55), V(2.2, 1.25, 2.7)]
ROOT = V(0.3, 0.45, 3.75)
deepY = lambda x, z: 0.32 + 0.33 * x - 0.03 * x * x + 0.05 * np.abs(z - 5)
rim = [W0, W0 * 0.45 + W1 * 0.55 + V(0, 0, 0.1), W1]
ends = [W1] + TIPS + [ROOT]
for i in range(1, len(ends) - 1):
    q0, q1 = ends[i], ends[i + 1]
    rim.append(q0)
    for t in np.linspace(0, 1, 8)[1:-1]:  # the edge hangs in towards the wrist
        m_ = q0 * (1 - t) + q1 * t
        rim.append(m_ + (W1 * 0.6 + W0 * 0.4 - m_) * 0.27 * math.sin(math.pi * t))
rim.append(ROOT)
RIM = [(float(q[0]), float(q[2])) for q in rim]


def membrane(p):
    X, Y, Z = np.abs(p[..., 0]), p[..., 1], p[..., 2]
    d, sign = np.full(X.shape, 1e9, np.float32), np.ones(X.shape, np.float32)
    for (ax, az), (bx, bz) in zip(RIM, RIM[1:] + RIM[:1]):
        ex, ez, wx, wz = bx - ax, bz - az, X - ax, Z - az
        t = np.clip((wx * ex + wz * ez) / (ex * ex + ez * ez), 0, 1)
        d = np.minimum(d, (wx - ex * t) ** 2 + (wz - ez * t) ** 2)
        c1, c2, c3 = Z >= az, Z < bz, ex * wz > ez * wx
        sign = np.where((c1 & c2 & c3) | (~c1 & ~c2 & ~c3), -sign, sign)
    return np.maximum(sign * np.sqrt(d), (np.abs(Y - deepY(X, Z)) - 0.04) * 0.9)


w = Clay((-4.6, 0.1, 2.4), (4.6, 1.9, 7.9), 0.034, "5c1026")
w.add((membrane, V(-4.5, 0.1, 2.4), V(4.5, 1.9, 7.5)), 0.01)
on = lambda q: V(q[0], deepY(q[0], q[2]), q[2])
BONE = "2a1c30"
w.add(limb(on(W0), on(rim[1]), 0.15, 0.11), 0.05, BONE, True)
w.add(limb(on(rim[1]), on(W1), 0.12, 0.1), 0.05, BONE, True)
for tip in TIPS:
    mid = (W1 + tip) / 2 + (V(0.12, 0, 0.18) if tip[2] > 5 else V(0.18, 0, 0.1))
    w.add(limb(on(W1), on(mid), 0.09, 0.065), 0.04, BONE, True)
    w.add(limb(on(mid), on(tip), 0.065, 0.02), 0.03, BONE, True)
w.add(limb(on(W1), on(W1) + V(-0.12, -0.1, 0.62), 0.1, 0.01), 0.03, "e8dcc6", True)  # thumb claw


def wing(p, col, n):
    web = np.linalg.norm(col - rgb("5c1026"), axis=1) < 0.03
    X, Z = np.abs(p[:, 0]), p[:, 2]
    far = np.clip(np.hypot(X - 0.3, Z - 4.7) / 4.2, 0, 1)[:, None]
    skin_ = rgb("3a0d22") * (1 - far) + rgb("b01c3a") * far
    vein = np.abs(noise(np.stack([X, p[:, 1], Z], 1), 2.6, 3) - 0.5) < 0.018
    skin_ = np.where(vein[:, None], rgb("2a0814"), skin_)
    return np.where(web[:, None], skin_, col) * (0.65 + 0.5 * noise(p, 7))[:, None]


w.mesh("Wings", wing, 0.5)

# ---- gold: crown of thorns, mask, brooch, corset ribs, chains on the skirt
m = Clay((-1.9, -1.6, 2.2), (1.9, 1.4, 7.6), 0.017, GOLD)
m.xf = HEAD
for i in range(40):
    a0, a1 = i * math.pi / 20, (i + 1) * math.pi / 20
    q = lambda a: (math.sin(a) * 0.47, 0.07 - math.cos(a) * 0.49, 6.33 + 0.05 * math.cos(a) + 0.02 * math.sin(a * 10))
    m.add(limb(q(a0), q(a1), 0.035, 0.035), 0.01)
SPIKES = []
for i in range(9):
    a = (i - 4) * 0.42
    up = 0.62 - 0.1 * abs(i - 4) if i % 2 == 0 else 0.3 - 0.03 * abs(i - 4)
    q = V(math.sin(a) * 0.47, 0.07 - math.cos(a) * 0.49, 6.36)
    top = q + V(math.sin(a) * 0.16, -math.cos(a) * 0.1, up)
    m.add(limb(q, top, 0.05, 0.008), 0.02)
    if i % 2 == 0:
        SPIKES.append(q + V(math.sin(a) * 0.05, -0.04 * math.cos(a) - 0.02, 0.1))
        for s_ in (1, -1):  # little thorns
            t0 = q + (top - q) * 0.4
            m.add(limb(t0, t0 + V(math.cos(a) * 0.1 * s_, math.sin(a) * 0.1 * s_, 0.1), 0.022, 0.004), 0.01)
# mask: a second skin over the eyes that flares into wings at the temples
face = Clay((-0.9, -0.95, 5.6), (0.9, 0.1, 6.6), 0.017, GOLD)
face.xf = HEAD
q = face.pts()
fx, fz = np.abs(q[..., 0]) / HEAD[1], (q[..., 2] - 0.02 - 5.5) / HEAD[1] + 5.5
low, high = 5.87 - 0.05 * np.cos(fx * 11) + 0.05 * fx, 6.12 + 0.35 * fx
hole = 1 - np.maximum(np.hypot((fx - 0.19) / 0.125, (fz - 5.95 - 0.3 * (fx - 0.19)) / 0.07), 1 + (fz - 5.985 - 0.5 * (fx - 0.19)) * 9)  # almond, slanting up
face.d = np.maximum.reduce([low - fz, fz - high, hole * 0.08, q[..., 1] + 0.12])
i_ = np.clip(np.rint((q - b.lo) / b.v).astype(int), 0, b.n - 1)
face.d = np.maximum(face.d, np.abs(b.d[i_[..., 0], i_[..., 1], i_[..., 2]] - 0.02) - 0.03).astype(np.float32)
face.add(limb((0.4, -0.3, 6.12), (0.72, -0.12, 6.5), 0.05, 0.008), 0.03, sym=True)
face.add(limb((0.41, -0.27, 6.03), (0.74, -0.06, 6.27), 0.045, 0.008), 0.03, sym=True)
face.mesh("Mask", lambda p, c, n: np.where((np.abs(np.sin(p[:, 0] * 16) * np.cos(p[:, 2] * 18)) > 0.8)[:, None], rgb("6a1226"), c * (0.75 + 0.45 * noise(p, 14))[:, None]), 0.25, 1.0)
m.xf = None
for k, zz in enumerate((3.55, 3.78, 4.01, 4.24)):  # corset: golden ribs
    for i in range(8):
        f = lambda t: g.snap(((0.34 + 0.03 * k) * t, -0.6, zz - 0.13 * (1 - abs(t))))[0]
        m.add(limb(f(-1 + i / 4), f(-1 + (i + 1) / 4), 0.026, 0.026), 0.012)
for s_ in (1, -1):  # chains swinging from the belt
    for j in range(3):
        for i in range(12):
            t0, t1 = i / 12, (i + 1) / 12
            f = lambda t: V(s_ * (0.22 + (0.42 + 0.14 * j) * t), -0.62 - 0.12 * j - 0.28 * math.sin(math.pi * t) * 0.6 + 0.3 * t, 3.42 - (0.35 + 0.33 * j) * math.sin(math.pi * t * 0.9))
            m.add(limb(f(t0), f(t1), 0.036 + 0.012 * (i % 2), 0.036), 0.003)
bp = g.snap((0, -0.6, 4.5))[0]
m.add(ball(bp + V(0, -0.02, 0), (0.14, 0.05, 0.17)), 0.001)
for s_ in (1, -1):  # the brooch is a bat
    m.add(limb(bp + V(0.1 * s_, -0.02, 0.03), bp + V(0.42 * s_, 0.03, 0.2), 0.05, 0.01), 0.02)
    m.add(limb(bp + V(0.1 * s_, -0.02, -0.02), bp + V(0.36 * s_, 0.03, 0.03), 0.045, 0.01), 0.02)
m.mesh("Gold", lambda p, c, n: c * (0.7 + 0.5 * noise(p, 11))[:, None], 0.28, 1.0)
r = Clay((-0.9, -1.3, 4.1), (0.9, 0.7, 7.3), 0.013, "ff1a3c")
r.add(ball(bp + V(0, -0.065, 0), (0.085, 0.04, 0.115)), 0.001)
r.xf = HEAD
for q in SPIKES:
    r.add(ball(q, (0.055, 0.045, 0.075)), 0.001)
r.mesh("Ruby", None, 0.08, 0, 1.2)

lip = Clay((-0.4, -0.9, 5.2), (0.4, 0, 6.0), 0.008, "9a0f2b")
lip.xf = HEAD
for s_ in (1, -1):
    lip.add(ball((0.045 * s_, -0.462, 5.646), (0.075, 0.035, 0.02), rot(0, 14 * s_)), 0.015)
lip.add(ball((0, -0.462, 5.613), (0.08, 0.036, 0.022)), 0.008)
lip.mesh("Lips", None, 0.2)

# ---- claws of set blood, and fangs
t = Clay((-2.4, -1.4, 1.6), (2.4, 0.2, 6.2), 0.015, "c3122f")
for p, q, e in FINGERS:
    d = V(*e) - V(*q)
    d /= np.linalg.norm(d)
    e = V(*e)
    t.add(limb(e - d * 0.08, e + d * 0.3 + V(0, 0.02, 0), 0.05, 0.035), 0.01, None, True)
    t.add(limb(e + d * 0.3 + V(0, 0.02, 0), e + d * 0.68 + V(0, 0.12, 0), 0.035, 0.004), 0.01, None, True)
t.xf = HEAD
t.add(limb((0.055, -0.485, 5.62), (0.05, -0.495, 5.505), 0.02, 0.004), 0.001, "f4ecdc", True)
t.mesh("Claws", lambda p, c, n: np.where((p[:, 2] > 5)[:, None], c, c * (0.45 + 0.9 * np.clip((2.9 - p[:, 2]) * 1.2, 0, 1))[:, None]), 0.12, 0, 0.3)
eyes("Eyes", (0.185, -0.345, 5.955), 0.105, "ff6a4a", "d8001c", "2a0610", 0.22, xf=HEAD)

BODY = ("Head", "UpperTorso", "LowerTorso", "UpperArm", "LowerArm", "Hand")  # nothing but the wings themselves flaps
RIG = dict(
    root=(0, 0.02, 3.45),
    joints=dict(Waist=(0, 0, 3.75), Neck=(0, 0, 5.2), Shoulder=SH, Elbow=EL, Wrist=WR, Hip=(0.3, 0.05, 3.2), Knee=(0.35, 0.1, 1.7), Ankle=(0.38, 0.15, 0.4), Wing=tuple(map(float, W0))),
    own=dict(
        LowerTorso=[((0, 0.1, 3.1), (0, 0.45, 0.4), 1.1)], UpperTorso=[((0, 0, 4.1), (0, 0.05, 4.8), 0.55)],
        Head=[((0, 0, 5.6), (0, 0.1, 6.6), 0.5), ((0, 0.6, 5.8), (0, 0.9, 4.3), 0.4)], UpperArm=[(SH, EL, 0.24)], LowerArm=[(EL, WR, 0.2)], Hand=[(WR, (1.68, -0.68, 2.3), 0.16)],
        Wing=[(tuple(map(float, W1)), tuple(map(float, TIPS[2])), 1.4)],
    ),
    only=dict(Hair=("Head",), Eyes=("Head",), Lips=("Head",), Mask=("Head",), Underskirt=("LowerTorso",), Wings=("Wing",), Skin=BODY, Coat=BODY, Gold=BODY),
    tris=24000, size=2048, vox=0.027, face_vox=0.016, weight=dict(LowerTorso=0.62, UpperTorso=1.7, Wing=0.45, Hand=1.3), pad=dict(Head=1.9, UpperTorso=1.5, LowerTorso=1.5, Wing=1.9), face=-0.1,
)
VIEWS = dict(views=[(-22, 4), (155, 12), (-16, 2, (0, 0, 5.75), 5.6)], look=(0, 0, 3.8), dist=20, size=(640, 640))
