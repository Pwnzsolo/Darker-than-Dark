"""The crystal depths: basalt, lava and big crystals. Same rules as pieces.py: back at y = 0, facing -Y."""
import dungeon
from dungeon import *

rng = np.random.default_rng(41)


# ---------------------------------------------------------------- patterns that tile
def ember(a, d, x, y, seed, amount):
    """Lava shining through some of the gaps; d is the distance into a stone from its edge."""
    on = np.clip((pn(x, y, 4, seed) - (1 - amount)) * 6, 0, 1)
    core, halo = np.clip(1 - d / 0.004, 0, 1) * on, np.clip(1 - np.maximum(d, 0) / 0.03, 0, 1) ** 2 * on
    a = a + (srgb("d8431a") - a) * (halo * 0.75)[..., None]
    return a + (srgb("ffcf5a") - a) * core[..., None]


def basalt(n=1024):
    """Tall cracked columns, as basalt cliffs have."""
    x, y = grid2(n, n)
    wx = x + 0.014 * (pn(x, y, 8, 21) - 0.5)
    r = np.random.default_rng(6)
    w = r.uniform(0.7, 1.4, 7)
    cuts = np.concatenate([[0], np.cumsum(w / w.sum())])
    d, tone, sl = np.zeros_like(x), np.zeros_like(x), np.zeros_like(x)
    for c0, c1 in zip(cuts, cuts[1:]):
        k = r.integers(2, 4)
        h = np.concatenate([[0], np.cumsum(r.dirichlet(np.ones(k) * 6))]) + r.uniform(0, 1)
        slant = r.uniform(-0.25, 0.25)
        for a, b in zip(h, h[1:]):
            v = (y - a + slant * (wx - c0) + 0.01 * (pn(x, y, 10, 22) - 0.5)) % 1
            in_ = ((wx % 1) >= c0) & ((wx % 1) < c1) & (v < b - a)
            ex, ey = np.minimum(wx % 1 - c0, c1 - wx % 1), np.minimum(v, b - a - v)
            d[in_], tone[in_] = np.minimum(ex, ey)[in_] - 0.005, r.uniform(0, 1)
            s = np.where(ey < ex, np.where(v < b - a - v, 1, -1), np.where(wx % 1 - c0 < c1 - wx % 1, 0.6, -0.6))
            sl[in_] = s[in_]
    a = paint_stone(d, sl, tone, x, y, ("54465e", "7a6882"), "1c1420", 0.0, 60)
    return ember(a, d, x, y, 63, 0.42)


def crust(n=1024):
    """Cooled plates over lava."""
    x, y = grid2(n, n)
    wx, wy = x + 0.035 * (pn(x, y, 7, 31) - 0.5), y + 0.035 * (pn(x, y, 7, 32) - 0.5)
    r = np.random.default_rng(15)
    P = [((i + 0.5 + r.uniform(-0.4, 0.4)) / 4, (j + 0.5 + r.uniform(-0.4, 0.4)) / 4, r.uniform(0, 1)) for i in range(4) for j in range(4)]
    A = [(px + i, py + j, t) for px, py, t in P for i in (-1, 0, 1) for j in (-1, 0, 1)]
    k = np.stack([np.hypot(wx - p[0], wy - p[1]) for p in A]).argmin(0)
    px, py, tn = (np.array([p[c] for p in A])[k] for c in range(3))
    d, sl = np.full_like(x, 9), np.zeros_like(x)
    for qx, qy, _ in A:
        L = np.hypot(qx - px, qy - py)
        with np.errstate(divide="ignore", invalid="ignore"):
            nx, ny = (qx - px) / L, (qy - py) / L
            e = ((px + qx) / 2 - wx) * nx + ((py + qy) / 2 - wy) * ny
        e = np.where(L < 1e-6, 9, e)
        near = e < d
        d, sl = np.where(near, e, d), np.where(near, -(np.nan_to_num(nx) * 0.5 + np.nan_to_num(ny) * 0.85), sl)
    a = paint_stone(d - 0.006, sl, tn, x, y, ("5a4a5c", "80697c"), "20161f", 0.0, 80)
    return ember(a, d - 0.006, x, y, 84, 0.5)


