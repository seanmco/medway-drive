# Medway Drive car bodies, set "f": fiesta, wedge and gt rebuilt (docs/CAR_BODIES_f.md).
#
#   blender-launcher.exe --background --python <abs>/tools/blender/car_build_f.py [-- key ... [quick] [sheet]]
# Log: tools/blender/car_build_f.log, ending "DONE". "quick": previews only (no bake, no export). "sheet": only the
# contact sheet (batch 1 beside the rebuild).
#
# Same invented designs and the same hard points as batch 1 (car_build.py); only the modelling is new.
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_common_f as C
import char_render as RND
from car_common_f import log, _sm, _nrm, rpoly, circ, sub

KEYS = ["fiesta", "wedge", "gt"]
OLD = os.path.join(C.PREVIEWS, "car_batch1_old")      # the batch 1 renders the contact sheet compares with
LAMP = {"head": ("Lights_Head", "light_head"), "tail": ("Lights_Tail", "light_tail"),
        "ind": ("Lights_Indicator", "light_ind"), "rev": ("Lights_Reverse", "light_rev")}
F, R = "front", "rear"
BLACK = ("Body", "trim_black")


# ============================================================================================ helpers

def reflector(car, outline, back=0.012, depth=0.030, view=F, core=0.50):
    """A headlamp unit: a bright frame, a reflector bowl and a domed lens at the bottom of it."""
    car.dish("Lights_Head", view, outline,
             [(1.0, back, "chrome"), (0.90, back + 0.006, "chrome"), (core + 0.10, back + depth, "trim_black"),
              (core + 0.03, back + depth, "light_head"), (core, back + depth - 0.022, "light_head"), (core * 0.5, back + depth - 0.027, "light_head")])


def lens(car, kind, view, outline, back=0.010, both=True):
    """A coloured lens: a moulded edge, a face, and a raised optic in the middle."""
    node, mat = LAMP[kind]
    car.dish(node, view, outline,
             [(1.0, back + 0.022, mat), (1.0, back + 0.004, mat), (0.95, back, mat), (0.74, back, mat), (0.69, back + 0.007, mat)], both)


def hex_tail(car, x, y, r, back=0.010, kind="tail"):
    """A six-sided lamp in a bright rim (round pairs on a red mid-engined car read as one particular make)."""
    node, mat = LAMP[kind]
    car.dish(node, R, circ(x, y, r, 6),
             [(1.0, back + 0.028, "chrome"), (1.0, back - 0.002, "chrome"), (0.93, back - 0.003, "chrome"), (0.91, back + 0.006, mat), (0.60, back, mat),
              (0.57, back + 0.008, mat), (0.30, back + 0.002, mat)])


def el(car, mat, view, top, bot, push, n=4, both=False, m=1, node="Body"):
    if car.lod == 0:
        car.patch(node, mat, view, top, bot, n=n, m=m, push=push, both=both, wall=True)


def box2(x0, x1, y0, y1, n=1):
    xs = np.linspace(x0, x1, n + 1)
    return [(x, y1) for x in xs], [(x, y0) for x in xs]


def bars(car, view, top, bot, push, count, mat="trim_black", fill=0.45, n=6, both=False, node="Body"):
    T, B = np.array(top, float), np.array(bot, float)
    for k in range(count):
        v, h = (k + 0.5) / count, 0.5 * fill / count
        el(car, mat, view, [tuple(q) for q in T + (B - T) * (v - h)], [tuple(q) for q in T + (B - T) * (v + h)], push, n, both, node=node)


def fins(car, view, x0, x1, y0, y1, push, count, w=0.012, mat="trim_black"):
    for x in np.linspace(x0, x1, count):
        t, b = box2(x - w / 2, x + w / 2, y0, y1)
        el(car, mat, view, t, b, push, 1)


def between(zs, a, b, w):
    return _sm((zs - a) / w) * _sm((b - zs) / w)


def flap(car, sx, z, y, r=0.062):
    """A fuel flap: a shut line round a square of paint."""
    if car.lod:
        return
    for a, b, c, d in ((-r, r, r, r - 0.006), (-r, r, -r + 0.006, -r), (-r, -r + 0.006, r, -r), (r - 0.006, r, r, -r)):
        car.pocket("side", [(z + a, y + c), (z + b, y + c)], [(z + a, y + d), (z + b, y + d)], (-0.006, 0, 0), both=False, sx=sx)


def pull_handle(car, dy=-0.085, w=0.16, h=0.050):
    """A flush door pull: a dished black recess with a painted blade across its top."""
    if car.lod:
        return
    for d in car.doors:
        sx = 1 if d["lr"] > 0 else -1
        z = d["z0"] + 0.15
        y = car.ys_at(z) + dy
        car.pocket("side", [(z - w / 2, y + h / 2), (z + w / 2, y + h / 2)], [(z - w / 2 + 0.012, y - h / 2), (z + w / 2 - 0.012, y - h / 2)],
                   (-0.020, 0, 0), floor=(d["node"], "trim_black"), both=False, sx=sx)
        car.patch(d["node"], "paint", "side", [(z - w / 2 + 0.008, y + h / 2 - 0.004), (z + w / 2 - 0.008, y + h / 2 - 0.004)],
                  [(z - w / 2 + 0.010, y + 0.002), (z + w / 2 - 0.010, y + 0.002)], n=2, push=(-0.002, 0, 0), both=False, sx=sx, wall=True)


