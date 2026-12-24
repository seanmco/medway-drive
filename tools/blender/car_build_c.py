# Medway Drive car bodies, set C: pickup and smallvan (docs/CAR_BODIES_c.md).
#
# Run headless (the Store launcher detaches, so everything goes to tools/blender/car_build_c.log, ending "DONE"):
#   blender-launcher.exe --background --python <abs>/tools/blender/car_build_c.py [-- key ... [quick] [sheet]]
# "quick": no AO bake, no export (previews only). "sheet": only rebuild previews/car_set_c.png.
#
# Writes assets/models/car_<key>.glb, _lod1, _lod2, assets/textures/car/car_<key>_ao.png and
# tools/blender/previews/car_<key>.png. Invented vehicles: hard points from scripts/car_model.gd STYLES.
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_common_c as C
import char_render as RND
from car_common_c import log, WHITE

KEYS = ["pickup", "smallvan"]
UV_F = (0.02, 0.73, 0.32, 0.98)      # atlas rectangles of the nose, the tail and the third sheet
UV_R = (0.35, 0.73, 0.65, 0.98)
UV_X = (0.68, 0.73, 0.98, 0.98)
LAMPS = {"head": ("Lights_Head", "light_head"), "tail": ("Lights_Tail", "light_tail"),
         "ind": ("Lights_Indicator", "light_ind"), "rev": ("Lights_Reverse", "light_rev")}


def interp(pts):
    pts = sorted(pts)
    a, b = [p[0] for p in pts], [p[1] for p in pts]
    return lambda y, x=0.0: float(np.interp(y, a, b))


# ============================================================================================ pickup
BED0, BED1, BEDY = -0.645, -2.41, 0.72      # front wall, inside of the tailgate, floor height
GATE_X, GATE_Y = 0.715, 0.70                # tailgate half width and its hinge height


def cls_pickup(s, zm, kind, low, sx):
    z = s.zones
    BODY, BED = ("Body", "paint", "body"), ("Body", "paint", "bed")
    bed = zm < -0.615
    if kind in ("floor", "floorside"):
        return ("Body", "trim_black", "under")
    if kind in ("rocker", "side") and low in ("s0", "s1"):
        if zm > s.zf_b or zm < s.zr_b:
            return ("Body", "trim_black", "bumper")
    if kind == "rocker":
        return (BED if bed else BODY) if s.in_arch(zm) else ("Body", "trim_black", "sill")
    door = s.door_at(zm, sx)
    if kind == "side":
        return (door["node"], "paint", door["node"]) if door and low != "s0" else BED if bed else BODY
    if kind == "glass" and not bed:
        if door:
            n = door["node"]
            if s.lod == 0 and (zm > door["z1"] - s.sp["sail"] or zm < door["z0"] + 0.035):
                return (n, "trim_black", n)
            return (n, "glass", n + ":glass")
        if z["sg_rear"] < zm < min(d["z0"] for d in s.doors) - (0.045 if s.lod == 0 else 0):
            return ("Glass", "glass", "glass:q")
        return BODY
    if kind == "toprail" and bed:
        return ("Body", "trim_black", "railcap") if zm < BED0 else BED
    if kind in ("glass", "rail", "toprail"):
        return BED if bed else BODY
    if zm > z["bonF"]:
        return BODY
    if zm > z["cowl"]:
        return ("Bonnet", "paint", "bonnet")
    if zm > z["cowl"] - s.sp["scuttle"] and s.lod == 0:
        return ("Body", "trim_black", "scuttle")
    if zm > z["hdr_f"] + 0.03:
        return ("Glass", "glass", "glass:ws")
    if -0.572 < zm < -0.457:
        return ("Glass", "glass", "glass:rs")
    return BED if bed else BODY


def warp_pickup(s, P, zs):
    """A raised centre to the bonnet with a crease each side."""
    k = s.ALL.index("k")
    f = np.interp(zs, [1.24, 1.42, 2.05, 2.36], [0, 0.026, 0.022, 0.0])
    for j in range(k + 1, P.shape[1]):
        x = P[:, j, 0] / np.maximum(P[:, k, 0], 1e-6)
        P[:, j, 1] += f * np.clip((0.66 - x) / 0.09, 0, 1)


def spec_pickup():
    return dict(
        key="pickup", fade=0.02, wheel="Wheel_Alloy5", colour=(0.40, 0.43, 0.35), blunt=True, sharp=17,
        top=[(2.42, 1.01), (2.2, 1.055, 0.2), (1.22, 1.13, 0.06), (0.50, 1.69, 0.13), (0.05, 1.75, 0.35), (-0.44, 1.725, 0.05),
             (-0.60, 1.165, 0.008), (-2.47, 1.165)],
        bot=[(2.42, 0.44), (2.10, 0.39, 0.05), (-2.05, 0.39, 0.05), (-2.47, 0.47)],
        belt=[(2.42, 0.955), (1.6, 1.03), (1.1, 1.06), (-0.1, 1.085), (-0.6, 1.12), (-0.8, 1.135), (-2.5, 1.135)], wingdrop=0.03,
        crown=[(2.42, 0.03), (1.3, 0.035), (0.5, 0.045), (-0.44, 0.045), (-0.62, 0.006), (-2.5, 0.006)],
        tumble=[(2.4, 0.5), (1.3, 0.45), (0.9, 0.24), (-0.5, 0.22), (-0.7, 0.3), (-2.5, 0.3)], pc=2.6,
        ins=[0.030, 0.014, 0.0, 0.004, 0.018, 0.030], side_abs=(0.115, 0.085), arch_off=(0.0, 0.02, 0.04, 0.05, 0.07), f2=0.42, flare=0.0, rk=0.012,
        tw=[(2.5, 0.05), (-0.61, 0.05), (-0.63, 0.065), (-2.5, 0.065)],
        taper_f=(1.5, 0.07, 2.2), taper_r=(-2.0, 0.02, 2.0),
        bow=[(2.42, 0.03), (1.2, 0.05), (0.5, 0.04), (-0.3, 0.0), (-2.5, 0.0)],
        bump_f=0.70, bump_r=0.68, cowl=1.22, hdr_f=0.50, hdr_r=-0.44, rear_base=-0.60, bon_f=2.385, under=(2.10, -2.05),
        sg_rear=-0.41, boot_glass=False, boot=(-0.7, -0.8), classify=cls_pickup, hole=lambda zm, kind: kind == "top" and zm < BED0,
        warp=warp_pickup, xrows={"t1a": 0.66, "t2": 0.565, "t3": 0.28}, extra_z=[-0.457, -0.572, -0.615, BED0, BED1], well=0.44, sail=0.12)


