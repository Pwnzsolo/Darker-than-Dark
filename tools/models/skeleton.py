"""The house guard: a skeleton still wearing its dented breastplate, sash and one pauldron.
`python skeleton.py archer` variant: hooded, with a quiver."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import *


def build(archer=False):
    BONE, OLD, DARK, STEEL, RUST = "e2d5b4", "a8906a", "2a1f1c", "6f7480", "7a4526"
    B = Body(sh=(0.82, 0.04, 4.72), el=(1.02, 0.14, 3.72), wr=(1.12, -0.16, 2.82))
    LO, HI = (-1.9, -1.3, -0.05), (1.9, 1.3, 7.0)
    b = Clay(LO, HI, 0.021, BONE)
    # ---- spine and ribs
    for i in range(12):
        z = 3.2 + i * 0.165
        y = 0.16 + 0.07 * math.sin(i * 0.5)
        b.add(ball((0, y, z), (0.125, 0.11, 0.072)), 0.025)
        b.add(limb((0, y + 0.08, z), (0, y + 0.2, z - 0.05), 0.05, 0.03), 0.03)
    for i in range(7):
        z, w = 4.78 - i * 0.185, (0.38, 0.5, 0.57, 0.6, 0.58, 0.5, 0.4)[i]
        prev = None
        for t in np.linspace(0, 1, 9):
            a = t * 2.75
            q = V(math.sin(a) * w, 0.17 + (math.cos(a) - 1) * 0.25, z - 0.3 * t + 0.08 * math.sin(a))
            if prev is not None and not (i > 4 and t > 0.72):
                b.add(limb(prev, q, 0.055, 0.052), 0.02, None, True)
            prev = q
    b.add(ball((0, -0.35, 4.32), (0.085, 0.05, 0.46)), 0.04)
    b.add(limb((0.08, -0.28, 4.82), (0.74, 0.02, 4.9), 0.055, 0.075), 0.03, None, True)  # collarbone
    b.add(ball((0.5, 0.3, 4.45), (0.26, 0.06, 0.34), rot(0, 12)), 0.05, None, True)  # shoulder blade
    # ---- pelvis
    b.add(ball((0.27, 0.06, 3.1), (0.29, 0.2, 0.26), rot(0, 28)), 0.06, None, True)
    b.cut(ball((0.24, -0.1, 3.14), (0.15, 0.22, 0.13)), 0.05, OLD, True)
    b.add(ball((0, 0.12, 3.05), (0.18, 0.14, 0.24)), 0.06)

    def bone(p, q, r, k1, k2):
        p, q = V(*p), V(*q)
        d = (q - p) / np.linalg.norm(q - p)
        b.add(limb(p, q, r, r * 0.92), 0.02, None, True)
        for e, k, s_ in ((p, k1, 1), (q, k2, -1)):
            b.add(ball(e + d * 0.02 * s_ + V(k * 0.45, 0, 0), k), 0.05, None, True)
            b.add(ball(e + d * 0.02 * s_ - V(k * 0.45, 0, 0), k), 0.05, None, True)

    bone(B.sh, B.el, 0.082, 0.125, 0.1)
    e2 = V(0.055, 0.03, 0)
    b.add(limb(V(*B.el) + e2, V(*B.wr) + e2, 0.06, 0.05), 0.02, None, True)
    b.add(limb(V(*B.el) - e2, V(*B.wr) - e2, 0.055, 0.06), 0.02, None, True)
    bone(B.hip, B.kn, 0.1, 0.13, 0.115)
    b.add(ball((B.kn[0], B.kn[1] - 0.12, B.kn[2] + 0.02), (0.1, 0.07, 0.11)), 0.03, None, True)
    s1 = V(0.06, 0.02, 0)
    b.add(limb(V(*B.kn) - s1, V(*B.an) - s1, 0.09, 0.07), 0.03, None, True)
    b.add(limb(V(*B.kn) + s1, V(*B.an) + s1, 0.045, 0.045), 0.02, None, True)
    B.hand(b, 0.052, 0.085)
    b.add(ball((0.46, 0.16, 0.2), (0.12, 0.17, 0.14)), 0.05, None, True)
    for i in range(4):
        x = 0.35 + i * 0.075
        b.add(limb((x, 0.0, 0.22), (x - 0.02 + i * 0.012, -0.36, 0.11), 0.05, 0.045), 0.02, None, True)
        b.add(limb((x - 0.02 + i * 0.012, -0.36, 0.11), (x - 0.03 + i * 0.02, -0.62 + i * 0.03, 0.07), 0.046, 0.035), 0.012, None, True)
    # ---- skull: big, with a slightly worried brow for charm
    b.add(limb((0, 0.1, 5.0), (0, 0.06, 5.4), 0.1, 0.1), 0.03)
    H = ((0, 0, 5.3), 1.16, (0, 0, 0))
    b.xf = H
    b.add(ball((0, 0.06, 5.95), (0.5, 0.54, 0.47)), 0.05)
    b.add(ball((0, -0.24, 5.68), (0.33, 0.24, 0.27)), 0.1)
    b.add(ball((0.29, -0.24, 5.68), (0.13, 0.18, 0.08), rot(0, 15, 20)), 0.06, None, True)
    b.add(limb((0.09, -0.46, 6.02), (0.37, -0.36, 5.98), 0.06, 0.06), 0.07, None, True)
    b.cut(ball((0.19, -0.48, 5.83), (0.15, 0.2, 0.135), rot(0, 14)), 0.035, DARK, True)
    b.cut(limb((0.03, -0.55, 5.66), (0.0, -0.5, 5.78), 0.045, 0.02), 0.03, DARK, True)
    b.add(box((0, -0.36, 5.47), (0.23, 0.13, 0.09), 0.06), 0.06)
    b.add(limb((0.33, -0.02, 5.5), (0.24, -0.26, 5.25), 0.07, 0.09), 0.05, None, True)  # jaw
    b.add(limb((0.24, -0.27, 5.25), (0, -0.42, 5.2), 0.09, 0.1), 0.05, None, True)
    b.cut(box((0, -0.36, 5.37), (0.21, 0.3, 0.035), 0.02), 0.02, DARK)
    for i in range(6):
        x = -0.17 + i * 0.068
        if archer or i != 4:  # one tooth missing
            b.add(box((x, -0.475 + abs(x) * 0.35, 5.405), (0.027, 0.03, 0.06), 0.015), 0.004, "f0e6c8")
        b.add(box((x, -0.47 + abs(x) * 0.35, 5.325), (0.026, 0.03, 0.045), 0.015), 0.004, "f0e6c8")
    b.cut(ball((0.56, -0.12, 5.98), (0.14, 0.24, 0.2)), 0.12, None, True)  # temples
    b.add(ball((0, 0.3, 6.0), (0.42, 0.4, 0.38)), 0.12)
    pts_ = [tuple(V(x, y, z) + V(0, 0, 0)) for x, y, z in ((0.17, -0.4, 6.22), (0.22, -0.3, 6.32), (0.14, -0.18, 6.39), (0.22, -0.02, 6.41), (0.16, 0.12, 6.41))]
    for p, q in zip(pts_, pts_[1:]):  # a crack in the crown
        b.cut(limb(p, q, 0.035, 0.03), 0.012, DARK)
    b.xf = None

    def bones_(p, c, n):
        g = noise(p, (5, 5, 5)) * 0.5 + noise(p, (26, 26, 9)) * 0.35
        return c * (0.62 + 0.62 * g)[:, None] * np.where(noise(p, 13, 5)[:, None] > 0.8, V(0.8, 0.68, 0.5), V(1, 1, 1))

    b.mesh("Bone", bones_, 0.65)
    glow = Clay((-0.6, -0.7, 5.6), (0.6, 0.2, 6.3), 0.012, "5fe0ff" if archer else "ffb13d")
    glow.xf = H
    glow.add(ball((0.19, -0.37, 5.83), 0.062), 0.001, None, True)
    glow.mesh("Eyes", lambda p, c, n: c * 1.0, 0.3)

    cloth = lambda dark: lambda p, c, n: c * (dark + 0.4 * noise(p, 24) + 0.4 * noise(p, (3, 3, 0.9)))[:, None]
    if not archer:
        # ---- dented breastplate over the ribs
        a = Clay((-1.4, -0.9, 3.2), (1.4, 0.9, 5.4), 0.02, STEEL)
        body = lambda k: ball((0, -0.01, 4.35), (0.8 + k, 0.56 + k, 0.8 + k))
        a.add(body(0), 0.01)
        a.cut(body(-0.06), 0.005, DARK)
        a.cut(box((0, 0, 5.0), (1.5, 1.5, 0.22), 0.02), 0.03), a.cut(box((0, 0, 3.35), (1.5, 1.5, 0.28), 0.02), 0.03)
        a.cut(ball((0.86, 0.02, 4.72), (0.3, 0.34, 0.42)), 0.03, None, True)
        a.cut(ball((0, -0.45, 4.95), (0.34, 0.4, 0.3)), 0.03)
        a.cut(ball((-0.3, -0.62, 4.1), (0.2, 0.13, 0.22)), 0.06)  # the dent
        a.add(limb((0, -0.5, 4.62), (0, -0.44, 3.75), 0.045, 0.03), 0.05)
        for z in (3.68, 4.72):
            for x in (0.25, 0.5):
                yy = -0.56 * math.sqrt(max(1 - (x / 0.76) ** 2 - ((z - 4.35) / 0.78) ** 2, 0)) + 0.01
                a.add(ball((x, yy, z), 0.032), 0.004, "b89a5a", True)
        # one pauldron, three plates
        for i in range(3):
            a.add(ball((0.88 + i * 0.05, 0.04, 4.86 - i * 0.17), (0.36 - i * 0.03, 0.37 - i * 0.03, 0.2), rot(0, 28)), 0.004)
        a.cut(ball((0.86, 0.04, 4.6), (0.27, 0.27, 0.27)), 0.01, DARK)

        def steel(p, c, n):
            r = np.clip(noise(p, 5, 3) * 1.5 - 0.62, 0, 1)[:, None]
            c = c * (0.65 + 0.5 * noise(p, (3, 3, 30)))[:, None]
            return c * (1 - r) + rgb(RUST) * (0.6 + noise(p, 20))[:, None] * r

        a.mesh("Armour", steel, 0.42, 0.75)
    # ---- ragged sash and loincloth
    s = Clay((-1.0, -0.8, 1.5), (1.0, 0.9, 3.6), 0.02, "7a1f2c" if not archer else "31502f")
    s.add(ring((0, 0.05, 3.22), 0.42, 0.11), 0.03).add(ring((0, 0.05, 3.3), 0.4, 0.08), 0.03)

    def rag(front):
        def f(p):
            x, y, z = p[..., 0], p[..., 1], p[..., 2]
            t = np.clip((3.3 - z) / 1.5, 0, 1)
            yy = (-0.42 - 0.16 * t if front else 0.5 + 0.2 * t) + 0.05 * np.sin(x * 14 + z * 2) * t
            hem = 1.85 + np.abs(((x * 3.3 + 0.3) % 1) - 0.5) * 0.5
            return np.maximum.reduce([np.abs(y - yy) - 0.035, np.abs(x) - 0.27 - 0.06 * t, z - 3.3, (hem - z) * 0.8])
        return f, V(-0.5, -0.8, 1.7), V(0.5, 0.9, 3.35)

    s.add(rag(True), 0.04), s.add(rag(False), 0.04)
    s.mesh("Sash", cloth(0.4), 0.9)
    if archer:
        # ---- hood, mantle and quiver
        h = Clay((-1.4, -1.2, 4.0), (1.4, 1.3, 7.3), 0.022, "3f6238")
        h.xf = H
        h.add(ball((0, 0.12, 5.95), (0.62, 0.64, 0.6)), 0.05).add(limb((0, 0.4, 6.2), (0, 0.85, 6.15), 0.4, 0.1), 0.2)
        h.cut(ball((0, 0.05, 5.9), (0.53, 0.58, 0.53)), 0.02, "1a2418")
        h.cut(limb((0, -0.3, 5.78), (0, -1.0, 5.72), 0.41, 0.46), 0.06, "1a2418")
        h.cut(box((0, -0.3, 5.1), (0.8, 0.7, 0.28), 0.1), 0.05)
        h.xf = None

        def mantle(p):
            x, y, z = p[..., 0], p[..., 1] - 0.05, p[..., 2]
            a_ = np.arctan2(x, y)
            t = np.clip((5.35 - z) / 1.0, 0, 1)
            R = 0.36 + 0.72 * t**0.7 + 0.04 * np.cos(a_ * 9) * t
            hem = 4.32 + np.abs(((a_ * 2.4) % 1) - 0.5) * 0.4
            return np.maximum.reduce([np.abs(np.hypot(x * 0.86, y * 1.2) - R) - 0.045, z - 5.35, (hem - z) * 0.8]) * 0.85

        h.add((mantle, V(-1.4, -1.1, 4.2), V(1.4, 1.2, 5.4)), 0.06)
        h.mesh("Hood", cloth(0.45), 0.92)
        q = Clay((-1.0, 0.2, 3.3), (1.1, 1.4, 6.3), 0.02, "5b3a22")
        a0, a1 = V(-0.35, 0.72, 3.65), V(0.42, 0.78, 5.35)
        d = (a1 - a0) / np.linalg.norm(a1 - a0)
        q.add(limb(a0, a1, 0.18, 0.22), 0.01), q.cut(limb(a1 - d * 0.1, a1 + d * 0.4, 0.16, 0.16), 0.01, "1b100a")
        for t in (0.08, 0.5, 0.95):
            c_ = a0 + (a1 - a0) * t
            q.add(limb(c_ - d * 0.04, c_ + d * 0.04, 0.215 + t * 0.03, 0.215 + t * 0.03), 0.01, "8a6236")
        q.mesh("Quiver", cloth(0.55), 0.7)
        r = Clay((-0.4, 0.3, 4.9), (1.3, 1.4, 6.6), 0.014, "c9a56a")
        for i, (ox, oy) in enumerate(((0.07, 0.03), (-0.07, 0.06), (0.02, -0.08), (-0.05, -0.04))):
            o = V(ox, oy, 0)
            e = a1 + o + d * (0.62 + 0.07 * i)
            r.add(limb(a1 + o - d * 0.2, e, 0.018, 0.018), 0.001)
            for ang in (0, 2.1, 4.2):
                w = V(math.cos(ang), math.sin(ang), 0) * 0.075
                r.add(limb(e - d * 0.26 + w * 0.9, e - d * 0.05 + w, 0.02, 0.014), 0.03, "d9d2c0" if i % 2 else "a8322e")
        r.mesh("Arrows", None, 0.8)
    pins = dict(Armour=("UpperTorso", "UpperArm"), Sash=("LowerTorso",), Eyes=("Head",), Quiver=("UpperTorso",), Arrows=("UpperTorso",))
    return B.rig(head=(0, 0, 5.9), only=pins, tris=9500, face=-0.2)
