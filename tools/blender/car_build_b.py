# Medway Drive car bodies, set b: city, mini, saloon (docs/CAR_BODIES_b.md; conventions in docs/CAR_BODIES.md).
#
# Run headless (log tools/blender/car_build_b.log, ends "DONE"):
#   blender-launcher.exe --background --python <abs>/tools/blender/car_build_b.py [-- key ... [quick] [sheet] [wheels]]
# No keys: all three and their wheels. "quick": no AO bake, no export (previews only). "sheet": only the
# contact sheet from the last renders. "wheels": only assets/models/car_wheels_b.glb.
#
# Writes assets/models/car_<key>.glb, _lod1.glb, _lod2.glb, assets/textures/car/car_<key>_ao.png,
# assets/models/car_wheels_b.glb and tools/blender/previews/car_<key>.png, car_set_b.png.
#
# Hard points come from scripts/car_model.gd STYLES through car_common_b.Game. The Gemini sheets were used for
# proportion and level of detail only: faces, tails, window lines and wheels are this file's own designs.
import bpy, os, sys, math, tempfile
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_common_b as C
import char_render as RND
from car_common_b import log, rrect, round_poly, ellipse, grow, lathe, ring_prof, sup, grid, _nrm

C.TMP = os.path.join(tempfile.gettempdir(), "md_car_b")
os.makedirs(C.TMP, exist_ok=True)
KEYS = ["city", "mini", "saloon"]
TAU = 2 * math.pi


def capsule(a, b, r, n=6):
    a, b = np.array(a[:2], float), np.array(b[:2], float)
    t = math.atan2(b[1] - a[1], b[0] - a[0])
    out = []
    for c, s in ((b, t - math.pi / 2), (a, t + math.pi / 2)):
        out += [c + r * np.array([math.cos(s + math.pi * k / n), math.sin(s + math.pi * k / n)]) for k in range(n + 1)]
    return out


def classify(car, zm, kind, lowtag, sx):
    """classify0, but the windows are left as painted frame (":f") at LOD0 and 1: they are cut in afterwards."""
    n, m, g = car.classify0(zm, kind, lowtag, sx)
    if g == "body" and kind in ("rocker", "side", "floorside") and lowtag in ("f2", "s0", "s1") and not car.sp.get("one_piece"):
        # the bumper runs right up to the wheel arch (classify0 leaves a sliver of wing between them)
        if car.g.wz + car.ra - 1e-4 < zm:
            n, m, g = "Body", car.sp["bumper_mat"], "bumper_f"
        elif zm < -car.g.wzr - car.ra + 1e-4:
            n, m, g = "Body", car.sp["bumper_mat"], "bumper_r"
    if car.sp.get("one_piece") and (g in ("bumper_f", "bumper_r") or (kind == "floorside" and not -car.g.wzr - car.ra < zm < car.g.wz + car.ra)):
        n, m, g = "Body", "paint", "body"
    if car.lod == 2:
        return n, m, g
    fr = car.sp.get("side_frame", "paint")
    if kind == "glass" and n in ("Glass", "Body") and zm < min(d["z0"] for d in car.doors) - 0.05:
        fr = "paint"
    if kind == "glass" and g not in ("bumper_f", "bumper_r"):
        if n.startswith("Door"):
            return n, fr + ":f", n
        if m == "glass":
            return "Body", fr + ":f", "body"
        if m == "trim_black":
            return "Body", fr + ":f", "body"
    elif m == "glass":
        return ("Boot", "paint:f", "boot") if n == "Boot" else ("Body", "paint:f", "body")
    return n, m, g


def windows(car, spec):
    if car.lod == 2:
        return
    z = car.zones
    seal = spec.get("seal", "rubber")
    r = spec.get("win_r", 0.035)
    # windscreen and back window
    car.glaze("front", car.end_window(z["cowl"] - spec.get("ws_low", 0.075), z["hdr_f"] + spec.get("ws_top", 0.055), r=spec.get("ws_r", 0.05)), "Glass", both=False, seal=seal)
    if car.sp["boot_glass"]:
        car.glaze("rear", car.end_window(z["rb"] + 0.055, z["hdr_r"] - 0.06, view="rear", r=spec.get("rw_r", 0.05), inset=0.02), "Boot", both=False, seal=seal)
    else:
        car.glaze("rear", car.end_window(z["rb"] + 0.05, z["hdr_r"] - 0.05, view="rear", r=spec.get("rw_r", 0.05), inset=0.02), "Glass", both=False, seal=seal)
    for d in car.doors:
        if d["lr"] < 0:
            continue
        k = "rear" if d["rear"] else "front"
        w = dict(spec["win_" + k])
        a, b = w.pop("a", 0.03), w.pop("b", 0.03)
        P = car.side_window(d["z1"] - a, d["z0"] + b, r=w.pop("r", r), **w)
        for sx in (1, -1):
            node = d["node"] if sx > 0 else d["node"][:-1] + "R"
            car.glaze("side", P, node if car.lod == 0 else "Body", seal=seal, sides=(sx,), nodes=(node,))
    if "quarter" in spec:
        w = dict(spec["quarter"])
        car.glaze("side", car.side_window(w.pop("z1"), w.pop("z0"), r=w.pop("r", r), **w), "Glass", seal=seal, nodes=("Body",))


# ============================================================================================ city: Halden Dot
# A tall three-door town car. Closed nose, a pair of pill-shaped lamps raked up into the wings, one low wide
# mouth; upright capsule lamps either side of the tailgate; a side glass that steps up behind the door.

