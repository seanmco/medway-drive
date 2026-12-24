# Medway Drive car bodies, set d: estate, police, executive (docs/CAR_BODIES_d.md).
#
#   blender-launcher.exe --background --python <abs>/tools/blender/car_build_d.py [-- key ... [quick] [sheet] [wheels]]
# Log: tools/blender/car_build_d.log, ends "DONE". "quick": previews only (no bake, no export). "sheet": only the
# contact sheet. "wheels": only assets/models/car_wheels_d.glb.
#
# Writes assets/models/car_<key>.glb, _lod1.glb, _lod2.glb, car_wheels_d.glb, assets/textures/car/car_<key>_ao.png
# and tools/blender/previews/car_<key>.png, car_set_d.png. The game's hard points come from car_common_d.Game.
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_common_d as C
import car_kit_d as K
from car_kit_d import CarD, arc, box2, clip2, word, loft, rrect, LAMP
import char_render as RND
from car_common_d import log

KEYS = ["estate", "police", "executive"]
ROW_X = {"t2a": 0.74, "f0": 0.42, "f1": 0.8}


def narrow_boot(z_split):
    """The tailgate / boot lid is full width above z_split (the deck or window) and stops short of the lamps
    below it, so the lamps stay on the body when it opens."""
    def f(car, zm, kind, lowtag, sx):
        c = car.classify0(zm, kind, lowtag, sx)
        zl = car.doors[2]["z0"]
        if kind == "glass" and c[1] == "paint" and zl - 0.045 < zm < zl:
            return ("Body", "trim_black", "body")      # the post behind the rear door
        if c[2] == "boot" and zm < z_split and lowtag in ("k", "t1"):
            return ("Body", "paint", "body")
        return c
    return f


def dome(amount, z0, z1):
    """Raise the middle of the bonnet between two creases (rows t2a), fading out at z0 and z1."""
    def f(car, tag, zs):
        w = {"t2": 1.0, "t3": 1.0, "c1": 1.0}.get(tag, 0.0)
        return amount * w * C._sm((zs - z0) / 0.12) * C._sm((z1 - zs) / 0.35)
    return f


# ============================================================================================ estate and police
def spec_estate():
    return dict(
        key="estate", wheel="Wheel_Vee7", colour=(0.36, 0.45, 0.52),
        top=[(2.215, 0.43), (2.205, 0.60, 0.02), (2.135, 0.775, 0.06), (1.11, 0.94, 0.12), (0.225, 1.42, 0.28), (-0.6, 1.465, 0.5),
             (-1.99, 1.43, 0.10), (-2.20, 1.0, 0.06), (-2.245, 0.90, 0.03), (-2.265, 0.62, 0.02), (-2.285, 0.50)],
        bot=[(2.215, 0.43), (2.205, 0.25, 0.03), (2.09, 0.185, 0.06), (-2.15, 0.20, 0.06), (-2.275, 0.32, 0.03), (-2.285, 0.50)],
        belt=[(2.3, 0.75), (1.8, 0.80), (1.39, 0.855), (1.0, 0.865), (0.6, 0.88), (-1.5, 0.93), (-2.1, 0.95), (-2.3, 0.90)],
        crown=[(2.3, 0.02), (1.1, 0.035), (0.1, 0.05), (-1.9, 0.05), (-2.2, 0.03), (-2.3, 0.02)],
        tumble=[(1.0, 0.32), (-1.4, 0.32), (-2.0, 0.36), (-2.3, 0.3)], taper_f=(1.5, 0.10, 2.2), taper_r=(-1.5, 0.05, 2.4),
        corner_f=(0.12, 0.125), corner_r=(0.07, 0.09), bow=[(2.3, 0.13), (1.9, 0.12), (1.1, 0.07), (0.2, 0.05), (-0.6, 0.0), (-1.9, -0.04), (-2.05, -0.06), (-2.3, -0.06)],
        ins=[0.035, 0.012, 0.004, 0.0, 0.0, 0.040], side=[0.035, 0.013, 0.018, 0.020, 0.0], mid_y=0.47, line_y=[(2.2, 0.79), (1.39, 0.80), (-1.39, 0.845), (-2.3, 0.855)],
        skip_rows=("g1",), bow_pow=3.0, bow_x1=0.075, crease_rows=("s4", "t2a"), xrows=ROW_X, top_dy=dome(0.012, 1.16, 2.2), flare=0.02,
        lean=[(-1.46, 0.0), (-1.90, 0.17), (-1.95, 0.17), (-2.06, 0.0)],
        bump_f=0.565, bump_r=0.60, cowl=1.11, hdr_f=0.225, hdr_r=-1.99, rear_base=-2.19, bon_f=2.10, under=(2.09, -2.15),
        tip=(0.007, 0.005), hard=0.002, sg_rear=-1.90, scuttle=0.06, dzmax=0.19, sail=0.12, pw=0.05, classify=narrow_boot(-2.165),
        extra_z=lambda L: [2.13, 2.165, 2.19, -2.22, -2.255, -2.275] if L == 0 else ([2.165, -2.25] if L == 1 else []))


