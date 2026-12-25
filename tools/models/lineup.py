"""Pictures the baked game pieces exactly as they will be uploaded (reads build/models/<name>).

blender -b --factory-startup -P tools/models/lineup.py -- OUTNAME piece piece ...
"""
import base64, json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from house import *
from kit import OUT

args = sys.argv[sys.argv.index("--") + 1 :]
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
X = top = 0
for name in args[1:]:
    d = os.path.join(OUT, name)
    raw = base64.b64decode(json.load(open(os.path.join(d, "meshes.json")))["Prop"])
    nv, nl = np.frombuffer(raw, "<u4", 2)
    p = 8
    co = np.frombuffer(raw, "<f4", nv * 3, p).reshape(-1, 3); p += nv * 12
    vi = np.frombuffer(raw, "<u4", nl, p); p += nl * 4 + nl * 12
    uv = np.frombuffer(raw, "<f4", nl * 2, p).reshape(-1, 2).copy()
    uv[:, 1] = 1 - uv[:, 1]
    v = np.stack([-co[:, 0], co[:, 2], co[:, 1]], 1)  # back to Blender space
    me = bpy.data.meshes.new(name)
    me.from_pydata(v.tolist(), [], vi.reshape(-1, 3).tolist())
    me.uv_layers.new().uv.foreach_set("vector", uv.ravel())
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bs = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED")
    for kind, slot in (("color", "Base Color"), ("rough", "Roughness"), ("metal", "Metallic")):
        q = nt.nodes.new("ShaderNodeTexImage")
        q.image = bpy.data.images.load(os.path.abspath(os.path.join(d, kind + ".png")))
        if kind != "color":
            q.image.colorspace_settings.name = "Non-Color"
        nt.links.new(q.outputs[0], bs.inputs[slot])
    me.materials.append(m)
    o = bpy.data.objects.new(name, me)
    a, b = v.min(0), v.max(0)
    o.location = (X - a[0], 0, -a[2])
    X += b[0] - a[0] + 1
    top = max(top, b[2] - a[2])
    bpy.context.scene.collection.objects.link(o)
L = bpy.data.lights.new("key", "SUN")
L.energy = 3
o = bpy.data.objects.new("key", L)
o.rotation_euler = (0.7, 0.3, 0.3)
bpy.context.scene.collection.objects.link(o)
shot(os.path.join(OUT, args[0]), [(-14, 9)], (X / 2, 0, top / 2), max(X * 2.0, top * 5) + 8, size=(1900, 800))
