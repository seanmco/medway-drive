# Medway Drive car bodies, set E: hatch, civic and golf rebuilt (docs/CAR_BODIES_e.md).
#
# Run headless (the Store launcher detaches, so everything goes to tools/blender/car_build_e.log, ending "DONE"):
#   blender-launcher.exe --background --python <abs>/tools/blender/car_build_e.py [-- key ... [quick] [sheet]]
# "quick": no AO bake, no export (previews go to the temp folder only). "sheet": only rebuild previews/car_set_e.png.
#
# Replaces assets/models/car_<key>.glb, _lod1, _lod2, assets/textures/car/car_<key>_ao.png and
# tools/blender/previews/car_<key>.png of batch 1 (car_build.py) with the same invented designs, better made.
import bpy, os, sys, math, json, struct
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_common_e as C
import char_render as RND
from car_common_e import log, _nrm

KEYS = ["hatch", "civic", "golf"]
OLD = os.environ.get("MD_CAR_OLD", "")
UV_F = (0.02, 0.73, 0.48, 0.98)      # atlas rectangles of the nose and the tail
UV_R = (0.52, 0.73, 0.98, 0.98)
I3 = np.eye(3)
HEAD, TAIL, IND, REV = ("Lights_Head", "light_head"), ("Lights_Tail", "light_tail"), ("Lights_Indicator", "light_ind"), ("Lights_Reverse", "light_rev")


def interp(pts):
    pts = sorted(pts)
    a, b = [p[0] for p in pts], [p[1] for p in pts]
    return lambda y, x=0.0: float(np.interp(y, a, b))


def zr_at(top, y):
    """Where the tail of a top profile reaches the height y."""
    z, h = C.chain(top)
    for i in range(len(z) - 1):
        if h[i + 1] >= y > h[i]:
            return float(z[i] + (z[i + 1] - z[i]) * (y - h[i]) / (h[i + 1] - h[i]))
    return float(z[0])


def xmid(car, low):
    f = {"k": 1.0, "t1": 0.93, "c1": 0.0}
    f.update(dict(car.topx))
    r = car.rows
    return 0.5 * (f[low] + f[r[r.index(low) + 1]])


def bonnet_press(z0, z1, amp, x0=0.76, w=0.07):
    """A raised centre to the bonnet with a crease each side, fading out at the screen and the nose."""
    def warp(s, P, zs):
        k = s.ALL.index("k")
        f = np.interp(zs, [z0, z0 + 0.12, z1 - 0.12, z1], [0, amp, amp, 0])
        for j in range(k + 1, P.shape[1]):
            x = P[:, j, 0] / np.maximum(P[:, k, 0], 1e-6)
            P[:, j, 1] += f * np.clip((x0 - x) / w, 0, 1)
    return warp


def base_classify(car, zm, kind, low, sx):
    c = car.classify0(zm, kind, low, sx)
    if kind in ("floor", "floorside") and c[1] == "paint" and not car.in_arch(zm):
        return ("Body", "trim_black", "under")          # the undersides of the bumpers
    return c


XR = {"t1a": 0.83, "t1b": 0.68, "t2": 0.44, "t3": 0.2}


# ============================================================================================ hatch

def spec_hatch():
    top = [(1.90, 0.765), (1.60, 0.835, 0.15), (0.94, 0.93, 0.10), (0.15, 1.405, 0.25), (-0.65, 1.44, 0.5), (-1.43, 1.42, 0.2),
           (-1.80, 0.975, 0.10), (-1.90, 0.845)]
    L = [zr_at(top, y) for y in (0.875, 1.05, 1.135, 1.215)]

    def classify(car, zm, kind, low, sx):
        if L[0] < zm < L[3] and kind in ("top", "toprail") and xmid(car, low) > 0.8:
            if car.lod == 0:
                return ("Body", "trim_black", "lampr")
            return ("Body", "light_tail" if zm < L[1] else "light_ind" if zm < L[2] else "light_rev", "lampr")
        return base_classify(car, zm, kind, low, sx)

    return dict(
        key="hatch", wheel="Wheel_Steel", colour=(0.42, 0.02, 0.03), blunt=True, sharp=30, L=L, classify=classify,
        top=top, bot=[(1.90, 0.28), (1.78, 0.20, 0.06), (-1.76, 0.20, 0.06), (-1.90, 0.30)],
        belt=[(2.0, 0.74), (1.6, 0.80), (1.0, 0.83), (0.8, 0.86), (-1.3, 0.90), (-1.75, 0.93), (-2.0, 0.86)],
        crown=[(2.0, 0.015), (1.0, 0.035), (0.1, 0.05), (-1.4, 0.05), (-1.8, 0.025), (-2.0, 0.015)],
        tumble=0.31, taper_f=(1.35, 0.16, 2.6), taper_r=(-1.3, 0.11, 2.6), tw=0.05, side_abs=(0.105, 0.055), arch_off=(0.0, 0.006, 0.012, 0.018, 0.034),
        ins=[0.040, 0.016, 0.004, 0.0, 0.010, 0.032], hard_rows=("s3",), soft_rows=("g1", "k"),
        bow=[(2.0, 0.055), (1.7, 0.05), (1.0, 0.06), (0.2, 0.05), (-0.6, 0.0), (-1.4, -0.03), (-1.8, -0.05), (-2.0, -0.05)],
        bump_f=0.55, bump_r=0.60, cowl=0.94, hdr_f=0.15, hdr_r=-1.43, rear_base=-1.80, bon_f=1.865, under=(1.78, -1.76),
        sg_rear=-1.32, xrows=XR, extra_z=lambda lod: L if lod < 2 else [L[0], L[3]], warp=bonnet_press(1.0, 1.84, 0.012),
        recess={"lampr": (0.004, 0.034, "trim_black", "lampr")},
        lodrows={1: ["c0", "f2", "s0", "s1", "s2", "s3", "sh", "g2", "k", "t1", "t1a", "t2", "c1"],
                 2: ["c0", "f2", "s0", "s2", "sh", "k", "t1a", "t2", "c1"]})


