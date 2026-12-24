# Medway Drive car bodies, set g: better bus and suv (docs/CAR_BODIES_g.md). Replaces the two built by car_build2.py.
#
# Run headless (log tools/blender/car_build_g.log, ending "DONE"):
#   blender-launcher.exe --background --python <abs>/tools/blender/car_build_g.py [-- key ... [quick] [sheet]]
# "quick": no AO bake, no export. "sheet": only the contact sheet previews/car_set_g.png.
#
# The shell comes from the same generator; lamps, screens, the back of the window band, grille and vents are then
# cut into it along free outlines (car_common_g.CarG.cut), so they can slant and wrap round the corners.
# Small helpers and the bus saloon are taken unchanged from car_build2.py, run against this set's car_common_g.
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_common_g as C
import car_build as B1
import car_build2 as B2
import char_render as RND
from car_common_g import log, grow, round_poly, rrect, ellipse

B2.C, B2.log = C, C.log
Prof, xmid, between = B2.Prof, B2.xmid, B2.between
OLD = os.path.join(os.environ.get("TEMP", ""), "claude", "s", "333597865346", "scratchpad", "car_backup_g")
KEYS = ["bus", "suv"]


# ============================================================================================ helpers

def hook(poly, i0, i1, a, b):
    """The strip that runs inside the outline `poly` along its corners i0..i1, between a and b in from the edge."""
    A, B = grow(poly, -a), grow(poly, -b)
    n = len(poly)
    ids = [k % n for k in range(i0, i1 + 1)]
    return [A[k] for k in ids] + [B[k] for k in reversed(ids)]


def lit(car, view, poly, mat, node, up, **kw):
    """A lens standing `up` out of the floor of a pocket already cut there."""
    car.cut(view, poly, -up, mat, mat, floor_node=node, **kw)


def lamp_round(car, view, u, v, r, depth, mat, node, rim="chrome", **kw):
    """A round lamp: domed lens in a bright rim; on LOD1 a flat spot."""
    if car.lod == 0:
        car.bulb(view, u, v, r, depth, mat, node, bulge=r * 0.45, segs=14, rim=rim, rimw=r * 0.22, **kw)
    elif car.lod == 1:
        car.cut(view, ellipse(u, v, r * 1.1, r * 1.1, 6), 0.0, mat, None, floor_node=node)


# ============================================================================================ bus

BUS_DOOR = B2.BUS_DOOR
BUS_PILLARS = B2.BUS_PILLARS
BUS_BAND0, BUS_CAB1 = -5.0, 4.80


