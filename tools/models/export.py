"""Turns a sculpted creature into a game-ready R15 body: 15 slim meshes that share one baked texture.

blender -b --factory-startup -P tools/models/export.py -- werewolf
Writes build/models/<name>/: meshes.luau (read by the upload step), rig.json, and the texture maps.
"""
import base64, importlib, json, os, sys, time
sys.path.insert(0, os.path.dirname(__file__))
import kit
from kit import *

SIDED = ("UpperArm", "LowerArm", "Hand", "UpperLeg", "LowerLeg", "Foot", "Wing")
MIDDLE = ("Waist", "Neck", "Club", "Jaw")  # joints there is only one of; every other one has a left and a right
VOX, SIZE = 0.022, 1024
T0 = time.time()
say = lambda *a: print("%5.0fs" % (time.time() - T0), *a, flush=True)


def seg(p, a, b, r):
    a, b = V(*a), V(*b)
    t = np.clip(((p - a) @ (b - a)) / float((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * (b - a), axis=-1) - r


def bones(rig):
    out = {}
    m = lambda q: (-q[0], q[1], q[2])
    for k, segs in rig["own"].items():
        if k in SIDED:
            out["Left" + k] = segs
            out["Right" + k] = [(m(a), m(b), r) for a, b, r in segs]
        else:
            out[k] = segs
    return out


def tri_sample(c, p):
    """Trilinear distance lookup in a layer; far away counts as 1."""
    q = (p - c.lo) / c.v
    i = np.floor(q).astype(np.int32)
    ok = ((i >= 0) & (i < c.n - 1)).all(-1)
    out = np.ones(p.shape[:-1], np.float32)
    i, f = i[ok], (q[ok] - i[ok]).astype(np.float32)
    x, y, z = i.T
    d, (fx, fy, fz) = c.d, f.T
    L = lambda a, b, t: a + (b - a) * t
    out[ok] = L(L(L(d[x, y, z], d[x + 1, y, z], fx), L(d[x, y + 1, z], d[x + 1, y + 1, z], fx), fy),
                L(L(d[x, y, z + 1], d[x + 1, y, z + 1], fx), L(d[x, y + 1, z + 1], d[x + 1, y + 1, z + 1], fx), fy), fz)
    return out


def merge(layers, box=None, vox=VOX):
    """One solid: per voxel the nearest layer and its number."""
    lo, hi = np.full(3, 9e9), np.full(3, -9e9)
    for c, *_ in layers:
        w = np.argwhere(c.d < 0)
        lo, hi = np.minimum(lo, c.lo + w.min(0) * c.v), np.maximum(hi, c.lo + w.max(0) * c.v)
    if box:  # just this region, finer
        lo, hi = np.maximum(lo, box[0]), np.minimum(hi, box[1])
    g = Clay(lo - 0.12, hi + 0.12, vox)
    g.id = np.zeros(g.n, np.int8)
    for z in range(0, g.n[2], 24):
        sl = (slice(0, g.n[0]), slice(0, g.n[1]), slice(z, min(z + 24, g.n[2])))
        p = g.pts(sl)
        for k, (c, *_) in enumerate(layers):
            if p[0, 0, -1, 2] < c.lo[2] or p[0, 0, 0, 2] > c.lo[2] + c.n[2] * c.v:
                continue
            e = tri_sample(c, p)
            near = e < g.d[sl]
            g.d[sl][near], g.id[sl][near] = e[near], k
    return g


def no_crumbs(p, quads, near=None, least=0.03):
    """Drop the loose chips that a cut through torn cloth leaves in the air. With `near` (each point's distance to the
    bone) only the piece round the bone stays."""
    lab = np.arange(len(p))
    while True:
        new = lab.copy()
        np.minimum.at(new, quads.ravel(), np.repeat(lab[quads].min(1), 4))
        new = new[new]
        if (new == lab).all():
            break
        lab = new
    face = lab[quads[:, 0]]
    ids, count = np.unique(face, return_counts=True)
    keep = ids[count > least * count.max()]
    if near is not None:
        keep = keep[[np.argmin([np.percentile(near[lab == i], 20) for i in keep])]]
    quads = quads[np.isin(face, keep)]
    used = np.unique(quads)
    to = np.zeros(len(p), quads.dtype)
    to[used] = np.arange(len(used))
    return p[used], to[quads]


def part(g, layers, rig, name, segs_all):
    """The piece of skin that bone owns, closed off just past the joint so bends show no gap."""
    segs = segs_all[name]
    base = name.replace("Left", "").replace("Right", "")
    pad = rig.get("pad", {}).get(base, 1.3 if name in ("Head", "UpperTorso", "LowerTorso") else 0.95)
    lo = np.min([np.minimum(a, b) for a, b, _ in segs], 0) - pad
    hi = np.max([np.maximum(a, b) for a, b, _ in segs], 0) + pad
    a = np.clip(((lo - g.lo) / g.v).astype(int), 0, g.n)
    b = np.clip(((hi - g.lo) / g.v).astype(int), 0, g.n)
    sl = tuple(slice(int(x), int(y)) for x, y in zip(a, b))
    p = g.pts(sl)
    mine = np.min([seg(p, *s) for s in segs], 0)
    other = np.full(mine.shape, 9.0, np.float32)
    arm = base in ("Hand", "LowerArm")
    for k, ss in segs_all.items():
        # finger tips that hang beside a thigh are the hand's, not the leg's: there is air between them
        if k != name and not (arm and "Leg" in k):
            for s in ss:
                other = np.minimum(other, seg(p, *s))
    t = (mine - other) * 0.5
    for k, (_, lname, *_r) in enumerate(layers):  # layers pinned to one part, such as a belt
        own = rig["only"].get(lname)
        if own:
            m = g.id[sl] == k
            # split between the parts it may ride on, nearest first: a left shoe never lands on the right foot
            rival = [seg(p, *s) for j, ss in segs_all.items() if j != name and j.replace("Left", "").replace("Right", "") in own for s in ss]
            if base not in own:
                t[m] = 0.3
            else:
                t[m] = np.clip((mine - np.min(rival, 0)) * 0.5, -0.3, 0.3)[m] if rival else -0.3
    c = Clay.__new__(Clay)
    c.lo, c.v, c.n = g.lo + a * g.v, g.v, b - a
    over = 0.13
    c.d = np.maximum(g.d[sl] + np.clip(t + 0.015, 0, over) * 0.3, t - over).astype(np.float32)
    grid = openvdb.FloatGrid(1.0)
    grid.copyFromArray(c.d)
    pts, tris, quads = grid.convertToPolygons(isovalue=0.0, adaptivity=0.0)
    p = pts.astype(np.float32) * c.v + c.lo
    if base in ("Foot", "Hand") and p[:, 0].min() < -0.12 and p[:, 0].max() > 0.12:
        raise SystemExit(f"Error: {name} reaches across the middle: it carries a piece of the other side")
    if arm or base == "UpperLeg":
        p, quads = no_crumbs(p, quads, np.min([seg(p, *s) for s in segs], 0))
    elif base == "LowerLeg":  # a hanging hand's finger tips again, but a stone shin is several stones
        p, quads = no_crumbs(p, quads, least=0.25)
    elif base != "Head":
        p, quads = no_crumbs(p, quads)
    return p, quads[:, ::-1], c


def whole(g):
    grid = openvdb.FloatGrid(1.0)
    grid.copyFromArray(g.d)
    pts, tris, quads = grid.convertToPolygons(isovalue=0.0, adaptivity=0.0)
    return pts.astype(np.float32) * g.v + g.lo, quads[:, ::-1], g


def colours(g, layers, p):
    near = np.stack([tri_sample(c, p) for c, *_ in layers])  # exact, so painted edges stay crisp
    ids = near.argmin(0)
    col, rm = np.zeros((len(p), 3), np.float32), np.zeros((len(p), 3), np.float32)
    n = g.grad(p)
    for k, (c, _, paint, rough, metal) in enumerate(layers):
        m = ids == k
        if not m.any():
            continue
        q = p[m]
        j = np.clip(np.rint((q - c.lo) / c.v).astype(int), 0, c.n - 1)
        col[m] = c.c[j[:, 0], j[:, 1], j[:, 2]]
        if paint:
            col[m] = paint(q, col[m], n[m])
        rm[m] = (rough, metal, 0)
    ao = np.ones(len(p), np.float32)
    for h, w in ((0.06, 0.25), (0.14, 0.3), (0.3, 0.3)):  # soft shadows in the creases
        ao -= w * np.clip(1 - g.value(p + n * h) / h, 0, 1)
    for k, (_, lname, *_r) in enumerate(layers):
        if lname in ("Eyes", "Claws", "Brass", "Gold", "Ruby"):
            ao[ids == k] = np.maximum(ao[ids == k], 0.85)
    return np.clip(col, 0, 1) * np.clip(ao, 0.25, 1)[:, None], rm


def mesh_object(name, p, faces, attrs):
    me = bpy.data.meshes.new(name)
    me.from_pydata(p.tolist(), [], faces.tolist())
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    for k, c in attrs.items():
        a = me.color_attributes.new(k, "FLOAT_COLOR", "POINT")
        a.data.foreach_set("color", np.c_[c, np.ones(len(c))].astype(np.float32).ravel())
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    s = o.modifiers.new("relax", "SMOOTH")
    s.factor, s.iterations = 0.5, 2
    return o


def pick(objs, active):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def apply(o):
    pick([o], o)
    for m in list(o.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def emit(attr):
    m = bpy.data.materials.new("emit " + attr)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    n.clear()
    c, e, o = n.new("ShaderNodeVertexColor"), n.new("ShaderNodeEmission"), n.new("ShaderNodeOutputMaterial")
    c.layer_name = attr
    l.new(c.outputs[0], e.inputs[0]), l.new(e.outputs[0], o.inputs[0])
    return m


def run(name):
    kit.EXPORT = True
    mod = importlib.import_module(name)
    layers, rig = list(kit.LAYERS), mod.RIG
    out = os.path.abspath(os.path.join(OUT, name))
    os.makedirs(out, exist_ok=True)
    say("sculpted", len(layers), "layers")
    size = rig.get("size", SIZE)
    g = merge(layers, None, rig.get("vox", VOX))
    say("merged", g.n)
    reset()
    sc = bpy.context.scene
    solo = rig.get("solo")  # parts made of whole layers instead of regions of the body
    B = solo or bones(rig)
    highs, lows, weights = {}, {}, {}
    for b in B:
        gg, mine = g, layers
        if solo:
            mine = [q for q in layers if q[1] in solo[b]]
            gg = merge(mine, None, 0.03 if b in rig["clear"] else 0.015)
        elif b == "Head":
            top = np.max([np.maximum(q, r) for q, r, _ in B[b]], 0) + rig.get("pad", {}).get("Head", 1.4)
            low = np.min([np.minimum(q, r) for q, r, _ in B[b]], 0) - rig.get("pad", {}).get("Head", 1.4)
            gg = merge(layers, (low, top), rig.get("face_vox", 0.013))
        p, f, c = whole(gg) if solo else part(gg, layers, rig, b, B)
        if len(p) < 50:
            continue
        col, rm = colours(gg, mine, p)
        highs[b] = h = mesh_object(b + "_high", p, f, {"Col": col, "RM": rm})
        apply(h)
        weights[b] = sum(q.area for q in h.data.polygons) * {"Head": 3.4}.get(b, 1.6 if "Hand" in b or "Foot" in b else 1.0) * rig.get("weight", {}).get(b.replace("Left", "").replace("Right", ""), 1)
    say("split into", len(highs))
    tot = sum(weights.values())
    for b, h in highs.items():
        lo = h.copy()
        lo.data = h.data.copy()
        lo.name = b
        sc.collection.objects.link(lo)
        want = rig["tris"] * weights[b] / tot
        # drop loose crumbs, then slim
        d = lo.modifiers.new("d", "DECIMATE")
        d.ratio = min(1, want / (2 * len(lo.data.polygons)))
        d.use_collapse_triangulate = True
        apply(lo)
        say(b, "wants", int(want), "has", len(lo.data.polygons))
        lows[b] = lo
    L = list(lows.values())
    pick(L, L[0])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(rig.get("uv", 62)), island_margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    for b, o in lows.items():
        k = {"Head": 1.7, "UpperTorso": 1.1}.get(b, 0.85 if "Leg" in b else 1.0)
        uv = np.empty(len(o.data.loops) * 2, np.float32)
        o.data.uv_layers.active.uv.foreach_get("vector", uv)
        o.data.uv_layers.active.uv.foreach_set("vector", uv * k)
    pick(L, L[0])
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT"), bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=0.004, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    say("unwrapped", sum(len(o.data.polygons) for o in L), "triangles")

    sc.render.engine = "CYCLES"
    sc.cycles.samples, sc.cycles.device = 4, "CPU"
    bk = sc.render.bake
    bk.use_selected_to_active, bk.use_clear, bk.margin = True, False, 6
    bk.cage_extrusion, bk.max_ray_distance = rig.get("cage", (0.03, 0.07))
    target = bpy.data.materials.new("target")
    target.use_nodes = True
    tn = target.node_tree.nodes.new("ShaderNodeTexImage")
    target.node_tree.nodes.active = tn
    for o in L:
        o.data.materials.clear(), o.data.materials.append(target)
    maps = {}
    for kind, attr, typ, space in (("color", "Col", "EMIT", "sRGB"), ("rm", "RM", "EMIT", "Non-Color"), ("normal", "Col", "NORMAL", "Non-Color")):
        im = bpy.data.images.new(kind, size, size, alpha=False)
        im.colorspace_settings.name = space
        im.generated_color = (0.5, 0.5, 1, 1) if kind == "normal" else (0.1, 0.08, 0.08, 1)
        tn.image = im
        mat_ = emit(attr)
        for b in lows:
            highs[b].data.materials.clear(), highs[b].data.materials.append(mat_)
        for b, lo in lows.items():
            for o in sc.objects:  # only this pair: the whole scene would be loaded again for each part
                o.hide_render = o not in (highs[b], lo)
            pick([highs[b], lo], lo)
            bpy.ops.object.bake(type=typ)
        for o in sc.objects:
            o.hide_render = False
        maps[kind] = im
    say("baked")
    a = np.empty(size * size * 4, np.float32)
    maps["rm"].pixels.foreach_get(a)
    a = a.reshape(-1, 4)
    for kind, ch in (("rough", 0), ("metal", 1)):
        im = bpy.data.images.new(kind, size, size, alpha=False)
        im.colorspace_settings.name = "Non-Color"
        q = np.ones_like(a)
        q[:, :3] = a[:, ch : ch + 1]
        im.pixels.foreach_set(q.ravel())
        maps[kind] = im
    for kind in ("color", "normal", "rough", "metal"):
        maps[kind].filepath_raw, maps[kind].file_format = os.path.join(out, kind + ".png"), "PNG"
        maps[kind].save()

    # ---- game space: x to -x, up is Y, front is -Z
    G = lambda q: np.stack([-q[..., 0], q[..., 2], q[..., 1]], -1)
    info = {"name": name, "root": G(V(*rig["root"])).tolist(), "joints": {}, "parts": {}}
    for k, q in rig["joints"].items():
        if k in MIDDLE:
            info["joints"][k] = G(V(*q)).tolist()
        else:
            info["joints"]["Left" + k] = G(V(*q)).tolist()
            info["joints"]["Right" + k] = G(V(-q[0], q[1], q[2])).tolist()
    blobs = {}
    for b, o in lows.items():
        me = o.data
        n = len(me.loops)
        vi, co, no, uv = np.empty(n, np.int32), np.empty(len(me.vertices) * 3, np.float32), np.empty(n * 3, np.float32), np.empty(n * 2, np.float32)
        me.loops.foreach_get("vertex_index", vi), me.vertices.foreach_get("co", co)
        me.corner_normals.foreach_get("vector", no), me.uv_layers.active.uv.foreach_get("vector", uv)
        co, no, uv = G(co.reshape(-1, 3)), G(no.reshape(-1, 3)), uv.reshape(-1, 2).copy()
        uv[:, 1] = 1 - uv[:, 1]
        lo_, hi_ = co.min(0), co.max(0)
        mid = (lo_ + hi_) / 2
        info["parts"][b] = {"size": (hi_ - lo_).tolist(), "at": mid.tolist(), "tris": n // 3}
        if b in rig.get("clear", {}):
            info["parts"][b]["clear"] = rig["clear"][b]
        head = np.array([len(co), n], np.uint32).tobytes()
        blobs[b] = base64.b64encode(head + (co - mid).astype("<f4").tobytes() + vi.astype("<u4").tobytes() + no.astype("<f4").tobytes() + uv.astype("<f4").tobytes()).decode()
    json.dump(info, open(os.path.join(out, "rig.json"), "w"), indent=1)
    json.dump(blobs, open(os.path.join(out, "meshes.json"), "w"))

    # ---- what the game will get, as a picture
    pm = bpy.data.materials.new("game")
    pm.use_nodes = True
    nt = pm.node_tree
    bs = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")
    for kind, slot in (("color", "Base Color"), ("rough", "Roughness"), ("metal", "Metallic"), ("normal", None)):
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = maps[kind]
        if slot:
            nt.links.new(t.outputs[0], bs.inputs[slot])
        else:
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(t.outputs[0], nm.inputs["Color"]), nt.links.new(nm.outputs[0], bs.inputs["Normal"])
    for o in L:
        o.data.materials.clear(), o.data.materials.append(pm)
    for b, see in rig.get("clear", {}).items():
        q = pm.copy()
        next(x for x in q.node_tree.nodes if x.type == "BSDF_PRINCIPLED").inputs["Alpha"].default_value = 1 - see
        lows[b].data.materials.clear(), lows[b].data.materials.append(q)
    for h in highs.values():
        bpy.data.objects.remove(h)
    mid = float((g.lo[2] + g.n[2] * g.v) / 2)
    views = getattr(mod, "VIEWS", None)
    if views:  # wider than most: it says how to stand back far enough
        return shot(os.path.join(out, "game"), views["views"], views["look"], views["dist"], size=views["size"]), say("done", {k: v["tris"] for k, v in info["parts"].items()})
    shot(os.path.join(out, "game"), [(-28, 6), (150, 12), (-22, 4, (0, rig.get("face", -0.5), mid * 1.62), 6.2)], (0, 0, mid), 15.5)
    say("done", {k: v["tris"] for k, v in info["parts"].items()})


run(sys.argv[sys.argv.index("--") + 1])
