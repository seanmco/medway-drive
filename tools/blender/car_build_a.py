# Medway Drive car bodies, set "a": hothatch, coupe, tuner (docs/CAR_BODIES_a.md).
#
#   blender-launcher.exe --background --python <abs>/tools/blender/car_build_a.py [-- key ... [quick] [cull] [sheet] [wheels]]
# Log: tools/blender/car_build_a.log, ending "DONE". "quick": previews only (no bake, no export). "sheet": only the
# contact sheet. "wheels": only assets/models/car_wheels_a.glb.
#
# Invented cars: the hard points are the game's (scripts/car_model.gd STYLES through car_common_a.Game); the sheets in
# docs/gemini/cars gave proportions, stance and level of detail, not the faces, lamps, window lines or wheels.
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_common_a as C
import char_render as RND
from car_common_a import log, _sm, _nrm

KEYS = ["hothatch", "coupe", "tuner"]
LAMP = {"head": ("Lights_Head", "light_head"), "tail": ("Lights_Tail", "light_tail"),
        "ind": ("Lights_Indicator", "light_ind"), "rev": ("Lights_Reverse", "light_rev")}


# ============================================================================================ helpers

def el(car, kind, view, top, bot, push, n=4, both=True, wall=True, m=1):
    """A lens inside a pocket: `push` is where its face sits behind the body's surface."""
    node, mat = LAMP.get(kind, ("Body", kind))
    if car.lod == 2:
        return
    if car.lod:
        car.patch(node, mat, view, top, bot, n=max(3, n), off=0.008, both=both)
    else:
        car.patch(node, mat, view, top, bot, n=n, m=m, push=push, both=both, wall=wall)


def box2(x0, x1, y0, y1, n=1):
    xs = np.linspace(x0, x1, n + 1)
    return [(x, y1) for x in xs], [(x, y0) for x in xs]


def barrel(car, kind, view, x, y, r, back, depth=0.035, ring="chrome", both=True):
    """A round lamp: a bright ring, a dished bowl and a domed lens, its mouth `back` behind the surface."""
    if car.lod == 2:
        return
    node, mat = LAMP[kind]
    z = -1.0 if view == "front" else 1.0
    for sd in ((1, -1) if both else (1,)):
        hit = car.proj(view, x * sd, y)
        if hit is None:
            continue
        p = hit[0] + np.array([0, 0, z * back])
        ax = np.array([0, 0, z])
        if car.lod == 1:
            q = hit[0] + hit[1] * 0.012
            a = [q + np.array([math.cos(t) * r, math.sin(t) * r, 0]) for t in np.linspace(0, 2 * math.pi, 7)[:-1]]
            pt = car.part(node)
            pt.flat([a[0], a[1], a[2], a[3]], mat, -ax)
            pt.flat([a[3], a[4], a[5], a[0]], mat, -ax)
            continue
        pt = car.part(node)
        seg = 12
        X, Y = np.array([1.0, 0, 0]), np.array([0, 1.0, 0])
        prof = [(r * 1.10, depth, ring), (r * 1.10, 0.0, ring), (r * 0.98, -0.003, ring), (r * 0.92, 0.012, mat), (r * 0.80, 0.004, mat),
                (r * 0.45, -0.006, mat), (0.0, -0.010, mat)]
        rows = []
        for rr, dd, mm in prof:
            rows.append([p + ax * dd + (X * math.cos(2 * math.pi * k / seg) + Y * math.sin(2 * math.pi * k / seg)) * rr for k in range(seg)])
        for i in range(len(prof) - 1):
            mm = prof[i][2] if i < 3 else mat
            dr, dz = prof[i + 1][0] - prof[i][0], prof[i + 1][1] - prof[i][1]
            for k in range(seg):
                k2 = (k + 1) % seg
                t = [2 * math.pi * k / seg, 2 * math.pi * k2 / seg]
                nn = [_nrm(-(X * math.cos(q) + Y * math.sin(q)) * abs(dz) - ax * abs(dr)) for q in t]
                if i == 0:
                    nn = [X * math.cos(q) + Y * math.sin(q) for q in t]
                if i >= 3:       # the lens reads as one bright, slightly domed face
                    nn = [_nrm((X * math.cos(q) + Y * math.sin(q)) * 0.35 * prof[i][0] / r - ax) for q in t]
                ids = [pt.vert(rows[i][k], nn[0]), pt.vert(rows[i][k2], nn[1]), pt.vert(rows[i + 1][k2], nn[1])]
                if prof[i + 1][0] > 0:
                    ids.append(pt.vert(rows[i + 1][k], nn[0]))
                pt.face(ids, mm)


def bars(car, view, top, bot, push, count, mat="trim_black", fill=0.45, n=5, both=False):
    """Bars across (between the polylines) standing in an intake."""
    if car.lod:
        return
    T, B = np.array(top, float), np.array(bot, float)
    for k in range(count):
        v = (k + 0.5) / count
        h = 0.5 * fill / count
        a, b = T + (B - T) * (v - h), T + (B - T) * (v + h)
        car.patch("Body", mat, view, [tuple(q) for q in a], [tuple(q) for q in b], n=n, push=push, both=both, wall=True)


def fins(car, view, x0, x1, y0, y1, push, count, w=0.012, mat="trim_black", lean=0.0):
    if car.lod:
        return
    for x in np.linspace(x0, x1, count):
        t, b = box2(x - w / 2, x + w / 2, y0, y1)
        t = [(q[0] + lean * x, q[1]) for q in t]
        car.patch("Body", mat, view, t, b, n=1, push=push, both=False, wall=True)


def between(zs, a, b, w):
    """1 between a and b, easing to 0 over w outside... inside the ends."""
    return _sm((zs - a) / w) * _sm((b - zs) / w)


