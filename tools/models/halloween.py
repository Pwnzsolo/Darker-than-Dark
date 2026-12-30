"""What the season brings: a jack-o'-lantern, a crooked gravestone and a cobweb, and the beginners' cellar hatch.
Same rules as pieces.py: fronts face -Y. The web hangs from its origin, the corner where two walls meet the ceiling."""
from town import *

rng = np.random.default_rng(31)
GLOW = mat("candle glow", "ffc23a", 0.6)
SILK = mat("silk", "e6e9f6", 0.7)
DARK = mat("cellar dark", "24140f", 0.95)
EARTH = ramp("earth", "4a3a34", "776052", 0.95, (4, 4, 4), 0.4)


def prism(pts, y0, y1):
    """A flat outline (x, z) pushed through from y0 to y1."""
    q = np.array(pts, np.float32)
    e = np.roll(q, -1, 0) - q

    def f(p):
        u = p[..., [0, 2]]
        d, inside = np.full(u.shape[:-1], 1e9, np.float32), np.zeros(u.shape[:-1], bool)
        for a, b in zip(q, e):
            w = u - a
            t = np.clip((w @ b) / (b @ b), 0, 1)
            d = np.minimum(d, np.linalg.norm(w - t[..., None] * b, axis=-1))
            if abs(b[1]) > 1e-6:
                up = (a[1] <= u[..., 1]) != (a[1] + b[1] <= u[..., 1])
                inside ^= up & (u[..., 0] < a[0] + (u[..., 1] - a[1]) * b[0] / b[1])
        return np.maximum(np.where(inside, -d, d), np.maximum(y0 - p[..., 1], p[..., 1] - y1))

    lo, hi = q.min(0), q.max(0)
    return f, V(lo[0], y0, lo[1]), V(hi[0], y1, hi[1])


def gourd(r, high, ribs=10):
    """A squashed ball with deep ribs and dimples at the top and bottom."""
    def f(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2] - high
        a = np.arctan2(y, x)
        rib = 0.9 + 0.1 * np.abs(np.cos(a * ribs / 2)) ** 0.6
        flat = np.hypot(x, y)
        dip = 0.3 * np.exp(-((flat / (r * 0.42)) ** 2))
        k = np.sqrt((flat / rib) ** 2 + (z / (high / r) * (1 + dip)) ** 2)
        return (k - r) * 0.8

    return f, V(-r, -r, 0), V(r, r, high * 2)


def h_pumpkin():
    """Hollow: the game puts a glowing ball inside (Seasonal.luau)."""
    c = Clay((-1.5, -1.5, -0.1), (1.5, 1.5, 2.95), 0.03, "ee7a22")
    c.add(gourd(1.3, 1.04), 0.02)
    c.cut(ball((0, 0, 1.0), (1.0, 1.0, 0.8)), 0.03, "ffb52e")
    lip = "f7a83a"
    for m in (-1, 1):  # slanted eyes, one a little larger
        k = 1.0 if m < 0 else 1.12
        eye = [(m * 0.2, 1.2), (m * (0.2 + 0.52 * k), 1.24), (m * (0.24 + 0.5 * k), 1.24 + 0.42 * k)]
        c.cut(prism(eye, -1.6, -0.3), 0.03, lip)
    c.cut(prism([(-0.13, 0.98), (0.13, 0.98), (0.02, 1.19)], -1.6, -0.3), 0.03, lip)
    top = [(-0.86, 0.98), (-0.55, 0.75), (-0.42, 0.79), (-0.36, 0.55), (-0.14, 0.55), (-0.1, 0.72), (0.18, 0.71), (0.22, 0.56), (0.42, 0.6), (0.46, 0.77), (0.58, 0.77), (0.9, 1.04)]
    low = [(0.7, 0.58), (0.5, 0.42), (0.44, 0.56), (0.24, 0.5), (0.2, 0.32), (-0.04, 0.3), (-0.08, 0.46), (-0.3, 0.48), (-0.36, 0.36), (-0.6, 0.52)]
    # the teeth hang from the top lip and stand on the lower one
    top = [(x, z + (0.12 if z > 0.6 else 0)) for x, z in top]
    c.cut(prism(top + low, -1.6, -0.3), 0.025, lip)
    stem = [(0, 0, 1.72), (0.05, 0.02, 2.12), (0.2, 0.0, 2.42), (0.46, -0.05, 2.56)]
    for (a, b), (r0, r1) in zip(zip(stem, stem[1:]), ((0.3, 0.17), (0.17, 0.14), (0.14, 0.18))):
        c.add(limb(a, b, r0, r1), 0.06, "6f8a3c")
    for i in range(5):
        a = i * 1.257
        c.add(limb((0, 0, 1.85), (math.cos(a) * 0.42, math.sin(a) * 0.42, 1.84), 0.13, 0.05), 0.06, "6f8a3c")

    def skin(p, k, n):
        a = np.arctan2(p[:, 1], p[:, 0])
        crease = np.abs(np.cos(a * 5)) ** 0.5
        return k * (0.55 + 0.38 * crease + 0.18 * noise(p, 5) + 0.12 * np.clip(n[:, 2], -1, 1))[:, None]

    c.mesh("Pumpkin", skin, 0.5)


