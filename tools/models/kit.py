"""Sculpting kit for Lewter's original models.

Shapes are signed distance fields blended together like clay, turned into a mesh with OpenVDB and
coloured per vertex. Run a model with: blender -b --factory-startup -P tools/models/<name>.py
Units are Roblox studs. Z is up and creatures face -Y.
"""
import bpy, math, os, sys
import numpy as np
import openvdb

V = lambda *a: np.array(a, dtype=np.float32)
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "build", "models")


def rgb(h):
    """Hex colour to linear."""
    c = np.array([int(h[i : i + 2], 16) for i in (0, 2, 4)]) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).astype(np.float32)


def rot(rx=0, ry=0, rz=0):
    rx, ry, rz = map(math.radians, (rx, ry, rz))
    cx, sx, cy, sy, cz, sz = math.cos(rx), math.sin(rx), math.cos(ry), math.sin(ry), math.cos(rz), math.sin(rz)
    return (
        np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
        @ np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
        @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    ).astype(np.float32)


# ---------------------------------------------------------------- shapes: (distance function, low, high)
def ball(c, r, R=None):
    """Ellipsoid with radii r, optionally rotated."""
    c, r = V(*c), V(*(r if hasattr(r, "__len__") else (r, r, r)))

    def f(p):
        q = p - c
        if R is not None:
            q = q @ R
        k0 = np.linalg.norm(q / r, axis=-1)
        k1 = np.linalg.norm(q / (r * r), axis=-1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-5)

    m = float(r.max())
    return f, c - (m if R is not None else r), c + (m if R is not None else r)


def limb(a, b, ra, rb):
    """Capsule whose radius changes from ra to rb."""
    a, b = V(*a), V(*b)
    ab = b - a
    L = float(ab @ ab)

    def f(p):
        t = np.clip(((p - a) @ ab) / L, 0, 1)
        return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)

    m = max(ra, rb)
    return f, np.minimum(a, b) - m, np.maximum(a, b) + m


def box(c, h, r=0.03, R=None):
    """Rounded box with half sizes h."""
    c, h = V(*c), V(*h)

    def f(p):
        q = p - c
        if R is not None:
            q = q @ R
        q = np.abs(q) - (h - r)
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r

    m = float(np.linalg.norm(h)) if R is not None else h
    return f, c - m, c + m


def gem(a, b, r, tip=0.35, sides=6, turn=0.0, flat=1.0):
    """Cut crystal from a to b: a prism with a pointed end that takes up `tip` of its length."""
    a, b = V(*a), V(*b)
    L = float(np.linalg.norm(b - a))
    w = (b - a) / L
    u = np.cross(w, V(0, 1, 0) if abs(w[1]) < 0.9 else V(1, 0, 0))
    u = u / np.linalg.norm(u)
    v = np.cross(w, u)
    ang = [turn + 2 * math.pi * i / sides for i in range(sides)]
    s = math.hypot(r, L * tip)
    cs, sn = L * tip / s, r / s

    def f(p):
        q = p - a
        t, x, y = q @ w, q @ u, (q @ v) / flat
        side = np.max([x * math.cos(k) + y * math.sin(k) for k in ang], 0)
        return np.maximum.reduce([side - r, side * cs + (t - L) * sn, -t])

    m = r * 1.2
    return f, np.minimum(a, b) - m, np.maximum(a, b) + m


def ring(c, R0, r, R=None):
    c = V(*c)

    def f(p):
        q = p - c
        if R is not None:
            q = q @ R
        return np.hypot(np.hypot(q[..., 0], q[..., 1]) - R0, q[..., 2]) - r

    return f, c - (R0 + r), c + (R0 + r)


def flip(s):
    f, lo, hi = s
    m = V(-1, 1, 1)
    return (lambda p: f(p * m)), V(-hi[0], lo[1], lo[2]), V(-lo[0], hi[1], hi[2])


# ---------------------------------------------------------------- noise
_rng = np.random.default_rng(7)
_lat = _rng.random((32, 32, 32)).astype(np.float32)


def noise(p, s=1.0, off=0.0):
    """Smooth value noise, 0 to 1. s may be a 3-vector, so stretched noise makes fur or wood grain."""
    q = p * np.asarray(s, dtype=np.float32) + off + 100
    i = np.floor(q).astype(np.int32)
    f = q - i
    f = f * f * (3 - 2 * f)
    i &= 31
    j = (i + 1) & 31
    x0, y0, z0, x1, y1, z1 = i[..., 0], i[..., 1], i[..., 2], j[..., 0], j[..., 1], j[..., 2]
    fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
    a = _lat[x0, y0, z0] * (1 - fx) + _lat[x1, y0, z0] * fx
    b = _lat[x0, y1, z0] * (1 - fx) + _lat[x1, y1, z0] * fx
    c = _lat[x0, y0, z1] * (1 - fx) + _lat[x1, y0, z1] * fx
    d = _lat[x0, y1, z1] * (1 - fx) + _lat[x1, y1, z1] * fx
    return (a * (1 - fy) + b * fy) * (1 - fz) + (c * (1 - fy) + d * fy) * fz


