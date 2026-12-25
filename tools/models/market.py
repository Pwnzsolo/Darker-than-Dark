"""The village's square: stalls and goods, fountain, trees and street furniture, and the Cursed Mansion's front."""
import town
from town import *

rng = np.random.default_rng(91)


# ---------------------------------------------------------------- patterns that tile
def cobbles(n=1024):
    """Rounded street stones in many warm greys."""
    x, y = grid2(n, n)
    wx, wy = x + 0.012 * (pn(x, y, 9, 41) - 0.5), y + 0.012 * (pn(x, y, 9, 42) - 0.5)
    r = np.random.default_rng(12)
    N = 7
    P = [((i + 0.5 * (j % 2) + 0.5 + r.uniform(-0.2, 0.2)) / N, (j + 0.5 + r.uniform(-0.2, 0.2)) / (N + 1), r.uniform(0, 1)) for i in range(N) for j in range(N + 1)]
    A = [(px + i, py + j, t) for px, py, t in P for i in (-1, 0, 1) for j in (-1, 0, 1) if -0.2 < px + i < 1.2 and -0.2 < py + j < 1.2]
    D = np.stack([np.hypot(wx - p[0], wy - p[1]) for p in A]).astype(np.float32)
    k = D.argmin(0)
    px, py, tn = (np.array([p[c] for p in A])[k] for c in range(3))
    d, sl = np.full_like(x, 9), np.zeros_like(x)
    sm = np.zeros_like(x)
    for qx, qy, _ in A:
        L = np.hypot(qx - px, qy - py)
        with np.errstate(divide="ignore", invalid="ignore"):
            nx, ny = np.nan_to_num((qx - px) / L), np.nan_to_num((qy - py) / L)
        e = np.where(L < 1e-6, 9, ((px + qx) / 2 - wx) * nx + ((py + qy) / 2 - wy) * ny)
        sm += np.exp(-np.clip(e, 0, 1) * 130)
        near = e < d
        d, sl = np.where(near, e, d), np.where(near, -(nx * 0.5 + ny * 0.85), sl)
    d = -np.log(np.maximum(sm, 1e-9)) / 130  # soft corners
    a = paint_stone(d - 0.007, sl, tn, x, y, ("8b8276", "bdb19d"), "5a5148", 0.55, 50)
    dome = np.clip(d / 0.05, 0, 1)
    return a * (0.86 + 0.18 * dome)[..., None]


def meadow(n=1024):
    """Painted grass: overlapping soft blades with a few small flowers."""
    x, y = grid2(n, n)
    a = srgb("5f9a3c") + (srgb("86bd4e") - srgb("5f9a3c")) * pn(x, y, 5, 71)[..., None]
    r = np.random.default_rng(8)
    for _ in range(2600):
        cx, cy, L, w = r.uniform(0, 1), r.uniform(0, 1), r.uniform(0.02, 0.045), r.uniform(0.0016, 0.0032)
        t = r.uniform(-0.6, 0.6)
        m = int((L + 0.01) * n)
        i, j = int(cx * n), int(cy * n)
        yy, xx = np.mgrid[-m:m, -m:m] / n
        u, v = xx * math.cos(t) + yy * math.sin(t), -(yy * math.cos(t) - xx * math.sin(t))
        q = np.clip(v / L, 0, 1)
        inside = np.clip((w * (1 - q) + 0.0004 - np.abs(u + 0.25 * q * q * L * np.sign(t))) / 0.0008, 0, 1) * (v > 0) * (v < L)
        tone = r.uniform(-0.1, 0.12)
        col = np.clip((srgb("5b9638") + (srgb("b4dd6c") - srgb("5b9638")) * q[..., None]) * (1 + tone), 0, 1)
        I, J = (np.arange(j - m, j + m) % n)[:, None], (np.arange(i - m, i + m) % n)[None]
        a[I, J] += (col - a[I, J]) * (inside * 0.75)[..., None]
    for _ in range(26):
        cx, cy = r.uniform(0, 1, 2)
        dx, dy = (x - cx + 0.5) % 1 - 0.5, (y - cy + 0.5) % 1 - 0.5
        R, T = np.hypot(dx, dy), np.arctan2(dy, dx)
        pet = np.clip((0.0075 * (0.65 + 0.35 * np.cos(5 * T)) - R) / 0.001, 0, 1)[..., None]
        a = a + (srgb(("fff6e0", "ffd95a", "e79ae8")[r.integers(3)]) - a) * pet
        a = a + (srgb("f5a623") - a) * np.clip((0.0024 - R) / 0.0008, 0, 1)[..., None]
    return a


def lane(n=1024):
    """Trodden earth with pebbles."""
    x, y = grid2(n, n)
    a = srgb("a07c52") + (srgb("c9a673") - srgb("a07c52")) * (0.65 * pn(x, y, 5, 81) + 0.35 * pn(x, y, 22, 82))[..., None]
    a = a * (0.93 + 0.12 * pn(x, y, 140, 83))[..., None]
    r = np.random.default_rng(3)
    for _ in range(170):
        cx, cy, k, f, t = r.uniform(0, 1), r.uniform(0, 1), r.uniform(0.004, 0.015), r.uniform(0.6, 1), r.uniform(0, 3)
        dx, dy = (x - cx + 0.5) % 1 - 0.5, (y - cy + 0.5) % 1 - 0.5
        u, v = dx * math.cos(t) + dy * math.sin(t), (dy * math.cos(t) - dx * math.sin(t)) / f
        R = np.hypot(u, v)
        a = a * (1 - 0.35 * np.clip(1 - np.hypot(u - 0.002, v - 0.003) / (k * 1.35), 0, 1))[..., None]
        s = np.clip((k - R) / 0.0015, 0, 1)[..., None]
        c = srgb("9b9082") + (srgb("d2c6b0") - srgb("9b9082")) * r.uniform(0, 1)
        a = a + (c * (1 - 0.25 * np.clip((dx + dy) / k, -1, 1))[..., None] - a) * s
    return a


PATTERNS = dict(cobbles=cobbles, meadow=meadow, lane=lane)

# ---------------------------------------------------------------- materials
CREAMC = ramp("canvas", "e2d3ad", "fbf1d6", 0.95, (6, 6, 6), 0.12)
CLOTH = {k: ramp("cloth " + k, a, b, 0.95, (6, 6, 6), 0.12) for k, a, b in (("blue", "2c4c8e", "4d78c4"), ("red", "a32f28", "d9503c"), ("green", "33703a", "5da556"), ("slate", "4a4f5e", "747c8f"), ("gold", "b07a1e", "eab845"))}
WATER = ramp("water", "2f9cc0", "9be8ee", 0.08, (0.9, 0.9, 0.9), 0.05)
PALE = [ramp("pale%d" % i, a, b, 0.85, (1.5, 1.5, 1.5), 0.2) for i, (a, b) in enumerate((("a89d8a", "d8cdb6"), ("b4a996", "e2d8c4"), ("9c9384", "c8beab")))]
HAY = ramp("hay", "b98f35", "f0cf6c", 0.95, (3, 14, 14), 0.4)
GLASSC = {k: mat("bottle " + k, k, 0.12) for k in ("3fbf6a", "d8483c", "4b7fe0", "e8b030")}