PATTERNS = dict(basalt=basalt, crust=crust)

# ---------------------------------------------------------------- materials
BAS = [ramp("basalt%d" % i, a, b, 0.85) for i, (a, b) in enumerate((("493d54", "75647f"), ("544660", "82708a"), ("40354b", "685872")))]
LAVA = ramp("lava", "f04a12", "ffd257", 0.6, (1.6, 1.6, 1.6), 0.15)
B_ = lambda: BAS[rng.integers(3)]


def crystals(name, specs, lo, hi, voxel=0.035, dark="1f7fb8", light="b4faff"):
    """A cluster of cut crystals: specs are (foot, direction, length, radius)."""
    c = Clay(lo, hi, voxel, "4fd8f0")
    z0, z1 = 9e9, -9e9
    for i, (a, d, L, r) in enumerate(specs):
        a, d = V(*a), V(*d) / np.linalg.norm(d)
        c.add(gem(a, a + d * L, r, 0.3, 6, i * 0.7), 0.004)
        z0, z1 = min(z0, a[2]), max(z1, (a + d * L)[2])
    S = V(-0.45, -0.5, 0.74)

    def paint(p, k, n):
        t = np.clip((p[:, 2:3] - z0) / (z1 - z0), 0, 1)
        vein = np.clip((noise(p, (3, 3, 1), 3) - 0.58) * 4, 0, 1)[:, None] * 0.35
        return (rgb(dark) * (1 - t) + rgb(light) * t) * (0.7 + 0.5 * np.clip(n @ S, -0.4, 1)[:, None]) + vein

    c.mesh(name + str(rng.integers(1e6)), paint, 0.12)


CYAN, VIOLET = dict(dark="1f7fb8", light="b4faff"), dict(dark="6a24c0", light="f0b8ff")


def lump(s, c, size, seed=0, voxel=0.07, glow=True):
    """A weathered rock with chipped faces and, here and there, a glowing crack."""
    h = V(*size) / 2
    k = Clay(-h * 1.3, h * 1.3, voxel, "5f5068")
    f0, lo, hi = box((0, 0, 0), h, float(h.min()) * 0.5)
    cuts = [(d / np.linalg.norm(d), rng.uniform(0.72, 0.95)) for d in rng.normal(size=(12, 3)).astype(np.float32)]

    def f(p):
        d = f0(p)
        for n, w in cuts:
            d = np.maximum(d, ((p / h) @ n - w * float(np.abs(n).sum()) * 0.75) * float(h.min()))
        return d

    k.add((f, lo, hi), 0.02)

    def paint(p, q, n):
        g = 0.62 + noise(p, 1.6, seed) * 0.35 + noise(p, 7) * 0.25
        a = np.abs(noise(p + 0.15 * noise(p, 4)[:, None], 1.1, seed) - 0.5) / 1.1
        on = (noise(p, 0.6, seed + 3) > 0.55) * glow
        q = q * g[:, None] * (0.85 + 0.3 * np.clip(n[:, 2:3], 0, 1))
        q = q + (rgb("d8431a") - q) * (np.clip(1 - a / 0.05, 0, 1) * on * 0.8)[:, None]
        return q + (rgb("ffcf5a") - q) * (np.clip(1 - a / 0.018, 0, 1) * on)[:, None]

    o = k.mesh("Lump%d" % rng.integers(1e6), paint, 0.85)
    o.matrix_world = Matrix.Translation(c)
    return s._put(o)