# ============================================================================================ fiesta

def sculpt_fiesta(car, zs, P, c):
    g = car.g
    mid = between(zs, -g.wz + car.ra - 0.12, g.wz - car.ra + 0.12, 0.45)
    P[:, c["s1"], 0] -= 0.014 * mid
    P[:, c["s2"], 0] -= 0.026 * mid
    P[:, c["s3"], 0] -= 0.010 * mid
    # a soft raised panel down the bonnet
    b = between(zs, car.zones["cowl"], car.zones["bonF"] + 0.02, 0.35)
    P[:, c["t2"], 1] += 0.012 * b
    P[:, c["t3"], 1] += 0.006 * b
    P[:, c["c1"], 1] += 0.004 * b


def spec_fiesta():
    return dict(
        key="fiesta", wheel="Wheel_Alloy5", colour=(0.08, 0.42, 0.43),
        top=[(1.965, 0.44), (1.960, 0.585, 0.015), (1.932, 0.608, 0.010), (1.885, 0.80, 0.055), (0.95, 0.95, 0.12), (0.13, 1.44, 0.3),
             (-0.6, 1.48, 0.5), (-1.42, 1.45, 0.16), (-1.79, 1.00, 0.08), (-1.905, 0.88, 0.05), (-1.925, 0.665, 0.018), (-1.955, 0.635, 0.012), (-1.965, 0.52)],
        bot=[(1.965, 0.44), (1.955, 0.27, 0.035), (1.83, 0.20, 0.06), (-1.80, 0.20, 0.06), (-1.955, 0.30, 0.035), (-1.965, 0.52)],
        belt=[(2.0, 0.76), (1.6, 0.82), (1.0, 0.87), (0.7, 0.89), (-1.3, 0.97), (-1.8, 0.99), (-2.0, 0.90)],
        crown=[(2.0, 0.02), (1.0, 0.035), (0.1, 0.05), (-1.4, 0.05), (-1.8, 0.03), (-2.0, 0.02)],
        tumble=0.30, taper_f=(1.3, 0.23, 2.7), taper_r=(-1.3, 0.15, 3.0), flare=0.018, ins=[0.035, 0.020, 0.008, 0.0, 0.008, 0.035],
        bow=[(2.0, 0.07), (1.7, 0.06), (1.0, 0.06), (0.2, 0.05), (-0.6, 0.0), (-1.4, -0.03), (-1.8, -0.045), (-2.0, -0.045)],
        bump_f=0.597, bump_r=0.650, cowl=0.95, hdr_f=0.13, hdr_r=-1.42, rear_base=-1.79, bon_f=1.845, under=(1.83, -1.80),
        sg_rear=-1.295, pillar_mat="paint", dzmax=0.165, arch_n=13, xrows={"t1b": 0.8}, sculpt=sculpt_fiesta,
        crease={"s3": (-1.85, 1.85), "t2": (0.96, 1.84)}, crease_z=[1.960, 1.932, -1.925, -1.955],
        extra_z=lambda L: [] if L else [1.960, 1.932, -1.925, -1.955])


