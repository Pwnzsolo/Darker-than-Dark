"""First-person arms (D-100): hands that grip and hands that are open, bare or in what is worn on them, and forearms in
the sleeves of what is worn on the chest. client/ViewModel puts a hand and a forearm together.

A right hand: the thumb is up (Z), the wrist is behind (+Y), the palm faces +X. What it grips stands upright through the
origin. A forearm runs from the wrist at the origin back to the elbow at +Y. Left hands are mirrored.
"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *

VOX = 0.014
LO, HI = (-1.0, -1.6, -0.95), (1.0, 1.75, 1.05)
Z = (0.36, 0.12, -0.12, -0.345)  # index to little finger
R = (0.135, 0.142, 0.135, 0.118)
WRIST = (-0.06, 1.12, 0.0)


def fist_bones():
    out = []
    for z, r, long in zip(Z, R, (0.97, 1.03, 1.0, 0.92)):
        a, b = (-0.33, -0.12, z), (-0.13 * long, -0.43 * long, z * 1.02)
        c, d = (0.27 * long, -0.31 * long, z * 1.0), (0.36, 0.0, z * 0.96)
        out.append([(a, b, r * 1.08, r), (b, c, r, r * 0.97), (c, d, r * 0.97, r * 0.84)])
    thumb = [((-0.06, 0.66, 0.34), (0.2, 0.34, 0.52), 0.2, 0.165), ((0.2, 0.34, 0.52), (0.33, -0.02, 0.5), 0.16, 0.14), ((0.33, -0.02, 0.5), (0.27, -0.29, 0.43), 0.14, 0.115)]
    return out, thumb


def open_bones():
    out = []
    for z, r, long, up in zip(Z, R, (0.93, 1.02, 0.96, 0.78), (0.1, 0.02, -0.05, -0.14)):
        a = V(-0.2, -0.12, z)
        b = a + V(0.03, -0.46 * long, up * 0.6)
        c = b + V(0.12, -0.3 * long, up * 0.35)
        d = c + V(0.14, -0.2 * long, up * 0.2)
        out.append([(a, b, r * 1.02, r * 0.95), (b, c, r * 0.95, r * 0.88), (c, d, r * 0.88, r * 0.74)])
    thumb = [((-0.02, 0.62, 0.36), (0.16, 0.24, 0.66), 0.2, 0.16), ((0.16, 0.24, 0.66), (0.24, -0.08, 0.84), 0.155, 0.135), ((0.24, -0.08, 0.84), (0.27, -0.32, 0.93), 0.13, 0.105)]
    return out, thumb


def palm(c, fist, g=0.0, k=0.12):
    x = -0.24 if fist else -0.16
    c.add(box((x, 0.26, 0.0), (0.19 + g, 0.44 + g, 0.46 + g), 0.16), k)
    c.add(ball((x + 0.12, 0.5, 0.26), (0.24 + g, 0.36 + g, 0.24 + g)), k)  # ball of the thumb
    c.add(ball((x + 0.12, 0.48, -0.25), (0.2 + g, 0.36 + g, 0.22 + g)), k)
    c.add(limb((x + 0.04, 0.6, 0.0), WRIST, 0.33 + g, 0.27 + g), 0.16)
    c.add(limb(WRIST, (-0.06, 1.55, 0), 0.27 + g, 0.17 + g), 0.05)  # narrower at its end, inside the forearm


def hand(c, fist, g=0.0):
    fingers, thumb = (fist_bones if fist else open_bones)()
    palm(c, fist, g)
    for f in fingers:
        one = Clay(LO, HI, VOX)  # each finger soft in itself, with a crease to the next
        for i, (a, b, r0, r1) in enumerate(f):
            one.add(limb(a, b, r0 + g, r1 + g), 0.035)
        for a, b, r0, r1 in f[1:]:
            one.add(ball(a, r0 * 1.08 + g), 0.05)
        weld(c, one, 0.05)
    one = Clay(LO, HI, VOX)
    for a, b, r0, r1 in thumb:
        one.add(limb(a, b, r0 + g, r1 + g), 0.05)
    weld(c, one, 0.07)
    return fingers, thumb


def weld(c, o, k):
    h = np.clip(0.5 + 0.5 * (c.d - o.d) / k, 0, 1)
    c.d = c.d + (o.d - c.d) * h - k * h * (1 - h)


def clay(colour, fist=None, g=0.0):
    c = Clay(LO, HI, VOX, colour)
    if fist is not None:
        hand(c, fist, g)
    c.d = np.maximum(c.d, c.pts()[..., 1] - 1.42)  # ends inside the sleeve
    return c


def nails(c, fist):
    fingers, thumb = (fist_bones if fist else open_bones)()
    for a, b, r0, r1 in [f[2] for f in fingers] + [thumb[2]]:
        a, b = V(*a), V(*b)
        way = (b - a) / np.linalg.norm(b - a)
        out = np.cross(way, V(0, 0, 1)) if a[2] < 0.42 or not fist else V(0.75, 0, 0.65)
        out = out / np.linalg.norm(out)
        out = out if (out[0] > 0) == fist else -out  # a fist shows them on the palm's side
        at = b - way * 0.03 + out * r1 * 0.8
        c.add(ball(at, (0.055, 0.085, 0.07)), 0.012, "f6d9cc")


SETS = {}


def both(sculpt, name, paint, rough, metal=0.0, part=None):
    """Keep a layer for the right hand and its mirror image for the left."""
    SETS.setdefault("Right" + part, []).append("Right" + part + name)
    SETS.setdefault("Left" + part, []).append("Left" + part + name)
    sculpt.mesh("Right" + part + name, paint, rough, metal)
    # game right is Blender's -X: the hand above is a right one as it stands
    m = Clay.__new__(Clay)
    m.lo, m.v, m.n, m.xf = V(-(sculpt.lo[0] + (sculpt.n[0] - 1) * sculpt.v), sculpt.lo[1], sculpt.lo[2]), sculpt.v, sculpt.n, None
    m.d, m.c = sculpt.d[::-1].copy(), sculpt.c[::-1].copy()
    m.mesh("Left" + part + name, (lambda p, c, n: paint(p * V(-1, 1, 1), c, n * V(-1, 1, 1))) if paint else None, rough, metal)


# ---------------------------------------------------------------- what is on the hands
def bare(fist, part):
    c = clay("e9e2de", fist)
    nails(c, fist)
    fingers, thumb = (fist_bones if fist else open_bones)()
    joints = [V(*f[i][0]) for f in fingers for i in (0, 1)] + [V(*thumb[1][0])]

    def skin(p, col, n):  # nearly white: the game tints it with the player's own skin
        near = np.min([np.linalg.norm(p - j, axis=-1) for j in joints], 0)
        warm = np.clip(1.25 - near / 0.22, 0, 1)[:, None]
        return col * (0.93 + 0.1 * noise(p, 7))[:, None] * (1 - warm * V(0.02, 0.13, 0.13))

    both(c, "Skin", skin, 0.62, part=part)


def wraps(fist, part):
    c = clay("d9ccb0", fist, 0.03)
    P = c.pts()
    # linen wound round the hand: slanting turns, each lying over the last
    turn = (P[..., 1] * 5.2 + P[..., 2] * 1.5 + 0.25 * noise(P, 2)) % 1
    c.d = c.d - 0.032 * turn * (P[..., 1] > -0.2)

    def cloth(p, col, n):
        t = (p[:, 1] * 5.2 + p[:, 2] * 1.5 + 0.25 * noise(p, 2)) % 1
        edge = np.where(p[:, 1] > -0.2, np.clip(t * 7, 0, 1), 1)
        return col * (0.72 + 0.28 * edge)[:, None] * (0.8 + 0.18 * noise(p, 34) + 0.2 * noise(p, 3))[:, None]

    both(c, "Linen", cloth, 0.95, part=part)


def leather(fist, part, name="Leather", colour="7d4e2c", g=0.045):
    c = clay(colour, fist, g)
    fingers, thumb = (fist_bones if fist else open_bones)()
    for f in fingers:  # stitched ridge over each knuckle
        a, b = V(*f[0][0]), V(*f[0][1])
        c.add(ball(a + V(-0.07, -0.03, 0), (0.12, 0.13, 0.1)), 0.05)

    def hide(p, col, n):
        wear = np.clip(noise(p, 4, 3) * 1.6 - 0.5, 0, 1)[:, None]
        return col * (0.72 + 0.3 * noise(p, 16) + 0.22 * noise(p, 3))[:, None] * (1 - wear * 0.25) + wear * V(0.05, 0.03, 0.015)

    both(c, name, hide, 0.6, part=part)


def cuff(part, colour="5c3820"):
    c = Clay(LO, HI, VOX, colour)
    c.add(limb((-0.06, 0.98, 0), (-0.06, 1.42, 0), 0.39, 0.5), 0.02)
    c.d = np.maximum(np.maximum(c.d, 0.98 - c.pts()[..., 1]), c.pts()[..., 1] - 1.44)
    c.add(ring((-0.06, 1.42, 0), 0.49, 0.045, rot(90)), 0.02, "3f2614")
    c.add(ring((-0.06, 1.0, 0), 0.39, 0.035, rot(90)), 0.02, "3f2614")
    both(c, "Cuff", lambda p, col, n: col * (0.72 + 0.4 * noise(p, 9))[:, None], 0.6, part=part)
    b = Clay(LO, HI, 0.012, "d9a548")
    b.add(box((-0.52, 1.2, 0.0), (0.035, 0.1, 0.12), 0.02), 0.01)
    b.cut(box((-0.55, 1.2, 0.0), (0.05, 0.055, 0.07), 0.01), 0.005, "3f2614")
    both(b, "Buckle", None, 0.35, 0.9, part=part)


def gauntlet(fist, part):
    leather(fist, part, "Under", "4a3022", 0.03)
    c = Clay(LO, HI, 0.012, "868e9e")
    fingers, thumb = (fist_bones if fist else open_bones)()

    def lame(a, b, r0, r1, out, w=0.9):
        """A curved plate over one bone: a slice of a shell on its outer side."""
        a, b = V(*a), V(*b)
        way = (b - a) / np.linalg.norm(b - a)
        out = out - way * (out @ way)
        out = out / np.linalg.norm(out)
        f, lo, hi = limb(a, b, r0 + 0.085, r1 + 0.075)
        inner, *_ = limb(a, b, r0 + 0.035, r1 + 0.03)
        cut = lambda p: np.maximum.reduce([f(p), -inner(p), r0 * 0.05 - (p - a - 0 * way) @ out, -((p - a) @ way) - 0.05, (p - b) @ way - 0.02])
        c.add((cut, lo, hi), 0.004)

    for f in fingers:
        for i, (a, b, r0, r1) in enumerate(f):
            mid = (V(*a) + V(*b)) / 2
            out = V(mid[0], mid[1], 0) - V(0.02, -0.02, 0) if fist else V(-1, -0.15, 0)
            lame(a, b, r0, r1, out)
        k = V(*f[0][0])
        c.add(ball(k + V(-0.1, -0.05, 0), (0.115, 0.13, 0.11)), 0.015, "a2aabb")  # knuckle
    for a, b, r0, r1 in thumb[1:]:
        lame(a, b, r0, r1, V(0.55, -0.1, 0.85))
    # the back of the hand: three plates, each over the next
    x = -0.24 if fist else -0.16
    for i in range(3):
        y = 0.12 + i * 0.27
        c.add(box((x - 0.262 + i * 0.012, y, 0.0), (0.085, 0.17, 0.47 - i * 0.045), 0.045, rot(0, 0, 3)), 0.006)
        for z in (-1, 1):
            c.add(ball((x - 0.35 + i * 0.012, y + 0.09, z * (0.36 - i * 0.04)), 0.032), 0.002, "e0b45c")
    # the bell of the cuff, open behind
    bell, lo, hi = limb((-0.06, 0.86, 0), (-0.06, 1.44, 0), 0.36, 0.5)
    hole, *_ = limb((-0.06, 0.8, 0), (-0.06, 1.6, 0), 0.29, 0.47)
    c.add(((lambda p: np.maximum.reduce([bell(p), -hole(p), 0.86 - p[..., 1], p[..., 1] - 1.44])), lo, hi), 0.004)
    c.add(ring((-0.06, 1.42, 0), 0.485, 0.04, rot(90)), 0.01, "e0b45c")
    c.add(ring((-0.06, 0.9, 0), 0.365, 0.035, rot(90)), 0.01, "a2aabb")
    steel = lambda p, col, n: col * (0.72 + 0.2 * noise(p, 5) + 0.14 * noise(p, (30, 5, 30)))[:, None]
    both(c, "Steel", steel, 0.46, 0.85, part=part)


# ---------------------------------------------------------------- sleeves: +Y is towards the elbow
SLO, SHI = (-0.95, -0.35, -0.95), (0.95, 3.1, 0.95)
T = lambda P: np.clip(P[..., 1] / 2.6, 0, 1)
ROUND = lambda P: np.hypot(P[..., 0], P[..., 2])


def sleeve(name, colour, radius, y0, y1, paint, rough, metal=0.0, extra=None, vox=0.016):
    c = Clay(SLO, SHI, vox, colour)
    P = c.pts()
    c.d = np.maximum.reduce([(ROUND(P) - radius(P)) * 0.85, y0 - P[..., 1], P[..., 1] - y1])
    if extra:
        extra(c)
    SETS.setdefault(PART, []).append(PART + name)
    c.mesh(PART + name, paint, rough, metal)


muscle = lambda P: 0.275 - 0.12 * np.clip((0.1 - P[..., 1]) / 0.35, 0, 1) ** 1.5 + 0.17 * np.sin(np.clip(T(P) * 1.15, 0, 1) * math.pi * 0.62) ** 1.4


def forearm(kind):
    global PART
    PART = kind
    weave = lambda p, c, n: c * (0.7 + 0.2 * noise(p, 40) + 0.3 * noise(p, 2.5))[:, None]
    if kind == "Bare":
        # the shirt's sleeve is rolled up under the elbow
        sleeve("Skin", "e9e2de", muscle, -0.3, 2.5, lambda p, c, n: c * (0.93 + 0.09 * noise(p, 6))[:, None], 0.62)
    elif kind == "Rolled":  # goes with Bare: kept apart, because it isn't tinted
        def rolls(c):
            for y in (1.95, 2.12):
                c.add(ring((0, y, 0), 0.47, 0.09, rot(90)), 0.05)
        sleeve("Linen", "d8cdb4", lambda P: muscle(P) + 0.09 + 0.02 * noise(P, 5), 1.95, 3.0, weave, 0.95, extra=rolls)
    elif kind == "Robe":
        fold = lambda P: 0.03 * np.sin(np.arctan2(P[..., 2], P[..., 0]) * 7 + P[..., 1] * 1.5)
        wide = lambda P: 0.44 + 0.16 * (1 - T(P)) ** 2 + fold(P) * (1.3 - T(P))
        def hem(c):
            P = c.pts()
            c.d = np.maximum(c.d, -np.maximum(ROUND(P) - 0.42, P[..., 1] - 0.28))
            band = np.maximum(np.abs(P[..., 1] - 0.0) - 0.1, 0) + np.abs(ROUND(P) - wide(P)) - 0.035
            at = band < c.d
            c.d = np.minimum(c.d, band)
            c.c[at] = rgb("d9a548")
        sleeve("Cloth", "4b5fa8", wide, -0.08, 3.0, weave, 0.92, extra=hem)
    elif kind == "Gambeson":
        quilt = lambda P: 0.055 * np.abs(np.sin(np.arctan2(P[..., 2], P[..., 0]) * 5)) ** 0.5
        def cuffs(c):
            c.add(ring((0, 0.02, 0), 0.36, 0.075, rot(90)), 0.03, "8d3b3a")
            for y in (0.75, 1.5, 2.25):
                c.cut(ring((0, y, 0), 0.52, 0.028, rot(90)), 0.05, "8f7f5c")
        sleeve("Cloth", "cdbb90", lambda P: muscle(P) + 0.07 + quilt(P), 0.0, 3.0, weave, 0.93, extra=cuffs)
    elif kind == "Leather":
        sleeve("Linen", "d8cdb4", lambda P: muscle(P) + 0.07 + 0.05 * noise(P, (6, 2, 6)), 0.05, 3.0, weave, 0.95)
        def laces(c):
            for y in (0.18, 1.72):
                c.add(ring((0, y, 0), 0.375 + 0.05 * y, 0.045, rot(90)), 0.02, "4a2c18")
        sleeve("Bracer", "80502e", lambda P: muscle(P) + 0.125, 0.15, 1.75, lambda p, c, n: c * (0.7 + 0.35 * noise(p, 14) + 0.2 * noise(p, 3))[:, None], 0.6, extra=laces)
        c = Clay(SLO, SHI, 0.012, "e6d6ae")
        for i in range(6):  # laced along the outside
            y = 0.36 + i * 0.22
            r = 0.27 + 0.17 * math.sin(min(y / 2.6 * 1.15, 1) * math.pi * 0.62) ** 1.4 + 0.13
            for s in (-1, 1):
                a, b = 0.16 * s, -0.16 * s
                q = lambda z: (-math.sqrt(max(r * r - z * z, 0)) - 0.005, z)
                c.add(limb((q(a)[0], y, a), (-r - 0.01, y + 0.11, 0), 0.026, 0.026), 0.01)
                c.add(limb((-r - 0.01, y + 0.11, 0), (q(b)[0], y + 0.22, b), 0.026, 0.026), 0.01)
        SETS[PART].append(PART + "Lace")
        c.mesh(PART + "Lace", None, 0.9)
    elif kind == "Mail":
        def rings(P):  # rows of links, every other row half a link on
            a, y = np.arctan2(P[..., 2], P[..., 0]) / (2 * math.pi) * 26, P[..., 1] * 9
            row = np.floor(y)
            u, v = (a + 0.5 * (row % 2)) % 1 - 0.5, y % 1 - 0.5
            return np.clip(1 - np.abs(np.hypot(u, v) - 0.34) / 0.16, 0, 1)
        sleeve("Links", "9aa1ae", lambda P: muscle(P) + 0.08 + 0.018 * rings(P), 0.1, 3.0, lambda p, c, n: c * (0.28 + 0.8 * rings(p) + 0.1 * noise(p, 4))[:, None], 0.42, 0.75, vox=0.013)
        sleeve("Cuff", "6d4427", lambda P: muscle(P) + 0.135, -0.04, 0.2, weave, 0.7)
    elif kind == "Plate":
        def trim(c):
            c.add(ring((0, 0.06, 0), 0.375, 0.045, rot(90)), 0.02, "e0b45c")
            c.add(ring((0, 1.78, 0), 0.55, 0.045, rot(90)), 0.02, "e0b45c")
            c.add(limb((-0.34, 0.1, 0), (-0.53, 1.75, 0), 0.06, 0.07), 0.07)  # a ridge down the outside
            for y in (0.35, 1.45):
                for z in (-1, 1):
                    c.add(ball((-0.2 - 0.07 * y, y, z * (0.3 + 0.09 * y)), 0.04), 0.004, "e0b45c")
        steel = lambda p, c, n: c * (0.72 + 0.2 * noise(p, 5) + 0.14 * noise(p, (30, 5, 30)))[:, None]
        sleeve("Steel", "868e9e", lambda P: muscle(P) + 0.11, 0.05, 1.8, steel, 0.46, 0.85, extra=trim)
        sleeve("Under", "3f3442", lambda P: muscle(P) + 0.05 + 0.02 * np.sin(P[..., 1] * 16), 0.0, 3.0, weave, 0.9)


def make(kind):
    SETS.clear()
    if kind == "sleeves":
        for k in ("Bare", "Rolled", "Robe", "Gambeson", "Leather", "Mail", "Plate"):
            forearm(k)
        tris = 7600
    else:
        for part, fist in (("Fist", True), ("Open", False)):
            if kind == "bare":
                bare(fist, part)
            elif kind == "wraps":
                wraps(fist, part)
            elif kind == "leather":
                leather(fist, part)
                cuff(part)
            else:
                gauntlet(fist, part)
        tris = dict(bare=6400, wraps=6400, leather=7600, plate=11000)[kind]
    rig = dict(solo={k: list(v) for k, v in SETS.items()}, clear={}, tris=tris, weight=dict(Mail=0.5, Plate=1.3), root=(0, 0, 0), joints={}, vox=0.05, size=1024, cage=(0.05, 0.11), uv=45)  # a wider angle folds curled fingers over each other on the texture
    return rig