def sheets_hatch(car):
    L = car.lod

    def front(x, y, d, t, sx):
        if y < 0.552:
            if x < 0.50 and 0.285 < y < 0.385:
                return ("Body", "trim_black", "intake")
            return ("Body", "paint", "bumper")
        if x > 0.335 and d > 0.045 and 0.612 < y < 0.735:
            return ("Body", "trim_black", "lamp") if L < 2 else ("Body", "light_head", "lamp")
        if x < 0.295 and 0.645 < y < 0.70:
            return ("Body", "trim_black", "slot")
        return ("Body", "paint", "body")
    car.end_sheet(True, [(0.15, 0), (0.295, 1), (0.335, 2), (0.50, 1), (("e", 0.10), 0), (("e", 0.045), 2), (("e", 0.016), 0)],
                  [(0.285, 1), (0.385, 1), (0.42, 0), (0.538, 2), (0.552, 2), (0.612, 2), (0.645, 1), (0.70, 1), (0.735, 2), (("t", 0.010), 0)],
                  interp([(0.27, 0.0), (0.285, 0.050), (0.385, 0.078), (0.42, 0.086), (0.538, 0.086), (0.552, 0.050), (0.70, 0.036), (0.735, 0.024), (0.755, 0.010), (0.765, 0.0)]),
                  front, UV_F, corner=0.16,
                  recess={"lamp": (0.005, 0.042, "trim_black"), "slot": (0.004, 0.035, "trim_black"), "intake": (0.006, 0.055, "trim_black")})

    def rear(x, y, d, t, sx):
        if y < 0.60:
            return ("Body", "trim_black", "valance") if y < 0.355 else ("Body", "paint", "bumper")
        if d > 0.05 and y > 0.622:
            if L == 0 and x < 0.40 and 0.655 < y < 0.785:
                return ("Boot", "paint", "press")
            return ("Boot", "paint", "boot")
        return ("Body", "paint", "body")
    car.end_sheet(False, [(0.20, 0), (0.40, 0), (0.55, 0), (("e", 0.09), 0), (("e", 0.05), 1), (("e", 0.016), 0)],
                  [(0.335, 1), (0.355, 0), (0.42, 0), (0.585, 2), (0.60, 2), (0.622, 0), (0.655, 0), (0.785, 0), (("t", 0.012), 0)],
                  interp([(0.30, 0.0), (0.335, 0.034), (0.355, 0.058), (0.42, 0.070), (0.585, 0.070), (0.60, 0.034), (0.655, 0.032), (0.785, 0.022), (0.83, 0.010), (0.845, 0.0)]),
                  rear, UV_R, corner=0.15, recess={"press": (0.010, 0.014, "paint")})


def details_hatch(car):
    L, bk = car.lod, car.block
    F, R = car.face_pos(True), car.face_pos(False)
    for n in ("Boot", "Bonnet"):
        car.lining(n)
    # ---- nose: small upright lamps (a fluted lens in a bright reflector, amber in the outer end), a slim slot, a low intake
    car.rect_lamp(*HEAD, F, 0.345, 0.535, 0.622, 0.727, off=-0.006, deep=0.022, edge=0.014, ribs=7, lod=1)
    car.rect_lamp(*IND, F, 0.542, 0.648, 0.622, 0.727, off=-0.006, deep=0.012, edge=0.007, ribs=4, lod=1)
    for y in (0.660, 0.6835):
        bk(True, "Body", "trim_black", 0.0, 0.29, y - 0.006, y + 0.006, off=-0.004, thick=0.026, n=3)
    for y in (0.318, 0.352):
        bk(True, "Body", "trim_black", 0.0, 0.495, y - 0.006, y + 0.006, off=-0.012, thick=0.03, n=4)
    for x in (0.14, 0.32):
        bk(True, "Body", "trim_black", x - 0.006, x + 0.006, 0.287, 0.383, off=-0.018, thick=0.03, n=1)
    # ---- black rubbing strips on the corners of both bumpers, in line with the strip along the doors
    bk(True, "Body", "trim_black", 0.34, 0.70, 0.468, 0.516, off=0.010, thick=0.02, n=6)
    bk(False, "Body", "trim_black", 0.0, 0.74, 0.468, 0.516, off=0.010, thick=0.02, n=8)
    if L == 0:
        for za, zb in ((car.zf_b + 0.02, car.zN - 0.004), (car.zT + 0.004, car.zr_b - 0.02)):
            car.side_strip("trim_black", 0.492, 0.048, za, zb, off=0.010, n_per_m=20)
    car.side_strip("trim_black", 0.492, 0.048, -0.865, 0.865, off=0.012, n_per_m=5)
    # ---- tail: tall lamps up the back pillars, either side of the glass
    P = car.shell_pos("k", "t1a")
    z0, z1, z2, z3 = car.sp["L"]
    g = 0.004
    for (nd, mt), a, b, rb in ((TAIL, z0, z1, 5), (IND, z1, z2, 3), (REV, z2, z3, 3)):
        car.slab(nd, mt, P, a + g, b - g, 0.07, 0.93, off=-0.010, thick=0.024, ribs=rb, h=0.004, axis=0)
    bk(False, *TAIL, 0.50, 0.62, 0.392, 0.420, off=0.003, thick=0.015, n=2)            # reflectors in the bumper
    bk(False, "Boot", "trim_black", 0.0, 0.17, 0.800, 0.822, off=0.014, thick=0.02, n=2)       # the tailgate's pull
    if L == 0:
        for x in (-0.13, 0.13):
            car.part("Body").box((x, 0.602, car.end_z(False, 0, 0.59) + 0.006), (0.05, 0.014, 0.03), "trim_black")
    car.plates(0.468, 0.72)
    car.mirrors3((0.165, 0.108, 0.085), "trim_black")
    car.handles2("trim_black", dy=-0.085)
    finish(car, whip=(0.0, -1.22))