# ============================================================================================ the three cars

def sculpt_hothatch(car, zs, P, c):
    g = car.g
    mid = between(zs, -g.wz + car.ra - 0.10, g.wz - car.ra + 0.10, 0.40)
    # the doors are drawn in below a sharp shoulder line, so the wings stand out over the wheels
    P[:, c["sh"], 0] -= 0.010 * mid
    P[:, c["s4"], 0] -= 0.004 * mid
    P[:, c["s2"], 0] -= 0.044 * mid
    P[:, c["s1"], 0] -= 0.026 * mid
    P[:, c["s3"], 0] -= 0.010 * mid
    # two folds along the bonnet
    b = between(zs, car.zones["cowl"] + 0.0, car.zones["bonF"] + 0.02, 0.25)
    P[:, c["t2"], 1] += 0.016 * b
    P[:, c["t1b"], 1] -= 0.004 * b


def spec_hothatch():
    return dict(
        key="hothatch", wheel="Wheel_Vane", colour=(0.0, 0.36, 0.62),
        top=[(2.035, 0.40), (2.03, 0.575, 0.015), (2.005, 0.60, 0.008), (1.95, 0.765, 0.05), (0.94, 0.935, 0.12), (0.13, 1.385, 0.22),
             (-0.6, 1.435, 0.5), (-1.34, 1.40, 0.10), (-1.80, 1.00, 0.06), (-1.93, 0.955, 0.03), (-1.965, 0.70, 0.02), (-2.00, 0.665, 0.01), (-2.015, 0.48)],
        bot=[(2.035, 0.40), (2.03, 0.24, 0.03), (1.90, 0.185, 0.06), (-1.85, 0.20, 0.06), (-2.00, 0.29, 0.035), (-2.015, 0.48)],
        belt=[(2.1, 0.74), (1.6, 0.81), (1.0, 0.86), (0.7, 0.885), (-0.5, 0.925), (-1.3, 0.97), (-1.8, 0.99), (-2.1, 0.93)],
        crown=[(2.1, 0.012), (1.0, 0.03), (0.1, 0.045), (-1.4, 0.045), (-1.8, 0.02), (-2.1, 0.015)],
        tumble=0.33, taper_f=(1.45, 0.20, 2.8), taper_r=(-1.45, 0.13, 2.8), arch_clear=0.06, flare=0.02, ins=[0.035, 0.022, 0.010, 0.0, 0.008, 0.035],
        bow=[(2.1, 0.055), (1.7, 0.05), (1.0, 0.06), (0.2, 0.05), (-0.6, 0.0), (-1.4, -0.03), (-1.8, -0.035), (-2.1, -0.035)],
        bump_f=0.585, bump_r=0.685, cowl=0.94, hdr_f=0.13, hdr_r=-1.34, rear_base=-1.80, bon_f=1.90, under=(1.90, -1.85),
        sg_rear=-1.50, skirt_mat="paint", pillar_mat="trim_black", sail=0.12, dzmax=0.125, arch_n=15, xrows={"t1b": 0.8},
        sculpt=sculpt_hothatch, crease={"s3": (-1.9, 1.95), "sh": (-1.9, 0.9), "t2": (0.9, 1.92)}, crease_z=[2.03, 2.005, -1.965, -2.0],
        extra_z=lambda L: [] if L else [2.03, 2.005, -1.965, -2.0])


