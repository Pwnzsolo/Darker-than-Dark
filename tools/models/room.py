"""Look test for floor 1: the countess's drawing room, built only from our own shapes and patterns."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from mathutils import Matrix, Vector
import bmesh

reset()
rng = np.random.default_rng(11)
W, D, H = 15, 11, 14  # half width, back wall, height


# ---------------------------------------------------------------- patterns painted in code
def image(name, a):
    h, w = a.shape[:2]
    im = bpy.data.images.new(name, w, h)
    im.pixels.foreach_set(np.concatenate([np.clip(a, 0, 1), np.ones((h, w, 1))], 2).astype(np.float32)[::-1].ravel())
    im.pack()
    return im


srgb = lambda s: np.array([int(s[i : i + 2], 16) / 255 for i in (0, 2, 4)])
grid2 = lambda w, h: np.meshgrid(np.linspace(0, 1, w, False), np.linspace(0, 1, h, False))
n2 = lambda x, y, s, o=0.0: noise(np.stack([x * s, y * s, x * 0 + o], -1))


def petal(x, y, cx, cy, ang, L, w):
    c, s = math.cos(ang), math.sin(ang)
    u, v = (x - cx) * c + (y - cy) * s, -(x - cx) * s + (y - cy) * c
    t = np.clip(u / L, 0, 1)
    return np.abs(v) - w * np.sin(np.pi * t**0.7) * ((u > 0) & (u < L)) + 0.002


def ornament(x, y):
    """One damask palmette centred on 0,0, mirrored left to right."""
    x = np.abs(x)
    fan = [petal(x, y, 0, -0.1, a, L, w) for a, L, w in ((1.57, 0.36, 0.05), (1.16, 0.31, 0.034), (0.76, 0.26, 0.03), (0.32, 0.2, 0.026))]
    root = [petal(x, y, 0, -0.13, a, L, w) for a, L, w in ((-1.57, 0.2, 0.03), (-0.85, 0.15, 0.024))]
    d = np.minimum.reduce(fan + root)
    for cx, cy, r in ((0.2, 0.05, 0.02), (0.24, 0.15, 0.014), (0.09, -0.3, 0.012)):
        d = np.minimum(d, np.hypot(x - cx, y - cy) - r)
    return d


def ogee(x, y):
    """Curved lattice that frames the palmettes."""
    w = 0.25 + 0.25 * np.cos(2 * np.pi * (y - 0.5) + np.pi) * -1
    a = np.abs(np.abs(((x + 0.5) % 1) - 0.5) - w)
    return np.minimum(np.abs(a - 0.012) - 0.007, np.abs(a - 0.04) - 0.0025) * 0.6


def damask(n=1024, base="27555a", ink="5d948a"):
    x, y = grid2(n, n)
    d = np.full_like(x, 1.0)
    for ox, oy in ((0.5, 0.5), (0, 0), (1, 0), (0, 1), (1, 1)):
        d = np.minimum(d, ornament((x - ox) * 1.05, (y - oy) * 0.98))
    d = np.minimum(d, ogee(x, y))
    m = np.clip(0.5 - d * 220, 0, 1)[..., None]
    edge = (np.abs(d) < 0.004)[..., None]
    g = 0.9 + 0.16 * n2(x, y, 300)[..., None]
    return (srgb(base) * (1 - m) + srgb(ink) * m + edge * 0.07) * g


def rug(w=1536, h=1024):
    x, y = grid2(w, h)
    X, Y = (x - 0.5) * 1.5, y - 0.5
    edge = np.minimum(0.75 - np.abs(X), 0.5 - np.abs(Y))
    a = np.empty((h, w, 3))
    a[:] = srgb("6e1a26")
    f = lambda m, c: a.__setitem__(m, srgb(c))
    u, v = (X * 6) % 1 - 0.5, (Y * 6) % 1 - 0.5
    f(ornament(u, v) < 0, "a8763d")
    med = np.abs(X) / 0.42 + np.abs(Y) / 0.33 + 0.05 * np.cos(np.arctan2(Y, X) * 16)
    f(med < 1.05, "d2a45a"), f(med < 1.0, "1d2f45")
    f((med < 0.95) & (ornament(np.abs(X) * 2.3, np.abs(Y) * 2.6 - 0.12) < 0), "c98f4a")
    f(np.abs(med - 0.5) < 0.02, "d2a45a")
    f(edge < 0.115, "d2a45a"), f(edge < 0.108, "1d2f45")
    along = np.where(0.75 - np.abs(X) < 0.5 - np.abs(Y), Y, X)
    across = (edge - 0.062) * 9
    f((edge < 0.108) & (ornament(((along * 9) % 1 - 0.5), across) < 0), "b9474a")
    f(edge < 0.018, "d2a45a"), f(edge < 0.01, "4a1019")
    wear = 0.72 + 0.4 * n2(x, y, 9) + 0.16 * n2(x * 2, y, 420)
    return a * wear[..., None]


def parquet(n=1024):
    x, y = grid2(n, n)
    k = 4
    cx, cy = np.floor(x * k).astype(int), np.floor(y * k).astype(int)
    turn = (cx + cy) % 2 == 0
    u, v = np.where(turn, x, y) * k % 1, np.where(turn, y, x) * k % 1
    plank = np.floor(u * 5)
    tone = noise(np.stack([cx * 3.7, cy * 5.3, plank * 2.9], -1) + 0.5)
    grain = noise(np.stack([u * 60, v * 5, plank * 7 + cx * 3 + cy * 11], -1)) * 0.6 + noise(np.stack([u * 130, v * 9, plank * 3.0], -1)) * 0.4
    gap = np.minimum(np.minimum((u * 5) % 1, 1 - (u * 5) % 1) / 5, np.minimum(v, 1 - v)) < 0.0045
    a = srgb("6a4027") * (0.6 + 0.42 * tone + 0.4 * (grain - 0.4))[..., None]
    return np.where(gap[..., None], srgb("1c0f0a"), a)


# ---------------------------------------------------------------- materials
def mat(name, col="808080", rough=0.6, metal=0.0, img=None, wood=False, glow=0.0, sheen=0.0, scale=1.0, bump=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = (*rgb(col), 1)
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    b.inputs["Sheen Weight"].default_value = sheen
    if img is not None:
        t = n.new("ShaderNodeTexImage")
        t.image = img
        l.new(t.outputs[0], b.inputs["Base Color"])
    if wood or bump:
        tc, mp, no, rp = (n.new("ShaderNode" + k) for k in ("TexCoord", "Mapping", "TexNoise", "ValToRGB"))
        mp.inputs["Scale"].default_value = (7, 7, 0.7) if wood else (6, 6, 6)
        no.inputs["Detail"].default_value = 6
        l.new(tc.outputs["Object"], mp.inputs[0]), l.new(mp.outputs[0], no.inputs["Vector"])
        if wood:
            c = rgb(col)
            rp.color_ramp.elements[0].position, rp.color_ramp.elements[1].position = 0.3, 0.72
            rp.color_ramp.elements[0].color, rp.color_ramp.elements[1].color = (*(c * 0.45), 1), (*(c * 1.5), 1)
            l.new(no.outputs[0], rp.inputs[0]), l.new(rp.outputs[0], b.inputs["Base Color"])
        bp = n.new("ShaderNodeBump")
        bp.inputs["Strength"].default_value = bump or 0.12
        l.new(no.outputs[0], bp.inputs["Height"]), l.new(bp.outputs[0], b.inputs["Normal"])
    if glow:
        b.inputs["Emission Color"].default_value = (*rgb(col), 1)
        b.inputs["Emission Strength"].default_value = glow
    return m


WALNUT = mat("walnut", "6a3c25", 0.38, wood=True)
EBONY = mat("ebony", "2a1a15", 0.32, wood=True)
BRASS = mat("brass", "c0903f", 0.28, 1.0, bump=0.05)
IRON = mat("iron", "1d1a1f", 0.5, 0.8, bump=0.2)
MARBLE = mat("marble", "6a6470", 0.22, bump=0.03)
VELVET = mat("velvet", "7a1428", 0.8, sheen=0.15, bump=0.05)
GREEN = mat("green velvet", "1f4a40", 0.75, sheen=0.6, bump=0.05)
PLASTER = mat("plaster", "8a8088", 0.9, bump=0.12)
WAX = mat("wax", "efe0bd", 0.4, glow=0.25)
FLAME = mat("flame", "ffb347", 0.5, glow=5)
EMBER = mat("ember", "ff5a14", 0.5, glow=5)
SOOT = mat("soot", "151113", 0.95, bump=0.3)
PAPER = mat("wallpaper", rough=0.85, img=image("damask", damask()))
FLOOR = mat("parquet", rough=0.3, img=image("parquet", parquet()))
RUG = mat("rug", rough=0.95, img=image("rug", rug()), sheen=0.0)
SKY = mat("night", "4a6bb0", 0.9, glow=0.8)
FACE = mat("clock face", "e8dcc0", 0.4)


# ---------------------------------------------------------------- builders
def obj(name, bm, m, bevel=0.0, smooth=False, at=(0, 0, 0), rz=0.0):
    me = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me), bm.free()
    me.materials.append(m)
    me.polygons.foreach_set("use_smooth", np.full(len(me.polygons), smooth))
    o = bpy.data.objects.new(name, me)
    o.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(math.radians(rz), 4, "Z")
    bpy.context.scene.collection.objects.link(o)
    if bevel:
        b = o.modifiers.new("b", "BEVEL")
        b.width, b.segments, b.limit_method = bevel, 3, "ANGLE"
    return o


class Set:
    """Pieces that share a place in the room."""
    def __init__(self, at=(0, 0, 0), rz=0):
        self.m = Matrix.Translation(at) @ Matrix.Rotation(math.radians(rz), 4, "Z")

    def _put(self, o):
        o.matrix_world = self.m @ o.matrix_world
        return o

    def box(self, c, s, m, bevel=0.04):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        bmesh.ops.scale(bm, vec=s, verts=bm.verts)
        return self._put(obj("box", bm, m, min(bevel, min(s) * 0.45), at=c))

    def turn(self, c, prof, m, seg=28, axis="Z"):
        """Lathe: prof is (height, radius) pairs."""
        bm = bmesh.new()
        vs = [bm.verts.new((r, 0, z)) for z, r in prof]
        es = [bm.edges.new(p) for p in zip(vs, vs[1:])]
        bmesh.ops.spin(bm, geom=vs + es, cent=(0, 0, 0), axis=(0, 0, 1), angle=2 * math.pi, steps=seg, use_duplicate=False)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.001)
        o = obj("turned", bm, m, 0, True, c)
        if axis == "Y":
            o.matrix_world = Matrix.Translation(c) @ Matrix.Rotation(math.radians(90), 4, "X")
        return self._put(o)

    def run(self, a, b, prof, m):
        """Moulding: prof is (out, up) points, swept from a to b with 'out' to the left of the way."""
        a, b = Vector(a), Vector(b)
        w = (b - a).normalized()
        out = Vector((-w.y, w.x, 0))
        bm = bmesh.new()
        r = [[bm.verts.new(p + out * u + Vector((0, 0, v))) for u, v in prof] for p in (a, b)]
        k = len(prof)
        for i in range(k):
            bm.faces.new((r[0][i], r[0][(i + 1) % k], r[1][(i + 1) % k], r[1][i]))
        bm.faces.new(r[0]), bm.faces.new(r[1][::-1])
        return self._put(obj("moulding", bm, m, 0.015))

    def sheet(self, a, b, c, m, u=1.0, v=1.0):
        """Flat panel from corner a along b and c, with the picture repeated u by v times."""
        a, b, c = map(Vector, (a, b, c))
        bm = bmesh.new()
        f = bm.faces.new([bm.verts.new(p) for p in (a, a + b, a + b + c, a + c)])
        uv = bm.loops.layers.uv.new()
        for lp, t in zip(f.loops, ((0, 0), (u, 0), (u, v), (0, v))):
            lp[uv].uv = t
        me = bpy.data.meshes.new("sheet")
        bm.to_mesh(me), bm.free()
        me.materials.append(m)
        o = bpy.data.objects.new("sheet", me)
        bpy.context.scene.collection.objects.link(o)
        return self._put(o)

    def light(self, c, power, col="ffa04a", size=0.25):
        L = bpy.data.lights.new("l", "POINT")
        L.energy, L.color, L.shadow_soft_size = power * 5, rgb(col), size
        o = bpy.data.objects.new("l", L)
        L.use_shadow = power > 200
        o.location = c
        bpy.context.scene.collection.objects.link(o)
        return self._put(o)

    def candle(self, c, h=0.55, power=25):
        x, y, z = c
        self.turn(c, [(0, 0), (0, 0.1), (h * 0.8, 0.095), (h, 0.085), (h - 0.03, 0)], WAX, 14)
        self.turn((x, y, z + h), [(0, 0), (0.05, 0.035), (0.13, 0.05), (0.24, 0.025), (0.33, 0)], FLAME, 10)
        if power:
            self.light((x, y, z + h + 0.35), power, size=0.12)


CROWN = [(0, 0), (0.12, 0), (0.18, 0.12), (0.3, 0.2), (0.42, 0.42), (0.62, 0.55), (0.68, 0.72), (0.8, 0.76), (0.8, 0.95), (0, 0.95)]
SKIRTING = [(0, 0), (0.28, 0), (0.28, 0.65), (0.2, 0.78), (0.2, 0.86), (0.12, 0.95), (0, 0.95)]
RAIL = [(0, 0), (0.12, 0.02), (0.16, 0.1), (0.28, 0.16), (0.28, 0.28), (0.14, 0.34), (0, 0.34)]
R = Set()
# ---- shell
R.sheet((-W, -16, 0), (2 * W, 0, 0), (0, D + 16, 0), FLOOR, 5, 4.5)
R.sheet((-W, -16, H), (0, D + 16, 0), (2 * W, 0, 0), PLASTER)
R.sheet((-W, D, 0), (2 * W, 0, 0), (0, 0, H), PAPER, 11, 5.1)
R.sheet((W, D, 0), (0, -27, 0), (0, 0, H), PAPER, 9.9, 5.1)
R.sheet((-W, -16, 0), (0, 27, 0), (0, 0, H), PAPER, 9.9, 5.1)
for a, b in (((W, D, 0), (-W, D, 0)), ((-W, D, 0), (-W, -16, 0)), ((W, -16, 0), (W, D, 0))):
    up = lambda z, p=a, q=b: ((*p[:2], z), (*q[:2], z))
    R.run(*up(0), SKIRTING, WALNUT), R.run(*up(4.3), RAIL, WALNUT)
    R.run(*up(H - 0.95), CROWN, WALNUT), R.run(*up(H - 1.6), RAIL, BRASS if False else WALNUT)
    a_, b_ = Vector(a), Vector(b)
    w = (b_ - a_).normalized()
    ang = math.degrees(math.atan2(w.y, w.x))
    n = round((b_ - a_).length / 2.5)
    L = (b_ - a_).length / n
    for i in range(n):  # raised and fielded panels
        s = Set(a_ + w * L * (i + 0.5), ang)
        s.box((0, 0.04, 2.6), (L, 0.1, 3.4), WALNUT, 0.0)
        for z in (1.1, 4.12):
            s.box((0, 0.13, z), (L, 0.14, 0.36), WALNUT, 0.05)
        s.box((-L / 2, 0.13, 2.6), (0.4, 0.14, 3.4), WALNUT, 0.05)
        s.box((0, 0.11, 2.6), (L - 0.85, 0.16, 2.2), WALNUT, 0.12)
for x in (-10, -5, 0, 5, 10):  # ceiling beams
    R.box((x, -2, H - 0.2), (0.6, 27, 0.6), WALNUT, 0.08)
for y in (6, 1, -4):
    R.box((0, y, H - 0.15), (30, 0.5, 0.5), WALNUT, 0.08)
R.box((0, 0.6, 0.03), (15, 10, 0.05), VELVET, 0.02)
R.sheet((-7.45, -4.35, 0.07), (14.9, 0, 0), (0, 9.9, 0), RUG)

# ---- fireplace with carved surround
F = Set((0, D, 0))
F.box((0, -0.9, 9.8), (6.6, 1.8, 8.4), PLASTER, 0.05), F.sheet((-3.31, -1.81, 5.6), (6.62, 0, 0), (0, 0, H - 5.6), PAPER, 2.4, 3.06)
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

# ---- portrait of the lady of the house: our own vampire, in a carved gold frame
pic = bpy.data.images.load(os.path.abspath(os.path.join(OUT, "portrait.png")))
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
for x in (-2.9, 2.9):
    for dx, hh in ((-0.32, 0.55), (0.0, 0.85), (0.3, 0.42)):
        F.turn((x + dx, -2.3, 5.64), [(0, 0), (0, 0.17), (0.05, 0.17), (0.08, 0.05), (0.2, 0.05), (0.24, 0.12), (0.3, 0.12), (0.3, 0)], BRASS)
        F.candle((x + dx, -2.3, 5.92), hh, 30 if dx == 0 else 0)

# ---- arched windows with moonlight and velvet curtains
for x in (-9.6, 9.6):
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
    o = bpy.data.objects.new("moon", L)
    o.matrix_world = Matrix.Translation((x * 0.95, D - 1.5, 9)) @ Vector((x * 0.6, 12, 9)).to_track_quat("Z", "Y").to_matrix().to_4x4()
    bpy.context.scene.collection.objects.link(o)

# ---- longcase clock
C = Set((-5.2, D - 0.95, 0))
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

# ---- bookcase
K = Set((5.4, D - 0.85, 0))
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

# ---- wingback chair, buttoned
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


chair((-7.4, 3.6, 0.08), 48, "7a1428")
chair((7.4, 4.0, 0.08), -48, "7a1428")
T = Set((-8.6, 7.2, 0.0))
T.turn((0, 0, 0), [(0, 0.8), (0.12, 0.8), (0.25, 0.3), (0.5, 0.16), (0.9, 0.24), (1.3, 0.12), (2.2, 0.14), (2.45, 0.4), (2.6, 1.15), (2.75, 1.2), (2.8, 1.12), (2.8, 0)], WALNUT, 36)
T.turn((0, 0.1, 2.8), [(0, 0.28), (0.06, 0.28), (0.12, 0.08), (0.5, 0.06), (0.6, 0.14), (0.9, 0.07), (1.1, 0.2), (1.2, 0.2), (1.2, 0)], BRASS)
T.candle((0, 0.1, 4.0), 0.6, 60)
for i, (w, r_) in enumerate(((0.85, 12), (0.75, -8))):
    o = T.box((0.5, -0.5, 2.9 + i * 0.18), (w, 0.6, 0.16), BOOKS[i], 0.04)
    o.matrix_world = o.matrix_world @ Matrix.Rotation(math.radians(r_), 4, "Z")

# ---- chandelier
Q = Set((0, -0.5, 10.3))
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


# ---- the household
def bring(name, at, rz):
    with bpy.data.libraries.load(os.path.abspath(os.path.join(OUT, name + ".blend"))) as (src, dst):
        dst.objects = src.objects
    for o in dst.objects:
        if o.type == "MESH":
            bpy.context.scene.collection.objects.link(o)
            o.matrix_world = Matrix.Translation(at) @ Matrix.Rotation(math.radians(rz), 4, "Z")


if "empty" not in sys.argv:
    bring("werewolf", (-3.6, 2.4, 0.08), 20)
    bring("vampire", (3.3, 2.6, 0.08), -16)
L = bpy.data.lights.new("fill", "AREA")
L.energy, L.color, L.size = 2600, rgb("ffd9b8"), 9
o = bpy.data.objects.new("fill", L)
o.location, o.rotation_euler = (0, -11, 10), (math.radians(58), 0, 0)
bpy.context.scene.collection.objects.link(o)

sc = bpy.context.scene
sc.render.engine = "BLENDER_EEVEE"
sc.eevee.taa_render_samples = 64
sc.eevee.use_raytracing = True
sc.render.resolution_x, sc.render.resolution_y = 1600, 900
sc.view_settings.view_transform = "AgX"
sc.view_settings.look = "AgX - Medium High Contrast"
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
bg = next(x for x in w.node_tree.nodes if x.type == "BACKGROUND")
bg.inputs[0].default_value, bg.inputs[1].default_value = (*rgb("5a5478"), 1), 0.8
cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.lens = 25
cam.location = (0, -12.5, 5.0)
cam.rotation_euler = (Vector((0, 8, 5.9)) - cam.location).to_track_quat("-Z", "Y").to_euler()
sc.collection.objects.link(cam)
sc.camera = cam
sc.render.filepath = os.path.abspath(os.path.join(OUT, "room.png"))
bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.path.join(OUT, "room.blend")), compress=True)
print("room done")
