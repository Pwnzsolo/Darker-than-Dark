"""The village: crooked timber houses, market and the Cursed Mansion's front. Fronts face -Y.

House parts stack: a ground floor, an upper floor that leans out over it, and a roof. Each is built round
the middle of the house, with z = 0 at its own foot (build.luau keeps where that is, see Props `origin`)."""
import dungeon
from dungeon import *

rng = np.random.default_rng(77)
GW, GD, GH = 20.0, 15.0, 11.4  # ground floor
UW, UD, UH = 21.6, 16.6, 10.4  # upper floor
IW, ID = 30.0, 18.0  # the inn's ground floor

TIM = {k: ramp("timber" + k, "3d2416", "7a4d2e", 0.75, s, 0.22) for k, s in (("x", (0.5, 5, 5)), ("z", (5, 5, 0.5)))}
WALLS = dict(cream=ramp("plaster cream", "d9c59c", "f6e8c6", 0.92, (0.5, 0.5, 0.5), 0.12), rose=ramp("plaster rose", "d3a48c", "f0cdb2", 0.92, (0.5, 0.5, 0.5), 0.12),
             sage=ramp("plaster sage", "a9bd98", "d6e0bd", 0.92, (0.5, 0.5, 0.5), 0.12))
PANE = ramp("pane", "4f93b8", "bfe6f0", 0.15, (0.5, 0.5, 0.9), 0.02)
WARM = ramp("lit pane", "f5a742", "ffe9a0", 0.3, (0.7, 0.7, 0.7), 0.02)
PAINT = {k: ramp("paint " + k, a, b, 0.7, (4, 4, 0.8), 0.12) for k, a, b in (("teal", "1f6a6c", "3f9c94"), ("red", "93302a", "cc5140"), ("blue", "2f4f8c", "5a86c4"), ("plum", "5a2f6e", "8f58a4"), ("green", "3c6b34", "6fa050"))}
FIELD = [ramp("field%d" % i, a, b, 0.92, (1.5, 1.5, 1.5), 0.3) for i, (a, b) in enumerate((("7d776f", "b0a99c"), ("8a8378", "c2b9a8"), ("6e6b6a", "9c9890")))]
TILES = dict(red=[ramp("tile red%d" % i, a, b, 0.75, (1.5, 1.5, 1.5), 0.15) for i, (a, b) in enumerate((("a63f2a", "d56a42"), ("8f3324", "bd5636"), ("b9502f", "e58150")))],
             blue=[ramp("tile blue%d" % i, a, b, 0.75, (1.5, 1.5, 1.5), 0.15) for i, (a, b) in enumerate((("2f5f78", "4f8fa4"), ("284f68", "427c92"), ("3b6f86", "66a4b4")))],
             plum=[ramp("tile plum%d" % i, a, b, 0.75, (1.5, 1.5, 1.5), 0.15) for i, (a, b) in enumerate((("5b3a72", "8a609c"), ("4c3062", "754e88"), ("6a4680", "9c74ae")))])
F_ = lambda: FIELD[rng.integers(3)]


def slab(s, a, b, c, d, t, m, bevel=0.04):
    """A tile or board with corners a, b, c, d (in order), t thick away from its upper face."""
    p = [Vector(v) for v in (a, b, c, d)]
    n = (p[1] - p[0]).cross(p[3] - p[0]).normalized()
    if n.z < 0:
        n = -n
    bm = bmesh.new()
    u, w = [bm.verts.new(v) for v in p], [bm.verts.new(v - n * t) for v in p]
    bm.faces.new(u), bm.faces.new(w[::-1])
    for i in range(4):
        bm.faces.new((u[i], u[(i + 1) % 4], w[(i + 1) % 4], w[i]))
    return s._put(obj("slab", bm, m, bevel))


def thick(o, t=0.1):
    """Flat shapes get a back too, or half of them would face into the wall."""
    m = o.modifiers.new("t", "SOLIDIFY")
    m.thickness, m.offset = t, 0
    return o