def details_fiesta(car):
    # big upright lamps: a rectangular reflector, a round side lamp and the indicator in the outer end
    top = [(0.355, 0.785), (0.44, 0.792), (0.54, 0.792), (0.655, 0.768)]
    bot = [(0.380, 0.668), (0.45, 0.660), (0.54, 0.660), (0.640, 0.672)]
    car.pocket(F, top, bot, (-0.010, 0, -0.055), zlim=(1.5, 3), far=("Lights_Head", "light_head"), back=True)
    reflector(car, rpoly(sub(top, bot, 0.05, 0.56, 0.08, 0.92, 2), 0.012, 1), back=0.008, depth=0.034, core=0.46)
    lens(car, "head", F, rpoly(sub(top, bot, 0.61, 0.95, 0.56, 0.90), 0.008, 1), back=0.012)
    lens(car, "ind", F, rpoly(sub(top, bot, 0.61, 0.95, 0.10, 0.48), 0.008, 1), back=0.010)
    # the thin slot between them; a low wide mouth with a painted bar, a round fog lamp each side
    t, b = [(-0.235, 0.714), (0, 0.717), (0.235, 0.714)], [(-0.225, 0.688), (0, 0.690), (0.225, 0.688)]
    car.pocket(F, t, b, (0, 0, -0.035), both=False, zlim=(1.5, 3), far=BLACK)
    t = [(-0.485, 0.405), (-0.30, 0.412), (0.30, 0.412), (0.485, 0.405)]
    b = [(-0.395, 0.268), (-0.28, 0.258), (0.28, 0.258), (0.395, 0.268)]
    car.pocket(F, t, b, (0, 0, -0.085), both=False, zlim=(1.5, 3), far=BLACK)
    el(car, "paint", F, [(-0.445, 0.350), (0, 0.352), (0.445, 0.350)], [(-0.430, 0.324), (0, 0.325), (0.430, 0.324)], (0, 0, -0.006), 8)
    fins(car, F, -0.36, 0.36, 0.262, 0.408, (0, 0, -0.040), 6, w=0.010)
    t, b = [(0.512, 0.395), (0.555, 0.405), (0.610, 0.392)], [(0.505, 0.305), (0.555, 0.292), (0.600, 0.305)]
    car.pocket(F, t, b, (-0.015, 0, -0.045), zlim=(1.5, 3))
    car.dish("Lights_Head", F, circ(0.557, 0.349, 0.032, 10), [(1.0, 0.030, "chrome"), (1.0, 0.004, "chrome"), (0.86, 0.003, "chrome"), (0.80, 0.012, "light_head"), (0.4, 0.006, "light_head")])
    car.lip("Body", "trim_black", lambda a: 0.215 + 0.018 * (abs(a) / 75) ** 2, 0.016, 0.026, 1, ang=(-70, 70), n=14)
    # wedge-shaped clusters on the shoulders of the tail, narrowing downwards; three lenses, one over the other
    top = [(0.485, 0.985), (0.61, 0.992), (0.735, 0.990)]
    bot = [(0.630, 0.795), (0.69, 0.790), (0.748, 0.795)]
    car.pocket(R, top, bot, (-0.010, 0, 0.045), zlim=(-3, -1.4), far=("Lights_Tail", "light_tail"), back=True)
    lens(car, "tail", R, rpoly(sub(top, bot, 0.06, 0.95, 0.05, 0.47, 2), 0.010, 1), back=0.006)
    lens(car, "ind", R, rpoly(sub(top, bot, 0.06, 0.95, 0.51, 0.72, 2), 0.007, 1), back=0.008)
    lens(car, "rev", R, rpoly(sub(top, bot, 0.07, 0.94, 0.76, 0.95, 2), 0.006, 1), back=0.008)
    # rear bumper: a dark valance panel with a small lens at each end, a loading ledge; the tailgate's hand hold
    t, b = [(-0.50, 0.375), (0, 0.385), (0.50, 0.375)], [(-0.56, 0.262), (0, 0.255), (0.56, 0.262)]
    car.pocket(R, t, b, (0, 0, 0.035), both=False, zlim=(-3, -1.4), far=BLACK)
    bars(car, R, [(-0.49, 0.37), (0, 0.38), (0.49, 0.37)], [(-0.54, 0.268), (0, 0.262), (0.54, 0.268)], (0, 0, 0.012), 3, fill=0.4)
    t, b = box2(0.585, 0.705, 0.43, 0.462, 2)
    if car.lod == 0:
        car.pocket(R, t, b, (-0.004, 0, 0.024), zlim=(-3, -1.4))
        lens(car, "tail", R, rpoly(sub(t, b, 0.05, 0.95, 0.14, 0.86), 0.005, 1), back=0.004)
        el(car, "trim_black", R, [(-0.17, 0.842), (0.17, 0.842)], [(-0.17, 0.818), (0.17, 0.818)], (0, 0, -0.012), 2, node="Boot")
    car.skirt("trim_black", 0.178, 0.222, 0.010)
    car.arch_lip("paint", 0.012, 0.045, inset=0.004, n=10)
    flap(car, 1, -1.50, 0.80)
    if car.lod == 0:
        h = car.proj("top", 0.0, -1.22)[0]
        car.part("Body").rbox(h + np.array([0, 0.008, 0]), np.eye(3), (0.05, 0.025, 0.09), 0.010, "trim_black")
        car.part("Body").cyl(h + np.array([0, 0.012, -0.01]), h + np.array([0, 0.075, -0.17]), 0.0035, 5, "trim_black", r2=0.002)
    car.plates(0.505, 0.745)
    car.mirrors2("paint", y_up=0.045, size=(0.185, 0.125, 0.10))
    car.handles2("paint")
    car.wipers()
    car.exhaust_at((-0.565, 0.21, -1.94415), [-0.565], 0.030)
    car.interior(rear_low=True)


# ============================================================================================ wedge

def sculpt_wedge(car, zs, P, c):
    g = car.g
    top = [k for k, _ in car.topx]
    xk, yk, yc = P[:, c["k"], 0].copy(), P[:, c["k"], 1].copy(), P[:, c["c1"], 1].copy()
    # nose and engine deck: a dead flat middle folded up to the wing tops along one straight line a side
    w = np.maximum(_sm((zs - 0.62) / 0.12), _sm((-1.70 - zs) / 0.08))
    fx = car.sp["xrows"]["t1b"]
    for r in ["t1"] + top:
        x = P[:, c[r], 0]
        flat = yc + (yk - yc) * np.clip((x / xk - fx) / (1 - fx), 0, 1)
        P[:, c[r], 1] += (flat - P[:, c[r], 1]) * w
    # the front wings are flat-topped and stand clear of the tyres, with one steep fold down to the bonnet
    wf = _sm((zs - 0.62) / 0.12) * _sm((2.30 - zs) / 0.30)
    for r, f, y in (("t1", 0.735, yk), ("t1b", 0.640, yc)):
        P[:, c[r], 0] += (f * xk - P[:, c[r], 0]) * wf
        P[:, c[r], 1] += (y - P[:, c[r], 1]) * wf
    # one hard fold low along the side; the door is hollowed out towards the intake behind it
    mid = between(zs, -g.wz + car.ra - 0.02, g.wz - car.ra + 0.05, 0.25)
    P[:, c["s1"], 0] -= 0.030 * mid
    P[:, c["s3"], 0] -= 0.006 * mid
    P[:, c["s4"], 0] -= 0.016 * mid
    P[:, c["sh"], 0] -= 0.012 * mid
    hol = _sm((0.30 - zs) / 1.10) * _sm((zs + 1.02) / 0.13)
    P[:, c["s3"], 0] -= 0.050 * hol
    P[:, c["s4"], 0] -= 0.044 * hol
    P[:, c["s2"], 0] -= 0.010 * hol
    # the deck ends in a short upturned edge
    d = _sm((-2.08 - zs) / 0.14) * _sm((zs + 2.30) / 0.03)
    for r in ["k", "t1"] + top + ["c1"]:
        P[:, c[r], 1] += 0.018 * d
    np.minimum(P[:, :, 0], g.hw, out=P[:, :, 0])


