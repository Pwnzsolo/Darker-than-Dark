"""Turns every baked surface outward. Roblox draws only the front of a surface; Blender draws both sides, so an
inside-out mesh looks fine there. Safe to run twice. Run it after export.py or props.py, before uploading:

blender -b --factory-startup -P tools/models/outward.py -- NAME ...
"""
import base64, json, os, sys
import bpy
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "build", "models")


def pieces(t, n):
    """Connected pieces of a triangle list, as one label per triangle."""
    lab = np.arange(n)
    while True:
        m = lab[t].min(1)
        new = lab.copy()
        np.minimum.at(new, t.ravel(), np.repeat(m, 3))
        new = new[new]
        if (new == lab).all():
            return lab[t[:, 0]]
        lab = new


def fix(name):
    d = os.path.join(OUT, name)
    data = json.load(open(os.path.join(d, "meshes.json")))
    prop = "Prop" in data
    turned, total = [], 0
    for part, b in data.items():
        raw = base64.b64decode(b)
        nv, nl = (int(v) for v in np.frombuffer(raw, "<u4", 2))
        p = 8
        co = np.frombuffer(raw, "<f4", nv * 3, p).reshape(-1, 3); p += nv * 12
        vi = np.frombuffer(raw, "<u4", nl, p).reshape(-1, 3).copy(); p += nl * 4
        no = np.frombuffer(raw, "<f4", nl * 3, p).reshape(-1, 3, 3).copy(); p += nl * 12
        uv = np.frombuffer(raw, "<f4", nl * 2, p).reshape(-1, 3, 2).copy()
        weld = np.unique(np.round(co, 4), axis=0, return_inverse=True)[1].ravel()
        # a monster part is one solid; furniture is many separate pieces
        lab = pieces(weld[vi], weld.max() + 1) if prop else np.zeros(len(vi), int)
        flip = np.zeros(len(vi), bool)
        for k in np.unique(lab):
            m = lab == k
            a = co[vi[m]].astype(float)
            a = a - a.reshape(-1, 3).mean(0)
            n = np.cross(a[:, 1] - a[:, 0], a[:, 2] - a[:, 0])
            net, area = n.sum(0), np.linalg.norm(n, axis=1).sum()
            if np.linalg.norm(net) > 0.25 * area:  # an open sheet, such as a curtain: its face looks into the room
                flip[m] = net[1] < 0 if name.startswith("t_") and abs(net[1]) > 0.3 * np.linalg.norm(net) else net[2] > 0  # tiles and water look up
            else:
                flip[m] = np.einsum("ij,ij->", a[:, 0], n) < 0
        vi[flip], no[flip], uv[flip] = vi[flip][:, ::-1], -no[flip][:, ::-1], uv[flip][:, ::-1]
        turned.append(uv[flip]), None
        total += int(flip.sum())
        data[part] = base64.b64encode(np.array([nv, nl], "<u4").tobytes() + co.tobytes() + vi.astype("<u4").tobytes() + no.astype("<f4").tobytes() + uv.astype("<f4").tobytes()).decode()
    if total:
        path = os.path.join(d, "normal.png")
        im = bpy.data.images.load(path)
        im.colorspace_settings.name = "Non-Color"
        S = im.size[0]
        px = np.empty(S * S * 4, np.float32)
        im.pixels.foreach_get(px)
        px = px.reshape(S, S, 4)
        mask = np.zeros((S, S), bool)
        for t in np.concatenate(turned):
            q = np.c_[t[:, 0], 1 - t[:, 1]] * S - 0.5
            x0, y0 = np.clip(np.floor(q.min(0)).astype(int) - 1, 0, S - 1)
            x1, y1 = np.clip(np.ceil(q.max(0)).astype(int) + 2, 1, S)
            X, Y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
            e = [(q[(i + 1) % 3, 0] - q[i, 0]) * (Y - q[i, 1]) - (q[(i + 1) % 3, 1] - q[i, 1]) * (X - q[i, 0]) for i in range(3)]
            mask[y0:y1, x0:x1] |= ((e[0] >= 0) & (e[1] >= 0) & (e[2] >= 0)) | ((e[0] <= 0) & (e[1] <= 0) & (e[2] <= 0))
        for _ in range(3):  # and the margin around each island
            g = mask.copy()
            g[1:] |= mask[:-1]; g[:-1] |= mask[1:]; g[:, 1:] |= mask[:, :-1]; g[:, :-1] |= mask[:, 1:]
            mask = g
        px[mask, 0], px[mask, 1] = 1 - px[mask, 0], 1 - px[mask, 1]
        new = bpy.data.images.new("n", S, S, alpha=False)
        new.colorspace_settings.name = "Non-Color"
        new.pixels.foreach_set(px.ravel())
        new.filepath_raw, new.file_format = path, "PNG"
        new.save()
        json.dump(data, open(os.path.join(d, "meshes.json"), "w"))
    print("OUTWARD", name, "turned", total, flush=True)


for n in sys.argv[sys.argv.index("--") + 1 :]:
    fix(n)