def arc(s, pts, w, d, m=None):
    for a, b in zip(pts, pts[1:]):
        a, b = Vector(a), Vector(b)
        e = (b - a).normalized() * 0.08
        beam(s, a - e, b + e, w, d, m or TIM["z"], 0.06)


def blooms(s, spots, lo, hi, leaf="4f8a34", seed=0):
    """Leaves with bright flowers: spots are (x, y, z, r)."""
    c = Clay(lo, hi, 0.07, leaf)
    r = np.random.default_rng(seed)
    for x, y, z, k in spots:
        c.add(ball((x, y, z), (k, k * 0.8, k * 0.75)), 0.12)
    cols = ("f2546a", "ffd04a", "f7f0e0", "b86ae0")
    for i, (x, y, z, k) in enumerate(spots):
        for j in range(3):
            a = r.uniform(-1.2, 1.2)
            c.add(ball((x + math.sin(a) * k * 0.8, y - math.cos(a) * k * 0.65, z + r.uniform(0, 0.7) * k), k * 0.32), 0.02, cols[(i + j * (seed % 2)) % 4])
    return s._put(c.mesh("Blooms%d" % rng.integers(1e6), lambda p, k, n: k * (0.72 + 0.4 * noise(p, 5) + 0.25 * np.clip(n[:, 2], 0, 1))[:, None], 0.8))


def window(s, x, z, y, w=2.9, h=3.9, paint="teal", flowers=True, shutters=True, glass=None, seed=0):
    """A leaded window on the wall plane y (the wall is behind it)."""
    s.box((x, y + 0.02, z), (w, 0.2, h), glass or PANE, 0.01)
    for i in range(-1, 2):  # diamond leads
        for q in (-1, 1):
            a, b = Vector((x + i * w * 0.5 - q * h * 0.32, 0, z - h / 2)), Vector((x + i * w * 0.5 + q * h * 0.32, 0, z + h / 2))
            t0, t1 = 0.0, 1.0
            for lim in (x - w / 2, x + w / 2):
                t = (lim - a.x) / (b.x - a.x)
                if (lim < x) == (q > 0):
                    t0 = max(t0, t)
                else:
                    t1 = min(t1, t)
            if t1 - t0 > 0.05:
                p, r_ = a.lerp(b, t0), a.lerp(b, t1)
                beam(s, (p.x, y - 0.1, p.z), (r_.x, y - 0.1, r_.z), 0.09, 0.09, IRON, 0.02)
    beam(s, (x - w / 2 - 0.3, y - 0.12, z + h / 2 + 0.12), (x + w / 2 + 0.3, y - 0.12, z + h / 2 + 0.2), 0.5, 0.42, TIM["x"], 0.06)
    beam(s, (x - w / 2 - 0.35, y - 0.25, z - h / 2 - 0.12), (x + w / 2 + 0.35, y - 0.25, z - h / 2 - 0.12), 0.42, 0.75, TIM["x"], 0.06)
    for q in (-1, 1):
        beam(s, (x + q * (w / 2 + 0.12), y - 0.1, z - h / 2), (x + q * (w / 2 + 0.12), y - 0.1, z + h / 2), 0.34, 0.36, None or TIM["z"], 0.05)
    beam(s, (x, y - 0.14, z - h / 2), (x, y - 0.14, z + h / 2), 0.2, 0.22, TIM["z"], 0.03)
    if shutters:
        for q in (-1, 1):
            cx = x + q * (w / 2 + 1.05)
            for i in range(3):
                beam(s, (cx + (i - 1) * 0.5, y - 0.2, z - h / 2 + 0.05), (cx + (i - 1) * 0.5, y - 0.2, z + h / 2 - (0.05 if i == 1 else 0.14)), 0.48, 0.2, PAINT[paint], 0.04)
            for dz in (-0.3, 0.3):
                beam(s, (cx - 0.72, y - 0.34, z + dz * h), (cx + 0.72, y - 0.34, z + dz * h), 0.34, 0.14, PAINT[paint], 0.03)
    if flowers:
        s.box((x, y - 0.85, z - h / 2 - 0.55), (w + 0.5, 0.95, 0.8), TIM["x"], 0.08)
        n = 4
        blooms(s, [(x + (i - (n - 1) / 2) * w / n * 1.05, y - 0.95, z - h / 2 + 0.02, 0.52) for i in range(n)], (x - w / 2 - 0.9, y - 1.9, z - h / 2 - 0.9), (x + w / 2 + 0.9, y - 0.1, z - h / 2 + 1.1), seed=seed)