def lamp_bay(car, view, top, bot, depth, n=6, floor="trim_black", wall="trim_black", nodes=("Body",), lip=0.0):
    car.hole("Lights_Head" if view == "front" else "Lights_Tail", view, top, bot, depth, nodes=nodes, wall=wall, floor=floor, n=n, m=2, lip=lip)


def side_glass_trim(car, mat, z0, z1, top=True, bottom=True):
    if bottom:
        car.ribbon(mat, "s4", 0.86, "sh", 0.03, z0, z1, off=0.004)
    if top:
        car.ribbon(mat, "g2", 0.02, "g2", 0.30, z0, z1, off=0.004)


def estate_common(car, rail="trim_black", mirror="paint"):
    side_glass_trim(car, "trim_black", -1.88, 0.98)
    car.rails(0.02, -1.80, rail)
    car.lipwing("Boot", -2.0, 0.60, 0.13, 0.012, rise=0.0)
    car.mirrors2(mirror)
    car.handles2("paint")
    car.wipers()
    if car.key != "police":
        car.fin(-1.72)


def details_estate(car):
    L0 = car.lod == 0
    # lamps: upright five-sided bays, two square units side by side over an amber strip
    t, b = [(0.455, 0.715), (0.60, 0.72), (0.755, 0.725)], [(0.485, 0.60), (0.61, 0.60), (0.765, 0.615)]
    lamp_bay(car, "front", t, b, 0.045)
    for cx in (0.545, 0.665):
        car.lamp("head", "front", *box2(cx, 0.677, 0.095, 0.055), floor=0.045, height=0.026, n=2)
    car.lamp("ind", "front", [(0.51, 0.637), (0.745, 0.642)], [(0.515, 0.614), (0.748, 0.624)], floor=0.045, height=0.02, n=4)
    # one narrow slot between them, with a painted blade; a square lower mouth with fog pockets
    t, b = [(-0.40, 0.70), (0.0, 0.705), (0.40, 0.70)], [(-0.385, 0.622), (0.0, 0.622), (0.385, 0.622)]
    car.hole("Body", "front", t, b, 0.05, lip=0.010, both=False, n=8)
    if L0:
        car.solid("Body", "paint", "front", [(-0.41, 0.672), (0.41, 0.672)], [(-0.41, 0.650), (0.41, 0.650)], n=8, d0=0.012, d1=0.03, both=False)
    t, b = [(-0.54, 0.395), (0.54, 0.395)], [(-0.50, 0.245), (0.50, 0.245)]
    t = [(-0.54, 0.395), (0.0, 0.395), (0.54, 0.395)]
    b = [(-0.50, 0.245), (0.0, 0.240), (0.50, 0.245)]
    car.hole("Body", "front", t, b, 0.07, lip=0.016, both=False, n=8, layer=0)
    if L0:
        for y in (0.285, 0.322, 0.359):
            car.solid("Body", "trim_black", "front", [(-0.54, y + 0.008), (0.54, y + 0.008)], [(-0.54, y - 0.008), (0.54, y - 0.008)], n=8, d0=0.03, d1=0.055, both=False)
        for x in (0.27,):
            car.solid("Body", "trim_black", "front", *box2(x, 0.32, 0.016, 0.16), n=1, d0=0.026, d1=0.06)
    t, b = [(0.60, 0.385), (0.67, 0.39), (0.735, 0.395)], [(0.585, 0.27), (0.67, 0.27), (0.735, 0.285)]
    car.hole("Body", "front", t, b, 0.05, lip=0.012, n=3)
    car.lamp("head", "front", *arc(0.665, 0.33, 0.036, 6), floor=0.058, height=0.03, n=6)
    # tail: upright stacks on the corners, the plate in a pressed recess on the tailgate
    t, b = [(0.655, 0.945), (0.73, 0.945), (0.785, 0.94)], [(0.655, 0.64), (0.73, 0.64), (0.80, 0.645)]
    lamp_bay(car, "rear", t, b, 0.03, n=3)
    for (y0, y1), kd in (((0.86, 0.935), "tail"), ((0.795, 0.85), "ind"), ((0.71, 0.785), "tail"), ((0.655, 0.70), "rev")):
        car.lamp(kd, "rear", [(0.665, y1), (0.775, y1)], [(0.665, y0), (0.788, y0)], floor=0.03, height=0.022, n=3, rim="trim_black")
    car.hole("Boot", "rear", [(-0.33, 0.845), (0.33, 0.845)], [(-0.30, 0.685), (0.30, 0.685)], 0.014, nodes=("Boot",), wall="paint", floor="paint", both=False, n=4) if L0 else None
    if L0:
        car.solid("Boot", "chrome", "rear", [(-0.31, 0.885), (0.31, 0.885)], [(-0.31, 0.862), (0.31, 0.862)], n=4, d0=-0.012, d1=0.004, both=False)
    t, b = [(-0.62, 0.385), (0.0, 0.385), (0.62, 0.385)], [(-0.66, 0.255), (0.0, 0.255), (0.66, 0.255)]
    car.hole("Body", "rear", t, b, 0.03, lip=0.012, both=False, n=8)
    car.solid("Body", "light_tail", "rear", [(0.56, 0.455), (0.74, 0.455)], [(0.56, 0.43), (0.74, 0.43)], n=3, d0=-0.004, d1=0.004) if L0 else None
    if L0:
        for x in (0.15, 0.42):
            car.solid("Body", "trim_black", "rear", *box2(x, 0.315, 0.018, 0.11), n=1, d0=0.004, d1=0.05)
        car.solid("Body", "trim_black", "front", [(-0.62, 0.222), (0.62, 0.222)], [(-0.60, 0.200), (0.60, 0.200)], n=8, d0=-0.03, d1=0.05, both=False)
    car.plates(0.485, 0.765)
    estate_common(car)
    car.side_strip("trim_black", 0.243, 0.05, -0.93, 0.93, off=0.010)
    car.exhaust2([-0.52], 0.285, w=0.075, h=0.05)
    car.cabin("interior")