def bark(p, k, n):
    return k * (0.6 + 0.5 * noise(p, (5, 5, 1.1)) + 0.2 * noise(p, 6))[:, None]


def leafy(p, k, n):
    up = np.clip(n[:, 2] * 0.5 + 0.5, 0, 1)
    return k * (0.5 + 0.45 * up + 0.35 * noise(p, 2.2) + 0.25 * noise(p, 7))[:, None]


# ---------------------------------------------------------------- trees and green things
def t_tree():
    """A round old tree with a twisting trunk, roots and heavy clumps of leaves."""
    r = np.random.default_rng(5)
    c = Clay((-3.4, -3.4, -0.1), (3.4, 3.4, 11.0), 0.09, "7a5434")
    T = [(0, 0, 0), (0.35, 0.1, 2.6), (-0.2, 0.2, 5.2), (0.25, 0, 8.0), (0.2, 0, 10.2)]
    for i, (a, b) in enumerate(zip(T, T[1:])):
        c.add(limb(a, b, (1.25, 0.95, 0.8, 0.62)[i], (0.95, 0.8, 0.62, 0.45)[i]), 0.35)
    for i in range(6):
        a = i * 1.05 + 0.3
        c.add(limb((math.cos(a) * 0.5, math.sin(a) * 0.5, 1.2), (math.cos(a) * 2.5, math.sin(a) * 2.5, 0.05), 0.55, 0.16), 0.4)
    for a, z in ((0.4, 5.6), (2.6, 6.2), (4.4, 6.8)):
        c.add(limb((0, 0, z), (math.cos(a) * 3.0, math.sin(a) * 3.0, z + 2.6), 0.5, 0.3), 0.3)
    c.cut(ball((0.25, -1.0, 3.3), (0.42, 0.5, 0.6)), 0.2, "3a2416")
    c.mesh("Trunk", bark, 0.9)
    l = Clay((-7.2, -7.2, 6.2), (7.2, 7.2, 18.4), 0.14, "5f9e3a")
    blobs = [((0, 0, 13.6), 4.2)] + [((math.cos(a) * 3.9, math.sin(a) * 3.9, 10.4 + 1.1 * math.sin(a * 3)), 2.7) for a in np.arange(6) * 1.047] + [((math.cos(a) * 2.4, math.sin(a) * 2.4, 15.2), 2.3) for a in np.arange(4) * 1.57 + 0.5]
    for (x, y, z), k in blobs:
        l.add(ball((x, y, z), (k, k, k * 0.82)), 0.3, ("5f9e3a", "6fae42", "548f36")[r.integers(3)])
        for _ in range(int(k * 9)):  # tufts that break the outline
            d = r.normal(size=3)
            d /= np.linalg.norm(d)
            p = np.array((x, y, z)) + d * (k * 0.96, k * 0.96, k * 0.8)
            l.add(ball(tuple(p), (k * 0.25, k * 0.25, k * 0.17)), 0.12, ("86c24e", "6fae42", "548f36")[r.integers(3)])
    l.mesh("Leaves", leafy, 0.85)


def t_pine():
    """A tall fir in drooping layers."""
    c = Clay((-1.4, -1.4, -0.1), (1.4, 1.4, 4.4), 0.07, "6b4730")
    c.add(limb((0, 0, 0), (0, 0, 4.2), 0.85, 0.6))
    for i in range(5):
        a = i * 1.26
        c.add(limb((0, 0, 0.8), (math.cos(a) * 1.3, math.sin(a) * 1.3, 0), 0.4, 0.12), 0.25)
    c.mesh("Trunk", bark, 0.9)
    l = Clay((-5.0, -5.0, 2.0), (5.0, 5.0, 20.5), 0.13, "3f7f4a")
    r = np.random.default_rng(6)
    z, R = 3.2, 4.4
    for k in range(6):
        h = 4.6 - k * 0.32
        n = 11 - k
        for i in range(n):
            a = 2 * math.pi * (i + 0.5 * (k % 2)) / n + r.uniform(-0.1, 0.1)
            q = R * r.uniform(0.92, 1.05)
            l.add(limb((0, 0, z + h * 0.72), (math.cos(a) * q, math.sin(a) * q, z + r.uniform(-0.1, 0.25)), R * 0.3, R * 0.11), 0.35, ("3f7f4a", "4d9152", "35713f")[r.integers(3)])
        z, R = z + 2.55, R * 0.8
    l.add(limb((0, 0, 15.5), (0, 0, 20.0), 1.0, 0.08), 0.3)
    l.mesh("Leaves", leafy, 0.88)


def t_bush():
    """A low clump with flowers."""
    s = Set()
    blooms(s, [(-1.5, 0, 0.75, 1.15), (0.2, 0.2, 1.1, 1.5), (1.7, -0.1, 0.7, 1.1), (0.7, -0.9, 0.55, 0.9), (-0.8, -0.8, 0.5, 0.85)], (-3.3, -2.5, 0), (3.4, 2.2, 3.1), "5a9a3a", 7)