# ============================================================================================ civic

def spec_civic():
    top = [(2.165, 0.705), (1.90, 0.765, 0.12), (1.08, 0.895, 0.10), (0.08, 1.385, 0.28), (-0.5, 1.42, 0.5), (-1.05, 1.39, 0.3),
           (-2.02, 0.99, 0.08), (-2.13, 0.968)]
    return dict(
        key="civic", wheel="Wheel_Multi", colour=(0.80, 0.81, 0.83), blunt=True, sharp=30, top=top, classify=base_classify, dzmax=0.21,
        bot=[(2.165, 0.25), (2.05, 0.18, 0.06), (-2.0, 0.19, 0.06), (-2.13, 0.30)],
        belt=[(2.3, 0.68), (1.8, 0.76), (1.1, 0.81), (0.6, 0.84), (-1.4, 0.92), (-2.0, 0.95), (-2.3, 0.90)],
        crown=[(2.3, 0.012), (1.1, 0.035), (0.1, 0.05), (-1.0, 0.05), (-2.0, 0.02), (-2.3, 0.012)],
        tumble=0.36, taper_f=(1.45, 0.18, 2.6), taper_r=(-1.4, 0.12, 2.6), tw=0.05, side_abs=(0.075, 0.040), arch_off=(0.0, 0.005, 0.010, 0.014, 0.030),
        ins=[0.040, 0.016, 0.006, 0.0, 0.012, 0.034], hard_rows=("s3",), soft_rows=("g1", "k"),
        bow=[(2.3, 0.06), (1.9, 0.05), (1.1, 0.07), (0.1, 0.05), (-0.6, 0.0), (-1.1, -0.03), (-2.0, -0.05), (-2.3, -0.05)],
        bump_f=0.54, bump_r=0.68, cowl=1.08, hdr_f=0.08, hdr_r=-1.05, rear_base=-2.02, bon_f=2.13, under=(2.05, -2.0),
        sg_rear=-1.80, skirt_mat="trim_black", xrows={k: v for k, v in XR.items() if k != "t1a"}, warp=bonnet_press(1.14, 2.12, 0.016))