def h_grave():
    s = Set()
    c = Clay((-1.6, -0.9, -0.2), (1.6, 0.9, 4.0), 0.032, "8d93a6")
    lean = rot(-3, 5, 0)
    c.add(box((0, 0, 1.3), (1.18, 0.3, 1.35), 0.08, lean))
    top = [(math.cos(t) * 1.18 + 0.22, math.sin(t) * 1.12 + 2.5) for t in np.linspace(0, math.pi, 15)] + [(-0.96, 2.2), (1.4, 2.2)]
    c.add(prism(top, -0.24, 0.36), 0.08)
    rim = [(math.cos(t) * 0.86 + 0.2, math.sin(t) * 0.8 + 2.45) for t in np.linspace(0, math.pi, 13)] + [(-0.8, 0.85), (0.9, 0.75)]
    c.cut(prism(rim, -0.8, -0.2), 0.05, "7b8196")
    # a carved crescent moon, and lines too worn to read
    moon = [(math.cos(t) * 0.42 + 0.2, math.sin(t) * 0.42 + 2.42) for t in np.linspace(0.9, 5.4, 14)] + [(math.cos(t) * 0.36 + 0.36, math.sin(t) * 0.36 + 2.42) for t in np.linspace(5.0, 1.3, 12)]
    c.cut(prism(moon, -0.8, -0.1), 0.02, "40435a")
    for z, w in ((1.68, 0.56), (1.42, 0.4), (1.16, 0.5)):
        c.cut(box((0.12, -0.2, z), (w, 0.1, 0.04), 0.02), 0.02, "4a4d62")
    crack = [(1.35, 2.75), (0.98, 2.45), (1.05, 2.1), (0.72, 1.8)]
    for (a, b), (d, e) in zip(crack, crack[1:]):
        c.cut(limb((a, -0.28, b), (d, -0.28, e), 0.06, 0.045), 0.015, "3a3c50")
    c.cut(ball((-1.1, -0.1, 3.05), (0.42, 0.6, 0.34)), 0.03, "a3a8b8")  # a corner has broken off

    def slate(p, k, n):
        green = np.clip((noise(p, 2.2) + 0.5 * noise(p, 7) + 0.35 * np.clip(n[:, 2], 0, 1) - 0.55 - 0.12 * p[:, 2]) * 3, 0, 0.85)[:, None]
        base = k * (0.62 + 0.4 * noise(p, 3) + 0.22 * noise(p, 14))[:, None]
        return base * (1 - green) + rgb("67803f") * (0.6 + 0.6 * noise(p, 9))[:, None] * green

    c.mesh("Stone", slate, 0.9)
    m = Clay((-2.0, -2.4, -0.4), (2.0, 1.0, 0.9), 0.05, "5a4640")
    m.add(ball((0, -0.75, -0.12), (1.65, 1.35, 0.55)), 0.1)
    r = np.random.default_rng(3)
    for _ in range(34):
        a, q = r.uniform(0, 6.28), r.uniform(0.3, 1.0)
        x, y = math.cos(a) * q * 1.55, math.sin(a) * q * 1.25 - 0.75
        m.add(ball((x, y, 0.42 * (1 - q * q) + r.uniform(-0.06, 0.05)), r.uniform(0.08, 0.2)), 0.08, ("5a4640", "6d564c", "49393a")[r.integers(3)])
    m.mesh("Mound", lambda p, k, n: k * (0.6 + 0.6 * noise(p, 5) + 0.25 * noise(p, 16))[:, None], 0.95)
    skull(s, (0.85, -1.35, 0.5), 24, 0.62)
    bone(s, (-1.1, -1.5, 0.22), (-0.35, -1.75, 0.3), 0.075)
    mushrooms(s, (-1.15, -0.35, 0.18), 3, 0.32, "9a5fc0")