# ---------------------------------------------------------------- the square
def t_fountain():
    """A broad stone basin, a carved pillar, and a lantern spirit pouring water."""
    s = Set()
    n = 16
    for i in range(n):
        a = 2 * math.pi * i / n
        o = rock(s, (0, 0, 0), (3.05, 1.3, 2.0), PALE[i % 3], 0.14, 0.03)
        o.matrix_world = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0, -7.3, 1.0))
        o = rock(s, (0, 0, 0), (3.25, 1.8, 0.55), PALE[(i + 1) % 3], 0.16, 0.03)
        o.matrix_world = Matrix.Rotation(a + math.pi / n, 4, "Z") @ Matrix.Translation((0, -7.3, 2.2))
    s.turn((0, 0, 0), [(0, 0), (0, 8.5), (0.35, 8.5), (0.4, 8.3), (0.4, 0)], PALE[2], 32)
    s.turn((0, 0, 0), [(1.6, 0), (1.62, 6.8)], WATER, 32)
    s.turn((0, 0, 0), [(1.2, 0), (1.2, 2.0), (2.2, 1.9), (2.5, 1.3), (4.4, 0.85), (5.6, 0.95), (6.0, 1.5), (6.2, 2.4), (6.7, 3.6), (7.2, 3.9), (7.2, 3.5), (6.85, 3.3), (6.85, 0)], PALE[0], 28)
    s.turn((0, 0, 0), [(6.98, 0), (7.0, 3.45)], WATER, 28)
    c = Clay((-1.9, -1.9, 6.8), (1.9, 1.9, 12.4), 0.045, "d8cdb6")  # a plump stone frog wizard sits on top
    c.add(ball((0, 0, 7.7), (1.35, 1.2, 0.95))).add(ball((0, -0.35, 9.05), (1.15, 0.98, 0.78)), 0.25)
    c.add(ball((0.62, -0.62, 9.72), 0.36), 0.12, None, True).cut(ball((0.68, -0.95, 9.75), 0.13), 0.04, "5b5348", True)
    c.cut(limb((-0.8, -1.12, 8.9), (0, -1.32, 8.75), 0.07, 0.07), 0.04, "5b5348", True)
    c.add(limb((0.95, 0.1, 7.6), (1.35, -0.75, 7.05), 0.5, 0.34), 0.2, None, True).add(limb((0.8, -0.7, 8.1), (0.75, -1.25, 7.15), 0.26, 0.2), 0.12, None, True)
    c.add(ring((0, 0, 9.75), 0.95, 0.2), 0.08, "8fb0a8").add(limb((0, 0, 9.7), (0.05, 0.1, 11.0), 0.85, 0.42), 0.12, "8fb0a8").add(limb((0.05, 0.1, 11.0), (0.6, 0.15, 11.9), 0.42, 0.08), 0.12, "8fb0a8")
    c.mesh("Frog", lambda p, k, n: k * (0.7 + 0.3 * noise(p, 3) + 0.15 * noise(p, 12))[:, None], 0.8)
    w = Clay((-4.6, -4.6, 1.4), (4.6, 4.6, 7.4), 0.06, "a8ecf2")
    for i in range(4):
        a = i * math.pi / 2 + math.pi / 4
        q = [(math.cos(a) * r_, math.sin(a) * r_, z) for r_, z in ((3.5, 7.0), (4.0, 6.7), (4.2, 5.2), (4.3, 1.6))]
        for u, v in zip(q, q[1:]):
            w.add(limb(u, v, 0.32, 0.32), 0.1)
        w.add(ball(q[3], (0.75, 0.75, 0.22)), 0.15, "e8fbff")
    w.mesh("Spill", lambda p, k, n: k * (0.72 + 0.5 * noise(p, (6, 6, 0.8)))[:, None], 0.1)
    blooms(s, [(math.cos(a) * 3.1, math.sin(a) * 3.1, 1.7, 0.5) for a in (0.1, 1.7, 3.3, 4.9)], (-4.2, -4.2, 1.5), (4.2, 4.2, 2.8), "4fa25a", 9)


def stallbase():
    s = Set()
    s.box((0, 0, 1.9), (9.6, 2.7, 3.3), TIM["x"], 0.05)
    for i in range(8):
        beam(s, (-4.2 + i * 1.2, -1.42, 0.25), (-4.2 + i * 1.2 + rng.uniform(-0.04, 0.04), -1.42, 3.3), 1.14, 0.2, OAKS["z"], 0.05)
    for j in range(3):
        beam(s, (-5.3, -1.15 + j * 1.15, 3.62), (5.3, -1.15 + j * 1.15, 3.62 + rng.uniform(-0.03, 0.03)), 0.3, 1.12, OAKS["x"], 0.06, up=(0, 1, 0))
    for x in (-4.9, 4.9):
        beam(s, (x, 2.6, 0), (x, 2.6, 9.6), 0.55, 0.55, OAKS["z"], 0.07)
        beam(s, (x, -1.5, 0), (x, -1.5, 8.1), 0.55, 0.55, OAKS["z"], 0.07)
        beam(s, (x, 3.2, 9.25), (x, -2.9, 7.3), 0.42, 0.42, OAKS["z"], 0.06)
        arc(s, [(x, -1.5, 6.4), (x * 0.93, -1.55, 7.2), (x * 0.8, -1.6, 7.75)], 0.32, 0.32)
    beam(s, (-5.3, -1.6, 7.62), (5.3, -1.6, 7.62), 0.42, 0.42, OAKS["x"], 0.06)
    beam(s, (-5.3, 2.7, 9.15), (5.3, 2.7, 9.15), 0.42, 0.42, OAKS["x"], 0.06)
    return s


def t_stall():
    """The bare timber of a market stall."""
    stallbase()


def canopy(col):
    """A sagging striped awning with a scalloped edge."""
    s = Set()
    n = 8
    for i in range(n):
        bm = bmesh.new()
        xs = np.linspace(-5.7 + i * 11.4 / n, -5.7 + (i + 1) * 11.4 / n, 5)
        rows = []
        for j in range(8):
            t = j / 7
            rows.append([bm.verts.new((x, 3.4 - 6.6 * t, 10.0 - 2.15 * t - 0.42 * math.sin(math.pi * t) + 0.1 * math.sin((x + 5.7) * math.pi * n / 11.4) ** 2)) for x in xs])
        for z in (0.35, 0.85, 1.15):
            f = 1 if z < 1.1 else 0
            rows.append([bm.verts.new((x, -3.25 - 0.03 * z, 7.85 - (min(z, 0.55) + (z - min(z, 0.55)) * math.sin(math.pi * k / 4) ** 0.6 if k % 4 else min(z, 0.55)))) for k, x in enumerate(xs)])
        for a, b in zip(rows, rows[1:]):
            for k in range(4):
                bm.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
        o = obj("cloth", bm, CREAMC if i % 2 else CLOTH[col], 0, True)
        m = o.modifiers.new("t", "SOLIDIFY")
        m.thickness = 0.12
        s._put(o)


