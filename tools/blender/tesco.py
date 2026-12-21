# Tesco Extra, Courteney Road, Gillingham (ME8 0GX), and its petrol station, on the mapped OpenStreetMap
# outlines. Look taken by eye from Google Street View (Sept 2025 capture) and the owner's Gemini render:
# a long fully glazed west front under a deep flat canopy carried on branching "tree" columns, a central
# entrance block with blue and white panels, TESCO extra letters standing on the canopy roof, grey cladding
# on the other sides, a dark timber-clad block at the south end, loading doors at the back, glazed trolley
# shelters with blue roofs in the car park; and a white fuel canopy with a blue band over four pump islands.
#
# Run: blender-launcher.exe --background --python tools/blender/tesco.py   (log: tools/blender/tesco.log)
import bpy, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, prism, poly, cyl, beam, finish, reset

LOG = os.path.join(kit.HERE, "tesco.log")

# map metres; the game places the model at (OX, ground, OZ)
OX, OZ = 3700.0, 2510.0
FOOT = [(3676.7, 2432.5), (3642.4, 2529.4), (3667.4, 2538.2), (3671.8, 2525.7), (3696.3, 2534.3), (3681.9, 2574.7),
        (3702.0, 2581.7), (3705.2, 2572.9), (3712.4, 2575.4), (3729.6, 2526.7), (3737.1, 2529.3), (3748.1, 2498.3),
        (3753.0, 2500.0), (3753.3, 2498.9), (3742.1, 2495.0), (3754.6, 2459.8)]
FX, FZ = 3520.0, 2530.0
FUEL = [(3527.0, 2546.6), (3514.8, 2542.7), (3515.7, 2539.8), (3508.0, 2537.3), (3508.2, 2536.7), (3512.1, 2524.6),
        (3512.3, 2524.1), (3516.3, 2525.4), (3520.0, 2526.5), (3524.6, 2512.6), (3536.8, 2516.5), (3531.5, 2532.8)]

WALL, ROOF, CANOPY = 6.0, 8.6, 6.3
CLAD, CLAD_DK, GLASS, STEEL = "ch_sheet_lt", "#7d8287", "#1e2a33", "#d9dcdf"
RED, BLUE, TIMBER = "#d81e2c", "#1c4f9e", "ch_timber"


def L(p, ox=OX, oz=OZ):
    return Vector((p[0] - ox, -(p[1] - oz)))


def text(body, x, y, z, size, col, ang, shear=0.0, depth=0.12):
    """Letters standing upright, reading along direction `ang` (radians in plan), facing away from +normal."""
    bpy.ops.object.text_add(location=(0, 0, 0))
    t = bpy.context.active_object
    t.data.body = body
    t.data.size = size
    t.data.extrude = depth
    t.data.shear = shear
    t.data.align_x = "CENTER"
    t.data.materials.append(kit.mat(col))
    t.rotation_euler = (math.radians(90), 0, ang)
    t.location = (x, y, z)
    bpy.ops.object.convert(target="MESH")
    return bpy.context.active_object


def wall_strip(key, a, b, z0, z1, out=0.0, t=0.15):
    d = (b - a)
    n = Vector((d.y, -d.x)).normalized()
    m = (a + b) * 0.5 + n * out
    box(key, m.x, m.y, z0, d.length, t, z1 - z0, math.atan2(d.y, d.x))


