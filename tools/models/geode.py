"""The geode: a round stone that cracked open, grew legs, and turned out to be all teeth inside."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import eyes
from golem import shine

LAYERS.clear()  # golem.py is only borrowed for its crystal paint
ROCK, RIND, GEM = "85769a", "e6d6ee", "b45cf0"
rng = np.random.default_rng(8)
LO, HI = (-2.4, -2.0, -0.05), (2.4, 2.0, 5.4)
C, RX, RY, RZ = V(0, 0.1, 2.9), 1.4, 1.3, 1.45


def shell(top):
    """Half of a hollow stone; the mouth line runs down towards the front."""
    def f(p):
        q = p - C
        lump = 0.16 * (noise(p, 1.4, 4) - 0.5) + 0.08 * (noise(p, 3.5, 2) - 0.5)
        r = np.sqrt((q[..., 0] / RX) ** 2 + (q[..., 1] / RY) ** 2 + (q[..., 2] / RZ) ** 2)
        body = (r - 1) * 1.3 - lump
        hollow = (0.74 - r) * 1.3
        jag = 0.05 * np.sin(p[..., 0] * 9) + 0.04 * np.sin(p[..., 0] * 17 + 1)
        line = q[..., 2] - (0.02 + (0.42 if top else -0.26) * np.clip((0.75 - q[..., 1]) / 2.0, 0, 1)) - jag
        return np.maximum.reduce([body, hollow, -line if top else line]) * 0.8

    return f, C - 1.7, C + 1.7


col = {}
for top in (True, False):
    c = Clay(LO, HI, 0.026, ROCK)
    c.add(shell(top), 0.01)
    if top:
        for s in (1, -1):  # stone brows
            c.add(box((0.5 * s, -1.02, 3.98), (0.36, 0.16, 0.1), 0.06, rot(35, 16 * s, -14 * s)), 0.05)

    def paint(p, k, n, top=top):
        q = p - C
        r = np.sqrt((q[:, 0] / RX) ** 2 + (q[:, 1] / RY) ** 2 + (q[:, 2] / RZ) ** 2)
        f = noise(p, 3) * 0.35 + noise(p, 11) * 0.25 + noise(p, 30) * 0.12
        out = k * (0.65 + f)[:, None]
        moss = np.clip(n[:, 2] * 1.4 - 0.7 + (noise(p, 3, 6) - 0.5) * 1.5, 0, 1) * 0.4
        out = out + (rgb("9a8aa8") - out) * moss[:, None]
        inward = np.einsum("ij,ij->i", n, q) < 0.25  # not on the outside, however thin the stone gets
        band = rgb(RIND) * (0.75 + 0.3 * np.sin(r * 70))[:, None]
        out = np.where(((r < 0.96) & inward)[:, None], band, out)
        return np.where(((r < 0.86) & inward)[:, None], rgb("6a2ab0") * (0.7 + 0.5 * noise(p, 8))[:, None], out)

    c.mesh("Top" if top else "Bottom", paint, 0.75)
for top in (True, False):  # crystal teeth: long at the lips, a carpet of small ones behind
    g = Clay(LO, HI, 0.022, GEM)
    n = 13
    for i in range(n):
        a = math.radians(-78 + 156 * i / (n - 1))
        x, y = math.sin(a) * RX * 0.8, -math.cos(a) * RY * 0.8
        t = min(max((0.75 - y) / 2.0, 0), 1)
        z = 0.02 + (0.42 if top else -0.26) * t
        L = (0.5 if i % 2 else 0.3) * (0.65 + 0.35 * math.cos(a)) * (1.0 if top else 0.85)
        d = -1 if top else 1
        p = C + V(x, y, z - d * 0.16)
        g.add(gem(p, p + V(-x * 0.06, -y * 0.02, d * (L + 0.16)), 0.115 if i % 2 else 0.085, 0.6, 5, i), 0.004)
    for i in range(34):
        u, w = rng.uniform(-1, 1), rng.uniform(-0.75, 1)
        v = V(u, w, rng.uniform(0.35, 1) * (1 if top else -1))
        v = v / np.linalg.norm(v)
        p = C + v * V(RX, RY, RZ) * 0.72
        g.add(gem(p, p - v * rng.uniform(0.2, 0.42), rng.uniform(0.08, 0.14), 0.5, 6, i), 0.004)
    if top:  # a crown of crystals bursting through the back of the shell
        for a, d, L, r in (((0.1, 0.45, 4.05), (0.05, 0.5, 1), 1.15, 0.24), ((-0.45, 0.4, 3.95), (-0.5, 0.45, 0.9), 0.85, 0.18), ((0.62, 0.35, 3.9), (0.6, 0.3, 0.85), 0.75, 0.17), ((0.2, 0.95, 3.6), (0.15, 1, 0.55), 0.8, 0.18), ((-0.3, 1.0, 3.3), (-0.3, 1, 0.3), 0.6, 0.14)):
            a, d = V(*a), V(*d) / np.linalg.norm(d)
            g.add(gem(a - d * 0.2, a + d * L, r, 0.42, 6, r * 9), 0.004)
    g.mesh("GemsTop" if top else "GemsBottom", shine("6a24c0", "f0b8ff", 2.0, 4.9), 0.1)
eyes("Eyes", (0.48, -1.0, 3.78), 0.2, "fff0a0", "ff9ae0", "fdf2ff", 0.42)
# ---- arms of stone with crystal claws, short stone legs
SH, EL, WR = (1.35, 0.0, 2.75), (1.85, 0.05, 2.15), (1.9, -0.4, 1.5)
HIP, KN, AN = (0.6, 0.05, 1.55), (0.72, -0.1, 0.95), (0.72, 0.05, 0.4)
a = Clay(LO, HI, 0.022, ROCK)
a.add(limb(SH, EL, 0.2, 0.17), 0.05, None, True)
a.add(ball(EL, (0.24, 0.24, 0.24)), 0.04, None, True)
a.add(limb(EL, WR, 0.2, 0.28), 0.04, None, True)
a.add(ball((1.9, -0.5, 1.32), (0.32, 0.32, 0.28)), 0.05, None, True)
a.add(limb((0.55, 0.05, 1.75), KN, 0.3, 0.24), 0.05, None, True)
a.add(limb(KN, AN, 0.25, 0.26), 0.04, None, True)
a.add(ball((0.74, -0.16, 0.2), (0.36, 0.5, 0.27)), 0.08, None, True)
a.cut(box((0, 0, -0.5), (3, 3, 0.5), 0.01), 0.02)
a.add(ball((0, 0.1, 1.68), (0.85, 0.8, 0.3)), 0.06)
a.mesh("Limbs", lambda p, k, n: k * (0.6 + noise(p, 3) * 0.35 + noise(p, 11) * 0.25 + noise(p, 30) * 0.12)[:, None], 0.8)
w = Clay(LO, HI, 0.02, GEM)
for s in (1, -1):
    for x, y, d, L, r in ((1.72, -0.72, (-0.12, -0.45, -0.9), 0.75, 0.13), (1.95, -0.76, (0.02, -0.5, -0.88), 0.85, 0.14), (2.14, -0.62, (0.16, -0.4, -0.9), 0.7, 0.12)):
        d = V(*d) / np.linalg.norm(d)
        p = V(x, y, 1.3)
        w.add(gem(p * V(s, 1, 1), (p + d * L) * V(s, 1, 1), r, 0.65, 5, x), 0.004)
    for y, z, L in ((0.18, 2.3, 0.5), (0.2, 2.0, 0.36)):
        w.add(gem((1.85 * s, y - 0.1, z - 0.05), (2.05 * s, y + L * 0.7, z + L * 0.6), 0.11, 0.5, 5, z), 0.004)
    for x in (0.55, 0.74, 0.93):
        w.add(gem((x * s, -0.5, 0.16), (x * s, -0.82, 0.08), 0.09, 0.7, 5, 0.3), 0.004)
w.mesh("Claws", shine("7a2ed0", "f4c4ff", 0.3, 2.6), 0.1)
RIG = dict(
    root=(0, 0.02, 2.2),
    joints=dict(Waist=(0, 0.1, 1.75), Neck=(0, 0.95, 2.95), Shoulder=SH, Elbow=EL, Wrist=WR, Hip=HIP, Knee=KN, Ankle=AN),
    own=dict(LowerTorso=[((-0.35, 0.1, 1.62), (0.35, 0.1, 1.62), 0.4)], UpperTorso=[((-0.6, 0.1, 2.3), (0.6, 0.1, 2.3), 0.9)], Head=[((-0.6, 0.1, 3.8), (0.6, 0.1, 3.8), 0.9)],
             UpperArm=[(SH, EL, 0.2)], LowerArm=[(EL, WR, 0.24)], Hand=[(WR, (1.92, -0.75, 0.8), 0.3)],
             UpperLeg=[(HIP, KN, 0.28)], LowerLeg=[(KN, AN, 0.25)], Foot=[(AN, (0.74, -0.45, 0.12), 0.25)]),
    only=dict(Eyes=("Head",), Top=("Head",), GemsTop=("Head",), Bottom=("UpperTorso",), GemsBottom=("UpperTorso",)), tris=12000, face=-0.7)