def goods(kind):
    """What lies on a stall's counter (top at z = 0)."""
    s = Set()
    if kind == "stash":  # chests, a key and coin bags
        for x, w, col in ((-2.9, 2.6, "blue"), (2.7, 2.1, "plum")):
            s.box((x, 0.1, 0.7), (w, 1.6, 1.4), PAINT[col], 0.08)
            for i in range(7):
                a = math.pi * (i + 0.5) / 7
                beam(s, (x - w / 2, 0.1 + math.cos(a) * 0.68, 1.4 + math.sin(a) * 0.55), (x + w / 2, 0.1 + math.cos(a) * 0.68, 1.4 + math.sin(a) * 0.55), 0.2, 0.36, PAINT[col], 0.04, up=(0, 0, 1))
            for q in (-0.44, 0.44):
                s.box((x + q * w, 0.1, 0.72), (0.24, 1.72, 1.5), BRASS, 0.04)
            s.box((x, -0.78, 1.25), (0.5, 0.18, 0.6), BRASS, 0.05)
        c = Clay((-1.6, -1.2, 0), (1.4, 1.2, 1.9), 0.035, "c08a4a")
        for x, y, k in ((-0.6, 0.1, 0.62), (0.55, 0.35, 0.5)):
            c.add(ball((x, y, k * 0.8), (k, k * 0.9, k * 0.85))).add(limb((x, y, k * 1.4), (x, y, k * 2.0), k * 0.3, k * 0.5), 0.12)
            c.add(ring((x, y, k * 1.62), k * 0.33, 0.06), 0.02, "f2d060")
        for i in range(9):
            c.add(ball((0.1 + rng.uniform(-0.7, 0.9), -0.75 + rng.uniform(-0.25, 0.25), 0.07), (0.17, 0.17, 0.07)), 0.01, "ffd04a")
        c.mesh("Bags", lambda p, k, n: k * (0.7 + 0.4 * noise(p, 5))[:, None], 0.7)
    elif kind == "merchant":  # fruit, bread and bottles
        for x, col, seed in ((-3.4, "e0402e", 1), (-1.4, "f0a62a", 2)):
            s.box((x, 0, 0.35), (1.8, 1.9, 0.7), OAKS["x"], 0.05)
            c = Clay((x - 1.1, -1.1, 0.3), (x + 1.1, 1.1, 1.7), 0.04, col)
            for i in range(4):
                for j in range(4):
                    c.add(ball((x - 0.6 + i * 0.4 + 0.1 * (j % 2), -0.6 + j * 0.42, 0.78 + 0.2 * ((i * 3 + j) % 3) * 0.6), 0.27), 0.01, col if (i + j) % 4 else "9ccc48")
            c.mesh("Fruit%d" % seed, lambda p, k, n: k * (0.75 + 0.3 * np.clip(n[:, 2], 0, 1) + 0.15 * noise(p, 6))[:, None], 0.35)
        c = Clay((0.1, -1.2, 0), (2.4, 1.2, 1.5), 0.04, "d8944a")
        for x, y, z, a in ((0.9, -0.4, 0.3, 0.2), (1.2, 0.4, 0.3, -0.1), (1.05, 0, 0.82, 0.5)):
            c.add(limb((x - 0.55 * math.cos(a), y - 0.55 * math.sin(a), z), (x + 0.55 * math.cos(a), y + 0.55 * math.sin(a), z), 0.34, 0.3), 0.03)
            for q in (-0.3, 0, 0.3):
                c.cut(limb((x + q - 0.1, y - 0.3, z + 0.34), (x + q + 0.1, y + 0.3, z + 0.34), 0.04, 0.04), 0.04, "f3cf8e")
        c.mesh("Bread", lambda p, k, n: k * (0.72 + 0.4 * noise(p, 5))[:, None], 0.8)
        for i, (x, y) in enumerate(((2.9, 0.4), (3.5, -0.3), (3.9, 0.5), (4.4, -0.2))):
            k = 0.9 + 0.2 * (i % 2)
            s.turn((x, y, 0), [(0, 0), (0, 0.3 * k), (0.7 * k, 0.34 * k), (1.0 * k, 0.13), (1.4 * k, 0.12), (1.4 * k, 0)], list(GLASSC.values())[i], 14)
            s.turn((x, y, 1.36 * k), [(0, 0.09), (0.2, 0.11), (0.2, 0)], OAKS["z"], 10)
    elif kind == "crafter":  # cloth rolls, a mortar and a glowing jar
        for i, (y, z, col) in enumerate(((0.45, 0.42, "green"), (-0.42, 0.42, "gold"), (0.0, 1.15, "red"))):
            o = s.turn((0, 0, 0), [(0, 0), (0, 0.4), (2.8, 0.4), (2.8, 0)], CLOTH[col], 18)
            o.matrix_world = Matrix.Translation((-4.5, y, z)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
        s.turn((0, 0.1, 0), [(0, 0), (0, 0.55), (0.15, 0.4), (0.35, 0.5), (1.0, 0.78), (1.0, 0.64), (0.4, 0.3), (0.4, 0)], PALE[1], 20)
        beam(s, (-0.1, 0.1, 0.5), (0.65, -0.1, 1.75), 0.2, 0.2, OAKS["z"], 0.08)
        c = Clay((1.2, -1.0, 0), (4.8, 1.0, 2.2), 0.035, "c8f2a0")
        for x, col in ((1.9, "b9f27a"), (3.0, "f2a0e0"), (4.1, "8fd8ff")):
            c.add(ball((x, 0, 0.62), (0.44, 0.44, 0.58)), 0.02, col).add(limb((x, 0, 1.1), (x, 0, 1.45), 0.24, 0.24), 0.08, col).add(limb((x, 0, 1.45), (x, 0, 1.66), 0.27, 0.22), 0.02, "a97a48")
        c.mesh("Jars", lambda p, k, n: k * (0.7 + 0.35 * np.clip(p[:, 2], 0, 1) + 0.15 * noise(p, 6))[:, None], 0.2)
    else:  # smith: a helm, a shield and blades
        c = Clay((-4.6, -1.1, 0), (-2.0, 1.2, 2.4), 0.035, "9aa6b4")
        c.add(ball((-3.3, 0, 1.0), (0.82, 0.9, 1.05))).cut(box((-3.3, 0, -0.4), (2, 2, 0.45), 0.02), 0.02)
        c.cut(box((-3.3, -0.9, 0.95), (0.55, 0.4, 0.11), 0.04), 0.03, "20222a").cut(box((-3.3, -0.9, 0.5), (0.07, 0.4, 0.45), 0.02), 0.03, "20222a")
        c.add(limb((-3.3, -0.85, 1.3), (-3.3, 0.5, 2.0), 0.1, 0.14), 0.05, "e0b23c").add(ring((-3.3, 0, 0.14), 0.83, 0.1), 0.03, "e0b23c")
        c.mesh("Helm", lambda p, k, n: k * (0.6 + 0.35 * noise(p, 4) + 0.4 * np.clip(n[:, 2], 0, 1))[:, None], 0.35, 0.6)
        o = s.turn((0, 0, 0), [(0, 0), (0, 1.35), (0.16, 1.35), (0.24, 1.05), (0.3, 0)], CLOTH["blue"], 26)
        q = s.turn((0, 0, 0), [(0.02, 1.12), (0.02, 1.42), (0.24, 1.42), (0.3, 1.12)], STEEL, 26)
        b = s.turn((0, 0, 0), [(0.2, 0), (0.24, 0.42), (0.5, 0.24), (0.55, 0)], BRASS, 16)
        for k in (o, q, b):
            k.matrix_world = Matrix.Translation((-0.4, 0.5, 1.35)) @ Matrix.Rotation(math.radians(72), 4, "X")
        for i, x in enumerate((1.7, 2.7, 3.7)):
            y = -0.1 + 0.15 * i
            slab(s, (x - 0.16, y - 0.9, 0.24), (x + 0.16, y - 0.9, 0.24), (x + 0.12, y + 0.9, 0.24), (x - 0.12, y + 0.9, 0.24), 0.12, STEEL, 0.04)
            beam(s, (x - 0.45, y - 0.95, 0.2), (x + 0.45, y - 0.95, 0.2), 0.2, 0.2, BRASS, 0.05)
            beam(s, (x, y - 1.5, 0.2), (x, y - 0.95, 0.2), 0.17, 0.17, (REDC, CLOTH["green"], TIM["z"])[i], 0.05)


def t_board():
    """The party board: a roofed notice board thick with papers."""
    s = Set()
    for x in (-3.4, 3.4):
        beam(s, (x, 0, 0), (x, 0, 8.4), 0.7, 0.7, OAKS["z"], 0.09)
        for q in (-1, 1):
            beam(s, (x, q * 1.3, 0.2), (x, 0, 2.0), 0.4, 0.4, OAKS["z"], 0.06)
    for i in range(5):
        beam(s, (-3.2, 0, 2.7 + i * 0.95), (3.2, 0, 2.7 + i * 0.95), 0.9, 0.3, OAKS["x"], 0.05)
    for z in (2.1, 7.1):
        beam(s, (-3.6, -0.08, z), (3.6, -0.08, z), 0.45, 0.55, TIM["x"], 0.06)
    P = [ramp("paper%d" % i, a, b, 0.95, (2, 2, 2), 0.05) for i, (a, b) in enumerate((("e2cf9f", "fbefcb"), ("d8bd86", "f3dcab"), ("eae0c6", "fffaea")))]
    for i, (x, z, w, h, a) in enumerate(((-2.3, 5.7, 1.3, 1.7, 0.06), (-0.7, 5.5, 1.5, 2.0, -0.05), (1.0, 5.8, 1.3, 1.5, 0.09), (2.4, 5.4, 1.1, 1.6, -0.08), (-2.0, 3.6, 1.5, 1.4, -0.1), (-0.2, 3.3, 1.2, 1.5, 0.07), (1.7, 3.5, 1.7, 1.7, 0.03))):
        k = Set()
        k.m = Matrix.Translation((x, -0.24 - 0.02 * (i % 3), z)) @ Matrix.Rotation(a, 4, "Y")
        k.box((0, 0, 0), (w, 0.05, h), P[i % 3], 0.01)
        for j in range(3):
            k.box((0, -0.035, h * (0.06 - 0.16 * j)), (w * (0.7 - 0.12 * (j % 2)), 0.02, 0.07), TIM["x"], 0)
        k.box((0, -0.04, h * 0.29), (w * 0.4, 0.03, 0.28), (REDC, CLOTH["blue"], CLOTH["green"])[i % 3], 0.02)
        k.turn((0, -0.02, h * 0.42), [(0, 0), (0, 0.09), (0.09, 0.07), (0.1, 0)], REDC, 10, "Y")
    for q in (-1, 1):
        for i in range(3):
            for j in range(6):
                x0, x1 = -4.3 + j * 8.6 / 6, -4.3 + (j + 1) * 8.6 / 6
                e = lambda t, up: (q * 1.9 * (1 - t), 8.1 + 1.7 * t + up)
                (ya, za), (yb, zb) = e(i / 3, 0.2), e(min((i + 1.12) / 3, 1), 0.06)
                slab(s, (x0 + 0.02, ya, za), (x1 - 0.02, ya, za), (x1 - 0.02, yb, zb), (x0 + 0.02, yb, zb), 0.2, TILES["blue"][rng.integers(3)])
    beam(s, (-4.4, 0, 9.95), (4.4, 0, 9.95), 0.45, 0.45, TIM["x"], 0.08)


def t_lamp():
    """A crooked lamp post with two hooks."""
    s = Set()
    rock(s, (0, 0, 0.4), (1.7, 1.7, 0.8), F_(), 0.16, 0.05)
    arc(s, [(0, 0, 0.6), (0.12, 0, 3.6), (0.02, 0, 6.6), (0.06, 0, 9.6)], 0.62, 0.62)
    arc(s, [(0.06, 0, 9.3), (0.0, -0.7, 10.0), (0.0, -1.6, 10.1), (0.0, -2.0, 9.7)], 0.26, 0.26, IRON)
    s.turn((0.06, 0, 9.5), [(0, 0.42), (0.25, 0.46), (0.6, 0.12), (0.9, 0.2), (1.25, 0)], IRON, 12)
    s.turn((0, -2.0, 7.7), [(0, 0), (0, 0.55), (0.15, 0.62), (0.2, 0.5)], IRON, 6)
    s.turn((0, -2.0, 7.9), [(0, 0.46), (1.15, 0.6), (1.15, 0)], WARM, 6)
    s.turn((0, -2.0, 9.02), [(0, 0.8), (0.16, 0.76), (0.55, 0.14), (0.8, 0.1), (0.8, 0)], IRON, 6)
    for i in range(6):
        a = math.pi / 3 * i
        beam(s, (math.cos(a) * 0.5, -2.0 + math.sin(a) * 0.5, 7.85), (math.cos(a) * 0.64, -2.0 + math.sin(a) * 0.64, 9.1), 0.09, 0.09, IRON, 0.02)
    blooms(s, [(-0.55, -0.4, 6.6, 0.6), (0.5, -0.45, 6.55, 0.6), (0, -0.7, 6.7, 0.65)], (-1.6, -1.8, 5.6), (1.6, 0.5, 7.8), seed=4)
    s.turn((0, -0.3, 5.75), [(0, 0.35), (0.5, 0.85), (0.6, 0.85), (0.6, 0)], TIM["x"], 12)


def t_bench():
    s = Set()
    for y, z in ((-0.55, 1.75), (0.1, 1.78), (0.75, 1.75)):
        beam(s, (-3.2, y, z), (3.2, y, z), 0.26, 0.58, OAKS["x"], 0.07)
    for z in (2.6, 3.35):
        beam(s, (-3.2, 1.1 + (z - 2.6) * 0.2, z), (3.2, 1.1 + (z - 2.6) * 0.2, z), 0.58, 0.24, OAKS["x"], 0.07)
    for x in (-2.5, 2.5):
        beam(s, (x, 0.95, 0), (x, 1.35, 3.8), 0.42, 0.42, TIM["z"], 0.07)
        beam(s, (x, -0.6, 0), (x, -0.5, 1.65), 0.42, 0.42, TIM["z"], 0.07)
        beam(s, (x, -0.8, 1.45), (x, 1.2, 1.45), 0.3, 0.34, TIM["z"], 0.05)


def t_well():
    """A round stone well under a little crooked roof, with a bucket."""
    s = Set()
    for r_ in range(3):
        for i in range(11):
            a = 2 * math.pi * (i + 0.5 * (r_ % 2)) / 11
            o = rock(s, (0, 0, 0), (1.66, 0.9, 0.98), F_(), 0.15, 0.06)
            o.matrix_world = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0, -2.55, 0.5 + r_ * 0.95))
    s.turn((0, 0, 0), [(1.4, 0), (1.42, 2.3)], WATER, 20)
    for x in (-2.7, 2.7):
        beam(s, (x, 0, 0), (x * 0.98, 0, 7.6), 0.55, 0.55, OAKS["z"], 0.08)
    o = s.turn((0, 0, 0), [(0, 0), (0, 0.3), (5.6, 0.3), (5.6, 0)], OAKS["z"], 12)
    o.matrix_world = Matrix.Translation((-2.8, 0, 6.0)) @ Matrix.Rotation(math.pi / 2, 4, "Y")
    beam(s, (0.3, -0.3, 6.0), (0.3, -0.3, 4.6), 0.12, 0.12, ROPE, 0.03)
    s.turn((0.3, -0.3, 3.5), [(0, 0), (0, 0.5), (1.0, 0.66), (1.0, 0.54), (0.6, 0.5), (0.6, 0)], OAKS["z"], 14)
    s.turn((0.3, -0.3, 3.8), [(0, 0.56), (0, 0.64), (0.16, 0.66), (0.16, 0.56)], RUST, 14)
    for q in (-1, 1):
        for i in range(4):
            for j in range(5):
                x0, x1 = -3.9 + j * 7.8 / 5, -3.9 + (j + 1) * 7.8 / 5
                e = lambda t, up: (q * 2.9 * (1 - t), 7.0 + 2.5 * t + up)
                (ya, za), (yb, zb) = e(i / 4, 0.2), e(min((i + 1.12) / 4, 1), 0.06)
                slab(s, (x0 + 0.02, ya, za), (x1 - 0.02, ya, za), (x1 - 0.02, yb, zb), (x0 + 0.02, yb, zb), 0.2, TILES["red"][rng.integers(3)])
    beam(s, (-4.0, 0, 9.62), (4.0, 0, 9.62), 0.45, 0.45, TIM["x"], 0.08)