def spec_bus():
    sp = B2.spec_bus()
    top = sp["top"]
    pf = Prof(top)
    F = {y: pf.f(y) for y in (0.625, 0.85, 1.10, 1.22, 1.6, 2.0, 2.46, 2.80)}
    R = {y: pf.r(y) for y in (0.64, 0.95, 1.35, 1.95, 2.62, 2.80)}
    BODY, SK, CR, BLK = ("Body", "bus_body", "body"), ("Body", "bus_skirt", "body"), ("Body", "bus_cream", "body"), ("Body", "trim_black", "body")

    def classify(car, zm, kind, low, sx):
        L0 = car.lod == 0
        if kind in ("floor", "floorside"):
            return BLK
        if kind in ("top", "toprail"):
            xm = xmid(car, low)
            if zm > F[2.80]:
                if zm > F[1.22]:
                    return BODY
                return CR if xm > 0.94 else BLK
            return CR if kind == "toprail" and zm > BUS_DOOR[2] else BODY      # (turquoise dome, cream only on the pillars)
        if zm > BUS_DOOR[2]:
            return CR if kind in ("glass", "rail") else BODY
        if zm < R[2.80] + 0.02:
            return SK if kind == "rocker" or (kind == "side" and low in ("s0", "s1")) else BODY
        if sx > 0 and BUS_DOOR[0] < zm < BUS_DOOR[2] and kind != "rail":
            front = zm > BUS_DOOR[1]
            n = "Door_FL" if front else "Door_FL2"
            z0, z1 = (BUS_DOOR[1], BUS_DOOR[2]) if front else (BUS_DOOR[0], BUS_DOOR[1])
            f0, f1 = (0.035, 0.05) if front else (0.05, 0.035)
            if L0 and (zm < z0 + f0 or zm > z1 - f1 or low in ("s0", "s4")):
                return (n, "trim_black", n)
            if not L0 and low == "s0":
                return (n, "trim_black", n)
            return (n, "glass", n + ":glass")
        if kind == "rocker" or (kind == "side" and low in ("s0", "s1")):
            return SK
        if kind == "glass":
            z1 = BUS_PILLARS[0] - 0.03 if sx > 0 else BUS_CAB1
            if BUS_BAND0 < zm < z1:
                if zm < BUS_PILLARS[-1] + 0.03 or (L0 and any(abs(zm - p) < 0.03 for p in BUS_PILLARS)):
                    return BLK          # (the last pane is cut into the black end of the band)
                return ("Glass", "glass", "glass:q")
            if sx > 0 and BUS_PILLARS[0] - 0.03 <= zm < BUS_DOOR[0]:
                return BLK
        return BODY

    def extra(L):
        out = list(F.values()) + list(R.values()) + [BUS_BAND0, BUS_CAB1, 4.45, BUS_PILLARS[-1] + 0.03]
        if L == 0:
            out += [p + d for p in BUS_PILLARS for d in (-0.03, 0.03)]
        return out

    sp.update(classify=classify, extra_z=extra, recess=None, F=F, R=R, sg_rear=BUS_BAND0)
    return sp


def sym(half):
    """A closed outline symmetrical about the centre line from its +x half, listed from the foot to the head."""
    return list(half) + [(-p[0],) + tuple(p[1:]) for p in reversed(half) if abs(p[0]) > 1e-6]


def sash(body):
    """The cream sash (car_build2.bus_sash). Its outline has corners, so the faces are first cut along each of its
    straight sides, which keeps the edges true on the big faces of LOD1 and LOD2."""
    zc = lambda p: 3.30 - 0.55 * (float(p[1]) - 0.75)
    for fn in (lambda p: p[1] - 0.755, lambda p: p[1] - 2.9, lambda p: zc(p) - p[2], lambda p: zc(p) - 0.9 - p[2],
               lambda p: 2.1175 - p[2], lambda p: 1.2175 - p[2]):
        body.split(fn, "bus_body", mats=("bus_body",))
    body.split(B2.bus_sash, "bus_cream", mats=("bus_body",))


