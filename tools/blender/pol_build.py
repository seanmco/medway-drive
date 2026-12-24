# Medway Drive police vehicles: armed response car and armoured van (docs/POLICE_MODELS.md).
#
#   blender-launcher.exe --background --python <abs>/tools/blender/pol_build.py [-- response van [quick]]
# Log: tools/blender/pol_build.log, ends "DONE". "quick": previews only (no bake, no export).
#
# Writes assets/models/pol_<key>.glb, _lod1.glb, _lod2.glb, assets/textures/pol/pol_<key>_ao.png and
# tools/blender/previews/pol_<key>.png. Hard points come from CarModel.STYLES "suv" and "van" (pol_common.Game).
# Invented designs; the only word on them is POLICE.
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pol_common as C
import pol_kit as K
from pol_kit import CarD, arc, box2, clip2, word, loft
import char_render as RND
from pol_common import log

C.GAME["response"] = C.GAME["suv"]
C.MAT.update({
    "police_black": ((0.018, 0.02, 0.026), 1, 0.05, 0.4, None),
    "police_navy": ((0.012, 0.022, 0.06), 1, 0.1, 0.42, None),
    "glass_tint": ((0.012, 0.02, 0.028), 1, 0.35, 0.06, None),
})
C.AO_MATS = ["paint", "police_white", "police_blue", "police_yellow", "police_black", "police_navy"]
SIDE = ("Body", "Door_FL", "Door_FR", "Door_RL", "Door_RR", "Door_Slide")


# ============================================================================================ shared fittings

def letters(car, node, view, qs, to, sx=1, off=0.003):
    """Lettering as a film just proud of the panel."""
    V = np.array([-sx, 0, 0.0]) if view == "side" else K.VIEW[view]
    for q in qs:
        q = [np.array(p, float) for p in q]
        hits = [car.proj(view, p[0], p[1], sx) for p in q]
        if any(h is None for h in hits):
            continue
        pt = car.part(node)
        pt.face([pt.vert(h[0] + h[1] * off, h[1]) for h in hits], to, -V)


def put_word(car, node, view, height, u0, v0, to, sx=1, mirror=1):
    """The word POLICE laid on the panel, its middle at (u0, v0)."""
    if car.lod == 2 or car.sp.get("plain"):
        return
    qs, w = word("POLICE", height)
    qs = [[(u0 + mirror * (a - w / 2), v0 + (b - height / 2) * (-1 if view == "top" else 1)) for a, b in q] for q in qs]
    letters(car, node, view, qs, to, sx, 0.004 if car.lod == 0 else 0.012)


def slant_band(car, y0, y1, z0, z1, n, lean, first=0):
    """One row of n leaning blocks, yellow and blue in turn, down each side."""
    if car.sp.get("plain"):
        return
    zz = np.linspace(z1, z0, n + 1)
    for sx in (1, -1):
        for i in range(n):
            b, a = zz[i], zz[i + 1]
            car.colour(SIDE, "side", [[(a - lean / 2, y0), (b - lean / 2, y0), (b + lean / 2, y1), (a + lean / 2, y1)]],
                       "police_yellow" if (i + first) % 2 == 0 else "police_blue", sx=sx, ok=lambda c: z0 - 0.1 < c[2] < z1 + 0.1)


def chevrons(car, nodes, hw, y0, y1, pitch, width, ok):
    if car.sp.get("plain"):
        return
    car.colour(nodes, "rear", [[(-hw, y0), (0, y0), (0, y1), (-hw, y1)], [(0, y0), (hw, y0), (hw, y1), (0, y1)]], "police_yellow", ok=ok)
    if car.lod == 2:
        return
    for sd in (1, -1):
        half = [(0, y0), (hw * sd, y0), (hw * sd, y1), (0, y1)]
        for k in range(-1, 9):
            ya = y0 + 0.04 + k * pitch
            q = clip2([(0, ya), (0, ya + width), (hw * sd, ya + width - hw), (hw * sd, ya - hw)], half)
            if q:
                car.colour(nodes, "rear", [q], "police_blue", ("police_yellow",), ok=ok)


