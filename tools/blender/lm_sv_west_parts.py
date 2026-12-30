# Street and yard pieces of Rochester High Street's west end, after a Street View survey of December 2026 (looked at
# only): the museum gate with its iron arch, gold-tipped yard railings and gates, cycle hoops, twin bins, steel handrail
# and palisade of the bridge approach, a boarded gate and a large evergreen. Each stands on z = 0 and faces game +z.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_sv_west_parts.py   (log: tools/blender/sv_west_parts.log)
import math, os, random, sys, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit
from mathutils import Vector
from roch_a_kit import *

LOG = os.path.join(kit.HERE, "sv_west_parts.log")
IRON, GILT, STONE = "#17181a", "#b8923c", "#b9b3a2"
LEAF = math.radians(62)          # how far the leaves of the museum gate stand open
for _k, _v in {"sw_quoin": ("brick_bridge_gemini", 0.55, "#9c4c34"), "sw_mews": ("brick_bridge_gemini", 0.55, "#ab7458")}.items():
    kit.GAME_TEX[_k] = _v
    kit.TINT_PREVIEW[_k] = _v[2]
OUT = []


def done(name, cam=(0.4, -1.0, 0.3)):
    flush()
    OUT.append(kit.finish(name, cam=cam, lens=50))


def side(L):
    start(0.0, 0.0, 0.0)
    return Wall([(-L / 2, 0.0), (L / 2, 0.0)])


def rod(key, a, b, r):
    """A square bar between two points in Blender space."""
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    s = d.cross(Vector((0, 1, 0)))
    s = s.normalized() if s.length > 0.05 else Vector((1, 0, 0))
    t = d.cross(s)
    q = [s * r, t * r, -s * r, -t * r]
    v = [a + k for k in q] + [b + k for k in q]
    emit(key, v, [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)])


def curl(key, w, pts, r=0.02):
    """An iron scroll: (u, z) points in the wall's plane."""
    p = [w.P(u, 0.0, z) for u, z in pts]
    for a, b in zip(p, p[1:]):
        rod(key, a, b, r)