def sheets_civic(car):
    L = car.lod

    def warp(x, y, xe):       # the intake narrows towards the ground; its corner pods lean with it
        if y < 0.40:
            x -= 0.07 * (0.40 - y) / 0.13 * min(x / 0.47, 1) * (1 if x < 0.5 else 0.4)
        return x, y

    def front(x, y, d, t, sx):
        if y < 0.55:
            if 0.27 < y < 0.40 and x < 0.47:
                return ("Body", "trim_black", "intake")
            if 0.27 < y < 0.40 and x > 0.53 and d > 0.05:
                return ("Body", "trim_black", "pod")
            return ("Body", "trim_black" if y < 0.268 else "paint", "bumper")
        if d > 0.028 and 0.612 < y and t > 0.013:
            return ("Body", "light_head" if L == 2 and x > 0.31 else "trim_black", "band")
        return ("Body", "paint", "body")
    car.end_sheet(True, [(0.16, 0), (0.31, 2), (0.47, 1), (0.53, 1), (("e", 0.09), 0), (("e", 0.05), 1), (("e", 0.028), 0), (("e", 0.012), 0)],
                  [(0.268, 1), (0.40, 1), (0.44, 0), (0.532, 2), (0.55, 2), (0.612, 2), (0.645, 0), (("t", 0.013), 2)],
                  interp([(0.24, 0.0), (0.268, 0.066), (0.40, 0.088), (0.44, 0.094), (0.532, 0.092), (0.55, 0.066), (0.612, 0.058), (0.645, 0.044), (0.69, 0.014), (0.705, 0.0)]),
                  front, UV_F, corner=0.20, warp=warp,
                  recess={"band": (0.004, 0.036, "trim_black"), "intake": (0.006, 0.06, "trim_black"), "pod": (0.005, 0.045, "trim_black")})

    def rear(x, y, d, t, sx):
        if y < 0.68:
            if y < 0.40 and x < 0.60 and y > 0.32:
                return ("Body", "trim_black", "diffuser")
            return ("Body", "trim_black" if y < 0.33 else "paint", "bumper")
        lid = d > 0.05 and y > 0.70
        if 0.838 < y < 0.918 and d > 0.022:
            return ("Boot" if lid else "Body", "trim_black", "band") if L < 2 else ("Body", "light_tail", "band")
        if lid:
            if L == 0 and x < 0.42 and y < 0.82:
                return ("Boot", "paint", "press")
            return ("Boot", "paint", "boot")
        return ("Body", "paint", "body")
    car.end_sheet(False, [(0.20, 0), (0.42, 0), (0.60, 0), (("e", 0.09), 0), (("e", 0.05), 1), (("e", 0.022), 2)],
                  [(0.325, 1), (0.40, 0), (0.46, 0), (0.665, 2), (0.68, 2), (0.70, 0), (0.82, 0), (0.838, 2), (0.918, 2), (("t", 0.012), 0)],
                  interp([(0.30, 0.0), (0.325, 0.050), (0.40, 0.078), (0.46, 0.088), (0.665, 0.084), (0.68, 0.042), (0.82, 0.034), (0.838, 0.036), (0.918, 0.034), (0.955, 0.016), (0.968, 0.0)]),
                  rear, UV_R, corner=0.17,
                  recess={"press": (0.008, 0.012, "paint"), "band": (0.004, 0.034, "trim_black"), "diffuser": (0.006, 0.05, "trim_black")})


def details_civic(car):
    L, bk = car.lod, car.block
    F, R = car.face_pos(True), car.face_pos(False)
    for n in ("Boot", "Bonnet"):
        car.lining(n)
    # ---- nose: slim lamps at the ends of a black band: two small projectors over a bright blade, amber at the tip
    for x in (0.355, 0.435):
        car.round_lamp(True, *HEAD, x, 0.652, 0.026, off=-0.006, deep=0.020, segs=10, rw=0.005)
    car.rect_lamp(*HEAD, F, 0.475, 0.575, 0.628, 0.674, off=-0.006, deep=0.016, edge=0.007, ribs=5)
    bk(True, *HEAD, 0.325, 0.575, 0.6165, 0.6235, off=-0.004, thick=0.02, n=4)
    car.rect_lamp(*IND, F, 0.583, 0.665, 0.619, 0.670, off=-0.006, deep=0.010, edge=0.005, ribs=4)
    bk(True, *HEAD, 0.325, 0.57, 0.62, 0.672, n=2, lod=1) if L == 1 else None
    bk(True, *IND, 0.58, 0.665, 0.62, 0.668, n=1, lod=1) if L == 1 else None
    bk(True, "Body", "trim_black", 0.0, 0.295, 0.634, 0.642, off=-0.010, thick=0.02, n=2)
    bk(True, "Body", "trim_black", 0.0, 0.295, 0.658, 0.666, off=-0.010, thick=0.02, n=2)
    # ---- the intake: three blades and dividers; a round fog lamp in each pod
    for k, y in enumerate((0.302, 0.334, 0.366)):
        bk(True, "Body", "trim_black", 0.0, 0.405 + 0.018 * k, y - 0.005, y + 0.005, off=-0.014, thick=0.03, n=3)
    for x in (0.12, 0.27):
        bk(True, "Body", "trim_black", x - 0.005, x + 0.005, 0.27, 0.398, off=-0.02, thick=0.03, n=1)
    car.round_lamp(True, *HEAD, 0.578, 0.334, 0.034, off=-0.012, deep=0.018, segs=12, rw=0.006, flutes=4)
    if L == 0:
        car.side_strip("trim_black", lambda z: 0.205, 0.028, car.zf_b + 0.03, car.zN - 0.01, off=0.012, n_per_m=12)
    # ---- tail: one light bar right across, on the lid and the wings; lip on the edge of the hatch
    for (nd, mt), a, b, rb in ((REV, 0.012, 0.085, 3), (TAIL, 0.093, 0.585, 10), (IND, 0.593, 0.735, 5)):
        car.slab(nd, mt, R, a, b, 0.850, 0.906, off=-0.004, thick=0.028, ribs=rb, h=0.005, lod=1)
    for x in (0.10, 0.28, 0.46):
        bk(False, "Body", "trim_black", x - 0.008, x + 0.008, 0.31, 0.402, off=0.0, thick=0.05, n=1)
    bk(False, *TAIL, 0.53, 0.66, 0.445, 0.470, off=0.003, thick=0.015, n=2)
    if L < 2:
        z0 = car.zones["rb"] - 0.075
        secs = []
        for x in np.linspace(-0.63, 0.63, 7 if L == 0 else 3):
            u = abs(x) / 0.63
            hz = lambda dz: car.proj("top", x, z0 + dz - 0.045 * (1 - u ** 2))[0]
            a, b = hz(0.05), hz(-0.045)
            h = 0.030 * (1 - 0.45 * u ** 4)
            secs.append([a + [0, -0.004, 0], b + [0, h - 0.004, -0.010], b + [0, h + 0.008, -0.014], a + [0, 0.004, 0]])
            secs[-1] = [np.array(p) for p in secs[-1]] + [b + np.array([0, -0.004, 0])]
            secs[-1] = [secs[-1][k] for k in (0, 3, 2, 1, 4)]
        car.loft("Boot", "paint", secs)
    car.plates(0.468, 0.76)
    car.mirrors3((0.17, 0.10, 0.09), "paint")
    car.handles2("paint", dy=-0.085)
    finish(car, pipe=0.036, fin=-0.93)