def door(s, x, z, y, w=3.8, h=6.6, paint="teal"):
    """A plank door with a round head, stone surround and iron straps."""
    top = lambda u: z + h - w / 2 + math.sqrt(max((w / 2) ** 2 - u * u, 0.01))
    n = 6
    for i in range(n):
        u = (i + 0.5) / n * w - w / 2
        beam(s, (x + u, y - 0.12, z), (x + u, y - 0.12, top(u) - 0.02), w / n * 0.96, 0.32, PAINT[paint], 0.05)
    for q in (0.2, 0.62):
        beam(s, (x - w / 2 + 0.1, y - 0.34, z + h * q), (x + w * 0.28, y - 0.34, z + h * q), 0.26, 0.1, IRON, 0.02)
    s.turn((x + w * 0.32, y - 0.42, z + h * 0.44), [(-0.06, 0), (-0.06, 0.2), (0.06, 0.2), (0.06, 0)], BRASS, 14, "Y")
    for q in (-1, 1):
        zz = z
        for i, k in enumerate((1.3, 1.1, 1.35, 1.0)):
            if zz + k > z + h - w / 2 + 0.6:
                break
            rock(s, (x + q * (w / 2 + 0.42), y - 0.2, zz + k / 2), (0.85 + 0.2 * (i % 2), 0.8, k * 0.97), F_(), 0.12, 0.05)
            zz += k
    for i in range(7):
        a = math.pi * (i + 0.5) / 7
        o = rock(s, (0, 0, 0), (0.95, 0.85 + 0.12 * (i == 3), 0.98 + 0.25 * (i == 3)), F_(), 0.12, 0.05)
        o.matrix_world = s.m @ Matrix.Translation((x + math.cos(a) * (w / 2 + 0.45), y - 0.2, z + h - w / 2 + math.sin(a) * (w / 2 + 0.45))) @ Matrix.Rotation(math.pi / 2 - a, 4, "Y")
    rock(s, (x, y - 1.3, z * 0.35), (w + 1.8, 2.4, z * 0.7), F_(), 0.15, 0.06)
    rock(s, (x, y - 0.75, z * 0.8), (w + 0.7, 1.3, z * 0.42), F_(), 0.12, 0.05)


def side(rz):
    return Set((0, 0, 0), rz)


def shell(W_, D_, z0, z1, wall, bow=0.0):
    s = Set()
    s.box((0, 0, (z0 + z1) / 2), (W_, D_, z1 - z0), wall, 0.05)


def frame(s, W_, y, z0, z1, posts, braces=(), mid=None):
    """Timbers of one wall: corner posts and plates, `posts` between them, `braces` as (x0, x1) curved struts."""
    for x in (-W_ / 2 + 0.3, W_ / 2 - 0.3):
        beam(s, (x + rng.uniform(-0.05, 0.05), y - 0.1, z0), (x, y - 0.1, z1), 0.95, 0.75, TIM["z"], 0.09)
    for z in (z0 + 0.35, z1 - 0.35):
        beam(s, (-W_ / 2, y - 0.14, z + rng.uniform(-0.06, 0.06)), (W_ / 2, y - 0.14, z + rng.uniform(-0.06, 0.06)), 0.8, 0.75, TIM["x"], 0.09)
    for x in posts:
        beam(s, (x + rng.uniform(-0.1, 0.1), y - 0.05, z0 + 0.5), (x + rng.uniform(-0.1, 0.1), y - 0.05, z1 - 0.5), 0.62, 0.6, TIM["z"], 0.07)
    if mid:
        for a, b in mid:
            beam(s, (a, y - 0.03, (z0 + z1) / 2), (b, y - 0.03, (z0 + z1) / 2 + rng.uniform(-0.1, 0.1)), 0.55, 0.55, TIM["x"], 0.07)
    for a, b in braces:
        q = [(a + (b - a) * t + 0.35 * math.sin(math.pi * t) * (1 if b > a else -1), y - 0.04, z0 + 0.6 + (z1 - z0 - 1.2) * t) for t in np.linspace(0, 1, 5)]
        arc(s, q, 0.52, 0.52)


