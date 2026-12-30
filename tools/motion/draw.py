"""Pictures of a motion written by play.luau, with the real sculpted pieces (tools/models/export.py makes them).

blender -b --factory-startup -P tools/motion/draw.py -- MOTION.json OUT_FOLDER [side|front|three] [every nth frame]
"""
import base64, json, math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

MODELS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build", "models")
NAMES = dict(en_lampwraith="ghost", en_ooze_cube="ooze", en_demon_brute="demon", en_stone_golem="golem", en_countess="velmora",
             en_troll_king="mossback", en_archfiend="ashmaw", en_goblin_archer="goblin")  # else: the id without en_
a = sys.argv[sys.argv.index("--") + 1:]
motion, out = json.load(open(a[0])), os.path.abspath(a[1])
view, nth = a[2] if len(a) > 2 else "three", int(a[3]) if len(a) > 3 else 1
os.makedirs(out, exist_ok=True)
d = os.path.join(MODELS, NAMES.get(motion["id"], motion["id"][3:]))
rig, data = json.load(open(os.path.join(d, "rig.json"))), json.load(open(os.path.join(d, "meshes.json")))
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
upright = Matrix.Rotation(math.pi / 2, 4, "X")  # Roblox's y is up


def material(name, color=None, image=None, checks=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n = m.node_tree
    b = next(x for x in n.nodes if x.type == "BSDF_PRINCIPLED")
    b.inputs["Roughness"].default_value = 0.8
    if image:
        t = n.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(image)
        n.links.new(t.outputs[0], b.inputs["Base Color"])
        n.nodes.active = t
    if checks:  # shows whether feet slide
        t, c = n.nodes.new("ShaderNodeTexChecker"), n.nodes.new("ShaderNodeTexCoord")
        t.inputs["Scale"].default_value = 0.5
        t.inputs["Color1"].default_value, t.inputs["Color2"].default_value = (0.2, 0.19, 0.24, 1), (0.13, 0.12, 0.17, 1)
        n.links.new(c.outputs["Object"], t.inputs["Vector"])
        n.links.new(t.outputs["Color"], b.inputs["Base Color"])
    return m


skin = material("skin", image=os.path.abspath(os.path.join(d, "color.png")))
parts = {}
for part, b in data.items():
    raw = base64.b64decode(b)
    nv, nl = (int(v) for v in np.frombuffer(raw, "<u4", 2))
    co = np.frombuffer(raw, "<f4", nv * 3, 8).reshape(-1, 3)
    vi = np.frombuffer(raw, "<u4", nl, 8 + nv * 12)
    uv = np.frombuffer(raw, "<f4", nl * 2, 8 + nv * 12 + nl * 16).copy()
    me = bpy.data.meshes.new(part)
    me.from_pydata(co.tolist(), [], vi.reshape(-1, 3).tolist())
    uv[1::2] = 1 - uv[1::2]
    me.uv_layers.new().data.foreach_set("uv", uv)
    me.materials.append(skin)
    me.shade_smooth()
    parts[part] = bpy.data.objects.new(part, me)
    sc.collection.objects.link(parts[part])
tall = max(p["at"][1] + p["size"][1] / 2 for p in rig["parts"].values())
ground = -rig["root"][1]
bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, ground))
bpy.context.object.data.materials.append(material("floor", checks=True))
sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
sun.data.energy, sun.data.angle, sun.rotation_euler = 3.5, 0.1, (0.7, 0.25, 0.6)
sc.collection.objects.link(sun)
sc.world = bpy.data.worlds.new("w")
sc.world.use_nodes = True
sc.world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.38, 0.5, 1)
c = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
sc.collection.objects.link(c)
sc.camera = c
c.data.type, c.data.ortho_scale = "ORTHO", tall * 1.65
turn = dict(side=math.pi / 2, front=math.pi, three=math.radians(215))[view]
sc.render.engine, sc.cycles.samples, sc.cycles.device = "CYCLES", 8, "CPU"
sc.cycles.use_denoising = False
sc.cycles.max_bounces = 1
sc.render.resolution_x = sc.render.resolution_y = int(os.environ.get("SIZE", 400))
sc.render.use_persistent_data = True
for i, f in enumerate(motion["frames"][::nth]):
    for part, o in parts.items():
        if part not in f["parts"]:
            continue
        x, y, z, *r = f["parts"][part]
        m = Matrix((r[0:3], r[3:6], r[6:9])).to_4x4()
        m.translation = (x, y, z)
        o.matrix_world = upright @ m
    look = Vector((f["x"], -f["z"], ground + tall * 0.5))
    back = Vector((math.sin(turn) * 20, -math.cos(turn) * 20, 5))
    c.location = look + back
    c.rotation_euler = (-back).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(out, "%03d.png" % i)
    bpy.ops.render.render(write_still=True)