def spec_wedge():
    cz = [2.392, 2.305, 0.70, -2.25, -2.285, -2.330]
    return dict(
        key="wedge", wheel="Wheel_Dish", colour=(0.78, 0.20, 0.06),
        top=[(2.40, 0.35), (2.392, 0.418, 0.004), (2.305, 0.522, 0.006), (0.70, 0.745, 0.03), (-0.29, 1.13, 0.06),
             (-0.66, 1.16, 0.3), (-1.04, 1.13, 0.06), (-1.75, 0.86, 0.05), (-2.25, 0.84, 0.006), (-2.285, 0.62, 0.010), (-2.330, 0.592, 0.006), (-2.345, 0.45)],
        bot=[(2.40, 0.35), (2.385, 0.20, 0.012), (2.2, 0.17, 0.05), (-2.15, 0.17, 0.05), (-2.33, 0.27, 0.02), (-2.345, 0.45)],
        belt=[(2.45, 0.54), (2.0, 0.66), (1.75, 0.75), (1.35, 0.785), (0.95, 0.78), (0.6, 0.77), (-0.9, 0.80), (-1.35, 0.87),
              (-1.75, 0.87), (-2.3, 0.85), (-2.45, 0.7)], wingdrop=lambda z: -0.25 * _sm((z + 2.25) / 0.15) - 0.002,
        crown=[(2.4, 0.0), (0.7, 0.02), (-0.3, 0.03), (-1.0, 0.03), (-1.75, 0.0), (-2.4, 0.0)], pc=3.2,
        ins=[0.04, 0.018, 0.0, 0.004, 0.012, 0.03],
        tumble=[(0.7, 0.9), (-1.0, 0.9), (-1.75, 0.6)], taper_f=(1.55, 0.20, 2.5), taper_r=(-1.6, 0.07, 2.5),
        bow=[(2.45, 0.04), (0.7, 0.05), (-0.3, 0.04), (-0.7, 0.0), (-1.75, -0.02), (-2.45, -0.03)],
        bump_f=0.42, bump_r=0.606, cowl=0.70, hdr_f=-0.29, hdr_r=-1.04, rear_base=-1.75, bon_f=2.26, under=(2.2, -2.15),
        sg_rear=-1.15, boot_glass=False, boot=(-1.79, -2.22), arch_clear=0.04, flare=0.02, f2=0.5, sail=0.16, well=0.29,
        dzmax=0.17, arch_n=13, xrows={"t1b": 0.78}, sculpt=sculpt_wedge,
        crease={"s2": (-2.3, 2.35), "sh": (-2.24, 2.28), "k": (-2.24, 2.28), "t1b": (-9, 9), "t1": (0.74, 2.20)}, crease_z=cz,
        extra_z=lambda L: [] if L else cz + [-0.905, -0.95, -1.02])