# ---------------------------------------------------------------- pieces
def c_base():
    """Ten studs of broken basalt along a wall, with a few small crystals."""
    s = Set()
    x = -5.0
    for i, w in enumerate((1.5, 1.8, 1.3, 2.0, 1.6, 1.8)):
        h = (1.5, 0.9, 1.9, 1.1, 1.6, 0.8)[i]
        rock(s, (x + w / 2, -0.35, h / 2), (w, 0.8 + (i % 3) * 0.2, h), B_(), 0.12, 0.09)
        x += w
    crystals("a", [((-3.0, -0.6, 0.7), (0.2, -0.5, 1), 0.95, 0.17), ((-3.3, -0.55, 0.6), (-0.4, -0.4, 0.9), 0.7, 0.13), ((3.6, -0.7, 0.7), (0.1, -0.5, 1), 0.9, 0.16), ((3.95, -0.65, 0.6), (0.6, -0.4, 0.8), 0.6, 0.11)], (-4.2, -1.7, 0.3), (4.9, 0, 2.2), **VIOLET)


def c_top():
    """Ten studs of rough ceiling edge with hanging points."""
    s = Set()
    x = -5.0
    for i, w in enumerate((2.1, 1.7, 2.3, 1.8, 2.1)):
        rock(s, (x + w / 2, -0.45, 1.35), (w, 1.0 + (i % 2) * 0.35, 1.1 + (i % 3) * 0.12), B_(), 0.12, 0.08)
        x += w
    for x, y, L, r in ((-4.1, -0.5, 1.5, 0.36), (-2.9, -0.4, 0.8, 0.24), (-0.6, -0.55, 1.75, 0.4), (0.5, -0.45, 0.9, 0.25), (2.6, -0.5, 1.3, 0.34), (4.0, -0.4, 0.75, 0.24)):
        s.turn((x, y, 0.95 - L), [(0, 0), (0.05, r * 0.12), (L * 0.35, r * 0.4), (L * 0.6, r * 0.55), (L, r), (L, 0)], B_(), 7)


def c_arch():
    """Leaning basalt blocks round an opening 8 wide and 10 high in a wall 2 thick, seen from both rooms."""
    s = Set()
    for x in (-1, 1):
        z = 0.0
        for i, h in enumerate((2.2, 1.9, 2.1, 1.8)):
            w = 1.7 - 0.12 * i
            rock(s, (x * (3.85 + w / 2 - 0.1 * i), 0, z + h / 2), (w, 3.2 - 0.12 * i, h + 0.05), B_(), 0.14, 0.12)
            z += h
        rock(s, (x * 3.35, 0, 8.75), (2.0, 2.9, 1.7), B_(), 0.14, 0.1, r=-0.6 * x)
        rock(s, (x * 4.1, 0, 9.9), (2.0, 1.96, 1.6), B_(), 0.05, 0.02)
        rock(s, (x * 1.6, 0, 9.95), (2.3, 3.0, 1.5), B_(), 0.14, 0.1, r=-0.22 * x)
    rock(s, (0, 0, 10.45), (1.7, 3.5, 2.0), B_(), 0.14, 0.1)
    for y in (-1, 1):
        crystals("k", [((0, y * 1.5, 10.4), (0, y * 0.9, 1), 1.7, 0.3), ((-0.45, y * 1.4, 10.3), (-0.8, y * 0.7, 0.8), 1.15, 0.2), ((0.45, y * 1.4, 10.3), (0.8, y * 0.7, 0.8), 1.25, 0.21)], (-1.7, y * 2.1 - 1.2, 9.9), (1.7, y * 2.1 + 1.2, 12.2), **CYAN)
        x = 4.7 * y
        crystals("f", [((x, y * 1.5, 0), (0.1, y * 0.5, 1), 2.0, 0.3), ((x + 0.35, y * 1.6, 0), (0.7, y * 0.5, 0.9), 1.2, 0.2), ((x - 0.4, y * 1.6, 0), (-0.6, y * 0.6, 0.9), 1.0, 0.18)], (x - 1.4, y * 2.0 - 1.0, -0.05), (x + 1.6, y * 2.0 + 1.0, 2.2), **VIOLET)