def details_hothatch(car):
    F, D = "front", (0, 0, -1)
    # face: deep-set square-cornered lamps, a light bar along the lower edge that turns up beside the nose, a thin slot between
    top = [(0.345, 0.738), (0.50, 0.742), (0.64, 0.742), (0.735, 0.73)]
    bot = [(0.375, 0.640), (0.50, 0.632), (0.64, 0.636), (0.725, 0.655)]
    car.pocket(F, top, bot, (-0.012, 0, -0.050), zlim=(1.6, 3), far=("Lights_Head", "light_head"))
    el(car, "head", F, [(0.385, 0.665), (0.52, 0.656), (0.655, 0.660)], [(0.385, 0.648), (0.52, 0.640), (0.655, 0.645)], (0, 0, -0.012), n=6)
    if car.lod == 0:
        el(car, "head", F, [(0.365, 0.730), (0.385, 0.730)], [(0.378, 0.672), (0.396, 0.670)], (0, 0, -0.012), n=1)
        for x in (0.455, 0.555):
            t, b = box2(x - 0.036, x + 0.036, 0.674, 0.728)
            el(car, "chrome", F, t, b, (0, 0, -0.030), n=2)
            t, b = box2(x - 0.028, x + 0.028, 0.681, 0.721)
            el(car, "head", F, t, b, (0, 0, -0.026), n=2, wall=False)
    el(car, "ind", F, [(0.625, 0.728), (0.70, 0.722)], [(0.625, 0.690), (0.70, 0.690)], (-0.008, 0, -0.022), n=2)
    t, b = [(-0.31, 0.722), (0, 0.726), (0.31, 0.722)], [(-0.285, 0.672), (0, 0.668), (0.285, 0.672)]
    car.pocket(F, t, b, (0, 0, -0.045), both=False, zlim=(1.6, 3), far=("Body", "trim_black"))
    bars(car, F, t, b, (0, 0, -0.016), 2, fill=0.35)
    # a wide mouth, upright bars, and a tall slot in each corner
    t = [(-0.50, 0.445), (-0.25, 0.455), (0.25, 0.455), (0.50, 0.445)]
    b = [(-0.56, 0.275), (-0.25, 0.262), (0.25, 0.262), (0.56, 0.275)]
    car.pocket(F, t, b, (0, 0, -0.09), both=False, zlim=(1.6, 3), far=("Body", "trim_black"))
    fins(car, F, -0.50, 0.50, 0.27, 0.45, (0, 0, -0.035), 13)
    if car.lod == 0:
        car.patch("Body", "paint", F, [(-0.535, 0.372), (0, 0.366), (0.535, 0.372)], [(-0.54, 0.350), (0, 0.342), (0.54, 0.350)], n=8, push=(0, 0, -0.012), both=False, wall=True)
    car.pocket(F, [(0.645, 0.52), (0.715, 0.535)], [(0.625, 0.30), (0.705, 0.315)], (-0.05, 0, -0.07), zlim=(1.6, 3))
    if car.lod == 0:
        el(car, "trim_black", F, [(0.64, 0.42), (0.705, 0.43)], [(0.638, 0.40), (0.703, 0.41)], (-0.005, 0, -0.012), n=1)
    car.lip("Body", "trim_black", lambda a: 0.205 + 0.018 * (abs(a) / 75) ** 2, 0.040, 0.022, 1, ang=(-72, 72), n=20)
    # one broad vent across the bonnet, in two halves
    car.pocket("top", [(0.10, 1.52), (0.44, 1.46)], [(0.10, 1.44), (0.41, 1.39)], (0, -0.022, 0), lodn=1)
    if car.lod == 0:
        for k in range(2):
            z = 1.497 - 0.034 * k
            el(car, "trim_black", "top", [(0.115, z), (0.425, z - 0.052)], [(0.115, z - 0.013), (0.42, z - 0.065)], (0, -0.004, 0), n=3)
    # the tail: lamps that run level, then drop down the outer corner
    R = "rear"
    top = [(0.36, 0.905), (0.58, 0.908), (0.70, 0.905), (0.79, 0.895)]
    bot = [(0.385, 0.835), (0.58, 0.825), (0.66, 0.735), (0.785, 0.735)]
    car.pocket(R, top, bot, (-0.012, 0, 0.040), zlim=(-3, -1.6), far=("Lights_Tail", "light_tail"))
    el(car, "tail", R, [(0.40, 0.892), (0.58, 0.894), (0.76, 0.884)], [(0.405, 0.866), (0.58, 0.866), (0.755, 0.858)], (0, 0, 0.008), n=6)
    el(car, "tail", R, [(0.700, 0.852), (0.752, 0.850)], [(0.690, 0.750), (0.750, 0.750)], (-0.004, 0, 0.008), n=1)
    if car.lod < 2:
        el(car, "ind", R, [(0.52, 0.856), (0.665, 0.852)], [(0.52, 0.838), (0.650, 0.818)], (0, 0, 0.014), n=2)
        el(car, "rev", R, [(0.41, 0.856), (0.505, 0.856)], [(0.415, 0.842), (0.505, 0.840)], (0, 0, 0.014), n=1)
    # diffuser with four fins, a slot in each rear corner
    t, b = [(-0.60, 0.40), (-0.42, 0.44), (0.42, 0.44), (0.60, 0.40)], [(-0.64, 0.24), (-0.42, 0.22), (0.42, 0.22), (0.64, 0.24)]
    car.pocket(R, t, b, (0, 0, 0.07), both=False, zlim=(-3, -1.6), far=("Body", "trim_black"))
    fins(car, R, -0.36, 0.36, 0.235, 0.425, (0, 0, -0.012), 5, w=0.016)
    car.pocket(R, [(0.655, 0.58), (0.732, 0.60)], [(0.670, 0.46), (0.732, 0.47)], (-0.02, 0, 0.05), zlim=(-3, -1.6))
    car.lip("Body", "trim_black", 0.235, 0.022, 0.022, -1, ang=(-72, 72), n=16)
    car.skirt("trim_black", 0.165, 0.235, 0.028, kick=0.07)
    car.arch_lip("paint", 0.018, 0.055)
    # roof spoiler, on the tailgate
    if car.lod < 2:
        rings = []
        for x in np.linspace(-0.55, 0.55, 9 if car.lod == 0 else 3):
            e = (abs(x) / 0.55) ** 2
            z0, z1 = -1.355, -1.60 + 0.03 * e
            y0 = float(car.proj("top", x, -1.36)[0][1])
            yt = 1.418 - 0.028 * e
            rings.append([(x, y0 - 0.02, z0), (x, y0 + 0.003, z0), (x, 0.5 * (y0 + yt) + 0.010, 0.5 * (z0 + z1)), (x, yt + 0.004, z1), (x, yt - 0.018, z1 + 0.004), (x, y0 - 0.055, 0.5 * (z0 + z1))])
        car.part("Boot").loft(rings, "paint", 30)
        if car.lod == 0:
            for sx in (1, -1):
                r2 = []
                for u, zz in ((0, -1.37), (1, -1.60)):
                    x = sx * 0.556
                    lo, hi = 1.378 - 0.040 * u, 1.392 + 0.018 * u      # a blade that deepens towards the back
                    r2.append([(x, lo, zz), (x + sx * 0.014, lo, zz), (x + sx * 0.014, hi, zz), (x, hi, zz)])
                car.part("Boot").loft(r2, "trim_black", 30)
            car.part("Lights_Tail").box((0, 1.409, -1.600), (0.26, 0.009, 0.006), "light_tail")
    car.plates(0.545 - 0.03, 0.80)
    car.mirrors2("trim_black")
    car.handles2("paint")
    car.wipers()
    car.exhaust(r=0.042, y=0.285, dx=0.06)
    car.interior(seats=4, rear_z=-1.42, rear_low=True)


