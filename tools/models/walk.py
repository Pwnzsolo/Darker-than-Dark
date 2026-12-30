"""Pictures of monsters in mid-step, from the front, side and back, made from the exact pieces that get uploaded.
A piece stuck to the wrong body part only shows once the legs and arms move. Run it before uploading:

blender -b --factory-startup -P tools/models/walk.py -- OUT.png NAME ...
"""
import base64, json, math, os, sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build", "models")
HANGS = {"UpperTorso": ("LowerTorso", "Waist"), "Head": ("UpperTorso", "Neck"), "Jaw": ("UpperTorso", "Jaw"), "Club": ("RightHand", "Club"),
         "LeftWing": ("UpperTorso", "LeftWing"), "RightWing": ("UpperTorso", "RightWing")}
for s in ("Left", "Right"):
    HANGS |= {
        s + "UpperArm": ("UpperTorso", s + "Shoulder"), s + "LowerArm": (s + "UpperArm", s + "Elbow"),
        s + "Hand": (s + "LowerArm", s + "Wrist"), s + "UpperLeg": ("LowerTorso", s + "Hip"),
        s + "LowerLeg": (s + "UpperLeg", s + "Knee"), s + "Foot": (s + "LowerLeg", s + "Ankle"),
    }
BEND = {"LeftHip": 35, "RightHip": -25, "LeftKnee": -15, "RightKnee": -40, "LeftShoulder": -30, "RightShoulder": 35,
        "LeftElbow": 20, "RightElbow": 25, "Neck": 5, "Jaw": -25}


def pose(rig, part):
    """Where a body part goes: every joint above it, bent."""
    if part not in HANGS or HANGS[part][0] not in rig["parts"]:
        return Matrix()
    up, joint = HANGS[part]
    j = Matrix.Translation(Vector(rig["joints"][joint]))
    return pose(rig, up) @ j @ Matrix.Rotation(math.radians(BEND.get(joint, 0)), 4, "X") @ j.inverted()


names = sys.argv[sys.argv.index("--") + 1:]
out = os.path.abspath(names.pop(0))
bpy.ops.wm.read_factory_settings(use_empty=True)
upright = Matrix.Rotation(math.pi / 2, 4, "X")  # Roblox's y is up
tall, x = 0, 0
for name in names:
    d = os.path.join(OUT, name)
    rig = json.load(open(os.path.join(d, "rig.json")))
    data = json.load(open(os.path.join(d, "meshes.json")))
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(os.path.abspath(os.path.join(d, "color.png")))
    mat.node_tree.nodes.active = tex
    wide = max(abs(p["at"][0]) + p["size"][0] / 2 for p in rig["parts"].values())
    tall = max(tall, max(p["at"][1] + p["size"][1] / 2 for p in rig["parts"].values()))
    for turn in (180, 90, 0):
        x += wide + 0.4
        for part, b in data.items():
            raw = base64.b64decode(b)
            nv, nl = (int(v) for v in np.frombuffer(raw, "<u4", 2))
            co = np.frombuffer(raw, "<f4", nv * 3, 8).reshape(-1, 3)
            vi = np.frombuffer(raw, "<u4", nl, 8 + nv * 12)
            uv = np.frombuffer(raw, "<f4", nl * 2, 8 + nv * 12 + nl * 16).copy()
            me = bpy.data.meshes.new(part)
            me.from_pydata((co + np.array(rig["parts"][part]["at"])).tolist(), [], vi.reshape(-1, 3).tolist())
            uv[1::2] = 1 - uv[1::2]
            me.uv_layers.new().data.foreach_set("uv", uv)
            me.materials.append(mat)
            o = bpy.data.objects.new(part, me)
            o.matrix_world = Matrix.Translation((x, 0, 0)) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ upright @ pose(rig, part)
            bpy.context.scene.collection.objects.link(o)
        x += wide + 0.4
cam = bpy.data.cameras.new("c")
cam.type, cam.ortho_scale = "ORTHO", max(x, (tall + 1) * 1.0)
c = bpy.data.objects.new("c", cam)
c.location, c.rotation_euler = (x / 2, -50, tall / 2), (math.pi / 2, 0, 0)
sc = bpy.context.scene
sc.collection.objects.link(c)
sc.camera = c
sc.render.engine = "BLENDER_WORKBENCH"
sc.display.shading.light, sc.display.shading.color_type = "STUDIO", "TEXTURE"
sc.display.shading.show_backface_culling = True
sc.world = bpy.data.worlds.new("w")
sc.render.resolution_x = 1600
sc.render.resolution_y = int(1600 * (tall + 1) / x)
sc.render.filepath = out
bpy.ops.render.render(write_still=True)
