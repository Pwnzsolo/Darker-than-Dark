"""Finds spots the bake missed (black patches on a surface) and fills the bigger ones. Run before uploading:

blender -b --factory-startup -P tools/models/holes.py -- NAME ...
"""
import base64, json, os, sys
import bpy
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build", "models")
for name in sys.argv[sys.argv.index("--") + 1 :]:
    d = os.path.join(OUT, name)
    im = bpy.data.images.load(os.path.join(d, "rough.png"))  # no surface of ours has zero roughness
    im.colorspace_settings.name = "Non-Color"
    S = im.size[0]
    px = np.empty(S * S * 4, np.float32)
    im.pixels.foreach_get(px)
    dark = px.reshape(S, S, 4)[..., 0] < 0.02
    bad = inside = 0
    for b in json.load(open(os.path.join(d, "meshes.json"))).values():
        raw = base64.b64decode(b)
        nv, nl = (int(v) for v in np.frombuffer(raw, "<u4", 2))
        uv = np.frombuffer(raw, "<f4", nl * 2, 8 + nv * 12 + nl * 16).reshape(-1, 3, 2)
        for k in np.random.default_rng(1).dirichlet((1, 1, 1), 60):
            p = (uv * k[None, :, None]).sum(1)
            e, f = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
            area = np.abs(e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0])
            x, y = np.clip((p[:, 0] * S).astype(int), 0, S - 1), np.clip(((1 - p[:, 1]) * S).astype(int), 0, S - 1)
            bad += area[dark[y, x]].sum()
            inside += area.sum()
    print("HOLES %-10s %.2f%%" % (name, 100 * bad / inside), flush=True)
    if 100 * bad / inside < 0.2:
        continue
    for kind in ("color", "rough", "normal", "metal"):  # spread the surrounding surface over the patch
        path = os.path.join(d, kind + ".png")
        im = bpy.data.images.load(path)
        im.colorspace_settings.name = "Non-Color"
        im.pixels.foreach_get(px)
        a = px.reshape(S, S, 4).copy()
        known = ~dark
        if kind == "normal":
            a[dark, :3] = (0.5, 0.5, 1)
        else:
            for _ in range(120):
                n, t = np.zeros((S, S), np.float32), np.zeros((S, S, 3), np.float32)
                for ax, step in ((0, 1), (0, -1), (1, 1), (1, -1)):
                    k = np.roll(known, step, ax)
                    n += k
                    t += np.roll(a[..., :3], step, ax) * k[..., None]
                new = ~known & (n > 0)
                if not new.any():
                    break
                a[new, :3] = t[new] / n[new][:, None]
                known |= new
        out = bpy.data.images.new("o", S, S, alpha=False)
        out.colorspace_settings.name = "Non-Color"
        out.pixels.foreach_set(a.ravel())
        out.filepath_raw, out.file_format = path, "PNG"
        out.save()
    print("FILLED", name, flush=True)