def lightbar(car, zc, hw, sweep, rise=0.052, rear=()):
    """Roof bar with its ends swept back. Lightbar (feet, tray, clear middle), Beacon_L (+x), Beacon_R (-x).
    rear: (x, z) of extra blue lamps on the roof's back corners, flashing with their own side."""
    L = car.lod
    y = float(car.hi(zc)) + rise
    base, bl, br = car.own("Lightbar") if L == 0 else car.part("Body"), car.own("Beacon_L"), car.own("Beacon_R")
    zo = lambda x: zc - sweep * max(0.0, (abs(x) - 0.16) / (hw - 0.16))
    sec = [(-0.12, 0.0), (0.12, 0.0), (0.14, 0.022), (0.10, 0.07), (-0.08, 0.082), (-0.13, 0.05)]
    if L == 2:
        sec = [(-0.13, 0.0), (0.13, 0.0), (0.10, 0.08), (-0.10, 0.08)]
    lens = lambda x, k=1.0: [(x, y + 0.022 + b * k, zo(x) + a * (0.6 + 0.4 * k)) for a, b in sec]
    if L < 2:
        loft(base, [[(x, y + b, zo(x) + a) for a, b in ((-0.13, 0.0), (0.13, 0.0), (0.15, 0.012), (0.15, 0.026), (-0.14, 0.026), (-0.14, 0.012))] for x in (-hw, -0.16, 0.16, hw)], "trim_black")
    else:
        base.box((0, y - 0.02, zc - sweep * 0.4), (2 * hw - 0.1, 0.085, 0.2), "trim_black", skip=((1, 1), (1, -1)))
    loft(base, [lens(-0.155), lens(0.155)], "lamp_clear", cap=(False, False))
    for pt, sg in ((bl, 1), (br, -1)):
        rg = [lens(sg * 0.16), lens(sg * (hw - 0.06))] + ([lens(sg * hw, 0.6)] if L < 2 else [])
        loft(pt, rg, "light_blue", cap=(L == 0, True))
        for x, z in rear:
            h = car.proj("top", sg * x, z)
            p = h[0] + np.array([0, 0.012, 0])
            if L < 2:
                base.box(p, (0.17, 0.04, 0.13), "trim_black", skip=((1, -1),))
            loft(pt, [[p + np.array([a * k, b, c * k]) for a, c in (K.rrect(0.14, 0.10, 0.03, 1) if L == 0 else [(0.07, 0.05), (-0.07, 0.05), (-0.07, -0.05), (0.07, -0.05)])] for b, k in ((0.0, 1.0), (0.055, 1.0), (0.08, 0.7))], "light_blue", cap=(False, True))
    if L < 2:
        for sg in (1, -1):
            x = sg * (hw - 0.14)
            yr = float(car.proj("top", x, zo(x))[0][1])
            base.box((x, (y + yr) / 2, zo(x)), (0.05, y - yr + 0.03, 0.16), "trim_black", skip=((1, 1), (1, -1)))
    if L == 0:
        for sg in (1, -1):
            for x in (0.158, 0.5 * (hw + 0.13)):
                loft(base, [[(sg * (x + d), p[1] + 0.002, p[2]) for p in lens(sg * x, 1.04)] for d in (-0.006, 0.006)], "trim_black")
        x = 0.5 * (hw + 0.16)
        c = np.array([x, y + 0.05, zo(x)])
        car.origins["Beacon_L"], car.origins["Beacon_R"] = c, c * np.array([-1, 1, 1])
        car.origins["Lightbar"] = np.array([0.0, y, zc])