def spiral(u, z, r0, r1, a0, a1, n=9):
    return [(u + (r0 + (r1 - r0) * i / n) * math.cos(a0 + (a1 - a0) * i / n), z + (r0 + (r1 - r0) * i / n) * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]


def iron(w, u0, u1, h, tip=IRON, step=0.13, z0=0.12, o=0.0):
    for z in (z0 + 0.06, h * 0.52, h - 0.16):
        bx(w, IRON, u0, u1, z, z + 0.045, o - 0.02, o + 0.02, back=True)
    n = max(1, int((u1 - u0) / step + 0.5))
    for i in range(n + 1):
        x, y, _ = w.P(u0 + (u1 - u0) * i / n, o, 0)
        cyl(IRON, x, y, z0, h - z0, 0.012, 3, top=False)
        cyl(tip, x, y, h, 0.13, 0.024, 3, 0.0, top=False)


def lantern(x, y, z, s=1.0):
    cyl(IRON, x, y, z, 0.12 * s, 0.03, 4, 0.1 * s)
    cyl("glow_lamp", x, y, z + 0.12 * s, 0.34 * s, 0.1 * s, 4, 0.18 * s, turn=math.pi / 4)
    cyl(IRON, x, y, z + 0.46 * s, 0.05 * s, 0.22 * s, 4, 0.21 * s, turn=math.pi / 4)
    cyl(IRON, x, y, z + 0.51 * s, 0.16 * s, 0.18 * s, 4, 0.04, turn=math.pi / 4)


def gate():
    """Between the stone front and the Guildhall wing: 5.6 m, the middle 2.6 m open under the name board."""
    w = side(5.6)
    m, h = 2.8, 1.32
    for a, b in ((0.0, m - h), (m + h, 5.6)):
        bx(w, STONE, a, b, -0.2, 0.22, -0.12, 0.12, back=True)
        iron(w, a, b, 2.05, z0=0.22)
    for s in (-1, 1):
        u = m + s * h
        bx(w, STONE, u - 0.2, u + 0.2, -0.2, 0.42, -0.2, 0.2, back=True)
        bx(w, IRON, u - 0.055, u + 0.055, 0.42, 2.95, -0.055, 0.055, back=True)
        x, y, _ = w.P(u, 0, 0)
        lantern(x, y, 2.95, 1.15)
        # the leaf stands open, swung back into the yard far enough to walk through
        t = LEAF
        tip = w.P(u - s * 1.27 * math.cos(t), -1.27 * math.sin(t), 0)[:2]
        leaf = Wall([tip, w.P(u, 0.0, 0)[:2]] if s > 0 else [w.P(u, 0.0, 0)[:2], tip], blender=True)
        iron(leaf, 0.05, 1.22, 2.1, step=0.12)
        for a, b in ((0.03, 0.09), (1.18, 1.24)):                                     # its frame, and scrolls across the middle
            bx(leaf, IRON, a, b, 0.08, 2.35, -0.025, 0.025, back=True)
        for k in range(4):
            c = 0.2 + k * 0.29
            curl(IRON, leaf, spiral(c, 1.22, 0.12, 0.03, 0.0, 7.5), 0.013)
        # a painted shield on each post
        for z0, z1, h2, c in ((1.95, 2.42, 0.17, "#17181a"), (1.99, 2.38, 0.14, "#b23329")):
            o = 0.08 if h2 > 0.15 else 0.1
            pg(w, c, [(u, z0), (u + h2 * 0.8, z0 + 0.14), (u + h2, z1), (u - h2, z1), (u - h2 * 0.8, z0 + 0.14)], 0.05, o)
        pg(w, "#d6b04a", [(u - 0.08, 2.14), (u + 0.08, 2.14), (u + 0.08, 2.24), (u - 0.08, 2.24)], 0.1, 0.105)
    bx(w, IRON, m - h, m + h, 2.5, 2.88, -0.03, 0.03, back=True)
    bx(w, GILT, m - h + 0.03, m + h - 0.03, 2.84, 2.86, 0.03, 0.036)
    bx(w, GILT, m - h + 0.03, m + h - 0.03, 2.52, 2.54, 0.03, 0.036)
    letters(w, "#d9b65a", "GUILDHALL MUSEUM", m, 2.6, 0.22, 0.03, 0.045, width=2.35)
    # the scrolled crest, as tall again as the board stands over the pavement's railings
    curl(IRON, w, [(m - h, 2.9), (m - 1.0, 3.12), (m - 0.62, 3.5), (m - 0.3, 4.0), (m, 4.35), (m + 0.3, 4.0), (m + 0.62, 3.5), (m + 1.0, 3.12), (m + h, 2.9)], 0.024)
    for s in (-1, 1):
        a = lambda t: math.pi / 2 - s * t
        for du, z, r0, t0, t1 in ((0.98, 3.0, 0.1, 0.0, 7.0), (0.68, 3.14, 0.19, 0.0, 8.0), (0.27, 3.22, 0.23, -0.5, 8.0), (0.42, 3.62, 0.17, -0.8, 7.0), (0.15, 3.75, 0.14, -1.0, 6.5), (0.13, 4.12, 0.1, -1.0, 6.0)):
            curl(IRON, w, spiral(m + s * du, z, r0, 0.03, a(t0), a(t1), 11), 0.017)
    curl(IRON, w, [(m, 2.9), (m, 4.55)], 0.022)
    x, y, _ = w.P(m, 0, 0)
    cyl(GILT, x, y, 4.5, 0.2, 0.05, 6, 0.0)
    # notice boards on the left, a painted shield on the right
    bx(w, IRON, 0.25, 1.2, 0.95, 1.85, 0.03, 0.09, back=True)
    bx(w, "#dcd8cc", 0.31, 0.7, 1.02, 1.78, 0.09, 0.095)
    bx(w, "#c9cfce", 0.76, 1.14, 1.02, 1.78, 0.09, 0.095)
    bx(w, "#7e2a2a", 4.6, 4.95, 1.2, 1.7, 0.03, 0.06, back=True)
    done("sw_gate")


def yardrail():
    w = side(2.4)
    bx(w, STONE, 0.0, 2.4, -0.4, 0.2, -0.14, 0.14, back=True)
    iron(w, 0.0, 2.4, 1.72, z0=0.2)
    for u in (0.0, 1.2):                                                              # thicker posts with gold balls
        x, y, _ = w.P(u, 0, 0)
        cyl(IRON, x, y, 0.2, 1.68, 0.035, 6)
        cyl(GILT, x, y, 1.88, 0.07, 0.03, 6, 0.065, top=False)
        cyl(GILT, x, y, 1.95, 0.09, 0.065, 6, 0.01)
    done("sw_yard_rail")


def yardgate():
    w = side(4.2)
    for u in (0.12, 4.08):
        bx(w, IRON, u - 0.14, u + 0.14, -0.3, 2.35, -0.14, 0.14, back=True)
        bx(w, IRON, u - 0.2, u + 0.2, 2.35, 2.45, -0.2, 0.2, back=True)
        x, y, _ = w.P(u, 0, 0)
        lantern(x, y, 2.45, 1.0)
    for a, b in ((0.28, 2.08), (2.12, 3.92)):
        iron(w, a, b, 1.95, tip=GILT, z0=0.06)
        for u in (a, b):
            bx(w, IRON, u - 0.025, u + 0.025, 0.05, 2.02, -0.025, 0.025, back=True)
    bx(w, "#24452f", 0.75, 1.65, 1.05, 1.6, 0.03, 0.06, back=True)
    bx(w, "#c9a75a", 0.9, 1.5, 1.28, 1.36, 0.06, 0.064)
    done("sw_yard_gate")


def cycle():
    w = side(3.3)
    for u in (0.3, 1.2, 2.1, 3.0):                                                    # hoops standing across the row
        p = [(-0.36, 0.0), (-0.36, 0.66), (-0.26, 0.77), (0.26, 0.77), (0.36, 0.66), (0.36, 0.0)]
        v = [w.P(u, o, z) for o, z in p]
        for a, b in zip(v, v[1:]):
            rod("#202224", a, b, 0.03)
    done("sw_cycle")


def bins():
    w = side(1.3)
    for u in (0.32, 0.98):
        x, y, _ = w.P(u, 0, 0)
        cyl("#1b1d1c", x, y, 0.0, 0.95, 0.27, 10, 0.29)
        cyl(GILT, x, y, 0.72, 0.05, 0.3, 10, 0.3, top=False)
        cyl("#0c0d0d", x, y, 0.95, 0.17, 0.24, 10, 0.24, top=False)
        cyl("#1b1d1c", x, y, 1.12, 0.12, 0.31, 10, 0.16)
        bx(w, GILT, u - 0.1, u + 0.1, 0.35, 0.55, 0.25, 0.29)
    done("sw_bins")


def handrail():
    """Two fat steel tubes on leaning posts over a low pale kerb, wire mesh behind them."""
    w = side(2.0)
    ST = "#a9adae"
    bx(w, "#c9c5b9", 0.0, 2.0, -0.5, 0.22, -0.16, 0.16, back=True)
    for z, o, r in ((1.12, 0.06, 0.055), (0.74, 0.02, 0.045)):
        x0, y0, _ = w.P(0.0, o, 0)
        x1, _, _ = w.P(2.0, o, 0)
        rod(ST, (x0, y0, z), (x1, y0, z), r)
    bx(w, ST, 0.97, 1.03, 0.22, 1.12, -0.12, 0.02, back=True)
    for i in range(6):
        z = 0.3 + i * 0.13
        bx(w, "#8d9192", 0.0, 2.0, z, z + 0.008, -0.13, -0.122, back=True, ends=False)
    for i in range(14):
        u = 0.07 + i * 0.143
        bx(w, "#8d9192", u - 0.004, u + 0.004, 0.22, 1.02, -0.13, -0.122, back=True, ends=False, top=False, bottom=False)
    done("sw_handrail")


def palisade():
    w = side(2.4)
    GY = "#7f8786"
    for z in (0.35, 1.45):
        bx(w, GY, 0.0, 2.4, z, z + 0.06, -0.06, -0.02, back=True)
    bx(w, GY, 0.0, 0.08, -0.3, 1.75, -0.14, -0.05, back=True)
    for i in range(16):
        u = 0.075 + i * 0.15
        v = [w.P(a, o, z) for a, o, z in ((u - 0.035, 0, 0.05), (u, 0.025, 0.05), (u + 0.035, 0, 0.05), (u - 0.035, 0, 1.75), (u, 0.025, 1.75), (u + 0.035, 0, 1.75), (u, 0.0, 1.95))]
        f = [(0, 1, 4, 3), (1, 2, 5, 4), (3, 4, 6), (4, 5, 6)]
        emit(GY, v, f + [tuple(reversed(q)) for q in f])
    done("sw_palisade")


def boards():
    w = side(2.6)
    bx(w, "#1d1f20", 0.0, 2.6, 0.05, 2.1, -0.04, 0.0, back=True)
    for i in range(1, 13):
        bx(w, "#0f1011", i * 0.2 - 0.008, i * 0.2 + 0.008, 0.05, 2.1, 0.0, 0.004, ends=False, top=False, bottom=False)
    for u in (0.05, 2.55):
        bx(w, "#17181a", u - 0.06, u + 0.06, -0.3, 2.25, -0.1, 0.04, back=True)
    done("sw_board_gate")


def leafy(name, seed, foot, height, wide, trunk, cols, core, n=34, each=120):
    """A tree: clumps of small leaf cards round dark cores, from `foot` up to `height`, `wide` metres in radius."""
    start(0.0, 0.0, 0.0)
    rnd = random.Random(seed)
    cyl("#4a3f33", 0, 0, -0.4, foot + 2.2, trunk, 8, trunk * 0.6, top=False)
    for a in (0.4, 2.3, 4.4):
        rod("#4a3f33", (0, 0, foot - 0.8), (wide * 0.5 * math.cos(a), wide * 0.5 * math.sin(a), foot + 1.8), trunk * 0.3)
    for k in range(n):
        t = (k + 0.5) / n
        R = wide * math.sqrt(max(0.06, math.sin(math.pi * (0.2 + 0.76 * t))))
        a, q = k * 2.4, R * rnd.uniform(0.38, 0.52)
        c = Vector((R * 0.68 * math.cos(a), R * 0.68 * math.sin(a), foot + q * 0.6 + (height - foot - q * 1.4) * t))
        s = q * 0.5
        o = [c + Vector(v) * s for v in ((1, 0, 0), (0, 1, 0), (-1, 0, 0), (0, -1, 0), (0, 0, 0.9), (0, 0, -0.9))]
        emit(core, o, [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4), (1, 0, 5), (2, 1, 5), (3, 2, 5), (0, 3, 5)])
        for i in range(each):
            d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0.1, 0.9))).normalized()
            if d.x * c.x + d.y * c.y < -0.45 * R:
                continue
            p = c + Vector((d.x, d.y, d.z * 0.85)) * q * rnd.uniform(0.72, 1.12)
            m = (d + Vector((rnd.uniform(-0.6, 0.6), rnd.uniform(-0.6, 0.6), rnd.uniform(-0.2, 0.8)))).normalized()
            x = m.cross(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.2))).normalized()
            y = m.cross(x)
            z = rnd.uniform(0.15, 0.25)
            emit(rnd.choice(cols), [p - x * z * 1.5, p - y * z * 0.7, p + x * z * 1.5, p + y * z * 0.7], [(0, 1, 2, 3)])
    done(name, (0.4, -1.0, 0.1))


