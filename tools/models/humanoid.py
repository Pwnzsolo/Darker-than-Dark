"""Shared body plan for the mansion's human-shaped monsters, so each file only holds what makes it itself."""
from kit import *


class Body:
    """Joint positions (left side, +x) plus helpers that lay flesh, bone or cloth along them."""

    def __init__(s, sh=(0.86, 0.04, 4.75), el=(1.08, 0.14, 3.75), wr=(1.18, -0.16, 2.85), hip=(0.4, 0.02, 2.9), kn=(0.44, -0.08, 1.6), an=(0.46, 0.1, 0.38), neck=(0, 0, 5.15), waist=(0, 0.02, 3.35)):
        s.sh, s.el, s.wr, s.hip, s.kn, s.an, s.neck, s.waist = sh, el, wr, hip, kn, an, neck, waist
        w = V(*wr)
        f = lambda *o: tuple(w + V(*o))
        s.fingers = [(f(-0.06, -0.14, -0.26), f(-0.1, -0.26, -0.48), f(-0.1, -0.24, -0.7)),
                     (f(0.03, -0.12, -0.3), f(0.03, -0.22, -0.55), f(0.03, -0.18, -0.79)),
                     (f(0.11, -0.05, -0.29), f(0.14, -0.1, -0.53), f(0.13, -0.06, -0.74)),
                     (f(-0.1, -0.08, -0.12), f(-0.22, -0.2, -0.26), f(-0.23, -0.25, -0.42))]

    def hand(s, c, r=0.062, palm=0.13, col=None):
        w = V(*s.wr)
        c.add(ball(w + V(0.01, -0.06, -0.15), (palm * 0.8, palm, palm * 1.4), rot(18)), 0.06, col, True)
        for a, b, d in s.fingers:
            c.add(limb(a, b, r, r * 0.9), 0.03, col, True)
            c.add(limb(b, d, r * 0.92, r * 0.62), 0.015, col, True)

    def rig(s, head=(0, -0.1, 5.8), only=None, tris=8000, face=-0.2, skirt=False):
        toe = (s.an[0], s.an[1] - 0.6, 0.12)
        own = dict(
            LowerTorso=[((-0.22, 0.03, 3.0), (0.22, 0.03, 3.0), 0.42)],
            UpperTorso=[((0, 0, 3.8), (0, 0.04, 4.7), 0.62)],
            Head=[((0, 0, head[2] - 0.25), (0, 0, head[2] + 0.5), 0.45)],
            UpperArm=[(s.sh, s.el, 0.22)], LowerArm=[(s.el, s.wr, 0.18)], Hand=[(s.wr, tuple(V(*s.wr) + V(0, -0.12, -0.6)), 0.14)],
            UpperLeg=[(s.hip, s.kn, 0.3)], LowerLeg=[(s.kn, s.an, 0.22)], Foot=[(s.an, toe, 0.16)],
        )
        if skirt:  # everything under the gown rides on the hips
            own["LowerTorso"] = [((0, 0.1, 3.0), (0, 0.3, 0.2), 1.4)]
        return dict(root=(0, 0.02, 3.05), own=own, only=only or {}, tris=tris, face=face,
                    joints=dict(Waist=s.waist, Neck=s.neck, Shoulder=s.sh, Elbow=s.el, Wrist=s.wr, Hip=s.hip, Knee=s.kn, Ankle=s.an))


def eyes(name, at, r, inner, outer, white="efe6da", pupil=0.35, sym=True, xf=None):
    """Glossy eyeballs whose irises look straight ahead."""
    x, y, z = at
    k, o, m = (xf[1], V(*xf[0]), V(*xf[2])) if xf else (1, V(0, 0, 0), V(0, 0, 0))
    lo, hi = (V(-x - r, y - r, z - r) - o) * k + o + m - 0.05, (V(x + r, y + r, z + r) - o) * k + o + m + 0.05
    e = Clay(lo, hi, 0.01, white)
    e.xf = xf
    e.add(ball(at, r), 0.001, None, sym)

    def paint(p, c, n):
        p = (p - m - o) / k + o
        q = p - np.where(p[:, :1] > 0, V(x * 0.97, y - r, z), V(-x * 0.97, y - r, z))
        d = (np.hypot(q[:, 0], q[:, 2]) / r)[:, None]
        c = np.where(d < 0.62, rgb(inner) * (1 - d) + rgb(outer) * d, rgb(white))
        c = np.where((d > 0.54) & (d < 0.64), rgb(outer) * 0.3, c)
        return np.where(d < pupil * 0.62, rgb("0a0506"), c)

    e.mesh("Eyes", paint, 0.12)
