"""Bakes furniture into single game meshes with one texture each, and saves the wall and floor patterns.

blender -b --factory-startup -P tools/models/props.py -- clock bookcase ...   (or: patterns)
"""
import base64, json, os, sys, time
sys.path.insert(0, os.path.dirname(__file__))
from house import *
import book, depths, dungeon, halloween, market, pieces, town
from kit import OUT

T0 = time.time()
PIECES = {**pieces.PIECES, **dungeon.PIECES, **depths.PIECES, **town.PIECES, **market.PIECES, **halloween.PIECES, **book.PIECES}
REACH = dict(c_arch=(0.14, 0.32), c_fall=(0.14, 0.32))  # rough stones: their faces are not flat, so look further for the sculpt


def pick(objs, active):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def reroute(slot):
    """Point every material's output at the colour (or value) that feeds one of its inputs."""
    back = []
    for m in bpy.data.materials:
        if not m.node_tree or m.name == "target":
            continue
        n, l = m.node_tree.nodes, m.node_tree.links
        b = next((x for x in n if x.type == "BSDF_PRINCIPLED"), None)
        out = next((x for x in n if x.type == "OUTPUT_MATERIAL"), None)
        if not b or not out:
            continue
        e = n.new("ShaderNodeEmission")
        i = b.inputs[slot]
        if i.links:
            l.new(i.links[0].from_socket, e.inputs[0])
        else:
            v = i.default_value
            e.inputs[0].default_value = tuple(v) if hasattr(v, "__len__") else (v, v, v, 1)
        l.new(e.outputs[0], out.inputs[0])
        back.append((n, l, e, b, out))
    return lambda: [(l.new(b.outputs[0], o.inputs[0]), n.remove(e)) for n, l, e, b, o in back]


def merge(objs):
    """One object from many, so the bake has one thing to look at. Each point keeps the place it had in its own
    part ("oco"), which is what the wood grain follows."""
    dg = bpy.context.evaluated_depsgraph_get()
    out = []
    for o in objs:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
        co = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get("co", co)
        me.attributes.new("oco", "FLOAT_VECTOR", "POINT").data.foreach_set("vector", co)
        me.transform(o.matrix_world)
        q = bpy.data.objects.new("m", me)
        bpy.context.scene.collection.objects.link(q)
        out.append(q)
    for o in objs:
        bpy.data.objects.remove(o)
    for m in bpy.data.materials:
        if not m.node_tree:
            continue
        n, l = m.node_tree.nodes, m.node_tree.links
        for t in [x for x in n if x.type == "TEX_COORD"]:
            a = n.new("ShaderNodeAttribute")
            a.attribute_name = "oco"
            for k in list(t.outputs["Object"].links):
                l.new(a.outputs["Vector"], k.to_socket)
    pick(out, out[0])
    if len(out) > 1:
        bpy.ops.object.join()
    return [bpy.context.view_layer.objects.active]