def footing(W_, D_, gap=None):
    """Field stones round the foot of the walls; gap is the doorway's half width on the front."""
    for rz, L, half in ((0, W_, D_ / 2), (180, W_, D_ / 2), (90, D_, W_ / 2), (-90, D_, W_ / 2)):
        s = side(rz)
        for row in range(2):
            x = -L / 2 - 0.3
            while x < L / 2 + 0.2:
                k = min(rng.uniform(1.3, 2.4), L / 2 + 0.3 - x)
                if k > 0.35 and not (gap and rz == 0 and x + k > -gap and x < gap):
                    rock(s, (x + k / 2, -half - 0.15, 0.55 + row * 0.95), (k * 0.97, 0.95 - 0.15 * row, 0.98), F_(), 0.17, 0.07)
                x += k


def lantern(s, x, y, z):
    """A small lantern on an iron arm that reaches out from the wall at y."""
    beam(s, (x, y, z + 0.9), (x, y - 1.3, z + 1.1), 0.14, 0.14, IRON, 0.03)
    s.turn((x, y - 1.2, z - 0.35), [(0, 0), (0, 0.32), (0.1, 0.36), (0.12, 0.28)], IRON, 8)
    s.turn((x, y - 1.2, z - 0.23), [(0, 0.26), (0.7, 0.32), (0.7, 0)], WARM, 8)
    s.turn((x, y - 1.2, z + 0.45), [(0, 0.44), (0.12, 0.4), (0.42, 0.08), (0.62, 0.05), (0.62, 0)], IRON, 8)


# ---------------------------------------------------------------- house parts
def t_ground1():
    """Door in the middle, a window with flowers on each side."""
    shell(GW, GD, 0.4, GH, WALLS["cream"])
    footing(GW, GD, 2.9)
    f = side(0)
    frame(f, GW, -GD / 2, 1.7, GH, (-3.4, 3.4))
    door(f, 0, 1.6, -GD / 2, paint="teal")
    for q in (-1, 1):
        window(f, q * 6.6, 6.7, -GD / 2, w=2.7, h=3.7, paint="teal", seed=q + 2)
    lantern(f, 3.4, -GD / 2 - 0.3, 7.6)
    b = side(180)
    frame(b, GW, -GD / 2, 1.7, GH, (-3.3, 3.3), ((-3.3, -9), (3.3, 9)))
    window(b, 0, 6.6, -GD / 2, w=2.7, h=3.4, flowers=False)
    for rz in (90, -90):
        k = side(rz)
        frame(k, GD, -GW / 2, 1.7, GH, (-2.9, 2.9), ((-2.9, -6.6), (2.9, 6.6)))
        window(k, 0, 6.8, -GW / 2, w=2.6, h=3.4, shutters=False, flowers=rz > 0, seed=5)


