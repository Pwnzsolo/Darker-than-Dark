"""The goblin dungeon's furniture and its stone patterns. Same rules as pieces.py: back at y = 0, facing -Y."""
from house import *

rng = np.random.default_rng(23)


# ---------------------------------------------------------------- patterns that tile
def pn(x, y, k, seed=0):
    """Smooth noise that repeats every 1 in x and y, with k cells across."""
    t = np.random.default_rng(seed).random((k, k))
    u, v = x * k, y * k
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    f, g = u - i, v - j
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    a = t[j % k, i % k] * (1 - f) + t[j % k, (i + 1) % k] * f
    b = t[(j + 1) % k, i % k] * (1 - f) + t[(j + 1) % k, (i + 1) % k] * f
    return a * (1 - g) + b * g


def paint_stone(d, slope, tone, x, y, cols, gap, moss, seed):
    """d: distance inside a stone from its edge; slope: how much its edge faces the light (up and left)."""
    base = srgb(cols[0]) * (1 - tone[..., None]) + srgb(cols[1]) * tone[..., None]
    grit = 0.86 + 0.18 * pn(x, y, 24, seed) + 0.12 * pn(x, y, 160, seed + 1)
    rim = np.clip(1 - d / 0.016, 0, 1)
    a = base * grit[..., None] * (1 + 0.38 * rim * slope)[..., None]
    m = np.clip((pn(x, y, 7, seed + 2) * 0.7 + pn(x, y, 40, seed + 3) * 0.3 - 0.6) * 9, 0, 1) * np.clip(1.15 - d / 0.035, 0, 1) * moss
    a = a * (1 - m[..., None]) + srgb("5f7f3c") * (0.75 + 0.5 * pn(x, y, 90, seed + 4))[..., None] * m[..., None]
    k = np.clip(d / 0.004 + 0.5, 0, 1)[..., None]
    return srgb(gap) * (0.8 + 0.4 * pn(x, y, 60, seed + 5))[..., None] * (1 - k) + a * k


def masonry(n=1024):
    x, y = grid2(n, n)
    wx, wy = x + 0.012 * (pn(x, y, 9, 1) - 0.5), y + 0.012 * (pn(x, y, 9, 2) - 0.5)
    rows = np.array([0, 0.17, 0.36, 0.5, 0.69, 0.84, 1.0])
    d, tone, sl = np.zeros_like(x), np.zeros_like(x), np.zeros_like(x)
    r = np.random.default_rng(4)
    for a, b in zip(rows, rows[1:]):
        w = r.uniform(0.7, 1.4, 4)
        cuts = np.concatenate([[0], np.cumsum(w / w.sum())]) + r.uniform(0, 1)
        for c0, c1 in zip(cuts, cuts[1:]):
            u = (wx - c0) % 1
            in_ = (u < c1 - c0) & ((wy % 1) >= a) & ((wy % 1) < b)
            ex, ey = np.minimum(u, c1 - c0 - u), np.minimum(wy % 1 - a, b - wy % 1)
            q = 0.028  # rounded corners
            e = np.where((ex < q) & (ey < q), q - np.hypot(q - ex, q - ey), np.minimum(ex, ey)) - 0.007
            s = np.where(ey < ex, np.where(wy % 1 - a < b - wy % 1, 1, -1), np.where(u < c1 - c0 - u, 0.5, -0.5))
            d[in_], tone[in_], sl[in_] = e[in_], r.uniform(0, 1), s[in_]
    return paint_stone(d, sl, tone, x, y, ("66727c", "8a949a"), "2b3138", 0.9, 10)


def flagstones(n=1024):
    x, y = grid2(n, n)
    wx, wy = x + 0.02 * (pn(x, y, 8, 3) - 0.5), y + 0.02 * (pn(x, y, 8, 4) - 0.5)
    r = np.random.default_rng(9)
    P = [((i + 0.5 + r.uniform(-0.33, 0.33)) / 4, (j + 0.5 + r.uniform(-0.33, 0.33)) / 4, r.uniform(0, 1)) for i in range(4) for j in range(4)]
    A = [(px + i, py + j, t) for px, py, t in P for i in (-1, 0, 1) for j in (-1, 0, 1)]
    D = np.stack([np.hypot(wx - p[0], wy - p[1]) for p in A])
    k = D.argmin(0)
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
    return paint_stone(d - 0.006, sl, tn, x, y, ("6c6a68", "8d8a82"), "2a2c2c", 1.0, 30)


PATTERNS = dict(masonry=masonry, flagstones=flagstones)


