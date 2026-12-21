# Grain Tower, off the Isle of Grain: the oval granite gun tower of 1855 standing on the mudflats at the
# mouth of the Medway, its top encased by the Second World War works in grey concrete (a gun house / crew
# block over the west half of the roof, a tall square director tower with a steel zig-zag stair, a low gun
# emplacement and a concrete parapet), the two-storey brick barrack block on braced concrete legs that abuts
# it on the west-north-west, and the concrete landing stage on legs on the north-east. Built on the mapped
# OpenStreetMap outline (tile t_13_-7, `_g` -60, `_hw` 153, `_hr` 233) for Medway Drive.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_grain_tower.py
# (log: tools/blender/grain_tower.log)
# Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0 (x east, y north).
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, finish, reset

LOG = os.path.join(kit.HERE, "grain_tower.log")

OX, OZ, Y0 = 13973.2, -6798.4, -6.0
CAM = tuple(float(c) for c in os.environ.get("GT_CAM", "-1.0,-1.15,0.55").split(","))

GRAN, CONC, BRICK, LEGS = "ch_greystone", "ch_conc", "ch_brick_old", "ch_conc_dk"   # legs: tide-stained
WET, RUST, STEEL, DARK, DOOR = "#5d5c50", "#7a4a2e", "#4f3e33", "#1c1c1c", "#3d2f27"

RX, RY = 10.2, 9.8          # the granite drum (oval) in plan
TOP_DRUM = 12.4
ROOF = 13.3                 # concrete roof slab over the drum


def _mk(key, verts, faces):
    bm = bmesh.new()
    vs = [bm.verts.new(v) for v in verts]
    for f in faces:
        bm.faces.new([vs[i] for i in f])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return kit._obj("part", bm, key)


def oval(key, rx0, ry0, z0, z1, rx1=None, ry1=None, n=44):
    """Upright oval frustum about the origin."""
    rx1 = rx0 if rx1 is None else rx1
    ry1 = ry0 if ry1 is None else ry1
    v = []
    for rx, ry, z in ((rx0, ry0, z0), (rx1, ry1, z1)):
        for i in range(n):
            a = 2 * math.pi * i / n
            v.append((rx * math.cos(a), ry * math.sin(a), z))
    f = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    for i in range(n):
        j = (i + 1) % n
        f.append((i, j, n + j, n + i))
    return _mk(key, v, f)


def oring(key, rx, ry, t, z0, z1, a0, a1, n=36):
    """Part of an oval wall `t` thick (outer face on the oval rx, ry), from angle a0 to a1 (radians)."""
    v = []
    for i in range(n + 1):
        a = a0 + (a1 - a0) * i / n
        c, s = math.cos(a), math.sin(a)
        for r0, r1 in ((rx, ry), (rx - t, ry - t)):
            for z in (z0, z1):
                v.append((r0 * c, r1 * s, z))
    f = []
    for i in range(n):
        b, m = i * 4, (i + 1) * 4      # per step: outer-bottom, outer-top, inner-bottom, inner-top
        f += [(b, m, m + 1, b + 1), (b + 2, b + 3, m + 3, m + 2), (b + 1, m + 1, m + 3, b + 3), (b, b + 2, m + 2, m)]
    e = n * 4
    f += [(0, 1, 3, 2), (e, e + 2, e + 3, e + 1)]
    return _mk(key, v, f)


def on_oval(ang, out=0.0):
    """Point on the drum's surface at polar angle `ang` (pushed `out` along the normal) and the normal angle."""
    c, s = math.cos(ang), math.sin(ang)
    p = Vector((RX * c, RY * s))
    nrm = Vector((c / RX, s / RY)).normalized()
    p = p + nrm * out
    return p.x, p.y, math.atan2(nrm.y, nrm.x)


def plate(key, px, py, nang, z0, w, h, o0, o1):
    """Flat piece on a wall plane through (px, py) with outward normal angle `nang`: w wide, h high, standing
    from o0 to o1 metres out of the plane."""
    nx, ny = math.cos(nang), math.sin(nang)
    o = (o0 + o1) * 0.5
    return box(key, px + nx * o, py + ny * o, z0, w, o1 - o0, h, rot=nang - math.pi / 2)


def opening(px, py, nang, z0, w, h, lintel=CONC, sill=True, glaze=DARK):
    """Dark window / door opening just proud of a wall, with a concrete lintel (and sill)."""
    plate(glaze, px, py, nang, z0, w, h, 0.0, 0.04)
    if lintel:
        plate(lintel, px, py, nang, z0 + h, w + 0.3, 0.22, 0.0, 0.08)
        if sill:
            plate(lintel, px, py, nang, z0 - 0.1, w + 0.2, 0.1, 0.0, 0.1)