def sheets_pickup(car):
    L = car.lod

    def front(x, y, d, t, sx):
        if y < 0.707:
            if x < 0.46 and 0.475 < y < 0.545:
                return ("Body", "trim_black", "intake")
            if 0.55 < x < 0.70 and 0.545 < y < 0.625:
                return ("Body", "trim_black", "fog")
            return ("Body", "trim_black", "bumper")
        if x < 0.49 and 0.765 < y < 0.945:
            return ("Body", "trim_black", "grille")
        if x > 0.535 and d > 0.05 and 0.765 < y < 0.945:
            return ("Body", "trim_black", "lamp") if L < 2 else ("Body", "light_head", "lamp")
        return ("Body", "paint", "body")
    car.end_sheet(True, [(0.25, 0), (0.46, 1), (0.49, 1), (0.535, 2), (0.55, 0), (0.70, 0), (("e", 0.05), 1), (("e", 0.016), 0)],
                  [(0.475, 1), (0.545, 1), (0.625, 0), (0.695, 0), (0.707, 2), (0.765, 2), (0.945, 2), ("sh", 1), (("t", 0.011), 0)],
                  interp([(0.44, 0.0), (0.476, 0.075), (0.545, 0.10), (0.695, 0.10), (0.707, 0.052), (0.80, 0.055), (0.945, 0.040), (0.99, 0.022), (1.01, 0.0)]),
                  front, UV_F, corner=0.10, recess={"grille": (0.004, 0.055, "trim_black"), "lamp": (0.004, 0.05, "trim_black"), "intake": (0.006, 0.06, "trim_black"), "fog": (0.006, 0.035, "trim_black")})

    def rear(x, y, d, t, sx):
        if y < 0.67:
            return ("Body", "trim_black", "bumper")
        if x < GATE_X and y > GATE_Y:
            if L == 0 and x < 0.58 and 0.79 < y < 0.985:
                return ("Tailgate", "paint", "press")
            return ("Tailgate", "paint", "Tailgate")
        if x > GATE_X and d > 0.028 and 0.76 < y < 1.09:
            if L == 0:
                return ("Body", "trim_black", "lamp")
            return ("Body", "light_tail" if y > 0.87 else "light_ind", "lamp")
        return ("Body", "paint", "bed")
    car.end_sheet(False, [(0.30, 0), (0.58, 0), (0.61, 0), (GATE_X, 2), (GATE_X + 0.028, 0), (("e", 0.028), 1)],
                  [(0.51, 0), (0.66, 0), (0.67, 2), (GATE_Y, 1), (0.76, 1), (0.79, 0), (0.87, 1), (0.985, 0), (1.09, 1), ("sh", 1), (("t", 0.012), 0)],
                  interp([(0.47, 0.0), (0.51, 0.07), (0.655, 0.08), (0.67, 0.018), (1.12, 0.014), (1.155, 0.012), (1.165, 0.0)]), rear, UV_R, corner=0.045,
                  recess={"lamp": (0.004, 0.035, "trim_black"), "press": (0.012, 0.014, "paint")})
    # the inside of the bed: side walls and front wall are paint with their own place in the atlas
    # (over the wheels the side wall starts at the top of the wheel box, or it would show inside the wheel arch)
    zz = np.array({0: [BED1, -2.2, -2.045, -2.03, -1.79, -1.55, -1.31, -1.07, -1.055, -0.85, BED0], 1: [BED1, -2.045, -2.03, -1.07, -1.055, BED0], 2: [BED1, BED0]}[L])
    y0 = np.where((np.abs(zz + 1.55) < 0.485) & (L < 2), 0.875, BEDY)
    ring = car.rings(zz)[:, car.ALL.index("t1"), :]
    yy = {0: [0, 0.3, 0.86, 0.9, 1], 1: [0, 1], 2: [0, 1]}[L]
    W = np.array([[(ring[i, 0] + (0.0 if f > 0.88 else 0.02), y0[i] + (ring[i, 1] - y0[i]) * f, zz[i]) for f in yy] for i in range(len(zz))])
    n = lambda p: (0.7 * (p[2] - BED1) / (BED0 - BED1), (p[1] - BEDY) / 0.45)
    car.add_sheet(W, lambda i, j, sx: ("Body", "paint", "wall"), (-1, 0, 0), UV_X, n)
    x1 = W[-1, 0, 0]
    xs = [0, 0.25, 0.5, x1] if L == 0 else [0, x1]
    F = np.array([[(x, BEDY + (1.165 - BEDY) * f, BED0) for f in ([0, 0.5, 1] if L == 0 else [0, 1])] for x in xs])
    car.add_sheet(F, lambda i, j, sx: ("Body", "paint", "fwall"), (0, 0, -1), UV_X, lambda p: (0.75 + 0.25 * p[0] / x1, (p[1] - BEDY) / 0.45))


