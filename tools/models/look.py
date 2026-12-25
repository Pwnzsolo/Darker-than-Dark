"""A quick picture of pieces before baking: blender -b --factory-startup -P tools/models/look.py -- OUT town NAME|STACK ..."""
import importlib, os, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from house import *
from kit import OUT, shot

args = sys.argv[sys.argv.index("--") + 1 :]
mod = importlib.import_module(args[1])
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
X, top, seen = 0.0, 0.0, set()
for name in args[2:]:
    ref = len(bpy.data.objects)
    for part, z in getattr(mod, "STACKS", {}).get(name, ((name, 0),)):
        mod.PIECES[part][0]()
        for o in [o for o in bpy.data.objects if o.name not in seen and not o.get("up")]:
            o.matrix_world = Matrix.Translation((0, 0, z)) @ o.matrix_world
            o["up"] = 1
    bpy.context.view_layer.update()
    new = [o for o in bpy.data.objects if o.name not in seen]
    c = np.array([list(o.matrix_world @ Vector(v)) for o in new if o.type == "MESH" for v in o.bound_box])
    for o in new:
        o.matrix_world = Matrix.Translation((X - c[:, 0].min(), 0, 0)) @ o.matrix_world
        seen.add(o.name)
    X += np.ptp(c[:, 0]) + 2
    top = max(top, c[:, 2].max())
print("tris", sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH"), "size", X, top)
shot(os.path.join(OUT, args[0]), [(-24, 12)], (X / 2, 0, top * 0.46), max(X * 1.45, top * 2.1) + 8, size=(1500, 850), samples=16, backdrop="9fc4d8")