def spec_city():
    return dict(
        key="city", wheel="Wheel_Dot", colour=(0.90, 0.72, 0.12),
        top=[(1.695, 0.43), (1.685, 0.58, 0.03), (1.625, 0.77, 0.09), (1.02, 0.965, 0.16), (0.34, 1.445, 0.26),
             (-0.35, 1.505, 0.6), (-1.15, 1.475, 0.12), (-1.52, 1.03, 0.10), (-1.665, 0.93, 0.05), (-1.695, 0.66, 0.03), (-1.705, 0.50)],
        bot=[(1.695, 0.43), (1.685, 0.27, 0.04), (1.58, 0.20, 0.06), (-1.54, 0.21, 0.06), (-1.695, 0.31, 0.04), (-1.705, 0.50)],
        belt=[(1.8, 0.74), (1.45, 0.82), (0.95, 0.89), (0.4, 0.92), (-0.4, 0.95), (-1.2, 0.99), (-1.5, 0.99), (-1.8, 0.86)],
        crown=[(1.8, 0.004), (1.5, 0.012), (1.0, 0.035), (0.3, 0.05), (-1.1, 0.045), (-1.5, 0.025), (-1.8, 0.008)],
        tumble=0.27, taper_f=(1.05, 0.30, 3.6), taper_r=(-1.0, 0.17, 3.4), rk=0.028, pc=2.4,
        ins=[0.045, 0.02, [(1.7, 0.0), (0.9, 0.012), (-0.7, 0.02), (-1.1, 0.0), (-1.7, 0.0)],
             [(1.7, 0.01), (0.9, 0.004), (-0.6, 0.0), (-1.7, 0.006)], 0.004, 0.028], f2=0.36, flare=0.018,
        bow=[(1.8, 0.075), (1.5, 0.07), (1.0, 0.09), (0.3, 0.06), (-0.4, 0.0), (-1.1, -0.035), (-1.6, -0.05), (-1.8, -0.05)],
        bump_f=0.44, bump_r=0.44, tg_y=0.60, cowl=1.03, hdr_f=0.32, hdr_r=-1.15, rear_base=-1.52, bon_f=1.60, under=(1.58, -1.54),
        sg_rear=-1.13, skirt_mat="trim_black", classify=classify, one_piece=True, drop_rows=("g1", "s4"), arch_n=10, dzmax=0.24, side_frame="trim_black", pillar_mat="trim_black",
        win_front=dict(a=0.13, b=0.03, low=0.012, top=0.006, r=0.035, rf=0.03),
        quarter=dict(z1=-0.33, z0=-0.98, slant0=0.10, low=0.012, top=0.006, r=0.05, rise=0.10),
        xrows={"t2": 0.62, "t3": 0.30}, ws_r=0.07, ws_top=0.075, rw_r=0.08)