def details_pickup(car):
    L = car.lod
    bk = car.block
    # ---- nose: in one dark housing a side, a tall outer lamp and a short inner one over the amber indicator;
    #      two thick painted bars with upright dividers in the slot between
    for a, b, y0, y1 in ((0.654, 0.782, 0.778, 0.932), (0.548, 0.638, 0.852, 0.932)):
        bk(True, "Lights_Head", "light_head", a, b, y0, y1, off=-0.012, thick=0.03, cut=0.014, lod=1)
        bk(True, "Lights_Head", "chrome", a - 0.006, b + 0.006, y0 - 0.006, y1 + 0.006, off=-0.022, thick=0.02, cut=0.016)
    bk(True, "Lights_Indicator", "light_ind", 0.548, 0.638, 0.778, 0.838, off=-0.012, thick=0.03, cut=0.012, lod=1)
    for y in (0.823, 0.887):
        bk(True, "Body", "paint", 0.0, 0.484, y - 0.017, y + 0.017, off=-0.006, thick=0.035, n=3, lod=1)
    for x in (0.095, 0.285):
        bk(True, "Body", "trim_black", x - 0.012, x + 0.012, 0.768, 0.942, off=-0.014, thick=0.02, n=1)
    for y in (0.497, 0.523):
        bk(True, "Body", "trim_black", 0.0, 0.452, y - 0.005, y + 0.005, off=-0.012, thick=0.02, n=2)
    car.lens(True, "Lights_Head", "light_head", 0.625, 0.585, 0.03, -0.022, segs=10, ring=0.006)
    bk(True, "Body", "chrome", 0.50, 0.535, 0.49, 0.53, off=0.012, thick=0.03, n=1)       # tow eyes
    bk(True, "Body", "trim_black", 0.0, 0.40, 0.672, 0.70, off=0.010, thick=0.02, n=3)     # step pad on the bumper
    # ---- tail: three separate square lamps a side, wide pressed tailgate, step bumper
    x0, x1 = GATE_X + 0.036, float(np.interp(0.9, car.ends[False]["sy"], car.ends[False]["sx"])) - 0.034
    for (nd, mt), y0, y1 in ((LAMPS["tail"], 0.978, 1.080), (LAMPS["ind"], 0.874, 0.970), (LAMPS["rev"], 0.770, 0.866)):
        bk(False, nd, mt, x0, x1, y0, y1, off=-0.006, thick=0.03, cut=0.012)
    bk(False, "Tailgate", "trim_black", -0.12, 0.12, 1.035, 1.095, off=0.003, thick=0.01, both=False, cut=0.012)
    bk(False, "Tailgate", "trim_black", -0.085, 0.085, 1.062, 1.084, off=0.022, thick=0.02, both=False, n=1)
    bk(False, "Body", "trim_black", 0.34, 0.80, 0.62, 0.65, off=0.008, thick=0.02, n=3)    # grip pads on the step
    bk(False, "Lights_Tail", "light_tail", 0.60, 0.70, 0.535, 0.560, off=0.004, thick=0.01, n=1)
    car.origins["Tailgate"] = np.array([0.0, GATE_Y, -2.445])
    tg, bd = car.part("Tailgate"), car.part("Body")
    top = 1.165
    zo = car.zs[0]
    gx = GATE_X - 0.004
    if L < 2:
        tg.flat([(-gx, top, zo), (gx, top, zo), (gx, top, BED1), (-gx, top, BED1)], "trim_black", (0, 1, 0))
        tg.flat([(-gx, GATE_Y + 0.022, BED1), (gx, GATE_Y + 0.022, BED1), (gx, top, BED1), (-gx, top, BED1)], "trim_black" if L == 0 else "paint", (0, 0, 1), WHITE)
        if L == 0:
            for sx in (1, -1):
                tg.flat([(sx * gx, GATE_Y, zo), (sx * gx, top, zo), (sx * gx, top, BED1), (sx * gx, GATE_Y, BED1)], "paint", (sx, 0, 0))
                w = car.sheets[2]["P"][0]
                bd.flat([(sx * GATE_X, GATE_Y, zo), (sx * GATE_X, top, zo), (sx * GATE_X, top, BED1), (sx * GATE_X, GATE_Y, BED1)], "paint", (-sx, 0, 0))
                bd.flat([(sx * GATE_X, GATE_Y, BED1), (sx * GATE_X, top, BED1), (sx * w[-1, 0], top, BED1), (sx * w[0, 0], GATE_Y, BED1)], "paint", (0, 0, 1))
            tg.flat([(-gx, GATE_Y, zo), (gx, GATE_Y, zo), (gx, GATE_Y, BED1), (-gx, GATE_Y, BED1)], "paint", (0, -1, 0))
            for y in (0.80, 0.93, 1.06):
                tg.pad((0, y, BED1 + 0.004), np.eye(3), (1.24, 0.05, 0.02), 0.006, "trim_black")
    for sx in (1, -1):
        xi = car.sheets[2]["P"][0][-1, 0]
        bd.flat([(sx * GATE_X, top, zo), (sx * (xi + 0.004), top, zo), (sx * (xi + 0.004), top, BED1), (sx * GATE_X, top, BED1)], "paint", (0, 1, 0))
    # ---- bed floor with ribs, wheel boxes, tie-down loops, a tubular rack behind the cab
    w = 0.83
    bd.flat([(-w, BEDY, BED0), (w, BEDY, BED0), (w, BEDY, zo + 0.02), (-w, BEDY, zo + 0.02)], "trim_black", (0, 1, 0))
    zr = -car.g.wzr
    if L < 2:
        for sx in (1, -1):
            bd.box((sx * 0.655, 0.80, zr), (0.36, 0.17, 0.98), "trim_black", skip=((1, -1), (0, sx)))
    if L == 0:
        for k in range(-3, 4):
            bd.box((k * 0.13, BEDY + 0.007, (BED0 + BED1) / 2), (0.05, 0.014, BED0 - BED1 - 0.06), "trim_black", skip=((1, -1),))
        for z in (-0.85, -2.2):
            for sx in (1, -1):
                bd.box((sx * 0.795, 1.02, z), (0.02, 0.05, 0.07), "chrome")
        bd.cyl((-0.56, 0.38, zr), (0.56, 0.38, zr), 0.045, 8, "trim_black")
        bd.blob((0.0, 0.38, zr), (0.13, 0.12, 0.14), "trim_black", 8, 4)
    zk, xt = -0.70, 0.79
    segs = 8 if L == 0 else 4
    if L < 2:
        up = lambda sx, y: np.array([sx * (xt - 0.17 * (y - 1.165) / 0.5), y, zk])
        for sx in (1, -1):
            bd.cyl(up(sx, 1.165), up(sx, 1.665), 0.024, segs, "trim_black")
            bd.cyl(up(sx, 1.60), (sx * 0.80, 1.165, -1.18), 0.020, segs, "trim_black")
            if L == 0:
                bd.pad((sx * xt, 1.172, zk), np.eye(3), (0.08, 0.016, 0.10), 0.005, "trim_black")
                bd.pad((sx * 0.80, 1.172, -1.18), np.eye(3), (0.08, 0.016, 0.10), 0.005, "trim_black")
        for y in (1.665, 1.44, 1.27) if L == 0 else (1.665,):
            bd.cyl(up(-1, y) - [0.02, 0, 0], up(1, y) + [0.02, 0, 0], 0.024 if y > 1.6 else 0.014, segs, "trim_black", cap_a="trim_black", cap_b="trim_black")
        if L == 0:
            for x in (-0.36, -0.12, 0.12, 0.36):
                bd.cyl((x, 1.27, zk), (x, 1.665, zk), 0.010, 6, "trim_black")
            for sx in (1, -1):      # mud flaps
                for z in (1.6 - 0.475, zr - 0.475):
                    if z < 0:
                        bd.box((sx * 0.80, 0.33, z), (0.24, 0.24, 0.012), "rubber")
    car.arch_trim(width=0.055, proud=0.022)
    car.plates(0.625, 0.565)
    car.mirrors2((0.19, 0.20, 0.10), "trim_black", y_up=0.13, out=0.16)
    car.handles2("trim_black", dy=-0.12)
    car.wipers(rear=False)
    car.exhaust(r=0.032, y=0.36, dx=0.02)
    if L == 0:
        car.downpipe()
        car.backing(-0.615)
        car.sill_backing()
    car.cabin(-0.50, zhead=-0.43)
    if L == 0:
        bd.cyl((0.70, 1.05, 1.30), (0.735, 1.62, 1.12), 0.004, 4, "trim_black")
        yh = float(car.hi(-0.32)) + 0.006
        bd.pad((0, yh, -0.30), np.eye(3), (0.24, 0.03, 0.05), 0.01, "trim_black")
        car.part("Lights_Tail").box((0, yh, -0.326), (0.2, 0.018, 0.006), "light_tail")