def local_frame(build_fn, cx, cy, ang):
    """Run build_fn (which models in its own local frame), then turn and move what it made."""
    before = set(bpy.context.scene.objects)
    build_fn()
    m = Matrix.Translation((cx, cy, 0.0)) @ Matrix.Rotation(ang, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob not in before and ob.type == "MESH":
            ob.data.transform(m)


def near(a, b, tol):
    d = (a - b + math.pi) % (2 * math.pi) - math.pi
    return abs(d) < tol


BLOCK_C, BLOCK_ANG = (-12.4, 7.7), math.radians(55.6)     # barrack block: 12.3 x 9.2, long side faces the tower
BLOCK_DIR = math.atan2(0.565, -0.825)                     # tower centre -> block, about 146 degrees
STAGE_C, STAGE_ANG = (10.4, 4.35), math.atan2(-0.91, 0.41)  # NE landing stage: 7.8 x 3.6
STAGE_DIR = math.atan2(4.35, 10.4)


def tower():
    # granite drum on a battered, weed-stained base
    oval(WET, RX + 0.7, RY + 0.7, -1.0, 0.9, RX + 0.45, RY + 0.45)
    oval(GRAN, RX + 0.45, RY + 0.45, 0.9, 2.2, RX + 0.12, RY + 0.12)
    oval(GRAN, RX, RY, 2.2, TOP_DRUM)
    oval(RUST, RX + 0.07, RY + 0.07, 2.6, 2.85)                              # rusted iron band (mooring rail)
    oval(GRAN, RX + 0.3, RY + 0.3, TOP_DRUM, TOP_DRUM + 0.5)                 # granite cornice
    oval(CONC, RX + 0.18, RY + 0.18, TOP_DRUM + 0.5, ROOF)                   # WW2 concrete roof slab
    # concrete parapet round the roof, open where the barrack block butts against the drum
    oring(CONC, RX + 0.1, RY + 0.1, 0.45, ROOF, ROOF + 1.1, BLOCK_DIR + 0.42, BLOCK_DIR + 2 * math.pi - 0.42, n=40)
    # openings in the drum: embrasure slits below, windows above; a door to the landing stage
    for i in range(12):
        a = math.radians(15 + i * 30)
        if near(a, BLOCK_DIR, 0.55):
            continue
        x, y, na = on_oval(a, 0.01)
        if not near(a, STAGE_DIR, 0.3):
            opening(x, y, na, 4.6, 0.45, 1.3, lintel=GRAN, sill=False)
        opening(x, y, na, 8.4, 0.9, 1.4, lintel=GRAN)
    x, y, na = on_oval(STAGE_DIR, 0.01)
    opening(x, y, na, 5.0, 1.2, 2.2, lintel=CONC, sill=False, glaze=DOOR)
    # rust streaks under the upper windows on the weather side
    for a in (-1.4, -0.9, -0.35, 0.35):
        x, y, na = on_oval(a, 0.0)
        plate(RUST, x, y, na, 6.0, 0.18, 2.3, 0.0, 0.025)


def roof_works():
    z = ROOF
    # gun house / crew block over the west half (two storeys of concrete)
    box(CONC, -3.0, 0.4, z, 8.0, 9.4, 4.7)
    box(CONC, -3.0, 0.4, z + 4.7, 8.4, 9.8, 0.3)
    for i, xx in enumerate((-5.6, -3.0, -0.4)):
        opening(xx, 0.4 - 4.7, -math.pi / 2, z + 1.0, 1.1, 1.2)          # south face
        opening(xx, 0.4 + 4.7, math.pi / 2, z + 1.0, 1.1, 1.2)           # north face
        opening(xx, 0.4 - 4.7, -math.pi / 2, z + 3.2, 0.9, 0.8)
    for yy in (-2.2, 0.4, 3.0):
        opening(-7.0, yy, math.pi, z + 3.2, 0.9, 0.8)                    # west face (upper storey)
    opening(-7.0, -1.0, math.pi, z + 0.0, 1.1, 2.1, lintel=None, glaze=DOOR)
    box(CONC, -5.0, 2.2, z + 5.0, 1.0, 1.0, 0.7)                         # roof vent
    # square director tower with the observation cabin on top
    tx, ty, ts = 2.6, -0.4, 4.2
    box(CONC, tx, ty, z, ts, ts, 7.0)
    box(CONC, tx, ty, z + 7.0, ts + 0.6, ts + 0.6, 0.25)                 # cabin floor slab
    box(CONC, tx, ty, z + 7.25, ts + 0.3, ts + 0.3, 2.25)                # cabin
    box(CONC, tx, ty, z + 9.5, ts + 1.4, ts + 1.4, 0.5)                  # roof slab (top 23.3)
    for na, px, py in ((0.0, tx + (ts + 0.3) / 2, ty), (math.pi / 2, tx, ty + (ts + 0.3) / 2),
                       (-math.pi / 2, tx, ty - (ts + 0.3) / 2), (math.pi, tx - (ts + 0.3) / 2, ty)):
        plate(DARK, px, py, na, z + 8.0, ts - 0.6, 0.9, 0.0, 0.04)        # observation slit band
    for zz in (z + 1.6, z + 4.3):
        opening(tx, ty - ts / 2, -math.pi / 2, zz, 0.7, 1.0)
        opening(tx - ts / 2, ty, math.pi, zz, 0.7, 1.0)
    for zz in (z + 0.0, z + 1.75 * 2, z + 7.25):
        opening(tx + ts / 2 + (0.15 if zz > z + 7 else 0.0), ty - 1.3, 0.0, zz, 0.9, 2.0, lintel=None, glaze=DOOR)
    # steel zig-zag stair up the east face: four flights with landings
    x0, x1 = tx + ts / 2 + 0.05, tx + ts / 2 + 1.05
    xm = (x0 + x1) / 2
    ya, yb = ty - 1.0, ty + 1.6               # flight ends
    step = 1.75
    for k in range(4):
        zl, zh = z + k * step, z + (k + 1) * step
        y_lo, y_hi = (ya, yb) if k % 2 == 0 else (yb, ya)
        for xx in (x0 + 0.04, x1 - 0.04):
            beam(STEEL, (xx, y_lo, zl), (xx, y_hi, zh), 0.06, 0.22)
        for i in range(6):
            t = (i + 0.5) / 6
            box(STEEL, xm, y_lo + (y_hi - y_lo) * t, zl + (zh - zl) * t - 0.03, 0.95, 0.24, 0.05)
        beam(RUST, (x1, y_lo, zl + 0.95), (x1, y_hi, zh + 0.95), 0.04)     # outer handrail
        # landing at the top of the flight
        ly = y_hi + (0.45 if y_hi == yb else -0.45)
        box(STEEL, xm, ly, zh - 0.08, 1.0, 0.9, 0.08)
        box(RUST, x1, ly, zh, 0.05, 0.05, 0.95)
        beam(RUST, (x1, ly - 0.45, zh + 0.95), (x1, ly + 0.45, zh + 0.95), 0.04)
    for yy in (ya - 0.9, yb + 0.9):
        box(RUST, x1, yy, z, 0.07, 0.07, 4 * step + 1.0)                 # stair posts
    # low gun emplacement on the south-east, with steps up onto it
    box(CONC, 4.6, -5.0, z, 4.0, 3.2, 2.4)
    box(CONC, 4.6, -5.0, z + 2.4, 4.4, 3.6, 0.25)
    opening(6.6, -5.0, 0.0, z + 0.7, 1.6, 0.7, sill=False)
    opening(4.6, -6.6, -math.pi / 2, z + 0.7, 1.6, 0.7, sill=False)
    for i in range(5):
        box(CONC, 1.7, -5.6 + 0.0, z + i * 0.45, 1.8 - i * 0.36, 1.6, 0.45)   # steps against its west side
    # rail posts along the parapet on the seaward side
    for i in range(9):
        a = math.radians(-120 + i * 26)
        x, y, na = on_oval(a, -0.25)
        box(RUST, x, y, z + 1.1, 0.06, 0.06, 0.9)


def barrack_block():
    """Local frame: x along the 12.3 m length, y across (-y faces the tower)."""
    L, W = 12.3, 9.2
    hx, hy = L / 2, W / 2
    fl, wt = 8.2, 14.7
    legs_x = (-5.6, -1.9, 1.9, 5.6)
    for lx in legs_x:
        for ly in (-hy + 0.6, hy - 0.6):
            box(LEGS, lx, ly, -1.0, 0.5, 0.5, fl + 1.0)
        beam(LEGS, (lx, -hy + 0.6, 4.0), (lx, hy - 0.6, 4.0), 0.3)
    for ly in (-hy + 0.6, hy - 0.6):
        beam(LEGS, (legs_x[0], ly, 4.0), (legs_x[-1], ly, 4.0), 0.3)
        for i in range(3):
            xa, xb = legs_x[i] + 0.25, legs_x[i + 1] - 0.25
            for za, zb in ((0.2, 3.85), (4.15, fl - 0.1)):
                beam(LEGS, (xa, ly, za), (xb, ly, zb), 0.22)
                beam(LEGS, (xa, ly, zb), (xb, ly, za), 0.22)
    box(CONC, 0, 0, fl, L + 0.4, W + 0.4, 0.4)                            # floor slab
    box(BRICK, 0, 0, fl + 0.4, L, W, wt - fl - 0.4)                       # two storeys of brick
    box(CONC, 0, 0, fl + 3.3, L + 0.1, W + 0.1, 0.22)                     # first-floor band
    box(CONC, 0, 0, wt, L + 0.4, W + 0.4, 0.3)                            # roof slab
    for sx, sy, cx, cy in ((L + 0.4, 0.2, 0, hy + 0.1), (L + 0.4, 0.2, 0, -hy - 0.1),
                           (0.2, W + 0.4, hx + 0.1, 0), (0.2, W + 0.4, -hx - 0.1, 0)):
        box(CONC, cx, cy, wt + 0.3, sx, sy, 0.3)                          # roof upstand (top 15.3)
    box(CONC, 2.5, 1.0, wt + 0.3, 1.2, 1.2, 0.8)                         # water tank / vent
    # windows: four a floor on the outer long face, two on the tower face, two on each end
    for zz in (fl + 1.3, fl + 4.3):
        for xx in (-4.5, -1.5, 1.5, 4.5):
            opening(xx, hy, math.pi / 2, zz, 1.0, 1.3)
        for xx in (-4.6, 4.6):
            opening(xx, -hy, -math.pi / 2, zz, 1.0, 1.3)
        for yy in (-2.2, 2.2):
            opening(hx, yy, 0.0, zz, 1.0, 1.3)
            if not (zz < fl + 2 and yy < 0):
                opening(-hx, yy, math.pi, zz, 1.0, 1.3)
    # door in the south-west end with a steel landing and a ladder down to the mud
    opening(-hx, -2.2, math.pi, fl + 0.4, 1.0, 2.1, sill=False, glaze=DOOR)
    box(STEEL, -hx - 0.8, -1.7, fl + 0.32, 1.2, 2.6, 0.08)               # landing, wide enough to meet the ladder
    for yy in (-2.9, -1.5):
        box(RUST, -hx - 1.35, yy, fl + 0.4, 0.05, 0.05, 1.0)
    beam(RUST, (-hx - 1.35, -2.95, fl + 1.4), (-hx - 1.35, -1.45, fl + 1.4), 0.04)
    for yy in (-0.95, -0.45):
        box(RUST, -hx - 0.4, yy, -1.0, 0.06, 0.06, fl + 1.4)              # ladder rails
    for i in range(10):
        beam(RUST, (-hx - 0.4, -0.95, 0.3 + i * 0.8), (-hx - 0.4, -0.45, 0.3 + i * 0.8), 0.025)
    # drainpipe
    box("#3a3a3a", hx - 0.3, hy + 0.06, fl + 0.4, 0.1, 0.1, wt - fl - 0.4)


def landing_stage():
    """Local frame: x along the 7.8 m length (-x end toward the north), y across."""
    L, W, d = 7.8, 3.6, 4.6
    for lx in (-3.4, 0.0, 3.4):
        for ly in (-1.4, 1.4):
            box(LEGS, lx, ly, -1.0, 0.45, 0.45, d + 1.0)
    for ly in (-1.4, 1.4):
        beam(LEGS, (-3.4, ly, 2.2), (3.4, ly, 2.2), 0.28)
    box(CONC, 0, 0, d, L, W, 0.4)                                        # deck
    for ly in (-W / 2 + 0.12, W / 2 - 0.12):
        box(CONC, 0, ly, d + 0.4, L, 0.24, 1.0)                           # low parapets
    box(CONC, L / 2 - 0.12, 0.5, d + 0.4, 0.24, W - 1.0, 1.0)
    # ladder down the outer end
    for ly in (-1.45, -0.95):
        box(RUST, L / 2 + 0.25, ly, -1.0, 0.06, 0.06, d + 2.3)
    for i in range(7):
        beam(RUST, (L / 2 + 0.25, -1.45, 0.2 + i * 0.75), (L / 2 + 0.25, -0.95, 0.2 + i * 0.75), 0.025)


def build():
    reset()
    tower()
    roof_works()
    local_frame(barrack_block, BLOCK_C[0], BLOCK_C[1], BLOCK_ANG)
    local_frame(landing_stage, STAGE_C[0], STAGE_C[1], STAGE_ANG)
    return finish("grain_tower", cam=CAM, lens=45, zoom=0.92)


if __name__ == "__main__":
    out = []
    try:
        out.append(build())
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