def evergreen():
    leafy("sw_evergreen", 11, 2.0, 12.0, 4.6, 0.42, ("#5f7740", "#6f8748", "#4d6335", "#82974f"), "#3f5230", 64, 125)


def tub():
    """A square wooden planter of upright boards with a clipped plant in it."""
    w = side(0.9)
    WD, DK = "#7a5a3b", "#4e3a27"
    rnd = random.Random(5)
    for a, b in ((-0.42, 0.42),):
        bx(w, WD, 0.03, 0.87, 0.06, 0.62, a, b, back=True)
        bx(w, "#2f2419", 0.09, 0.81, 0.6, 0.625, a + 0.06, b - 0.06, back=True)
        for z in (0.06, 0.52):
            bx(w, DK, 0.0, 0.9, z, z + 0.09, a - 0.03, b + 0.03, back=True)
        for k in range(1, 6):
            u = 0.03 + 0.84 * k / 6
            for o0, o1 in ((b, b + 0.004), (a - 0.004, a)):
                bx(w, DK, u - 0.008, u + 0.008, 0.15, 0.52, o0, o1, back=True)
            y = -0.42 + 0.84 * k / 6
            bx(w, DK, 0.026, 0.03, 0.15, 0.52, y - 0.008, y + 0.008, back=True)
            bx(w, DK, 0.87, 0.874, 0.15, 0.52, y - 0.008, y + 0.008, back=True)
    for k in range(240):
        d = Vector((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0.3, 0.8))).normalized()
        c = Vector((0.0, 0.0, 0.92)) + Vector((d.x * 0.42, d.y * 0.42, d.z * 0.42)) * rnd.uniform(0.6, 1.05)
        x = d.cross(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 0.3))).normalized()
        y = d.cross(x)
        s = rnd.uniform(0.06, 0.1)
        emit(rnd.choice(("#5c7a34", "#4b672d", "#6f8a3c", "#b9414c" if k % 5 == 0 else "#587334")), [c - x * s * 1.4, c - y * s, c + x * s * 1.4, c + y * s], [(0, 1, 2, 3), (3, 2, 1, 0)])
    done("sw_tub")