def sculpt_coupe(car, zs, P, c):
    g = car.g
    mid = between(zs, -g.wz + car.ra - 0.05, g.wz - car.ra + 0.05, 0.55)
    P[:, c["s1"], 0] -= 0.030 * mid
    P[:, c["s2"], 0] -= 0.046 * mid
    P[:, c["s3"], 0] -= 0.032 * mid
    P[:, c["s4"], 0] -= 0.008 * mid
    P[:, c["sh"], 0] -= 0.020 * mid
    b = between(zs, car.zones["cowl"], car.zones["bonF"] + 0.02, 0.5)
    P[:, c["t2"], 1] += 0.012 * b
    P[:, c["t3"], 1] -= 0.004 * b
    # the boot lid runs out into a small upturned tail
    d = _sm((-1.85 - zs) / 0.22) * _sm((zs + 2.125) / 0.03)
    for r, up in (("k", 0.010), ("t1", 0.012), ("t1b", 0.015), ("t2", 0.020), ("t3", 0.022), ("c1", 0.022)):
        P[:, c[r], 1] += up * d


def spec_coupe():
    return dict(
        key="coupe", wheel="Wheel_Turbine", colour=(0.42, 0.05, 0.07),
        top=[(2.205, 0.36), (2.195, 0.53, 0.02), (2.12, 0.665, 0.05), (1.30, 0.815, 0.35), (0.72, 0.875, 0.12), (-0.06, 1.275, 0.28),
             (-0.5, 1.318, 0.4), (-0.98, 1.275, 0.35), (-1.56, 0.955, 0.16), (-2.09, 0.915, 0.02), (-2.14, 0.74, 0.03), (-2.165, 0.60, 0.02), (-2.17, 0.48)],
        bot=[(2.205, 0.36), (2.195, 0.215, 0.03), (2.06, 0.175, 0.06), (-2.0, 0.19, 0.06), (-2.16, 0.29, 0.04), (-2.17, 0.48)],
        belt=[(2.3, 0.62), (1.9, 0.76), (1.3, 0.838), (0.8, 0.845), (0.2, 0.855), (-0.7, 0.885), (-1.3, 0.955), (-1.8, 0.935), (-2.3, 0.86)], wingdrop=-0.05,
        crown=[(2.2, 0.0), (1.3, 0.0), (0.7, 0.03), (-0.1, 0.045), (-1.0, 0.045), (-1.6, 0.012), (-2.2, 0.0)], pc=2.6,
        tumble=[(0.7, 0.52), (-1.0, 0.56), (-1.6, 0.5)], taper_f=(1.45, 0.24, 2.7), taper_r=(-1.45, 0.15, 2.7), arch_clear=0.055, flare=0.018, ins=[0.035, 0.020, 0.009, 0.0, 0.008, 0.035],
        bow=[(2.3, 0.065), (1.9, 0.055), (0.72, 0.07), (-0.1, 0.05), (-0.6, 0.0), (-1.0, -0.03), (-1.6, -0.05), (-2.2, -0.05)],
        bump_f=0.56, bump_r=0.66, cowl=0.72, hdr_f=-0.06, hdr_r=-0.98, rear_base=-1.56, bon_f=2.07, under=(2.06, -2.0),
        sg_rear=-0.67, boot_glass=False, boot=(-1.60, -2.095), sail=0.13, well=0.36, dzmax=0.125, arch_n=15, xrows={"t1b": 0.8},
        sculpt=sculpt_coupe, crease={"s4": (-2.05, 1.7), "t2": (0.75, 2.05)}, crease_z=[-2.09], extra_z=lambda L: [] if L else [-2.09])