def details_wedge(car):
    # one black slot right across the nose; at each end two square reflectors and the indicator (nothing pops up)
    t = [(-0.775, 0.502), (-0.42, 0.506), (0.42, 0.506), (0.775, 0.502)]
    b = [(-0.775, 0.436), (-0.42, 0.436), (0.42, 0.436), (0.775, 0.436)]
    if car.lod == 0:
        car.pocket(F, t, b, (0, 0, -0.060), both=False, zlim=(1.8, 3))
    else:
        car.pocket(F, [(-0.42, 0.506), (0.42, 0.506)], [(-0.42, 0.436), (0.42, 0.436)], (0, 0, 0), both=False, zlim=(1.8, 3), far=BLACK)
        car.pocket(F, [(0.43, 0.506), (0.69, 0.503)], [(0.43, 0.436), (0.69, 0.436)], (0, 0, 0), floor=("Lights_Head", "light_head"), zlim=(1.8, 3), far=("Lights_Head", "light_head"))
        car.pocket(F, [(0.70, 0.503), (0.775, 0.502)], [(0.70, 0.436), (0.775, 0.436)], (0, 0, 0), floor=("Lights_Indicator", "light_ind"), zlim=(1.8, 3), far=("Lights_Indicator", "light_ind"))
    if car.lod == 0:
        for x0, x1 in ((0.435, 0.558), (0.568, 0.688)):
            tt, bb = box2(x0, x1, 0.443, 0.497)
            reflector(car, rpoly(sub(tt, bb, 0, 1, 0, 1), 0.006, 1), back=0.004, depth=0.026, core=0.55)
        tt, bb = box2(0.700, 0.766, 0.443, 0.496)
        lens(car, "ind", F, rpoly(sub(tt, bb, 0, 1, 0, 1), 0.006, 1), back=0.004)
        el(car, "trim_black", F, [(-0.415, 0.478), (0, 0.478), (0.415, 0.478)], [(-0.415, 0.464), (0, 0.464), (0.415, 0.464)], (0, 0, -0.010), 4)
    # low intake in three parts over a square splitter
    t, b = [(-0.30, 0.300), (0.30, 0.300)], [(-0.34, 0.215), (0.34, 0.215)]
    car.pocket(F, t, b, (0, 0, -0.09), both=False, zlim=(1.8, 3), far=BLACK)
    bars(car, F, t, b, (0, 0, -0.030), 2, fill=0.25, n=4)
    t, b = [(0.345, 0.300), (0.655, 0.300)], [(0.385, 0.215), (0.625, 0.215)]
    car.pocket(F, t, b, (0, 0, -0.09), zlim=(1.8, 3), far=BLACK)
    bars(car, F, t, b, (0, 0, -0.030), 2, fill=0.25, n=3, both=True)
    car.lip("Body", "trim_black", 0.186, 0.030, 0.020, 1, ang=(-72, 72), n=18)
    # two outlets in the flat of the bonnet
    t, b = [(0.17, 1.545), (0.45, 1.545)], [(0.19, 1.435), (0.43, 1.435)]
    car.pocket("top", t, b, (0, -0.035, 0), floor=("Bonnet", "trim_black"), lodn=1)
    if car.lod == 0:
        for sd in (1, -1):
            for k in range(3):
                z = 1.528 - 0.034 * k
                car.patch("Bonnet", "trim_black", "top", [(sd * 0.18, z), (sd * 0.44, z)], [(sd * 0.185, z - 0.018), (sd * 0.435, z - 0.018)], n=2, push=(0, -0.006, 0), both=False, wall=True)
    # the side intake: the door's hollow runs into a tall opening that follows the arch, with three blades in it
    arch = lambda y: -car.g.wz + math.sqrt(max((car.ra + 0.035) ** 2 - (y - car.g.wr) ** 2, 0))
    ys = [0.735, 0.67, 0.58, 0.47]
    # (polylines run down the front and the back edge)
    front = [(-0.888, y) for y in ys]
    back = [(max(arch(y), -1.130), y) for y in ys]
    car.pocket("side", front, back, (-0.085, 0, 0.0), zlim=(-1.3, -0.862), lodn=2, far=BLACK)
    for k in range(3):
        y = 0.685 - 0.066 * k
        el(car, "trim_black", "side", [(-0.890, y), (max(arch(y), -1.12) + 0.004, y + 0.010)], [(-0.890, y - 0.012), (max(arch(y - 0.012), -1.12) + 0.004, y - 0.002)], (-0.022, 0, 0), 2, both=True)
    # a scoop in the sill below it
    t, b = [(-0.882, 0.355), (-0.936, 0.355)], [(-0.882, 0.235), (-0.936, 0.235)]
    car.pocket("side", t, b, (-0.045, 0, 0), zlim=(-1.3, -0.862), lodn=1)
    # the tail: a black panel under the edge of the deck with two six-sided lamps a side, square indicator and reversing lamp
    t, b = [(-0.755, 0.797), (0, 0.800), (0.755, 0.797)], [(-0.755, 0.645), (0, 0.645), (0.755, 0.645)]
    car.pocket(R, t, b, (0, 0, 0.040), both=False, zlim=(-3, -1.9), far=BLACK, minn=0.05)
    hex_tail(car, 0.576, 0.720, 0.073)
    hex_tail(car, 0.424, 0.720, 0.073)
    tt, bb = box2(0.660, 0.735, 0.667, 0.775)
    lens(car, "ind", R, rpoly(sub(tt, bb, 0, 1, 0, 1), 0.008, 1), back=0.012)
    tt, bb = box2(0.272, 0.338, 0.667, 0.775)
    lens(car, "rev", R, rpoly(sub(tt, bb, 0, 1, 0, 1), 0.008, 1), back=0.012)
    if car.lod == 2:      # the far model keeps a red block a side
        car.rect("Lights_Tail", "light_tail", R, 0.565, 0.720, 0.28, 0.11, n=1, m=1)
    if car.lod == 0:
        for k in range(5):
            y = 0.665 + 0.0275 * k
            el(car, "trim_black", R, [(-0.235, y + 0.006), (0.235, y + 0.006)], [(-0.235, y - 0.006), (0.235, y - 0.006)], (0, 0, 0.012), 3)
    # deep finned undertray opening between the pipes
    t, b = [(-0.62, 0.372), (0, 0.376), (0.62, 0.372)], [(-0.70, 0.262), (0, 0.255), (0.70, 0.262)]
    car.pocket(R, t, b, (0, 0, 0.09), both=False, zlim=(-3, -1.9), far=BLACK)
    fins(car, R, -0.26, 0.26, 0.262, 0.368, (0, 0, 0.004), 4, w=0.016)
    fins(car, R, 0.54, 0.54, 0.268, 0.366, (0, 0, 0.004), 1, w=0.016)
    fins(car, R, -0.54, -0.54, 0.268, 0.366, (0, 0, 0.004), 1, w=0.016)
    # the engine cover: a deep well with body-coloured slats
    t, b = [(-0.55, -1.835), (0, -1.835), (0.55, -1.835)], [(-0.55, -2.165), (0, -2.165), (0.55, -2.165)]
    car.pocket("top", t, b, (0, -0.045, 0), floor=("Boot", "trim_black"), both=False, lodn=1)
    if car.lod == 0:
        for k in range(5):
            z = -1.868 - 0.060 * k
            car.patch("Boot", "paint", "top", [(-0.546, z), (0, z), (0.546, z)], [(-0.546, z - 0.034), (0, z - 0.034), (0.546, z - 0.034)], n=2, push=(0, -0.003, 0), both=False, wall=True)   # (push must point in: the slat's sides follow it)
    car.skirt("trim_black", 0.150, 0.205, 0.016)
    car.plates(0.362, 0.490)
    car.mirrors2("paint", y_up=0.03, size=(0.19, 0.092, 0.10), rake=0.6)
    pull_handle(car, dy=-0.070, w=0.15, h=0.042)
    car.wipers(rear=False)
    car.exhaust_at((-0.385, 0.21, -2.34005), [-0.385, 0.385], 0.034, twin=True)
    car.interior(seats=2)


