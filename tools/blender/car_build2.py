# Medway Drive car bodies, batch 2: van, suv, bus (docs/CAR_BODIES.md, "Batch 2").
#
# Run headless (the Store launcher detaches, so everything goes to tools/blender/car_build2.log, ending "DONE"):
#   blender-launcher.exe --background --python <abs>/tools/blender/car_build2.py [-- key ... [quick] [sheet]]
# No keys: all three. "quick": no AO bake, no export (previews only, for shaping). "sheet": only rebuild the
# contact sheet previews/car_batch2.png from the last renders.
#
# Same generator as batch 1 (car_common.Car) with the batch 2 options: extra rows across the nose and tail,
# creases (sharp), lamps / intakes / pressed panels set into the surface as cells of the shell (recess), and a
# classify function per vehicle that says what every cell of the shell is.
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_common as C
import car_build as B1
import char_render as RND
from car_common import log

KEYS = ["van", "suv", "bus"]


# ============================================================================================ helpers

class Prof:
    """The top profile of a spec: where the nose (f) and the tail (r) reach a height."""

    def __init__(s, top):
        s.z, s.y = C.chain(top)

    def f(s, y):
        for i in range(len(s.z) - 1, 0, -1):
            a, b = s.y[i], s.y[i - 1]
            if a >= y:
                return float(s.z[i])
            if b >= y:
                return float(s.z[i] + (s.z[i - 1] - s.z[i]) * (y - a) / (b - a))
        return float(s.z[0])

    def r(s, y):
        for i in range(len(s.z) - 1):
            a, b = s.y[i], s.y[i + 1]
            if a >= y:
                return float(s.z[i])
            if b >= y:
                return float(s.z[i] + (s.z[i + 1] - s.z[i]) * (y - a) / (b - a))
        return float(s.z[-1])


def xmid(car, low):
    """Middle of the cell that starts at row `low`, as a fraction of the half width (top rows: 0 the centre
    line, 1 the roof / wing edge; underside rows the same way)."""
    f = {"k": 1.0, "t1": 0.94, "c1": 0.0, "c0": 0.0, "f2": 1.0}
    f.update(dict(car.topx))
    f.update(dict(car.flx))
    r = car.rows
    return 0.5 * (f[low] + f[r[r.index(low) + 1]])


def between(v, a, b):
    return min(a, b) < v < max(a, b)


def bar(car, node, mat, view, x0, x1, y, h, off, n=4):
    """A bar across the nose or tail (in a grille: off below zero puts it down in the recess)."""
    if car.lod == 0:
        car.patch(node, mat, view, [(x0, y + h / 2), (x1, y + h / 2)], [(x0, y - h / 2), (x1, y - h / 2)], n=n, m=1, off=off, both=False)


def ring_wheel(pt, wc, ax, R=0.19, r=0.017, mat="interior"):
    """A steering wheel: rim, column and one spoke."""
    rr = C._nrm(np.cross(ax, (1, 0, 0)))
    ring = []
    for k in range(12):
        t = 2 * math.pi * k / 12
        d = np.array([1.0, 0, 0]) * math.cos(t) + rr * math.sin(t)
        ring.append([pt.vert(wc + d * (R + r * c1) + ax * r * c2, C._nrm(d * c1 + ax * c2)) for c1, c2 in ((1, 0), (0, 1), (-1, 0), (0, -1))])
    for k in range(12):
        for q in range(4):
            pt.face([ring[k][q], ring[k][(q + 1) % 4], ring[(k + 1) % 12][(q + 1) % 4], ring[(k + 1) % 12][q]], mat)
    pt.beam(wc - ax * 0.02, wc - ax * 0.32, 0.06, 0.06, mat)
    pt.beam(wc - np.array([R, 0, 0]) - ax * 0.01, wc + np.array([R, 0, 0]) - ax * 0.01, 0.035, 0.02, mat, ax)


def mudflaps(car):
    g = car.g
    for sx in (1, -1):
        for a in (g.wz, -g.wzr):
            z = a - car.ra - 0.015
            car.part("Body").box((sx * (g.hw - 0.17), 0.5 * (0.1 + float(car.lo(z)) + 0.06), z), (0.3, float(car.lo(z)) + 0.06 - 0.1, 0.014), "rubber")


# ============================================================================================ suv