def t_ground2():
    """Door to one side and a wide bay window, as a shop has."""
    shell(GW, GD, 0.4, GH, WALLS["rose"])
    f = side(0)
    s = Set()
    footing(GW, GD)
    frame(f, GW, -GD / 2, 1.7, GH, (-1.7,))
    door(f, -5.4, 1.6, -GD / 2, paint="red")
    # the bay
    for q, w in ((0, 5.6),):
        s.box((4.0, -GD / 2 - 0.9, 3.2), (7.4, 1.9, 2.2), WALLS["rose"], 0.08)
        beam(s, (0.1, -GD / 2 - 0.95, 4.35), (7.9, -GD / 2 - 0.95, 4.35), 0.45, 2.3, TIM["x"], 0.08)
        s.box((4.0, -GD / 2 - 0.8, 6.6), (6.9, 1.6, 4.2), PANE, 0.02)
        for x in (0.65, 2.9, 5.1, 7.35):
            beam(s, (x, -GD / 2 - 1.62, 4.5), (x, -GD / 2 - 1.62, 8.8), 0.36, 0.36, TIM["z"], 0.05)
        beam(s, (0.5, -GD / 2 - 1.64, 6.9), (7.5, -GD / 2 - 1.64, 6.9), 0.24, 0.24, TIM["x"], 0.04)
        for t in range(3):  # a small tiled hood
            for i in range(6):
                xa, xb = (max(0.0, min(8.0, (i + k + 0.5 * (t % 2)) * 8 / 6)) for k in (0, 1))
                ya, za, yb, zb = -GD / 2 - 2.5 + t * 0.85, 9.0 + t * 0.5 + 0.12, -GD / 2 - 1.5 + t * 0.85, 9.6 + t * 0.5
                slab(s, (xa + 0.02, ya, za), (xb - 0.02, ya, za), (xb - 0.02, yb, zb), (xa + 0.02, yb, zb), 0.2, TILES["red"][rng.integers(3)])
        beam(s, (0.2, -GD / 2 - 1.5, 8.75), (7.8, -GD / 2 - 1.5, 8.75), 0.4, 0.7, TIM["x"], 0.06)
        blooms(s, [(1.0 + i * 1.2, -GD / 2 - 2.05, 4.35, 0.5) for i in range(6)], (-0.2, -GD / 2 - 3.2, 3.4), (8.3, -GD / 2 - 1.0, 5.5), seed=3)
    lantern(f, -2.0, -GD / 2 - 0.3, 7.8)
    b = side(180)
    frame(b, GW, -GD / 2, 1.7, GH, (-3.3, 3.3), ((-3.3, -9), (3.3, 9)))
    for rz in (90, -90):
        k = side(rz)
        frame(k, GD, -GW / 2, 1.7, GH, (-2.9, 2.9), ((-6.6, -2.9), (6.6, 2.9)))
        window(k, 0, 6.8, -GW / 2, w=2.6, h=3.4, paint="red", flowers=False)


def upper(W_, D_, wall, paint, xs, bays, seed):
    """An upper floor on jutting joists; xs are the front windows, bays the posts between them."""
    shell(W_, D_, 0.5, UH, WALLS[wall])
    for rz, L, half in ((0, W_, D_ / 2), (180, W_, D_ / 2), (90, D_, W_ / 2), (-90, D_, W_ / 2)):
        s = side(rz)
        for x in np.arange(-L / 2 + 0.9, L / 2 - 0.5, 1.85):  # joist ends
            beam(s, (x, -half - 0.35, 0.25), (x, -half + 1.5, 0.25), 0.6, 0.55, TIM["x"], 0.08)
    f = side(0)
    frame(f, W_, -D_ / 2, 0.5, UH, bays)
    for i, x in enumerate(xs):
        window(f, x, 5.4, -D_ / 2, w=2.9, h=3.9, paint=paint, flowers=(i + seed) % 2 == 0, shutters=len(xs) < 4, glass=WARM if (i + seed) % 3 == 1 else None, seed=seed + i)
    b = side(180)
    frame(b, W_, -D_ / 2, 0.5, UH, (-3.6, 3.6), ((-3.6, -W_ / 2 + 1), (3.6, W_ / 2 - 1)))
    window(b, 0, 5.4, -D_ / 2, w=2.8, h=3.6, paint=paint, flowers=False)
    for rz in (90, -90):
        k = side(rz)
        frame(k, D_, -W_ / 2, 0.5, UH, (-3.0, 3.0), ((-3.0, -D_ / 2 + 1), (3.0, D_ / 2 - 1)))
        window(k, 0, 5.4, -W_ / 2, w=2.7, h=3.6, paint=paint, shutters=False, flowers=rz > 0, seed=seed)