def c_pillar():
    """A bundle of six-sided basalt columns with crystals growing out of the breaks."""
    s = Set()
    for i, (x, y, h, r) in enumerate(((0, 0, 14, 0.95), (1.1, 0.3, 6.2, 0.7), (-1.0, 0.55, 8.6, 0.72), (0.35, -1.1, 4.6, 0.68), (-0.85, -0.75, 3.0, 0.62), (0.45, 1.15, 5.2, 0.66), (1.35, -0.7, 2.0, 0.55), (-1.6, -0.1, 1.6, 0.5))):
        a0 = rng.uniform(0, 1)
        z = 0
        while z < h - 0.2:
            L = min(rng.uniform(1.6, 2.6), h - z)
            bm = bmesh.new()
            j = rng.uniform(0.94, 1.04)
            lo = [bm.verts.new((x + math.cos(a0 + k * math.pi / 3) * r * j, y + math.sin(a0 + k * math.pi / 3) * r * j, z)) for k in range(6)]
            hi = [bm.verts.new((v.co.x, v.co.y, z + L - 0.03 + (rng.uniform(-0.18, 0.1) if z + L >= h and h < 14 else 0))) for v in lo]
            for k in range(6):
                bm.faces.new((lo[k], lo[(k + 1) % 6], hi[(k + 1) % 6], hi[k]))
            bm.faces.new(lo[::-1]), bm.faces.new(hi)
            s._put(obj("column", bm, B_(), 0.07))
            z += L
    crystals("p", [((1.0, 0.1, 6.0), (0.4, -0.3, 1), 1.9, 0.3), ((1.4, 0.5, 6.0), (0.9, 0.3, 0.8), 1.2, 0.2), ((0.4, -1.2, 4.4), (0.1, -0.6, 1), 1.6, 0.27), ((0.0, -1.3, 4.4), (-0.6, -0.7, 0.8), 1.0, 0.18), ((-1.1, 0.6, 8.4), (-0.4, 0.2, 1), 1.6, 0.26), ((-0.9, -0.9, 2.8), (-0.3, -0.7, 1), 1.3, 0.22)], (-2.4, -2.6, 2.6), (2.9, 1.8, 10.4), 0.045, **CYAN)


def cluster(tone, seed):
    r = np.random.default_rng(seed)
    s = Set()
    sp = [((0, 0, 0.2), (0.08, 0.1, 1), 5.6, 0.72)]
    for i in range(9):
        a = i * 2.4 + seed
        k = 1 - i / 13
        sp.append(((math.cos(a) * 0.62, math.sin(a) * 0.62, 0.15), (math.cos(a) * (0.35 + 0.06 * i), math.sin(a) * (0.35 + 0.06 * i), 1), 4.3 * k * r.uniform(0.85, 1.1), 0.5 * k + 0.08))
    crystals("big", sp, (-3.2, -3.2, 0), (3.2, 3.2, 6.1), 0.05, **tone)
    for i in range(7):
        a = i * 0.9 + 0.3
        rock(s, (math.cos(a) * 1.55, math.sin(a) * 1.55, 0.25), (r.uniform(0.7, 1.2), r.uniform(0.7, 1.1), r.uniform(0.5, 0.9)), B_(), 0.12, 0.1)


def c_blue():
    cluster(CYAN, 3)


def c_violet():
    cluster(VIOLET, 5)