def store():
    ring = [L(p) for p in FOOT]
    # make the ring anticlockwise seen from above so (d.y, -d.x) points outward
    area = sum(ring[i].x * ring[(i + 1) % len(ring)].y - ring[(i + 1) % len(ring)].x * ring[i].y for i in range(len(ring)))
    if area < 0:
        ring.reverse()
    prism(CLAD, [tuple(p) for p in ring], -0.6, ROOF)
    prism("#8f9294", [tuple(p) for p in ring], ROOF, ROOF + 0.05)
    n = len(ring)
    front = None
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]
        mid = (a + b) * 0.5
        d = b - a
        if d.length < 1.0:
            continue
        nrm = Vector((d.y, -d.x)).normalized()
        # the glazed west front is the long edge whose outward normal points west
        if d.length > 90 and nrm.x < -0.8:
            front = (a, b, nrm)
            continue
        # silver coping, dark plinth on every other face
        wall_strip("#b9bcbf", a, b, ROOF - 0.5, ROOF + 0.25, 0.06, 0.12)
        wall_strip(CLAD_DK, a, b, -0.6, 0.9, 0.04, 0.08)
        # the south-end block is timber clad
        if mid.y < -38:
            wall_strip(TIMBER, a, b, 0.9, ROOF - 0.5, 0.05, 0.08)
        # loading doors along the long east side
        if d.length > 30 and nrm.x > 0.8:
            for k in range(4):
                c = a + d.normalized() * (8 + k * 6.0)
                box("#9ea3a8", c.x + nrm.x * 0.08, c.y + nrm.y * 0.08, 0.0, 3.6, 0.1, 4.2, math.atan2(d.y, d.x))
                box("#3a3f44", c.x + nrm.x * 1.2, c.y + nrm.y * 1.2, 4.2, 4.2, 2.4, 0.15, math.atan2(d.y, d.x))
    a, b, nrm = front
    d = b - a
    ln = d.length
    u = d.normalized()
    ang = math.atan2(u.y, u.x)
    P = lambda s, o: a + u * s + nrm * o
    # curtain wall: glass with mullions every 3 m and a transom, set on a low dark plinth
    c = P(ln / 2, 0.08)
    box(GLASS, c.x, c.y, 0.3, ln, 0.1, WALL - 0.4, ang)
    box(CLAD_DK, c.x, c.y, -0.6, ln, 0.16, 0.9, ang)
    for k in range(int(ln / 3.0) + 1):
        q = P(k * ln / int(ln / 3.0), 0.16)
        box(STEEL, q.x, q.y, 0.3, 0.12, 0.14, WALL - 0.4, ang)
    for z in (2.7, WALL - 0.15):
        q = P(ln / 2, 0.16)
        box(STEEL, q.x, q.y, z, ln, 0.14, 0.12, ang)
    # wall above the glazing up to the parapet, silver coping
    q = P(ln / 2, 0.08)
    box(CLAD, q.x, q.y, WALL - 0.1, ln, 0.2, ROOF - WALL + 0.1, ang)
    box("#b9bcbf", q.x, q.y, ROOF - 0.5, ln + 0.3, 0.32, 0.75, ang)
    # deep canopy, 6.5 m out, on branching tree columns 5 m out every 12 m
    depth = 6.5
    q = P(ln / 2, depth / 2 + 0.1)
    box("#c9ccce", q.x, q.y, CANOPY, ln + 1.0, depth, 0.35, ang)
    q = P(ln / 2, depth + 0.1)
    box("#aeb2b5", q.x, q.y, CANOPY - 0.3, ln + 1.0, 0.25, 0.75, ang)
    ncol = int(ln / 12.0)
    for k in range(ncol + 1):
        s = 4.0 + k * (ln - 8.0) / ncol
        base = P(s, 5.0)
        knee = Vector((base.x, base.y, 3.6))
        cyl(STEEL, base.x, base.y, 0.0, 3.6, 0.16, 10)
        for e in (-1, 1):
            tip = P(s + e * 2.6, 5.0)
            beam(STEEL, knee, (tip.x, tip.y, CANOPY), 0.11, verts=8)
        tipb = P(s, 2.0)
        beam(STEEL, knee, (tipb.x, tipb.y, CANOPY), 0.1, verts=8)
    # central entrance block: projecting, white over blue, glazed doors
    s0 = ln * 0.52
    q = P(s0, 1.0)
    box("#f2f2ef", q.x, q.y, 0.0, 13.0, 2.0, CANOPY + 1.3, ang)
    q = P(s0 - 3.2, 2.02)
    box(BLUE, q.x, q.y, 2.9, 6.4, 0.06, 3.4, ang)
    q = P(s0 + 3.2, 2.02)
    box("#eef1f6", q.x, q.y, 2.9, 6.4, 0.06, 3.4, ang)
    q = P(s0, 2.03)
    box(GLASS, q.x, q.y, 0.0, 9.0, 0.06, 2.7, ang)
    for k in range(5):
        q = P(s0 - 4.5 + k * 2.25, 2.06)
        box(STEEL, q.x, q.y, 0.0, 0.1, 0.06, 2.7, ang)
    # TESCO extra letters on the canopy roof over the entrance, with the blue and red dashes under them
    face = math.atan2(nrm.y, nrm.x) + math.pi / 2
    q = P(s0 - 4.6, 1.2)
    text("TESCO", q.x, q.y, ROOF + 0.4, 2.6, RED, face, 0.0, 0.25)
    q = P(s0 + 4.4, 1.2)
    text("extra", q.x, q.y, ROOF + 0.4, 2.6, BLUE, face, 0.22, 0.25)
    for k in range(5):
        q = P(s0 - 8.4 + k * 1.75, 1.3)
        box(BLUE if k < 4 else RED, q.x, q.y, ROOF + 0.05, 1.4, 0.2, 0.25, ang)
    q = P(s0, 0.9)
    box("#8f969c", q.x, q.y, ROOF - 0.1, 20.0, 0.3, 0.5, ang)
    # roof plant
    for (sx, sy, w, dd) in ((-20, 10, 8, 4), (5, 25, 6, 6), (15, -5, 10, 3), (30, 30, 5, 5)):
        box("#a7abae", sx, sy, ROOF, w, dd, 1.6)
    # trolley shelters in the car park, 20 m out from the front
    for s in (s0 - 18, s0 + 18):
        q = P(s, 22.0)
        box("#cfe0ea", q.x, q.y, 0.0, 9.0, 0.06, 2.0, ang)
        q2 = P(s, 22.0 + 1.4)
        box(BLUE, q2.x, q2.y, 2.1, 9.4, 3.0, 0.12, ang)
        for e in (-1, 1):
            q3 = P(s + e * 4.5, 22.0)
            box(STEEL, q3.x, q3.y, 0.0, 0.08, 0.08, 2.2, ang)
            q3 = P(s + e * 4.5, 24.8)
            box(STEEL, q3.x, q3.y, 0.0, 0.08, 0.08, 2.2, ang)
    return finish("tesco_extra", cam=(-1.0, -0.45, 0.32), lens=40, zoom=0.5)