# ============================================================================================ golf

def spec_golf():
    top = [(2.065, 0.805), (1.0, 0.93, 0.025), (0.22, 1.445, 0.045), (-0.7, 1.49, 0.5), (-1.60, 1.468, 0.03), (-1.93, 1.00, 0.02), (-2.03, 0.93)]
    return dict(
        key="golf", wheel="Wheel_Steel", colour=(0.30, 0.38, 0.32), blunt=True, sharp=22, top=top, classify=base_classify, dzmax=0.21,
        bot=[(2.065, 0.31), (1.98, 0.22, 0.03), (-1.95, 0.22, 0.03), (-2.03, 0.33)],
        belt=[(2.2, 0.785), (1.0, 0.875), (-1.9, 0.905), (-2.2, 0.90)], wingdrop=0.012, sh_min=0.5,
        crown=[(2.2, 0.008), (1.0, 0.012), (0.2, 0.030), (-1.6, 0.030), (-1.95, 0.012), (-2.2, 0.008)], pc=4.0,
        ins=[0.040, 0.020, 0.012, 0.0, 0.0, 0.014], rk=0.004, side_abs=(0.135, 0.075), arch_off=(0.0, 0.006, 0.012, 0.018, 0.040), tumble=0.22,
        taper_f=(1.70, 0.045, 2.0), taper_r=(-1.72, 0.035, 2.0), fade=0.02, tw=0.045, flare=0.014,
        bow=[(2.2, 0.03), (1.0, 0.035), (0.2, 0.03), (-0.6, 0.0), (-1.6, -0.02), (-2.2, -0.03)],
        hard_rows=("s3", "sh", "k"),
        bump_f=0.555, bump_r=0.605, cowl=1.0, hdr_f=0.22, hdr_r=-1.60, rear_base=-1.93, bon_f=2.035, under=(1.98, -1.95),
        sg_rear=-1.36, bumper_mat="trim_black", pillar_mat="paint", sail=0.09, xrows=XR, warp=bonnet_press(1.06, 2.03, 0.014, x0=0.80, w=0.05))


def sheets_golf(car):
    L = car.lod

    def front(x, y, d, t, sx):
        if y < 0.560:
            if 0.50 < x < 0.72 and 0.474 < y < 0.534:
                return ("Body", "trim_black", "ind")
            if x < 0.46 and 0.345 < y < 0.405:
                return ("Body", "trim_black", "intake")
            return ("Body", "trim_black", "bumper")
        if d > 0.026 and 0.592 < y < 0.782:
            return ("Body", "trim_black", "panel")
        return ("Body", "paint", "body")
    car.end_sheet(True, [(0.20, 0), (0.46, 0), (0.50, 0), (0.72, 0), (("e", 0.026), 2), (("e", 0.010), 0)],
                  [(0.325, 1), (0.345, 0), (0.405, 0), (0.474, 0), (0.534, 0), (0.545, 2), (0.560, 2), (0.592, 2), (0.782, 2), (("t", 0.008), 0)],
                  interp([(0.31, 0.0), (0.325, 0.040), (0.405, 0.060), (0.545, 0.062), (0.560, 0.028), (0.592, 0.028), (0.782, 0.020), (0.797, 0.012), (0.805, 0.0)]),
                  front, UV_F, corner=0.045,
                  recess={"panel": (0.004, 0.040, "trim_black"), "ind": (0.004, 0.022, "trim_black"), "intake": (0.005, 0.045, "trim_black")})

    def rear(x, y, d, t, sx):
        if y < 0.61:
            return ("Body", "trim_black", "bumper")
        if x > 0.668 and d > 0.022 and 0.648 < y < 0.900:
            if L == 0:
                return ("Body", "trim_black", "lamp")
            return ("Body", "light_ind" if y > 0.83 else "light_tail", "lamp")
        if x < 0.655 and y > 0.632 or (y > 0.900 and d > 0.045):
            if L == 0 and x < 0.40 and 0.685 < y < 0.855:
                return ("Boot", "paint", "press")
            return ("Boot", "paint", "boot")
        return ("Body", "paint", "body")
    car.end_sheet(False, [(0.20, 0), (0.40, 0), (0.53, 0), (0.655, 1), (0.668, 2), (("e", 0.045), 0), (("e", 0.022), 2)],
                  [(0.345, 1), (0.44, 0), (0.595, 2), (0.610, 2), (0.632, 0), (0.648, 2), (0.685, 0), (0.83, 2), (0.855, 0), (0.900, 2), (("t", 0.008), 0)],
                  interp([(0.33, 0.0), (0.345, 0.034), (0.44, 0.060), (0.595, 0.060), (0.610, 0.026), (0.855, 0.020), (0.900, 0.016), (0.922, 0.010), (0.93, 0.0)]),
                  rear, UV_R, corner=0.045, recess={"press": (0.008, 0.012, "paint"), "lamp": (0.004, 0.034, "trim_black")})