def spec_police():
    sp = spec_estate()
    sp.update(key="police", wheel="Wheel_Patrol", colour=(1, 1, 1), dzmax=0.28, strip_step=0.34, rail_n=6)   # the livery needs the triangles
    return sp


def letters(car, node, view, qs, to, sx=1, off=0.003):
    """Lettering as a film 3 mm proud of the panel (cutting it into the panel cost twice the triangles)."""
    V = np.array([-sx, 0, 0.0]) if view == "side" else K.VIEW[view]
    for q in qs:
        q = [np.array(p, float) for p in q]
        tall = car.lod == 0 and abs(q[3][1] - q[0][1]) > 0.1
        rows = [(q[0], q[1]), ((q[0] + q[3]) / 2, (q[1] + q[2]) / 2), (q[3], q[2])] if tall else [(q[0], q[1]), (q[3], q[2])]
        hits = [[car.proj(view, p[0], p[1], sx) for p in r] for r in rows]
        if any(h is None for r in hits for h in r):
            continue
        pt = car.part(node)
        for a, b in zip(hits[:-1], hits[1:]):
            pt.face([pt.vert(h[0] + h[1] * off, h[1]) for h in (a[0], a[1], b[1], b[0])], to, -V)


def put_word(car, node, view, height, u0, v0, to="police_blue", sx=1, mirror=1):
    """The word POLICE laid on the panel. (u0, v0): middle of the word."""
    if car.lod == 2:
        return
    qs, w = word("POLICE", height)
    qs = [[(u0 + mirror * (a - w / 2), v0 + (b - height / 2) * (-1 if view == "top" else 1)) for a, b in q] for q in qs]
    letters(car, node, view, qs, to, sx, 0.003 if car.lod == 0 else 0.009)


def livery(car):
    if car.sp.get("plain"):     # the copy the AO is baked against: cut panels bend a few mm and would show as spots
        return
    side_nodes = ("Body", "Door_FL", "Door_FR", "Door_RL", "Door_RR")
    # Battenburg: two rows of blocks down each side
    edges = [2.02, 1.52, 1.025, 0.56, 0.09, -0.379, -0.91, -1.44, -1.82, -2.20]
    ym, y0, y1 = (0.745, 0.60, 0.905)
    for sx in (1, -1):
        for i in range(len(edges) - 1):
            zb, za = edges[i], edges[i + 1]
            for r, (a, b) in enumerate(((ym, y1), (y0, ym))):
                car.colour(side_nodes, "side", [[(za, a), (zb, a), (zb, b), (za, b)]], "police_yellow" if (i + r) % 2 == 0 else "police_blue", sx=sx,
                           ok=lambda c: -2.21 < c[2] < 2.05)
    for d in car.doors[:2]:
        sx = 1 if d["lr"] > 0 else -1
        put_word(car, d["node"], "side", 0.20, 0.5 * (d["z0"] + d["z1"]), 0.475, sx=sx, mirror=-sx)
    put_word(car, "Bonnet", "top", 0.21, 0.0, 1.66)
    # tailgate: inverted chevrons, with the word on a plain band under the plate
    rect = [(-0.60, 0.62), (0.60, 0.62), (0.60, 1.0), (-0.60, 1.0)]
    nodes = ("Boot",) if car.lod == 0 else ("Body",)
    ok = lambda c: c[1] < 1.0 and abs(c[0]) < 0.615
    car.colour(nodes, "rear", [rect], "police_yellow", ok=ok)
    if car.lod == 2:
        return
    p, h = 0.26, 0.13
    for sd in (1, -1):
        half = [(0, 0.62), (0.60 * sd, 0.62), (0.60 * sd, 1.0), (0, 1.0)]
        for k in range(-1, 5):
            ya = 0.66 + k * p
            q = clip2([(0, ya), (0, ya + h), (0.6 * sd, ya + h - 0.6), (0.6 * sd, ya - 0.6)], half)
            if q:
                car.colour(nodes, "rear", [q], "police_blue", ("police_yellow",), ok=ok)