# ---------------------------------------------------------------- clay
LAYERS = []  # every finished layer, for export.py
EXPORT = False


class Clay:
    def __init__(self, lo, hi, voxel=0.03, colour="808080"):
        self.lo, self.v = V(*lo), voxel
        n = np.ceil((V(*hi) - self.lo) / voxel).astype(int) + 1
        self.n = n
        self.d = np.full(n, 1.0, np.float32)
        self.c = np.empty((*n, 3), np.float32)
        self.c[:] = rgb(colour)
        self.xf = None  # (pivot, scale, shift): grows and moves shapes added while it is set

    def _place(self, s):
        if self.xf is None:
            return s
        f, lo, hi = s
        o, k, m = V(*self.xf[0]), self.xf[1], V(*self.xf[2])
        return (lambda p: f((p - m - o) / k + o) * k), (lo - o) * k + o + m, (hi - o) * k + o + m

    def pts(self, sl=None):
        sl = sl or tuple(slice(0, k) for k in self.n)
        g = np.meshgrid(*[np.arange(s.start, s.stop, dtype=np.float32) for s in sl], indexing="ij")
        return np.stack(g, -1) * self.v + self.lo

    def _sl(self, lo, hi, m):
        a = np.clip(np.floor((lo - m - self.lo) / self.v).astype(int), 0, self.n)
        b = np.clip(np.ceil((hi + m - self.lo) / self.v).astype(int) + 1, 0, self.n)
        return None if (b <= a).any() else tuple(slice(int(x), int(y)) for x, y in zip(a, b))

    def add(self, s, k=0.1, col=None, sym=False):
        """Blend a shape in; k is how soft the join is."""
        for t in (s, flip(s)) if sym else (s,):
            f, lo, hi = self._place(t)
            sl = self._sl(lo, hi, 0.2 + k)
            if sl is None:
                continue
            e, d = f(self.pts(sl)), self.d[sl]
            h = np.clip(0.5 + 0.5 * (d - e) / max(k, 1e-4), 0, 1)
            self.d[sl] = d + (e - d) * h - k * h * (1 - h)
            if col is not None:
                self.c[sl] += (rgb(col) - self.c[sl]) * h[..., None]
        return self

    def cut(self, s, k=0.05, col=None, sym=False):
        for t in (s, flip(s)) if sym else (s,):
            f, lo, hi = self._place(t)
            sl = self._sl(lo, hi, 0.1 + k)
            if sl is None:
                continue
            e, d = -f(self.pts(sl)), self.d[sl]
            h = np.clip(0.5 - 0.5 * (d - e) / max(k, 1e-4), 0, 1)
            self.d[sl] = d + (e - d) * h + k * h * (1 - h)
            if col is not None:
                self.c[sl] += (rgb(col) - self.c[sl]) * h[..., None]
        return self

    def tuft(self, at, way, length, r, col, bend=(0, 0, -0.3), k=0.05, sym=False):
        """A curved, pointed lock of fur."""
        at, way = V(*at), V(*way)
        way = way / np.linalg.norm(way)
        mid = at + way * length * 0.5
        w2 = way + V(*bend)
        tip = mid + w2 / np.linalg.norm(w2) * length * 0.55
        self.add(limb(at, mid, r, r * 0.72), k, col, sym)
        self.add(limb(mid, tip, r * 0.72, 0.012), 0.02, col, sym)

    def value(self, p):
        i = np.clip(np.rint((p - self.lo) / self.v).astype(int), 0, self.n - 1)
        return self.d[i[..., 0], i[..., 1], i[..., 2]]

    def grad(self, p):
        e = self.v
        g = np.stack([self.value(p + V(*(e * (j == i) for j in range(3)))) - self.value(p - V(*(e * (j == i) for j in range(3)))) for i in range(3)], -1)
        return g / np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-5)

    def snap(self, p):
        """Move a point onto the surface."""
        p = V(*p)
        for _ in range(6):
            p = p - self.grad(p) * self.value(p) * 0.9
        return p, self.grad(p)

    def shell(self, thick, region, colour):
        """Clothing: a layer over this body wherever region(points) is below zero."""
        o = Clay.__new__(Clay)
        o.lo, o.v, o.n = self.lo, self.v, self.n
        o.d = np.maximum(self.d - thick, region(self.pts()))
        o.xf = None
        o.c = np.empty_like(self.c)
        o.c[:] = rgb(colour)
        return o

    def mesh(self, name, paint=None, rough=0.8, metal=0.0, glow=0.0):
        LAYERS.append((self, name, paint, rough, metal))
        if EXPORT:
            return None  # export.py merges the layers itself
        g = openvdb.FloatGrid(1.0)
        g.copyFromArray(self.d)
        pts, tris, quads = g.convertToPolygons(isovalue=0.0, adaptivity=0.0)
        if len(pts) == 0:
            raise RuntimeError(name + " is empty")
        i = np.clip(np.rint(pts).astype(int), 0, self.n - 1)
        col = self.c[i[:, 0], i[:, 1], i[:, 2]]
        p = pts.astype(np.float32) * self.v + self.lo
        if paint:
            col = paint(p, col, self.grad(p))
        me = bpy.data.meshes.new(name)
        me.from_pydata(p.tolist(), [], quads[:, ::-1].tolist())
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        a.data.foreach_set("color", np.c_[np.clip(col, 0, 1), np.ones(len(col))].astype(np.float32).ravel())
        me.materials.append(material(name, rough, metal, glow))
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        # Voxel steps show as facets unless the surface is relaxed a little.
        s = ob.modifiers.new("relax", "SMOOTH")
        s.factor, s.iterations = 0.5, 2
        return ob