def details_city(car):
    L0 = car.lod == 0
    n = car.rn(3)
    # ---- lamps: a pill raked up from the nose into the wing
    v = 30
    a = car.anchors(v, [("f", 0.425, 0.672), ("f", 0.605, 0.722)])
    P = capsule(a[0], a[1], 0.044, max(car.rn(5), 1))
    at = lambda t, dy=0.0: (a[0][0] + (a[1][0] - a[0][0]) * t, a[0][1] + (a[1][1] - a[0][1]) * t + dy)
    if L0:
        car.cut(v, P, 0.030, "chrome", "trim_black", taper=0.03)
        car.rim(v, P, 0.010, 0.006, "trim_black", step=0.04, thin=True)
        for t, r in ((0.0, 0.034), (0.52, 0.034)):
            q = at(t)
            car.bulb(v, q[0], q[1], r, 0.028, "light_head", "Lights_Head", 0.020, 10, "trim_black", 0.007)
        q = at(1.0)
        car.bulb(v, q[0], q[1], 0.026, 0.026, "light_ind", "Lights_Indicator", 0.014, 12, "trim_black", 0.006)
    else:
        car.cut(v, P, 0, "light_head")
    # ---- the mouth, corner pockets with fog lamps, a dark chin
    M = round_poly([(-0.36, 0.25), (0.36, 0.25), (0.47, 0.378), (-0.47, 0.378)], 0.035, n)
    car.rim("front", M, 0.012, 0.008, "trim_black", both=False, step=0.045)
    car.cut("front", M, 0.055, "trim_black", "trim_black", both=False)
    if L0:
        for y in (0.283, 0.314, 0.345):
            w = 0.36 + (y - 0.25) * 0.86 - 0.012
            car.bar("front", (-w, y), (w, y), 0.02, 0.009, 0.034, "trim_black", sides=(1,), n=6)
        F = rrect(0.0, 0.0, 0.1, 0.1, 0.03)
        v2 = 25
        a = car.anchors(v2, [("f", 0.60, 0.335)])[0]
        car.cut(v2, rrect(a[0], a[1], 0.115, 0.10, 0.035, 3), 0.030, "trim_black", "trim_black", taper=0.1)
        car.bulb(v2, a[0], a[1], 0.027, 0.028, "light_head", "Lights_Head", 0.01, 10, "chrome", 0.006)
        # a crease-line slot under the bonnet edge instead of a grille
        car.cut("front", rrect(0, 0.655, 0.30, 0.018, 0.009, 2), 0.012, "trim_black", "trim_black", both=False)
    # ---- tail: upright capsules beside the tailgate
    v = 158
    T = round_poly(car.anchors(v, [("r", 0.575, 0.645), ("r", 0.70, 0.655), ("r", 0.70, 0.925), ("r", 0.575, 0.935)]), 0.055, n)
    if L0:
        car.rim(v, T, 0.009, 0.005, "trim_black", step=0.05, thin=True)
        car.cut(v, T, 0.022, "light_tail", "trim_black", floor_node="Lights_Tail")
        a = car.anchors(v, [("r", 0.637, 0.865), ("r", 0.640, 0.785), ("r", 0.640, 0.708)])
        car.bulb(v, a[0][0], a[0][1], 0.036, 0.02, "light_tail", "Lights_Tail", 0.012, 10, "chrome", 0.006)
        car.bulb(v, a[1][0], a[1][1], 0.030, 0.02, "light_ind", "Lights_Indicator", 0.010, 10, "trim_black", 0.006)
        car.bulb(v, a[2][0], a[2][1], 0.027, 0.02, "light_rev", "Lights_Reverse", 0.010, 10, "trim_black", 0.006)
    else:
        car.cut(v, T, 0, "light_tail")
    # ---- rear valance, reflectors, plate recess in the tailgate, roof spoiler with the high stop lamp
    D = round_poly([(-0.52, 0.215), (0.52, 0.215), (0.58, 0.375), (-0.58, 0.375)], 0.03, n)
    if car.lod < 2:
        car.cut("rear", D, 0.010, "trim_black", "trim_black", both=False)
    if L0:
        for x in (-0.16, 0.0, 0.16):
            p = car.hit("rear", x, 0.30)[0]
            car.part("Body").box(p + np.array([0, -0.01, 0.0]), (0.012, 0.09, 0.05), "trim_black")
        car.cut("rear", rrect(0.585, 0.455, 0.12, 0.026, 0.013, 2), 0.004, "light_tail", "trim_black", floor_node="Lights_Tail")
        car.cut("rear", rrect(0, 0.775, 0.60, 0.17, 0.03, 2), 0.014, "paint", "paint", both=False)
        zl, yl = car.zones["hdr_r"], float(car.hi(car.zones["hdr_r"]))
        G = []
        for x in np.linspace(-0.50, 0.50, 7):
            q = car.row_at(zl + 0.05, "t1")
            y = float(np.interp(abs(x), [0, q[0]], [yl, q[1] - 0.006]))
            zz = zl - 0.035 * (1 - (abs(x) / 0.6) ** 2)
            e = 1.0 if abs(x) < 0.49 else 0.5
            G.append([(x, y + 0.004, zz + 0.09), (x, y + 0.006, zz), (x, y - 0.004, zz - 0.10 * e), (x, y - 0.018, zz - 0.105 * e), (x, y - 0.04, zz - 0.02)])
        grid(car.part("Boot"), G, "paint", closed=True, crease=40, caps=("paint", "paint"))
        car.part("Lights_Tail").box((0, yl - 0.014, zl - 0.138), (0.22, 0.012, 0.012), "light_tail")
        car.part("Body").cyl((0, float(car.hi(-0.95)) - 0.005, -0.95), (0, float(car.hi(-0.95)) + 0.16, -1.09), 0.005, 6, "trim_black")
    car.plates(0.475, 0.775)
    car.mirrors2("paint", (0.185, 0.115, 0.095), up=0.05, out=0.10, p=2.8)
    car.pulls("paint", dy=-0.085, w=0.18)
    car.wipers(k=0.86)
    car.exhaust(r=0.026)
    car.cabin(rear="bench", dash="modern", spokes=3)


# ============================================================================================ mini: Dunmore Pip
# A tiny 1960s two-door with a stub boot. One letterbox opening right across the nose holds the lamps and
# upright chrome bars; quarter bumpers; a round-cornered glasshouse with a kicked-up rear side window.

def spec_mini():
    return dict(
        key="mini", wheel="Wheel_Pip", colour=(0.16, 0.42, 0.36), one_piece=True, seal="chrome",
        top=[(1.455, 0.40), (1.45, 0.60, 0.04), (1.385, 0.745, 0.12), (0.79, 0.835, 0.10), (0.41, 1.255, 0.17),
             (-0.15, 1.325, 0.5), (-0.70, 1.27, 0.22), (-1.07, 0.885, 0.10), (-1.36, 0.80, 0.14), (-1.455, 0.62, 0.06), (-1.47, 0.42)],
        bot=[(1.455, 0.40), (1.44, 0.26, 0.05), (1.34, 0.19, 0.06), (-1.30, 0.19, 0.06), (-1.455, 0.27, 0.05), (-1.47, 0.42)],
        belt=[(1.6, 0.67), (1.2, 0.73), (0.8, 0.79), (0.3, 0.80), (-0.4, 0.81), (-1.0, 0.82), (-1.3, 0.76), (-1.6, 0.68)],
        crown=[(1.5, 0.025), (0.8, 0.035), (0.4, 0.05), (-0.7, 0.05), (-1.1, 0.035), (-1.5, 0.03)],
        tumble=[(1.5, 0.35), (0.7, 0.24), (-0.8, 0.26), (-1.1, 0.4), (-1.5, 0.45)], taper_f=(0.95, 0.20, 2.6), taper_r=(-0.75, 0.20, 2.4),
        rk=0.03, pc=2.2, ins=[0.05, 0.02, 0.004, 0.0, 0.006, 0.026], f2=0.45, flare=0.016,
        bow=[(1.6, 0.07), (1.2, 0.06), (0.8, 0.07), (0.4, 0.05), (-0.2, 0.0), (-0.7, -0.03), (-1.1, -0.05), (-1.5, -0.055)],
        bump_f=0.40, bump_r=0.42, cowl=0.80, hdr_f=0.395, hdr_r=-0.70, rear_base=-1.07, bon_f=1.36, under=(1.34, -1.30),
        sg_rear=-0.80, boot_glass=False, boot=(-1.13, -1.405), classify=classify, drop_rows=("g1", "s4"), arch_n=10, dzmax=0.2, scuttle=0.035, ws_low=0.05,
        win_front=dict(a=0.10, b=0.035, low=0.018, top=0.004, r=0.03, rf=0.035),
        quarter=dict(z1=-0.375, z0=-0.80, slant0=0.13, low=0.018, top=0.004, r=0.045, rise=0.10),
        ws_r=0.08, ws_top=0.07, rw_r=0.10, well=0.33, arch_clear=0.055)


