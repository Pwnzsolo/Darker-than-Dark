"""The mansion's furniture. Each function builds one piece at the origin: back at y = 0, facing -Y."""
from house import *

rng = np.random.default_rng(11)
D = 0


def fireplace():
    F = Set((0, D, 0))

    for s in (-1, 1):
        F.box((2.55 * s, -2.1, 0.35), (1.25, 1.2, 0.7), MARBLE, 0.06)
        F.box((2.55 * s, -2.05, 2.5), (0.95, 0.95, 3.7), MARBLE, 0.05)
        F.turn((2.55 * s, -2.62, 0.7), [(0, 0), (0, 0.36), (0.15, 0.36), (0.25, 0.25), (0.4, 0.29), (0.6, 0.22), (2.9, 0.18), (3.0, 0.25), (3.1, 0.2), (3.3, 0.36), (3.5, 0.38), (3.5, 0)], MARBLE)
        F.box((2.55 * s, -2.15, 4.55), (1.3, 1.25, 0.5), MARBLE, 0.08)
        F.turn((2.55 * s, -2.82, 4.55), [(0, 0.16), (0.05, 0.16), (0.1, 0.09), (0.14, 0)], BRASS, 20, "Y")
    F.box((0, -2.05, 4.75), (4.2, 0.95, 0.9), MARBLE, 0.06)
    F.box((0, -2.55, 4.75), (2.2, 0.12, 0.6), EBONY, 0.1)
    F.box((0, -2.2, 5.3), (6.9, 1.6, 0.22), MARBLE, 0.07), F.box((0, -2.2, 5.52), (7.3, 1.8, 0.24), MARBLE, 0.08)
    F.box((0, -1.7, 2.2), (4.2, 0.2, 4.2), SOOT, 0), F.box((0, -2.4, 0.1), (7.6, 3, 0.2), MARBLE, 0.06)
    for s in (-1, 1):
        F.box((2.05 * s, -2.1, 2.2), (0.12, 0.9, 4.2), SOOT, 0)
        F.turn((1.3 * s, -2.6, 0.2), [(0, 0.2), (0.1, 0.2), (0.16, 0.07), (0.9, 0.06), (1.0, 0.13), (1.15, 0.16), (1.3, 0.1), (1.42, 0)], BRASS)
    for i in range(5):
        F.box((-1.1 + i * 0.55, -2.25, 0.62), (0.07, 0.7, 0.07), IRON, 0.02)
    lg = Clay((-1.6, -0.7, 0), (1.6, 0.7, 1.4), 0.035, "2a1a14")
    for a, b, r in (((-1.25, 0.1, 0.35), (1.2, -0.05, 0.4), 0.2), ((-1.1, -0.2, 0.4), (1.1, 0.25, 0.36), 0.17), ((-0.8, 0.2, 0.55), (0.9, -0.15, 0.85), 0.16), ((0.8, 0.15, 0.6), (-0.6, -0.1, 0.95), 0.13)):
        lg.add(limb(a, b, r, r * 0.9), 0.02)
    o = lg.mesh("Logs", lambda p, c, n: c * (0.5 + noise(p, (3, 12, 12)))[:, None] + rgb("ff4a0a") * (np.clip(noise(p, 6, 3) - 0.62, 0, 1) * 5)[:, None], 0.95, 0, 0.0)
    o.location = (0, D - 2.15, 0.35)
    fl = Clay((-1.5, -0.5, -0.2), (1.5, 0.5, 2.9), 0.03, "ff7a1a")
    for i in range(11):
        x = -1.0 + i * 0.2
        hh = (1.9 - abs(x) * 1.1) * rng.uniform(0.65, 1.1)
        dx, y = rng.uniform(-0.18, 0.18), rng.uniform(-0.2, 0.2)
        fl.add(limb((x, y, 0.35), (x + dx, y, 0.35 + hh * 0.55), 0.17, 0.12), 0.08)
        fl.add(limb((x + dx, y, 0.35 + hh * 0.55), (x - dx * 0.5, y, 0.35 + hh), 0.12, 0.01), 0.05)
    o = fl.mesh("Fire", lambda p, c, n: rgb("ffd76a") * np.clip(1.25 - p[:, 2:3] / 1.5, 0, 1) + rgb("ff4a08") * np.clip(p[:, 2:3] / 1.5, 0, 1), 0.6, 0, 1.6)
    o.location = (0, D - 2.15, 0.4)
    F.light((0, -3.0, 1.6), 900, "ff7a2a", 0.6)

    for x in (-2.9, 2.9):
        for dx, hh in ((-0.32, 0.55), (0.0, 0.85), (0.3, 0.42)):
            F.turn((x + dx, -2.3, 5.64), [(0, 0), (0, 0.17), (0.05, 0.17), (0.08, 0.05), (0.2, 0.05), (0.24, 0.12), (0.3, 0.12), (0.3, 0)], BRASS)
            F.candle((x + dx, -2.3, 5.92), hh, 30 if dx == 0 else 0)