def details_golf(car):
    L, bk = car.lod, car.block
    car.origins["Bonnet"], car.origins["Boot"] = np.array([0, 0.936, 1.0]), np.array([0, 1.439, -1.60])     # hinges as in batch 1
    F, R = car.face_pos(True), car.face_pos(False)
    for n in ("Boot", "Bonnet"):
        car.lining(n)
    # ---- nose: two round lamps a side in a black panel right across, bright bars and dividers between them
    car.round_lamp(True, *HEAD, 0.672, 0.687, 0.076, off=-0.010, deep=0.034, segs=20, rw=0.009, flutes=7, lod=1)
    car.round_lamp(True, *HEAD, 0.500, 0.687, 0.062, off=-0.010, deep=0.030, segs=18, rw=0.008, flutes=6, lod=1)
    if L == 2:
        for x, r in ((0.672, 0.066), (0.500, 0.052)):
            bk(True, "Body", "light_head", x - r, x + r, 0.687 - r, 0.687 + r, n=1, lod=2)
    for k in range(5):
        y = 0.615 + 0.036 * k
        bk(True, "Body", "chrome" if k % 2 == 0 else "trim_black", 0.0, 0.415, y - 0.0055, y + 0.0055, off=-0.006, thick=0.022, n=2)
    for x in (0.14, 0.28, 0.420):
        bk(True, "Body", "trim_black", x - 0.004, x + 0.004, 0.596, 0.778, off=-0.012, thick=0.026, n=1)
    # ---- bumpers: indicators set in, a slot, a bright insert along the ledge that carries round the corners
    car.rect_lamp(*IND, F, 0.506, 0.714, 0.480, 0.528, off=-0.004, deep=0.010, edge=0.005, ribs=8)
    bk(True, *IND, 0.52, 0.70, 0.482, 0.526, n=1, lod=1) if L == 1 else None
    bk(True, "Body", "trim_black", 0.0, 0.455, 0.370, 0.380, off=-0.010, thick=0.025, n=3)
    for front, x0 in ((True, 0.30), (False, 0.0)):
        bk(front, "Body", "chrome", x0, 0.795 if front else 0.80, 0.440, 0.450, off=0.004, thick=0.012, n=5)
    if L == 0:
        for za, zb in ((car.zf_b + 0.008, car.zN + 0.0), (car.zT + 0.0, car.zr_b - 0.008)):
            zc = 0.5 * (za + zb)
            fr = zc > 0
            y1 = car.sp["bump_f"] - 0.004 if fr else car.sp["bump_r"] - 0.004
            car.side_strip("trim_black", (y1 + 0.455) / 2, y1 - 0.455, za, zb, off=0.016, n_per_m=12)
            car.side_strip("trim_black", 0.400, 0.075, za, zb, off=0.016, n_per_m=12)
            car.side_strip("chrome", 0.445, 0.010, za, zb, off=0.010, n_per_m=12)
    # ---- tail: narrow upright stacks on the corners
    for (nd, mt), a, b, rb in ((IND, 0.832, 0.893, 3), (TAIL, 0.706, 0.826, 6), (REV, 0.655, 0.700, 2)):
        car.slab(nd, mt, R, 0.676, 0.808, a, b, off=-0.002, thick=0.03, ribs=rb, h=0.0045, axis=1)
    car.side_strip("trim_black", 0.52, 0.055, -0.905, 0.895, off=0.012, n_per_m=5)
    if L == 0:
        car.side_strip("chrome", 0.52, 0.010, -0.90, 0.89, off=0.0145, n_per_m=5)
        # rain gutters: a thin black rail from the foot of the screen pillar over the doors to the tail
        pos = car.shell_pos("g2", "k")
        zz = [0.90, 0.72, 0.54, 0.38, 0.26, 0.18, 0.05, -0.25, -0.60, -0.95, -1.30, -1.55]
        for sx in (1, -1):
            pts = [pos(z, 0.90, 0.006) * np.array([sx, 1, 1]) for z in zz]
            for a, b in zip(pts[:-1], pts[1:]):
                car.part("Body").beam(a, b + (b - a) * 0.02, 0.012, 0.014, "trim_black")
        for x in (-0.13, 0.13):
            car.part("Body").box((x, 0.614, car.end_z(False, 0, 0.60) + 0.006), (0.05, 0.014, 0.03), "trim_black")
    bk(False, "Boot", "chrome", 0.0, 0.05, 0.872, 0.892, off=0.012, thick=0.02, n=1)       # lock and pull
    car.plates(0.470, 0.77)
    car.mirrors3((0.165, 0.105, 0.075), "trim_black")
    car.handles2("chrome", dy=-0.105)
    finish(car, pipe=0.026)
    if L == 0:   # a whip aerial on the front wing
        b = car.proj("top", 0.74, 1.08)[0]
        car.part("Body").cyl(b, b + np.array([0.03, 0.66, -0.20]), 0.004, 4, "trim_black")
        car.part("Body").cyl(b - np.array([0, 0.01, 0]), b + np.array([0, 0.012, 0]), 0.014, 8, "trim_black", cap_b="trim_black")