def blade(h, o0=0.006, o1=0.036):
    """Section of a pressed chrome bumper blade."""
    return [(o0, -h / 2), (o1 * 0.8, -h / 2), (o1, -h * 0.3), (o1 * 1.12, 0.0), (o1, h * 0.3), (o1 * 0.8, h / 2), (o0, h / 2)]


def details_mini(car):
    L0 = car.lod == 0
    n = car.rn(6)
    # ---- the letterbox: lamps and bars share one opening
    y0 = 0.575
    P = rrect(0, y0, 1.14, 0.178, 0.088, n)
    if L0:
        car.rim("front", P, 0.013, 0.007, "chrome", both=False)
        car.cut("front", P, 0.035, "trim_black", "chrome", both=False)
        car.bulb("front", 0.468, y0, 0.071, 0.020, "light_head", "Lights_Head", 0.026, 18, "chrome", 0.012)
        for k in range(-7, 8):
            x = 0.047 * k
            car.bar("front", (x, y0 - 0.082), (x, y0 + 0.082), 0.016, 0.009, 0.022, "chrome", sides=(1,), n=2)
        car.bar("front", (-0.36, y0), (0.36, y0), 0.014, 0.014, 0.014, "chrome", sides=(1,), n=6)
    else:
        car.cut("front", P if car.lod == 1 else rrect(0, y0, 0.79, 0.17, 0, 0), 0, "trim_black", both=False)
        car.cut("front", (ellipse(0.468, y0, 0.078, 0.078, 8) if car.lod == 1 else rrect(0.468, y0, 0.14, 0.14, 0, 0)), 0, "light_head")
    # indicators: small amber buttons above the quarter bumpers
    v = 35
    a = car.anchors(v, [("f", 0.54, 0.435)])[0]
    if L0:
        car.bulb(v, a[0], a[1], 0.026, 0.0, "light_ind", "Lights_Indicator", 0.020, 12, "chrome", 0.009, tilt=0.6)
    # ---- tail: two lying capsules, red outside, amber then white inside
    v = 165
    y1 = 0.605
    a = car.anchors(v, [("r", 0.32, y1), ("r", 0.56, y1)])
    T = rrect((a[0][0] + a[1][0]) / 2, y1, abs(a[1][0] - a[0][0]), 0.082, 0.041, n)
    if L0:
        car.rim(v, T, 0.010, 0.006, "chrome")
        car.cut(v, T, 0.006, "light_tail", "chrome", floor_node="Lights_Tail")
        b = car.anchors(v, [("r", 0.515, y1), ("r", 0.435, y1), ("r", 0.362, y1)])
        car.bulb(v, b[0][0], y1, 0.031, 0.004, "light_tail", "Lights_Tail", 0.022, 12, "chrome", 0.005)
        car.bulb(v, b[1][0], y1, 0.027, 0.004, "light_ind", "Lights_Indicator", 0.018, 12, "chrome", 0.005)
        car.bulb(v, b[2][0], y1, 0.023, 0.004, "light_rev", "Lights_Reverse", 0.014, 12, "chrome", 0.005)
    else:
        car.cut(v, T, 0, "light_tail")
    # ---- quarter bumpers front, a full blade behind
    h = 0.062
    car.wrap(0.335, 1.37, blade(h), "chrome", True, 0.015, 0.335, n=14, tuck=0.02)
    car.wrap(0.335, 1.37, blade(h), "chrome", True, 0.665, 0.985, n=14, tuck=0.02)
    car.wrap(0.345, -1.32, blade(h), "chrome", False, 0.015, 0.985, n=24, tuck=0.02)
    # ---- brightwork
    if car.lod < 2:
        car.side_strip("chrome", lambda z: car.ys_at(z) - 0.045, 0.012, -1.10, 1.12, off=0.007, n_per_m=7)
        car.side_strip("chrome", 0.215, 0.02, -0.66, 0.70, off=0.006, n_per_m=3)
    if L0:
        # boot handle and hinges, fuel cap, bonnet pull, wing seams
        p, ax = car.on("rear", 0, 0.745)
        for x in (-0.05, 0.05):
            car.part("Boot").box(p + ax * 0.01 + np.array([x, 0, 0]), (0.014, 0.014, 0.03), "chrome")
        car.part("Boot").box(p + ax * 0.026, (0.14, 0.018, 0.012), "chrome")
        h_ = car.hit("side", -1.17, 0.70, -1)
        lathe(car.part("Body"), h_[0], h_[1], [(0.040, -0.004), (0.040, 0.012), (0.034, 0.018), (0.012, 0.022), (0, 0.022)], 14, "chrome")
    car.plates2(0.335, 0.49, of=0.012)
    car.mirrors2("chrome", (0.115, 0.095, 0.05), up=0.03, out=0.09, p=2.0, arm="chrome", shape=0.0)
    car.pulls("chrome", dy=-0.085, w=0.15, h=0.04, style="lever")
    car.wipers(rear=False, k=0.66)
    car.exhaust(r=0.020)
    car.cabin(rear="bench", head=False, dash="shelf", spokes=2, wheel_r=0.19, recline=0.24)


# ============================================================================================ saloon: Garrow Aldwick
# An early-80s three-box four-door. Upright one-piece lamps either side of a shallow slatted panel, separate wrapped
# bumpers, a dropped belt line at the front doors, corner tail lamps joined by a ribbed dark panel.