def h_web():
    s = Set()
    # where the long strands are tied: along one wall, down to the middle, and up along the other
    ends = [Vector(v) for v in ((-3.5, -3.5, -0.12), (-2.75, -2.8, -1.35), (-1.75, -1.85, -2.5), (0, -0.25, -3.7), (1.75, -1.85, -2.5), (2.75, -2.8, -1.35), (3.5, -3.5, -0.12))]
    mid = Vector((0, -0.75, -0.45))
    bm = bmesh.new()  # one mesh for all the silk: a hundred small ones take minutes to bake

    def th(a, b, w):
        a, b = Vector(a), Vector(b)
        u = (b - a).cross(Vector((0.3, 0.9, 0.2))).normalized() * w * 0.38
        v = (b - a).normalized().cross(u)
        r = [[bm.verts.new(p + u * math.cos(t) + v * math.sin(t)) for t in (0.5, 2.6, 4.7)] for p in (a, b)]
        for i in range(3):
            bm.faces.new((r[0][i], r[0][(i + 1) % 3], r[1][(i + 1) % 3], r[1][i]))
        bm.faces.new(r[0][::-1]), bm.faces.new(r[1])

    th((0, 0, 0), mid, 0.07)
    for i, e in enumerate(ends):
        th(mid, e, 0.075 if i in (0, 3, 6) else 0.055)
    for t in (0.16, 0.3, 0.45, 0.61, 0.78, 0.93):  # rounds that sag between the strands
        for a, b in zip(ends, ends[1:]):
            k = 1 + rng.uniform(-0.03, 0.03)
            p, q = mid.lerp(a, min(t * k, 1)), mid.lerp(b, min(t * k, 1))
            if t > 0.7 and rng.random() < 0.2:
                continue  # torn
            m = (p + q) / 2
            m = m.lerp(mid, 0.13)
            th(p, m, 0.045), th(m, q, 0.045)
    for x, y, z, L in ((-1.9, -1.98, -1.9, 1.3), (1.1, -1.4, -2.2, 1.7), (2.6, -2.7, -1.3, 0.9)):  # loose threads
        th((x, y, z), (x + 0.12, y, z - L), 0.04)
    s._put(obj("silk", bm, SILK))
    c = Clay((-0.6, -0.6, -0.6), (0.6, 0.6, 0.6), 0.025, "2b2333")  # its owner, dropping in
    c.add(ball((0, 0.05, 0.12), (0.24, 0.26, 0.28))).add(ball((0, -0.06, -0.2), 0.15), 0.04)
    for a in (-0.055, 0.055):
        c.add(ball((a, -0.19, -0.2), 0.05), 0.005, "ff5a4a")
    for m in (-1, 1):
        for i, a in enumerate((-0.9, -0.3, 0.35, 0.95)):
            knee = (m * 0.36, a * 0.3, 0.02 + 0.1 * (i % 2))
            c.add(limb((m * 0.08, a * 0.08, -0.16), knee, 0.04, 0.032), 0.01)
            c.add(limb(knee, (m * 0.5, a * 0.5, -0.36), 0.032, 0.02), 0.01)
    o = c.mesh("Spider", lambda p, k, n: k * (0.8 + 0.4 * noise(p, 8))[:, None], 0.45)
    o.matrix_world = Matrix.Translation((1.22, -1.4, -4.1))
    s._put(o)