def details_bus(car):
    g, L = car.g, car.lod
    body = car.part("Body")
    sash(body)
    if L == 2:          # the coarse rows run the band right up to the roof edge: paint its top back
        car.cut("side", [(-5.3, 2.5), (4.45, 2.5), (4.45, 2.96), (-5.3, 2.96)], 0, "bus_body", None, allow=("glass",), floor_node="Body")
        car.cut("side", [(4.45, 2.5), (4.85, 2.5), (4.85, 2.96), (4.45, 2.96)], 0, "bus_body", None, allow=("glass",), floor_node="Body")
        sash(body)
    # ---- the front: black screen surround dipping in the middle, cream pillars sweeping in over the lamps
    car.cut("front", [(0.62, 1.10), (0.80, 1.18), (0.95, 1.27), (1.04, 1.34), (1.12, 1.62), (1.145, 2.1), (1.135, 2.5), (1.09, 2.70), (0.98, 2.84), (1.02, 2.96), (1.30, 2.96), (1.30, 1.02), (1.0, 0.98), (0.82, 0.93)],
            0, "bus_cream", None)
    car.cut("front", sym([(0, 0.99), (0.35, 1.0), (0.66, 1.06), (0.92, 1.19), (1.04, 1.34), (0.9, 1.4), (0, 1.4)]), 0, "trim_black", None, both=False)
    # the navy panel low in the middle of the bumper, with the intake over the plate
    car.cut("front", sym([(0, 0.36), (0.60, 0.36), (0.78, 0.60), (0, 0.60)]), 0, "bus_skirt", None, both=False)
    car.cut("rear", sym([(0, 0.30), (0.66, 0.30), (0.80, 0.60), (0, 0.60)]), 0, "bus_skirt", None, both=False)
    # the screen, the blank display over it
    if L < 2:
        car.cut("front", round_poly(sym([(0, 2.49), (0.95, 2.47), (0.95, 2.73), (0, 2.75)]), 0.03, car.rn(3)), 0.01, "display", both=False)
    scr = sym([(0, 1.20, 0), (0.6, 1.24, 0), (0.93, 1.35, 0.1), (1.05, 1.62, 0.1), (1.09, 2.05, 0), (1.09, 2.43, 0.07), (0, 2.45, 0)])
    car.glaze("front", round_poly(scr, 0, car.rn(4)), "Glass", both=False)
    # the back end of the window band is cut off on the slant (before the lamps: it repaints what it covers)
    car.cut("side", [(-5.2, 1.25), (-5.2, 2.08), (-5.0, 1.94), (-4.12, 1.33), (-4.0, 1.25)], 0, "bus_body", None)
    # ---- headlamps: a slanted cluster from a low inner point up and round the corner
    V = 32
    hl = car.anchors(V, [("f", 0.56, 0.775), ("f", 0.80, 0.735), ("f", 1.10, 0.80), ("s", 5.00, 0.90), ("s", 4.945, 1.20), ("s", 5.07, 1.13), ("f", 1.05, 1.03), ("f", 0.80, 0.90)])
    hl = [np.array(p[:2]) for p in hl]
    car.cut(V, hl, 0.035, "trim_black", "trim_black")
    if L < 2:
        lit(car, V, hook(hl, 4, 9, 0.010, 0.036), "light_head", "Lights_Head", 0.018)          # over the top, round the point
        lit(car, V, hook(hl, 2, 4, 0.012, 0.034), "light_ind", "Lights_Indicator", 0.016)      # amber on the wing
        for p, r in ((("f", 0.79, 0.815), 0.036), (("f", 0.925, 0.868), 0.046), (("f", 1.055, 0.915), 0.050)):
            q = car.anchors(V, [p])[0]
            lamp_round(car, V, q[0], q[1], r, 0.03, "light_head", "Lights_Head")
    else:
        car.cut(V, grow(hl, -0.025), 0, "light_head", None)
    # fog lamps low in the corners
    if L == 0:
        car.cut("front", ellipse(0.98, 0.50, 0.062, 0.062, 14), 0.02, "trim_black")
    lamp_round(car, "front", 0.98, 0.50, 0.040, 0.018, "light_head", "Lights_Head")
    # ---- the back: window in a black surround, two vent slots, tall slanted lamps round the corners
    rw = [(0, 1.93, 0), (0.80, 1.93, 0.08), (0.97, 2.14, 0.1), (1.01, 2.64, 0.1), (0, 2.68, 0)]
    big = [(0, 1.87, 0), (0.83, 1.87, 0.08), (1.03, 2.12, 0.1), (1.075, 2.70, 0.1), (0, 2.74, 0)]
    car.cut("rear", round_poly(sym(big), 0, car.rn(4)), 0, "trim_black", None, both=False)
    car.glaze("rear", round_poly(sym(rw), 0, car.rn(4)), "Glass", both=False)
    if L < 2:
        car.cut("rear", [(0.10, 1.69), (0.62, 1.69), (0.80, 1.76), (0.74, 1.62), (0.60, 1.58), (0.10, 1.62)], 0.03, "trim_black")
        car.bar("rear", (0.12, 1.655), (0.68, 1.655), 0.012, 0.016, 0.018, "bus_body")
    W = 148
    tl = car.anchors(W, [("r", 1.13, 1.66), ("s", -5.065, 1.58), ("s", -5.015, 1.05), ("r", 1.13, 0.80), ("r", 0.84, 0.74),
                         ("r", 0.88, 0.84), ("r", 1.00, 0.98), ("r", 1.035, 1.20)])
    tl = [np.array(p[:2]) for p in tl]
    car.cut(W, tl, 0.028, "trim_black", "trim_black")
    if L < 2:
        lit(car, W, hook(tl, 0, 5, 0.008, 0.058), "light_tail", "Lights_Tail", 0.02)
        ins = lambda pts: [np.array(p[:2]) for p in car.anchors(W, pts)]
        lit(car, W, ins([("r", 1.055, 1.10), ("r", 1.14, 1.10), ("r", 1.15, 1.30), ("r", 1.075, 1.36)]), "light_ind", "Lights_Indicator", 0.012)
        lit(car, W, ins([("r", 1.03, 0.92), ("r", 1.12, 0.92), ("r", 1.135, 1.07), ("r", 1.05, 1.07)]), "light_rev", "Lights_Reverse", 0.012)
    else:
        car.cut(W, grow(tl, -0.01), 0, "light_tail", None)
    # ---- the last pane of the window band, following the slant
    z1 = BUS_PILLARS[-1] - 0.03
    car.glaze("side", round_poly([(z1, 1.375, 0.02), (-3.86, 1.375, 0.05), (-4.76, 2.0, 0.06), (-4.76, 2.47, 0.04), (z1, 2.47, 0.02)], 0, car.rn(3)), "Glass")
    # ---- roof pod with its dark vents, two hatches
    B2.prism(body, [(1.15, 2.99), (0.93, 3.19), (-1.58, 3.19), (-1.8, 2.99)], -0.82, 0.82, "bus_cream")
    for zc in (3.7, -3.5):
        body.box((0, 3.04, zc), (0.72, 0.05, 0.72), "bus_cream", skip=((1, -1),))
    car.plates(0.50, 0.52)
    if L == 2:
        return
    for sx in (1, -1):
        a, b = np.array([sx * 1.2, 2.72, 5.02]), np.array([sx * 1.47, 2.62, 5.3])
        c = b + np.array([0, -0.25, 0])
        body.beam(a, b, 0.03, 0.03, "trim_black")
        body.beam(b, c, 0.03, 0.03, "trim_black")
        body.box(c + np.array([0, -0.17, 0]), (0.16, 0.36, 0.07), "trim_black", mats={(2, -1): "chrome"})
    if L:
        return
    for sx in (1, -1):
        for z0 in (0.80, 0.30):
            body.box((sx * 0.42, 3.192, z0 - 0.2), (0.62, 0.012, 0.36), "trim_black", skip=((1, -1),))
    for x0, x1 in ((-0.12, -0.86), (0.68, -0.06)):
        a, b = car.proj("front", x0, 1.14), car.proj("front", x1, 1.31)      # (mounts on the black: their baked shade would show mirrored on the cream)
        body.beam(a[0] + a[1] * 0.03, b[0] + b[1] * 0.025, 0.025, 0.02, "rubber", a[1])
        body.box(a[0] + a[1] * 0.02, (0.06, 0.05, 0.05), "trim_black")
    car.rect("Body", "trim_black", "side", -4.55, 1.0, 0.62, 0.42, n=2, m=1, off=0.004, wall=True)
    for k in range(6):
        car.rect("Body", "bus_body", "side", -4.55, 0.83 + 0.068 * k, 0.58, 0.03, n=1, m=1, off=0.012)
    for a, b in ((-5.1, -3.25), (-1.95, 2.15)):
        car.side_strip("pole", 0.765, 0.022, a, b, off=0.004, n_per_m=1)
    ps = [BUS_CAB1] + BUS_PILLARS + [-4.79]
    for sx in (1, -1):
        for a, b in zip(ps[:-1], ps[1:]):
            if (sx > 0 and a > BUS_PILLARS[0]) or (a - b) < 1.2 or a > 3.0:
                continue
            body.beam((sx * 1.262, 2.12, a - 0.03), (sx * 1.262, 2.12, b + 0.03), 0.02, 0.035, "trim_black")
    B2.mudflaps(car)
    B2.bus_interior(car)
    car.exhaust(r=0.045, y=0.36)