def details_coupe(car):
    F, R = "front", "rear"
    # face: low, narrow letter-box lamps each holding two small round units over a thin bar; a deep plain mouth
    top = [(0.40, 0.655), (0.55, 0.662), (0.70, 0.655), (0.775, 0.640)]
    bot = [(0.415, 0.575), (0.55, 0.572), (0.70, 0.578), (0.765, 0.590)]
    car.pocket(F, top, bot, (-0.012, 0, -0.055), zlim=(1.6, 3), far=("Lights_Head", "light_head"))
    barrel(car, "head", F, 0.475, 0.624, 0.026, 0.020)
    barrel(car, "head", F, 0.565, 0.625, 0.026, 0.022)
    el(car, "head", F, [(0.425, 0.591), (0.56, 0.588), (0.69, 0.593)], [(0.425, 0.581), (0.56, 0.578), (0.69, 0.584)], (0, 0, -0.010), n=6)
    el(car, "ind", F, [(0.625, 0.648), (0.735, 0.640)], [(0.625, 0.606), (0.735, 0.606)], (-0.006, 0, -0.022), n=2)
    t = [(-0.46, 0.505), (-0.36, 0.525), (0.36, 0.525), (0.46, 0.505)]
    b = [(-0.40, 0.285), (-0.32, 0.262), (0.32, 0.262), (0.40, 0.285)]
    car.pocket(F, t, b, (0, 0, -0.09), both=False, zlim=(1.6, 3), far=("Body", "trim_black"))
    bars(car, F, t, b, (0, 0, -0.03), 5, fill=0.32, n=6)
    # a slim blade-shaped duct on each side of it
    car.pocket(F, [(0.545, 0.42), (0.66, 0.475), (0.725, 0.485)], [(0.545, 0.30), (0.66, 0.29), (0.715, 0.31)], (-0.05, 0, -0.07), zlim=(1.6, 3))
    if car.lod == 0:
        el(car, "paint", F, [(0.55, 0.375), (0.71, 0.405)], [(0.55, 0.358), (0.71, 0.386)], (-0.01, 0, -0.020), n=3)
    car.lip("Body", "paint", lambda a: 0.195 + 0.02 * (abs(a) / 75) ** 2, 0.028, 0.026, 1, ang=(-72, 72), n=20)
    # an upright vent behind the front wheel and two long level slots on the broad rear pillar, where others have a window
    car.pocket("side", [(0.725, 0.655), (0.775, 0.655)], [(0.700, 0.44), (0.745, 0.44)], (-0.022, 0, 0), lodn=1)
    if car.lod == 0:
        for k in range(3):
            y = 0.60 - 0.06 * k
            el(car, "trim_black", "side", [(0.715, y + 0.008), (0.763, y + 0.008)], [(0.712, y - 0.008), (0.760, y - 0.008)], (-0.003, 0, 0), n=1)
        for k in range(2):
            y = 1.075 - 0.045 * k
            car.pocket("side", [(-0.79, y + 0.010), (-0.93, y + 0.007), (-1.06 + 0.05 * k, y - 0.006)], [(-0.80, y - 0.010), (-0.93, y - 0.010), (-1.06 + 0.05 * k, y - 0.012)], (-0.018, 0, 0))
    # the tail: a tall, leaning lamp on each corner made of three stacked bars; nothing between
    top = [(0.60, 0.872), (0.70, 0.876), (0.795, 0.868)]
    bot = [(0.655, 0.655), (0.72, 0.650), (0.785, 0.660)]
    car.pocket(R, top, bot, (-0.012, 0, 0.045), zlim=(-3, -1.6), far=("Lights_Tail", "light_tail"))
    for k, kind in enumerate(("tail", "tail", "ind")):
        y1, y0 = 0.860 - 0.052 * k, 0.822 - 0.052 * k
        xi = lambda y: 0.618 + (0.872 - y) * 0.26
        el(car, kind, R, [(xi(y1), y1), (0.70, y1 + 0.002), (0.782, y1 - 0.003)], [(xi(y0), y0), (0.70, y0 + 0.002), (0.780, y0)], (-0.002, 0, 0.010), n=2)
    el(car, "rev", R, [(0.668, 0.700), (0.775, 0.700)], [(0.675, 0.672), (0.772, 0.674)], (-0.002, 0, 0.014), n=1)
    # full-width crease of black under the tail, a deep diffuser between two pipes
    t, b = [(-0.69, 0.36), (-0.48, 0.43), (0.48, 0.43), (0.69, 0.36)], [(-0.67, 0.25), (-0.48, 0.215), (0.48, 0.215), (0.67, 0.25)]
    car.pocket(R, t, b, (0, 0, 0.07), both=False, zlim=(-3, -1.6), far=("Body", "trim_black"))
    fins(car, R, -0.32, 0.32, 0.225, 0.415, (0, 0, 0.006), 4, w=0.016)
    car.skirt("paint", 0.165, 0.235, 0.022, kick=0.03)
    car.plates(0.395, 0.56)
    car.mirrors2("paint", y_up=0.02, size=(0.185, 0.105, 0.10))
    car.handles2("paint")
    car.wipers(rear=False)
    car.exhaust(tips=2, r=0.046, y=0.30, dx=0.02)
    car.interior(seats=4, rear_z=-1.32, rear_low=True)


def sculpt_tuner(car, zs, P, c):
    g = car.g
    mid = between(zs, -g.wz + car.ra - 0.02, g.wz - car.ra + 0.02, 0.22)
    P[:, c["s1"], 0] -= 0.030 * mid
    P[:, c["s2"], 0] -= 0.050 * mid
    P[:, c["s3"], 0] -= 0.024 * mid
    P[:, c["s4"], 0] -= 0.024 * mid
    P[:, c["sh"], 0] -= 0.018 * mid
    b = between(zs, car.zones["cowl"], car.zones["bonF"] + 0.02, 0.18)
    P[:, c["t2"], 1] += 0.018 * b
    P[:, c["t3"], 1] += 0.010 * b
    P[:, c["c1"], 1] += 0.008 * b


def spec_tuner():
    return dict(
        key="tuner", wheel="Wheel_Mesh", colour=(0.90, 0.52, 0.03),
        top=[(2.31, 0.36), (2.30, 0.525, 0.012), (2.275, 0.55, 0.008), (2.235, 0.685, 0.035), (1.40, 0.805, 0.3), (0.82, 0.865, 0.08), (0.0, 1.25, 0.18),
             (-0.45, 1.298, 0.4), (-0.90, 1.255, 0.2), (-1.66, 0.955, 0.08), (-2.18, 0.945, 0.025), (-2.215, 0.69, 0.02), (-2.255, 0.665, 0.01), (-2.27, 0.46)],
        bot=[(2.31, 0.36), (2.30, 0.20, 0.025), (2.17, 0.165, 0.05), (-2.12, 0.185, 0.06), (-2.255, 0.29, 0.03), (-2.27, 0.46)],
        belt=[(2.4, 0.66), (1.9, 0.76), (1.3, 0.83), (0.8, 0.845), (-0.6, 0.885), (-1.3, 0.935), (-1.8, 0.94), (-2.4, 0.91)], wingdrop=-0.03,
        crown=[(2.4, 0.004), (1.3, 0.0), (0.8, 0.025), (0.0, 0.04), (-0.9, 0.04), (-1.66, 0.012), (-2.4, 0.008)], pc=3.0,
        ins=[0.035, 0.022, 0.010, 0.0, 0.006, 0.026],
        tumble=[(0.8, 0.46), (-0.9, 0.50), (-1.66, 0.42)], taper_f=(1.55, 0.15, 2.6), taper_r=(-1.6, 0.09, 2.6), arch_clear=0.055, flare=0.02,
        bow=[(2.4, 0.055), (1.9, 0.045), (0.8, 0.06), (0.0, 0.045), (-0.5, 0.0), (-0.9, -0.025), (-1.66, -0.035), (-2.4, -0.035)],
        bump_f=0.54, bump_r=0.678, cowl=0.82, hdr_f=0.0, hdr_r=-0.90, rear_base=-1.66, bon_f=2.18, under=(2.17, -2.12),
        sg_rear=-1.18, boot_glass=False, boot=(-1.70, -2.175), sail=0.13, well=0.36, dzmax=0.17, arch_n=13, xrows={"t1b": 0.8},
        sculpt=sculpt_tuner, crease={"s3": (-2.1, 2.1), "sh": (-1.6, 0.8), "t2": (0.85, 2.17)},
        crease_z=[2.30, 2.275, -2.18, -2.215, -2.255], extra_z=lambda L: [] if L else [2.30, 2.275, -2.18, -2.215, -2.255])