def t_hatch():
    """A stone-walled cellar hatch. One leaf shut, one thrown back, steps going down into warm light."""
    s = Set()
    W, T, D = 3.3, 3.2, 6.0
    up = lambda y: 0.55 + (T - 0.55) * (1 + y / D)  # height of the slope at y (0 at the wall, -D at the front)
    for m in (-1, 1):
        y = -0.55
        while y > -D + 0.3:
            z, h = 0.0, up(y)
            while z < h - 0.12:
                t = min(rng.uniform(0.5, 0.75), h - z)
                rock(s, (m * W, y, z + t / 2), (0.8 + rng.uniform(-0.06, 0.08), 1.02, t - 0.03), F_(), 0.07, 0.04)
                z += t
            y -= 1.04
        a, b = Vector((m * W, 0, up(0) + 0.05)), Vector((m * W, -D, up(-D) + 0.05))
        slab(s, a + Vector((-0.52, 0, 0.12)), a + Vector((0.52, 0, 0.12)), b + Vector((0.52, 0, 0.12)), b + Vector((-0.52, 0, 0.12)), 0.24, F_(), 0.06)
    x = -W + 0.4
    while x < W - 0.5:  # the front sill
        w = min(rng.uniform(0.8, 1.2), W - 0.4 - x)
        rock(s, (x + w / 2, -D + 0.3, 0.28), (w - 0.03, 0.6, 0.56), F_(), 0.07, 0.04)
        x += w
    # steps down, lit from below
    slab(s, (-W + 0.4, -0.1, 0.06), (W - 0.4, -0.1, 0.06), (W - 0.4, -D + 0.5, 0.06), (-W + 0.4, -D + 0.5, 0.06), 0.05, DARK, 0)
    s.box((0, -0.12, 1.5), (2 * W - 0.6, 0.1, 2.9), DARK, 0)
    for i in range(4):
        z = 0.95 - i * 0.27
        s.box((0.1 - W / 2, -4.6 + i * 0.95, z / 2), (W - 0.7, 0.95, max(z, 0.1)), OAKS["x"] if i % 2 else TIM["x"], 0.05)
    s.box((0.1 - W / 2, -0.35, 0.95), (W - 0.9, 0.2, 1.5), GLOW, 0.05)

    def leaf(x0, x1, turn, at):
        """Boards on a frame of straps, hinged along x0."""
        q = Set()
        n, L = 4, math.hypot(D - 0.2, up(0) - up(-D))
        w = (x1 - x0) / n
        made = []
        for i in range(n):
            made.append(q.box((x0 + w * (i + 0.5), -L / 2, 0.12), (w - 0.03, L - rng.uniform(0, 0.12), 0.2 + rng.uniform(0, 0.05)), OAKS["y"], 0.05))
        for f in (0.2, 0.8):
            made.append(q.box(((x0 + x1) / 2, -L * f, 0.27), (abs(x1 - x0) - 0.1, 0.3, 0.1), IRON, 0.03))
            for i in range(n):
                made.append(q.turn((x0 + w * (i + 0.5), -L * f, 0.31), [(0, 0.09), (0.05, 0.08), (0.09, 0)], RUST, 8))
        for f in (0.2, 0.5, 0.8):  # battens on the inside
            made.append(q.box(((x0 + x1) / 2, -L * f, -0.03), (abs(x1 - x0) - 0.4, 0.42, 0.16), TIM["x"], 0.05))
        rg = [(math.cos(t) * 0.26, math.sin(t) * 0.26) for t in np.linspace(0, 6.283, 9)]
        cx = x1 - (0.45 if x1 > x0 else -0.45)
        for a, b in zip(rg, rg[1:]):
            made.append(beam(q, (cx + a[0], -L * 0.52 + a[1], 0.33), (cx + b[0], -L * 0.52 + b[1], 0.33), 0.08, 0.08, IRON, 0))
        slope = Matrix.Rotation(math.atan2(up(0) - up(-D), D), 4, "X")
        place = Matrix.Translation((at, 0, up(0) + 0.1)) @ slope @ Matrix.Rotation(math.radians(turn), 4, "Y")
        for o in made:
            o.matrix_world = place @ o.matrix_world

    leaf(0, -(W - 0.45), 0, W - 0.45)
    leaf(0, W - 0.45, -112, -W + 0.35)
    # a lantern on the front corner post
    beam(s, (-W, -D + 0.3, 0.5), (-W, -D + 0.3, 2.5), 0.3, 0.3, TIM["z"], 0.05)
    s.turn((-W, -D + 0.3, 2.5), [(0, 0), (0, 0.3), (0.08, 0.3), (0.12, 0.2), (0.12, 0)], IRON, 10)
    s.turn((-W, -D + 0.3, 2.62), [(0, 0), (0, 0.2), (0.22, 0.25), (0.42, 0.2), (0.42, 0)], GLOW, 12)
    s.turn((-W, -D + 0.3, 3.02), [(0, 0), (0, 0.32), (0.1, 0.26), (0.24, 0.08), (0.34, 0.05), (0.34, 0)], IRON, 10)


PIECES = dict(h_pumpkin=(h_pumpkin, 3600), h_grave=(h_grave, 3200), h_web=(h_web, 1500), t_hatch=(t_hatch, 3800))