def spec_saloon():
    return dict(
        key="saloon", wheel="Wheel_Aldwick", colour=(0.55, 0.47, 0.34),
        top=[(2.115, 0.45), (2.11, 0.60, 0.012), (2.085, 0.815, 0.035), (1.05, 0.935, 0.07), (0.42, 1.375, 0.10),
             (-0.25, 1.43, 0.6), (-0.86, 1.385, 0.10), (-1.37, 0.975, 0.06), (-2.06, 0.945, 0.035), (-2.105, 0.80, 0.02), (-2.12, 0.50)],
        bot=[(2.115, 0.45), (2.11, 0.29, 0.02), (1.96, 0.20, 0.05), (-1.95, 0.22, 0.05), (-2.10, 0.32, 0.02), (-2.12, 0.50)],
        belt=[(2.2, 0.80), (1.5, 0.845), (1.0, 0.865), (0.3, 0.87), (-0.6, 0.895), (-1.3, 0.915), (-2.2, 0.90)], wingdrop=0.028,
        crown=[(2.2, 0.016), (1.0, 0.022), (0.3, 0.04), (-0.9, 0.04), (-1.4, 0.022), (-2.2, 0.016)], pc=2.8, rk=0.014,
        ins=[0.04, 0.014, 0.0, [(2.2, 0.004), (1.0, 0.006), (-1.0, 0.006), (-2.2, 0.004)], 0.0, 0.024], f2=0.52, flare=0.014,
        tumble=[(2.0, 0.3), (0.9, 0.30), (-0.9, 0.30), (-1.5, 0.3), (-2.2, 0.3)], taper_f=(1.75, 0.10, 2.0), taper_r=(-1.5, 0.09, 2.2),
        bow=[(2.2, 0.05), (1.1, 0.05), (0.4, 0.04), (-0.3, 0.0), (-0.9, -0.03), (-1.4, -0.035), (-2.2, -0.045)],
        bump_f=0.555, bump_r=0.56, cowl=1.06, hdr_f=0.415, hdr_r=-0.86, rear_base=-1.37, bon_f=2.05, under=(1.96, -1.95),
        sg_rear=-1.05, boot_glass=False, boot=(-1.43, -2.075), classify=classify, drop_rows=("g1", "s4", "t3"), arch_n=9, sharp=24, dzmax=0.32, side_frame="paint", seal="chrome",
        win_front=dict(a=0.12, b=0.03, low=0.016, top=0.006, r=0.022, rf=0.02),
        win_rear=dict(a=0.03, b=0.035, low=0.016, top=0.006, r=0.022, rf=0.022, slant0=0.055),
        ws_r=0.03, rw_r=0.04, pillar_mat="paint", well=0.40)