def portrait():
    pic = bpy.data.images.load(os.path.abspath(os.path.join(OUT, "portrait.png")))
    F = Set((0, 0, 0))
    F.sheet((-1.65, -1.98, 6.55), (3.3, 0, 0), (0, 0, 4.4), mat("portrait", rough=0.45, img=pic))
    for (x, z, w_, h_) in ((0, 6.4, 4.0, 0.42), (0, 11.1, 4.0, 0.42), (-1.8, 8.75, 0.42, 5), (1.8, 8.75, 0.42, 5)):
        F.box((x, -1.98, z), (w_, 0.3, h_), BRASS, 0.12)
        F.box((x * 0.93, -2.1, 8.75 + (z - 8.75) * 0.955), (w_ - (0.5 if w_ > 1 else 0.28), 0.2, h_ - (0.5 if h_ > 1 else 0.28)), EBONY, 0.05)
    crest = Clay((-1.4, -0.4, -0.4), (1.4, 0.4, 1.2), 0.02, "c0903f")
    for s in (-1, 1):
        for t0, t1, r in ((0, 0.5, 0.13), (0.5, 1, 0.11), (1, 1.6, 0.09), (1.6, 2.4, 0.07), (2.4, 3.4, 0.06), (3.4, 4.6, 0.05)):
            q = lambda t: (s * (0.75 + math.cos(t * 1.15 + 2.6) * (0.55 - t * 0.09)), 0, 0.28 + math.sin(t * 1.15 + 2.6) * (0.42 - t * 0.06))
            crest.add(limb(q(t0), q(t1), r, r * 0.88), 0.04)
        crest.add(limb((0.06 * s, 0, 0.1), (0.34 * s, 0, 0.75), 0.12, 0.03), 0.05)
    crest.add(limb((0, 0, 0.0), (0, 0, 0.95), 0.17, 0.03), 0.05).add(ball((0, -0.08, 0.3), (0.2, 0.15, 0.24)), 0.03)
    o = crest.mesh("Crest", None, 0.28, 1.0)
    o.location = (0, D - 2.05, 11.2)