# ---------------------------------------------------------------- materials
def ramp(name, lo, hi, rough, scale=(2, 2, 2), bump=0.3, metal=0.0, detail=7):
    m = mat(name, lo, rough, metal, wood=True)
    n = m.node_tree.nodes
    next(x for x in n if x.type == "MAPPING").inputs["Scale"].default_value = scale
    next(x for x in n if x.type == "TEX_NOISE").inputs["Detail"].default_value = detail
    r = next(x for x in n if x.type == "VALTORGB").color_ramp.elements
    r[0].color, r[1].color = (*rgb(lo), 1), (*rgb(hi), 1)
    next(x for x in n if x.type == "BUMP").inputs["Strength"].default_value = bump
    return m


STONES = [ramp("stone%d" % i, a, b, 0.9) for i, (a, b) in enumerate((("56616b", "828d94"), ("616b70", "959c9c"), ("4c5660", "737e88")))]
OAKS = {k: ramp("oak" + k, "4a2f1c", "94653a", 0.7, s, 0.2) for k, s in (("x", (0.7, 7, 7)), ("y", (7, 0.7, 7)), ("z", (7, 7, 0.7)))}
RUST = ramp("rust", "39363a", "7a4a2c", 0.6, (3, 3, 3), 0.2, 0.7)
STEEL = ramp("steel", "7d8894", "b4bec6", 0.35, (4, 4, 4), 0.08, 0.9)
ROPE = ramp("rope", "8a6b40", "c4a068", 0.95, (20, 20, 20), 0.4)
SACK = ramp("sack", "8f7448", "bfa26c", 0.95, (14, 14, 14), 0.25)
BONE = ramp("bone", "bfae8a", "efe6cc", 0.6, (5, 5, 5), 0.1)
GREENC = ramp("goblin cloth", "3f7a35", "6cab4c", 0.9, (6, 6, 6), 0.15)
CREAM = mat("cream paint", "efe3b8", 0.9)
REDC = ramp("red cloth", "8a2a24", "bd4632", 0.9, (6, 6, 6), 0.15)
BREW = ramp("brew", "3fae35", "b6f25a", 0.2, (3, 3, 3), 0.1)