def fuel():
    ring = [L(p, FX, FZ) for p in FUEL]
    lo = Vector((min(p.x for p in ring), min(p.y for p in ring)))
    hi = Vector((max(p.x for p in ring), max(p.y for p in ring)))
    # the mapped roof outline is a rotated rectangle: take its long axis from the two longest edges
    edges = sorted(((ring[i], ring[(i + 1) % len(ring)]) for i in range(len(ring))), key=lambda e: -(e[1] - e[0]).length)
    a, b = edges[0]
    u = (b - a).normalized()
    ang = math.atan2(u.y, u.x)
    c = (lo + hi) * 0.5
    H = 4.9
    prism("#f3f3f1", [tuple(p) for p in ring], H, H + 0.9)
    # blue band round the canopy edge
    n = len(ring)
    for i in range(n):
        p, q = ring[i], ring[(i + 1) % n]
        d = q - p
        if d.length < 1:
            continue
        nr = Vector((d.y, -d.x)).normalized()
        if (p + q - 2 * c).dot(nr) < 0:
            nr = -nr
        m = (p + q) * 0.5 + nr * 0.04
        box(BLUE, m.x, m.y, H + 0.25, d.length, 0.06, 0.35, math.atan2(d.y, d.x))
    # columns and pump islands in two rows of two
    v = Vector((-u.y, u.x))
    for i in (-1, 1):
        for j in (-1, 1):
            p = L((3527.0, 2529.0), FX, FZ) + u * (i * 4.0) + v * (j * 3.6)
            box("#c8ccd0", p.x, p.y, 0.0, 4.6, 1.2, 0.2, ang)
            cyl("#e9eaec", p.x - u.x * 1.8, p.y - u.y * 1.8, 0.0, H, 0.18, 10)
            for e in (-1, 1):
                q = p + u * (e * 0.9)
                box("#e8e8e6", q.x, q.y, 0.2, 0.6, 0.5, 1.8, ang)
                box(BLUE, q.x, q.y, 1.2, 0.62, 0.52, 0.5, ang)
    # TESCO lettering on the two long fascias
    for sgn in (-1, 1):
        q = c + v * sgn * 5.7
        text("TESCO", q.x, q.y, H + 0.12, 0.62, RED, ang + (0 if sgn < 0 else math.pi), 0.0, 0.05)
    # the shop is its own mapped building beside the canopy (built by the game), so only the price sign here
    s = L((3540.5, 2548.0), FX, FZ)
    box("#f0f0ee", s.x, s.y, 0.0, 0.35, 1.4, 5.0, ang)
    box(BLUE, s.x, s.y, 3.3, 0.4, 1.5, 1.6, ang)
    return finish("tesco_fuel", cam=(-1.0, -0.8, 0.45), lens=40, zoom=0.7)


if __name__ == "__main__":
    out = []
    for fn in (store, fuel):
        try:
            reset()
            out.append(fn())
        except Exception:
            out.append("%s FAILED\n%s" % (fn.__name__, traceback.format_exc()))
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