# ============================================================================================ small van
def cls_van(s, zm, kind, low, sx):
    z = s.zones
    BODY = ("Body", "paint", "body")
    if kind in ("floor", "floorside"):
        return ("Body", "trim_black", "under")
    if kind in ("rocker", "side") and low in ("s0", "s1") and (zm > s.zf_b or zm < s.zr_b):
        return ("Body", "trim_black", "bumper")
    if kind == "rocker":
        return BODY if s.in_arch(zm) else ("Body", "trim_black", "sill")
    door = s.door_at(zm, sx)
    slide = -0.915 < zm < -0.10
    if kind == "side":
        if door and low != "s0":
            return (door["node"], "paint", door["node"])
        return ("Body", "paint", "slide") if slide and low != "s0" else BODY
    if kind == "glass":
        if door:
            n = door["node"]
            if s.lod == 0 and (zm > door["z1"] - s.sp["sail"] or zm < door["z0"] + 0.035):
                return (n, "trim_black", n)
            return (n, "glass", n + ":glass")
        if s.lod == 0 and -0.83 < zm < -0.185:
            return ("Body", "paint", "pnl1")
        if s.lod == 0 and -1.95 < zm < -1.00:
            return ("Body", "paint", "pnl2")
        return ("Body", "paint", "slide") if slide else BODY
    if kind in ("rail", "toprail") or zm > z["bonF"]:
        return BODY
    if zm > z["cowl"]:
        return ("Bonnet", "paint", "bonnet")
    if zm > z["cowl"] - s.sp["scuttle"] and s.lod == 0:
        return ("Body", "trim_black", "scuttle")
    if zm > z["hdr_f"] + 0.03:
        return ("Glass", "glass", "glass:ws")
    return BODY