def window():
    x = 0
    G = Set((x, D, 0))
    w, z0, z1 = 1.9, 4.75, 9.4
    G.sheet((-w, -0.12, z0), (2 * w, 0, 0), (0, 0, z1 - z0 + 1.9), SKY)
    for s in (-1, 1):
        G.box((s * (w + 0.12), -0.3, (z0 + z1) / 2), (0.42, 0.55, z1 - z0), WALNUT, 0.08)
        G.box((s * w * 0.34, -0.22, (z0 + z1) / 2 + 0.5), (0.1, 0.16, z1 - z0 + 1.6), EBONY, 0.03)
    for z in np.linspace(z0 + 1.15, z1, 4):
        G.box((0, -0.22, z), (2 * w, 0.14, 0.09), EBONY, 0.03)
    G.box((0, -0.5, z0 - 0.1), (4.9, 1.0, 0.24), WALNUT, 0.07)
    for i in range(16):  # arch, and wallpaper-dark fill around it
        a0, a1 = math.pi * i / 16, math.pi * (i + 1) / 16
        am = (a0 + a1) / 2
        o = G.box((math.cos(am) * (w + 0.12), -0.3, z1 + math.sin(am) * (w + 0.12)), (0.42, 0.55, 0.44), WALNUT, 0.05)
        o.matrix_world = o.matrix_world @ Matrix.Rotation(-am, 4, "Y")
    bm = bmesh.new()
    top = z1 + w + 0.02
    arc = [(math.cos(a) * w, z1 + math.sin(a) * w) for a in np.linspace(0, math.pi, 25)]
    for (xa, za), (xb, zb) in zip(arc, arc[1:]):
        bm.faces.new([bm.verts.new((px, -0.14, pz)) for px, pz in ((xa, za), (xa, top), (xb, top), (xb, zb))])
    G._put(obj("spandrel", bm, EBONY))
    G.turn((-3.3, -0.95, 12.15), [(0, 0)], BRASS) if False else None
    rod = G.box((0, -0.95, 12.1), (7.0, 0.16, 0.16), BRASS, 0.07)
    for s in (-1, 1):
        G.turn((3.6 * s, -0.95, 11.9), [(0, 0), (0.05, 0.1), (0.2, 0.2), (0.35, 0.1), (0.42, 0)], BRASS, 16)
        bm = bmesh.new()  # curtain, gathered by a gold cord
        nu, nz = 90, 40
        g = [[None] * (nz + 1) for _ in range(nu + 1)]
        for i in range(nu + 1):
            u = i / nu
            for j in range(nz + 1):
                z = 0.25 + 11.8 * j / nz
                pinch = math.exp(-(((z - 5.4) / (1.7 if z > 5.4 else 1.1)) ** 2))
                wid = 1.75 * (1 - 0.62 * pinch)
                xx = s * (3.45 - wid * u)
                amp = 0.17 * (1 - 0.35 * pinch)
                g[i][j] = bm.verts.new((xx, -0.95 + math.sin(u * 40 + math.sin(z * 0.6) * 0.8) * amp + math.sin(u * 13 + z * 0.4) * 0.06, z))
        for i in range(nu):
            for j in range(nz):
                bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
        G._put(obj("curtain", bm, VELVET, 0, True))
        G.box((s * 3.1, -0.95, 5.4), (0.95, 0.52, 0.16), BRASS, 0.07)
    bm = bmesh.new()  # swagged pelmet
    cols = []
    for i in range(121):
        u = i / 120 * 2 - 1
        sw = abs(math.sin((u * 1.5 + 0.5) * math.pi))
        cols.append([bm.verts.new((u * 3.6, -1.2 - 0.12 * math.sin(k * 1.9 + sw * 2) - 0.1 * k / 6, 12.4 - k / 6 * (0.85 + 0.95 * sw))) for k in range(7)])
    for p, q in zip(cols, cols[1:]):
        for k in range(6):
            bm.faces.new((p[k], q[k], q[k + 1], p[k + 1]))
    G._put(obj("pelmet", bm, VELVET, 0, True))
    L = bpy.data.lights.new("moon", "AREA")
    L.energy, L.color, L.size = 2600, rgb("8fb0ff"), 3


