"""The candle ghost: a sorrowful spirit of dripping wax with a lit wick, drifting through dark halls."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from kit import *
from humanoid import eyes

WAX, WARM, COOL = "e9dcc0", "ffcf7a", "8fa6d8"
rng = np.random.default_rng(9)
SH, EL, WR = (0.62, -0.02, 4.4), (0.98, -0.12, 3.75), (1.12, -0.62, 3.5)
b = Clay((-1.7, -1.4, 0.3), (1.7, 1.6, 7.0), 0.024, WAX)
# ---- body: a candle that has run down into a trailing robe
b.add(ball((0, 0, 5.35), (0.68, 0.64, 0.78)), 0.1)
b.add(limb((0, 0, 5.2), (0, 0.02, 4.1), 0.62, 0.66), 0.25)
b.add(limb((0, 0.02, 4.1), (0, 0.12, 2.9), 0.66, 0.6), 0.25)
b.add(limb((0, 0.12, 2.9), (0, 0.45, 1.8), 0.6, 0.34), 0.25)
b.add(limb((0, 0.45, 1.8), (0, 0.95, 1.0), 0.34, 0.05), 0.2)
b.add(ring((0, 0, 5.98), 0.42, 0.15), 0.12)  # rim of the melted top
b.cut(ball((0, 0, 6.2), (0.36, 0.36, 0.2)), 0.08, WARM)
b.add(limb(SH, EL, 0.24, 0.2), 0.15, None, True)
b.add(limb(EL, WR, 0.2, 0.27), 0.06, None, True)
b.cut(limb(tuple(V(*WR) + V(0, -0.02, 0)), tuple(V(*WR) + V(0.05, -0.4, -0.05)), 0.18, 0.25), 0.03, "8d7a60", True)
w = V(*WR)
F = [(w + V(-0.07, -0.16, 0.0), w + V(-0.11, -0.36, -0.08), w + V(-0.12, -0.44, -0.27)), (w + V(0.0, -0.18, 0.02), w + V(0.0, -0.41, -0.05), w + V(0.0, -0.5, -0.26)), (w + V(0.08, -0.16, 0.0), w + V(0.12, -0.35, -0.08), w + V(0.12, -0.42, -0.26))]
for p, q, r in F:
    b.add(limb(p, q, 0.07, 0.062), 0.03, None, True)
    b.add(limb(q, r, 0.062, 0.03), 0.02, None, True)
# ---- drips: runs of wax with fat ends, longer toward the hem
def drip(a, z0, L, r):
    r0 = 0.92
    q = [V(math.sin(a) * r0, math.cos(a) * r0 + 0.05, zz) for zz in np.linspace(z0, z0 - L, 5)]
    q = [b.snap(v)[0] for v in q]
    for u, v in zip(q, q[1:]):
        b.add(limb(u, v, r, r * 1.05), 0.05)
    b.add(ball(q[-1], (r * 1.45, r * 1.45, r * 1.9)), 0.05)
for i in range(13):
    drip(i * 2 * math.pi / 13 + rng.uniform(-0.1, 0.1), 6.05, rng.uniform(0.3, 0.95) * (0.55 if 4 < i < 9 else 1), rng.uniform(0.055, 0.085))
for i in range(12):
    drip(i * 2 * math.pi / 12 + 0.2, 4.7, rng.uniform(0.6, 1.3), rng.uniform(0.06, 0.09))
for i in range(16):  # ragged hem of long drops
    a = i * 2 * math.pi / 16
    z0 = rng.uniform(2.3, 2.9)
    at = V(math.sin(a) * 0.55, 0.2 + math.cos(a) * 0.5, z0)
    L = rng.uniform(0.5, 1.0)
    b.add(limb(at, at + V(math.sin(a) * 0.12, 0.25, -L), 0.14, 0.05), 0.12)
    b.add(ball(at + V(math.sin(a) * 0.12, 0.25, -L), (0.075, 0.075, 0.12)), 0.05)
# ---- face: big drooping sockets, small mournful mouth
b.cut(ball((0.25, -0.62, 5.4), (0.17, 0.2, 0.25), rot(0, 14)), 0.05, "231a2c", True)
b.cut(ball((0, -0.66, 4.98), (0.1, 0.16, 0.14)), 0.05, "231a2c")
b.add(limb((0.09, -0.62, 5.72), (0.43, -0.5, 5.62), 0.06, 0.06), 0.08, None, True)


def wax(p, c, n):
    z = p[:, 2:3]
    lit = np.clip((z - 5.0) / 1.1, 0, 1) ** 2  # warm glow inside the top
    low = np.clip((3.6 - z) / 2.4, 0, 1)
    c = c * (0.86 + 0.2 * noise(p, 4))[:, None]
    c = c * (1 - 0.55 * lit) + rgb(WARM) * 0.55 * lit
    return c * (1 - 0.7 * low) + rgb(COOL) * 0.7 * low


b.mesh("Wax", wax, 0.35)
f = Clay((-0.5, -0.5, 5.8), (0.5, 0.5, 7.2), 0.014, "ffb13d")
f.add(limb((0, 0, 6.2), (0.02, 0, 6.42), 0.16, 0.19), 0.1).add(limb((0.02, 0, 6.42), (-0.03, 0, 7.0), 0.18, 0.01), 0.1)
f.mesh("Flame", lambda p, c, n: rgb("fff0b0") * np.clip(1.4 - (p[:, 2:3] - 6.1) / 0.6, 0, 1) + rgb("ff8a1e") * np.clip((p[:, 2:3] - 6.2) / 0.6, 0, 1), 0.6)
k = Clay((-0.2, -0.2, 5.8), (0.2, 0.2, 6.5), 0.012, "1a1210")
k.add(limb((0, 0, 5.9), (0.02, 0, 6.22), 0.04, 0.035), 0.001)
k.mesh("Wick", None, 0.9)
e = Clay((-0.6, -0.8, 5.1), (0.6, -0.2, 5.7), 0.01, "bfe9ff")
e.add(ball((0.25, -0.5, 5.37), 0.06), 0.001, None, True)
e.mesh("Eyes", None, 0.2)
RIG = dict(
    root=(0, 0.05, 3.2),
    joints=dict(Waist=(0, 0.05, 3.5), Neck=(0, 0, 4.75), Shoulder=SH, Elbow=EL, Wrist=WR, Hip=(0.25, 0.1, 2.9), Knee=(0.25, 0.3, 2.2), Ankle=(0.25, 0.5, 1.5)),
    own=dict(LowerTorso=[((0, 0.1, 3.0), (0, 0.8, 1.2), 0.6)], UpperTorso=[((0, 0, 3.9), (0, 0, 4.3), 0.62)], Head=[((0, 0, 5.2), (0, 0, 6.6), 0.62)],
             UpperArm=[(SH, EL, 0.2)], LowerArm=[(EL, WR, 0.2)], Hand=[(tuple(w + V(0, -0.2, 0)), tuple(w + V(0, -0.45, -0.2)), 0.1)]),
    only=dict(Eyes=("Head",), Flame=("Head",), Wick=("Head",)), tris=8000, face=-0.2)