def details_saloon(car):
    L0 = car.lod == 0
    n = car.rn(2)
    # ---- lamps: one deep upright rectangle a side, amber wrapping round the corner
    yb, yt = 0.605, 0.765
    v = 14
    P = round_poly(car.anchors(v, [("f", 0.485, yb), ("f", 0.735, yb), ("f", 0.735, yt), ("f", 0.485, yt)]), 0.014, n)
    vi = 55
    I = round_poly(car.anchors(vi, [("f", 0.752, yb), ("s", 1.93, yb + 0.006), ("s", 1.95, yt), ("f", 0.752, yt)]), 0.012, n)
    if L0:
        car.rim(v, P, 0.008, 0.003, "chrome")
        car.cut(v, P, 0.020, "chrome", "chrome")
        a = car.anchors(v, [("f", 0.541, 0.685), ("f", 0.665, 0.685), ("f", 0.600, yb), ("f", 0.600, yt)])
        car.bulb(v, a[0][0], 0.685, 0.044, 0.011, "light_head", "Lights_Head", 0.012, 10, "trim_black", 0.005)
        car.bulb(v, a[1][0], 0.685, 0.058, 0.011, "light_head", "Lights_Head", 0.014, 12, "trim_black", 0.005)
        car.bar(v, a[2], a[3], 0.012, 0.007, 0.012, "trim_black", n=1)
        car.cut(vi, I, 0.006, "light_ind", "trim_black", floor_node="Lights_Indicator")
        for t in (0.3, 0.5, 0.7):
            y = yb + (yt - yb) * t
            b = car.anchors(vi, [("f", 0.756, y), ("s", 1.945, y)])
            car.bar(vi, b[0], b[1], 0.004, 0.004, 0.002, "trim_black", n=3, flat=True)
    else:
        car.cut(v, P, 0, "light_head")
        if car.lod == 1:
            car.cut(vi, I, 0, "light_ind")
    # ---- a shallow slatted panel between them
    G = rrect(0, (yb + yt) / 2, 0.93, yt - yb, 0.014, n)
    car.rim("front", G, 0.007, 0.003, "chrome", both=False)
    car.cut("front", G, 0.040, "trim_black", "trim_black", both=False)
    if L0:
        for k in range(5):
            y = yb + (yt - yb) * (k + 0.5) / 5
            car.bar("front", (-0.462, y), (0.462, y), 0.024, 0.013, 0.012, "trim_black", sides=(1,), n=3)
            car.bar("front", (-0.462, y + 0.0045), (0.462, y + 0.0045), 0.002, 0.003, 0.0095, "chrome", sides=(1,), n=3, flat=True)
        for x in (-0.23, 0.23):
            car.bar("front", (x, yb), (x, yt), 0.02, 0.008, 0.020, "trim_black", sides=(1,), n=2)
    # ---- wrapped bumpers with a bright insert, the valance slot below
    for front, end, y in ((True, 1.78, 0.475), (False, -1.68, 0.485)):
        sec = [(-0.01, -0.062), (0.030, -0.062), (0.050, -0.048), (0.054, -0.008), (0.054, 0.008), (0.050, 0.040), (0.036, 0.058), (-0.01, 0.060)]
        mats = ["trim_black"] * 8
        if car.lod < 2:
            mats[3] = "chrome"
        car.wrap(y, end, sec, "trim_black", front, 0.012, 0.988, n=17, tuck=0.0, mats=mats)
    if car.lod < 2:
        car.cut("front", rrect(0, 0.325, 0.86, 0.062, 0.012, n), 0.035, "trim_black", "trim_black", both=False)
    if L0:
        car.bar("front", (-0.42, 0.325), (0.42, 0.325), 0.02, 0.008, 0.02, "trim_black", sides=(1,), n=3)
    # ---- tail: corner lamps, a ribbed dark panel with the plate between them
    yb, yt = 0.585, 0.835
    v = 152
    T = round_poly(car.anchors(v, [("r", 0.545, yb), ("s", -1.99, yb), ("s", -1.965, yt), ("r", 0.545, yt)]), 0.014, n)
    if L0:
        car.rim(v, T, 0.006, 0.003, "trim_black")
        car.cut(v, T, 0.010, "light_tail", "trim_black", floor_node="Lights_Tail")
        # top third amber, a white reversing block inside below
        for ya, yc, xa, xb, mat, node in ((0.755, yt - 0.003, None, None, "light_ind", "Lights_Indicator"), (yb + 0.003, 0.655, 0.549, 0.645, "light_rev", "Lights_Reverse")):
            pts = [("r", 0.549, ya), ("s", -1.995, ya), ("s", -1.972, yc), ("r", 0.549, yc)] if xa is None else [("r", xa, ya), ("r", xb, ya), ("r", xb, yc), ("r", xa, yc)]
            car.cut(v, [p[:2] for p in car.anchors(v, pts)], 0.001, mat, None, floor_node=node, allow=("light_tail",))
        for y in (0.62, 0.655, 0.69, 0.725, 0.755, 0.795):
            b = car.anchors(v, [("r", 0.548, y), ("s", -1.99, y)])
            car.bar(v, b[0], b[1], 0.006, 0.0045, 0.0065, "trim_black", n=4, flat=True)
    else:
        car.cut(v, T, 0, "light_tail")
    Q = rrect(0, (yb + yt) / 2 - 0.02, 1.05, yt - yb - 0.04, 0.012, n)
    if car.lod < 2:
        car.cut("rear", Q, 0.012, "trim_black", "trim_black", both=False)
    if L0:
        for k in range(6):
            y = yb + 0.018 + 0.0335 * k
            car.bar("rear", (-0.515, y), (0.515, y), 0.008, 0.010, 0.011, "trim_black", sides=(1,), n=3)
    # ---- rub strips, fuel flap, aerial, mud flaps, boot button
    car.side_strip("trim_black", 0.525, 0.042, -0.88, 0.97, off=0.010, n_per_m=2)
    if L0:
        car.side_strip("chrome", 0.527, 0.007, -0.88, 0.97, off=0.013, n_per_m=2)
        car.cut("side", rrect(-1.60, 0.775, 0.17, 0.13, 0.02, 1), 0.004, "paint", "paint", sides=(-1,), wall_uv=C.DARK, nodes=("Body",))
        lathe(car.part("Boot"), car.hit("rear", 0, 0.862)[0], (0, 0.2, -1), [(0.016, -0.003), (0.016, 0.006), (0.010, 0.009), (0, 0.009)], 10, "chrome")
        p = car.proj("top", -0.70, 1.10)[0]
        car.part("Body").cyl(p, p + np.array([-0.02, 0.62, -0.20]), 0.0035, 5, "chrome")
        lathe(car.part("Body"), p, (0, 1, 0), [(0.015, 0), (0.010, 0.012), (0, 0.014)], 8, "trim_black")
        for sx in (1, -1):
            for zf in (car.g.wz - car.ra - 0.012, -car.g.wzr - car.ra - 0.012):
                car.part("Body").box((sx * (car.g.hw - 0.12), 0.215, zf), (0.17, 0.17, 0.010), "trim_black")
    car.plates2(0.475, 0.70, of=0.056)
    car.mirrors2("trim_black", (0.18, 0.105, 0.07), up=0.04, out=0.10, p=5.0, shape=0.4)
    car.pulls("chrome", dy=-0.075, w=0.15, h=0.05, style="lever")
    car.wipers(rear=False, k=0.88)
    car.exhaust(r=0.022)
    car.cabin(rear="bench", dash="slab", spokes=2)


SPECS = {"city": spec_city, "mini": spec_mini, "saloon": spec_saloon}
DETAILS = {"city": details_city, "mini": details_mini, "saloon": details_saloon}


# ============================================================================================ wheels
# Same space as car_wheels.glb: unit radius, axle along x, outer face +x, 0.68 wide.

WHEELS = ["Wheel_Dot", "Wheel_Pip", "Wheel_Aldwick"]