def details_tuner(car):
    F, R = "front", "rear"
    # face: one big round lamp in a square black pod each side, an amber strip under it, and a mouth that widens downwards
    top = [(0.44, 0.672), (0.58, 0.676), (0.72, 0.668)]
    bot = [(0.44, 0.558), (0.58, 0.556), (0.735, 0.560)]
    car.pocket(F, top, bot, (-0.012, 0, -0.060), zlim=(1.6, 3), far=("Lights_Head", "light_head"))
    barrel(car, "head", F, 0.505, 0.622, 0.042, 0.016)
    if car.lod == 0:
        el(car, "chrome", F, [(0.575, 0.662), (0.705, 0.656)], [(0.575, 0.592), (0.71, 0.592)], (-0.006, 0, -0.040), n=2)
        for k in range(3):
            y = 0.650 - 0.022 * k
            el(car, "head", F, [(0.582, y), (0.700, y - 0.003)], [(0.582, y - 0.012), (0.702, y - 0.015)], (-0.004, 0, -0.020), n=2)
    el(car, "ind", F, [(0.455, 0.576), (0.58, 0.574), (0.715, 0.577)], [(0.455, 0.564), (0.58, 0.563), (0.718, 0.566)], (-0.002, 0, -0.010), n=4)
    t = [(-0.40, 0.468), (0, 0.472), (0.40, 0.468)]
    b = [(-0.60, 0.235), (0, 0.230), (0.60, 0.235)]
    car.pocket(F, t, b, (0, 0, -0.10), both=False, zlim=(1.6, 3), far=("Body", "trim_black"))
    if car.lod == 0:    # the intercooler, finned, with a tank at each end
        car.patch("Body", "chrome", F, [(-0.36, 0.42), (0.36, 0.42)], [(-0.40, 0.27), (0.40, 0.27)], n=6, push=(0, 0, -0.085), both=False, wall=True)
        bars(car, F, [(-0.355, 0.42), (0, 0.42), (0.355, 0.42)], [(-0.40, 0.27), (0, 0.27), (0.40, 0.27)], (0, 0, -0.078), 4, fill=0.5, n=2)
    car.pocket(F, [(0.575, 0.455), (0.70, 0.465)], [(0.655, 0.300), (0.735, 0.315)], (-0.05, 0, -0.08), zlim=(1.6, 3))
    car.lip("Body", "trim_black", lambda a: 0.185 + 0.012 * (abs(a) / 75) ** 2, 0.055, 0.020, 1, ang=(-74, 74), n=16)
    if car.lod == 1:    # canards on the corners: two flat strips
        for k in range(2):
            y = 0.350 + 0.075 * k
            car.patch("Body", "trim_black", "side", [(1.86, y + 0.062), (2.10, y + 0.012)], [(1.86, y + 0.040), (2.10, y - 0.010)], n=1, off=0.008)
    if car.lod == 0 and not getattr(car, "bare", False):
        for sx in (1, -1):
            for k in range(2):
                rr = []
                for u in np.linspace(0, 1, 4):
                    z = 2.12 - 0.30 * u
                    y = 0.345 + 0.075 * k + 0.055 * u
                    h = car.proj("side", z, y, sx)
                    if h is None:
                        continue
                    p, n = h
                    o = _nrm(np.array([n[0], 0, n[2]]))
                    w = 0.05 * (0.35 + 0.65 * math.sin(math.pi * min(1, u * 0.8 + 0.15)))
                    rr.append([p - o * 0.02, p + o * w, p + o * w + np.array([0, 0.007, 0]), p - o * 0.02 + np.array([0, 0.010, 0])])
                if len(rr) > 1:
                    car.part("Body").loft(rr, "trim_black", 30)
    # bonnet: a single wide outlet behind the radiator with three louvres
    t, b = [(-0.27, 1.72), (0, 1.76), (0.27, 1.72)], [(-0.36, 1.47), (0, 1.49), (0.36, 1.47)]
    car.pocket("top", t, b, (0, -0.030, 0), both=False, lodn=2)
    if car.lod == 0:
        T, B = np.array(t), np.array(b)
        for k in range(3):
            v0, v1 = 0.12 + 0.30 * k, 0.29 + 0.30 * k
            car.patch("Bonnet", "trim_black", "top", [tuple(q) for q in T + (B - T) * v0], [tuple(q) for q in T + (B - T) * v1], n=6, push=(0, -0.004, 0), both=False, wall=True)
    # vent slats behind the front wheels
    car.pocket("side", [(0.79, 0.69), (0.89, 0.72)], [(0.79, 0.50), (0.835, 0.50)], (-0.022, 0, 0), lodn=1)
    # tail: two level bars a side, one over the other, in a deep black slot; body colour between
    top = [(0.33, 0.885), (0.55, 0.890), (0.79, 0.882)]
    bot = [(0.33, 0.735), (0.55, 0.730), (0.79, 0.738)]
    car.pocket(R, top, bot, (-0.010, 0, 0.050), zlim=(-3, -1.6), far=("Lights_Tail", "light_tail"))
    for y1, y0 in ((0.872, 0.832), (0.790, 0.750)):
        lower = y1 < 0.8
        el(car, "tail", R, [(0.345 if not lower else 0.45, y1), (0.55, y1), (0.665, y1)], [(0.345 if not lower else 0.45, y0), (0.55, y0), (0.665, y0)], (0, 0, 0.010), n=4)
        el(car, "ind" if not lower else "tail", R, [(0.675, y1), (0.775, y1 - 0.003)], [(0.675, y0), (0.775, y0)], (-0.002, 0, 0.010), n=2)
    el(car, "rev", R, [(0.345, 0.790), (0.44, 0.790)], [(0.345, 0.750), (0.44, 0.750)], (0, 0, 0.010), n=1)
    # rear bumper: open, finned diffuser; a flat valance edge
    t, b = [(-0.68, 0.37), (-0.44, 0.44), (0.44, 0.44), (0.68, 0.37)], [(-0.72, 0.24), (-0.44, 0.205), (0.44, 0.205), (0.72, 0.24)]
    car.pocket(R, t, b, (0, 0, 0.10), both=False, zlim=(-3, -1.6), far=("Body", "trim_black"))
    fins(car, R, -0.36, 0.36, 0.240, 0.420, (0, 0, -0.012), 4, w=0.014)
    car.lip("Body", "trim_black", 0.225, 0.03, 0.02, -1, ang=(-74, -38), n=6)
    car.lip("Body", "trim_black", 0.225, 0.03, 0.02, -1, ang=(38, 74), n=6)
    car.skirt("trim_black", 0.150, 0.225, 0.040, kick=0.08)
    car.arch_lip("paint", 0.022, 0.060)
    wing(car)
    car.plates(0.505, 0.565)
    car.mirrors2("paint", y_up=0.02, size=(0.175, 0.10, 0.10))
    car.handles2("paint")
    car.wipers(rear=False)
    car.exhaust(tips=2, r=0.052, y=0.285, dx=0.02)
    car.interior(seats=4, rear_z=-1.32, rear_low=True)