# ============================================================================================ gt

def sculpt_gt(car, zs, P, c):
    g = car.g
    bell = lambda z0, w: np.exp(-((zs - z0) / w) ** 2)
    rear, front = bell(-g.wz, 0.42), bell(g.wz, 0.42)
    mid = between(zs, -g.wz + 0.10, g.wz - 0.10, 0.80)
    # the flank is drawn in between the wheels; the hips stand out over them
    for r, d in (("s1", 0.030), ("s2", 0.062), ("s3", 0.058), ("s4", 0.040), ("sh", 0.026)):
        P[:, c[r], 0] -= d * mid
    P[:, c["sh"], 0] += 0.028 * rear + 0.016 * front
    P[:, c["s4"], 0] += 0.006 * rear + 0.004 * front
    # a long power bulge on the bonnet between two sharp lines
    b = between(zs, car.zones["cowl"], car.zones["bonF"] + 0.02, 0.55)
    P[:, c["t2"], 1] += 0.013 * b
    P[:, c["t3"], 1] += 0.010 * b
    P[:, c["c1"], 1] += 0.008 * b
    P[:, c["t1b"], 1] -= 0.005 * b
    # the boot lid turns up at its edge
    d = _sm((-1.94 - zs) / 0.22) * _sm((zs + 2.245) / 0.035)
    for r, h in (("k", 0.010), ("t1", 0.016), ("t1b", 0.018), ("t2", 0.020), ("t3", 0.020), ("c1", 0.020)):
        P[:, c[r], 1] += h * d
    np.minimum(P[:, :, 0], g.hw, out=P[:, :, 0])


def spec_gt():
    cz = [-2.205, -2.272]
    return dict(
        key="gt", wheel="Wheel_Alloy5", colour=(0.06, 0.15, 0.36),
        top=[(2.33, 0.40), (2.318, 0.53, 0.03), (2.235, 0.665, 0.07), (1.4, 0.80, 0.35), (0.60, 0.84, 0.12), (-0.22, 1.26, 0.28),
             (-0.6, 1.29, 0.4), (-0.99, 1.26, 0.34), (-1.84, 0.93, 0.16), (-2.205, 0.89, 0.015), (-2.258, 0.680, 0.03), (-2.284, 0.640, 0.02), (-2.29, 0.50)],
        bot=[(2.33, 0.40), (2.32, 0.22, 0.03), (2.15, 0.17, 0.06), (-2.1, 0.18, 0.06), (-2.28, 0.28, 0.03), (-2.29, 0.50)],
        belt=[(2.4, 0.62), (1.9, 0.76), (1.34, 0.84), (0.8, 0.82), (0.3, 0.82), (-0.8, 0.86), (-1.34, 0.94), (-1.9, 0.91),
              (-2.4, 0.80)], wingdrop=lambda z: -0.1 * _sm((2.28 - z) / 0.25) * _sm((z + 2.24) / 0.25),
        crown=[(2.4, 0.0), (1.4, 0.0), (0.6, 0.03), (-0.2, 0.045), (-1.0, 0.045), (-1.84, 0.02), (-2.4, 0.01)], pc=2.6,
        tumble=[(0.6, 0.55), (-1.0, 0.6), (-1.84, 0.5)], taper_f=(1.5, 0.22, 2.7), taper_r=(-1.5, 0.14, 2.6), ins=[0.035, 0.020, 0.008, 0.0, 0.008, 0.035],
        bow=[(2.4, 0.07), (1.9, 0.05), (0.6, 0.07), (-0.2, 0.05), (-0.7, 0.0), (-1.0, -0.03), (-1.84, -0.05), (-2.4, -0.05)],
        bump_f=0.522, bump_r=0.640, cowl=0.60, hdr_f=-0.22, hdr_r=-0.99, rear_base=-1.84, bon_f=2.19, under=(2.15, -2.1),
        sg_rear=-1.25, boot_glass=False, boot=(-1.88, -2.20), arch_clear=0.055, flare=0.022, sail=0.14, well=0.36,
        dzmax=0.215, arch_n=15, xrows={"t1b": 0.8}, sculpt=sculpt_gt,
        crease={"t2": (0.65, 2.18), "s4": (-2.2, -0.50)}, crease_z=[-2.205], extra_z=lambda L: [] if L else cz)