def details_police(car):
    L0 = car.lod == 0
    livery(car)
    # front: a full-width black visor with three round units a side... one deep mesh mouth below, black lower bumper
    t = [(-0.76, 0.70), (-0.42, 0.715), (0.0, 0.72), (0.42, 0.715), (0.76, 0.70)]
    b = [(-0.765, 0.625), (-0.42, 0.615), (0.0, 0.612), (0.42, 0.615), (0.765, 0.625)]
    car.hole("Body", "front", t, b, 0.045, both=False, n=14, lip=0.006)
    for cx, r in ((0.69, 0.030), (0.605, 0.033), (0.515, 0.033)):
        car.lamp("head", "front", *arc(cx, 0.666, r, 6), floor=0.05, height=0.03, n=6)
    car.lamp("ind", "front", [(0.40, 0.690), (0.46, 0.690)], [(0.40, 0.643), (0.46, 0.643)], floor=0.05, height=0.025, n=1)
    if L0:
        car.solid("Body", "trim_black", "front", [(-0.37, 0.640), (0.37, 0.640)], [(-0.37, 0.628), (0.37, 0.628)], n=8, d0=0.012, d1=0.05, both=False)
    # blue strobes low in the visor
    if L0:
        car.solid("Body", "light_blue", "front", *box2(0.15, 0.668, 0.065, 0.03), n=1, d0=0.018, d1=0.05)
    t, b = [(-0.44, 0.415), (0.0, 0.42), (0.44, 0.415)], [(-0.60, 0.245), (0.0, 0.24), (0.60, 0.245)]
    car.hole("Body", "front", t, b, 0.07, lip=0.012, lipmat="trim_black", both=False, n=8)
    if L0:
        for k in range(-3, 4):
            car.solid("Body", "trim_black", "front", [(0.125 * k - 0.007, 0.42), (0.125 * k + 0.007, 0.42)], [(0.16 * k - 0.007, 0.24), (0.16 * k + 0.007, 0.24)], n=1, d0=0.03, d1=0.06, both=False)
        for y in (0.30, 0.355):
            car.solid("Body", "trim_black", "front", [(-0.56, y + 0.006), (0.56, y + 0.006)], [(-0.56, y - 0.006), (0.56, y - 0.006)], n=8, d0=0.034, d1=0.055, both=False)
        car.solid("Body", "trim_black", "front", [(-0.64, 0.222), (0.64, 0.222)], [(-0.62, 0.198), (0.62, 0.198)], n=8, d0=-0.035, d1=0.05, both=False)
    t, b = [(0.60, 0.46), (0.735, 0.47)], [(0.655, 0.29), (0.74, 0.30)]
    car.hole("Body", "front", t, b, 0.04, lip=0.010, n=2)
    # tail: a flat L-shaped pair: a long red bar with amber and white under its outer end
    t, b = [(0.64, 0.90), (0.73, 0.90), (0.785, 0.895)], [(0.64, 0.715), (0.73, 0.715), (0.80, 0.72)]
    lamp_bay(car, "rear", t, b, 0.03, n=3)
    car.lamp("tail", "rear", [(0.648, 0.89), (0.777, 0.886)], [(0.648, 0.825), (0.785, 0.825)], floor=0.03, height=0.024, n=3, rim="trim_black")
    car.lamp("ind", "rear", [(0.73, 0.812), (0.785, 0.812)], [(0.73, 0.728), (0.79, 0.73)], floor=0.03, height=0.02, n=2, rim="trim_black")
    car.lamp("rev", "rear", [(0.648, 0.812), (0.718, 0.812)], [(0.648, 0.728), (0.718, 0.728)], floor=0.03, height=0.02, n=1, rim="trim_black")
    t, b = [(-0.70, 0.42), (0.0, 0.42), (0.70, 0.42)], [(-0.70, 0.25), (0.0, 0.25), (0.70, 0.25)]
    car.hole("Body", "rear", t, b, 0.025, lip=0.010, lipmat="trim_black", both=False, n=8)
    if L0:
        car.solid("Body", "light_tail", "rear", *box2(0.59, 0.37, 0.16, 0.03), n=2, d0=0.012, d1=0.03)
        car.solid("Body", "trim_black", "rear", [(-0.70, 0.62), (0.70, 0.62)], [(-0.70, 0.585), (0.70, 0.585)], n=8, d0=-0.012, d1=0.004, both=False)
    car.plates(0.49, 0.78)
    estate_common(car, mirror="paint")
    put_rear_word(car)
    car.exhaust2([-0.50], 0.29, w=0.06, h=0.06)
    lightbar(car)
    car.cabin("interior", kit=True)
    car.fold_materials("paint", "police_white")