def c_pool():
    """A small well of lava in a ring of rocks."""
    s = Set()
    s.turn((0, 0, 0), [(0, 0), (0, 2.5), (0.3, 2.45), (0.42, 2.2), (0.42, 0)], LAVA, 28)
    for i in range(12):
        a = i * math.pi / 6
        o = rock(s, (0, 0, 0), (1.35, rng.uniform(0.7, 1.0), rng.uniform(0.7, 1.15)), B_(), 0.13, 0.1)
        o.matrix_world = Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0, -2.45, 0.42))
    b = Clay((-2, -2, 0.2), (2, 2, 1.0), 0.05, "ffb03a")
    for x, y, r in ((0.5, 0.4, 0.42), (-0.7, 0.2, 0.3), (0.1, -0.9, 0.34), (1.2, -0.6, 0.2), (-0.4, 1.2, 0.24)):
        b.add(ball((x, y, 0.42), (r, r, r * 0.7)), 0.05)
    b.mesh("Bubbles", lambda p, c, n: rgb("ffe68a") + (rgb("ff6a1a") - rgb("ffe68a")) * np.clip((p[:, 2:3] - 0.4) * 3, 0, 1), 0.5)
    for x, y, r, a in ((-1.3, -1.0, 0.5, 0.3), (1.0, 1.1, 0.6, 1.1)):  # floating crust
        o = rock(s, (x, y, 0.45), (r * 2, r * 1.5, 0.16), B_(), 0.05, 0.08)
        o.matrix_world = o.matrix_world @ Matrix.Rotation(a, 4, "Z")


def c_skull():
    """The skull of something enormous, half buried, with crystals growing through it."""
    s = Set()
    c = Clay((-2.6, -3.4, -0.05), (2.6, 2.2, 5.2), 0.045, "d8c8a4")
    c.add(ball((0, 0.4, 2.3), (1.6, 1.6, 1.5))).add(limb((0, -0.7, 1.8), (0, -2.3, 1.0), 0.95, 0.62), 0.3)
    c.add(ball((0.95, -0.75, 1.6), (0.5, 0.5, 0.4)), 0.2, sym=True)
    c.cut(ball((0.72, -1.0, 2.35), (0.46, 0.55, 0.42)), 0.12, "2c1a22", sym=True)
    c.cut(ball((0.2, -2.75, 1.4), (0.14, 0.3, 0.24)), 0.06, "2c1a22", sym=True)
    c.add(limb((0.3, -1.35, 2.72), (1.15, -0.85, 3.0), 0.24, 0.2), 0.12, sym=True)
    H = [(1.2, 0.2, 3.0), (2.0, 0.1, 3.5), (2.25, -0.4, 4.2), (1.95, -0.9, 4.75)]
    for i in range(3):
        c.add(limb(H[i], H[i + 1], 0.42 - 0.12 * i, 0.31 - 0.12 * i if i < 2 else 0.02), 0.06, "8a7460", True)
    for i in range(6):
        t = i / 5
        c.add(limb((0.62 + 0.25 * t, -2.55 + 1.5 * t, 0.75 + 0.35 * t), (0.62 + 0.25 * t, -2.65 + 1.5 * t, 0.12 + 0.2 * t), 0.14, 0.03), 0.04, "f0e4c4", True)
    c.cut(box((0, 0, -0.5), (4, 4, 0.5), 0.01), 0.02)

    def paint(p, k, n):
        q = k * (0.65 + 0.35 * noise(p, 2) + 0.2 * noise(p, 9))[:, None]
        a = np.abs(noise(p + 0.1 * noise(p, 5)[:, None], 1.8, 3) - 0.5)
        return q * np.where((a < 0.012) & (noise(p, 0.8, 5) > 0.5), 0.35, 1)[:, None]

    c.mesh("Beast", paint, 0.7)
    crystals("s", [((-0.3, 0.9, 3.3), (-0.2, 0.3, 1), 1.7, 0.32), ((0.25, 1.2, 3.1), (0.4, 0.5, 0.9), 1.2, 0.22), ((-0.9, 1.0, 3.0), (-0.8, 0.4, 0.8), 1.1, 0.2), ((-0.72, -0.75, 2.2), (-0.35, -1, 0.35), 0.85, 0.2)], (-2.3, -2.2, 1.8), (1.6, 2.6, 5.3), **VIOLET)
    for x, y, r in ((-1.7, -0.6, 0.8), (1.6, 0.9, 0.9), (0.9, -2.7, 0.6)):
        rock(s, (x, y, r * 0.35), (r * 1.3, r * 1.1, r * 0.8), B_(), 0.12, 0.1)