def clock():
    C = Set((0, -0.75, 0))
    C.box((0, 0, 0.2), (2.2, 1.5, 0.4), EBONY, 0.08), C.box((0, 0, 1.4), (1.9, 1.3, 2.1), WALNUT, 0.06), C.box((0, -0.62, 1.4), (1.3, 0.14, 1.5), WALNUT, 0.1)
    C.box((0, 0, 2.5), (2.1, 1.45, 0.22), EBONY, 0.08), C.box((0, 0, 4.8), (1.5, 1.1, 4.5), WALNUT, 0.05)
    C.box((0, -0.53, 4.8), (0.95, 0.1, 3.7), EBONY, 0.05), C.box((0, -0.57, 4.8), (0.7, 0.08, 3.4), mat("glass dark", "0d0f16", 0.08), 0.02)
    C.turn((0, -0.66, 3.6), [(0, 0), (0, 0.3), (0.05, 0.3), (0.09, 0)], BRASS, 28, "Y"), C.box((0, -0.64, 5.0), (0.05, 0.04, 2.6), BRASS, 0.01)
    C.box((0, 0, 7.1), (2.1, 1.45, 0.24), EBONY, 0.08), C.box((0, 0, 8.3), (1.9, 1.3, 2.2), WALNUT, 0.06)
    C.turn((0, -0.66, 8.3), [(0, 0.82), (0.1, 0.8), (0.12, 0.7), (0.05, 0.68)], BRASS, 40, "Y"), C.turn((0, -0.65, 8.3), [(0, 0.7), (0.04, 0.7), (0.05, 0)], FACE, 40, "Y")
    for i in range(12):
        a = i * math.pi / 6
        o = C.box((math.sin(a) * 0.56, -0.72, 8.3 + math.cos(a) * 0.56), (0.05, 0.02, 0.17), IRON, 0)
        o.matrix_world = o.matrix_world @ Matrix.Rotation(a, 4, "Y")
    for a, L in ((0.0, 0.5), (-0.26, 0.34)):
        o = C.box((math.sin(a) * L / 2, -0.75, 8.3 + math.cos(a) * L / 2), (0.055, 0.02, L), IRON, 0)
        o.matrix_world = o.matrix_world @ Matrix.Rotation(a, 4, "Y")
    C.box((0, 0, 9.5), (2.2, 1.5, 0.26), EBONY, 0.09)
    for s in (-1, 1):
        o = C.box((0.55 * s, -0.1, 9.95), (1.15, 1.1, 0.3), WALNUT, 0.08)
        o.matrix_world = o.matrix_world @ Matrix.Rotation(0.42 * s, 4, "Y")
        C.turn((0.85 * s, -0.68, 7.2), [(0, 0.12), (0.1, 0.12), (0.2, 0.08), (2.0, 0.08), (2.1, 0.12), (2.2, 0.12)], EBONY, 16)
        C.turn((0.98 * s, -0.1, 9.63), [(0, 0.1), (0.1, 0.06), (0.25, 0.14), (0.4, 0.09), (0.55, 0)], BRASS, 16)
    C.turn((0, -0.1, 10.2), [(0, 0.12), (0.12, 0.07), (0.32, 0.2), (0.52, 0.1), (0.8, 0)], BRASS, 16)



def bookcase():
    K = Set((0, -0.8, 0))
    K.box((0, 0, 0.35), (3.5, 1.5, 0.7), WALNUT, 0.07), K.box((0, 0.55, 5.2), (3.2, 0.15, 9.2), EBONY, 0)
    for s in (-1, 1):
        K.box((1.55 * s, 0, 5.2), (0.28, 1.3, 9.2), WALNUT, 0.06)
        K.turn((1.55 * s, -0.68, 0.7), [(0, 0.2), (0.25, 0.2), (0.35, 0.12), (8.3, 0.1), (8.4, 0.17), (8.7, 0.2)], WALNUT, 18)
    K.box((0, 0, 9.85), (3.7, 1.6, 0.3), WALNUT, 0.1), K.box((0, 0, 10.12), (4.0, 1.8, 0.28), WALNUT, 0.1)
    BOOKS = [mat("book%d" % i, c, 0.6, bump=0.1) for i, c in enumerate(("6b2027", "27423a", "2b3154", "6e4a26", "4b2b45", "8a6a3a", "33302e"))]
    for k in range(6):
        z = 0.75 + k * 1.52
        K.box((0, 0, z), (3.0, 1.2, 0.14), WALNUT, 0.03)
        x = -1.35
        while x < 1.25:
            t, hh = rng.uniform(0.13, 0.26), rng.uniform(0.85, 1.2)
            if rng.random() < 0.1:
                x += 0.3
                continue
            m = BOOKS[rng.integers(7)]
            o = K.box((x + t / 2, -0.12 + rng.uniform(-0.05, 0.05), z + 0.07 + hh / 2), (t * 0.94, 0.8, hh), m, 0.035)
            for f in (0.2, 0.8):
                K.box((x + t / 2, -0.53, z + 0.07 + hh * f), (t * 0.9, 0.03, 0.05), BRASS, 0.01)
            x += t