def warp_van(s, P, zs):
    """Shallow swages along the load roof."""
    k = s.ALL.index("k")
    f = np.interp(zs, [-1.98, -1.90, 0.12, 0.22], [0, 0.012, 0.012, 0])
    for j in range(k + 1, P.shape[1]):
        x = P[:, j, 0] / np.maximum(P[:, k, 0], 1e-6)
        P[:, j, 1] += f * np.clip((0.62 - x) / 0.05, 0, 1)


def spec_smallvan():
    return dict(
        key="smallvan", wheel="Wheel_Steel", colour=(0.93, 0.93, 0.90), blunt=True, sharp=17,
        top=[(2.03, 0.90), (1.75, 0.965, 0.2), (1.22, 1.015, 0.06), (0.55, 1.655, 0.18), (0.05, 1.715, 0.4), (-1.1, 1.725, 0.4), (-2.08, 1.71)],
        bot=[(2.03, 0.27), (1.88, 0.24, 0.03), (-1.68, 0.24, 0.03), (-2.08, 0.30)],
        belt=[(2.03, 0.83), (1.6, 0.90), (1.1, 0.95), (0.5, 0.965), (-0.1, 1.00), (-0.3, 1.02), (-2.1, 1.02)], wingdrop=0.03,
        crown=[(2.03, 0.05), (1.3, 0.04), (0.5, 0.05), (-0.1, 0.045), (-2.1, 0.04)],
        tumble=[(2.0, 0.6), (1.3, 0.45), (0.9, 0.16), (-2.1, 0.13)], pc=2.6,
        ins=[0.030, 0.014, 0.004, 0.0, 0.012, 0.022], side_abs=(0.15, 0.115), f2=0.42, flare=0.014, rk=0.03, arch_clear=0.045,
        taper_f=(1.35, 0.115, 2.0), taper_r=(-1.6, 0.025, 2.0),
        bow=[(2.03, 0.055), (1.2, 0.07), (0.55, 0.05), (0.0, 0.0), (-2.1, 0.0)], bow_pow=2.4,
        bump_f=0.54, bump_r=0.47, cowl=1.22, hdr_f=0.55, hdr_r=-0.02, rear_base=-0.12, bon_f=1.985, under=(1.88, -1.68),
        sg_rear=-0.05, boot_glass=False, boot=(-1.5, -1.6), classify=cls_van, warp=warp_van, xrows={"t1a": 0.62, "t2": 0.57, "t3": 0.28},
        recess={"pnl1": (0.016, 0.014, "paint", "pnl1"), "pnl2": (0.016, 0.014, "paint", "pnl2")},
        sh_min=0.49, centre_split=("RearDoor",), extra_z=[-0.10, -0.915, -0.185, -0.83, -1.00, -1.95], well=0.40, sail=0.12)


def sheets_smallvan(car):
    L = car.lod
    # the lamp recess is an octagon: its corner grid points are pulled in
    ex, ey = [0.455, 0.515, 0.625, 0.685], [0.59, 0.65, 0.755, 0.815]

    def warp(x, y, xe):
        if L == 0:
            for cx, ox in ((ex[0], ex[1]), (ex[3], ex[2])):
                for cy, oy in ((ey[0], ey[1]), (ey[3], ey[2])):
                    if abs(x - cx) < 1e-6 and abs(y - cy) < 1e-6:
                        return (cx + ox) / 2, (cy + oy) / 2
        if 0.26 < y < 0.59 and x < 0.47:       # the mouth turns up at its ends
            y += 0.045 * (x / 0.455) ** 2 * (1 - abs(y - 0.375) / 0.215)
        return x, y

    def front(x, y, d, t, sx):
        if y < 0.54:
            if x < ex[0] and 0.335 < y < 0.415:
                return ("Body", "trim_black", "mouth")
            return ("Body", "trim_black", "bumper")
        if ex[0] < x < ex[3] and ey[0] < y < ey[3]:
            return ("Body", "trim_black", "eye")
        if L < 2 and x < 0.36 and ey[1] < y < 0.72:
            return ("Body", "trim_black", "slot")
        return ("Body", "paint", "body")
    car.end_sheet(True, [(0.18, 0), (0.36, 1), (ex[0], 2), (ex[1], 0), (ex[2], 0), (ex[3], 2), (("e", 0.05), 0), (("e", 0.016), 1)],
                  [(0.30, 0), (0.335, 1), (0.415, 1), (0.53, 0), (0.54, 2), (ey[0], 2), (ey[1], 1), (0.72, 1), (ey[2], 0), (ey[3], 2), ("sh", 1), (("t", 0.010), 0)],
                  interp([(0.27, 0.0), (0.30, 0.045), (0.40, 0.064), (0.53, 0.064), (0.54, 0.05), (0.66, 0.050), (0.77, 0.040), (0.83, 0.028), (0.875, 0.014), (0.90, 0.0)]),
                  front, UV_F, corner=0.17, warp=warp,
                  recess={"eye": (0.004, 0.045, "trim_black"), "mouth": (0.005, 0.05, "trim_black"), "slot": (0.004, 0.035, "trim_black")})

    def rear(x, y, d, t, sx):
        n = "Door_BackL" if sx > 0 else "Door_BackR"
        if y < 0.47:
            return ("Body", "trim_black", "bumper")
        if d > 0.125 and y > 0.495 and t > 0.06:
            if x > 0.065 and d > 0.185 and 1.10 < y and t > 0.155:
                return (n, "glass", "RearDoor:glass")
            if L == 0 and x > 0.065 and d > 0.185 and 0.57 < y < 0.98 and t > 0.3:
                return (n, "paint", "press")
            return (n, "paint", "RearDoor")
        if 0.022 < d < 0.105 and 0.80 < y < 1.18:
            if L == 0:
                return ("Body", "trim_black", "lamp")
            return ("Body", "light_tail" if y > 0.97 else "light_ind", "lamp")
        return ("Body", "paint", "body")
    car.end_sheet(False, [(0.065, 1), (0.36, 0), (("e", 0.185), 1), (("e", 0.125), 2), (("e", 0.105), 1), (("e", 0.022), 1)],
                  [(0.34, 0), (0.46, 0), (0.47, 2), (0.495, 1), (0.57, 0), (0.80, 1), (0.97, 1), (0.98, 0), ("sh", 1), (1.10, 2), (1.18, 1), (1.36, 0), (("t", 0.155), 2), (("t", 0.06), 1), (("t", 0.018), 0)],
                  interp([(0.30, 0.0), (0.34, 0.055), (0.46, 0.066), (0.47, 0.022), (1.05, 0.024), (1.62, 0.018), (1.69, 0.010), (1.71, 0.0)]), rear, UV_R, corner=0.05,
                  recess={"lamp": (0.004, 0.035, "trim_black"), "press": (0.012, 0.012, "paint")})


