"""The Class Book in the village: a great open book on a stone pedestal. Same rules as pieces.py: the front, where the
reader stands, faces -Y."""
from town import *

rng = np.random.default_rng(73)
GOLD = mat("book gold", "e0ad4a", 0.32, 0.9)
LEATHER = ramp("book leather", "4a2468", "7a45a0", 0.6, (3, 3, 3), 0.12)
PAGE = ramp("book page", "e6d2a0", "fbf0cf", 0.9, (2, 9, 9), 0.06)
INK = mat("book ink", "5b4632", 0.9)
RIBBON = mat("book ribbon", "c8374a", 0.7)
GEM = mat("book gem", "58d8f4", 0.15)
TILT = 26


def t_book():
    s = Set()
    # the pedestal: two rough steps, an eight-sided post between gold bands, and a rest that leans to the reader
    for z, w, h, n in ((0.0, 3.5, 0.42, 3), (0.42, 2.7, 0.36, 2)):
        for i in range(n):
            for j in range(n):
                rock(s, ((i - (n - 1) / 2) * w / n, (j - (n - 1) / 2) * w / n, z + h / 2), (w / n - 0.03, w / n - 0.03, h), F_(), 0.07, 0.03)
    s.turn((0, 0, 0.78), [(0, 0), (0, 0.98), (0.2, 0.98), (0.34, 0.74), (0.5, 0.66), (1.65, 0.62), (1.82, 0.72), (1.98, 0.98), (2.16, 1.02), (2.16, 0)], FIELD[1], 8)
    for z, r in ((1.26, 0.72), (2.42, 0.7)):
        s.turn((0, 0, z), [(0, 0), (0, r), (0.05, r + 0.05), (0.11, r + 0.05), (0.16, r), (0.16, 0)], GOLD, 24)
    for a in range(4):  # a blue stone on each side of the post
        t = a * math.pi / 2
        o = s.turn((0, 0, 0), [(0, 0), (0, 0.2), (0.07, 0.22), (0.11, 0.17), (0.11, 0)], GOLD, 16)
        g = s.turn((0, 0, 0), [(0.08, 0), (0.08, 0.14), (0.15, 0.1), (0.18, 0)], GEM, 12)
        for q in (o, g):
            q.matrix_world = Matrix.Rotation(t, 4, "Z") @ Matrix.Translation((0, -0.6, 1.93)) @ Matrix.Rotation(math.radians(90), 4, "X")
    made = []
    lean = Matrix.Translation((0, 0, 3.3)) @ Matrix.Rotation(math.radians(TILT), 4, "X")
    made.append(s.box((0, 0, 0), (3.5, 2.7, 0.24), FIELD[0], 0.07))
    made.append(s.box((0, -1.32, 0.2), (3.5, 0.16, 0.34), GOLD, 0.05))
    # the book: covers with gold corners, two fans of pages that curl down to the spine, a ribbon
    for m in (-1, 1):
        made.append(s.box((m * 0.98, 0.06, 0.2), (1.92, 2.46, 0.12), LEATHER, 0.05))
        for y in (-1, 1):
            made.append(s.box((m * 1.76, 0.06 + y * 1.06, 0.2), (0.4, 0.4, 0.17), GOLD, 0.05))
        n = 9
        u = [i / n for i in range(n + 1)]
        top = [(m * (0.02 + 1.74 * t), 0.26 + 0.34 * math.sin(math.pi * min(1, 0.16 + t * 0.74)) ** 0.8) for t in u]
        bm = bmesh.new()
        ring = [[bm.verts.new((x, y, z)) for x, z in top] + [bm.verts.new((top[-1][0], y, 0.24)), bm.verts.new((top[0][0], y, 0.24))] for y in (-1.1, 1.22)]
        k = len(ring[0])
        for i in range(k):
            bm.faces.new((ring[0][i], ring[0][(i + 1) % k], ring[1][(i + 1) % k], ring[1][i]))
        bm.faces.new(ring[0][::-1]), bm.faces.new(ring[1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        made.append(s._put(obj("pages", bm, PAGE, 0.02)))
        lift = lambda x: float(np.interp(abs(x), [abs(p[0]) for p in top], [p[1] for p in top]))

        def stroke(x0, y0, x1, y1, w, mt=INK):
            steps = max(1, round(abs(x1 - x0) / 0.24))
            for i in range(steps):
                a, b = i / steps, (i + 1) / steps
                p, q = (x0 + (x1 - x0) * a, y0 + (y1 - y0) * a), (x0 + (x1 - x0) * b, y0 + (y1 - y0) * b)
                made.append(beam(s, (p[0], p[1], lift(p[0]) + 0.012), (q[0], q[1], lift(q[0]) + 0.012), w, 0.03, mt, 0))

        for i in range(7):  # lines of writing
            y = (0.78 if m > 0 else 0.0) - i * (0.24 if m > 0 else 0.15)
            stroke(m * 0.36, y, m * (1.5 - rng.uniform(0, 0.3)), y, 0.06)
        if m < 0:  # a shield and a sword painted on the left page
            pts = [(-1.34, 1.0), (-0.56, 1.0), (-0.6, 0.56), (-0.95, 0.24), (-1.3, 0.56), (-1.34, 1.0)]
            for a, b in zip(pts, pts[1:]):
                stroke(*a, *b, 0.09, LEATHER)
            made.append(beam(s, (-0.95, 0.36, lift(0.95) + 0.03), (-0.95, 0.92, lift(0.95) + 0.03), 0.1, 0.05, GOLD, 0))
            stroke(-1.12, 0.52, -0.78, 0.52, 0.08, GOLD)
    made.append(s.box((0, 0.06, 0.2), (0.2, 2.5, 0.16), LEATHER, 0.05))
    made.append(s.box((0.06, -0.5, 0.34), (0.14, 1.9, 0.05), RIBBON, 0.01))
    made.append(s.box((0.06, -1.47, 0.05), (0.14, 0.05, 0.62), RIBBON, 0.01))
    for o in made:
        o.matrix_world = lean @ o.matrix_world


PIECES = dict(t_book=(t_book, 3600))