def put_rear_word(car):
    if car.sp.get("plain"):
        return
    # POLICE across the top of the tailgate, on the glass-side edge above the plate, on its own white band
    if car.lod == 2:
        return
    node = "Boot" if car.lod == 0 else "Body"
    qs, w = word("POLICE", 0.075)
    u = lambda a: -(a - w / 2)
    band = [(-w / 2 - 0.03, 0.872), (w / 2 + 0.03, 0.872), (w / 2 + 0.03, 0.972), (-w / 2 - 0.03, 0.972)]
    ok = lambda c: c[1] < 1.0
    if car.lod == 0:
        car.colour((node,), "rear", [band], "paint", ("police_yellow", "police_blue"), ok=ok)
        letters(car, node, "rear", [[(u(a), 0.8845 + b) for a, b in q] for q in qs], "police_blue")
    else:
        car.solid(node, "paint", "rear", [band[3], band[2]], [band[0], band[1]], n=2, layer=0, both=False)
        letters(car, node, "rear", [[(u(a), 0.8845 + b) for a, b in q] for q in qs], "police_blue", off=0.021)


def lightbar(car):
    """A full-width roof bar over the B pillars: Lightbar (feet, base, clear middle), Beacon_L (+x), Beacon_R (-x)."""
    zc, hw, L = -0.16, 0.56, car.lod
    y = float(car.hi(zc)) + 0.052
    base, bl, br = car.own("Lightbar") if L == 0 else car.part("Body"), car.own("Beacon_L"), car.own("Beacon_R")
    sec = [(-0.13, 0.0), (0.13, 0.0), (0.145, 0.02), (0.125, 0.062), (0.06, 0.078), (-0.06, 0.078), (-0.125, 0.062), (-0.145, 0.02)]
    if L == 2:
        sec = [(-0.135, 0.0), (0.135, 0.0), (0.11, 0.075), (-0.11, 0.075)]
    lens = lambda x, k=1.0: [(x, y + 0.02 + b * k, zc + a * (0.6 + 0.4 * k)) for a, b in sec]
    if L < 2:
        loft(base, [[(x, y + b, zc + a) for a, b in ((-0.135, 0.0), (0.135, 0.0), (0.15, 0.012), (0.15, 0.024), (-0.15, 0.024), (-0.15, 0.012))] for x in (-hw, hw)], "trim_black")
    else:                   # far model: one dark block down to the roof, so the bar does not float
        base.box((0, y - 0.022, zc), (2 * hw - 0.1, 0.085, 0.2), "trim_black", skip=((1, 1), (1, -1)))
    if L == 1:
        for x in (-0.44, 0.44):
            base.box((x, y - 0.03, zc), (0.05, 0.08, 0.16), "trim_black", skip=((1, 1), (1, -1)))
    loft(base, [lens(-0.15), lens(0.15)], "lamp_clear", cap=(False, False))
    for pt, sg in ((bl, 1), (br, -1)):
        rg = [lens(sg * 0.155), lens(sg * (hw - 0.05))] + ([lens(sg * hw, 0.72)] if L < 2 else [])
        loft(pt, rg, "light_blue", cap=(L == 0, True))
    if L == 0:
        for sg in (1, -1):
            for x in (0.152, 0.36):
                loft(base, [[(sg * (x + d), p[1] + 0.002 * np.sign(p[1] - y - 0.05), p[2]) for p in lens(0, 1.03)] for d in (-0.006, 0.006)], "trim_black")
            x = sg * 0.44
            yr = float(car.proj("top", x, zc)[0][1])
            base.box((x, (y + yr) / 2, zc), (0.05, y - yr + 0.03, 0.16), "trim_black")
        c = np.array([0.36, y + 0.05, zc])
        car.origins["Beacon_L"], car.origins["Beacon_R"] = c, c * np.array([-1, 1, 1])
        car.origins["Lightbar"] = np.array([0.0, y, zc])


