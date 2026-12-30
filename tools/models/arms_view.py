"""Draws build/models/arms_view.json (arms_view.luau) with the exported meshes and textures, as the player's camera
would. Roblox's camera space is also Blender's. Usage: arms_view.py [first] [count]; writes build/models/arms_view.png"""
import base64, json, math, os, sys
import bpy
import numpy as np
from mathutils import Matrix

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build", "models")
W, H = 640, 360
D = json.load(open(os.path.join(ROOT, "arms_view.json")))
args = [int(a) for a in sys.argv[1:] if a.isdigit()]
first, count = (args + [0, 99])[0], (args + [0, 99])[1] if len(args) > 1 else 99
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
K = D["scale"]
SKIN = (0.8, 0.52, 0.36, 1)


def principled(m):
    return next(x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED")


def textured(name, tint):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l, b = m.node_tree.nodes, m.node_tree.links, principled(m)
    for kind, slot in (("color", "Base Color"), ("rough", "Roughness"), ("metal", "Metallic"), ("normal", None)):
        t = n.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(os.path.join(ROOT, "arms_" + name, kind + ".png"))
        if kind != "color":
            t.image.colorspace_settings.name = "Non-Color"
        if slot == "Base Color" and tint:
            x = n.new("ShaderNodeVectorMath")
            x.operation = "MULTIPLY"
            x.inputs[1].default_value = SKIN[:3]
            l.new(t.outputs[0], x.inputs[0]), l.new(x.outputs[0], b.inputs[slot])
        elif slot:
            l.new(t.outputs[0], b.inputs[slot])
        else:
            q = n.new("ShaderNodeNormalMap")
            l.new(t.outputs[0], q.inputs["Color"]), l.new(q.outputs[0], b.inputs["Normal"])
    return m


mats, sets = {}, {}


def model(name, part):
    if name not in sets:
        d = os.path.join(ROOT, "arms_" + name)
        sets[name] = json.load(open(d + "/rig.json")), json.load(open(d + "/meshes.json"))
    rig, blobs = sets[name]
    raw = base64.b64decode(blobs[part])
    nv, nl = np.frombuffer(raw, np.uint32, 2)
    co = np.frombuffer(raw, np.float32, nv * 3, 8).reshape(-1, 3)
    vi = np.frombuffer(raw, np.uint32, nl, 8 + nv * 12)
    uv = np.frombuffer(raw, np.float32, nl * 2, 8 + nv * 12 + nl * 16).reshape(-1, 2).copy()
    uv[:, 1] = 1 - uv[:, 1]
    me = bpy.data.meshes.new(part)
    me.from_pydata((co + np.array(rig["parts"][part]["at"])).tolist(), [], vi.reshape(-1, 3).tolist())
    me.uv_layers.new().uv.foreach_set("vector", uv.ravel())
    me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
    tint = name == "bare" or part == "Bare"
    if (name, tint) not in mats:
        mats[name, tint] = textured(name, tint)
    me.materials.append(mats[name, tint])
    o = bpy.data.objects.new(part, me)
    sc.collection.objects.link(o)
    return o


def matrix(c):
    x, y, z, a, b, c_, d, e, f, g, h, i = c
    return Matrix(((a, b, c_, x), (d, e, f, y), (g, h, i, z), (0, 0, 0, 1)))


cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
cam.data.sensor_fit, cam.data.angle, cam.data.clip_start = "VERTICAL", math.radians(70), 0.01
sc.collection.objects.link(cam)
sc.camera = cam
for at, power, colour in (((-3, 4, 1), 160, (1, 0.8, 0.55)), ((4, 3, -3), 90, (0.6, 0.7, 1)), ((0, 2, 3), 60, (1, 1, 1))):
    l = bpy.data.lights.new("l", "POINT")
    l.energy, l.color, l.shadow_soft_size = power, colour, 0.8
    o = bpy.data.objects.new("l", l)
    o.location = at
    sc.collection.objects.link(o)
w = bpy.data.worlds.new("w")
sc.world = w
w.use_nodes = True
next(x for x in w.node_tree.nodes if x.type == "BACKGROUND").inputs[0].default_value = (0.07, 0.055, 0.09, 1)
sc.render.engine, sc.cycles.device, sc.cycles.samples = "CYCLES", "CPU", 12
sc.render.resolution_x, sc.render.resolution_y = W, H
keep = set(sc.objects)
views = D["views"][first : first + count]
pics = []
for v in views:
    for a in v["arms"]:
        model(a["set"], a["hand"]).matrix_world = matrix(a["at"]) @ Matrix.Scale(K, 4)
        for s in a["sleeves"]:
            model("sleeves", s).matrix_world = matrix(a["sleeve"]) @ Matrix.Diagonal((K, K, K * a["stretch"], 1))
    for p in v["parts"]:
        if p["shape"] == "Ball":
            bpy.ops.mesh.primitive_uv_sphere_add(radius=0.5)
        elif p["shape"] == "Cylinder":
            bpy.ops.mesh.primitive_cylinder_add(radius=0.5, depth=1, rotation=(0, math.pi / 2, 0))
            bpy.ops.object.transform_apply(rotation=True)
        else:
            bpy.ops.mesh.primitive_cube_add(size=1)
        o = bpy.context.object
        o.matrix_world = matrix(p["at"]) @ Matrix.Diagonal((*p["size"], 1))
        m = bpy.data.materials.new("p")
        m.use_nodes = True
        b = principled(m)
        b.inputs["Base Color"].default_value = (*[c**2.2 for c in p["color"]], 1)
        b.inputs["Metallic"].default_value, b.inputs["Roughness"].default_value = (0.8, 0.35) if p["metal"] else (0, 0.8)
        b.inputs["Alpha"].default_value = 1 - p.get("clear", 0)
        if p.get("neon"):
            b.inputs["Emission Color"].default_value = b.inputs["Base Color"].default_value
            b.inputs["Emission Strength"].default_value = 1.5
        o.data.materials.append(m)
    sc.render.filepath = os.path.join(ROOT, f"view_{first}.png")
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(sc.render.filepath, check_existing=False)
    pics.append(np.array(im.pixels[:], np.float32).reshape(H, W, 4))
    for o in list(sc.objects):
        if o not in keep:
            bpy.data.objects.remove(o)
os.remove(sc.render.filepath)
while len(pics) % 3:
    pics.append(np.zeros((H, W, 4), np.float32))
rows = [np.concatenate(pics[i : i + 3], 1) for i in range(0, len(pics), 3)]
a = np.concatenate(rows[::-1])
im = bpy.data.images.new("o", a.shape[1], a.shape[0])
im.pixels.foreach_set(a.ravel())
im.filepath_raw, im.file_format = os.path.join(ROOT, f"arms_view{first or ''}.png"), "PNG"
im.save()