def details_smallvan(car):
    L = car.lod
    bk = car.block
    I3 = np.eye(3)
    # ---- nose: one big round lamp a side, a small round indicator on the wing side of the slot, an upturned mouth
    car.lens(True, "Lights_Head", "light_head", 0.570, 0.7025, 0.083, -0.020, dome=0.02, segs=18, ring=0.012)
    if L == 2:       # far away: a plain lamp in its dark surround and the slot, so the face still reads on a white van
        bk(True, "Body", "light_head", 0.488, 0.652, 0.620, 0.785, n=1, lod=2)
        bk(True, "Body", "trim_black", 0.0, 0.36, 0.65, 0.72, n=1, lod=2)
    for y in (0.672, 0.698):
        bk(True, "Body", "trim_black", 0.0, 0.352, y - 0.005, y + 0.005, off=-0.010, thick=0.02, n=3)
    if L == 0:
        for k, x in enumerate((0.0, 0.11, 0.22, 0.33)):
            bk(True, "Body", "trim_black", x - 0.007, x + 0.007, 0.33 + 0.06 * (x / 0.455) ** 2, 0.42 + 0.05 * (x / 0.455) ** 2, off=-0.012, thick=0.03, n=1, both=k > 0)
        car.lens(True, "Lights_Indicator", "light_ind", 0.595, 0.485, 0.034, 0.002, segs=12, ring=0.008, bowl="trim_black")
    else:
        bk(True, "Body", "light_ind", 0.56, 0.63, 0.455, 0.515, n=1, lod=1)
    # ---- tail: three round lamps in a black strip, two doors with windows, a step bumper
    e = car.ends[False]
    xl = float(np.interp(1.0, e["sy"], e["sx"])) - 0.0635
    if L == 0:
        for k, y in ((0, 1.118), (1, 0.990), (2, 0.862)):
            nd, mt = LAMPS[("tail", "ind", "rev")[k]]
            car.lens(False, nd, mt, xl, y, 0.034, -0.010, segs=12, ring=0.004, bowl="chrome")
    if L == 2:
        bk(False, "Body", "light_tail", xl - 0.04, xl + 0.04, 0.97, 1.18, n=1, lod=2)
    bk(False, "Lights_Tail", "light_tail", 0.0, 0.16, 1.672, 1.692, off=0.004, thick=0.015, n=2)
    bk(False, "Body", "trim_black", 0.0, 0.70, 0.44, 0.462, off=0.010, thick=0.02, n=4)
    xd = float(np.interp(1.0, e["sy"], e["sx"])) - 0.125
    zh = car.zs[0] - 0.02
    for sx, n in ((1, "Door_BackL"), (-1, "Door_BackR")):
        car.origins[n] = np.array([sx * xd, 0.0, zh])
        if L > 0:
            continue
        dp = car.part(n)
        z0 = car.zs[0] + 0.02
        xw = lambda y: float(np.interp(y, e["sy"], e["sx"])) - 0.135
        q = lambda x, y: (sx * (x if x < 0.1 else x + xw(y) - xw(1.0)), y, z0)
        X = xw(1.0)
        for x0, x1, y0, y1 in ((0.006, X, 0.50, 1.08), (0.006, 0.058, 1.08, 1.64), (X - 0.05, X, 1.08, 1.64), (0.058, X - 0.05, 1.56, 1.64)):
            dp.flat([q(x0, y0), q(x1, y0), q(x1, y1), q(x0, y1)], "interior", (0, 0, 1))
        dp.pad((sx * X * 0.5, 0.78, z0 + 0.006), I3, (X * 0.7, 0.36, 0.02), 0.008, "trim_black")
        for y in (0.60, 1.44):     # outside hinges
            xx = xw(y) + 0.01
            dp.pad((sx * (xx - 0.02), y, car.end_z(False, xx - 0.02, y) - 0.008), I3, (0.10, 0.045, 0.022), 0.006, "trim_black")
    bk(False, "Door_BackR", "trim_black", 0.012, 0.055, 0.98, 1.09, off=0.003, thick=0.01, both=False, sx=-1, n=1)
    bk(False, "Door_BackR", "trim_black", 0.018, 0.16, 1.03, 1.055, off=0.026, thick=0.02, both=False, sx=-1, n=1)
    # ---- sides: a black rubbing strip, the sliding doors' rails and handles
    car.side_strip("trim_black", 0.60, 0.075, -0.925, 1.10, off=0.010)
    car.side_strip("trim_black", 0.60, 0.075, -1.985, -1.69, off=0.010)
    if L == 0:
        for sx in (1, -1):
            car.rect("Body", "trim_black", "side", -1.43, 0.962, 0.98, 0.022, n=6, m=1, off=0.003, both=False, sx=sx, wall=True)
            car.rect("Body", "chrome", "side", -1.43, 0.962, 0.96, 0.006, n=6, m=1, off=0.0055, both=False, sx=sx)
            hit = car.proj("side", -0.22, 0.86, sx)
            car.rect("Body", "trim_black", "side", -0.22, 0.856, 0.13, 0.062, n=2, m=1, off=0.0015, both=False, sx=sx)
            car.part("Body").pad(hit[0] + np.array([sx * 0.02, 0.006, 0]), I3, (0.018, 0.028, 0.18), 0.006, "trim_black")
            for z in (-1.3 - 0.385,):
                car.part("Body").box((sx * 0.78, 0.24, z), (0.2, 0.2, 0.012), "rubber")
    car.plates(0.478, 0.395)
    car.mirrors2((0.18, 0.21, 0.10), "trim_black", y_up=0.13, out=0.15)
    car.handles2("trim_black", dy=-0.11)
    car.wipers(rear=False)
    car.exhaust(r=0.026)
    if L == 0:
        car.downpipe()
        car.sill_backing()
        for z in (-0.10, -0.915):
            car.backing(z)
    zb = -0.42
    car.cabin(zb, zhead=zb, floor=0.36)
    if L > 0:
        return
    # ---- load bay: floor, lined walls and roof, wheel boxes, a full bulkhead behind the seats
    pt = car.part("Interior")
    zz = np.array([zb, -0.95, -1.5, car.zs[0] + 0.03])
    cols = [car.ALL.index(t) for t in ("s2", "s4", "g1", "g2", "k", "t2", "c1")]
    R = car.rings(zz)[:, cols, :]
    fl = 0.50
    R[:, 0, 1] = fl
    R[:, :5, 0] -= 0.055
    R[:, 4:, 1] -= 0.045
    for sx in (1, -1):
        m = np.array([sx, 1, 1.0])
        for i in range(3):
            pt.flat([(0, fl, zz[i]), (0, fl, zz[i + 1]), R[i + 1, 0] * m, R[i, 0] * m], "trim_black", (0, 1, 0))
            for j in range(len(cols) - 1):
                q = [R[i, j] * m, R[i + 1, j] * m, R[i + 1, j + 1] * m, R[i, j + 1] * m]
                pt.flat(q, "interior", np.array([0, 1.1, zz[i]]) - (q[0] + q[2]) / 2)
        for z in (-0.95, -1.5):
            i = list(zz).index(z)
            for j in range(4):
                a, b = R[i, j] * m, R[i, j + 1] * m
                pt.beam(a - [sx * 0.012, 0, 0], b - [sx * 0.012, 0, 0], 0.05, 0.025, "trim_black", (0, 0, 1))
        pt.box((sx * 0.65, 0.60, -1.3), (0.36, 0.22, 0.86), "trim_black", skip=((1, -1), (0, sx)))
        for face, dz in ((1, 0.0), (-1, -0.012)):
            c = np.array([0, 1.0, zb + dz])
            loop = [np.array([0, fl if face < 0 else 0.36, zb + dz])] + [np.array([p[0] * sx, p[1], zb + dz]) for p in R[0]]
            for a, b in zip(loop[:-1], loop[1:]):
                if np.linalg.norm(a - b) > 1e-4:
                    pt.flat([c, a, b], "interior", (0, 0, face))
    for k in range(-3, 4):
        pt.box((k * 0.13, fl + 0.005, (zb + zz[-1]) / 2), (0.04, 0.010, zb - zz[-1] - 0.1), "interior", skip=((1, -1),))