def wheel_part(design, lod=0):
    pt = C.Part()
    X = np.array([1.0, 0, 0])
    o = np.zeros(3)
    seg = 28 if lod == 0 else 12
    Rr = {"Wheel_Dot": 0.68, "Wheel_Pip": 0.60, "Wheel_Aldwick": 0.62}[design]
    if lod:
        lathe(pt, o, X, [(Rr, -0.32), (1.0, -0.3), (1.0, 0.3), (Rr, 0.3)], seg, "rubber")
        lathe(pt, o, X, [(Rr, 0.3), (Rr - 0.08, 0.2), (0.2, 0.26), (0, 0.27)], seg, "rim" if design != "Wheel_Pip" else "chrome")
        return pt
    lathe(pt, o, X, [(Rr, -0.31), (0.88, -0.345), (0.965, -0.31), (1.0, -0.23), (1.0, 0.23), (0.965, 0.31), (0.88, 0.345), (0.76, 0.335), (Rr, 0.30)], seg, "rubber")
    polar = lambda a: (np.array([0, math.cos(a), math.sin(a)]), np.array([0, -math.sin(a), math.cos(a)]))
    if design == "Wheel_Dot":
        # a flush cover: six broad petals with a dark leaf-shaped gap between each pair
        lathe(pt, o, X, [(Rr, 0.30), (Rr - 0.02, 0.318), (Rr - 0.07, 0.30)], seg, "rim")
        lathe(pt, o, X, [(Rr - 0.07, 0.30), (Rr - 0.10, 0.12), (0.0, 0.12)], seg, "hub")
        for k in range(6):
            e, t = polar(TAU * k / 6 + 0.2)
            rows = []
            for r, w, x in ((0.10, 0.055, 0.315), (0.24, 0.10, 0.325), (0.42, 0.17, 0.318), (0.55, 0.22, 0.308), (0.615, 0.20, 0.300)):
                rows.append([e * r + t * (w * q + 0.05 * r) + X * (x - 0.05 * (abs(q) > 0.95) - 0.012 * q * q) for q in (-1, -0.94, 0, 0.94, 1)])
            grid(pt, rows, "rim", centre=(-5, 0, 0), crease=40)
        lathe(pt, o, X, [(0.17, 0.28), (0.165, 0.335), (0.13, 0.35), (0.0, 0.355)], 14, "rim")
    elif design == "Wheel_Pip":
        # painted steel (light), a dished ring with round holes and a chrome dome
        lathe(pt, o, X, [(Rr, 0.30), (Rr - 0.015, 0.33), (Rr - 0.05, 0.325), (Rr - 0.07, 0.25), (Rr - 0.10, 0.16), (0.40, 0.17), (0.36, 0.20)], seg, "rim")
        for k in range(12):
            e, t = polar(TAU * k / 12)
            lathe(pt, e * 0.445 + X * 0.171, X, [(0.030, 0.0), (0, 0.001)], 6, "hub")
        lathe(pt, o, X, [(0.37, 0.18), (0.365, 0.22), (0.33, 0.255), (0.26, 0.29), (0.15, 0.32), (0.0, 0.33)], 20, "chrome")
        lathe(pt, o, X, ring_prof(0.20, 0.02, 0.01, 0.305), 20, "chrome")
    else:
        # pressed steel: eight rounded windows round a raised centre, exposed nuts, a black plastic cap
        lathe(pt, o, X, [(Rr, 0.30), (Rr - 0.015, 0.325), (Rr - 0.05, 0.315), (Rr - 0.07, 0.22), (Rr - 0.10, 0.19), (0.44, 0.24), (0.34, 0.285), (0.24, 0.28), (0.19, 0.24), (0.0, 0.24)], seg, "rim")
        for k in range(8):
            e, t = polar(TAU * (k + 0.5) / 8)
            P = round_poly([(0.385, -0.045), (0.385, 0.045), (0.495, 0.075), (0.495, -0.075)], 0.025, 2)
            xr = lambda r: float(np.interp(r, [0.34, 0.44, 0.52], [0.285, 0.24, 0.19])) + 0.004
            c = e * 0.44 + X * xr(0.44)
            q = [e * r + t * w + X * xr(r) for r, w in P]
            for i in range(len(q)):
                pt.flat([c, q[i], q[(i + 1) % len(q)]], "hub", X)
        for k in range(4):
            e, t = polar(TAU * (k + 0.5) / 4)
            pt.cyl(e * 0.265 + X * 0.27, e * 0.265 + X * 0.315, 0.03, 6, "chrome", cap_b="chrome")
        lathe(pt, o, X, [(0.17, 0.23), (0.165, 0.33), (0.13, 0.345), (0, 0.345)], 14, "hub")
    return pt


def fit_wheels(car, design, prefix="_w_", lod=0):
    g, obs, me = car.g, [], None
    for sx in (1, -1):
        for z in (g.wz, -g.wzr):
            if me is None:
                ob = C.make_object(prefix + "wheel", wheel_part(design, lod))
                me = ob.data
            else:
                ob = bpy.data.objects.new(prefix + "wheel", me)
                bpy.context.scene.collection.objects.link(ob)
            ob.location = C.to_bl((sx * (g.hw - 0.14), g.wr, z))
            ob.scale = (sx * g.wr, g.wr, g.wr)
            obs.append(ob)
    return obs


def wheels():
    C.reset()
    obs = []
    for name in WHEELS:
        for lod in (0, 1):
            pt = wheel_part(name, lod)
            obs.append(C.make_object(name + ("_lod1" if lod else ""), pt))
            log("%s%s: %d tris" % (name, "_lod1" if lod else "", pt.tris()))
    C.export(os.path.join(C.MODELS, "car_wheels_b.glb"), obs)


# ============================================================================================ build, export, preview

def build_lod(key, lod):
    car = C.CarB(SPECS[key](), lod)
    car.build_shell()
    n0 = sum(car.tris().values())
    windows(car, car.sp)
    n1 = sum(car.tris().values())
    DETAILS[key](car)
    car.finish()
    log("  lod%d: shell %d, windows +%d, details and frames +%d" % (lod, n0, n1 - n0, sum(car.tris().values()) - n1))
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