def finish(car, pipe=0.03, whip=None, fin=None):
    """What all three share: wipers, pipe, cabin, fuel flap, side repeaters, mud flaps, scuttle vents."""
    car.wipers()
    car.exhaust(r=pipe)
    if car.lod:
        return
    hip = car.g.seat(-1.0, True)
    car.cabin(hip[2] - 0.36, seats=4, zhead=car.zones["rb"] + 0.04)
    car.downpipe()
    car.sill_backing()
    car.backing(0.5 * (car.doors[0]["z0"] + car.doors[2]["z1"]), half=0.075)
    car.backing(car.doors[2]["z0"], lo="s3")
    d = car.doors[0]
    z = d["z1"] + 0.085
    y = car.ys_at(z) - 0.15
    car.rect("Lights_Indicator", "light_ind", "side", z, y, 0.075, 0.030, n=1, m=1, off=0.007, wall=True)
    zf = -car.g.wzr - 0.18
    if not car.sp.get("for_ao"):      # the atlas is mirrored: a one-sided part must not shade it
        car.rect("Body", "paint", "side", zf, car.ys_at(zf) - 0.085, 0.15, 0.12, n=1, m=1, off=0.003, both=False, sx=1, wall=True)
    for sx in (1, -1):
        for a in (car.g.wz, -car.g.wzr):
            zz = a - car.ra + 0.012
            car.part("Body").box((sx * (car.g.hw - 0.15), 0.21, zz), (0.22, 0.17, 0.012), "rubber")
    if whip:
        h = car.proj("top", *whip)
        car.part("Body").pad(h[0] + np.array([0, 0.008, 0]), I3, (0.035, 0.02, 0.06), 0.006, "trim_black")
        car.part("Body").cyl(h[0] + np.array([0, 0.012, 0]), h[0] + np.array([0, 0.19, -0.20]), 0.0035, 5, "trim_black")
    if fin:
        h = car.proj("top", 0.0, fin)
        car.part("Body").blob(h[0] + np.array([0, 0.012, 0]), (0.022, 0.045, 0.075), "trim_black", segs=8, rings=4)


SPECS = {"hatch": spec_hatch, "civic": spec_civic, "golf": spec_golf}
SHEETS = {"hatch": sheets_hatch, "civic": sheets_civic, "golf": sheets_golf}
DETAILS = {"hatch": details_hatch, "civic": details_civic, "golf": details_golf}


# ============================================================================================ build, export, preview

def build_lod(key, lod, **over):
    car = C.CarE(dict(SPECS[key](), **over), lod)
    SHEETS[key](car)
    car.weld()
    car.build_shell()
    car.build_sheets()
    log("  LOD%d end seams: %d filler tris, widest gap %.4f m" % ((lod,) + car.stitch()))
    DETAILS[key](car)
    return car