def spec_suv():
    top = [(2.215, 0.42), (2.190, 0.635, 0), (2.166, 0.665, 0), (2.135, 0.90, 0), (2.113, 0.985, 0.02), (2.06, 1.045, 0.03),
           (1.04, 1.135, 0.1), (0.22, 1.615, 0.22), (-0.7, 1.68, 0.5), (-1.74, 1.635, 0.2), (-2.07, 1.17, 0.07),
           (-2.175, 1.06, 0.03), (-2.198, 0.74, 0), (-2.22, 0.70, 0), (-2.227, 0.50)]
    pf = Prof(top)
    Z = dict(lamp0=pf.f(0.905), lamp1=pf.f(0.98), gr0=pf.f(0.70), gr1=pf.f(0.955), in0=pf.f(0.465), in1=pf.f(0.60),
             ledge=pf.f(0.66), lip=pf.f(0.99),
             tl0=pf.r(1.065), tl1=pf.r(1.16), tl2=pf.r(1.50), rv0=pf.r(0.565), rv1=pf.r(0.645))
    wrap_f = Z["lamp1"] - 0.15

    def classify(car, zm, kind, low, sx):
        c = car.classify0(zm, kind, low, sx)
        L0 = car.lod == 0
        topk = kind in ("top", "toprail")
        # ---- nose
        if zm > wrap_f:
            if between(zm, Z["lamp1"], Z["lamp0"]) and ((topk and xmid(car, low) > 0.5) or kind in ("glass", "rail")):
                return ("Lights_Head", "light_head", "rec_head")
            if zm < Z["lamp0"] and ((kind == "side" and low == "s4") or (kind in ("glass", "rail", "toprail") and zm < Z["lamp1"])):
                return ("Lights_Head", "light_head", "rec_head") if L0 else c
            if topk and between(zm, Z["gr1"], Z["gr0"]) and xmid(car, low) < 0.5:
                return ("Body", "trim_black", "rec_grille")
            if topk and between(zm, Z["in1"], Z["in0"]):
                if xmid(car, low) < 0.72:
                    return ("Body", "trim_black", "rec_intake")
                if xmid(car, low) < 0.93:
                    return ("Lights_Indicator", "light_ind", "rec_pod")
        # ---- tail
        if zm < Z["tl2"]:
            if topk and xmid(car, low) > 0.86 or kind == "rail":
                if between(zm, Z["tl0"], Z["tl2"]):
                    if zm > Z["tl1"]:
                        return ("Lights_Tail", "light_tail", "rec_tail")
                    return ("Lights_Indicator", "light_ind", "rec_tind")
                if c[0] == "Boot":
                    return ("Body", "paint", "body")
            if topk and between(zm, Z["rv0"], Z["rv1"]) and 0.62 < xmid(car, low) < 0.86:
                return ("Lights_Reverse", "light_rev", "rec_rev")
        # ---- black cladding: valances, sills, arch lips, the foot of the doors; a bright skid plate
        if kind in ("floor", "floorside") and c[1] == "paint":
            if kind == "floor" and xmid(car, low) < 0.6 and zm > 0:
                return (c[0], "steel", c[2])
            return (c[0], "trim_black", c[2])
        if kind in ("rocker", "side") and low in ("s0", "s1") and c[1] == "paint":
            return (c[0], "trim_black", c[2])
        if kind == "side" and low == "s2" and c[1] == "paint" and car.in_arch(zm):
            return (c[0], "trim_black", c[2])
        return c

    return dict(
        key="suv", wheel="Wheel_Multi", colour=(0.17, 0.24, 0.31), top=top,
        bot=[(2.215, 0.42), (2.198, 0.31, 0.02), (2.07, 0.25, 0.04), (-2.06, 0.26, 0.04), (-2.21, 0.36, 0.02), (-2.227, 0.50)],
        belt=[(2.3, 0.95), (1.9, 1.0), (1.04, 1.08), (0.5, 1.10), (-1.4, 1.16), (-2.0, 1.19), (-2.3, 1.1)],
        crown=[(2.3, 0.02), (1.0, 0.04), (0.2, 0.07), (-1.7, 0.07), (-2.1, 0.04), (-2.3, 0.02)], pc=3.0,
        ins=[0.05, 0.024, 0.014, 0.012, 0.0, 0.04], f2=0.3, flare=0.02,
        tumble=0.30, taper_f=(1.45, 0.2, 3.0), taper_r=(-1.4, 0.14, 3.0),
        bow=[(2.3, 0.07), (1.9, 0.06), (1.04, 0.07), (0.2, 0.05), (-0.6, 0.0), (-1.7, -0.03), (-2.1, -0.05), (-2.3, -0.05)],
        bump_f=0.66, bump_r=0.74, cowl=1.04, hdr_f=0.22, hdr_r=-1.74, rear_base=-2.07, bon_f=2.035, under=(2.07, -2.06),
        sg_rear=-1.95, tg_y=0.76,
        xrows={"t2": 0.5, "t3": 0.22, "ta": 0.72, "tb": 0.86, "fb": 0.8}, sharp=30, soft_rows=("g1", "g2", "k", "t1", "tb"),
        hard=0.0015, dzmax=0.1,
        extra_z=lambda L: [Z[k] for k in (("lamp0", "lamp1", "gr0", "gr1", "in0", "in1", "tl0", "tl1", "tl2", "rv0", "rv1") if L < 2
                                         else ("lamp0", "lamp1", "gr0", "tl0", "tl2"))] + ([wrap_f] if L == 0 else []),
        recess={"rec_head": (0.008, 0.022, "trim_black", "lampf"), "rec_grille": (0.012, 0.035, "trim_black", "grille"),
                "rec_intake": (0.01, 0.03, "trim_black", "intake"), "rec_pod": (0.006, 0.02, "trim_black", "pod"),
                "rec_tail": (0.006, 0.018, "trim_black", "lampr"), "rec_tind": (0.006, 0.018, "trim_black", "lampr"),
                "rec_rev": (0.006, 0.015, "trim_black", "rev")},
        classify=classify, Z=Z, ao=dict(W=1024, H=512))


def details_suv(car):
    Z = car.sp["Z"]
    # bright bars down in the grille, a painted blade across the intake
    for y in (0.745, 0.80, 0.855, 0.91):
        bar(car, "Body", "chrome", "front", -0.3, 0.3, y, 0.016, -0.02)
    bar(car, "Body", "paint", "front", -0.42, 0.42, 0.535, 0.022, -0.012)
    if car.lod == 0:
        # roof rails on feet, a lip over the back window, a fin aerial
        pt = car.part("Body")
        for sx in (1, -1):
            a, b = car.proj("top", sx * 0.6, 0.05), car.proj("top", sx * 0.6, -1.62)
            if a is not None and b is not None:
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
        # a black trim bar over the plate on the tailgate
        car.rect("Boot", "trim_black", "rear", 0.0, 0.985, 0.62, 0.035, n=4, m=1, off=0.008, both=False, wall=True)
    car.plates(0.535, 0.89)
    car.mirrors("paint", y_up=0.05, rad=(0.095, 0.062, 0.05))
    car.handles("paint")
    car.wipers()
    car.exhaust(r=0.034, y=0.31)
    car.interior()


# ============================================================================================ van