def wing(car):
    """The tuner's rear wing: a deep main plane and a small flap behind it between shaped end plates, on two plates that
    lean forwards from the boot lid. Its own node, a child of Boot, so it lifts with the lid."""
    node = "Wing"
    zc = -2.06
    deck = float(car.proj("top", 0.45, zc)[0][1])
    car.origins[node] = np.array([0.0, deck, zc])
    pt = car.part(node)
    ym = 1.195
    span = 0.755
    foil = [(0.120, 0.000), (0.105, 0.012), (0.045, 0.014), (-0.05, 0.008), (-0.115, 0.012), (-0.115, 0.006), (-0.04, -0.012), (0.05, -0.016), (0.108, -0.010)]
    flap = [(-0.095, 0.050), (-0.12, 0.060), (-0.165, 0.080), (-0.165, 0.075), (-0.125, 0.048), (-0.10, 0.043)]
    if car.lod:
        foil = [(0.12, 0.0), (0.0, 0.014), (-0.165, 0.04), (0.0, -0.014)]
        flap = None
    n = {0: 6, 1: 2, 2: 1}[car.lod]
    for prof, mat in ((foil, "paint"), (flap, "trim_black")):
        if prof is None:
            continue
        rings = []
        for x in np.linspace(-span, span, n + 1):
            dy = 0.018 * (1 - (x / span) ** 2)
            rings.append([(x, ym + dy + y, zc + z) for z, y in prof])
        pt.loft(rings, mat, 40)
    if car.lod == 2:
        for sx in (1, -1):
            pt.flat([(sx * 0.42, deck, zc + 0.10), (sx * 0.42, deck, zc - 0.04), (sx * 0.42, ym, zc - 0.05), (sx * 0.42, ym, zc + 0.05)], "trim_black", (sx, 0, 0))
        return
    for sx in (1, -1):
        out = [(0.150, -0.050), (0.160, 0.000), (0.10, 0.045), (-0.185, 0.105), (-0.200, 0.095), (-0.180, -0.050), (-0.165, -0.065), (0.135, -0.065)]
        if car.lod:
            out = out[::2]
        x0, x1 = sx * span, sx * (span + 0.014)
        pt.loft([[(x, ym + y, zc + z) for z, y in out] for x in (x0, x1)], "paint", 30)
        rr = []
        for u in np.linspace(0, 1, 5 if car.lod == 0 else 2):
            y = deck - 0.012 + (ym - 0.004 - deck + 0.012) * u
            z0 = zc + 0.115 - 0.075 * u + 0.02 * math.sin(math.pi * u)
            z1 = zc - 0.075 + 0.015 * u + 0.035 * math.sin(math.pi * u)
            x = sx * (0.44 - 0.03 * u)
            rr.append([(x - 0.007, y, z0), (x + 0.007, y, z0), (x + 0.007, y, z1), (x - 0.007, y, z1)])
        pt.loft(rr, "trim_black", 30)
        if car.lod == 0:
            pt.rbox((sx * 0.44, deck + 0.004, zc + 0.02), np.eye(3), (0.06, 0.016, 0.24), 0.006, "trim_black")


SPECS = {"hothatch": spec_hothatch, "coupe": spec_coupe, "tuner": spec_tuner}
DETAILS = {"hothatch": details_hothatch, "coupe": details_coupe, "tuner": details_tuner}


# ============================================================================================ build, export, preview