def glb_info(path):
    """{node: tris}, bounds and origins of a .glb, read from its JSON (accessor min / max)."""
    b = open(path, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    js = json.loads(b[20:20 + n])
    out, lo, hi, org = {}, np.full(3, 1e9), np.full(3, -1e9), {}
    mats = set()
    for nd in js["nodes"]:
        t = np.array(nd.get("translation", [0, 0, 0]))
        org[nd["name"]] = t
        if "mesh" in nd:
            k = 0
            for p in js["meshes"][nd["mesh"]]["primitives"]:
                k += js["accessors"][p["indices"]]["count"] // 3
                a = js["accessors"][p["attributes"]["POSITION"]]
                mats.add(js["materials"][p["material"]]["name"])
                lo, hi = np.minimum(lo, np.array(a["min"]) + t), np.maximum(hi, np.array(a["max"]) + t)
            out[nd["name"]] = k
    return out, lo, hi, org, mats, [i["uri"] for i in js.get("images", [])]


def compare(key):
    for x in ("", "_lod1", "_lod2"):
        fn = "car_%s%s.glb" % (key, x)
        if not os.path.exists(os.path.join(OLD, fn)):
            continue
        a, b = glb_info(os.path.join(OLD, fn)), glb_info(os.path.join(C.MODELS, fn))
        log("  CHECK %s: tris %d -> %d; bounds old %s..%s new %s..%s" % (fn, sum(a[0].values()), sum(b[0].values()), np.round(a[1], 3), np.round(a[2], 3), np.round(b[1], 3), np.round(b[2], 3)))
        log("    nodes missing %s, added %s; materials missing %s, added %s; images %s / %s" % (sorted(set(a[3]) - set(b[3])), sorted(set(b[3]) - set(a[3])), sorted(a[4] - b[4]), sorted(b[4] - a[4]), a[5], b[5]))
        log("    origins that moved: %s" % {k: (np.round(a[3][k], 3).tolist(), np.round(b[3][k], 3).tolist()) for k in a[3] if k in b[3] and np.linalg.norm(a[3][k] - b[3][k]) > 0.0015})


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
    r = math.radians
    for n, rot in (("Door_FR", (0, 0, r(60))), ("Door_RR", (0, 0, r(55))), ("Boot", (r(62), 0, 0)), ("Bonnet", (r(-48), 0, 0))):
        if n in obs:
            obs[n].rotation_euler = rot if n in on else (0, 0, 0)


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
    wheels = C.fit_wheels(car, spec["wheel"])
    meshes = [o for o in obs.values() if o.type == "MESH"]
    lods = {}
    if not quick:
        occ = [o for o in build_lod(key, 0, for_ao=True).make("AO_").values()]
        img = C.bake_ao(car, [o for o in occ if o.type == "MESH"] + wheels, "car_%s_ao" % key, samples=128, dist=0.9, floor=0.22, gain=1.10, gamma=1.35)
        for o in occ:
            bpy.data.objects.remove(o, do_unlink=True)
        C.paint_texture(img)
        C.export(os.path.join(C.MODELS, "car_%s.glb" % key), list(obs.values()))
    for lod in (1, 2):
        lc = build_lod(key, lod)
        lo = lc.make("L%d_" % lod, "glass_lod")
        lods[lod] = list(lo.values())
        log("  LOD%d %d tris, %d stations, nodes %s" % (lod, sum(lc.tris().values()), len(lc.zs), list(lo)))
        if not quick:
            C.export(os.path.join(C.MODELS, "car_%s_lod%d.glb" % (key, lod)), lods[lod], "L%d_" % lod)
    if not quick:
        compare(key)
    # ---- previews
    C.paint_tint(spec["colour"])
    RND.setup_scene(res=(960, 600))
    w1 = C.fit_wheels(car, spec["wheel"], "_w1_", 1)
    L = g.len
    tgt = (0, 0, 0.55)
    sets = {0: meshes + wheels, 1: lods[1], 2: lods[2]}
    zd = car.doors[0]["z1"]
    shots = [("f34", 0, (1.0, -1.25, 0.42), 1.75 * L, 50, tgt, ()), ("r34", 0, (-1.0, 1.3, 0.42), 1.75 * L, 50, tgt, ()),
             ("side", 0, (1.0, 0.0, 0.06), 2.2 * L, 70, tgt, ()), ("open", 0, (-0.85, 1.15, 0.55), 1.8 * L, 50, tgt, ("Door_FR", "Door_RR", "Boot")),
             ("front", 0, (0.0, -1.0, 0.12), 1.55 * L, 70, tgt, ()), ("rear", 0, (0.0, 1.0, 0.12), 1.55 * L, 70, tgt, ()),
             ("door", 0, (-1.0, -0.9, 0.45), 1.8 * L, 50, tgt, ("Door_FR", "Bonnet")), ("cabin", 0, (-1.0, 0.12, 0.40), 1.75, 32, (0.0, 0.05, 0.86), ("Door_FR", "Door_RR")),
             ("cf", 0, (0.75, -1.0, 0.25), 2.1, 50, (0.42, -L * 0.46, 0.60), ()), ("cr", 0, (-0.7, 1.0, 0.3), 2.4, 50, (-0.35, L * 0.45, 0.75), ()),
             ("lod1", 1, (1.0, -1.25, 0.42), 1.75 * L, 50, tgt, ()), ("lod2", 2, (1.0, -1.25, 0.42), 1.75 * L, 50, tgt, ()),
             ("pillar", 0, (1.0, -0.75, 0.55), 1.7, 50, (0.75, -zd, 0.88), ()), ("bench", 0, (-1.0, -0.35, 0.5), 1.6, 34, (-0.1, 1.0, 0.75), ("Door_FR", "Door_RR")),
             ("lampf", 0, (0.35, -1.0, 0.12), 0.95, 50, (0.45, -L * 0.5, 0.62), ()), ("lod1r", 1, (-1.0, 1.3, 0.42), 1.75 * L, 50, tgt, ())]
    if quick:
        shots = [q for q in shots if q[0] in ("f34", "r34", "side", "open", "door", "cf", "cr", "pillar")]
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
    pose(obs, ())
    tile(paths, os.path.join(C.TMP if quick else C.PREVIEWS, "car_%s.png" % key), 4)
    log("  preview car_%s.png" % key)


def sheet():
    paths = []
    for k in KEYS:
        for v in ("f34", "r34"):
            paths += [os.path.join(OLD, "old_%s_%s.png" % (k, v)), os.path.join(C.TMP, "car_%s_%s.png" % (k, v))]
    if all(os.path.exists(p) for p in paths):
        tile(paths, os.path.join(C.PREVIEWS, "car_set_e.png"), 4)
        log("contact sheet car_set_e.png (a row per car: old front, new front, old rear, new rear)")
    else:
        log("no contact sheet, missing: %s" % [p for p in paths if not os.path.exists(p)])


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "car_build_e.log"))
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    keys = [a for a in args if a in SPECS] or KEYS
    import traceback
    try:
        if "sheet" not in args:
            for k in keys:
                try:
                    build(k, "quick" in args)
                except Exception:
                    log(traceback.format_exc())
        if "quick" not in args:
            sheet()
    except Exception:
        log(traceback.format_exc())
    log("DONE")