VAN_SLIDE = (-0.62, 0.66)      # the sliding side door (nearside, +x): z0..z1


def spec_van():
    top = [(2.60, 0.42), (2.578, 0.63, 0), (2.552, 0.66, 0), (2.527, 0.80, 0), (2.492, 1.00, 0.02), (2.43, 1.07, 0.05),
           (1.79, 1.17, 0.06), (1.0, 1.99, 0.12), (0.55, 2.10, 0.2), (-2.48, 2.13, 0.07), (-2.565, 2.03, 0.03),
           (-2.612, 0.68, 0), (-2.658, 0.645, 0), (-2.665, 0.44)]
    pf = Prof(top)
    Z = dict(l0=pf.f(0.80), l1=pf.f(0.86), l2=pf.f(0.985), g1=pf.f(0.95), in0=pf.f(0.47), in1=pf.f(0.60),
             rtop=pf.r(1.985), rbot=pf.r(0.70), rv=pf.r(1.0), ri=pf.r(1.1), rt=pf.r(1.25), rt1=pf.r(1.55), rp1=pf.r(1.85),
             s0=VAN_SLIDE[0] + 0.12, s1=VAN_SLIDE[1] - 0.12, q0=-2.40, q1=VAN_SLIDE[0] - 0.14)
    g = C.Game("van")
    doors = g.doors()
    doors.append(dict(node="Door_Slide", game="slide", lr=1.0, z0=VAN_SLIDE[0], z1=VAN_SLIDE[1], rear=True,
                      hinge=np.array([g.half(VAN_SLIDE[1]), 0.0, VAN_SLIDE[1]])))

    def classify(car, zm, kind, low, sx):
        c = car.classify0(zm, kind, low, sx)
        topk = kind in ("top", "toprail")
        # ---- the tail: twin doors between corner posts that carry the lamps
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
            if between(zm, Z["rt"], Z["rp1"]) and 0.2 < xmid(car, low) < 0.68 and car.lod == 0:
                return (n, "paint", "rec_bp" + n[-1])
            return (n, "paint", n)
        # ---- the nose
        if topk and zm > Z["l2"] - 1e-4:
            if between(zm, Z["l0"], Z["l2"]) and xmid(car, low) > 0.68:
                return ("Lights_Indicator", "light_ind", "rec_ind") if zm > Z["l1"] else ("Lights_Head", "light_head", "rec_head")
            if between(zm, Z["l0"], Z["g1"]) and xmid(car, low) < 0.68:
                return ("Body", "trim_black", "rec_grille")
            if between(zm, Z["in0"], Z["in1"]) and xmid(car, low) < 0.68:
                return ("Body", "trim_black", "rec_intake")
        if kind in ("glass", "rail") and between(zm, Z["l0"], Z["l2"]):
            return ("Lights_Indicator", "light_ind", "rec_ind") if zm > Z["l1"] else ("Lights_Head", "light_head", "rec_head")
        # ---- the sides: the sliding door and the quarter panels are pressed in above the waist
        if kind == "glass":
            if c[0] == "Door_Slide":
                if between(zm, Z["s0"], Z["s1"]) and car.lod == 0:
                    return ("Door_Slide", "paint", "rec_sp")
                return ("Door_Slide", "paint", "Door_Slide")
            if c[0] == "Body" and car.lod == 0 and (between(zm, Z["q0"], Z["q1"]) or (sx < 0 and between(zm, Z["s0"], Z["s1"]))):
                return ("Body", "paint", "rec_q")
        if c[0] == "Boot":
            return ("Body", "paint", "body")
        return c

    press = (0.035, 0.012, "paint")
    return dict(
        key="van", wheel="Wheel_Bus", colour=(0.86, 0.86, 0.84), top=top, doors=doors,
        bot=[(2.60, 0.42), (2.585, 0.32, 0.02), (2.45, 0.27, 0.04), (-2.50, 0.28, 0.04), (-2.645, 0.34, 0.02), (-2.665, 0.44)],
        belt=[(2.7, 1.0), (2.4, 1.06), (1.79, 1.15), (1.0, 1.17), (-2.7, 1.17)],
        crown=[(2.7, 0.02), (1.8, 0.03), (1.0, 0.06), (0.5, 0.075), (-2.5, 0.075), (-2.7, 0.05)], pc=5.0,
        ins=[0.05, 0.02, 0.006, 0.0, 0.0, 0.004], f2=0.38, sh_min=0.3, pw=0.2, tw=0.04, rk=0.01,
        tumble=0.07, taper_f=(1.9, 0.10, 2.5), taper_r=(-2.3, 0.02, 2.0),
        bow=[(2.7, 0.05), (2.4, 0.05), (1.79, 0.06), (1.0, 0.04), (0.4, 0.0), (-2.4, 0.0), (-2.6, -0.02), (-2.7, -0.02)],
        bump_f=0.655, bump_r=0.66, bumper_mat="trim_black", cowl=1.79, hdr_f=1.0, hdr_r=-2.50, rear_base=-2.56, bon_f=2.455,
        under=(2.45, -2.50), sg_rear=0.722, tg_y=0.68, sail=0.12, rear_frame=0.035,
        xrows={"t2": 0.42, "t3": 0.2, "tc": 0.64, "ta": 0.8, "tb": 0.9, "fb": 0.8}, sharp=30, soft_rows=("k", "t1", "tb", "ta"),
        hard=0.0015, dzmax=0.2, head_z0=0.12, centre_split=("Door_BackL", "Door_BackR"),
        extra_z=lambda L: [Z[k] for k in (("l0", "l1", "l2", "g1", "in0", "in1", "rtop", "rbot", "rv", "ri", "rt", "rt1", "rp1") if L < 2
                                         else ("l0", "l2", "rtop", "rbot", "rt", "rt1"))] + ([Z[k] for k in ("s0", "s1", "q0", "q1")] if L == 0 else []),
        recess={"rec_head": (0.008, 0.025, "trim_black", "lampf"), "rec_ind": (0.008, 0.025, "trim_black", "lampf"),
                "rec_grille": (0.012, 0.03, "trim_black", "grille"), "rec_intake": (0.01, 0.03, "trim_black", "intake"),
                "rec_tail": (0.006, 0.02, "trim_black", "lampr"), "rec_tind": (0.006, 0.02, "trim_black", "lampr"),
                "rec_rev": (0.006, 0.02, "trim_black", "lampr"),
                "rec_bpL": press + ("bpL",), "rec_bpR": press + ("bpR",), "rec_sp": press + ("sp",), "rec_q": press + ("q",)},
        classify=classify, Z=Z, open=[("Door_FR", 60), ("Door_BackL", -105), ("Door_BackR", 105)], open_dir=(-1.0, 0.9, 0.45))