SPECS = {"pickup": spec_pickup, "smallvan": spec_smallvan}
SHEETS = {"pickup": sheets_pickup, "smallvan": sheets_smallvan}
# the far model needs fewer cross-sections: zone edges that only matter close up are moved onto its door and bed edges
FAR = {"pickup": dict(extra_z=[-0.457, -0.572, BED0], hdr_r=-0.427, sg_rear=-0.457, rear_base=-0.602, boot=(BED0, BED0), under=(2.05, -2.0)),
       "smallvan": dict(extra_z=[], hdr_r=0.01, sg_rear=-0.02, rear_base=-0.05, boot=(-0.02, -0.02), under=(1.865, -1.665))}
DETAILS = {"pickup": details_pickup, "smallvan": details_smallvan}


# ============================================================================================ build, export, preview

def build_lod(key, lod):
    sp = SPECS[key]()
    if lod == 2:
        sp.update(FAR[key])
    car = C.Car(sp, lod)
    SHEETS[key](car)
    car.weld()
    car.build_shell()
    car.build_sheets()
    log("  LOD%d end seams: %d filler tris, widest gap %.4f m" % ((lod,) + car.stitch()))
    DETAILS[key](car)
    return car


def tile(paths, out, cols):
    imgs = [bpy.data.images.load(p, check_existing=False) for p in paths]
    w, h = imgs[0].size
    rows = (len(imgs) + cols - 1) // cols
    canvas = np.ones((rows * h, cols * w, 4), dtype=np.float32)
    for i, im in enumerate(imgs):
        px = np.empty(w * h * 4, np.float32)
        im.pixels.foreach_get(px)
        r, c = divmod(i, cols)
        r = rows - 1 - r
        canvas[r * h:(r + 1) * h, c * w:(c + 1) * w] = px.reshape(h, w, 4)
    img = bpy.data.images.new("_tile", cols * w, rows * h, alpha=False)
    img.pixels.foreach_set(canvas.ravel())
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    for im in imgs + [img]:
        bpy.data.images.remove(im)