def build(key, quick=False):
    log("== " + key)
    C.reset()
    spec = SPECS[key]()
    car = build_lod(key, 0)
    obs = car.make()
    counts = car.tris()
    log("  LOD0 %d tris: %s" % (sum(counts.values()), ", ".join("%s %d" % kv for kv in counts.items())))
    g = car.g
    V = np.concatenate([np.array(p.v) for k, p in car.parts.items()])
    log("  size x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f (game hw %.3f len %.2f roof %.2f)" % (*[f(V[:, i]) for i in range(3) for f in (np.min, np.max)], g.hw, g.len, g.roof_top))
    log("  stations %d; doors %s" % (len(car.zs), "; ".join("%s z %.3f..%.3f hinge x %.3f" % (d["node"], d["z0"], d["z1"], d["hinge"][0]) for d in car.doors)))
    log("  seat driver %s; exhaust tip %s (game %s)" % (np.round(g.seat(-1.0), 3), np.round(getattr(car, "tip", np.zeros(3)), 3), np.round(g.exhaust(), 3)))
    whl = fit_wheels(car, spec["wheel"])
    meshes = [o for o in obs.values() if o.type == "MESH"]
    lods = {}
    if not quick:
        occ = []
        for k, p in car.parts.items():
            q = C.Part()
            q.v, q.n, q.uv = p.v, p.n, p.uv
            ok = [i for i in range(len(p.f)) if i not in p.noao]
            q.f, q.m = [p.f[i] for i in ok], [p.m[i] for i in ok]
            if q.f:
                occ.append(C.make_object("_occ_" + k, q))
        img = C.bake_ao(car, occ + whl, "car_%s_ao" % key, floor=0.16, gain=1.0, gamma=1.7, samples=128, dist=1.1)
        for o in occ:
            bpy.data.objects.remove(o, do_unlink=True)
        C.paint_texture(img)
        C.export(os.path.join(C.MODELS, "car_%s.glb" % key), list(obs.values()))
    for lod in (1, 2):
        lc = build_lod(key, lod)
        lo = lc.make("L%d_" % lod, "glass_lod")
        lods[lod] = list(lo.values())
        log("  LOD%d %d tris, %d stations, nodes %s" % (lod, sum(lc.tris().values()), len(lc.zs), list(lc.parts)))
        if not quick:
            C.export(os.path.join(C.MODELS, "car_%s_lod%d.glb" % (key, lod)), lods[lod], "L%d_" % lod)
    # ---- previews
    C.paint_tint(spec["colour"])
    RND.setup_scene(res=(960, 600))
    bpy.context.scene.eevee.use_raytracing = False      # quicker, and no false reflections in the glass
    w1 = fit_wheels(car, spec["wheel"], "_w1_", 1)
    L = g.len
    tgt = (0, 0, 0.55)
    sets = {0: meshes + whl, 1: lods[1], 2: lods[2]}

    def show(k):
        for kk, lst in sets.items():
            for o in lst:
                o.hide_render = kk != k
        for o in w1:
            o.hide_render = k == 0
    shots = [("f34", 0, (1.0, -1.25, 0.42), 1.75 * L, 50, False), ("r34", 0, (-1.0, 1.3, 0.42), 1.75 * L, 50, False),
             ("side", 0, (1.0, 0.0, 0.06), 2.2 * L, 70, False), ("door", 0, (-1.0, -0.9, 0.45), 1.8 * L, 50, True),
             ("front", 0, (0.0, -1.0, 0.12), 1.7 * L, 70, False), ("rear", 0, (0.0, 1.0, 0.12), 1.7 * L, 70, False),
             ("lod1", 1, (1.0, -1.25, 0.42), 1.75 * L, 50, False), ("lod2", 2, (1.0, -1.25, 0.42), 1.75 * L, 50, False),
             ("cf", 0, (0.75, -1.0, 0.25), 0.62 * L, 50, (0.3, -L * 0.42, 0.55)), ("cr", 0, (-0.75, 1.0, 0.3), 0.62 * L, 50, (-0.3, L * 0.42, 0.6)),
             ("cab", 0, (-1.0, 0.10, 0.32), 1.9, 35, "cab"), ("cw", 0, (1.0, -0.35, 0.3), 0.55 * L, 50, (0.6, -0.2, 0.75))]
    paths = []
    for name, k, d, dist, lens, extra in shots:
        show(k)
        t = tgt
        if extra in (True, "cab"):
            obs["Door_FR"].rotation_euler = (0, 0, math.radians(60))
        if extra == "cab":
            s = g.seat(-1.0)
            t = (0.0, -s[2] - 0.2, s[1] + 0.12)
        elif isinstance(extra, tuple):
            t = extra
        p = os.path.join(C.TMP, "car_%s_%s.png" % (key, name))
        RND.shoot(p, t, d, dist, lens=lens)
        obs["Door_FR"].rotation_euler = (0, 0, 0)
        paths.append(p)
    tile(paths, os.path.join(C.PREVIEWS, "car_%s.png" % key), 4)
    log("  preview car_%s.png" % key)


def sheet():
    paths = [os.path.join(C.TMP, "car_%s_%s.png" % (k, v)) for v in ("f34", "r34") for k in KEYS]
    if all(os.path.exists(p) for p in paths):
        tile(paths, os.path.join(C.PREVIEWS, "car_set_b.png"), 3)
        log("contact sheet car_set_b.png")


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "car_build_b.log"))
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    keys = [a for a in args if a in SPECS] or KEYS
    import traceback
    if "wheels" in args or not args:
        try:
            wheels()
        except Exception:
            log(traceback.format_exc())
    if "sheet" not in args and "wheels" not in args:
        for k in keys:
            try:
                build(k, "quick" in args)
            except Exception:
                log(traceback.format_exc())
    try:
        sheet()
    except Exception:
        log(traceback.format_exc())
    log("DONE")