def details_van(car):
    Z = car.sp["Z"]
    g = car.g
    for y in (0.845, 0.905):
        bar(car, "Body", "paint", "front", -0.5, 0.5, y, 0.022, -0.012, n=6)
    bar(car, "Body", "steel", "front", -0.5, 0.5, 0.535, 0.02, -0.014, n=6)
    car.side_strip("trim_black", 0.62, 0.07, -1.22, 1.22)
    if car.lod == 0:
        pt = car.part("Body")
        # the back doors hinge on their outer edges; roof ribs; a brake lamp over the doors; door furniture
        j = car.rows.index("ta")
        i = int(np.argmin(np.abs(car.zs - 0.5 * (Z["rt"] + Z["rt1"]))))
        xh, zh = float(car.P[i, j, 0]), float(car.P[i, j, 2])
        car.origins["Door_BackL"] = np.array([xh, 0.0, zh])
        car.origins["Door_BackR"] = np.array([-xh, 0.0, zh])
        for zr in np.linspace(0.2, -2.2, 7):
            car.rect("Body", "paint", "top", 0.0, zr, 1.5, 0.06, n=4, m=1, off=0.012, both=False, wall=True)
        car.rect("Lights_Tail", "light_tail", "rear", 0.0, 2.008, 0.34, 0.028, n=2, m=1, off=0.006, both=False, wall=True)
        h = car.proj("rear", 0.07, 1.08)
        if h is not None:
            car.part("Door_BackL").box(h[0] + np.array([0.05, 0, -0.012]), (0.16, 0.035, 0.03), "trim_black")
        for sx in (1, -1):      # hinges on the corner posts
            for y in (0.9, 1.75):
                h = car.proj("rear", sx * (xh + 0.012), y)
                if h is not None:
                    pt.box(h[0] + np.array([0, 0, -0.008]), (0.03, 0.09, 0.03), "trim_black")
        mudflaps(car)
        car.rect("Lights_Indicator", "light_ind", "side", 2.0, 0.97, 0.09, 0.035, n=1, m=1, off=0.006, wall=True)
        car.rect("Body", "paint", "side", -0.92, 0.9, 0.17, 0.17, n=1, m=1, off=0.004, both=False, sx=-1, wall=True)
        # the sliding door's track along the nearside quarter panel
        car.patch("Body", "trim_black", "side", [(VAN_SLIDE[0] - 0.05, 1.125), (-2.3, 1.125)], [(VAN_SLIDE[0] - 0.05, 1.095), (-2.3, 1.095)],
                  n=4, m=1, off=0.006, both=False, sx=1, wall=True)
        # the load bay, so the open doors show an inside: floor, sides, roof and the bulkhead behind the seats
        ip = car.part("Interior")
        z0, z1, w, f, r = -2.54, 0.115, 0.9, 0.6, 2.0
        M = "interior"
        ip.flat([(-w, f, z0), (w, f, z0), (w, f, z1), (-w, f, z1)], M, (0, 1, 0))
        ip.flat([(-w, r, z0), (w, r, z0), (w, r, z1), (-w, r, z1)], M, (0, -1, 0))
        for sx in (1, -1):
            ip.flat([(sx * w, f, z0), (sx * w, f, z1), (sx * w, r, z1), (sx * w, r, z0)], M, (-sx, 0, 0))
            ip.box((sx * 0.72, 0.78, -g.wzr), (0.36, 0.36, 1.0), M, skip=((1, -1),))       # wheel boxes
        ip.flat([(-w, f, z1), (w, f, z1), (w, r, z1), (-w, r, z1)], M, (0, 0, -1))
        ip.flat([(-w, 0.38, z1 + 0.005), (w, 0.38, z1 + 0.005), (w, r, z1 + 0.005), (-w, r, z1 + 0.005)], M, (0, 0, 1))
    car.plates(0.535, 0.545)
    car.mirrors("trim_black", y_up=0.13, rad=(0.075, 0.13, 0.05))
    car.handles("trim_black")
    car.wipers(rear=False)
    car.exhaust(r=0.03, y=0.3)
    car.interior(seats=2)


# ============================================================================================ bus
# The owner's reference (docs/gemini/cars/bus.webp): flat front with a wrap-round screen, a two-leaf door in the
# front overhang on the nearside (+x), a long window band, a roof pod, lamp strips up the back corners. Fixed
# livery: bus_body (turquoise), bus_cream (screen pillars, front dome, pod and the sash behind the front wheel),
# bus_skirt (navy). No name, logo or route anywhere; the destination display is blank.

BUS_DOOR = (3.50, 4.175, 4.85)                       # back leaf z0, the meeting edge, front leaf z1
BUS_PILLARS = [3.47, 2.12, 0.77, -0.58, -1.93, -3.28]  # window pillars; the band ends at BUS_BAND0
BUS_BAND0, BUS_CAB1 = -4.63, 4.80