# ============================================================================================ suv

BAR_F, BAR_R = 0.032, 0.030       # how far the bumper bars stand out from the body


def spec_suv():
    sp = B2.spec_suv()
    # the nose and tail are set back at the corners and bowed further forward / back on the centre line: rounder in plan,
    # same overall length (the wrapped bumper bars take the last 2 cm)
    top = [(2.105, 0.42), (2.092, 0.635, 0), (2.082, 0.665, 0.01), (2.056, 0.90, 0.02), (2.027, 0.985, 0.03), (1.965, 1.045, 0.05),
           (1.04, 1.135, 0.1), (0.22, 1.615, 0.22), (-0.7, 1.68, 0.5), (-1.74, 1.635, 0.2), (-2.07, 1.17, 0.07),
           (-2.135, 1.06, 0.03), (-2.146, 0.74, 0), (-2.152, 0.70, 0), (-2.156, 0.50)]
    pf = Prof(top)
    Z = dict(n0=pf.f(0.70), n1=pf.f(0.80), n2=pf.f(0.95), tl0=pf.r(1.065), tl1=pf.r(1.16), tl2=pf.r(1.50))

    def classify(car, zm, kind, low, sx):
        c = car.classify0(zm, kind, low, sx)
        topk = kind in ("top", "toprail")
        if zm < Z["tl2"] and ((topk and xmid(car, low) > 0.86) or kind == "rail"):
            if between(zm, Z["tl0"], Z["tl2"]):
                return ("Lights_Tail", "light_tail", "rec_tail") if zm > Z["tl1"] else ("Lights_Indicator", "light_ind", "rec_tind")
            if c[0] == "Boot":
                return ("Body", "paint", "body")
        if kind in ("floor", "floorside") and c[1] == "paint":
            if kind == "floor" and xmid(car, low) < 0.6 and zm > 0:
                return (c[0], "steel", c[2])
            return (c[0], "trim_black", c[2])
        if car.zr_b - 1e-6 < zm < car.zf_b + 1e-6 and kind in ("rocker", "side") and low in ("s0", "s1") and c[1] == "paint":
            return (c[0], "trim_black", c[2])
        if car.lod < 2 and kind == "side" and low == "s2" and c[1] == "paint" and car.in_arch(zm):
            return (c[0], "trim_black", c[2])
        return c

    sp.update(top=top, Z=Z, classify=classify,
              bot=[(2.105, 0.42), (2.092, 0.33, 0.03), (1.98, 0.25, 0.05), (-2.02, 0.26, 0.05), (-2.142, 0.36, 0.03), (-2.156, 0.50)],
              taper_f=(1.50, 0.24, 2.6), taper_r=(-1.5, 0.17, 2.6),
              bow=[(2.3, 0.15), (1.9, 0.14), (1.5, 0.08), (1.04, 0.07), (0.2, 0.05), (-0.6, 0.0), (-1.7, -0.03), (-2.05, -0.05), (-2.12, -0.09), (-2.3, -0.09)],
              bon_f=1.94, under=(1.98, -2.02), bow_pow=2.8, bow_x1=0.06, sharp=32, sharp_end=58, ins_fade=(-2.15, -2.05, 1.86, 2.03, 0.2),
              soft_rows=("g1", "g2", "k", "t1", "tb", "ta"),
              extra_z=lambda L: [Z[k] for k in (("n0", "n1", "n2", "tl0", "tl1", "tl2") if L < 2 else ("n0", "n2", "tl0", "tl2"))],
              recess={"rec_tail": (0.006, 0.018, "trim_black", "lampr"), "rec_tind": (0.006, 0.018, "trim_black", "lampr")})
    return sp