# ============================================================================================ executive
def spec_executive():
    return dict(
        key="executive", wheel="Wheel_Fan12", colour=(0.50, 0.49, 0.47),
        top=[(2.35, 0.44), (2.34, 0.60, 0.02), (2.275, 0.765, 0.06), (1.12, 0.945, 0.14), (0.16, 1.395, 0.30), (-0.45, 1.438, 0.6),
             (-1.15, 1.395, 0.35), (-2.03, 1.03, 0.14), (-2.335, 1.0, 0.03), (-2.375, 0.70, 0.02), (-2.41, 0.50)],
        bot=[(2.35, 0.44), (2.34, 0.24, 0.03), (2.22, 0.175, 0.06), (-2.25, 0.185, 0.06), (-2.40, 0.30, 0.03), (-2.41, 0.50)],
        belt=[(2.4, 0.745), (1.9, 0.81), (1.48, 0.875), (1.1, 0.88), (0.5, 0.89), (-1.5, 0.95), (-2.0, 0.975), (-2.4, 0.955)],
        crown=[(2.4, 0.02), (1.1, 0.035), (0.1, 0.05), (-1.0, 0.05), (-2.0, 0.025), (-2.4, 0.02)],
        tumble=[(1.0, 0.36), (-1.0, 0.38), (-2.0, 0.42), (-2.4, 0.3)], taper_f=(1.6, 0.10, 2.2), taper_r=(-1.6, 0.07, 2.4),
        corner_f=(0.13, 0.135), corner_r=(0.07, 0.09), bow=[(2.4, 0.14), (2.0, 0.13), (1.1, 0.08), (0.1, 0.05), (-0.5, 0.0), (-1.1, -0.03), (-2.0, -0.06), (-2.4, -0.08)],
        ins=[0.035, 0.012, 0.004, 0.0, 0.0, 0.052], side=[0.03, 0.004, 0.020, 0.023, 0.0], mid_y=0.48, line_y=[(2.3, 0.80), (1.48, 0.826), (-1.48, 0.865), (-2.4, 0.88)],
        skip_rows=("g1",), bow_pow=3.0, bow_x1=0.075, crease_rows=("s4", "s1", "t2a"), xrows=ROW_X, top_dy=dome(0.014, 1.18, 2.33), flare=0.018, arch_clear=0.055,
        bump_f=0.545, bump_r=0.655, cowl=1.12, hdr_f=0.16, hdr_r=-1.15, rear_base=-2.03, bon_f=2.235, under=(2.22, -2.25),
        tip=(0.008, 0.004), hard=0.002, sg_rear=-1.80, boot_glass=False, boot=(-2.07, -2.45), scuttle=0.06, dzmax=0.19, sail=0.13, pw=0.045, classify=narrow_boot(-2.31),
        extra_z=lambda L: [2.255, 2.295, 2.325, -2.33, -2.365, -2.395] if L == 0 else ([2.29, -2.36] if L == 1 else []))