def spec_bus():
    top = [(5.20, 0.40), (5.19, 0.60, 0), (5.168, 0.625, 0), (5.15, 1.10, 0.04), (5.02, 2.80, 0.10), (4.80, 3.0, 0.25),
           (3.0, 3.02, 0.5), (-5.02, 3.02, 0.15), (-5.14, 2.80, 0.08), (-5.185, 1.10, 0.04), (-5.20, 0.64, 0), (-5.225, 0.61, 0),
           (-5.235, 0.42)]
    pf = Prof(top)
    F = {y: pf.f(y) for y in (0.625, 0.77, 0.90, 1.10, 1.22, 2.46, 2.80)}
    R = {y: pf.r(y) for y in (0.64, 0.95, 1.05, 1.2, 1.55, 1.62, 1.78, 1.95, 2.62, 2.80)}
    hw = C.GAME["bus"]["hw"]
    doors = [dict(node="Door_FL", game="front leaf", lr=1.0, z0=BUS_DOOR[1], z1=BUS_DOOR[2], rear=False,
                  hinge=np.array([hw, 0.0, BUS_DOOR[2]])),
             dict(node="Door_FL2", game="back leaf", lr=1.0, z0=BUS_DOOR[0], z1=BUS_DOOR[1], rear=True,
                  hinge=np.array([hw, 0.0, BUS_DOOR[0]]))]
    BODY, SK, CR, BLK = ("Body", "bus_body", "body"), ("Body", "bus_skirt", "body"), ("Body", "bus_cream", "body"), ("Body", "trim_black", "body")

    def classify(car, zm, kind, low, sx):
        L0 = car.lod == 0
        if kind in ("floor", "floorside"):
            return BLK
        topk = kind in ("top", "toprail")
        if topk:
            xm = xmid(car, low)
            if zm > F[2.80]:                      # ---- the front
                if zm > F[0.625]:
                    return SK
                if zm > F[1.10]:
                    if between(zm, F[0.77], F[0.90]):
                        if 0.45 < xm < 0.78:
                            return ("Lights_Head", "light_head", "rec_head")
                        if 0.78 <= xm < 0.94:
                            return ("Lights_Indicator", "light_ind", "rec_ind")
                    return BODY
                if xm > 0.94:
                    return CR
                if zm > F[1.22]:
                    return BLK
                if zm < F[2.46] and xm < 0.78:
                    return ("Body", "display", "rec_disp")
                return ("Glass", "glass", "glass:ws")
            if zm > 4.45:
                return CR                         # the dome over the screen
            if zm < R[2.80]:                      # ---- the back
                if zm < R[0.64]:
                    return SK
                if xm > 0.78:
                    if between(zm, R[0.95], R[1.05]):
                        return ("Lights_Reverse", "light_rev", "rec_rev")
                    if between(zm, R[1.05], R[1.2]):
                        return ("Lights_Indicator", "light_ind", "rec_tind")
                    if between(zm, R[1.2], R[1.55]):
                        return ("Lights_Tail", "light_tail", "rec_tail")
                if between(zm, R[1.62], R[1.78]) and 0.2 < xm < 0.64:
                    return ("Body", "trim_black", "rec_vent")
                if between(zm, R[1.95], R[2.62]) and xm < 0.88:
                    return ("Glass", "glass", "glass:rw")
                return BODY
            return BODY                           # the roof
        # ---- the corners
        if zm > F[0.625] or zm < R[0.64]:
            return SK
        if zm > BUS_DOOR[2]:
            if kind in ("glass", "rail"):
                return CR
        if zm < R[2.80] + 0.02 and kind in ("glass", "rail"):
            if between(zm, R[1.05], R[1.2]):
                return ("Lights_Indicator", "light_ind", "rec_tind")
            if between(zm, R[1.2], R[1.55]):
                return ("Lights_Tail", "light_tail", "rec_tail")
            return BODY
        # ---- the door: two glazed leaves in black frames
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
        # ---- the sides
        if kind == "rocker" or (kind == "side" and low in ("s0", "s1")):
            return SK
        if kind == "glass":
            z1 = BUS_PILLARS[0] - 0.03 if sx > 0 else BUS_CAB1
            if BUS_BAND0 < zm < z1:
                if L0 and any(abs(zm - p) < 0.03 for p in BUS_PILLARS):
                    return BLK
                return ("Glass", "glass", "glass:q")
            if sx > 0 and BUS_PILLARS[0] - 0.03 <= zm < BUS_DOOR[0]:
                return BLK
        return BODY

    def extra(L):
        out = list(F.values()) + [R[y] for y in (0.64, 0.95, 1.2, 1.55, 1.95, 2.62, 2.80)] + [BUS_BAND0, BUS_CAB1, 4.45]
        if L < 2:
            out += [R[1.05], R[1.62], R[1.78]]
        if L == 0:
            out += [p + d for p in BUS_PILLARS for d in (-0.03, 0.03)]
        return out

    return dict(
        key="bus", wheel="Wheel_Bus", colour=(1, 1, 1), top=top, doors=doors,
        bot=[(5.20, 0.40), (5.19, 0.31, 0.02), (5.05, 0.28, 0.03), (-5.08, 0.28, 0.03), (-5.225, 0.33, 0.02), (-5.235, 0.42)],
        belt=1.35, crown=0.12, pc=6.0, ins=[0.03, 0.008, 0.0, 0.0, 0.0, 0.0], f2=0.44, sh_min=0.2, pw=0.40, tw=0.03, rk=0.0,
        wingdrop=0.0, flare=0.03, tumble=0.03, bumper_mat="bus_skirt", taper_f=(4.9, 0.0, 2.0), taper_r=(-4.9, 0.0, 2.0),
        bow=[(5.3, 0.2), (4.95, 0.2), (4.5, 0.0), (-4.7, 0.0), (-5.05, -0.12), (-5.3, -0.12)], bow_pow=6.0, bow_x1=0.047,
        bump_f=0.75, bump_r=0.75, cowl=F[1.22], hdr_f=F[2.80], hdr_r=R[2.80], rear_base=R[1.95], bon_f=F[1.22], under=(5.05, -5.08),
        sg_rear=BUS_BAND0, tg_y=0.75, sail=0.05, rear_frame=0.05, scuttle=0.0,
        xrows={"t2": 0.45, "t3": 0.2, "tc": 0.64, "td": 0.78, "te": 0.88, "tf": 0.94, "fb": 0.8},
        sharp=30, soft_rows=("g2", "k", "t1", "tf", "te", "td"), hard=0.0015, dzmax=0.5, extra_z=extra,
        recess={"rec_head": (0.008, 0.03, "trim_black", "lampf"), "rec_ind": (0.008, 0.03, "trim_black", "lampf"),
                "rec_disp": (0.01, 0.012, "trim_black", "disp"), "rec_vent": (0.01, 0.03, "trim_black", "vent"),
                "rec_tail": (0.006, 0.022, "trim_black", "lampr"), "rec_tind": (0.006, 0.022, "trim_black", "lampr"),
                "rec_rev": (0.006, 0.022, "trim_black", "lampr")},
        classify=classify, F=F, R=R, ao=dict(W=2048, H=1024), open=[("Door_FL", 80), ("Door_FL2", -80)], open_dir=(1.0, -0.9, 0.35))