def t_cart():
    """A hay cart resting on its shafts."""
    s = Set()
    for i in range(5):
        beam(s, (-1.7 + i * 0.85, 3.5, 2.4), (-1.7 + i * 0.85, -3.5, 2.4), 0.82, 0.25, OAKS["z"], 0.04)
    for x in (-2.2, 2.2):
        for z in (2.9, 3.7):
            beam(s, (x, 3.6, z), (x, -3.6, z), 0.24, 0.62, OAKS["z"], 0.05, up=(0, 0, 1))
        for y in (-3.3, 0, 3.3):
            beam(s, (x, y, 2.1), (x * 1.08, y, 4.4), 0.32, 0.32, OAKS["z"], 0.05)
        beam(s, (x * 0.72, -3.2, 2.2), (x * 0.6, -8.0, 0.35), 0.3, 0.3, OAKS["z"], 0.06)
        q = Set()
        q.m = Matrix.Translation((x * 1.28, 0.3, 2.05)) @ Matrix.Rotation(math.pi / 2, 4, "Z")
        q.turn((0, 0, 0), [(-0.16, 1.65), (-0.16, 2.05), (0.16, 2.05), (0.16, 1.65), (-0.16, 1.65)], OAKS["z"], 24, "Y")
        q.turn((0, 0, 0), [(-0.3, 0), (-0.3, 0.38), (0.3, 0.38), (0.3, 0)], TIM["z"], 12, "Y")
        for k in range(8):
            a = math.pi * k / 4
            beam(q, (math.cos(a) * 0.3, 0, math.sin(a) * 0.3), (math.cos(a) * 1.75, 0, math.sin(a) * 1.75), 0.2, 0.2, OAKS["z"], 0.04)
    c = Clay((-2.3, -3.6, 2.3), (2.3, 3.6, 6.4), 0.07, "e3bd55")
    c.add(ball((0, 0, 3.3), (2.0, 3.2, 1.9))).add(ball((0.4, 0.9, 4.4), (1.4, 1.7, 1.3)), 0.4)
    r = np.random.default_rng(2)
    for _ in range(90):
        a, b = r.uniform(0, 6.28), r.uniform(0.1, 1.4)
        p = (math.cos(a) * math.cos(b) * 1.95, math.sin(a) * math.cos(b) * 3.1, 3.4 + math.sin(b) * 1.9)
        c.add(limb(p, (p[0] + r.uniform(-0.5, 0.5), p[1] + r.uniform(-0.6, 0.6), p[2] + r.uniform(-0.3, 0.35)), 0.11, 0.04), 0.05, ("f5da80", "d0a443")[r.integers(2)])
    c.mesh("Hay", lambda p, k, n: k * (0.62 + 0.4 * noise(p, (3, 9, 9)) + 0.25 * noise(p, 14))[:, None], 0.95)