def details_executive(car):
    L0 = car.lod == 0
    # lamps: a shallow slot each side holding a row of four small cubes; a lower amber line
    t, b = [(0.40, 0.700), (0.60, 0.712), (0.80, 0.722)], [(0.40, 0.632), (0.60, 0.628), (0.81, 0.632)]
    lamp_bay(car, "front", t, b, 0.045, n=6)
    for k in range(4):
        cx = 0.455 + 0.083 * k
        car.lamp("head", "front", *box2(cx, 0.677 + 0.004 * k, 0.062, 0.042), floor=0.045, height=0.028, n=1)
    car.lamp("ind", "front", [(0.42, 0.6475), (0.79, 0.648)], [(0.42, 0.6375), (0.795, 0.638)], floor=0.045, height=0.024, n=5)
    # a slim painted nose between them (no upper grille); the breathing is a broad low mouth that widens downwards
    t, b = [(-0.50, 0.435), (0.0, 0.44), (0.50, 0.435)], [(-0.63, 0.245), (0.0, 0.235), (0.63, 0.245)]
    car.hole("Body", "front", t, b, 0.075, lip=0.018, both=False, n=10)
    if L0:
        for k, y in enumerate((0.275, 0.313, 0.351, 0.389)):
            w = 0.62 - 0.028 * (k + 0.5)
            car.solid("Body", "chrome" if k in (1, 3) else "trim_black", "front", [(-w, y + 0.007), (w, y + 0.007)], [(-w, y - 0.007), (w, y - 0.007)], n=10, d0=0.032, d1=0.06, both=False)
        car.solid("Body", "chrome", "front", [(-0.40, 0.604), (0.40, 0.604)], [(-0.40, 0.594), (0.40, 0.594)], n=8, d0=-0.006, d1=0.004, both=False)
        car.solid("Body", "paint", "front", [(-0.68, 0.218), (0.68, 0.218)], [(-0.66, 0.192), (0.66, 0.192)], n=8, d0=-0.03, d1=0.05, both=False)
    t, b = [(0.70, 0.46), (0.765, 0.47)], [(0.735, 0.27), (0.785, 0.28)]
    car.hole("Body", "front", t, b, 0.05, lip=0.012, n=2)
    # tail: two level red blades a side, amber between, white at the inner end
    t, b = [(0.64, 0.945), (0.74, 0.945), (0.81, 0.935)], [(0.64, 0.775), (0.74, 0.775), (0.82, 0.785)]
    lamp_bay(car, "rear", t, b, 0.04, n=4)
    car.lamp("tail", "rear", [(0.65, 0.934), (0.80, 0.927)], [(0.65, 0.892), (0.803, 0.889)], floor=0.04, height=0.032, n=4, rim="trim_black")
    car.lamp("ind", "rear", [(0.70, 0.876), (0.804, 0.874)], [(0.70, 0.848), (0.806, 0.848)], floor=0.04, height=0.018, n=3, rim="trim_black")
    car.lamp("rev", "rear", [(0.65, 0.876), (0.69, 0.876)], [(0.65, 0.848), (0.69, 0.848)], floor=0.04, height=0.018, n=1, rim="trim_black")
    car.lamp("tail", "rear", [(0.65, 0.832), (0.807, 0.832)], [(0.65, 0.788), (0.81, 0.795)], floor=0.04, height=0.032, n=4, rim="trim_black")
    if L0:
        car.solid("Boot", "chrome", "rear", [(-0.60, 0.916), (0.60, 0.916)], [(-0.60, 0.902), (0.60, 0.902)], n=6, d0=-0.007, d1=0.004, both=False)
        car.hole("Boot", "rear", [(-0.32, 0.865), (0.32, 0.865)], [(-0.29, 0.705), (0.29, 0.705)], 0.014, nodes=("Boot",), wall="paint", floor="paint", both=False, n=4)
    car.lipwing("Boot", -2.215, 0.66, 0.085, 0.0, rise=0.012, thick=0.02)
    t, b = [(-0.44, 0.37), (0.0, 0.37), (0.44, 0.37)], [(-0.50, 0.25), (0.0, 0.25), (0.50, 0.25)]
    car.hole("Body", "rear", t, b, 0.03, lip=0.012, both=False, n=6)
    t, b = [(0.545, 0.375), (0.76, 0.375)], [(0.575, 0.262), (0.745, 0.262)]
    car.hole("Body", "rear", t, b, 0.045, lip=0.012, n=2)
    if L0:
        car.solid("Body", "light_tail", "rear", [(0.60, 0.475), (0.78, 0.475)], [(0.60, 0.455), (0.78, 0.455)], n=3, d0=-0.004, d1=0.004)
    car.plates(0.49, 0.785)
    side_glass_trim(car, "chrome", -1.76, 0.98, top=False)
    side_glass_trim(car, "trim_black", -1.66, 0.90, bottom=False)
    car.side_strip("chrome", lambda z: 0.262, 0.014, -0.95, 0.95, off=0.008)
    car.mirrors2("paint", size=(0.205, 0.11, 0.09))
    car.handles2("paint")
    car.wipers(rear=False)
    car.fin(-0.95)
    car.exhaust2([-0.655, 0.655], 0.318, w=0.12, h=0.062, inset=0.02)
    car.cabin("seat_tan")


C.MAT["seat_tan"] = ((0.30, 0.17, 0.095), 1, 0.0, 0.6, None)

SPECS = {"estate": spec_estate, "police": spec_police, "executive": spec_executive}
DETAILS = {"estate": details_estate, "police": details_police, "executive": details_executive}