def prism(pt, prof, x0, x1, mat):
    """A convex side profile [(z, y), ...] extruded across the body from x0 to x1."""
    n = len(prof)
    c = np.mean(np.array(prof), 0)
    for i in range(n):
        a, b = prof[i], prof[(i + 1) % n]
        mid = np.array([0, (a[1] + b[1]) * 0.5 - c[1], (a[0] + b[0]) * 0.5 - c[0]])
        pt.flat([(x0, a[1], a[0]), (x1, a[1], a[0]), (x1, b[1], b[0]), (x0, b[1], b[0])], mat, mid)
    for x, sg in ((x0, -1), (x1, 1)):
        for i in range(1, n - 1):
            pt.flat([(x, prof[0][1], prof[0][0]), (x, prof[i][1], prof[i][0]), (x, prof[i + 1][1], prof[i + 1][0])], mat, (sg, 0, 0))


def bus_sash(p):
    """> 0 inside the cream sash: a band leaning back from behind the front wheel, up the side and over the roof."""
    y = min(float(p[1]), 2.9)
    zc = 3.30 - 0.55 * (y - 0.75)
    return min(zc - p[2], p[2] - (zc - 0.9), p[1] - 0.755)


def details_bus(car):
    F, R = car.sp["F"], car.sp["R"]
    g = car.g
    body = car.part("Body")
    body.split(bus_sash, "bus_cream", mats=("bus_body",))
    # the roof pod and two hatches (every LOD: they are part of the outline)
    prism(body, [(1.15, 2.99), (0.93, 3.19), (-1.58, 3.19), (-1.8, 2.99)], -0.82, 0.82, "bus_cream")
    for zc in (3.7, -3.5):
        body.box((0, 3.04, zc), (0.72, 0.05, 0.72), "bus_cream", skip=((1, -1),))
    car.plates(0.50, 0.52)
    if car.lod == 2:
        return
    # mirrors on arms from the top corners
    for sx in (1, -1):
        a = np.array([sx * 1.2, 2.72, 5.02])
        b = np.array([sx * 1.47, 2.62, 5.3])
        c = b + np.array([0, -0.25, 0])
        body.beam(a, b, 0.03, 0.03, "trim_black")
        body.beam(b, c, 0.03, 0.03, "trim_black")
        body.box(c + np.array([0, -0.17, 0]), (0.16, 0.36, 0.07), "trim_black", mats={(2, -1): "chrome"})
    if car.lod != 0:
        return
    # wipers, engine louvres, the gold line over the skirt
    for x0, x1 in ((-0.55, -0.05), (0.5, 1.0)):
        a, b = car.proj("front", x0, 1.17), car.proj("front", x1, 1.75)
        if a is not None and b is not None:
            body.beam(a[0] + a[1] * 0.03, b[0] + b[1] * 0.025, 0.025, 0.02, "rubber", a[1])
            body.box(a[0] + a[1] * 0.02, (0.06, 0.05, 0.05), "trim_black")
    car.rect("Body", "trim_black", "side", -4.55, 1.0, 0.62, 0.42, n=2, m=1, off=0.004, wall=True)
    for k in range(6):
        car.rect("Body", "bus_body", "side", -4.55, 0.83 + 0.068 * k, 0.58, 0.03, n=1, m=1, off=0.012)
    for a, b in ((-5.1, -3.25), (-1.95, 2.15), (3.45, 5.1)):
        car.side_strip("pole", 0.765, 0.022, a, b, off=0.004, n_per_m=1)
    for y in (1.66, 1.74):
        bar(car, "Body", "bus_body", "rear", -0.75, 0.75, y, 0.02, -0.012)
    # hopper bars across the upper part of the windows
    gl = car.part("Glass")
    ps = [BUS_CAB1] + BUS_PILLARS + [BUS_BAND0]
    for sx in (1, -1):
        for a, b in zip(ps[:-1], ps[1:]):
            if sx > 0 and a > BUS_PILLARS[0]:
                continue
            if (a - b) < 1.2 or a > 3.0:
                continue
            body.beam((sx * 1.262, 2.12, a - 0.03), (sx * 1.262, 2.12, b + 0.03), 0.02, 0.035, "trim_black")
    mudflaps(car)
    bus_interior(car)
    car.exhaust(r=0.045, y=0.36)