def bake(name, size=1024):
    fn, budget = PIECES[name]
    sc = bpy.context.scene
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    fn()
    bpy.context.view_layer.update()
    for o in [o for o in bpy.data.objects if o.type == "LIGHT"]:
        bpy.data.objects.remove(o)
    high = [o for o in bpy.data.objects if o.type == "MESH"]
    for me in {o.data for o in high}:  # sculpted clay comes out facing inward, which would bake its shading black
        me.calc_loop_triangles()
        if len(me.polygons) > 500 and sum(me.vertices[t.vertices[0]].co.dot(t.normal) * t.area for t in me.loop_triangles) < 0:
            me.flip_normals()
    low = []
    for o in high:
        q = o.copy()
        q.data = o.data.copy()
        sc.collection.objects.link(q)
        for m in list(q.modifiers):
            if m.type == "BEVEL" and name.startswith("t_"):
                q.modifiers.remove(m)  # hundreds of timbers and tiles: the bake draws their soft edges
            elif m.type == "BEVEL":
                m.segments = 1
        low.append(q)
    if name.startswith("t_"):
        high = merge(high)
    for o in low:
        pick([o], o)
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
        o.data.materials.clear()
    pick(low, low[0])
    bpy.ops.object.make_single_user(object=True, obdata=True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    # sculpted pieces carry far more points than they need: slim those first, then the whole
    dense = [o for o in low if len(o.data.polygons) > 3000]
    spare = budget - sum(2 * len(o.data.polygons) for o in low if o not in dense)
    for o in dense:
        d = o.modifiers.new("d", "DECIMATE")
        d.ratio = min(1, max(spare, budget * 0.5) / len(dense) / (2 * len(o.data.polygons)))
        pick([o], o)
        bpy.ops.object.modifier_apply(modifier="d")
    pick(low, low[0])
    bpy.ops.object.join()
    lo = bpy.context.view_layer.objects.active
    t = lo.modifiers.new("t", "TRIANGULATE")
    bpy.ops.object.modifier_apply(modifier="t")
    if len(lo.data.polygons) > budget * 1.15:
        d = lo.modifiers.new("d", "DECIMATE")
        d.ratio = budget / len(lo.data.polygons)
        bpy.ops.object.modifier_apply(modifier="d")
    while lo.data.uv_layers:
        lo.data.uv_layers.remove(lo.data.uv_layers[0])
    lo.data.uv_layers.new(name="UV")
    lo.data.polygons.foreach_set("use_smooth", np.ones(len(lo.data.polygons), bool))
    lo.data.set_sharp_from_angle(angle=math.radians(40))
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.002)
    bpy.ops.uv.select_all(action="SELECT"), bpy.ops.uv.pack_islands(margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")
    target = bpy.data.materials.get("target") or bpy.data.materials.new("target")
    target.use_nodes = True
    lo.data.materials.append(target)
    tn = target.node_tree.nodes.new("ShaderNodeTexImage")
    target.node_tree.nodes.active = tn
    sc.render.engine, sc.cycles.samples, sc.cycles.device = "CYCLES", 8, "CPU"
    if not sc.world:
        sc.world = bpy.data.worlds.new("w")
    sc.world.light_settings.distance = 1.2
    bk = sc.render.bake
    bk.use_selected_to_active, bk.margin, bk.cage_extrusion, bk.max_ray_distance = True, 5, *REACH.get(name, (0.1, 0.24) if name.startswith("t_") else (0.04, 0.1))
    px = {}
    out = os.path.abspath(os.path.join(OUT, name))
    os.makedirs(out, exist_ok=True)

    def go(kind, typ, space="Non-Color"):
        im = bpy.data.images.new(name + kind, size, size, alpha=False, float_buffer=False)
        im.colorspace_settings.name = space
        tn.image = im
        pick(high + [lo], lo)
        bpy.ops.object.bake(type=typ)
        a = np.empty(size * size * 4, np.float32)
        im.pixels.foreach_get(a)
        px[kind] = a.reshape(-1, 4)
        return im

    for kind, slot, space in (("color", "Base Color", "sRGB"), ("metal", "Metallic", "Non-Color"), ("rough", "Roughness", "Non-Color")):
        undo = reroute(slot)
        go(kind, "EMIT", space)
        undo()
    go("normal", "NORMAL")
    sc.cycles.samples = 24
    go("ao", "AO")
    ao = np.clip(px["ao"][:, :1], 0, 1)
    px["color"][:, :3] *= 0.3 + 0.7 * ao
    for kind in ("color", "normal", "rough", "metal"):
        im = bpy.data.images.new("save", size, size, alpha=False)
        im.pixels.foreach_set(px[kind].ravel())
        im.filepath_raw, im.file_format = os.path.join(out, kind + ".png"), "PNG"
        im.save()
    # ---- game space, as in export.py
    G = lambda q: np.stack([-q[..., 0], q[..., 2], q[..., 1]], -1)
    me = lo.data
    n = len(me.loops)
    vi, co, no, uv = np.empty(n, np.int32), np.empty(len(me.vertices) * 3, np.float32), np.empty(n * 3, np.float32), np.empty(n * 2, np.float32)
    me.loops.foreach_get("vertex_index", vi), me.vertices.foreach_get("co", co)
    me.corner_normals.foreach_get("vector", no), me.uv_layers.active.uv.foreach_get("vector", uv)
    co, no, uv = G(co.reshape(-1, 3)), G(no.reshape(-1, 3)), uv.reshape(-1, 2).copy()
    uv[:, 1] = 1 - uv[:, 1]
    a, b = co.min(0), co.max(0)
    mid = (a + b) / 2
    json.dump({"name": name, "parts": {"Prop": {"size": (b - a).tolist(), "at": mid.tolist(), "tris": n // 3}}}, open(os.path.join(out, "rig.json"), "w"), indent=1)
    blob = np.array([len(co), n], np.uint32).tobytes() + (co - mid).astype("<f4").tobytes() + vi.astype("<u4").tobytes() + no.astype("<f4").tobytes() + uv.astype("<f4").tobytes()
    json.dump({"Prop": base64.b64encode(blob).decode()}, open(os.path.join(out, "meshes.json"), "w"))
    # keep the finished piece for the group picture
    pm = bpy.data.materials.new("game " + name)
    pm.use_nodes = True
    nt = pm.node_tree
    bs = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")
    for kind, slot in (("color", "Base Color"), ("rough", "Roughness"), ("metal", "Metallic"), ("normal", None)):
        q = nt.nodes.new("ShaderNodeTexImage")
        q.image = bpy.data.images.load(os.path.join(out, kind + ".png"))
        if kind != "color":
            q.image.colorspace_settings.name = "Non-Color"
        if slot:
            nt.links.new(q.outputs[0], bs.inputs[slot])
        else:
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(q.outputs[0], nm.inputs["Color"]), nt.links.new(nm.outputs[0], bs.inputs["Normal"])
    me = lo.data.copy()
    me.materials.clear(), me.materials.append(pm)
    me.use_fake_user = pm.use_fake_user = True
    print("%4.0fs PROP" % (time.time() - T0), name, n // 3, "triangles", [round(float(v), 1) for v in b - a], flush=True)
    return me


def patterns():
    out = os.path.abspath(os.path.join(OUT, "patterns"))
    os.makedirs(out, exist_ok=True)
    x, y = grid2(1024, 1024)
    for name, a in (("wallpaper", damask()), ("parquet", parquet()), ("rug", rug()), *((k, f()) for k, f in {**dungeon.PATTERNS, **depths.PATTERNS, **market.PATTERNS}.items())):
        im = image(name + "_out", a)
        im.filepath_raw, im.file_format = os.path.join(out, name + ".png"), "PNG"
        im.save()
    print("patterns saved")


want = sys.argv[sys.argv.index("--") + 1 :]
if "patterns" in want:
    patterns()
want = list(PIECES) if "all" in want else [w for w in want if w in PIECES]
done = []
for w in want:
    try:
        done.append(bake(w))
    except Exception as e:
        import traceback
        traceback.print_exc()
        print("FAILED", w, e, flush=True)
if done:
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    X = 0
    for me in done:
        o = bpy.data.objects.new(me.name, me)
        lo_, hi_ = np.array(o.bound_box).min(0), np.array(o.bound_box).max(0)
        o.location = (X - lo_[0], -(lo_[1] + hi_[1]) / 2, -lo_[2])
        X += hi_[0] - lo_[0] + 1.2
        bpy.context.scene.collection.objects.link(o)
    shot(os.path.join(OUT, "props_" + want[0]), [(-14, 9)], (X / 2, 0, 5.2), X * 2.0 + 14, size=(1900, 700))