def details_gt(car):
    # thin blade lamps: two reflectors side by side and the indicator drawn out to a point round the corner
    top = [(0.395, 0.658), (0.52, 0.664), (0.64, 0.660), (0.765, 0.638)]
    bot = [(0.415, 0.592), (0.52, 0.580), (0.64, 0.576), (0.750, 0.585)]
    car.pocket(F, top, bot, (-0.012, 0, -0.055), zlim=(1.7, 3), far=("Lights_Head", "light_head"), back=True)
    reflector(car, rpoly(sub(top, bot, 0.05, 0.345, 0.12, 0.88, 1), 0.010, 1), back=0.010, depth=0.028, core=0.52)
    reflector(car, rpoly(sub(top, bot, 0.375, 0.665, 0.10, 0.88, 1), 0.010, 1), back=0.010, depth=0.028, core=0.52)
    lens(car, "ind", F, rpoly(sub(top, bot, 0.70, 0.955, 0.12, 0.88, 1), 0.008, 1), back=0.010)
    # one wide low mouth, narrower at the foot, split by a painted bar; fine mesh behind
    t = [(-0.555, 0.492), (-0.36, 0.508), (0, 0.512), (0.36, 0.508), (0.555, 0.492)]
    b = [(-0.440, 0.272), (-0.32, 0.256), (0, 0.252), (0.32, 0.256), (0.440, 0.272)]
    car.pocket(F, t, b, (0, 0, -0.095), both=False, zlim=(1.7, 3), far=BLACK)
    el(car, "paint", F, [(-0.515, 0.425), (0, 0.434), (0.515, 0.425)], [(-0.500, 0.396), (0, 0.404), (0.500, 0.396)], (0, 0, -0.010), 8)
    bars(car, F, [(-0.42, 0.392), (0, 0.398), (0.42, 0.392)], [(-0.40, 0.268), (0, 0.262), (0.40, 0.268)], (0, 0, -0.045), 3, fill=0.34, n=2)
    fins(car, F, -0.45, 0.45, 0.425, 0.500, (0, 0, -0.050), 5, w=0.008)
    # an intake at each corner, with a blade
    t, b = [(0.605, 0.405), (0.675, 0.425), (0.735, 0.420)], [(0.585, 0.285), (0.665, 0.268), (0.720, 0.285)]
    car.pocket(F, t, b, (-0.045, 0, -0.070), zlim=(1.7, 3))
    el(car, "trim_black", F, [(0.600, 0.352), (0.725, 0.362)], [(0.598, 0.336), (0.722, 0.346)], (-0.006, 0, -0.014), 3, both=True)
    car.lip("Body", "trim_black", lambda a: 0.190 + 0.020 * (abs(a) / 75) ** 2, 0.024, 0.022, 1, ang=(-65, 65), n=8)
    # the upright vent behind the front wheel
    t, b = [(0.735, 0.690), (0.792, 0.700)], [(0.725, 0.500), (0.770, 0.500)]
    car.pocket("side", t, b, (-0.034, 0, 0), zlim=(0.5, 1.0), lodn=1)
    for k in range(4):
        y = 0.655 - 0.042 * k
        el(car, "trim_black", "side", [(0.732, y + 0.006), (0.784, y + 0.012)], [(0.731, y - 0.006), (0.782, y)], (-0.006, 0, 0), 1, both=True)
    # straight slim lamps on the tail
    top = [(0.275, 0.812), (0.46, 0.812), (0.64, 0.808), (0.800, 0.798)]
    bot = [(0.285, 0.748), (0.46, 0.744), (0.64, 0.742), (0.790, 0.742)]
    car.pocket(R, top, bot, (-0.010, 0, 0.045), zlim=(-3, -1.7), far=("Lights_Tail", "light_tail"), back=True)
    lens(car, "rev", R, rpoly(sub(top, bot, 0.03, 0.150, 0.14, 0.86), 0.006, 1), back=0.008)
    lens(car, "tail", R, rpoly(sub(top, bot, 0.175, 0.455, 0.14, 0.86, 2), 0.006, 1), back=0.008)
    lens(car, "tail", R, rpoly(sub(top, bot, 0.480, 0.760, 0.14, 0.86, 2), 0.006, 1), back=0.008)
    lens(car, "ind", R, rpoly(sub(top, bot, 0.785, 0.965, 0.14, 0.86), 0.006, 1), back=0.008)
    # a dark diffuser right across, a pipe at each end
    t = [(-0.765, 0.360), (-0.56, 0.425), (0, 0.432), (0.56, 0.425), (0.765, 0.360)]
    b = [(-0.755, 0.262), (-0.56, 0.245), (0, 0.240), (0.56, 0.245), (0.755, 0.262)]
    car.pocket(R, t, b, (0, 0, 0.080), both=False, zlim=(-3, -1.7), far=BLACK)
    fins(car, R, -0.40, 0.40, 0.250, 0.418, (0, 0, 0.004), 5, w=0.015)
    car.skirt("paint", 0.158, 0.222, 0.018, kick=0.02)
    car.arch_lip("paint", 0.010, 0.050, inset=0.004, n=11)
    flap(car, 1, -1.62, 0.775, 0.058)
    car.plates(0.345, 0.560)
    car.mirrors2("paint", y_up=0.02, size=(0.19, 0.105, 0.11))
    pull_handle(car)
    car.wipers(rear=False)
    car.exhaust_at((-0.675, 0.3, -2.27247), [-0.675, 0.675], 0.046)
    car.interior(seats=4, rear_z=-1.45, rear_low=True)