def grille(car, node, view, top, bot, nu, nv, off=0.045, r=0.013, frame=0.024, sx=1, mat="trim_black", feet=True):
    """A welded guard standing `off` from the surface: nu bars up, nv bars along, in a flat-bar frame."""
    if car.lod == 2 or (car.lod == 1 and view != "front"):
        return
    if car.lod == 1:
        nu, nv = min(nu, 2), max(2, (nv + 1) // 2)
        r *= 1.7
    seg = (3 if view == "front" else 1) if car.lod == 0 else (2 if view == "front" else 1)

    def at(u, v):
        a, b = C.poly_at(top, u), C.poly_at(bot, u)
        q = a + (b - a) * v
        h = car.proj(view, q[0], q[1], sx)
        return (h[0] + h[1] * off, h[1]) if h is not None else None
    pt = car.part(node)

    def run(uv, w):
        P = [at(u, v) for u, v in uv]
        for a, b in zip(P[:-1], P[1:]):
            if a is not None and b is not None:
                pt.beam(a[0], b[0], w, w * 0.6, mat, a[1])
    us = np.linspace(0, 1, seg + 1)
    for j in range(nv + 1):
        e = j in (0, nv)
        run([(u, j / nv) for u in us], frame if e else r)
    for i in range(nu + 1):
        e = i in (0, nu)
        run([(i / nu, 0), (i / nu, 1)], frame if e else r)
    if feet and car.lod == 0:
        for u, v in ((0, 0), (1, 0), (0, 1), (1, 1)):
            p = at(u, v)
            if p is not None:
                pt.beam(p[0], p[0] - p[1] * (off + 0.01), 0.03, 0.03, mat, (0, 0, 1) if view == "side" else (1, 0, 0))


def tube(car, pts, r, mat, node="Body", segs=8, cap=True):
    pt = car.part(node)
    segs = {0: segs, 1: 5, 2: 4}[car.lod]
    for a, b in zip(pts[:-1], pts[1:]):
        pt.cyl(a, b, r, segs, mat, cap_a=mat if cap else None, cap_b=mat if cap else None)


# ============================================================================================ armed response car

def dome(amount, z0, z1):
    def f(car, tag, zs):
        w = {"t2": 1.0, "t3": 1.0, "c1": 1.0}.get(tag, 0.0)
        return amount * w * C._sm((zs - z0) / 0.12) * C._sm((z1 - zs) / 0.35)
    return f


def cls_response(car, zm, kind, low, sx):
    c = car.classify0(zm, kind, low, sx)
    zl = car.doors[2]["z0"]
    if kind == "glass" and c[1] == "paint" and zl - 0.045 < zm < zl:
        return ("Body", "trim_black", "body")
    if c[2] == "boot" and zm < -2.035 and low in ("k", "t1"):
        return ("Body", "paint", "body")
    if kind in ("rocker", "side") and low in ("s0", "s1") and car.in_arch(zm):
        return (c[0], "trim_black", c[2])           # arch lips
    if c[2] == "bonnet":
        return (c[0], "police_black", c[2])
    if kind == "top" and c[1] == "paint" and car.zones["hdr_r"] < zm < car.zones["hdr_f"] + 0.03:
        return (c[0], "police_black", c[2])         # the roof
    return c


def spec_response():
    return dict(
        key="response", wheel="Wheel_Vee7", colour=(1, 1, 1), dzmax=0.26, strip_step=0.34, rail_n=6,
        top=[(2.16, 0.52), (2.15, 0.72, 0.02), (2.085, 0.93, 0.06), (1.05, 1.10, 0.12), (0.22, 1.585, 0.28), (-0.55, 1.655, 0.5),
             (-1.84, 1.60, 0.10), (-2.06, 1.17, 0.06), (-2.125, 1.06, 0.03), (-2.195, 0.76, 0.02), (-2.215, 0.62)],
        bot=[(2.16, 0.52), (2.15, 0.35, 0.03), (2.04, 0.27, 0.06), (-2.06, 0.28, 0.06), (-2.205, 0.44, 0.03), (-2.215, 0.62)],
        belt=[(2.3, 0.90), (1.8, 0.95), (1.37, 1.0), (1.0, 1.02), (0.6, 1.035), (-1.4, 1.09), (-2.0, 1.11), (-2.3, 1.05)],
        crown=[(2.3, 0.02), (1.1, 0.035), (0.1, 0.055), (-1.8, 0.055), (-2.1, 0.03), (-2.3, 0.02)],
        tumble=[(1.0, 0.31), (-1.3, 0.31), (-1.9, 0.36), (-2.3, 0.3)], taper_f=(1.45, 0.09, 2.2), taper_r=(-1.45, 0.05, 2.4),
        corner_f=(0.11, 0.115), corner_r=(0.07, 0.09),
        bow=[(2.3, 0.11), (1.9, 0.10), (1.05, 0.07), (0.2, 0.05), (-0.6, 0.0), (-1.8, -0.04), (-2.0, -0.05), (-2.3, -0.05)],
        ins=[0.035, 0.012, 0.004, 0.0, 0.0, 0.042], side=[0.03, 0.010, 0.016, 0.022, 0.0], mid_y=0.58,
        line_y=[(2.2, 0.925), (1.37, 0.95), (-1.37, 0.995), (-2.3, 1.0)],
        skip_rows=("g1",), bow_pow=3.0, bow_x1=0.075, crease_rows=("s4", "t2a"), xrows={"t2a": 0.70, "f0": 0.42, "f1": 0.8},
        top_dy=dome(0.022, 1.12, 2.13), flare=0.026, arch_clear=0.06, skirt_mat="trim_black",
        lean=[(-1.40, 0.0), (-1.76, 0.15), (-1.81, 0.15), (-1.92, 0.0)],
        bump_f=0.675, bump_r=0.735, cowl=1.05, hdr_f=0.22, hdr_r=-1.84, rear_base=-2.05, bon_f=2.045, under=(2.04, -2.06),
        tip=(0.007, 0.005), hard=0.002, sg_rear=-1.77, scuttle=0.06, sail=0.12, pw=0.05, classify=cls_response,
        extra_z=lambda L: [2.075, 2.11, 2.135, -2.09, -2.16, -2.20] if L == 0 else ([2.11, -2.17] if L == 1 else []))


def details_response(car):
    L0 = car.lod == 0
    # livery: one row of big leaning blocks, black bonnet and roof with the word in white
    slant_band(car, 0.765, 0.985, -2.12, 2.02, 9, 0.16)
    for d in car.doors[:2]:
        sx = 1 if d["lr"] > 0 else -1
        put_word(car, d["node"], "side", 0.20, 0.5 * (d["z0"] + d["z1"]) - 0.01, 0.62, "police_blue", sx=sx, mirror=-sx)
    put_word(car, "Bonnet", "top", 0.21, 0.0, 1.60, "police_white")
    boot = ("Boot",) if L0 else ("Body",)
    ok = lambda c: c[1] < 1.14 and abs(c[0]) < 0.60
    chevrons(car, boot, 0.585, 0.755, 1.115, 0.26, 0.13, ok)
    # nose: a tall dark trapezoid grille with upright slats, a deep square bay each side with a blade over two cubes
    t, b = [(-0.36, 0.885), (0.0, 0.89), (0.36, 0.885)], [(-0.29, 0.715), (0.0, 0.715), (0.29, 0.715)]
    car.hole("Body", "front", t, b, 0.05, lip=0.010, both=False, n=8)
    if L0:
        for k in range(-5, 6):
            car.solid("Body", "trim_black", "front", [(0.062 * k - 0.007, 0.886), (0.062 * k + 0.007, 0.886)], [(0.052 * k - 0.007, 0.717), (0.052 * k + 0.007, 0.717)], n=1, d0=0.014, d1=0.05, both=False)
        car.solid("Body", "light_blue", "front", *box2(0.17, 0.80, 0.08, 0.04), n=1, d0=0.004, d1=0.05)
    t, b = [(0.43, 0.888), (0.60, 0.888), (0.755, 0.885)], [(0.40, 0.735), (0.60, 0.735), (0.77, 0.75)]
    car.hole("Body", "front", t, b, 0.045, n=5)
    car.lamp("head", "front", [(0.445, 0.876), (0.74, 0.874)], [(0.44, 0.856), (0.745, 0.856)], floor=0.045, height=0.034, n=4)
    for cx in (0.49, 0.605):
        car.lamp("head", "front", *box2(cx, 0.796, 0.092, 0.078), floor=0.045, height=0.028, n=2)
    car.lamp("ind", "front", *box2(0.71, 0.80, 0.07, 0.075), floor=0.045, height=0.024, n=1)
    t, b = [(-0.52, 0.475), (0.0, 0.475), (0.52, 0.475)], [(-0.58, 0.345), (0.0, 0.34), (0.58, 0.345)]
    car.hole("Body", "front", t, b, 0.05, lip=0.012, lipmat="trim_black", both=False, n=8)
    if L0:
        for y in (0.385, 0.43):
            car.solid("Body", "trim_black", "front", [(-0.55, y + 0.008), (0.55, y + 0.008)], [(-0.55, y - 0.008), (0.55, y - 0.008)], n=6, d0=0.02, d1=0.05, both=False)
        car.solid("Body", "trim_black", "front", [(-0.64, 0.318), (0.64, 0.318)], [(-0.62, 0.285), (0.62, 0.285)], n=8, d0=-0.03, d1=0.05, both=False)
    t, b = [(0.635, 0.52), (0.735, 0.53)], [(0.655, 0.37), (0.735, 0.38)]
    car.hole("Body", "front", t, b, 0.04, lip=0.010, n=2)
    push_bar(car)
    # tail: slim uprights in the corners, three deep ribs of red, then amber, then white
    t, b = [(0.635, 1.075), (0.70, 1.075), (0.775, 1.065)], [(0.635, 0.765), (0.70, 0.765), (0.80, 0.77)]
    car.hole("Lights_Tail", "rear", t, b, 0.03, n=3)
    for (y0, y1), kd in (((1.015, 1.06), "tail"), ((0.96, 1.005), "tail"), ((0.905, 0.95), "tail"), ((0.84, 0.892), "ind"), ((0.78, 0.828), "rev")):
        car.lamp(kd, "rear", [(0.645, y1), (0.768, y1)], [(0.645, y0), (0.775, y0)], floor=0.03, height=0.024, n=2, rim="trim_black")
    t, b = [(-0.66, 0.53), (0.0, 0.53), (0.66, 0.53)], [(-0.66, 0.36), (0.0, 0.36), (0.66, 0.36)]
    car.hole("Body", "rear", t, b, 0.022, lip=0.010, lipmat="trim_black", both=False, n=8)
    if L0:
        car.solid("Body", "light_tail", "rear", *box2(0.56, 0.48, 0.14, 0.03), n=2, d0=0.010, d1=0.03)
        car.solid("Body", "steel", "rear", [(-0.40, 0.42), (0.40, 0.42)], [(-0.36, 0.365), (0.36, 0.365)], n=6, d0=-0.004, d1=0.03, both=False)
        car.solid("Body", "trim_black", "rear", [(-0.66, 0.748), (0.66, 0.748)], [(-0.66, 0.715), (0.66, 0.715)], n=8, d0=-0.012, d1=0.004, both=False)
    car.plates(0.595, 0.86)
    # the word over the plate, on its own white band
    if car.lod < 2 and not car.sp.get("plain"):
        qs, w = word("POLICE", 0.08)
        car.solid(boot[0], "police_white", "rear", [(w / 2 + 0.03, 1.085), (-w / 2 - 0.03, 1.085)], [(w / 2 + 0.03, 0.965), (-w / 2 - 0.03, 0.965)], n=6, m=2, d0=-0.004, layer=0, both=False)
        letters(car, boot[0], "rear", [[(-(a - w / 2), 0.985 + b) for a, b in q] for q in qs], "police_blue", off=0.010 if L0 else 0.026)
    # trim
    car.ribbon("trim_black", "s4", 0.86, "sh", 0.03, -1.74, 0.92)
    car.ribbon("trim_black", "g2", 0.02, "g2", 0.30, -1.74, 0.92)
    car.rails(0.0, -1.66, "trim_black")
    car.lipwing("Boot", -1.85, 0.60, 0.13, 0.0, rise=0.012)
    car.mirrors2("police_black", size=(0.20, 0.135, 0.09))
    car.handles2("paint")
    car.wipers()
    if L0:      # two stub aerials behind the bar
        for x in (-0.22, 0.22):
            h = car.proj("top", x, -1.35)
            car.part("Body").cyl(h[0], h[0] + np.array([0, 0.03, 0]), 0.03, 8, "trim_black", r2=0.02, cap_b="trim_black")
            car.part("Body").cyl(h[0], h[0] + np.array([0, 0.24, -0.04]), 0.006, 4, "trim_black", r2=0.003)
    car.exhaust2([-0.50, 0.50], 0.33, w=0.09, h=0.055)
    lightbar(car, -0.20, 0.60, 0.13)
    car.cabin("interior", kit=True)
    car.fold_materials("paint", "police_white")


def push_bar(car):
    """A low black hoop guard with two uprights and a rubber-faced pad, close to the bumper."""
    f = lambda x, y, o: car.proj("front", x, y)[0][2] + o
    zf = f(0.0, 0.62, 0.055)
    zs = f(0.34, 0.62, 0.05)
    if car.lod == 2:
        car.part("Body").box((0, 0.68, zf - 0.03), (0.76, 0.05, 0.05), "trim_black")
        return
    for sg in (1, -1):
        tube(car, [(sg * 0.40, 0.50, zs - 0.045), (sg * 0.40, 0.70, zs - 0.02), (sg * 0.33, 0.80, zs - 0.01)], 0.02, "trim_black")
        p = np.array([sg * 0.40, 0.52, zs - 0.045])
        tube(car, [p, p - np.array([0, 0.02, 0.08])], 0.022, "trim_black")
    for y, x, d in ((0.80, 0.33, 0.0), (0.695, 0.40, -0.005)):
        tube(car, [(-x, y, zs - 0.01 + d), (-0.2, y, zf - 0.012 + d), (0.2, y, zf - 0.012 + d), (x, y, zs - 0.01 + d)], 0.02, "trim_black")


# ============================================================================================ armoured van

class Van(CarD):
    """The panel van's shell (car_build2's shape rules) with the cutting tools of CarD."""
    hwz, rings, vnorm = C.Car.hwz, C.Car.rings, C.Car.vnorm


VAN_SLIDE = (-0.62, 0.66)


def xmid(car, low):
    f = {"k": 1.0, "t1": 0.94, "c1": 0.0, "c0": 0.0, "f2": 1.0}
    f.update(dict(car.topx))
    f.update(dict(car.flx))
    r = car.rows
    return 0.5 * (f[low] + f[r[r.index(low) + 1]])


def between(v, a, b):
    return min(a, b) < v < max(a, b)


def spec_van():
    top = [(2.50, 0.42), (2.482, 0.66, 0), (2.458, 0.69, 0), (2.41, 1.02, 0.03), (2.34, 1.09, 0.05),
           (1.79, 1.17, 0.05), (1.02, 1.995, 0.09), (0.60, 2.09, 0.16), (-2.50, 2.12, 0.05), (-2.572, 2.03, 0.02),
           (-2.612, 0.70, 0), (-2.652, 0.665, 0), (-2.66, 0.44)]
    tz, ty = C.chain(top)

    def r(y):
        for i in range(len(tz) - 1):
            if ty[i] >= y:
                return float(tz[i])
            if ty[i + 1] >= y:
                return float(tz[i] + (tz[i + 1] - tz[i]) * (y - ty[i]) / (ty[i + 1] - ty[i]))
        return float(tz[-1])
    Z = dict(rtop=r(1.985), rbot=r(0.72), rv=r(0.95), ri=r(1.05), rt=r(1.2), rt1=r(1.45))
    g = C.Game("van")
    doors = g.doors()
    doors.append(dict(node="Door_Slide", game="slide", lr=1.0, z0=VAN_SLIDE[0], z1=VAN_SLIDE[1], rear=True,
                      hinge=np.array([g.half(VAN_SLIDE[1]), 0.0, VAN_SLIDE[1]])))

    def classify(car, zm, kind, low, sx):
        c = car.classify0(zm, kind, low, sx)
        topk = kind in ("top", "toprail")
        if zm < Z["rtop"] + 0.02 and (topk or kind in ("rail", "glass")):
            if zm > Z["rtop"]:
                return ("Body", "paint", "body")
            if zm < Z["rbot"]:
                return c if c[2] == "bumper_r" else ("Body", "paint", "body")
            if kind == "glass":
                return ("Body", "paint", "body")
            if kind == "rail" or xmid(car, low) > 0.84:
                if between(zm, Z["rv"], Z["ri"]):
                    return ("Lights_Reverse", "light_rev", "rec_rev")
                if between(zm, Z["ri"], Z["rt"]):
                    return ("Lights_Indicator", "light_ind", "rec_tind")
                if between(zm, Z["rt"], Z["rt1"]):
                    return ("Lights_Tail", "light_tail", "rec_tail")
                return ("Body", "paint", "body")
            n = "Door_BackL" if sx > 0 else "Door_BackR"
            return (n, "paint", n)
        if kind == "glass" and c[0] == "Door_Slide":
            return ("Door_Slide", "paint", "Door_Slide")
        if c[0] == "Boot":
            return ("Body", "paint", "body")
        return c

    lamp = (0.006, 0.02, "trim_black", "lampr")
    return dict(
        key="van", wheel="Wheel_Bus", colour=(1, 1, 1), top=top, doors=doors,
        side=[0, 0, 0, 0, 0], line_y=1.0, mid_y=0.6,       # read by CarD.__init__ only
        bot=[(2.50, 0.42), (2.487, 0.33, 0.02), (2.369, 0.28, 0.04), (-2.50, 0.28, 0.04), (-2.64, 0.34, 0.02), (-2.66, 0.44)],
        belt=[(2.7, 1.03), (2.35, 1.07), (1.79, 1.15), (1.0, 1.17), (-2.7, 1.17)],
        crown=[(2.7, 0.02), (1.8, 0.03), (1.0, 0.05), (0.5, 0.06), (-2.5, 0.06), (-2.7, 0.04)], pc=6.0,
        ins=[0.04, 0.012, 0.004, 0.0, 0.0, 0.004], f2=0.38, sh_min=0.3, pw=0.2, tw=0.04, rk=0.006,
        tumble=0.055, taper_f=(1.9, 0.09, 2.5), taper_r=(-2.3, 0.02, 2.0),
        bow=[(2.7, 0.05), (2.3, 0.05), (1.79, 0.06), (1.0, 0.04), (0.4, 0.0), (-2.4, 0.0), (-2.6, -0.02), (-2.7, -0.02)],
        bump_f=0.685, bump_r=0.68, bumper_mat="trim_black", cowl=1.79, hdr_f=1.02, hdr_r=-2.51, rear_base=-2.565, bon_f=2.36,
        under=(2.369, -2.50), sg_rear=0.722, tg_y=0.70, sail=0.12, rear_frame=0.035,
        xrows={"t2": 0.42, "t3": 0.2, "tc": 0.64, "ta": 0.8, "tb": 0.9, "fb": 0.8}, sharp=30, soft_rows=("k", "t1", "tb", "ta"),
        hard=0.0015, dzmax=0.3, head_z0=0.12, centre_split=("Door_BackL", "Door_BackR"), strip_step=0.3,
        extra_z=lambda L: [Z[k] for k in (("rtop", "rbot", "rv", "ri", "rt", "rt1") if L < 2 else ("rtop", "rbot", "rt", "rt1"))],
        recess={"rec_tail": lamp, "rec_tind": lamp, "rec_rev": lamp},
        classify=classify, Z=Z, open=[("Door_FR", 60), ("Door_BackL", -105), ("Door_BackR", 105)], open_dir=(-1.0, 0.9, 0.45))


def details_van(car):
    Z, g, L0 = car.sp["Z"], car.g, car.lod == 0
    plain = car.sp.get("plain")
    # livery: navy, one row of large leaning blocks at the waist, white words, chevrons on the back doors
    slant_band(car, 0.76, 1.09, -2.58, 2.36, 10, 0.24, first=1)
    for sx in (1, -1):
        put_word(car, "Body", "side", 0.35, -1.56, 1.60, "police_white", sx=sx, mirror=-sx)
    put_word(car, "Bonnet", "top", 0.19, 0.0, 2.05, "police_white")
    backs = ("Door_BackL", "Door_BackR") if L0 else ("Body",)
    chevrons(car, backs, 0.76, 0.735, 1.13, 0.30, 0.15, lambda c: abs(c[0]) < 0.79 and c[1] < 1.15)
    for sg, n in ((1, "Door_BackL"), (-1, "Door_BackR")):
        put_word(car, n, "rear", 0.125, sg * 0.45, 1.24, "police_white", mirror=-1)
    # nose: round lamps in square bays, a slatted opening between them, blue lamps in the slats
    t, b = [(0.52, 0.955), (0.70, 0.955), (0.86, 0.95)], [(0.52, 0.765), (0.70, 0.765), (0.875, 0.77)]
    car.hole("Body", "front", t, b, 0.045, n=4)
    car.lamp("head", "front", *arc(0.615, 0.86, 0.07, 8), floor=0.045, height=0.03, n=8)
    car.lamp("ind", "front", *box2(0.765, 0.86, 0.10, 0.12), floor=0.045, height=0.026, n=1)
    t, b = [(-0.46, 0.965), (0.0, 0.965), (0.46, 0.965)], [(-0.46, 0.755), (0.0, 0.755), (0.46, 0.755)]
    car.hole("Body", "front", t, b, 0.05, both=False, n=6)
    if L0:
        for y in (0.79, 0.83, 0.87, 0.91, 0.945):
            car.solid("Body", "trim_black", "front", [(-0.455, y + 0.011), (0.455, y + 0.011)], [(-0.455, y - 0.006), (0.455, y - 0.006)], n=4, d0=0.008, d1=0.045, both=False)
        car.solid("Body", "light_blue", "front", *box2(0.26, 0.85, 0.11, 0.05), n=1, d0=-0.004, d1=0.05)
    ram_bar(car)
    # guards over every window
    grille(car, "Body", "front", [(-0.70, 1.90), (0.0, 1.915), (0.70, 1.90)], [(-0.82, 1.245), (0.0, 1.25), (0.82, 1.245)], 5, 8, off=0.06, r=0.014, frame=0.03)
    for d in car.doors[:2]:
        sx = 1 if d["lr"] > 0 else -1
        grille(car, d["node"], "side", [(0.79, 1.90), (1.02, 1.88)], [(0.79, 1.22), (1.55, 1.22)], 3, 6, off=0.03, r=0.011, frame=0.02, sx=sx)
    # small armoured windows with guards: sliding door, the panel facing it, back doors
    for sx in (1, -1):
        n = "Door_Slide" if sx > 0 else "Body"
        car.solid(n, "trim_black", "side", *box2(0.02, 1.62, 0.86, 0.40), n=2, d0=-0.010, d1=0.004, both=False, sx=sx, layer=0)
        car.solid(n, "glass_tint", "side", *box2(0.02, 1.62, 0.78, 0.32), n=1, d0=-0.014, both=False, sx=sx, layer=1)
        grille(car, n, "side", *box2(0.02, 1.62, 0.84, 0.38), 5, 4, off=0.045, r=0.011, frame=0.02, sx=sx)
    for sg, n in ((1, "Door_BackL"), (-1, "Door_BackR")):
        a, b = 0.13 * sg, 0.66 * sg
        car.solid(n, "trim_black", "rear", [(a, 1.84), (b, 1.84)], [(a, 1.42), (b, 1.42)], n=1, d0=-0.010, d1=0.004, both=False, layer=0)
        car.solid(n, "glass_tint", "rear", [(a + 0.035 * sg, 1.805), (b - 0.035 * sg, 1.805)], [(a + 0.035 * sg, 1.455), (b - 0.035 * sg, 1.455)], n=1, d0=-0.014, both=False, layer=1)
        grille(car, n, "rear", [(a, 1.835), (b, 1.835)], [(a, 1.425), (b, 1.425)], 4, 4, off=0.04, r=0.011, frame=0.02)
    # armour: thick skirts between the wheels with bolts, side steps, hatch
    for sx in (1, -1):
        car.part("Body").box((sx * 0.985, 0.40, 0.0), (0.07, 0.26, 2.42), "trim_black")
        if car.lod < 2:
            car.part("Body").box((sx * 1.03, 0.29, 0.62), (0.16, 0.035, 1.1), "steel")
    car.side_strip("trim_black", 0.685, 0.075, -1.22, 1.22, off=0.014)
    zh = -0.55
    if car.lod < 2:
        hy = float(car.hi(zh))
        car.part("Body").box((0, hy + 0.02, zh), (0.74, 0.07, 0.74), "trim_black", skip=((1, -1),))
        car.part("Body").box((0, hy + 0.065, zh), (0.62, 0.03, 0.62), "paint", skip=((1, -1),))
    lightbar(car, 0.42, 0.66, 0.12, rise=0.045, rear=((0.70, -2.36),))
    if car.lod > 0:         # the lamp clusters are lost at these levels: plain red patches in their place
        car.rect("Lights_Tail", "light_tail", "rear", 0.90, 1.32, 0.09, 0.26)
    if L0:
        pt = car.part("Body")
        j = car.rows.index("ta")
        i = int(np.argmin(np.abs(car.zs - 0.5 * (Z["rt"] + Z["rt1"]))))
        xh, zh2 = float(car.P[i, j, 0]), float(car.P[i, j, 2])
        car.origins["Door_BackL"] = np.array([xh, 0.0, zh2])
        car.origins["Door_BackR"] = np.array([-xh, 0.0, zh2])
        car.rect("Lights_Tail", "light_tail", "rear", 0.0, 2.008, 0.34, 0.028, n=2, m=1, off=0.006, both=False, wall=True)
        h = car.proj("rear", 0.07, 1.34)
        car.part("Door_BackL").box(h[0] + np.array([0.02, 0, -0.012]), (0.13, 0.035, 0.03), "steel")
        for sx in (1, -1):
            for y in (0.9, 1.3, 1.75):
                h = car.proj("rear", sx * (xh + 0.012), y)
                if h is not None:
                    pt.box(h[0] + np.array([0, 0, -0.01]), (0.035, 0.12, 0.035), "trim_black")
            for z in (g.wz, -g.wzr):         # mudflaps
                zz = z - car.ra - 0.015
                pt.box((sx * (g.hw - 0.17), 0.5 * (0.16 + float(car.lo(zz)) + 0.06), zz), (0.3, float(car.lo(zz)) + 0.06 - 0.16, 0.014), "rubber")
            for z in np.linspace(-1.1, 1.1, 7):
                pt.cyl((sx * 1.015, 0.47, z), (sx * 1.03, 0.47, z), 0.016, 6, "steel", cap_b="steel")
        car.rect("Lights_Indicator", "light_ind", "side", 2.0, 0.985, 0.09, 0.035, n=1, m=1, off=0.006, wall=True)
        car.patch("Body", "trim_black", "side", [(VAN_SLIDE[0] - 0.05, 1.155), (-2.3, 1.155)], [(VAN_SLIDE[0] - 0.05, 1.125), (-2.3, 1.125)],
                  n=4, m=1, off=0.008, both=False, sx=1, wall=True)
        # the crew bay: floor, sides, roof, bulkhead and two benches
        ip, M = car.part("Interior"), "interior"
        z0, z1, w, f, r = -2.52, 0.115, 0.9, 0.6, 2.0
        ip.flat([(-w, f, z0), (w, f, z0), (w, f, z1), (-w, f, z1)], M, (0, 1, 0))
        ip.flat([(-w, r, z0), (w, r, z0), (w, r, z1), (-w, r, z1)], M, (0, -1, 0))
        for sx in (1, -1):
            ip.flat([(sx * w, f, z0), (sx * w, f, z1), (sx * w, r, z1), (sx * w, r, z0)], M, (-sx, 0, 0))
            ip.box((sx * 0.70, 0.80, -1.25), (0.40, 0.40, 2.3), "trim_black", skip=((1, -1),))
            ip.box((sx * 0.86, 1.30, -1.25), (0.08, 0.5, 2.3), "trim_black")
        ip.flat([(-w, f, z1), (w, f, z1), (w, r, z1), (-w, r, z1)], M, (0, 0, -1))
        ip.flat([(-w, 0.38, z1 + 0.005), (w, 0.38, z1 + 0.005), (w, r, z1 + 0.005), (-w, r, z1 + 0.005)], M, (0, 0, 1))
    car.plates(0.58, 0.55)
    car.mirrors("trim_black", y_up=0.13, rad=(0.08, 0.15, 0.05))
    car.handles("trim_black")
    car.wipers(rear=False)
    car.exhaust(r=0.035, y=0.3)
    car.interior(seats=2)
    car.fold_materials("paint", "police_navy")


def ram_bar(car):
    """A heavy steel ram bar: a shallow plough beam on brackets, two posts and a top rail over the slats."""
    pt = car.part("Body")
    zc, ze = 2.665, 2.57
    if car.lod == 2:
        loft(pt, [[(x, y, z + dz) for y, dz in ((0.34, 0), (0.56, 0), (0.56, -0.06), (0.34, -0.06))] for x, z in ((-0.86, ze), (0, zc), (0.86, ze))], "steel")
        return
    sec = [(0.33, -0.03), (0.38, 0.0), (0.51, 0.0), (0.56, -0.03), (0.56, -0.07), (0.33, -0.07)]
    loft(pt, [[(x, y, z + dz) for y, dz in sec] for x, z in ((-0.90, ze - 0.05), (-0.84, ze), (-0.30, zc), (0.30, zc), (0.84, ze), (0.90, ze - 0.05))], "steel", crease=0.6)
    for sg in (1, -1):
        tube(car, [(sg * 0.42, 0.50, zc - 0.045), (sg * 0.42, 0.93, zc - 0.075), (sg * 0.36, 1.00, zc - 0.115)], 0.028, "trim_black")
        tube(car, [(sg * 0.42, 0.74, zc - 0.06), (sg * 0.84, 0.70, ze - 0.05), (sg * 0.84, 0.52, ze - 0.045)], 0.024, "trim_black")
        pt.box((sg * 0.42, 0.43, 2.52), (0.10, 0.14, 0.18), "trim_black")
    tube(car, [(-0.36, 1.00, zc - 0.115), (0.36, 1.00, zc - 0.115)], 0.028, "trim_black")
    tube(car, [(-0.42, 0.74, zc - 0.06), (0.42, 0.74, zc - 0.06)], 0.024, "trim_black")
    if car.lod == 0 and not car.sp.get("plain"):      # hazard blocks on the beam's face
        for k in range(-2, 3):
            x = 0.115 * k
            pt.flat([(x - 0.045, 0.385, zc + 0.003), (x + 0.005, 0.385, zc + 0.003), (x + 0.045, 0.505, zc + 0.003), (x - 0.005, 0.505, zc + 0.003)], "police_yellow", (0, 0, 1))


# ============================================================================================ build, export, preview
SPECS = {"response": spec_response, "van": spec_van}
DETAILS = {"response": details_response, "van": details_van}
CLASS = {"response": CarD, "van": Van}


def build_lod(key, lod, **kw):
    car = CLASS[key](dict(SPECS[key](), **kw), lod)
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
    log("  doors %s" % "; ".join("%s z %.3f..%.3f hinge %s" % (d["node"], d["z0"], d["z1"], np.round(car.origins[d["node"]], 3)) for d in car.doors))
    for k, v in car.origins.items():
        if k not in [d["node"] for d in car.doors]:
            log("  origin %s %s" % (k, np.round(v, 3)))
    log("  seat %s; exhaust tip %s; sills %s" % (np.round(g.seat(-1.0), 3), np.round(car.tip, 3), np.round(g.sills()[0], 3)))
    V = np.concatenate([np.array(p.v) for p in car.parts.values()])
    log("  bounds x %.3f..%.3f y %.3f..%.3f z %.3f..%.3f (game half width %.3f, length %.2f, roof %.2f)" % (
        V[:, 0].min(), V[:, 0].max(), V[:, 1].min(), V[:, 1].max(), V[:, 2].min(), V[:, 2].max(), g.hw, g.len, g.roof_top))
    wheels = C.fit_wheels(car, spec["wheel"])
    meshes = [o for o in obs.values() if o.type == "MESH"]
    lods = {}
    ao = "pol_%s_ao" % key
    if not quick:
        occ = [o for o in build_lod(key, 0, plain=True).make("_occ_").values() if o.type == "MESH"]
        img = C.bake_ao(car, occ + wheels, ao, floor=0.22 if key == "response" else 0.35, gain=1.12, gamma=1.35)
        for o in [o for o in bpy.data.objects if o.name.startswith("_occ_")]:
            bpy.data.objects.remove(o, do_unlink=True)
        C.material("paint")
        C.paint_texture(img)
        C.livery_texture(img)
        C.export(os.path.join(C.MODELS, "pol_%s.glb" % key), list(obs.values()), ao_file=ao + ".png")
    for lod in (1, 2):
        lc = build_lod(key, lod)
        lo = lc.make("L%d_" % lod, "glass_lod")
        lods[lod] = list(lo.values())
        log("  LOD%d %d tris, nodes %s" % (lod, sum(lc.tris().values()), ", ".join(lo)))
        if not quick:
            C.export(os.path.join(C.MODELS, "pol_%s_lod%d.glb" % (key, lod)), lods[lod], "L%d_" % lod, ao_file=ao + ".png")
    # ---- previews
    RND.setup_scene(res=(960, 600))
    w1 = C.fit_wheels(car, spec["wheel"], "_w1_", 1)
    L, H = g.len, g.roof_top
    D = max(L, 2.6 * H)
    tgt = (0, 0, 0.42 * H)
    sets = {0: meshes + wheels, 1: lods[1], 2: lods[2]}
    opened = spec.get("open", [("Door_FR", 62)])

    def show(k):
        for kk, lst in sets.items():
            for o in lst:
                o.hide_render = kk != k
        for o in w1:
            o.hide_render = k == 0
    fd = max(1.5 * L, 5.0 * H)
    shots = [("f34", 0, (1.0, -1.25, 0.42), 1.65 * D, 50, False), ("r34", 0, (-1.0, 1.3, 0.42), 1.65 * D, 50, False),
             ("side", 0, (1.0, 0.0, 0.06), 2.2 * D, 70, False), ("door", 0, spec.get("open_dir", (-1.0, -0.9, 0.45)), 1.75 * D, 50, True),
             ("front", 0, (0.0, -1.0, 0.12), fd, 70, False), ("rear", 0, (0.0, 1.0, 0.12), fd, 70, False),
             ("lod1", 1, (1.0, -1.25, 0.42), 1.65 * D, 50, False), ("lod2", 2, (1.0, -1.25, 0.42), 1.65 * D, 50, False)]
    paths = []
    for name, k, d, dist, lens, door in shots:
        show(k)
        for nm, deg in opened:
            obs[nm].rotation_euler = (0, 0, math.radians(deg) if door else 0)
        p = os.path.join(C.TMP, "pol_%s_%s.png" % (key, name))
        RND.shoot(p, tgt, d, dist, lens=lens)
        paths.append(p)
    tile(paths, os.path.join(C.PREVIEWS, "pol_%s.png" % key), 4)
    log("  preview pol_%s.png" % key)


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "pol_build.log"))
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for k in [a for a in args if a in SPECS] or list(SPECS):
        try:
            build(k, "quick" in args)
        except Exception:
            import traceback
            log(traceback.format_exc())
    log("DONE")