def c_face():
    """A demon's face cut into the wall, with lava running from its mouth."""
    s = Set()
    c = Clay((-2.6, -1.9, 0), (2.6, 0.1, 6.4), 0.045, "6a5a72")
    c.add(box((0, -0.25, 3.1), (1.9, 0.3, 2.7), 0.25))
    c.add(ball((0, -0.5, 3.3), (1.45, 0.7, 1.75)), 0.2)
    c.cut(ball((0.6, -1.15, 3.85), (0.36, 0.3, 0.2), rot(0, -18, 0)), 0.06, "ffb83a", True)
    c.add(limb((0.12, -1.2, 3.95), (1.15, -0.85, 4.5), 0.24, 0.17), 0.08, None, True)
    c.add(limb((0, -1.05, 3.9), (0, -1.4, 3.15), 0.16, 0.27), 0.1)
    c.cut(ball((0.13, -1.62, 3.05), 0.07), 0.03, "2a1c26", True)
    c.cut(ball((0, -1.0, 2.2), (0.72, 0.75, 0.5)), 0.08, "3a1418")
    for x, z, L in ((0.5, 2.62, 0.42), (0.22, 2.7, 0.26)):
        c.add(limb((x, -1.08, z), (x, -1.18, z - L), 0.11, 0.02), 0.03, "cbbccc", True)
    c.add(limb((0.52, -1.1, 1.75), (0.6, -1.24, 2.3), 0.12, 0.02), 0.03, "cbbccc", True)
    H = [(0.85, -0.7, 4.7), (1.5, -0.8, 5.05), (1.95, -0.95, 5.6), (1.85, -1.1, 6.2)]
    for i in range(3):
        c.add(limb(H[i], H[i + 1], 0.32 - 0.09 * i, 0.23 - 0.09 * i if i < 2 else 0.02), 0.06, None, True)
    c.add(ball((1.4, -0.6, 2.9), (0.3, 0.3, 0.6)), 0.15, None, True)
    c.mesh("Face", lambda p, k, n: k * (0.62 + 0.35 * noise(p, 2) + 0.25 * noise(p, 9))[:, None], 0.85)
    l = Clay((-1.1, -1.9, 0), (1.1, -0.2, 2.7), 0.04, "ff8a2a")
    l.add(ball((0, -0.95, 2.0), (0.62, 0.5, 0.2)))
    for x, r in ((-0.28, 0.2), (0.05, 0.27), (0.34, 0.17)):
        l.add(limb((x, -1.25, 2.0), (x * 1.05, -1.42, 1.5), r, r * 0.95), 0.12).add(limb((x * 1.05, -1.42, 1.5), (x * 1.2, -1.42, 0.25 + abs(x)), r * 0.95, r * 0.8), 0.12)
    l.mesh("Lava", lambda p, k, n: rgb("ffdf6a") + (rgb("ee4a10") - rgb("ffdf6a")) * np.clip(noise(p, (5, 5, 1.6)) * 1.6 - 0.4, 0, 1)[:, None], 0.5)
    rock(s, (0, -1.1, 0.25), (2.6, 2.0, 0.5), B_(), 0.12, 0.08)