def yardwall():
    """The curved red-brick wall behind the museum yard: a shallow bow of 9 m with blind round arches under a dark coping."""
    start(0.0, 0.0, 0.0)
    BR = "sw_mews"
    R, half = 5.6, math.radians(62)
    w = Wall(None, arc=((0.0, R * math.cos(half)), R, -math.pi / 2 - half, -math.pi / 2 + half))
    H, n = 5.6, 5
    s = w.L / n
    ops = [op((k + 0.5) * s, s * 0.62, 0.5, 3.5, s * 0.31, n=8) for k in range(n)]
    row(w, BR, 0, w.L, -0.8, H, ops, t=0.22, n=8)
    for o in ops:
        a, b, r = o["u"] - o["w"] / 2, o["u"] + o["w"] / 2, o["rise"]
        for k in range(4):                                                            # sunk brick, in strips that follow the bend
            u0, u1 = a + (b - a) * k / 4, a + (b - a) * (k + 1) / 4
            bx(w, "sw_quoin", u0, u1, 0.5, 3.5, 0.0, 0.02, ends=False, top=False, bottom=False)
        hd, hu = arc(a, b, o["z1"] - r, r, 8), arc(a - 0.2, b + 0.2, o["z1"] - r, r + 0.2, 8)
        for k in range(8):
            pg(w, "sw_quoin", [hd[k], hd[k + 1], hu[k + 1], hu[k]], 0.22, 0.26)
        bx(w, "#8b5a45", a - 0.1, b + 0.1, 0.38, 0.5, 0.0, 0.3)
    bx(w, "sw_quoin", 0, w.L, 4.55, 4.75, 0.22, 0.3)
    bx(w, "#4d4842", 0, w.L, H, H + 0.14, -0.35, 0.32, back=True)
    done("sw_yard_wall")


def tree():
    """The larger trees on the forecourt before the brick terrace: open crowns, turning a little in autumn."""
    leafy("sw_tree", 23, 3.4, 10.5, 3.7, 0.2, ("#5c7a34", "#6f8a3c", "#4b672d", "#8a8f45"), "#4a6030", 26, 130)

try:
    for fn in (gate, yardrail, yardgate, cycle, bins, handrail, palisade, boards, evergreen, tree, tub, yardwall):
        fn()
    with open(LOG, "w") as f:
        f.write("\n".join(OUT) + "\nDONE\n")
except Exception:
    with open(LOG, "w") as f:
        f.write("\n".join(OUT) + "\n" + traceback.format_exc() + "\nDONE\n")