def bus_interior(car):
    """The saloon: a low floor forward of the back axle and a raised one over it, seats in pairs either side of
    the aisle, a bench across the back, yellow grab poles and rails, wheel boxes, and the driver's cab on the
    right (-x) behind a half screen."""
    pt = car.part("Interior")
    M, FLR, SEAT, POLE = "interior", "floor_grey", "seat_fabric", "pole"
    W, f0, f1, zs, zb, zf, top = 1.215, 0.40, 0.78, -1.3, -5.0, 5.0, 2.8
    pt.flat([(-W, f0, zs), (W, f0, zs), (W, f0, zf), (-W, f0, zf)], FLR, (0, 1, 0))
    pt.flat([(-W, f1, zb), (W, f1, zb), (W, f1, zs), (-W, f1, zs)], FLR, (0, 1, 0))
    pt.flat([(-W, f0, zs), (W, f0, zs), (W, f1, zs), (-W, f1, zs)], POLE, (0, 0, 1))
    pt.flat([(-1.1, top, zb), (1.1, top, zb), (1.1, top, zf - 0.2), (-1.1, top, zf - 0.2)], M, (0, -1, 0))
    for sx in (1, -1):      # the lining under the windows, the coving over them
        z1 = BUS_DOOR[0] - 0.03 if sx > 0 else zf
        for a, b, fl in ((zb, zs, f1), (zs, z1, f0)):
            pt.flat([(sx * W, fl, a), (sx * W, fl, b), (sx * W, 1.33, b), (sx * W, 1.33, a)], M, (-sx, 0, 0))
        pt.flat([(sx * W, 2.52, zb), (sx * W, 2.52, zf - 0.2), (sx * 1.1, top, zf - 0.2), (sx * 1.1, top, zb)], M, (-sx, -1, 0))
        pt.box((sx * 0.93, 0.5 * (f0 + 1.14), car.g.wz), (0.57, 1.14 - f0, 1.2), M, skip=((1, -1),))    # front wheel box
    pt.flat([(-W, f0, zf), (W, f0, zf), (W, 1.2, zf), (-W, 1.2, zf)], M, (0, 0, -1))
    pt.flat([(-W, f1, zb), (W, f1, zb), (W, 1.95, zb), (-W, 1.95, zb)], M, (0, 0, 1))

    def seat(x0, x1, z, fl):
        cx, w = 0.5 * (x0 + x1), abs(x1 - x0)
        pt.box((cx, fl + 0.4, z + 0.03), (w, 0.1, 0.42), SEAT, skip=((1, -1),))
        b = C._nrm(np.array([0, 1, -0.16]))
        pt.obox(np.array([cx, fl + 0.72, z - 0.2]), ((1, 0, 0), b, np.cross((1, 0, 0), b)), (w, 0.6, 0.07), SEAT)
        pt.box((cx, fl + 0.2, z), (0.06, 0.3, 0.06), M, skip=((1, -1), (1, 1)))

    rows_low = [1.75, 0.99, 0.23, -0.53]
    rows_high = [-1.95, -2.71, -3.47, -4.23]
    for sx in (1, -1):
        for z in rows_low:
            seat(sx * 0.32, sx * 1.19, z, f0)
        for z in rows_high:
            seat(sx * 0.32, sx * 1.19, z, f1)
    seat(-1.19, 1.19, -4.78, f1)
    # poles: at the door, down the aisle; rails under the ceiling
    def pole(a, b, r=0.017):
        pt.cyl(a, b, r, 6, POLE)
    for x, z, fl in ((0.62, BUS_DOOR[0] - 0.05, f0), (0.62, BUS_DOOR[2] + 0.02, f0), (-0.32, 3.8, f0)):
        pole((x, fl, z), (x, top, z))
    for z in (1.53, 0.01, -1.32, -2.93, -4.45):
        for sx in (1, -1):
            pole((sx * 0.31, f1 + 0.4 if z < zs else f0 + 0.4, z), (sx * 0.31, top, z))
    for sx in (1, -1):
        pole((sx * 0.36, 2.08, 3.3), (sx * 0.36, 2.08, -4.5), 0.015)
    pole((0.62, 1.1, BUS_DOOR[0] - 0.05), (1.2, 1.1, BUS_DOOR[0] - 0.05))
    # the cab: a raised floor, seat, dash, wheel, the half screen behind the driver and the cab door
    cz0, cx1, cf = 3.85, -0.3, 0.62
    pt.box((0.5 * (-W + cx1), 0.5 * (f0 + cf), 0.5 * (cz0 + zf)), (W + cx1, cf - f0, zf - cz0), FLR, skip=((1, -1),))
    pt.box((0.5 * (-W + cx1), 0.5 * (cf + 1.95), cz0), (W + cx1, 1.95 - cf, 0.04), M)
    pt.box((cx1, 0.5 * (cf + 1.2), 4.25), (0.04, 1.2 - cf, 0.78), M)
    hip = np.array([-0.74, 1.08, 4.2])
    pt.box((hip[0], hip[1] - 0.09, hip[2] + 0.05), (0.5, 0.12, 0.48), SEAT)
    pt.box((hip[0], 0.5 * (cf + hip[1] - 0.15), hip[2] + 0.05), (0.2, hip[1] - 0.15 - cf, 0.2), M, skip=((1, -1), (1, 1)))
    b = C._nrm(np.array([0, 1, -0.12]))
    pt.obox(hip + np.array([0, 0.36, -0.22]), ((1, 0, 0), b, np.cross((1, 0, 0), b)), (0.5, 0.86, 0.08), SEAT)
    pt.box((-0.72, 1.12, 4.84), (0.98, 0.3, 0.3), M, skip=((1, -1),))
    pt.box((-0.74, 1.3, 4.78), (0.4, 0.1, 0.16), M, skip=((1, -1),))
    ring_wheel(pt, np.array([-0.74, 1.24, 4.56]), C._nrm(np.array([0, 0.82, -0.57])), R=0.22)
    pt.box((cx1 + 0.12, 1.32, 4.5), (0.14, 0.2, 0.2), M)          # the ticket machine on its shelf
    car.markers = {"Seat_Cab": hip}