def c_fall():
    """A crack in the wall with lava pouring down behind it."""
    s = Set()
    bm = bmesh.new()
    g = [[bm.verts.new((-1.5 + 3 * i / 12, -0.18 - 0.1 * math.sin(i * 1.7) - 0.05 * math.sin(j), 0.4 + 8.2 * j / 10)) for j in range(11)] for i in range(13)]
    for i in range(12):
        for j in range(10):
            bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    m = ramp("fall", "e8400e", "ffdc62", 0.5, (2.4, 2.4, 0.35), 0.15)
    s._put(obj("fall", bm, m, 0, True))
    for x in (-1, 1):
        z = 0
        for i, h in enumerate((1.8, 1.5, 2.0, 1.6, 1.7)):
            w = (1.5, 1.2, 1.6, 1.2, 1.9)[i]
            rock(s, (x * (1.05 + w / 2 + (0.15, 0.25, 0.05, 0.2, -0.25)[i]), -0.4, z + h / 2), (w, 1.0 + 0.2 * (i % 2), h + 0.05), B_(), 0.13, 0.12)
            z += h
    rock(s, (0, -0.45, 9.0), (2.6, 1.1, 1.0), B_(), 0.13, 0.1)
    s.turn((0, -1.0, 0), [(0, 0), (0, 1.5), (0.22, 1.42), (0.3, 1.2), (0.3, 0)], LAVA, 20)
    for i in range(6):
        a = math.pi + 0.25 + i * 0.53
        rock(s, (math.cos(a) * 1.6, -1.0 + math.sin(a) * 1.5, 0.3), (0.8, 0.7, rng.uniform(0.5, 0.85)), B_(), 0.12, 0.1)


def c_anvil():
    """A demon smith's anvil with a glowing blade, and a hammer leaning on it."""
    s = Set()
    lump(s, (0, 0, 0.75), (2.6, 2.0, 1.6), 4)
    a = Clay((-2.2, -1.0, 1.3), (2.2, 1.0, 3.2), 0.035, "46434e")
    a.add(box((0, 0, 1.65), (0.9, 0.6, 0.2), 0.08)).add(box((0, 0, 2.05), (0.5, 0.4, 0.4), 0.1), 0.15).add(box((0.05, 0, 2.6), (1.15, 0.52, 0.28), 0.06), 0.1)
    a.add(limb((-1.0, 0, 2.62), (-2.0, 0, 2.75), 0.33, 0.05), 0.06)
    a.mesh("Anvil", lambda p, k, n: k * (0.6 + 0.4 * noise(p, 4) + 0.25 * noise(p, 14) + 0.35 * np.clip(n[:, 2], 0, 1))[:, None], 0.4, 0.8)
    b = Clay((-1.0, -0.9, 2.8), (2.6, 0.9, 3.2), 0.025, "ff7a1e")
    b.add(box((0.55, -0.05, 2.95), (1.15, 0.2, 0.05), 0.03, rot(0, 0, 14))).add(limb((1.6, 0.21, 2.95), (2.1, 0.33, 2.95), 0.09, 0.09), 0.03, "3a2a24")
    b.mesh("Blade", lambda p, k, n: np.where((p[:, 0] > 1.62)[:, None], k, rgb("ffe27a") + (rgb("f04a12") - rgb("ffe27a")) * np.clip(0.6 - p[:, :1] * 0.5 + 0.4 * noise(p, 5)[:, None], 0, 1)), 0.5)
    beam(s, (1.7, -1.3, 0), (1.15, -0.55, 2.9), 0.17, 0.17, OAKS["z"])
    o = s.box((1.12, -0.52, 2.95), (1.15, 0.55, 0.6), RUST, 0.08)
    o.matrix_world = o.matrix_world @ Matrix.Rotation(-0.25, 4, "X")
    for x in (0.65, 1.6):
        s.box((x, -0.52, 2.95), (0.12, 0.66, 0.7), STEEL, 0.05)


PIECES = dict(c_base=(c_base, 900), c_top=(c_top, 800), c_arch=(c_arch, 3600), c_pillar=(c_pillar, 3000), c_blue=(c_blue, 1500), c_violet=(c_violet, 1500),
              c_pool=(c_pool, 2200), c_skull=(c_skull, 4000), c_face=(c_face, 3600), c_fall=(c_fall, 2200), c_anvil=(c_anvil, 3000))