def t_fence():
    """Eight studs of crooked fence, running along X."""
    s = Set()
    for x in (-3.4, -1.15, 1.15, 3.4):
        beam(s, (x + rng.uniform(-0.1, 0.1), 0, 0), (x + rng.uniform(-0.15, 0.15), 0, rng.uniform(3.5, 4.2)), 0.55, 0.45, OAKS["z"], 0.1)
    for z in (1.4, 2.9):
        beam(s, (-4.05, -0.3, z + rng.uniform(-0.1, 0.1)), (4.05, -0.3, z + rng.uniform(-0.1, 0.1)), 0.45, 0.26, OAKS["x"], 0.07)


# ---------------------------------------------------------------- the Cursed Mansion's front
NIGHT = [ramp("night stone%d" % i, a, b, 0.85, (1.5, 1.5, 1.5), 0.25) for i, (a, b) in enumerate((("4c4766", "77719a"), ("565072", "857fa6"), ("423e5a", "6a648c")))]
GLOOM = ramp("gloom plaster", "3c4a63", "5f7290", 0.92, (0.5, 0.5, 0.5), 0.15)
DARKT = [ramp("tile dark%d" % i, a, b, 0.7, (1.5, 1.5, 1.5), 0.15) for i, (a, b) in enumerate((("33284e", "57477a"), ("2a2142", "4a3c6a"), ("3d3160", "66548c")))]
VOID = ramp("portal", "2b0f4e", "8a3fd0", 0.5, (0.35, 0.35, 0.35), 0)
WICKED = ramp("wicked pane", "e88a1e", "ffe27a", 0.3, (0.5, 0.5, 0.5), 0.02)


def quoins(s, x, y, z0, z1, w=1.5):
    z, i = z0, 0
    while z < z1 - 0.3:
        h = min(rng.uniform(1.1, 1.6), z1 - z)
        rock(s, (x, y, z + h / 2), (w + 0.35 * (i % 2), w * 0.8 + 0.35 * ((i + 1) % 2), h * 0.98), NIGHT[rng.integers(3)], 0.13, 0.06)
        z, i = z + h, i + 1