def chair(at, rz, col):
    c = Clay((-1.8, -1.8, 0.0), (1.8, 1.6, 6.2), 0.035, col)
    c.add(box((0, 0.0, 1.35), (1.25, 1.15, 0.42), 0.18), 0.05)
    c.add(box((0, 0.85, 3.4), (1.2, 0.3, 2.2), 0.25, rot(-8)), 0.12)
    c.add(ball((0, 1.05, 5.3), (1.0, 0.32, 0.55)), 0.2)
    c.add(limb((1.25, -0.95, 2.5), (1.25, 0.8, 2.6), 0.27, 0.24), 0.08, sym=True)
    c.add(box((1.28, -0.05, 1.8), (0.17, 0.95, 0.75), 0.12), 0.08, sym=True)
    c.add(box((1.18, 0.55, 4.0), (0.16, 0.52, 1.25), 0.15, rot(-8, 0, -14)), 0.12, sym=True)
    c.add(box((0, -0.12, 1.95), (1.02, 1.08, 0.3), 0.2), 0.02)
    for r_ in range(5):
        for q in range(4 if r_ % 2 else 5):
            x = (q - (1.5 if r_ % 2 else 2)) * 0.42
            zz = 2.85 + r_ * 0.5
            yy = 0.55 + (zz - 3.4) * 0.14
            c.cut(ball((x, yy - 0.05, zz), 0.11), 0.16)
            for sx in (-1, 1):
                c.cut(limb((x, yy - 0.03, zz), (x + 0.21 * sx, yy + 0.05, zz + 0.5), 0.02, 0.02), 0.07)
    o = c.mesh("Chair", lambda p, k, n: k * (0.6 + 0.35 * noise(p, 18) + 0.4 * noise(p, 2))[:, None], 0.8)
    next(x for x in o.data.materials[0].node_tree.nodes if x.type == "BSDF_PRINCIPLED").inputs["Sheen Weight"].default_value = 0.12
    s = Set(at, rz)
    o.matrix_world = s.m
    for x in (-1.0, 1.0):
        for y in (-0.95, 0.9):
            s.turn((x, y, 0), [(0, 0.08), (0.1, 0.15), (0.2, 0.1), (0.6, 0.12), (0.8, 0.2), (1.0, 0.2)], EBONY, 18)
    s.box((0, -1.13, 1.05), (2.4, 0.12, 0.2), EBONY, 0.05)


def side_table():
    BOOKS = [mat("book%d" % i, c, 0.6, bump=0.1) for i, c in enumerate(("6b2027", "27423a", "2b3154", "6e4a26", "4b2b45", "8a6a3a", "33302e"))]
    T = Set()
    T.turn((0, 0, 0), [(0, 0.8), (0.12, 0.8), (0.25, 0.3), (0.5, 0.16), (0.9, 0.24), (1.3, 0.12), (2.2, 0.14), (2.45, 0.4), (2.6, 1.15), (2.75, 1.2), (2.8, 1.12), (2.8, 0)], WALNUT, 36)
    for i, (w, r_) in enumerate(((0.85, 12), (0.75, -8))):
        o = T.box((0.5, -0.5, 2.9 + i * 0.18), (w, 0.6, 0.16), BOOKS[i], 0.04)
        o.matrix_world = o.matrix_world @ Matrix.Rotation(math.radians(r_), 4, "Z")