def details_suv(car):
    L = car.lod
    body = car.part("Body")
    # the black lower half runs round nose and tail at one height
    body.split(lambda p: min((0.62 if p[2] > 0 else 0.70) - p[1], abs(p[2]) - 1.80), "trim_black")
    P = lambda h, o: [(-0.03, -h), (o * 0.55, -h), (o, -h * 0.6), (o, h * 0.6), (o * 0.45, h), (-0.03, h)]
    car.wrap(0.535, car.zf_b + 0.02, P(0.095, BAR_F), "trim_black", front=True, n=22)
    car.wrap(0.60, car.zr_b - 0.02, P(0.095, BAR_R), "trim_black", front=False, n=22)
    # ---- grille: a plain wide slot with three bars, no bright frame
    gr = round_poly(sym([(0, 0.745), (0.355, 0.745), (0.355, 0.93), (0, 0.935)]), 0.02, car.rn(3))
    car.cut("front", gr, 0.035, "trim_black", both=False)
    car.rim("front", gr, 0.012, 0.005, "trim_black", 0.01, both=False)
    for y in (0.79, 0.84, 0.89):
        car.bar("front", (-0.35, y), (0.35, y), 0.014, 0.022, 0.02, "steel", sides=(1,), n=6)
    # ---- headlamps: from beside the grille round the corner, the lower edge rising onto the wing
    V = 40
    hl = [np.array(p[:2]) for p in car.anchors(V, [("f", 0.425, 0.82), ("f", 0.60, 0.80), ("s", 1.985, 0.855), ("s", 1.86, 0.935), ("s", 1.90, 0.985), ("f", 0.60, 0.95), ("f", 0.415, 0.94)])]
    poly = round_poly([tuple(p) for p in hl], 0.02, car.rn(2))
    kw = dict(nodes=("Body",))
    car.cut(V, poly, 0.03, "trim_black", "trim_black", **kw)
    if L < 2:
        lit(car, V, hook(hl, 3, 6, 0.012, 0.028), "light_head", "Lights_Head", 0.014, **kw)
        lit(car, V, hook(hl, 2, 3, 0.012, 0.034), "light_ind", "Lights_Indicator", 0.014, **kw)
        for p, r in ((("f", 0.485, 0.865), 0.038), (("f", 0.595, 0.86), 0.038)):
            q = car.anchors(V, [p])[0]
            lamp_round(car, V, q[0], q[1], r, 0.024, "light_head", "Lights_Head")
    else:
        car.cut(V, grow(hl, -0.012), 0, "light_head", None, **kw)
        car.cut("rear", [(0.68, 1.09), (0.84, 1.09), (0.80, 1.50), (0.66, 1.50)], 0, "light_tail", None, allow=("glass",))
    # ---- round lamps in the bumper bars: fog and reversing
    lamp_round(car, "front", 0.52, 0.535, 0.036, -BAR_F, "light_head", "Lights_Head", rim="trim_black")
    lamp_round(car, "rear", 0.52, 0.60, 0.034, -BAR_R, "light_rev", "Lights_Reverse", rim="trim_black")
    if L == 0:
        pt = body
        for sx in (1, -1):
            a, b = car.proj("top", sx * 0.6, 0.05), car.proj("top", sx * 0.6, -1.62)
            pa, pb = a[0] + np.array([0, 0.05, 0]), b[0] + np.array([0, 0.05, 0])
            pt.beam(pa, pb, 0.035, 0.028, "steel")
            for t in (0.03, 0.5, 0.97):
                q = pa + (pb - pa) * t
                h = car.proj("top", q[0], q[2])
                pt.beam(h[0] - np.array([0, 0.01, 0]), q, 0.03, 0.09, "trim_black", up=(0, 0, 1))
        zl = car.zones["hdr_r"] - 0.1
        car.part("Boot").box((0, float(car.hi(zl)) + 0.035, zl + float(car.bow(zl)) * 0.6), (1.16, 0.03, 0.2), "paint")
        f = car.proj("top", 0.0, -1.42)
        pt.blob(f[0] + np.array([0, 0.025, 0]), (0.025, 0.05, 0.09), "trim_black", segs=6, rings=3)
        car.rect("Boot", "trim_black", "rear", 0.0, 0.985, 0.62, 0.035, n=4, m=1, off=0.008, both=False, wall=True)
    car.plates(0.535, 0.89, of=BAR_F)
    car.mirrors("paint", y_up=0.05, rad=(0.095, 0.062, 0.05))
    car.handles("paint")
    car.wipers()
    car.exhaust(r=0.034, y=0.31, zt=-2.21)      # (the marker stays where batch 2 put it)
    car.interior()