def pose(obs, on):
    """Open the driver's door and the tailgate or rear doors (previews only)."""
    r = math.radians
    for n, rot in (("Door_FR", (0, 0, r(60))), ("Tailgate", (r(-90), 0, 0)), ("Door_BackL", (0, 0, r(-105))), ("Door_BackR", (0, 0, r(105)))):
        if n in obs:
            obs[n].rotation_euler = rot if on else (0, 0, 0)


def build(key, quick=False):
    log("== " + key)
    C.reset()
    spec = SPECS[key]()
    car = build_lod(key, 0)
    obs = car.make()
    counts = car.tris()
    log("  LOD0 %d tris: %s" % (sum(counts.values()), ", ".join("%s %d" % kv for kv in counts.items())))
    g = car.g
    log("  stations %d; doors %s" % (len(car.zs), "; ".join("%s z %.3f..%.3f hinge x %.3f" % (d["node"], d["z0"], d["z1"], d["hinge"][0]) for d in car.doors)))
    log("  seat driver %s; exhaust tip %s (game %s)" % (np.round(g.seat(-1.0), 3), np.round(getattr(car, "tip", np.zeros(3)), 3), np.round(g.exhaust(), 3)))
    log("  origins %s" % {k: [round(float(x), 3) for x in v] for k, v in car.origins.items() if k in car.parts})
    allv = np.concatenate([np.array(p.v) for p in car.parts.values()])
    log("  bounds %s .. %s" % (np.round(allv.min(0), 3), np.round(allv.max(0), 3)))
    wheels = C.fit_wheels(car, spec["wheel"])
    meshes = [o for o in obs.values() if o.type == "MESH"]
    lods = {}
    if not quick:
        img = C.bake_ao(car, meshes + wheels, "car_%s_ao" % key, samples=96, dist=0.8, floor=0.28, gain=1.12, gamma=1.25)
        C.paint_texture(img)
        C.export(os.path.join(C.MODELS, "car_%s.glb" % key), list(obs.values()))
    for lod in (1, 2):
        lc = build_lod(key, lod)
        lo = lc.make("L%d_" % lod, "glass_lod")
        lods[lod] = list(lo.values())
        log("  LOD%d %d tris, %d stations, nodes %s" % (lod, sum(lc.tris().values()), len(lc.zs), list(lo)))
        if not quick:
            C.export(os.path.join(C.MODELS, "car_%s_lod%d.glb" % (key, lod)), lods[lod], "L%d_" % lod)
    # ---- previews
    C.paint_tint(spec["colour"])
    RND.setup_scene(res=(960, 600))
    w1 = C.fit_wheels(car, spec["wheel"], "_w1_", 1)
    L = g.len
    tgt = (0, 0, 0.72)
    sets = {0: meshes + wheels, 1: lods[1], 2: lods[2]}
    d0 = 1.72 * L
    shots = [("f34", 0, (1.0, -1.25, 0.42), d0, 50, tgt, False), ("r34", 0, (-1.0, 1.3, 0.42), d0, 50, tgt, False),
             ("side", 0, (1.0, 0.0, 0.06), 2.15 * L, 70, tgt, False), ("open", 0, (-0.75, 1.3, 0.62), d0, 50, tgt, True),
             ("front", 0, (0.0, -1.0, 0.10), 1.5 * L, 70, tgt, False), ("rear", 0, (0.0, 1.0, 0.10), 1.5 * L, 70, tgt, False),
             ("door", 0, (-1.0, -0.75, 0.40), d0, 50, tgt, True), ("cabin", 0, (-1.0, 0.12, 0.38), 1.75, 32, (0.0, -0.32, 0.98), True),
             ("cf", 0, (0.75, -1.0, 0.25), 2.1, 50, (0.42, -L * 0.45, 0.72), False), ("cr", 0, (-0.7, 1.0, 0.3), 2.5, 50, (-0.35, L * 0.45, 0.85), False),
             ("lod1", 1, (1.0, -1.25, 0.42), d0, 50, tgt, False), ("lod2", 2, (1.0, -1.25, 0.42), d0, 50, tgt, False)]
    paths = []
    for name, k, d, dist, lens, at, opened in shots:
        for kk, lst in sets.items():
            for o in lst:
                o.hide_render = kk != k
        for o in w1:
            o.hide_render = k == 0
        pose(obs, opened)
        p = os.path.join(C.TMP, "car_%s_%s.png" % (key, name))
        RND.shoot(p, at, d, dist, lens=lens)
        paths.append(p)
    pose(obs, False)
    tile(paths, os.path.join(C.PREVIEWS, "car_%s.png" % key), 4)
    log("  preview car_%s.png" % key)


def sheet():
    paths = [os.path.join(C.TMP, "car_%s_%s.png" % (k, v)) for v in ("f34", "r34") for k in KEYS]
    paths = [p for p in paths if os.path.exists(p)]
    if paths:
        tile(paths, os.path.join(C.PREVIEWS, "car_set_c.png"), 2)
        log("contact sheet car_set_c.png")


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "car_build_c.log"))
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    keys = [a for a in args if a in SPECS] or KEYS
    try:
        if "sheet" not in args:
            for k in keys:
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