def chandelier():
    Q = Set()
    Q.turn((0, 0, 0), [(-0.5, 0), (-0.4, 0.1), (-0.25, 0.22), (0, 0.34), (0.25, 0.2), (0.45, 0.12), (0.8, 0.26), (1.1, 0.14), (1.6, 0.1), (1.8, 0.2), (2.0, 0.06), (4.6, 0.05)], BRASS)
    arm = Clay((-0.2, -2.9, -0.7), (0.2, 0.2, 1.0), 0.022, "c0903f")
    q = lambda t: (0, -0.15 - 2.2 * t, 0.15 - 0.62 * math.sin(t * math.pi * 1.0) + 0.3 * t * t)
    for i in range(14):
        arm.add(limb(q(i / 14), q((i + 1) / 14), 0.07, 0.07), 0.01)
    for i in range(8):
        p = lambda t: (0, -1.25 - math.cos(t) * (0.3 - t * 0.04), 0.05 + math.sin(t) * (0.3 - t * 0.04))
        arm.add(limb(p(i * 0.6), p(i * 0.6 + 0.6), 0.045, 0.04), 0.01)
    base = arm.mesh("Arm", None, 0.28, 1.0)
    for i in range(8):
        a = i * math.pi / 4
        o = base if i == 0 else base.copy()
        if i:
            bpy.context.scene.collection.objects.link(o)
        o.matrix_world = Q.m @ Matrix.Rotation(a, 4, "Z")
        x, y = math.sin(a) * 2.35, -math.cos(a) * 2.35
        Q.turn((x, y, 0.4), [(0, 0), (0.05, 0.08), (0.1, 0.27), (0.16, 0.27), (0.18, 0.1), (0.3, 0.13), (0.3, 0)], BRASS, 18)
        Q.candle((x, y, 0.7), 0.5, 45 if i % 2 == 0 else 0)
        Q.turn((x, y, 0.18), [(-0.28, 0), (-0.12, 0.075), (0, 0.02), (0.2, 0.01)], mat("crystal", "cfe0ff", 0.05, glow=0.15) if i == 0 else bpy.data.materials["crystal"], 8)
    Q.light((0, -3, 0.2), 420, "ffc27a", 1.4)




def panelling():
    """Five studs of wainscot; ends are flush so copies tile."""
    s = Set()
    s.run((2.5, 0, 0), (-2.5, 0, 0), SKIRTING, WALNUT), s.run((2.5, 0, 4.3), (-2.5, 0, 4.3), RAIL, WALNUT)
    s.box((0, -0.04, 2.6), (5, 0.1, 3.4), WALNUT, 0.0)
    for z in (1.1, 4.12):
        s.box((0, -0.13, z), (5, 0.14, 0.36), WALNUT, 0.03)
    for x in (-1.25, 1.25):
        s.box((x, -0.11, 2.6), (1.7, 0.16, 2.2), WALNUT, 0.12)
        s.box((x, -0.16, 2.6), (1.1, 0.14, 1.6), WALNUT, 0.05)
    s.box((0, -0.13, 2.6), (0.4, 0.14, 2.8), WALNUT, 0.03)
    for x in (-2.4, 2.4):
        s.box((x, -0.13, 2.6), (0.2, 0.14, 2.8), WALNUT, 0.0)


def cornice():
    """Eight studs of crown moulding with a dentil row."""
    s = Set()
    s.run((4, 0, 0.65), (-4, 0, 0.65), CROWN, WALNUT), s.run((4, 0, 0), (-4, 0, 0), RAIL, WALNUT)
    for i in range(20):
        s.box((-3.8 + i * 0.4, -0.14, 0.5), (0.22, 0.22, 0.24), WALNUT, 0.02)