def material(name, rough, metal, glow):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == "BSDF_PRINCIPLED")
    c = n.new("ShaderNodeVertexColor")
    c.layer_name = "Col"
    l.new(c.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    if glow:
        l.new(c.outputs["Color"], b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = glow
    return m


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


# ---------------------------------------------------------------- pictures
def shot(path, views, look, dist, size=(620, 800), samples=32, backdrop="3a3340"):
    """Render the scene from several angles (degrees around, degrees up) as one strip."""
    from mathutils import Vector

    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE"
    sc.eevee.taa_render_samples = samples
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.view_settings.view_transform = "Khronos PBR Neutral"
    w = bpy.data.worlds.new("w")
    sc.world = w
    w.use_nodes = True
    bg = next(x for x in w.node_tree.nodes if x.type == "BACKGROUND")
    bg.inputs[0].default_value = (*rgb(backdrop), 1)
    bg.inputs[1].default_value = 1.6
    me = bpy.data.meshes.new("ground")
    me.from_pydata([(-400, -400, 0), (400, -400, 0), (400, 400, 0), (-400, 400, 0)], [], [(0, 1, 2, 3)])
    a = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
    a.data.foreach_set("color", np.tile([*rgb("5a4a48"), 1], 4).astype(np.float32))
    g = material("ground", 0.8, 0, 0)
    n, l = g.node_tree.nodes, g.node_tree.links
    geo, dist_, ramp, mix, em = (n.new("ShaderNode" + t) for t in ("NewGeometry", "VectorMath", "MapRange", "MixShader", "Emission"))
    dist_.operation = "LENGTH"
    ramp.inputs[1].default_value, ramp.inputs[2].default_value = 3, 11
    em.inputs[0].default_value, em.inputs[1].default_value = (*rgb(backdrop), 1), 1.6
    out = next(x for x in n if x.type == "OUTPUT_MATERIAL")
    l.new(geo.outputs["Position"], dist_.inputs[0])
    l.new(dist_.outputs["Value"], ramp.inputs[0])
    l.new(ramp.outputs[0], mix.inputs[0])
    l.new(next(x for x in n if x.type == "BSDF_PRINCIPLED").outputs[0], mix.inputs[1])
    l.new(em.outputs[0], mix.inputs[2])
    l.new(mix.outputs[0], out.inputs[0])
    me.materials.append(g)
    sc.collection.objects.link(bpy.data.objects.new("ground", me))
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.lens = 60
    sc.collection.objects.link(cam)
    sc.camera = cam
    rig = []
    for az, el, power, tint, s in ((-40, 42, 1100, "ffe6c8", 3), (55, 15, 700, "b9c4ff", 6), (160, 40, 1500, "9fc0ff", 3)):
        L = bpy.data.lights.new("l", "AREA")
        L.energy, L.color, L.size = power, rgb(tint), s
        o = bpy.data.objects.new("l", L)
        sc.collection.objects.link(o)
        rig.append((o, az, el))
    look = Vector(look)
    strips = []
    aim = lambda o, pos: (setattr(o, "location", pos), setattr(o, "rotation_euler", (look - pos).to_track_quat("-Z", "Y").to_euler()))
    at = lambda az, el, r: look + Vector((math.sin(math.radians(az)) * math.cos(math.radians(el)), -math.cos(math.radians(az)) * math.cos(math.radians(el)), math.sin(math.radians(el)))) * r
    for k, (az, el, *near) in enumerate(views):  # a view may add its own (target, distance)
        mid = Vector(near[0]) if near else look
        cam.location = at(az, el, near[1] if near else dist) - look + mid
        cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
        for o, a2, e2 in rig:
            aim(o, at(az + a2, e2, 9))
        sc.render.filepath = os.path.abspath(f"{path}_{k}.png")
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(sc.render.filepath)
        px = np.empty(len(im.pixels), np.float32)
        im.pixels.foreach_get(px)
        strips.append(px.reshape(size[1], size[0], 4))
        os.remove(sc.render.filepath)
    all_ = np.concatenate(strips, 1)
    im = bpy.data.images.new("sheet", all_.shape[1], all_.shape[0])
    im.pixels.foreach_set(all_.ravel())
    im.filepath_raw, im.file_format = os.path.abspath(path + ".png"), "PNG"
    im.save()
    print("saved", path + ".png")