def rock(s, c, size, m=None, bevel=0.09, j=0.05, r=0.0):
    """A hand-cut block: a box with uneven corners."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector([v.co[i] * size[i] + rng.uniform(-j, j) for i in range(3)])
    o = obj("rock", bm, m or STONES[rng.integers(3)], min(bevel, min(size) * 0.4), at=c)
    if r:
        o.matrix_world = o.matrix_world @ Matrix.Rotation(r, 4, "Y")
    return s._put(o)


def beam(s, a, b, w, d, m=None, bevel=0.05, up=(0, 0, 1)):
    """A squared timber from a to b."""
    a, b = Vector(a), Vector(b)
    L = (b - a).length
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * w + rng.uniform(-0.02, 0.02), v.co.y * d + rng.uniform(-0.02, 0.02), v.co.z * L))
    o = obj("beam", bm, m or OAKS["z"], bevel)
    q = (b - a).to_track_quat("Z", "Y")
    o.matrix_world = Matrix.Translation((a + b) / 2) @ q.to_matrix().to_4x4()
    return s._put(o)


def moss(lo, hi, spots, seed=0):
    """Soft green clumps with little leaves on top."""
    c = Clay(lo, hi, 0.05, "5d8a38")
    for x, y, z, r in spots:
        c.add(ball((x, y, z), (r, r * 0.75, r * 0.58)), 0.14)
        for _ in range(9):
            a, q = rng.uniform(0, 6.28), rng.uniform(0, r * 0.8)
            c.add(ball((x + math.cos(a) * q, y + math.sin(a) * q * 0.7, z + r * rng.uniform(0.1, 0.45)), r * rng.uniform(0.22, 0.4)), 0.06)
    c.mesh("Moss%d" % rng.integers(1e6), lambda p, k, n: k * (0.55 + 0.7 * noise(p, 7) + 0.35 * n[:, 2])[:, None], 0.95)


def bone(s, a, b, r=0.07):
    a, b = V(*a), V(*b)
    c = Clay(np.minimum(a, b) - r * 4, np.maximum(a, b) + r * 4, max(0.022, r * 0.32), "e2d6b6")
    c.add(limb(a, b, r, r), 0.02)
    w = np.cross(b - a, V(0.2, 0.3, 1))
    w = w / np.linalg.norm(w) * r * 0.9
    for e in (a, b):
        c.add(ball(e + w, r * 1.35), 0.04), c.add(ball(e - w, r * 1.35), 0.04)
    o = c.mesh("Bone", lambda p, k, n: k * (0.75 + 0.35 * noise(p, 9))[:, None], 0.6)
    s._put(o)


def skull(s, at, rz=0, k=1.0):
    c = Clay((-0.6, -0.7, -0.6), (0.6, 0.6, 0.7), 0.028, "e6dabb")
    c.add(ball((0, 0.05, 0.12), (0.44, 0.5, 0.42))).add(box((0, -0.32, -0.2), (0.25, 0.2, 0.2), 0.1), 0.12)
    c.add(ball((0.27, -0.27, -0.03), (0.14, 0.14, 0.09)), 0.08, sym=True)
    c.cut(ball((0.17, -0.45, 0.08), (0.125, 0.16, 0.14)), 0.03, "2a1c18", sym=True)
    c.cut(ball((0, -0.52, -0.1), (0.05, 0.1, 0.07)), 0.02, "2a1c18")
    for x in (-0.16, -0.055, 0.055, 0.16):
        c.add(box((x, -0.47, -0.4), (0.045, 0.045, 0.075), 0.03), 0.015, "f3ead0")
    o = c.mesh("Skull", lambda p, q, n: q * (0.75 + 0.35 * noise(p, 6))[:, None], 0.6)
    o.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(math.radians(rz), 4, "Z") @ Matrix.Scale(k, 4)
    s._put(o)


def mushrooms(s, at, n=4, spread=0.5, col="e8503a"):
    c = Clay((-1.3, -1.3, -0.1), (1.3, 1.3, 1.5), 0.028, "f0e2c0")
    for i in range(n):
        a = i * 2.4
        x, y = math.cos(a) * spread * (0.3 + i / n), math.sin(a) * spread * (0.3 + i / n)
        h = 0.95 - i * 0.16
        c.add(limb((x, y, 0), (x * 1.15, y * 1.15, h), 0.09, 0.065), 0.03)
        r = 0.36 - i * 0.045
        t = (x * 1.15, y * 1.15, h)
        c.add(ball(t, (r, r, r * 0.72)), 0.02, col)
        c.cut(box((t[0], t[1], t[2] - r * 0.6), (r * 1.1, r * 1.1, r * 0.5), 0.02), 0.04, "f0e2c0")
        c.add(limb((x, y, 0), t, 0.09, 0.065), 0.03, "f0e2c0")
        for q in range(5):
            b = q * 1.26 + i
            c.add(ball((t[0] + math.cos(b) * r * 0.62, t[1] + math.sin(b) * r * 0.62, t[2] + r * 0.52), r * 0.13), 0.008, "fff6dc")
    o = c.mesh("Mushrooms", lambda p, k, nn: k * (0.8 + 0.3 * noise(p, 8))[:, None], 0.5)
    o.matrix_world = Matrix.Translation(at)
    s._put(o)


def nail(s, c, r=0.07):
    s.turn(c, [(0, r), (r * 0.5, r * 0.8), (r * 0.8, 0)], RUST, 8, "Y")


# ---------------------------------------------------------------- pieces
def d_base():
    """Ten studs of rough footing stones along a wall."""
    s = Set()
    x = -5.0
    ws = [1.7, 1.2, 1.9, 1.4, 2.1, 1.7]
    for i, w in enumerate(ws):
        h = 1.25 + (i * 37 % 5) * 0.11
        rock(s, (x + w / 2, -0.3, h / 2), (w - 0.05, 0.75 + (i % 3) * 0.12, h), j=0.04)
        x += w
    moss((-5, -1.1, 0), (5, 0.1, 2.2), [(-3.2, -0.45, 1.35, 0.42), (-2.6, -0.55, 1.3, 0.3), (1.9, -0.5, 1.5, 0.45), (0.2, -0.75, 0.1, 0.4), (4.0, -0.75, 0.1, 0.35)])


def d_beam():
    """Ten studs of ceiling timber on two brackets."""
    s = Set()
    beam(s, (-5, -0.4, 1.0), (5, -0.4, 1.0), 0.8, 0.8)
    for x in (-2.5, 2.5):
        beam(s, (x, -0.3, -0.9), (x, -0.3, 1.5), 0.6, 0.6)
        beam(s, (x, -0.35, -0.7), (x, -1.35, 0.95), 0.34, 0.36)
        beam(s, (x, 0, 1.25), (x, -1.9, 1.25), 0.55, 0.5)
        s.box((x, -0.84, 1.0), (0.74, 0.1, 0.24), RUST, 0.03)
        for dx in (-0.24, 0.24):
            nail(s, (x + dx, -0.88, 1.0))


def d_arch():
    """Stone arch for an opening 8 wide and 10 high in a wall 2 thick, seen from both rooms."""
    s = Set()
    for x in (-1, 1):
        z = 0.0
        for i, h in enumerate((1.5, 1.2, 1.4, 1.1, 1.3)):
            w = 1.35 if i % 2 == 0 else 1.0
            rock(s, (x * (3.72 + w / 2), 0, z + h / 2), (w, 3.0 + (i % 2) * 0.12, h - 0.04))
            z += h
        rock(s, (x * 3.95, 0, 9.95), (1.9, 1.96, 1.5), j=0.02)  # fills the corner of the square opening
    # the arch springs at 6.5 and peaks just under 10
    n = 9
    for i in range(n):
        a = math.pi * (i + 0.5) / n
        R = 4.35
        c = (math.cos(a) * R, 0, 6.5 + math.sin(a) * R * 0.86)
        key = i == n // 2
        o = rock(s, c, (1.62 if not key else 1.75, 3.0 if not key else 3.35, 1.05 if not key else 1.8), r=-a + math.pi / 2)
    for y in (-1, 1):
        skull(s, (0, y * 1.75, 10.85), 0 if y < 0 else 180, 1.15)
        moss((-5.6, y * 1.4 - 0.8, 5.5), (5.6, y * 1.4 + 0.8, 11.6), [(-3.6, y * 1.3, 9.75, 0.5), (-3.0, y * 1.3, 10.1, 0.4), (3.9, y * 1.35, 9.2, 0.42), (-4.9, y * 1.35, 6.6, 0.4)])
    for x, y in ((-4.6, -1.8), (4.7, 1.8)):
        mushrooms(s, (x, y, 0), 3, 0.35)


def d_pillar():
    s = Set()
    rock(s, (0, 0, 0.45), (3.0, 3.0, 0.9), j=0.06)
    z = 0.9
    for i, h in enumerate((1.9, 1.6, 2.0, 1.7, 1.9, 1.6)):
        w = 2.1 - 0.03 * i
        if i % 2:
            rock(s, (-w / 4, 0, z + h / 2), (w / 2 - 0.03, w, h - 0.04)), rock(s, (w / 4, 0, z + h / 2), (w / 2 - 0.03, w, h - 0.04))
        else:
            rock(s, (0, 0, z + h / 2), (w, w, h - 0.04))
        z += h
    rock(s, (0, 0, z + 0.4), (2.6, 2.6, 0.8)), rock(s, (0, 0, z + 1.15), (3.1, 3.1, 0.7 + (14 - z - 1.5)))
    for h in (3.6, 8.6):
        s.box((0, 0, h), (2.3, 2.3, 0.3), RUST, 0.05)
        for q in (-0.7, 0, 0.7):
            nail(s, (q, -1.17, h))
    for i in range(7):  # hanging chain
        s_ = Clay((-0.3, -0.3, -0.3), (0.3, 0.3, 0.3), 0.025, "5a4a40")
        s_.add(ring((0, 0, 0), 0.15, 0.045, rot(90, 0, 0) if i % 2 else rot(0, 90, 0)), 0.01)
        o = s_.mesh("Link", None, 0.5, 0.8)
        o.matrix_world = Matrix.Translation((0, -1.3, 8.35 - i * 0.24)) @ Matrix.Scale(1.0, 4)
    moss((-2, -2, 0.4), (2, 2, 1.6), [(-1.1, -1.2, 0.95, 0.45), (1.2, -1.1, 0.95, 0.35), (1.1, 1.2, 0.95, 0.45)])
    mushrooms(s, (1.75, -1.3, 0), 4, 0.4)


def d_barrel():
    s = Set()
    R = lambda z: 1.02 + 0.26 * math.sin(math.pi * z / 3)
    n = 14
    for i in range(n):
        a = 2 * math.pi * i / n
        bm = bmesh.new()
        rows = []
        w = math.pi / n * 0.985
        for z in np.linspace(0, 3, 7):
            r, dz = R(z), rng.uniform(0, 0.05) if z in (0, 3) else 0
            rows.append([bm.verts.new((math.cos(a + q * w) * rr, math.sin(a + q * w) * rr, z - dz)) for q, rr in ((-1, r), (0, r + 0.02), (1, r), (1, r - 0.16), (-1, r - 0.16))])
        for p, q in zip(rows, rows[1:]):
            for k in range(5):
                bm.faces.new((p[k], p[(k + 1) % 5], q[(k + 1) % 5], q[k]))
        bm.faces.new(rows[0][::-1]), bm.faces.new(rows[-1])
        s._put(obj("stave", bm, OAKS["z"], 0.02))
    s.turn((0, 0, 2.72), [(0, 0), (0, 0.98), (0.1, 0.98), (0.1, 0)], OAKS["x"], 20)
    for z in (0.4, 1.05, 1.95, 2.6):
        r = R(z) + 0.02
        s.turn((0, 0, z - 0.11), [(0, r - 0.05), (0, r + 0.05), (0.22, r + 0.05), (0.22, r - 0.05)], RUST, 24)


def crate(s, c, w, rz=0):
    k = Set(c, rz)
    k.box((0, 0, w / 2), (w * 0.94, w * 0.94, w * 0.94), OAKS["x"], 0.02)
    for i in range(4):
        z = w * (0.14 + i * 0.24)
        for y in (-1, 1):
            beam(k, (-w * 0.46, y * w * 0.47, z), (w * 0.46, y * w * 0.47, z), w * 0.215, 0.1, bevel=0.03)
            beam(k, (y * w * 0.47, -w * 0.46, z), (y * w * 0.47, w * 0.46, z), 0.1, w * 0.215, bevel=0.03)
        beam(k, (-w * 0.46, w * (-0.36 + i * 0.24), w * 0.98), (w * 0.46, w * (-0.36 + i * 0.24), w * 0.98), 0.1, w * 0.22, bevel=0.03)
    for x in (-1, 1):
        for y in (-1, 1):
            beam(k, (x * w * 0.46, y * w * 0.46, 0), (x * w * 0.46, y * w * 0.46, w * 1.02), w * 0.15, w * 0.15, bevel=0.04)
    beam(k, (-w * 0.36, -w * 0.53, w * 0.12), (w * 0.36, -w * 0.53, w * 0.88), 0.09, w * 0.14, bevel=0.03)


def d_crates():
    s = Set()
    crate(s, (-0.9, 0, 0), 2.3, 6), crate(s, (1.35, -0.25, 0), 1.8, -11), crate(s, (-0.7, 0.05, 2.38), 1.6, -16)
    b = Clay((-1.3, -1.2, 0), (1.3, 1.2, 2.1), 0.035, "a98b58")  # a tied sack on the small crate
    b.add(ball((0, 0, 0.62), (0.75, 0.62, 0.62))).add(limb((0, 0, 1.0), (0.05, 0, 1.4), 0.32, 0.17), 0.2).add(ball((0.06, 0, 1.55), (0.34, 0.26, 0.16)), 0.08)
    b.add(ring((0.03, 0, 1.33), 0.18, 0.055), 0.02, "6a4a28")
    o = b.mesh("Sack", lambda p, c, n: c * (0.6 + 0.5 * noise(p, 5) + 0.25 * noise(p, 40))[:, None], 0.95)
    o.matrix_world = Matrix.Translation((1.35, -0.25, 1.8))


def d_cauldron():
    s = Set()
    c = Clay((-2, -2, 0.2), (2, 2, 3.4), 0.045, "3a3a44")
    c.add(ball((0, 0, 1.85), (1.5, 1.5, 1.25))).cut(box((0, 0, 3.4), (2, 2, 0.75), 0.02), 0.03)
    c.add(ring((0, 0, 2.62), 1.32, 0.15), 0.06).cut(ball((0, 0, 2.6), (1.2, 1.2, 0.8)), 0.04)
    for a in (0.5, 2.6, 4.7):
        c.add(limb((math.cos(a) * 0.9, math.sin(a) * 0.9, 1.0), (math.cos(a) * 1.25, math.sin(a) * 1.25, 0.28), 0.2, 0.15), 0.1)
    for x in (-1, 1):
        c.add(ring((x * 1.6, 0, 2.1), 0.3, 0.07, rot(90, 0, 0)), 0.05)
    c.mesh("Pot", lambda p, k, n: k * (0.6 + 0.6 * noise(p, 5))[:, None] + rgb("7a4a2c") * (np.clip(noise(p, 3, 7) - 0.62, 0, 1) * 1.2)[:, None], 0.45, 0.6)
    b = Clay((-1.4, -1.4, 1.9), (1.4, 1.4, 3.1), 0.035, "5fd03e")
    b.add(ball((0, 0, 2.35), (1.24, 1.24, 0.16)))
    for x, y, r in ((0.3, 0.35, 0.3), (-0.45, -0.3, 0.24), (0.55, -0.4, 0.18), (-0.3, 0.55, 0.15), (-0.75, 0.2, 0.17), (0.05, -0.75, 0.2)):
        b.add(ball((x, y, 2.47), r), 0.06, "a8f060")
    b.mesh("Brew", lambda p, k, n: k * (0.8 + 0.4 * noise(p, 4))[:, None], 0.15, 0, 0.6)
    beam(s, (0.4, 0.3, 2.3), (1.1, 1.0, 4.4), 0.16, 0.16)
    bone(s, (-0.5, 0.2, 2.45), (-0.95, 0.5, 3.35), 0.09)
    for i in range(5):  # firewood
        a = i * 1.257 + 0.3
        beam(s, (math.cos(a) * 1.7, math.sin(a) * 1.7, 0.18), (math.cos(a + 0.3) * 0.2, math.sin(a + 0.3) * 0.2, 0.3), 0.3, 0.3, bevel=0.08)
    e = Clay((-1.2, -1.2, 0), (1.2, 1.2, 0.9), 0.04, "ff7a1a")
    for i in range(9):
        a, r = i * 0.7, 0.35 + (i % 3) * 0.2
        e.add(limb((math.cos(a) * r, math.sin(a) * r, 0.1), (math.cos(a) * r * 0.9, math.sin(a) * r * 0.9, 0.5 + (i % 4) * 0.09), 0.16, 0.02), 0.06)
    e.mesh("Embers", lambda p, k, n: rgb("ffd76a") * np.clip(1.1 - p[:, 2:3] / 0.7, 0, 1) + rgb("ff4a08") * np.clip(p[:, 2:3] / 0.7, 0, 1), 0.6, 0, 1.5)


def d_rack():
    """Weapon rack, standing against a wall."""
    s = Set()
    for x in (-2.2, 2.2):
        beam(s, (x, -0.5, 0), (x, -0.3, 5.4), 0.36, 0.36), beam(s, (x, -0.2, 0.18), (x, -1.7, 0.18), 0.4, 0.34)
    for z in (1.0, 3.9):
        beam(s, (-2.5, -0.62, z), (2.5, -0.62, z), 0.34, 0.3)
    # a notched sword, an axe, a spear and a spiked club
    beam(s, (-1.5, -0.95, 0.5), (-1.5, -0.8, 1.5), 0.13, 0.13, ROPE), s.box((-1.5, -0.8, 1.6), (0.85, 0.2, 0.18), RUST, 0.05)
    beam(s, (-1.5, -0.8, 1.65), (-1.5, -0.7, 4.7), 0.42, 0.08, STEEL, 0.035)
    s.turn((-1.5, -0.95, 0.3), [(0, 0), (0.06, 0.13), (0.2, 0.13), (0.26, 0)], RUST, 12)
    beam(s, (-0.5, -0.95, 0.3), (-0.5, -0.75, 4.9), 0.16, 0.16)
    a = Clay((-1.7, -1.1, 3.3), (0.7, -0.4, 5.1), 0.025, "8f9aa4")
    a.add(ball((-0.95, -0.77, 4.25), (0.6, 0.08, 0.68))).cut(ball((-0.72, -0.77, 5.0), 0.38), 0.02).cut(ball((-0.72, -0.77, 3.5), 0.38), 0.02).cut(box((-0.02, -0.77, 4.2), (0.42, 0.4, 1), 0.02), 0.02)
    a.add(box((-0.5, -0.77, 4.25), (0.2, 0.15, 0.24), 0.04), 0.04)
    a.mesh("Axe", lambda p, k, n: k * (0.6 + 0.5 * noise(p, 6) + 0.5 * np.clip(-p[:, 0] - 1.2, 0, 1))[:, None], 0.4, 0.8)
    beam(s, (0.6, -0.95, 0.2), (0.6, -0.72, 5.3), 0.14, 0.14)
    sp = Clay((0.2, -1.1, 5.0), (1.0, -0.3, 6.7), 0.022, "9aa6b0")
    sp.add(ball((0.6, -0.7, 5.75), (0.24, 0.06, 0.62))).add(limb((0.6, -0.7, 5.75), (0.6, -0.7, 6.5), 0.11, 0.01), 0.05)
    sp.mesh("Spear", lambda p, k, n: k * (0.7 + 0.5 * noise(p, 6))[:, None], 0.35, 0.9)
    s.turn((0.6, -0.72, 5.0), [(0, 0.1), (0.1, 0.13), (0.3, 0.13), (0.35, 0.09)], REDC, 10)
    cl = Clay((1.0, -1.3, 0.2), (2.2, -0.2, 4.9), 0.03, "7a5230")
    cl.add(limb((1.55, -0.95, 0.4), (1.55, -0.8, 2.6), 0.1, 0.16)).add(limb((1.55, -0.8, 2.6), (1.55, -0.75, 4.3), 0.2, 0.34), 0.1)
    for i in range(8):
        q, z = i * 2.4, 2.9 + i * 0.18
        d = V(math.cos(q), math.sin(q), 0.15)
        cl.add(limb(V(1.55, -0.77, z) + d * 0.2, V(1.55, -0.77, z) + d * 0.52, 0.07, 0.01), 0.01, "b8c0c8")
    cl.mesh("Club", lambda p, k, n: k * (0.6 + 0.6 * noise(p, (9, 9, 1.5)))[:, None], 0.7)


def d_banner():
    """A ragged goblin flag hung from a bone pole; the face is painted on."""
    s = Set()
    beam(s, (-1.9, -0.45, 5.6), (1.9, -0.45, 5.6), 0.16, 0.16)
    for x in (-1.95, 1.95):
        skull(s, (x, -0.5, 5.62), 0, 0.55)
        beam(s, (x * 0.75, 0, 5.6), (x * 0.75, -0.5, 5.6), 0.14, 0.14, RUST)
    n = 512
    x, y = grid2(n, n)
    X, Y = np.abs(x - 0.5), y
    a = np.empty((n, n, 3))
    a[:] = srgb("4f8f3e")
    f = lambda m, c: a.__setitem__(m, srgb(c))
    f((np.abs(y - 0.06) < 0.018) | (X > 0.43) & (X < 0.455), "f0dfa0")
    face = ((X / 0.2) ** 2 + ((Y - 0.42) / 0.2) ** 2 < 1) | ((Y > 0.27 + (X - 0.1) * -0.2) & (Y < 0.45 - (X - 0.1) * 0.55) & (X < 0.4) & (X > 0.1))
    f(face, "f3e7b4")
    f(((X - 0.09) / 0.055) ** 2 + ((Y - 0.4) / 0.045) ** 2 < 1, "2c4a26")
    f((np.abs(Y - 0.335 - (0.12 - X) * 0.45) < 0.014) & (X > 0.02) & (X < 0.17), "2c4a26")
    f((np.abs(Y - 0.52 - X * -0.35) < 0.022) & (X < 0.13), "2c4a26")
    f((np.abs(X - 0.075) + (Y - 0.505) * 0.5 < 0.022) & (Y > 0.495) & (Y < 0.55), "f3e7b4")
    f((np.abs(np.abs(x - y * 0.4 - 0.3)) < 0.022) & (Y > 0.68) & (Y < 0.85) | (np.abs(np.abs((1 - x) - y * 0.4 - 0.3)) < 0.022) & (Y > 0.68) & (Y < 0.85), "f3e7b4")
    a *= (0.72 + 0.35 * pn(x, y, 6, 50) + 0.16 * pn(x, y, 128, 51))[..., None]
    cloth = mat("goblin flag", rough=0.95, img=image("flag", a))
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new()
    nx, nz = 26, 24
    tail = lambda u: 0.75 + 0.2 * abs(math.sin(u * 9.4)) + 0.05 * math.sin(u * 31)
    g = [[bm.verts.new(((u - 0.5) * 3.2, -0.55 - 0.12 * math.sin(u * 14) * (v + 0.2) - 0.05 * math.sin(v * 7), 5.6 - v * 5.0 * tail(u))) for v in np.linspace(0, 1, nz + 1)] for u in np.linspace(0, 1, nx + 1)]
    for i in range(nx):
        for j in range(nz):
            q = bm.faces.new((g[i][j + 1], g[i + 1][j + 1], g[i + 1][j], g[i][j]))
            for lp, (p, r) in zip(q.loops, ((i, j + 1), (i + 1, j + 1), (i + 1, j), (i, j))):
                lp[uv].uv = (p / nx, 1 - r / nz * tail(p / nx) / 0.95)
    me = bpy.data.meshes.new("flag")
    bm.to_mesh(me), bm.free()
    me.materials.append(cloth)
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    o = bpy.data.objects.new("flag", me)
    bpy.context.scene.collection.objects.link(o)
    s._put(o)


def d_cage():
    s = Set()
    for z, r in ((0, 1.5), (4.6, 1.5)):
        s.turn((0, 0, z + 0.35), [(0, 0), (0, r), (0.12, r + 0.08), (0.24, r), (0.24, 0)] if z == 0 else [(0, r - 0.12), (0, r + 0.06), (0.22, r + 0.06), (0.22, r - 0.12)], RUST, 28)
    for i in range(12):
        a = i * math.pi / 6
        if i == 9:
            continue  # the bar somebody bent out
        beam(s, (math.cos(a) * 1.45, math.sin(a) * 1.45, 0.4), (math.cos(a) * 1.45, math.sin(a) * 1.45, 5.1), 0.13, 0.13, RUST, 0.04)
    for i in range(6):
        a = i * math.pi / 3
        beam(s, (math.cos(a) * 1.45, math.sin(a) * 1.45, 5.1), (0, 0, 6.3), 0.13, 0.13, RUST, 0.04)
    s.turn((0, 0, 6.2), [(0, 0), (0.05, 0.22), (0.2, 0.26), (0.35, 0.12), (0.5, 0.05)], RUST, 14)
    for x in (-1, 1):
        for y in (-1, 1):
            rock(s, (x * 1.0, y * 1.0, 0.18), (0.6, 0.6, 0.36))
    skull(s, (0.4, -0.3, 1.0), 25, 0.9)
    bone(s, (-0.8, -0.3, 0.7), (0.1, -0.9, 0.72), 0.08), bone(s, (-0.5, 0.6, 0.7), (0.5, 0.5, 0.72), 0.08)


def d_rubble():
    s = Set()
    for x, y, w, h in ((0, 0, 1.6, 1.2), (1.3, 0.3, 1.1, 0.8), (-1.2, 0.4, 1.2, 0.9), (0.6, -1.0, 0.9, 0.6), (-0.7, -0.9, 0.8, 0.6), (0.3, 0.9, 1.2, 0.8), (1.9, -0.6, 0.5, 0.4), (-1.9, -0.4, 0.55, 0.4)):
        o = rock(s, (x, y, h * 0.46), (w, w * 0.85, h), j=0.1, bevel=0.12)
        o.matrix_world = o.matrix_world @ Matrix.Rotation(rng.uniform(-0.5, 0.5), 4, "Z") @ Matrix.Rotation(rng.uniform(-0.18, 0.18), 4, "X")
    rock(s, (0.15, 0.1, 1.5), (1.0, 0.8, 0.6), j=0.08, bevel=0.1, r=0.3)
    skull(s, (0.2, -1.55, 0.42), -15, 0.8), bone(s, (-1.4, -1.4, 0.1), (-0.5, -1.7, 0.1), 0.08)
    moss((-2, -2, 0.3), (2.2, 2, 2.2), [(-1.1, 0.3, 0.95, 0.4), (0.2, 0.1, 1.82, 0.35), (1.3, 0.3, 0.85, 0.35)])
    mushrooms(s, (1.5, -1.3, 0), 4, 0.35)


def d_grate():
    """A barred opening with something watching from the dark."""
    s = Set()
    s.box((0, -0.06, 3.0), (4.2, 0.1, 3.8), SOOT, 0)
    for x in (-1, 1):
        for i, h in enumerate((1.3, 1.5, 1.3)):
            rock(s, (x * 2.4, -0.35, 1.7 + [0, 1.4, 2.8][i]), (1.0 + 0.2 * (i % 2), 0.8, h))
    for i, w in enumerate((1.7, 1.5, 1.8, 1.0)):
        rock(s, ([-2.1, -0.5, 1.15, 2.5][i], -0.45, 0.75), (w - 0.05, 1.1, 0.75)), rock(s, ([-2.1, -0.5, 1.15, 2.5][i], -0.4, 5.45), (w - 0.05, 0.95, 0.85))
    for x in (-1.35, -0.45, 0.45, 1.35):
        beam(s, (x, -0.45, 1.0), (x, -0.45, 5.1), 0.17, 0.17, RUST, 0.05)
    s.box((0, -0.45, 3.1), (3.9, 0.22, 0.22), RUST, 0.05)
    eye = mat("eyes", "ffe14a", 0.4, glow=2)
    for cx, cz, k in ((-0.9, 3.75, 1.0), (0.95, 2.3, 0.75)):
        for x in (-1, 1):
            s.turn((cx + x * 0.24 * k, -0.14, cz), [(0, 0.17 * k), (0.03, 0.15 * k), (0.05, 0)], eye, 16, "Y")
            s.turn((cx + x * 0.22 * k, -0.18, cz), [(0, 0.07 * k), (0.02, 0)], SOOT, 10, "Y")
    moss((-3.2, -1.3, 0.8), (3.2, 0, 2.2), [(-1.9, -0.6, 1.15, 0.4), (1.4, -0.6, 1.15, 0.35)])


PIECES = dict(d_base=(d_base, 700), d_beam=(d_beam, 900), d_arch=(d_arch, 4500), d_pillar=(d_pillar, 3000), d_barrel=(d_barrel, 1800),
              d_crates=(d_crates, 3200), d_cauldron=(d_cauldron, 3600), d_rack=(d_rack, 3000), d_banner=(d_banner, 2400), d_cage=(d_cage, 3000),
              d_rubble=(d_rubble, 2400), d_grate=(d_grate, 2200))