def doorcase():
    """Carved surround for an opening 8 wide and 10 high in a wall 2 thick, seen from both rooms."""
    s = Set()
    for x in (-1, 1):
        s.box((x * 4.0, 0, 5), (0.35, 2.5, 10), WALNUT, 0.04)
        for y in (-1, 1):
            s.box((x * 4.45, y * 1.25, 0.6), (1.1, 0.5, 1.2), WALNUT, 0.06)
            s.box((x * 4.45, y * 1.2, 5.6), (0.9, 0.34, 8.8), WALNUT, 0.05)
            for dx in (-0.22, 0, 0.22):
                s.box((x * 4.45 + dx, y * 1.38, 5.6), (0.12, 0.1, 8.0), EBONY, 0.04)
            s.box((x * 4.45, y * 1.28, 10.2), (1.2, 0.56, 0.45), WALNUT, 0.08)
            s.turn((x * 4.45, y * 1.28 + (-0.27 if y < 0 else 0.39), 10.2), [(0, 0.15), (0.05, 0.15), (0.12, 0.07), (0.12, 0)], BRASS, 16, "Y")
    s.box((0, 0, 9.95), (8.0, 2.5, 0.3), WALNUT, 0.04)
    for y in (-1, 1):
        s.box((0, y * 1.22, 10.35), (7.8, 0.4, 0.75), WALNUT, 0.05), s.box((0, y * 1.44, 10.35), (6.6, 0.1, 0.36), EBONY, 0.04)
        s.box((0, y * 1.3, 10.95), (10.4, 0.75, 0.24), WALNUT, 0.07)
        for x in (-1, 1):
            for i in range(5):
                a, b = (x * (4.9 - i * 0.85), y * 1.25, 11.15 + i * 0.19), (x * (4.05 - i * 0.85), y * 1.25, 11.34 + i * 0.19)
                m = [(p + q) / 2 for p, q in zip(a, b)]
                o = s.box(m, (0.95, 0.5, 0.26), WALNUT, 0.05)
                o.matrix_world = o.matrix_world @ Matrix.Rotation(0.22 * x, 4, "Y")
        s.turn((0, y * 1.25, 11.05), [(0, 0.26), (0.12, 0.26), (0.2, 0.13), (0.45, 0.32), (0.75, 0.2), (1.05, 0.05), (1.15, 0)], BRASS, 18)


def pillar():
    s = Set()
    s.box((0, 0, 0.35), (2.6, 2.6, 0.7), MARBLE, 0.08)
    s.turn((0, 0, 0.7), [(0, 0), (0, 1.25), (0.2, 1.3), (0.4, 1.2), (0.5, 1.0), (0.7, 1.08), (0.9, 0.95), (1.1, 0.85), (6, 0.82), (11, 0.72), (11.1, 0.84), (11.3, 0.84), (11.4, 0.74), (11.7, 0.8), (12.1, 1.15), (12.3, 1.2), (12.3, 0)], MARBLE, 32)
    for i in range(16):
        a = i * math.pi / 8
        s.turn((math.cos(a) * 0.8, math.sin(a) * 0.8, 2.0), [(0, 0), (0.1, 0.09), (9.4, 0.07), (9.5, 0)], MARBLE, 6)
    for i in range(8):
        a = i * math.pi / 4
        s.turn((math.cos(a) * 0.85, math.sin(a) * 0.85, 12.2), [(0, 0.05), (0.25, 0.16), (0.5, 0.24), (0.62, 0)], BRASS, 10)
    s.box((0, 0, 13.5), (2.7, 2.7, 1.0), MARBLE, 0.1)


chair_ = chair


def armchair():
    chair_((0, 0, 0), 0, "7a1428")


PIECES = dict(fireplace=(fireplace, 6000), portrait=(portrait, 2000), window=(window, 7000), clock=(clock, 4500), bookcase=(bookcase, 6000), armchair=(armchair, 4500),
              side_table=(side_table, 2500), chandelier=(chandelier, 7000), panelling=(panelling, 500), cornice=(cornice, 700), doorcase=(doorcase, 2600), pillar=(pillar, 3000))