def t_upper1():
    upper(UW, UD, "cream", "teal", (-6.2, 6.2), (-2.6, 2.6), 1)


def t_upper2():
    upper(UW, UD, "rose", "red", (-6.9, 0, 6.9), (-3.5, 3.5), 2)


def roof(W_, D_, rise, tiles, dormers=(), chimney=None, courses=9, wall="cream", star=False):
    """A sway-backed tiled roof over W_ by D_, ridge along X, its eaves kicked out."""
    s = Set()
    L, run = W_ + 2.6, D_ / 2 + 1.5
    drop = rise * 1.5 / (D_ / 2) * 0.55

    def P(x, t, q):
        z = -drop + (rise + drop) * (0.8 * t + 0.2 * t * t)
        return Vector((x, q * run * (1 - t), z + 0.75 * (2 * x / L) ** 2 * t))

    n = int(L / 1.55)
    mats = {m: bmesh.new() for m in range(3)}
    for q in (-1, 1):
        for k in range(courses):
            t0, t1 = k / courses, min((k + 1.12) / courses, 1)
            off = 0.5 * (k % 2)
            for i in range(-1, n + 1):
                a, b = max((i + off) / n, 0), min((i + off + 1) / n, 1)
                if b - a < 0.01:
                    continue
                xa, xb = (a - 0.5) * L + 0.02, (b - 0.5) * L - 0.02
                up = 0.26 + rng.uniform(-0.05, 0.1)
                j = rng.uniform(-0.012, 0.012)
                lo = [P(xa, t0 + j, q), P(xb, t0 + j, q)]
                hi = [P(xa, t1, q), P(xb, t1, q)]
                U = Vector((0, 0, up))
                bm = mats[int(rng.integers(3))]
                v = [bm.verts.new(c) for c in (lo[0] + U, lo[1] + U, hi[1] + Vector((0, 0, 0.06)), hi[0] + Vector((0, 0, 0.06)), lo[0] - U * 0.2, lo[1] - U * 0.2)]
                for g in ((v[0], v[1], v[2], v[3]), (v[4], v[5], v[1], v[0])):
                    fc = bm.faces.new(g if q < 0 else g[::-1])
    for m, bm in mats.items():
        me = bpy.data.meshes.new("tiles")
        bm.to_mesh(me), bm.free()
        me.materials.append(TILES[tiles][m])
        o = bpy.data.objects.new("tiles", me)
        bpy.context.scene.collection.objects.link(o)
        s._put(o)
    bm = bmesh.new()  # boards under the tiles
    for q in (-1, 1):
        g = [[bm.verts.new(P(x, t, q) - Vector((0, 0, 0.12))) for t in (0, 0.5, 1)] for x in np.linspace(-L / 2 + 0.05, L / 2 - 0.05, 7)]
        for a, b in zip(g, g[1:]):
            for k in range(2):
                f = (a[k], b[k], b[k + 1], a[k + 1])
                bm.faces.new(f[::-1] if q < 0 else f)
    me = bpy.data.meshes.new("boards")
    bm.to_mesh(me), bm.free()
    me.materials.append(TIM["x"])
    o = bpy.data.objects.new("boards", me)
    bpy.context.scene.collection.objects.link(thick(o))
    for i in range(int(L / 1.7)):  # ridge caps
        x = -L / 2 + 0.85 + i * (L - 1.7) / (int(L / 1.7) - 1)
        o = rock(s, P(x, 1, 1) + Vector((0, 0, 0.22)), (1.78, 1.0, 0.5), TILES[tiles][rng.integers(3)], 0.16, 0.05)
    for x in (-1, 1):  # gable walls and their boards
        e = x * W_ / 2
        bm = bmesh.new()
        prof = [P(e, t, q) for q, ts in ((-1, np.linspace(0.12, 1, 6)), (1, np.linspace(0.85, 0.12, 5))) for t in ts]
        prof = [Vector((e, p.y, max(p.z - 0.15, -0.2))) for p in prof]
        v0 = [bm.verts.new(p) for p in prof]
        v1 = [bm.verts.new(p - Vector((x * 0.4, 0, 0))) for p in prof]
        bm.faces.new(v0), bm.faces.new(v1[::-1])
        for i in range(len(v0)):
            bm.faces.new((v0[i], v0[(i + 1) % len(v0)], v1[(i + 1) % len(v0)], v1[i]))
        s._put(obj("gable", bm, WALLS[wall]))
        for q in (-1, 1):
            pts = [P(x * (L / 2 - 0.05), t, q) + Vector((0, 0, 0.0)) for t in np.linspace(0, 1, 6)]
            arc(s, pts, 0.3, 0.95)
            beam(s, (e + x * 0.05, q * D_ * 0.3, 0.2), (e + x * 0.05, q * 0.4, rise * 0.82), 0.5, 0.5, TIM["z"], 0.06)
        beam(s, (e + x * 0.05, -D_ / 2 + 0.2, 0.15), (e + x * 0.05, D_ / 2 - 0.2, 0.15), 0.7, 0.6, TIM["x"], 0.08)
        beam(s, (e + x * 0.05, 0, 0.2), (e + x * 0.05, 0, rise * 0.95), 0.55, 0.55, TIM["z"], 0.06)
        k = Set((0, 0, 0), 90 * x)
        k.turn((0, -W_ / 2 - 0.35, rise * 0.42), [(-0.14, 0), (-0.14, 1.15), (0.14, 1.05), (0.14, 0.8), (0.05, 0.8), (0.05, 0)], TIM["x"], 18, "Y")
        k.turn((0, -W_ / 2 - 0.35, rise * 0.42), [(-0.08, 0), (-0.08, 0.85), (0.05, 0.85), (0.05, 0)], WARM, 18, "Y")
        # a carved finial
        s.turn(tuple(P(x * (L / 2 - 0.1), 1, 1) + Vector((0, 0, 0.2))), [(0, 0.3), (0.5, 0.2), (0.7, 0.36), (1.0, 0.3), (1.7, 0.03), (1.7, 0)], TIM["z"], 10)
    for dx in dormers:
        dw, z0, zt = 3.6, rise * 0.22, rise * 0.62
        yf = -run * 0.72
        s.box((dx, yf / 2, (z0 + zt) / 2), (dw, -yf, zt - z0), WALLS[wall], 0.05)
        k = Set()
        window(k, dx, (z0 + zt) / 2, yf, w=2.0, h=(zt - z0) * 0.68, shutters=False, flowers=False, glass=WARM)
        for q in (-1, 1):
            beam(s, (dx + q * dw / 2, yf - 0.1, z0 - 0.3), (dx + q * dw / 2, yf - 0.1, zt), 0.5, 0.5, TIM["z"], 0.06)
            back = -run * (1 - (zt + 2.3 + drop) / (rise + drop)) + 1.2  # where the big roof swallows it
            for i in range(3):
                cuts = np.linspace(yf - 0.8, back, 4)
                for ya, yb in zip(cuts, cuts[1:]):
                    e = lambda t, up: (dx + q * (dw / 2 + 0.75) * (1 - t), zt - 0.45 + 2.6 * t + up)
                    (xa, za), (xb, zb) = e(i / 3, 0.2), e(min((i + 1.12) / 3, 1), 0.08)
                    slab(s, (xa, ya + 0.02, za), (xa, yb - 0.02, za), (xb, yb - 0.02, zb), (xb, ya + 0.02, zb), 0.22, TILES[tiles][rng.integers(3)])
        bm = bmesh.new()
        v = [bm.verts.new(p) for p in ((dx - dw / 2, yf - 0.02, zt - 0.1), (dx + dw / 2, yf - 0.02, zt - 0.1), (dx, yf - 0.02, zt + 1.75))]
        bm.faces.new(v)
        thick(s._put(obj("dgable", bm, WALLS[wall])))
    if chimney is not None:
        cy, z = D_ * 0.2, rise * 0.35
        i = 0
        while z < rise + 3.2:
            h = rng.uniform(0.8, 1.15)
            lean = 0.05 * i
            for q in (-1, 1):
                rock(s, (chimney + lean + q * 0.6, cy, z + h / 2), (1.25 + 0.15 * ((i + q) % 2), 2.3, h * 0.98), F_(), 0.14, 0.07)
            z += h
            i += 1
        rock(s, (chimney + 0.05 * i, cy, z + 0.2), (3.0, 2.9, 0.5), F_(), 0.12, 0.05)
        for q in (-0.6, 0.65):
            s.turn((chimney + 0.05 * i + q, cy, z + 0.4), [(0, 0.5), (0.9, 0.36), (1.0, 0.46), (1.15, 0.46), (1.15, 0.3), (0.6, 0.28), (0.6, 0)], TILES["red"][0], 12)