# ============================================================================================ build, export, preview
def build_lod(key, lod, **kw):
    car = CarD(dict(SPECS[key](), **kw), lod)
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
    counts = car.tris()
    log("  LOD0 %d tris: %s" % (sum(counts.values()), ", ".join("%s %d" % kv for kv in counts.items())))
    g = car.g
    log("  stations %d; doors %s" % (len(car.zs), "; ".join("%s z %.3f..%.3f hinge x %.3f" % (d["node"], d["z0"], d["z1"], d["hinge"][0]) for d in car.doors)))
    log("  seat driver %s; exhaust tip %s (game %s)" % (np.round(g.seat(-1.0), 3), np.round(car.tip, 3), np.round(g.exhaust(), 3)))
    V = np.concatenate([np.array(p.v) for n, p in car.parts.items()])
    B = np.array(car.parts["Body"].v)
    log("  bounds x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f; body half width %.3f (hw %.3f), roof %.3f (game %.3f)" % (
        V[:, 0].min(), V[:, 0].max(), V[:, 1].min(), V[:, 1].max(), V[:, 2].min(), V[:, 2].max(), car.P[..., 0].max(), g.hw, car.P[..., 1].max(), g.roof_top))
    wheels = C.fit_wheels(car, spec["wheel"])
    meshes = [o for o in obs.values() if o.type == "MESH"]
    lods = {}
    ao = "car_%s_ao" % key
    if not quick:
        occ = [o for o in build_lod(key, 0, plain=True).make("_occ_").values() if o.type == "MESH"] if key == "police" else meshes
        img = C.bake_ao(car, occ + wheels, ao, floor=0.22, gain=1.12, gamma=1.35)
        if key == "police":
            for o in [o for o in bpy.data.objects if o.name.startswith("_occ_")]:
                bpy.data.objects.remove(o, do_unlink=True)
        C.paint_texture(img)
        C.livery_texture(img)
        C.export(os.path.join(C.MODELS, "car_%s.glb" % key), list(obs.values()), ao_file=ao + ".png")
    for lod in (1, 2):
        lc = build_lod(key, lod)
        lo = lc.make("L%d_" % lod, "glass_lod")
        lods[lod] = list(lo.values())
        log("  LOD%d %d tris, %d stations, nodes %s" % (lod, sum(lc.tris().values()), len(lc.zs), ", ".join(lo)))
        if not quick:
            C.export(os.path.join(C.MODELS, "car_%s_lod%d.glb" % (key, lod)), lods[lod], "L%d_" % lod, ao_file=ao + ".png")
    # ---- previews
    C.paint_tint(spec["colour"])
    RND.setup_scene(res=(960, 600))
    w1 = C.fit_wheels(car, spec["wheel"], "_w1_", 1)
    L = g.len
    tgt = (0, 0, 0.62)
    sets = {0: meshes + wheels, 1: lods[1], 2: lods[2]}

    def show(k):
        for kk, lst in sets.items():
            for o in lst:
                o.hide_render = kk != k
        for o in w1:
            o.hide_render = k == 0
    shots = [("f34", 0, (1.0, -1.25, 0.42), 1.6 * L, 50, False), ("r34", 0, (-1.0, 1.3, 0.42), 1.6 * L, 50, False),
             ("side", 0, (1.0, 0.0, 0.06), 2.3 * L, 70, False), ("door", 0, (-1.0, -0.9, 0.45), 1.7 * L, 50, True),
             ("front", 0, (0.0, -1.0, 0.12), 1.5 * L, 70, False), ("rear", 0, (0.0, 1.0, 0.12), 1.5 * L, 70, False),
             ("lod1", 1, (1.0, -1.25, 0.42), 1.6 * L, 50, False), ("lod2", 2, (1.0, -1.25, 0.42), 1.6 * L, 50, False),
             ("cf", 0, (0.55, -1.0, 0.22), 0.52 * L, 50, (0.35, -L * 0.45, 0.48)), ("cr", 0, (-0.7, 1.0, 0.3), 0.6 * L, 50, (-0.3, L * 0.42, 0.65)),
             ("cab", 0, (-1.0, 0.25, 0.45), 0.42 * L, 40, (-0.25, -0.15, 0.80))]
    paths = []
    for name, k, d, dist, lens, door in shots:
        show(k)
        op = door is True or name == "cab"
        if op:
            obs["Door_FR"].rotation_euler = (0, 0, math.radians(62))
        p = os.path.join(C.TMP, "car_%s_%s.png" % (key, name))
        RND.shoot(p, door if isinstance(door, tuple) else tgt, d, dist, lens=lens)
        obs["Door_FR"].rotation_euler = (0, 0, 0)
        paths.append(p)
    tile(paths[:8], os.path.join(C.PREVIEWS, "car_%s.png" % key), 4)
    tile(paths[8:], os.path.join(C.TMP, "close_%s.png" % key), 3)
    log("  preview car_%s.png" % key)


def sheet():
    paths = [os.path.join(C.TMP, "car_%s_%s.png" % (k, v)) for v in ("f34", "r34") for k in KEYS]
    if all(os.path.exists(p) for p in paths):
        tile(paths, os.path.join(C.PREVIEWS, "car_set_d.png"), 3)
        log("contact sheet car_set_d.png")


def wheels():
    C.reset()
    obs = []
    for name in K.WHEELS_D:
        for lod in (0, 1):
            pt = C.wheel_part(name, lod)
            obs.append(C.make_object(name + ("_lod1" if lod else ""), pt))
            log("  %s%s %d tris" % (name, "_lod1" if lod else "", pt.tris()))
    C.export(os.path.join(C.MODELS, "car_wheels_d.glb"), obs)


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "car_build_d.log"))
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    keys = [a for a in args if a in SPECS] or KEYS
    try:
        if "wheels" in args or not args:
            wheels()
        if "sheet" not in args and args != ["wheels"]:
            for k in keys:
                build(k, "quick" in args)
        sheet()
    except Exception:
        import traceback
        log(traceback.format_exc())
    log("DONE")
