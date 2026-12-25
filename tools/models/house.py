"""Patterns, materials and builders for the mansion's furniture (shared by room.py and props.py)."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from mathutils import Matrix, Vector
import bmesh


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