def t_roof1():
    roof(UW, UD, 9.0, "red", (0,), 6.6)


def t_roof2():
    roof(UW, UD, 9.6, "blue", (-4.8, 4.8), 0.6, wall="rose")


def t_inn1():
    """The inn's ground floor: a big arched door, two windows a side."""
    shell(IW, ID, 0.4, GH, WALLS["sage"])
    footing(IW, ID, 3.6)
    f = side(0)
    frame(f, IW, -ID / 2, 1.7, GH, (-4.3, 4.3, -9.7, 9.7))
    door(f, 0, 1.6, -ID / 2, w=5.0, h=7.6, paint="plum")
    for x in (-12.2, -7.0, 7.0, 12.2):
        window(f, x, 6.7, -ID / 2, w=2.4, h=3.9, paint="plum", shutters=False, glass=WARM, seed=int(x) + 14)
    for q in (-1, 1):
        lantern(f, q * 4.3, -ID / 2 - 0.3, 8.0)
    b = side(180)
    frame(b, IW, -ID / 2, 1.7, GH, (-5, 5), ((-5, -13.5), (5, 13.5)))
    window(b, 0, 6.6, -ID / 2, flowers=False, paint="plum")
    for rz in (90, -90):
        k = side(rz)
        frame(k, ID, -IW / 2, 1.7, GH, (-3.2, 3.2), ((-3.2, -8), (3.2, 8)))
        window(k, 0, 6.8, -IW / 2, shutters=False, paint="plum", seed=8)


def t_inn2():
    upper(IW + 1.6, ID + 1.6, "sage", "plum", (-11.6, -5.9, 5.9, 11.6), (-8.8, -2.9, 2.9, 8.8), 4)


def t_innroof():
    roof(IW + 1.6, ID + 1.6, 11.0, "plum", (-9, 0, 9), 12.6, courses=10, wall="sage")


HOUSES = dict(t_ground1=(t_ground1, 4600), t_ground2=(t_ground2, 4600), t_upper1=(t_upper1, 4600), t_upper2=(t_upper2, 4800), t_roof1=(t_roof1, 4200), t_roof2=(t_roof2, 4600),
              t_inn1=(t_inn1, 5000), t_inn2=(t_inn2, 5200), t_innroof=(t_innroof, 5600))
STACKS = dict(home1=(("t_ground1", 0), ("t_upper1", GH - 0.3), ("t_roof1", GH + UH - 0.4)), home2=(("t_ground2", 0), ("t_upper2", GH - 0.3), ("t_roof2", GH + UH - 0.4)),
              inn=(("t_inn1", 0), ("t_inn2", GH - 0.3), ("t_innroof", GH + UH - 0.4)))
PIECES = dict(HOUSES)