# ============================================================================================ build, export, preview

SPECS = {"van": spec_van, "suv": spec_suv, "bus": spec_bus}
DETAILS = {"van": details_van, "suv": details_suv, "bus": details_bus}


def build_lod(key, lod):
    car = C.Car(SPECS[key](), lod)
    car.build_shell()
    DETAILS[key](car)
    return car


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
    g = car.g
    log("  stations %d, rows %d; doors %s" % (len(car.zs), len(car.rows), "; ".join("%s z %.3f..%.3f hinge %s" % (d["node"], d["z0"], d["z1"], np.round(car.origins[d["node"]], 3)) for d in car.doors)))
    log("  seat driver %s; exhaust tip %s (game %s)" % (np.round(g.seat(-1.0), 3), np.round(getattr(car, "tip", np.zeros(3)), 3), np.round(g.exhaust(), 3)))
    for k, v in car.origins.items():
        if k not in [d["node"] for d in car.doors]:
            log("  origin %s %s" % (k, np.round(v, 3)))
    wheels = C.fit_wheels(car, spec["wheel"])
    meshes = [o for o in obs.values() if o.type == "MESH"]
    lods = {}
    ao_file = "car_%s_ao.png" % key
    if not quick:
        img = C.bake_ao(car, meshes + wheels, "car_%s_ao" % key, samples=96, dist=0.9, floor=0.22, gain=1.1, gamma=1.35,
                        **spec.get("ao", {}))
        C.paint_texture(img)
        C.livery_texture(img)
        C.export(os.path.join(C.MODELS, "car_%s.glb" % key), list(obs.values()), ao_file=ao_file)
    for lod in (1, 2):
        lc = build_lod(key, lod)
        lo = lc.make("L%d_" % lod, "glass_lod")
        lods[lod] = list(lo.values())
        log("  LOD%d %d tris, %d stations" % (lod, sum(lc.tris().values()), len(lc.zs)))
        if not quick:
            C.export(os.path.join(C.MODELS, "car_%s_lod%d.glb" % (key, lod)), lods[lod], "L%d_" % lod, ao_file=ao_file)
    # ---- previews
    C.paint_tint(spec["colour"])
    RND.setup_scene(res=(960, 600))
    w1 = C.fit_wheels(car, spec["wheel"], "_w1_", 1)
    L = g.len
    H = g.roof_top
    tgt = (0, 0, 0.42 * H)
    sets = {0: meshes + wheels, 1: lods[1], 2: lods[2]}

    def show(k):
        for kk, lst in sets.items():
            for o in lst:
                o.hide_render = kk != k
        for o in w1:
            o.hide_render = k == 0
    D = max(L, 2.6 * H)
    opened = spec.get("open", [("Door_FR", 60)])
    od = spec.get("open_dir", (-1.0, -0.9, 0.45))
    shots = [("f34", 0, (1.0, -1.25, 0.42), 1.75 * D, 50, False), ("r34", 0, (-1.0, 1.3, 0.42), 1.75 * D, 50, False),
             ("side", 0, (1.0, 0.0, 0.06), 2.2 * D, 70, False), ("door", 0, od, 1.8 * D, 50, True),
             ("front", 0, (0.0, -1.0, 0.12), max(7.5, 5.6 * H), 70, False), ("rear", 0, (0.0, 1.0, 0.12), max(7.5, 5.6 * H), 70, False),
             ("cf", 0, (0.9, -1.0, 0.25), 1.9 * H, 50, (0.45, -L * 0.5 + 0.1, 0.33 * H)), ("cr", 0, (-0.7, 1.0, 0.3), 2.1 * H, 50, (-0.3, L * 0.5 - 0.1, 0.36 * H)),
             ("lod1", 1, (1.0, -1.25, 0.42), 1.75 * D, 50, False), ("lod2", 2, (1.0, -1.25, 0.42), 1.75 * D, 50, False)]
    paths = []
    for name, k, d, dist, lens, door in shots:
        show(k)
        if door is True:
            for nm, deg in opened:
                if nm in obs:
                    obs[nm].rotation_euler = (0, 0, math.radians(deg))
        p = os.path.join(C.TMP, "car_%s_%s.png" % (key, name))
        RND.shoot(p, door if isinstance(door, tuple) else tgt, d, dist, lens=lens)
        if door is True:
            for nm, deg in opened:
                if nm in obs:
                    obs[nm].rotation_euler = (0, 0, 0)
        paths.append(p)
    B1.tile([p for p in paths if "_cf" not in p and "_cr" not in p], os.path.join(C.PREVIEWS, "car_%s.png" % key), 4)
    B1.tile([p for p in paths if "_cf" in p or "_cr" in p], os.path.join(C.PREVIEWS, "car_%s_close.png" % key), 2)
    log("  preview car_%s.png" % key)


def sheet():
    paths = [os.path.join(C.TMP, "car_%s_%s.png" % (k, v)) for k in KEYS for v in ("f34", "r34")]
    paths = [p for p in paths if os.path.exists(p)]
    if paths:
        B1.tile(paths, os.path.join(C.PREVIEWS, "car_batch2.png"), 2)
        log("contact sheet car_batch2.png (%d views)" % len(paths))


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "car_build2.log"))
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    keys = [a for a in args if a in SPECS] or [k for k in KEYS if k in SPECS]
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