HINGE = {      # bonnet and boot pivots, exactly where batch 1 had them
    "fiesta": {"Bonnet": (0.0, 0.96220124, 0.94999999), "Boot": (0.0, 1.39846373, -1.41999996)},
    "wedge": {"Bonnet": (0.0, 0.75097799, 0.69999999), "Boot": (0.0, 0.86132509, -1.78999996)},
    "gt": {"Bonnet": (0.0, 0.85312706, 0.60000002), "Boot": (0.0, 0.92912418, -1.88)},
}
SPECS = {"fiesta": spec_fiesta, "wedge": spec_wedge, "gt": spec_gt}
DETAILS = {"fiesta": details_fiesta, "wedge": details_wedge, "gt": details_gt}


# ============================================================================================ build, export, preview

def build_lod(key, lod):
    car = C.Car(SPECS[key](), lod)
    for node, at in HINGE[key].items():
        car.origins[node] = np.array(at)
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


def build(key, quick=False, only=None):
    log("== " + key)
    C.reset()
    spec = SPECS[key]()
    car = build_lod(key, 0)
    obs = car.make()
    counts = car.tris()
    log("  LOD0 %d tris: %s" % (sum(counts.values()), ", ".join("%s %d" % kv for kv in counts.items())))
    g = car.g
    log("  stations %d; doors %s" % (len(car.zs), "; ".join("%s z %.3f..%.3f hinge x %.3f" % (d["node"], d["z0"], d["z1"], d["hinge"][0]) for d in car.doors)))
    V = np.array([p for pt in car.parts.values() for p in pt.v])
    log("  extent x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f (game hw %.3f len %.2f roof %.2f); shell |x| max %.3f" % (
        *[f(V[:, a]) for a in range(3) for f in (np.min, np.max)], g.hw, g.len, g.roof_top, np.abs(car.P[..., 0]).max()))
    log("  origins " + "; ".join("%s %s" % (k, np.round(v, 3)) for k, v in car.origins.items() if not k.startswith("Door")))
    log("  seat driver %s; exhaust tip %s" % (np.round(g.seat(-1.0), 3), np.round(car.tip, 3)))
    wheels = C.fit_wheels(car, spec["wheel"])
    meshes = [o for o in obs.values() if o.type == "MESH"]
    lods = {}
    if not quick:
        img = C.bake_ao(car, meshes + wheels, "car_%s_ao" % key, samples=96, dist=0.8, floor=0.22, gain=1.12, gamma=1.15)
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
    for m in bpy.data.materials:      # quick previews show any face that is wound the wrong way as a hole
        m.use_backface_culling = quick
    # Cycles on the processor, so a graphics card busy with other builds does not hold it up
    RND.setup_scene(res=(960, 600), engine="CYCLES", samples=12 if quick else 32)
    bpy.context.scene.cycles.device = "CPU"
    bpy.context.scene.cycles.denoiser = "OPENIMAGEDENOISE"
    bpy.context.scene.cycles.denoising_use_gpu = False
    w1 = C.fit_wheels(car, spec["wheel"], "_w1_", 1)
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
             ("cab", 0, (-1.0, 0.15, 0.40), 0.50 * L, 35, (-0.2, 0.0, 0.75)), ("flank", 0, (1.0, 0.45, 0.30), 0.62 * L, 50, (0.7, 0.55, 0.55)),
             ("top", 0, (0.5, -0.9, 1.1), 1.6 * L, 50, False), ("topr", 0, (0.5, 0.9, 1.1), 1.6 * L, 50, False)]
    paths = []
    if only:
        shots = [x for x in shots if x[0] in only]
    for name, k, d, dist, lens_, door in shots:
        show(k)
        op = door is True or name == "cab"
        if op:
            obs["Door_FR"].rotation_euler = (0, 0, math.radians(60))
        p = os.path.join(C.TMP, "car_%s_%s.png" % (key, name))
        RND.shoot(p, door if isinstance(door, tuple) else tgt, d, dist, lens=lens_)
        if op:
            obs["Door_FR"].rotation_euler = (0, 0, 0)
        paths.append(p)
    if only:
        return
    pv = C.TMP if quick else C.PREVIEWS
    tile(paths[:8], os.path.join(pv, "car_%s.png" % key), 4)
    tile(paths[8:], os.path.join(pv, "car_%s_detail.png" % key), 3 if len(paths[8:]) == 6 else 2)
    log("  previews car_%s.png, car_%s_detail.png" % (key, key))


def sheet():
    """Batch 1 on the left of each pair, the rebuild on the right."""
    paths = [os.path.join(d, "car_%s_%s.png" % (k, v)) for k in KEYS for v in ("f34", "r34") for d in (OLD, C.TMP)]
    miss = [p for p in paths if not os.path.exists(p)]
    if miss:
        log("no contact sheet, missing", miss)
        return
    tile(paths, os.path.join(C.PREVIEWS, "car_set_f.png"), 4)
    log("contact sheet car_set_f.png")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    C.log_to(os.path.join(C.TMP if "quick" in args else HERE, "car_build_f.log"))
    keys = [a for a in args if a in SPECS] or KEYS
    try:
        if "sheet" not in args:
            for k in keys:
                build(k, "quick" in args, [a[1:] for a in args if a[0] == "+"])
        if "quick" not in args:
            sheet()
    except Exception:
        import traceback
        log(traceback.format_exc())
    log("DONE")