def gothic(s, x, z, y, w, h, glass=None):
    """A tall pointed window with a stone surround."""
    H = lambda u: z + h * 0.5 + (w * 0.85) * (1 - (abs(u) / (w / 2)) ** 1.6)
    us = np.linspace(-w / 2, w / 2, 9)
    bm = bmesh.new()
    v = [bm.verts.new((x + u, y - 0.12, H(u))) for u in us] + [bm.verts.new((x + w / 2, y - 0.12, z - h / 2)), bm.verts.new((x - w / 2, y - 0.12, z - h / 2))]
    bm.faces.new(v)
    thick(s._put(obj("pane", bm, glass or WICKED)))
    arc(s, [(x - w / 2, y - 0.2, z - h / 2)] + [(x + u, y - 0.2, H(u)) for u in us] + [(x + w / 2, y - 0.2, z - h / 2)], 0.5, 0.6, NIGHT[1])
    beam(s, (x, y - 0.2, z - h / 2), (x, y - 0.2, H(0)), 0.2, 0.22, IRON, 0.03)
    for k in (0.3, 0.62):
        beam(s, (x - w / 2, y - 0.2, z - h / 2 + h * k), (x + w / 2, y - 0.2, z - h / 2 + h * k), 0.18, 0.2, IRON, 0.03)
    rock(s, (x, y - 0.4, z - h / 2 - 0.2), (w + 1.3, 1.0, 0.5), NIGHT[1], 0.1, 0.04)


def tiled(s, a, b, c, d, n, m, t=0.2):
    """Tiles over the slope with eave a-b and top d-c: n across, m up."""
    a, b, c, d = map(Vector, (a, b, c, d))
    up = Vector((0, 0, 0.2))
    for j in range(m):
        t0, t1 = j / m, min((j + 1.12) / m, 1)
        for i in range(-1, n):
            u0, u1 = max((i + 0.5 * (j % 2)) / n, 0), min((i + 1 + 0.5 * (j % 2)) / n, 1)
            if u1 - u0 < 0.02:
                continue
            q = lambda u, k: a.lerp(b, u).lerp(d.lerp(c, u), k)
            slab(s, q(u0, t0) + up, q(u1, t0) + up, q(u1, t1) + up * 0.3, q(u0, t1) + up * 0.3, t, DARKT[rng.integers(3)], 0.03)


def t_manor():
    """The middle of the mansion: a tall crooked gable over a pointed doorway full of purple light."""
    s = Set()
    W2, y, zt = 11.0, -4.0, 21.0
    s.box((0, 2, zt / 2), (22, 12, zt), GLOOM, 0.05)
    for q in (-1, 1):
        quoins(s, q * W2, y, 0, zt)
        x = q * 4.0
        while abs(x) < W2:  # footing
            k = rng.uniform(1.4, 2.4)
            rock(s, (x + q * k / 2, y - 0.3, 0.9), (k, 1.2, 1.8), NIGHT[rng.integers(3)], 0.16, 0.07)
            x += q * k
    # doorway
    w, h = 7.4, 11.0
    H = lambda u: h - 4.6 + 4.9 * (1 - (abs(u) / (w / 2)) ** 1.7)
    us = np.linspace(-w / 2, w / 2, 13)
    bm = bmesh.new()
    v = [bm.verts.new((u, y - 0.15, H(u))) for u in us] + [bm.verts.new((w / 2, y - 0.15, 0.3)), bm.verts.new((-w / 2, y - 0.15, 0.3))]
    bm.faces.new(v)
    thick(s._put(obj("portal", bm, VOID)))
    for q in (-1, 1):
        z = 0
        while z < h - 5.0:
            k = rng.uniform(1.2, 1.7)
            rock(s, (q * (w / 2 + 0.7), y - 0.7, z + k / 2), (1.7, 2.2, k * 0.98), NIGHT[rng.integers(3)], 0.15, 0.06)
            z += k
        for i, u in enumerate(np.linspace(0.08, 0.97, 7)):  # arch stones
            a = q * w / 2 * (1 - u)
            p, p2 = Vector((a, 0, H(a))), Vector((a + q * 0.05, 0, H(a + q * 0.05)))
            n = Vector((p2.z - p.z, 0, p.x - p2.x)).normalized()
            n = n if n.z > 0 or n.x * q > 0 else -n
            o = rock(s, (0, 0, 0), (1.35, 2.2, 1.7), NIGHT[rng.integers(3)], 0.15, 0.05)
            o.matrix_world = Matrix.Translation((p.x + n.x * 0.75, y - 0.7, p.z + n.z * 0.75)) @ Matrix.Rotation(math.atan2(n.x, n.z), 4, "Y")
        # open doors
        for i in range(5):
            u = 0.35 + i * 0.68
            beam(s, (q * (w / 2 + 0.2 + u * 0.55), y - 1.7 - u * 0.95, 0.4), (q * (w / 2 + 0.2 + u * 0.55), y - 1.7 - u * 0.95, 9.4 - u * 0.95), 0.72, 0.36, PAINT["plum"], 0.06)
        for z in (2.2, 6.0):
            beam(s, (q * (w / 2 + 0.15), y - 1.95, z), (q * (w / 2 + 2.0), y - 5.1, z), 0.4, 0.5, IRON, 0.04)
    rock(s, (0, y - 1.6, 0.2), (11.4, 4.4, 0.42), NIGHT[1], 0.12, 0.04)
    rock(s, (0, y - 3.6, 0.1), (13.6, 4.4, 0.24), NIGHT[2], 0.08, 0.03)
    c = Clay((-2.2, y - 3.2, 10.6), (2.2, y + 0.2, 15.0), 0.05, "8a83ac")  # a bat-eared gargoyle over the door
    c.add(ball((0, y - 1.2, 12.5), (1.15, 1.05, 1.05))).add(limb((0.7, y - 1.1, 13.1), (1.6, y - 0.9, 14.6), 0.5, 0.08), 0.12, None, True).cut(limb((0.85, y - 1.5, 13.3), (1.45, y - 1.3, 14.2), 0.22, 0.06), 0.06, "5c5680", True)
    c.cut(ball((0.42, y - 2.15, 12.75), (0.26, 0.25, 0.2), rot(0, -20, 0)), 0.05, "ffd24a", True).cut(ball((0, y - 2.2, 12.0), (0.62, 0.45, 0.26)), 0.06, "3a2a4c")
    c.add(limb((0.36, y - 2.1, 12.2), (0.36, y - 2.2, 11.85), 0.1, 0.02), 0.02, "f0ead8", True).add(limb((0.12, y - 2.15, 12.5), (0, y - 2.4, 12.35), 0.14, 0.17), 0.06)
    c.mesh("Gargoyle", lambda p, k, n: k * (0.68 + 0.3 * noise(p, 2.5) + 0.2 * noise(p, 10))[:, None], 0.8)
    for q in (-1, 1):
        gothic(s, q * 7.6, 8.2, y, 2.6, 5.4)
        gothic(s, q * 6.4, 17.6, y, 2.6, 4.6, None if q > 0 else PANE)
    gothic(s, 0, 18.3, y, 3.4, 4.6)
    beam(s, (-W2 - 0.4, y - 0.3, 13.7), (-2.6, y - 0.3, 14.0), 0.9, 1.0, TIM["x"], 0.1)
    beam(s, (2.6, y - 0.3, 14.0), (W2 + 0.4, y - 0.3, 13.6), 0.9, 1.0, TIM["x"], 0.1)
    # gable
    ap = Vector((0.9, y, 35.0))
    for yy in (y, 7.8):
        bm = bmesh.new()
        v = [bm.verts.new(p) for p in ((-W2, yy, zt - 0.2), (W2, yy, zt - 0.2), (ap.x, yy, ap.z))]
        bm.faces.new(v if yy == y else v[::-1])
        thick(s._put(obj("gable", bm, GLOOM)))
    c = Set()
    c.turn((0.35, y - 0.1, 26.6), [(0, 0), (0, 2.0), (0.35, 1.95), (0.35, 1.55), (-0.2, 1.5), (-0.2, 0)], NIGHT[1], 22, "Y")
    c.turn((0.35, y - 0.3, 26.6), [(0, 0), (0.0, 1.56)], WICKED, 22, "Y")
    for a in range(4):
        u = math.pi * a / 4
        beam(s, (0.35 + math.cos(u) * 1.6, y - 0.4, 26.6 + math.sin(u) * 1.6), (0.35 - math.cos(u) * 1.6, y - 0.4, 26.6 - math.sin(u) * 1.6), 0.16, 0.16, IRON, 0.02)
    for q in (-1, 1):
        e0, back = Vector((q * (W2 + 2.0), y - 1.3, zt - 2.2)), Vector((0, 10.6, 0))
        top = ap + Vector((0, -1.3, 0.5))
        mid = e0.lerp(top, 0.45) + Vector((0, 0, -1.0))  # the roof sags inward
        for a, b, m in ((e0, mid, 5), (mid.lerp(e0, 0.08), top, 6)):
            tiled(s, a, a + back, b + back, b, 5, m)
        arc(s, [e0 + Vector((0, 0.1, -0.2)), mid + Vector((0, 0.1, -0.2)), top + Vector((0, 0.1, -0.2))], 0.4, 1.1)
    s.turn((0.9, y - 1.0, 35.2), [(0, 0.35), (0.6, 0.22), (0.9, 0.45), (1.3, 0.4), (3.4, 0.03), (3.4, 0)], IRON, 10)


