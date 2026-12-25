"""The lady of the house: a vampire countess in a high collar, tailcoat bodice and tattered gown."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

SKIN, SHADE, HAIR, WINE, NIGHT, GOLD = "c9bccb", "8d7596", "17121c", "6d1026", "241a30", "c79a45"
reset()
LO, HI = (-2.3, -1.6, -0.05), (2.3, 1.8, 7.3)
S = lambda x, y, z: (x, y, z)

b = Clay(LO, HI, 0.026, SKIN)
b.add(ball((0, 0, 3.45), (0.5, 0.36, 0.4)), 0.1)
b.add(ball((0, 0, 3.95), (0.36, 0.28, 0.5)), 0.2)
b.add(ball((0, 0, 4.6), (0.55, 0.36, 0.52)), 0.25)
b.add(ball((0, 0.02, 4.92), (0.68, 0.27, 0.2)), 0.2)
b.add(limb((0, 0.03, 5.0), (0, -0.04, 5.5), 0.17, 0.15), 0.12)
SH, EL, WR = (0.74, 0.02, 4.88), (1.02, 0.12, 3.95), (1.2, -0.22, 3.12)
b.add(limb(SH, EL, 0.17, 0.13), 0.1, sym=True)
b.add(limb(EL, WR, 0.13, 0.085), 0.05, sym=True)
b.add(ball((1.23, -0.32, 2.94), (0.09, 0.13, 0.17), rot(20)), 0.06, sym=True)
FINGERS = [((1.17, -0.42, 2.86), (1.13, -0.54, 2.64), (1.13, -0.54, 2.42)),
           ((1.24, -0.42, 2.82), (1.23, -0.52, 2.58), (1.23, -0.5, 2.34)),
           ((1.3, -0.35, 2.82), (1.33, -0.42, 2.6), (1.33, -0.39, 2.38)),
           ((1.33, -0.27, 2.84), (1.4, -0.29, 2.66), (1.41, -0.25, 2.48)),
           ((1.14, -0.32, 2.98), (1.02, -0.44, 2.86), (1.0, -0.5, 2.7))]
for p, q, r in FINGERS:
    b.add(limb(p, q, 0.047, 0.04), 0.03, None, True)
    b.add(limb(q, r, 0.041, 0.03), 0.015, None, True)
# ---- face: large eyes, sharp cheekbones, small chin
HEAD = ((0, 0, 5.5), 1.12, (0, 0, -0.02))
b.xf = HEAD
b.add(ball((0, 0.02, 6.0), (0.44, 0.47, 0.5)), 0.08)
b.add(ball((0, -0.17, 5.75), (0.31, 0.3, 0.32)), 0.14)
b.add(ball((0, -0.35, 5.52), (0.12, 0.11, 0.1)), 0.12)
b.add(ball((0.24, -0.28, 5.82), (0.13, 0.12, 0.08), rot(0, -25)), 0.12, sym=True)
b.cut(ball((0.19, -0.5, 5.97), (0.13, 0.1, 0.085), rot(0, -10)), 0.06, SHADE, True)
b.add(limb((0, -0.45, 5.98), (0, -0.55, 5.8), 0.04, 0.05), 0.06)
b.add(ball((0.035, -0.52, 5.785), (0.035, 0.04, 0.028)), 0.03, sym=True)
b.add(limb((0.06, -0.47, 6.07), (0.33, -0.34, 6.17), 0.035, 0.03), 0.05, sym=True)
b.add(ball((0, -0.44, 5.65), (0.12, 0.05, 0.05)), 0.05)
b.add(limb((0.42, 0.02, 5.88), (0.62, 0.16, 6.16), 0.07, 0.012), 0.04, sym=True)  # pointed ears
for s_ in (1, -1):  # heavy upper lids
    b.add(ball((0.19 * s_, -0.375, 6.035), (0.135, 0.105, 0.075), rot(0, -12 * s_)), 0.025, "a48aa8")
b.xf = None


def skin(p, c, n):
    h = p[:, 2]
    c = c * (0.93 + 0.12 * noise(p, 6))[:, None]
    tip = np.clip((2.95 - h) / 0.5, 0, 1) * (np.abs(p[:, 0]) > 0.9)  # fingertips fade to dark
    return c * (1 - tip[:, None] * 0.75) + rgb("2a1c30") * tip[:, None] * 0.75


b.mesh("Skin", skin, 0.5)

# ---- hair: swept back from a widow's peak, white streak, long lock behind
h = Clay((-1.0, -1.0, 4.2), (1.0, 1.4, 7.4), 0.02, HAIR)
h.xf = HEAD
h.add(ball((0, 0.1, 6.1), (0.48, 0.48, 0.48)), 0.05)
h.cut(ball((0.23, -0.45, 5.93), (0.27, 0.32, 0.37), rot(0, 10)), 0.03, sym=True)
h.cut(box((0, -0.2, 5.55), (0.7, 0.42, 0.22), 0.1), 0.05)
for i in range(15):  # combed locks from the hairline over the crown
    a = -1.35 + i * 2.7 / 14
    s_, c_ = math.sin(a), math.cos(a)
    streak = "d8d2de" if i in (4, 10) else HAIR
    r0 = V(s_ * 0.4, -0.34 * c_ + 0.02, 6.24 + 0.1 * c_)
    r1 = V(s_ * 0.45, 0.02, 6.5 + 0.12 * c_ - abs(s_) * 0.15)
    r2 = V(s_ * 0.38, 0.52, 6.38)
    r3 = V(s_ * 0.34, 0.42, 5.72)
    h.add(limb(r0, r1, 0.03, 0.09), 0.02, streak)
    h.add(limb(r1, r2, 0.09, 0.1), 0.02, streak)
    h.add(limb(r2, r3, 0.1, 0.08), 0.02, streak)
h.add(limb((0, -0.44, 6.27), (0, -0.2, 6.5), 0.02, 0.09), 0.03)
for i in range(9):  # coiled bun
    a = i * 0.7
    q = lambda t: (math.cos(t) * 0.2, 0.6 + math.sin(t) * 0.1, 6.5 + math.sin(t) * 0.17)
    h.add(limb(q(a), q(a + 0.7), 0.13, 0.13), 0.02)
h.xf = None
h.mesh("Hair", lambda p, c, n: c * (0.55 + 1.1 * noise(p, (22, 5, 5)))[:, None] + rgb("30223f") * np.clip(n[:, 2:3], 0, 1) * 0.5, 0.38)

# ---- gown: fitted bodice, bell skirt with hanging folds and a torn hem
g = Clay(LO, HI, 0.026, WINE)
g.d = np.maximum(b.d - 0.055, np.maximum.reduce([3.3 - b.pts()[..., 2], b.pts()[..., 2] - 4.98 + np.where(b.pts()[..., 1] < 0, (0.62 - np.abs(b.pts()[..., 0])) * 0.55, 0), np.abs(b.pts()[..., 0]) - 0.72]))


def skirt(p):
    x, y, z = p[..., 0], p[..., 1] - np.clip(3.4 - p[..., 2], 0, 4) * 0.09, p[..., 2]
    a = np.arctan2(x, -y)
    t = np.clip((3.6 - z) / 3.5, 0, 1)
    fold = np.cos(a * 11 + noise(p, 0.7) * 5) * 0.085 * t + np.cos(a * 23 + 1) * 0.025 * t
    R = 0.41 + 0.95 * t**0.72 + fold
    r = np.hypot(x, y * 1.12)
    hem = 0.1 + np.abs(((a * 3.2 + noise(p, 2) * 1.5) % 1) - 0.5) * 0.45
    return np.maximum.reduce([(np.abs(r - R + 0.03) - 0.035) * 0.75, z - 3.6, (hem - z) * 0.8])


g.add((skirt, V(-2, -2, 0), V(2, 2.2, 3.7)), 0.06)
silk = lambda p, c, n: c * (0.55 + 0.5 * noise(p, (3, 3, 0.8)) + 0.25 * noise(p, 30))[:, None] * np.clip(0.35 + p[:, 2] / 2.6, 0.35, 1)[:, None]
g.mesh("Gown", silk, 0.45)
# dark under-skirt so the gown is not hollow
u = Clay(LO, HI, 0.04, "120c18")
u.add((lambda p: skirt(p * V(1.07, 1.07, 1) + V(0, 0, 0.12)), V(-2, -2, 0), V(2, 2.2, 3.6)), 0.001)
u.mesh("Underskirt", None, 0.9)

# ---- coat: sleeves with flared cuffs, tails to the back, tall fanned collar
c = Clay(LO, HI, 0.026, NIGHT)
P = c.pts()
x, y, z = np.abs(P[..., 0]), P[..., 1], P[..., 2]
front = np.where(y < 0.05, 0.3 + np.maximum(z - 4.3, 0) * 0.45 - x, -1)
c.d = np.maximum(b.d - 0.1, np.maximum.reduce([3.25 - z, z - 5.0, front, x - 0.95]))
c.add(ball((0.76, 0.02, 5.0), (0.25, 0.22, 0.17), rot(0, 20)), 0.08, sym=True)
c.add(limb((0.76, 0.02, 4.9), (1.0, 0.12, 3.98), 0.24, 0.19), 0.08, sym=True)
c.add(limb((1.0, 0.12, 3.98), (1.16, -0.14, 3.35), 0.18, 0.22), 0.04, sym=True)
c.add(limb((1.13, -0.09, 3.46), (1.17, -0.16, 3.3), 0.23, 0.27), 0.02, WINE, True)
c.cut(limb((1.16, -0.14, 3.36), (1.23, -0.27, 3.0), 0.17, 0.24), 0.02, WINE, True)


def tails(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    t = np.clip((3.7 - z) / 2.8, 0, 1)
    a = np.arctan2(x, y - 0.05)
    R = 0.47 + 1.12 * t**0.75 + 0.05 * np.cos(a * 9) * t
    r = np.hypot(x, (y - 0.25 * t))
    return np.maximum.reduce([(np.abs(r - R) - 0.04) * 0.75, z - 3.75, (0.75 + np.abs(a) * 0.9 - z) * 0.7, (np.abs(a) - 1.45 + t * 0.35) * r, (0.07 * t - np.abs(x)) * (y > 0)])


c.add((tails, V(-2, -0.3, 0.5), V(2, 2, 3.8)), 0.05)


def collar(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    a = np.abs(np.arctan2(x, y - 0.02))
    t = np.clip((z - 4.9) / 1.35, 0, 1)
    R = 0.36 + 0.5 * t**1.3
    top = 6.15 + 0.32 * np.cos(a * 2.0 - 2.6) + 0.05 * np.cos(a * 14)
    return np.maximum.reduce([np.abs(np.hypot(x, y - 0.02) - R) - 0.032, 4.85 - z, (z - top) * 0.8, (a - 2.25) * 0.4])


c.add((collar, V(-1.1, -0.9, 4.8), V(1.1, 1.0, 6.6)), 0.03)


def cloth(p, col, n):
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    inside = (z > 5.0) & (np.abs(x) < 0.3 + (z - 4.9) * 0.55) & ((n[:, 0] * x + n[:, 1] * y) < 0)  # wine lining inside the collar
    col = np.where(inside[:, None], rgb("8a1530"), col)
    dam = np.abs(np.sin(x * 9 + np.cos(z * 9))) * np.abs(np.cos(z * 7 + np.sin(x * 9)))
    return col * (0.7 + 0.35 * noise(p, 28) + 0.45 * (dam > 0.72))[:, None]


c.mesh("Coat", cloth, 0.7)

# ---- gold: collar piping, buttons, brooch, chain, belt
m = Clay((-1.5, -1.5, 3.0), (1.5, 1.2, 6.7), 0.016, GOLD)
prev = None
for a in np.linspace(-2.2, 2.2, 60):
    top = 6.15 + 0.32 * math.cos(abs(a) * 2.0 - 2.6) + 0.05 * math.cos(a * 14)
    R = 0.36 + 0.5 * min(max((top - 4.9) / 1.35, 0), 1) ** 1.3
    q = V(math.sin(a) * R, math.cos(a) * R + 0.02, top)
    if prev is not None:
        m.add(limb(prev, q, 0.026, 0.026), 0.005)
    prev = q
for zz in (3.55, 3.85, 4.15):
    s_, n_ = c.snap((0.37, -0.5, zz))
    m.add(ball(s_ + n_ * 0.01, 0.045), 0.001, sym=True)
    m.add(limb((-0.33, -0.36, zz), (0.33, -0.36, zz), 0.0, 0.0), 0.001)
for i in range(16):
    t0, t1 = i / 16 * 2 - 1, (i + 1) / 16 * 2 - 1
    f = lambda t: g.snap((0.36 * t, -0.6, 4.86 - 0.38 * (1 - t * t)))[0] + V(0, -0.02, 0)
    m.add(ball(f(t0), 0.024), 0.001)
bp = g.snap((0, -0.6, 4.42))[0]
m.add(ball(bp + V(0, -0.02, 0), (0.115, 0.05, 0.14)), 0.001)
m.mesh("Gold", lambda p, c, n: c * (0.7 + 0.5 * noise(p, 11))[:, None], 0.3, 1.0)
r = Clay((-0.3, -1.0, 4.1), (0.3, 0, 4.7), 0.01, "e0122f")
r.add(ball(bp + V(0, -0.06, 0), (0.07, 0.04, 0.095)), 0.001)
r.mesh("Ruby", None, 0.08, 0, 0.6)

lip = Clay((-0.4, -0.9, 5.3), (0.4, 0, 6.0), 0.008, "8e142b")
lip.xf = HEAD
for s_ in (1, -1):
    lip.add(ball((0.045 * s_, -0.462, 5.676), (0.075, 0.035, 0.02), rot(0, 12 * s_)), 0.015)
lip.add(ball((0, -0.462, 5.643), (0.08, 0.036, 0.022)), 0.008)
lip.mesh("Lips", None, 0.25)

# ---- nails and fangs
t = Clay((-1.6, -0.95, 1.9), (1.6, 0.2, 6.0), 0.012, "3b0f1e")
for p, q, e in FINGERS:
    d = V(*e) - V(*q)
    d /= np.linalg.norm(d)
    t.add(limb(V(*e) - d * 0.03, V(*e) + d * 0.2, 0.03, 0.005), 0.001, "3b0f1e", True)
t.xf = HEAD
t.add(limb((0.055, -0.485, 5.65), (0.05, -0.495, 5.555), 0.018, 0.004), 0.001, "f4ecdc", True)
t.mesh("Nails", None, 0.25)
e = Clay((-0.5, -0.8, 5.6), (0.5, -0.1, 6.4), 0.008, "ffffff")
e.xf = HEAD
e.add(ball((0.185, -0.36, 5.965), 0.105), 0.001, None, True)


def iris(p, c, n):
    p = (p - V(*HEAD[2]) - V(*HEAD[0])) / HEAD[1] + V(*HEAD[0])
    q = p - np.where(p[:, :1] > 0, V(0.18, -0.46, 5.965), V(-0.18, -0.46, 5.965))
    r = np.hypot(q[:, 0], q[:, 2])[:, None]
    c = np.where(r < 0.058, rgb("e81f2c") * (0.45 + r * 9), rgb("f0e2e6"))
    c = np.where(r > 0.05, np.where(r < 0.06, rgb("3a0610"), c), c)
    return np.where(r < 0.022, rgb("0a0204"), c)


e.mesh("Eyes", iris, 0.1, 0, 0.35)
l = Clay((-0.6, -0.9, 5.8), (0.6, 0, 6.6), 0.01, "120a14")
l.xf = HEAD
l.add(limb((0.085, -0.475, 6.0), (0.2, -0.485, 6.045), 0.012, 0.016), 0.01, sym=True)
l.add(limb((0.2, -0.485, 6.045), (0.335, -0.37, 6.04), 0.016, 0.006), 0.01, sym=True)
l.add(limb((0.07, -0.515, 6.1), (0.25, -0.46, 6.2), 0.02, 0.018), 0.01, sym=True)
l.add(limb((0.25, -0.46, 6.2), (0.38, -0.32, 6.2), 0.018, 0.004), 0.01, sym=True)
l.mesh("Lashes", None, 0.6)

RIG = dict(
    root=(0, 0.02, 3.45),
    joints=dict(Waist=(0, 0, 3.75), Neck=(0, 0, 5.2), Shoulder=SH, Elbow=EL, Wrist=WR, Hip=(0.3, 0.05, 3.2), Knee=(0.35, 0.1, 1.7), Ankle=(0.38, 0.15, 0.4)),
    own=dict(
        LowerTorso=[((0, 0.1, 3.1), (0, 0.45, 0.4), 1.1)], UpperTorso=[((0, 0, 4.1), (0, 0.05, 4.8), 0.55)],
        Head=[((0, 0, 5.6), (0, 0.1, 6.5), 0.5)], UpperArm=[(SH, EL, 0.24)], LowerArm=[(EL, WR, 0.22)], Hand=[(WR, (1.24, -0.5, 2.4), 0.12)],
    ),
    only=dict(Hair=("Head",), Eyes=("Head",), Lips=("Head",), Lashes=("Head",), Underskirt=("LowerTorso",), Ruby=("UpperTorso",)),
    tris=11000, face=-0.1,
)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(OUT, "vampire.blend")), compress=True)
    shot(os.path.join(OUT, "vampire"), [(-25, 5), (155, 12), (-20, 3, (0, 0, 5.65), 5.2)], (0, 0, 3.35), 15.5)
    print("verts", sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH"))
    # her portrait for the drawing room
    sc = bpy.context.scene
    bpy.data.objects["cam"].location = (-1.3, -4.6, 5.75)
    from mathutils import Vector
    bpy.data.objects["cam"].rotation_euler = (Vector((0, 0, 5.3)) - Vector((-1.3, -4.6, 5.75))).to_track_quat("-Z", "Y").to_euler()
    sc.render.resolution_x, sc.render.resolution_y = 768, 1024
    sc.render.filepath = os.path.abspath(os.path.join(OUT, "portrait.png"))
    bpy.ops.render.render(write_still=True)