def build_lod(key, lod, bare=False):
    """bare: without the corner blades, for the AO bake, so their shade does not show on the far models."""
    car = C.Car(SPECS[key](), lod)
    car.bare = bare
    car.build_shell()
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


def build(key, quick=False):
    log("== " + key)
    C.reset()
    spec = SPECS[key]()
    car = build_lod(key, 0)
    obs = car.make()
    if "Wing" in obs:      # rides on the boot lid
        w = obs["Wing"]
        w.parent = obs["Boot"]
        w.location = w.location - obs["Boot"].location
    counts = car.tris()
    log("  LOD0 %d tris: %s" % (sum(counts.values()), ", ".join("%s %d" % kv for kv in counts.items())))
    g = car.g
    log("  stations %d; doors %s" % (len(car.zs), "; ".join("%s z %.3f..%.3f hinge x %.3f" % (d["node"], d["z0"], d["z1"], d["hinge"][0]) for d in car.doors)))
    V = np.array([p for pt in car.parts.values() for p in pt.v if len(pt.v)])
    log("  extent x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f (game hw %.3f len %.2f roof %.2f)" % (*[f(V[:, a]) for a in range(3) for f in (np.min, np.max)], g.hw, g.len, g.roof_top))
    log("  shell |x| max %.3f; seat driver %s; exhaust tip %s (game %s)" % (np.abs(car.P[..., 0]).max(), np.round(g.seat(-1.0), 3), np.round(getattr(car, "tip", np.zeros(3)), 3), np.round(g.exhaust(), 3)))
    wheels = C.fit_wheels_a(car, spec["wheel"])
    meshes = [o for o in obs.values() if o.type == "MESH"]
    bpy.context.view_layer.update()
    lods = {}
    if not quick:
        occ, tmp = meshes, []
        if key == "tuner":
            bc = build_lod(key, 0, True)
            tmp = list(bc.make("BK_").values())
            occ = [o for o in tmp if o.type == "MESH"]
        img = C.bake_ao(car, occ + wheels, "car_%s_ao" % key, samples=96, dist=0.8, floor=0.22, gain=1.12, gamma=1.15)
        for o in reversed(tmp):
            bpy.data.objects.remove(o, do_unlink=True)
        C.paint_texture(img)
        C.export(os.path.join(C.MODELS, "car_%s.glb" % key), list(obs.values()))
    for lod in (1, 2):
        lc = build_lod(key, lod)
        lo = lc.make("L%d_" % lod, "glass_lod")
        lods[lod] = list(lo.values())
        log("  LOD%d %d tris, %d stations" % (lod, sum(lc.tris().values()), len(lc.zs)))
        if not quick:
            C.export(os.path.join(C.MODELS, "car_%s_lod%d.glb" % (key, lod)), lods[lod], "L%d_" % lod)
    # ---- previews
    C.paint_tint(spec["colour"])
    for m in bpy.data.materials:      # "cull": a check render in which any face wound the wrong way shows as a hole
        m.use_backface_culling = "cull" in sys.argv
    RND.setup_scene(res=(960, 600))
    w1 = C.fit_wheels_a(car, spec["wheel"], "_w1_", 1)
    L = g.len
    tgt = (0, 0, 0.55)
    sets = {0: meshes + wheels, 1: lods[1], 2: lods[2]}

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
             ("cf", 0, (0.75, -1.0, 0.30), 0.62 * L, 50, (0.35, -L * 0.45, 0.45)), ("cr", 0, (0.65, 1.0, 0.30), 0.62 * L, 50, (0.35, L * 0.43, 0.6)),
             ("cab", 0, (-1.0, 0.15, 0.40), 0.50 * L, 35, (-0.2, 0.0, 0.75)), ("top", 0, (0.5, -0.9, 1.1), 1.6 * L, 50, False)]
    paths = []
    for name, k, d, dist, lens, door in shots:
        show(k)
        op = door is True or name == "cab"
        if op:
            obs["Door_FR"].rotation_euler = (0, 0, math.radians(60))
        p = os.path.join(C.TMP, "car_%s_%s.png" % (key, name))
        RND.shoot(p, door if isinstance(door, tuple) else tgt, d, dist, lens=lens)
        if op:
            obs["Door_FR"].rotation_euler = (0, 0, 0)
        paths.append(p)
    tile(paths[:8], os.path.join(C.PREVIEWS, "car_%s.png" % key), 4)
    tile(paths[8:], os.path.join(C.PREVIEWS, "car_%s_detail.png" % key), 2)
    log("  previews car_%s.png, car_%s_detail.png" % (key, key))


def sheet():
    paths = [os.path.join(C.TMP, "car_%s_%s.png" % (k, v)) for v in ("f34", "r34") for k in KEYS]
    if all(os.path.exists(p) for p in paths):
        tile(paths, os.path.join(C.PREVIEWS, "car_set_a.png"), 3)
        log("contact sheet car_set_a.png")


def wheels_file():
    C.reset()
    obs = []
    for name in ("Wheel_Vane", "Wheel_Turbine", "Wheel_Mesh"):
        for lod in (0, 1):
            pt = C.wheel_a(name, lod)
            obs.append(C.make_object(name + ("_lod1" if lod else ""), pt))
            log("%s%s: %d tris" % (name, "_lod1" if lod else "", pt.tris()))
    C.export(os.path.join(C.MODELS, "car_wheels_a.glb"), obs)


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "car_build_a.log"))
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    keys = [a for a in args if a in SPECS] or KEYS
    try:
        if "sheet" not in args and "wheels" not in args:
            for k in keys:
                build(k, "quick" in args)
        if "quick" not in args and "sheet" not in args:
            wheels_file()
        sheet()
    except Exception:
        import traceback
        log(traceback.format_exc())
    log("DONE")