def t_turret():
    """A leaning round tower with a witch's-hat roof; stands on either side of the mansion."""
    s = Set()
    R, zt = 5.2, 24.0
    lean = lambda z: 0.9 * (z / 30) ** 2 * 2
    prof = [(0, R + 0.5), (zt * 0.6, R - 0.1), (zt - 3, R), (zt - 1.4, R + 0.9), (zt, R + 0.9), (zt, 0)]
    s.turn((0, 0, 0), prof, GLOOM, 26)
    for row in range(3):
        for i in range(15):
            a = 2 * math.pi * (i + 0.5 * (row % 2)) / 15
            o = rock(s, (0, 0, 0), (2.4 - row * 0.05, 1.0, 1.1), NIGHT[rng.integers(3)], 0.15, 0.07)
            o.matrix_world = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0, -R - 0.35 + row * 0.06, 0.55 + row * 1.08))
    for _ in range(22):  # bare stones showing through
        a, z = rng.uniform(-2.2, 2.2), rng.uniform(4, zt - 4)
        o = rock(s, (0, 0, 0), (rng.uniform(1.2, 1.9), 0.5, rng.uniform(0.7, 1.0)), NIGHT[rng.integers(3)], 0.12, 0.05)
        o.matrix_world = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0, -R - 0.12, z))
    for a, z in ((0, 9.0), (0, 17.0), (-1.15, 13.6), (1.15, 13.6)):
        k = Set((0, 0, 0), math.degrees(a))
        gothic(k, 0, z, -R - 0.35, 2.3, 4.6, PANE if (a > 0) else None)
    for i in range(14):  # corbels
        a = 2 * math.pi * i / 14
        o = rock(s, (0, 0, 0), (0.8, 1.2, 1.3), NIGHT[i % 3], 0.12, 0.04)
        o.matrix_world = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0, -R - 0.45, zt - 2.4))
    n, rows = 16, 10
    rad = lambda t: (R + 2.4) * (1 - t) ** 1.25 + 0.12
    ctr = lambda t: Vector((1.9 * t ** 2.4, 0, zt - 0.6 + 15.0 * t))
    for j in range(rows):
        t0, t1 = j / rows, min((j + 1.12) / rows, 1)
        k = max(6, int(n * (1 - t0) + 3))
        for i in range(k):
            a0, a1 = (2 * math.pi * (i + u + 0.5 * (j % 2)) / k for u in (0.01, 0.99))
            p = lambda a, t, up: ctr(t) + Vector((math.cos(a) * rad(t), math.sin(a) * rad(t), up))
            slab(s, p(a0, t0, 0.25), p(a1, t0, 0.25), p(a1, t1, 0.06), p(a0, t1, 0.06), 0.2, DARKT[rng.integers(3)], 0.03)
    tip = ctr(1)
    s.turn(tuple(tip - Vector((0, 0, 0.3))), [(0, 0.3), (0.5, 0.2), (0.8, 0.5), (1.2, 0.45), (3.0, 0.04), (3.0, 0)], IRON, 10)


PIECES = dict(t_tree=(t_tree, 3200), t_pine=(t_pine, 2600), t_bush=(t_bush, 1400), t_fountain=(t_fountain, 5200), t_stall=(t_stall, 1600),
              t_cloth1=(lambda: canopy("blue"), 1500), t_cloth2=(lambda: canopy("red"), 1500), t_cloth3=(lambda: canopy("green"), 1500), t_cloth4=(lambda: canopy("slate"), 1500),
              t_wares1=(lambda: goods("stash"), 2600), t_wares2=(lambda: goods("merchant"), 2800), t_wares3=(lambda: goods("crafter"), 2400), t_wares4=(lambda: goods("smith"), 2600),
              t_board=(t_board, 3000), t_lamp=(t_lamp, 1800), t_bench=(t_bench, 700), t_well=(t_well, 3600), t_cart=(t_cart, 3000), t_fence=(t_fence, 420),
              t_manor=(t_manor, 7600), t_turret=(t_turret, 5200))
STACKS = {"stall%d" % i: (("t_stall", 0), ("t_cloth%d" % i, 0), ("t_wares%d" % i, 3.78)) for i in range(1, 5)}