# ============================================================================================ build, export, preview

SPECS = {"suv": spec_suv, "bus": spec_bus}
DETAILS = {"suv": details_suv, "bus": details_bus}


def build_lod(key, lod):
    car = C.CarG(SPECS[key](), lod)
    car.build_shell()
    DETAILS[key](car)
    car.finish()
    return car


def extent(car):
    V = np.array([p for n, q in car.parts.items() if n != "Exhaust" for p in q.v])
    return "x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f" % (V[:, 0].min(), V[:, 0].max(), V[:, 1].min(), V[:, 1].max(), V[:, 2].min(), V[:, 2].max())


def build(key, quick=False):
    log("== " + key)
    C.reset()
    spec = SPECS[key]()
    car = build_lod(key, 0)
    obs = car.make()
    for nm, pos in getattr(car, "markers", {}).items():
        obs[nm] = C.make_empty(nm, pos)
    counts = car.tris()
    log("  LOD0 %d tris: %s" % (sum(counts.values()), ", ".join("%s %d" % kv for kv in counts.items())))
    log("  extent " + extent(car))
    g = car.g
    log("  seat driver %s; exhaust tip %s" % (np.round(g.seat(-1.0), 3), np.round(getattr(car, "tip", np.zeros(3)), 3)))
    for k, v in car.origins.items():
        log("  origin %s %s" % (k, np.round(v, 3)))
    wheels = C.fit_wheels(car, spec["wheel"])
    meshes = [o for o in obs.values() if o.type == "MESH"]
    lods = {}
    ao_file = "car_%s_ao.png" % key
    if not quick:
        img = C.bake_ao(car, meshes + wheels, "car_%s_ao" % key, samples=96, dist=0.9, floor=0.22, gain=1.1, gamma=1.35, **spec.get("ao", {}))
        C.paint_texture(img)
        C.livery_texture(img)
        C.export(os.path.join(C.MODELS, "car_%s.glb" % key), list(obs.values()), ao_file=ao_file)
    for lod in (1, 2):
        lc = build_lod(key, lod)
        lo = lc.make("L%d_" % lod, "glass_lod")
        lods[lod] = list(lo.values())
        log("  LOD%d %d tris, %d nodes, %s" % (lod, sum(lc.tris().values()), len(lo), extent(lc)))
        if not quick:
            C.export(os.path.join(C.MODELS, "car_%s_lod%d.glb" % (key, lod)), lods[lod], "L%d_" % lod, ao_file=ao_file)
    # ---- previews
    C.paint_tint(spec["colour"])
    RND.setup_scene(res=(960, 600))
    w1 = C.fit_wheels(car, spec["wheel"], "_w1_", 1)
    Ln, H = g.len, g.roof_top
    tgt = (0, 0, 0.42 * H)
    sets = {0: meshes + wheels, 1: lods[1], 2: lods[2]}

    def show(k):
        for kk, lst in sets.items():
            for o in lst:
                o.hide_render = kk != k
        for o in w1:
            o.hide_render = k == 0
    D = max(Ln, 2.6 * H)
    opened, od = spec.get("open", [("Door_FR", 60)]), spec.get("open_dir", (-1.0, -0.9, 0.45))
    shots = [("f34", 0, (1.0, -1.25, 0.42), 1.75 * D, 50, False), ("r34", 0, (-1.0, 1.3, 0.42), 1.75 * D, 50, False),
             ("side", 0, (1.0, 0.0, 0.06), 2.2 * D, 70, False), ("door", 0, od, 1.8 * D, 50, True),
             ("front", 0, (0.0, -1.0, 0.12), max(7.5, 5.6 * H), 70, False), ("rear", 0, (0.0, 1.0, 0.12), max(7.5, 5.6 * H), 70, False),
             ("cf", 0, (0.9, -1.0, 0.25), 1.9 * H, 50, (0.45, -Ln * 0.5 + 0.1, 0.33 * H)), ("cr", 0, (-0.7, 1.0, 0.3), 2.1 * H, 50, (-0.3, Ln * 0.5 - 0.1, 0.36 * H)),
             ("lod1", 1, (1.0, -1.25, 0.42), 1.75 * D, 50, False), ("lod2", 2, (1.0, -1.25, 0.42), 1.75 * D, 50, False)]
    if quick:
        shots = [q for q in shots if q[0] in ("cf", "cr", "lod1", "lod2")]
        zf, zr = -Ln * 0.5 + 0.15, Ln * 0.5 - 0.15
        hx, hy = g.hw * 0.85, (0.95 if key == "bus" else 0.75)
        shots += [("z1", 0, (0.8, -1.0, 0.25), 2.6, 50, (hx, zf, hy)), ("z2", 0, (0.8, 1.0, 0.25), 2.6, 50, (hx, zr, hy + 0.2)),
                  ("z3", 0, (0.1, -1.0, 0.2), 3.2, 50, (hx * 0.6, zf, hy)), ("z4", 2, (0.9, 1.1, 0.4), 1.6 * D, 50, tgt)]
    paths = []
    for name, k, d, dist, lens, door in shots:
        show(k)
        for nm, deg in (opened if door is True else []):
            obs[nm].rotation_euler = (0, 0, math.radians(deg))
        p = os.path.join(C.TMP, "car_g_%s_%s.png" % (key, name))
        RND.shoot(p, door if isinstance(door, tuple) else tgt, d, dist, lens=lens)
        for nm, deg in (opened if door is True else []):
            obs[nm].rotation_euler = (0, 0, 0)
        paths.append(p)
    if quick:
        B1.tile(paths, os.path.join(C.TMP, "g_quick_%s.png" % key), 2)
        log("  quick preview " + C.TMP)
        return
    B1.tile([p for p in paths if "_cf" not in p and "_cr" not in p], os.path.join(C.PREVIEWS, "car_%s.png" % key), 4)
    B1.tile([p for p in paths if "_cf" in p or "_cr" in p], os.path.join(C.PREVIEWS, "car_%s_close.png" % key), 2)
    log("  preview car_%s.png" % key)


def sheet():
    """Old (left of each pair) beside new."""
    paths = []
    for k in KEYS:
        for v in ("f34", "r34", "cf", "cr"):
            paths += [os.path.join(OLD, "old_%s_%s.png" % (k, v)), os.path.join(C.TMP, "car_g_%s_%s.png" % (k, v))]
    miss = [p for p in paths if not os.path.exists(p)]
    if miss:
        log("no contact sheet, missing", miss)
        return
    B1.tile(paths, os.path.join(C.PREVIEWS, "car_set_g.png"), 4)
    log("contact sheet car_set_g.png")


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "car_build_g.log"))
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    try:
        if "sheet" not in args:
            for k in [a for a in args if a in SPECS] or KEYS:
                try:
                    build(k, "quick" in args)
                except Exception:
                    import traceback
                    log(traceback.format_exc())
        sheet()
    except Exception:
        import traceback
        log(traceback.format_exc())
    log("DONE")
