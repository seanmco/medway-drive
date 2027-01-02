# Three light aircraft of our own invention for Rochester Airport:
#   dunlin     two-seat low-wing trainer, fixed nosewheel, bubble canopy
#   whimbrel   four-seat high-wing tourer, wing struts, fixed nosewheel
#   turnstone  small two-seat helicopter on skids
# Not copies of any real type; the names are wading birds of the estuary.
#
# Origin: on the ground under the centre of gravity, nose Blender -Y (game +Z). Sizes and the places of the wheels must
# match AircraftModel.STYLES in scripts/aircraft_model.gd. Moving parts are objects of their own with the origin on
# the hinge: prop, prop_disc, ail_l, ail_r, flap_l, flap_r, elev, rudder, wheel_l, wheel_r, wheel_n, leg_n, stick_l, stick_r,
# rotor, rotor_disc, trotor, trotor_disc, and the needles nd_speed, nd_alt, nd_vsi, nd_rpm, nd_att.
# Each type is written three times: air_<name>.glb (near), _lod1 (middle), _lod2 (far).
#
# Run: blender-launcher.exe --background --python tools/blender/air_aircraft.py -- <log file> [preview folder] [only this name]
import sys, os, math, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import air_common
importlib.reload(air_common)
from air_common import *

DARK = "#26282c"
SEAT = "#4a4038"
HALF = [-90, -72, -54, -38, -24, -14, -8, 6, 20, 34, 48, 62, 76, 90]      # -14..-8 and -8..6 are the two stripes
HALF1 = [-90, -54, -14, -8, 6, 34, 62, 90]
HALF2 = [-90, -14, 6, 34, 90]


def ring(lod):
    h = [HALF, HALF1, HALF2][lod]
    return h + [180 - a for a in h[::-1][1:-1]]


def mid(angles, j):
    a, b = angles[j], angles[(j + 1) % len(angles)]
    if b < a:
        b += 360
    m = (a + b) / 2
    m = (m + 90) % 360 - 90
    return m if m <= 90 else 180 - m


def stripes(m):
    if -14 < m < -8:
        return "paint_c"
    if -8 < m < 6:
        return "paint_b"
    return "paint_a"


def width_at(s, z):
    """Half width of a loft section at height z."""
    zm, hh = (s[2] + s[3]) / 2, (s[3] - s[2]) / 2
    return s[1] * max(0.0, 1 - min(1.0, abs((z - zm) / hh)) ** s[4]) ** (1 / s[4])


def inside(b, S, A, f1, f0, floor, top, key="#3a3d42", front=DARK):
    """The cabin's inside, from f1 back to f0: an inner skin up to the angle `top`, a floor and a wall at each end, all
    inside the body whatever its shape."""
    T = [(s[0], s[1] - .018, s[2] + .018, s[3] - .018, s[4]) for s in S if f0 - 1e-6 <= s[0] <= f1 + 1e-6]
    b.loft(T, A, lambda i, j: key if mid(A, j) < top else None, (front, key))
    for u, v in zip(T, T[1:]):
        wu, wv = width_at(u, floor), width_at(v, floor)
        b.add([(-wu, u[0], floor), (wu, u[0], floor), (wv, v[0], floor), (-wv, v[0], floor)], [(0, 1, 2, 3)], "#2b2d31")


def wheel(name, x, f, z, r, w, lod, n=20):
    p = Part(name, (x, f, z))
    if lod:
        n = 10 if lod == 1 else 6
        p.lathe("rubber", (x - w / 2, f, z), (1, 0, 0), [(0, r * 0.9), (w * 0.5, r), (w, r * 0.9)], n)
        return p
    p.lathe(["rubber"] * 6, (x - w / 2, f, z), (1, 0, 0), [(0.0, r * 0.62), (0.0, r * 0.82), (w * 0.12, r * 0.95), (w * 0.35, r),
            (w * 0.65, r), (w * 0.88, r * 0.95), (w, r * 0.82)], n, False)
    p.lathe("#c9ccd0", (x - w * 0.42, f, z), (1, 0, 0), [(0, r * 0.2), (0.0, r * 0.62), (w * 0.84, r * 0.62), (w * 0.84, r * 0.2)], n)
    for s in (-1, 1):
        p.lathe("metal", (x + s * w * 0.42, f, z), (s, 0, 0), [(0, r * 0.22), (w * 0.2, r * 0.18)], 8)
    return p


def dial(body, name, x, f, z, r, marks=9, sweep=135):
    """A round instrument facing the pilot (towards -f) and its needle."""
    body.lathe("#5a5e63", (x, f, z), (0, -1, 0), [(0, r * 1.12), (0.012, r * 1.12), (0.012, r)], 18, False)
    body.lathe("#0b0c0d", (x, f - 0.004, z), (0, -1, 0), [(0, 0.0001), (0.001, r)], 18, False)
    for i in range(marks):
        a = math.radians(-sweep + 2 * sweep * i / (marks - 1))
        # clockwise for somebody looking forward, whose right hand is -x
        body.box("#f2f2ec", x - math.sin(a) * r * 0.82, f - 0.008, z + math.cos(a) * r * 0.82 - r * 0.05, r * 0.09, 0.002, r * 0.1)
    if name == "nd_att":
        p = Part(name, (x, f - 0.009, z))
        for up, key in ((1, "#3f86c8"), (-1, "#7a5230")):
            pts = [(x, f - 0.009, z)] + [(x + math.cos(math.radians(k)) * r * 0.7, f - 0.009, z + up * math.sin(math.radians(k)) * r * 0.7) for k in range(0, 181, 20)]
            p.add(pts, [tuple(range(len(pts)))], key)
        p.make()
        body.box("#f7a31a", x, f - 0.014, z - 0.002, r * 1.0, 0.002, 0.005)
        return
    p = Part(name, (x, f - 0.012, z))
    p.add([(x - r * 0.05, f - 0.012, z - r * 0.18), (x + r * 0.05, f - 0.012, z - r * 0.18), (x, f - 0.012, z + r * 0.76)], [(0, 1, 2)], "#ffffff")
    p.make()


def cockpit(b, w, f_panel, z_lo, z_hi, seats, floor, deck=0.16, sticks=True):
    """Panel across half width w at f_panel between the heights, seats [(x, f, z of the cushion)], the floor's height."""
    b.box(DARK, 0, f_panel + 0.03, z_lo, w * 2, 0.05, z_hi - z_lo, tilt=-0.0)
    b.box("#17181a", 0, f_panel + deck / 2 - 0.05, z_hi, w * 2.02, deck + 0.1, 0.02)       # coaming
    zc = (z_lo + z_hi) / 2 + 0.03
    r = min(0.062, (z_hi - z_lo) * 0.33)
    fx = f_panel + 0.002
    if w < 0.45:                                                                          # a narrow panel: two rows
        r = 0.058
        for nm, x, z in (("nd_speed", .2, .08), ("nd_att", 0, .08), ("nd_alt", -.2, .08), ("nd_rpm", .1, -.075), ("nd_vsi", -.1, -.075)):
            dial(b, nm, x, fx, (z_lo + z_hi) / 2 + z, r)
    else:
        for i, nm in enumerate(["nd_rpm", "nd_vsi", "nd_alt", "nd_att", "nd_speed"]):
            dial(b, nm, -w * 0.78 + i * 0.146, fx, zc, r)
        b.box("#101214", w * 0.74, fx - 0.006, zc - 0.05, w * 0.36, 0.012, 0.12)              # radio stack
        for k in range(3):
            b.box("#58d088", w * 0.74, fx - 0.013, zc - 0.035 + k * 0.035, w * 0.26, 0.002, 0.014)
    b.box("#c02018", w * 0.18, fx - 0.03, z_lo + 0.03, 0.03, 0.05, 0.03)                    # mixture and throttle knobs
    b.box("#111111", w * 0.06, fx - 0.04, z_lo + 0.03, 0.035, 0.07, 0.035)
    for x, f, z in seats:
        b.box(SEAT, x, f + 0.02, z - 0.12, 0.44, 0.46, 0.12)
        b.box("#5c5046", x, f + 0.02, z, 0.4, 0.4, 0.025)
        b.box(SEAT, x, f - 0.22, z - 0.06, 0.44, 0.1, 0.62, tilt=0.16)
        b.box("#5c5046", x, f - 0.18, z + 0.04, 0.36, 0.05, 0.48, tilt=0.16)
        b.box(SEAT, x, f - 0.34, z + 0.6, 0.24, 0.08, 0.14, tilt=0.1)
        for s in (-1, 1):
            b.box("#8a1d1a", x + s * 0.11, f - 0.13, z + 0.06, 0.045, 0.012, 0.5, tilt=0.16)     # belts
    if sticks:
        for nm, s in (("stick_r", seats[0]), ("stick_l", seats[1])):
            x, f, z = s[0], s[1] + 0.38, floor + 0.02
            p = Part(nm, (x, f, z))
            p.tube("metal", (x, f, z), (x, f - 0.03, z + 0.36), 0.012, 8)
            p.tube("#141516", (x, f - 0.03, z + 0.35), (x, f - 0.045, z + 0.47), 0.021, 8, 0.024)
            p.make()
    for x, f, z in seats[:2]:
        for s in (-1, 1):
            b.box("metal", x + s * 0.1, f_panel - 0.06, floor + 0.05, 0.09, 0.03, 0.14, tilt=-0.4)  # pedals


def prop(r, f, z, lod, hub=0.17, blades=2):
    p = Part("prop", (0, f, z))
    n = [18, 10, 6][lod]
    if lod < 2:
        p.lathe("paint_b", (0, f - 0.02, z), (0, 1, 0), [(0, hub), (0.1, hub * 0.96), (0.2, hub * 0.72), (0.28, hub * 0.38), (0.32, 0.0005)], n)
    st = 9 if lod == 0 else 3
    for b in range(blades):
        a0 = 2 * math.pi * b / blades
        pts, faces, keys = [], [], []
        for i in range(st + 1):
            t = i / st
            rr = hub * 0.6 + (r - hub * 0.6) * t
            ch = (0.10 + 0.075 * math.sin(math.pi * min(1.0, t * 1.25 + 0.05)) - 0.06 * max(0.0, t - 0.85) / 0.15)
            tw = math.radians(52 - 36 * t)
            th = 0.022 - 0.016 * t
            for u, v in ((-0.5, 0), (-0.1, 1), (0.5, 0), (-0.1, -0.6)):
                cu, cv = u * ch, v * th
                a, b2 = cu * math.cos(tw) - cv * math.sin(tw), cu * math.sin(tw) + cv * math.cos(tw)
                x, zz = a, rr
                pts.append((x * math.cos(a0) - zz * math.sin(a0), f + 0.07 + b2, z + x * math.sin(a0) + zz * math.cos(a0)))
        for i in range(st):
            for j in range(4):
                k = (j + 1) % 4
                faces.append((i * 4 + j, i * 4 + k, (i + 1) * 4 + k, (i + 1) * 4 + j))
                keys.append("#f0c020" if i == st - 1 and lod < 2 else "#1b1c1e")
        faces.append(tuple(range(st * 4, st * 4 + 4)))
        keys.append("#f0c020")
        p.add(pts, faces, keys)
    p.make(50)
    d = Part("prop_disc", (0, f, z))
    d.lathe("blur", (0, f + 0.07, z), (0, 1, 0), [(0, hub), (0.001, r)], 32 if lod == 0 else 14, False)
    d.make()


def surfaces(name, st, lod, c_ail, spans, side, key="paint_a", tip="paint_b"):
    """One wing: stations st; spans [(from, to, 'flap' or 'ail')] have a hinged trailing edge from chord share c_ail."""
    m = [9, 4, 2][lod]

    def at(y):
        for a, b in zip(st, st[1:]):
            if a[0] - 1e-6 <= y <= b[0] + 1e-6:
                t = (y - a[0]) / (b[0] - a[0])
                return tuple(a[k] + (b[k] - a[k]) * t for k in range(5))
    body = Part(name)
    if lod == 2:
        body.foil(key, [st[0], st[-2]], 0, 1, 2, side)
        return body
    cuts = sorted(set([st[0][0], st[-1][0]] + [s for sp in spans for s in sp[:2]] + [s[0] for s in st]))
    for a, b in zip(cuts, cuts[1:]):
        hinged = [sp for sp in spans if sp[0] - 1e-6 <= a and b <= sp[1] + 1e-6]
        k = tip if a >= st[-3][0] - 1e-6 else key
        body.foil(k, [at(a), at(b)], 0.0, c_ail if hinged else 1.0, m, side)
    for a, b, kind in spans:
        sa, sb = at(a + 0.01), at(b - 0.01)
        def hinge(s):
            return (side * s[0], s[1] - c_ail * s[3], s[2] + 0.02 * s[3])
        ha, hb = hinge(sa), hinge(sb)
        if side < 0:
            ha, hb = hb, ha
        o = tuple((ha[i] + hb[i]) / 2 for i in range(3))
        p = Part(("flap_" if kind == "flap" else "ail_") + ("l" if side > 0 else "r"), o, tuple(hb[i] - ha[i] for i in range(3)))
        p.foil("paint_b" if kind == "ail" else key, [sa, sb], c_ail + 0.012, 1.0, max(2, m // 2), side)
        p.make()
    return body


def tail(lod, zt, f0, span, chord, zfin, fin_top, f_fin, c_fin, c_tip, sweep, tkey="paint_a"):
    m = [7, 3, 2][lod]
    b = Part("tail")
    e = 0.58 if lod < 2 else 1.0
    tip = chord * 0.72
    st = [(0.04, f0, zt, chord, 0.09), (span * 0.94, f0 - 0.16, zt, tip, 0.09), (span, f0 - 0.24, zt, tip * 0.7, 0.06)]
    for s in (-1, 1):
        b.foil(tkey, st, 0, e, m, s)
    h = fin_top - zfin
    fst = [(zfin, f_fin, 0.0, c_fin, 0.09), (zfin + h * 0.92, f_fin - sweep * 0.92, 0.0, c_tip, 0.09), (fin_top, f_fin - sweep * 1.1, 0.0, c_tip * 0.72, 0.06)]
    er = 0.6 if lod < 2 else 1.0
    b.foil("paint_b", fst, 0, er, m, 1, True)
    if lod < 2:
        hy = f0 - e * chord
        p = Part("elev", (0, hy, zt))
        for s in (-1, 1):
            p.foil(tkey, [(0.07, f0, zt, chord, 0.09), st[1], st[2]], e + 0.015, 1.0, max(2, m // 2), s)
        p.make()
        lo, hi = fst[0], fst[1]
        a = (0, lo[1] - er * lo[3], lo[0])
        c = (0, hi[1] - er * hi[3], hi[0])
        p = Part("rudder", a, None, tuple(c[i] - a[i] for i in range(3)))
        p.foil("paint_c", [(zfin + 0.05, f_fin - sweep * 0.05 / h, 0.0, c_fin, 0.09), fst[1], fst[2]], er + 0.015, 1.0, max(2, m // 2), 1, True)
        p.make()
    return b


def lights(b, tip, wz, tail_at, beacon, landing):
    for s, k in ((1, "lamp_red"), (-1, "lamp_green")):
        b.lathe(k, (s * tip[0], tip[1], wz), (s, 0, 0), [(0, 0.035), (0.04, 0.03), (0.06, 0.004)], 8)
    b.lathe("lamp_white", tail_at, (0, -1, 0), [(0, 0.03), (0.04, 0.02)], 8)
    b.lathe("lamp_beacon", beacon, (0, 0, 1), [(0, 0.045), (0.06, 0.04), (0.09, 0.012)], 10)
    b.lathe("lamp_white", landing, (0, 1, 0), [(0, 0.07), (0.012, 0.07)], 12)


# ------------------------------------------------------------------ the trainer
def dunlin(lod):
    A = ring(lod)
    b = Part("body")
    S = [(2.16, .33, .84, 1.30, 2.2), (2.10, .42, .77, 1.36, 2.3), (1.90, .49, .71, 1.41, 2.5), (1.50, .54, .66, 1.46, 2.7), (1.10, .565, .62, 1.49, 2.8),
         (0.78, .585, .60, 1.50, 2.8), (0.45, .60, .585, 1.50, 2.8), (0.05, .605, .58, 1.50, 2.8), (-0.4, .60, .58, 1.50, 2.8), (-0.85, .585, .59, 1.50, 2.7),
         (-1.25, .555, .62, 1.50, 2.6), (-1.6, .51, .665, 1.52, 2.5), (-2.1, .435, .74, 1.51, 2.4), (-2.7, .345, .84, 1.485, 2.3), (-3.3, .255, .94, 1.46, 2.2),
         (-3.9, .165, 1.05, 1.435, 2.1), (-4.4, .09, 1.15, 1.41, 2.0), (-4.62, .035, 1.22, 1.38, 2.0)]
    if lod == 1:
        S = [S[i] for i in (0, 2, 4, 5, 7, 10, 12, 14, 17)]
    elif lod == 2:
        S = [S[i] for i in (0, 5, 10, 17)]

    def key(i, j):
        m = mid(A, j)
        f = (S[i][0] + S[i + 1][0]) / 2
        if lod < 2 and -1.25 < f < 0.78 and m > 34:
            return None
        if m > 34 and 0.78 <= f < 2.0:
            return "#23262a"                                     # anti-glare panel in front of the pilot
        return stripes(m)
    b.loft(S, A, key, ("#2a2c2f", "paint_a"))
    # wings
    W = [(0.45, .82, .73, 1.52, .15), (2.4, .74, .90, 1.40, .145), (3.7, .69, 1.015, 1.30, .14), (4.2, .66, 1.06, 1.24, .13), (4.5, .58, 1.09, 1.08, .11), (4.62, .44, 1.105, .78, .08)]
    for s in (-1, 1):
        w = surfaces("wing", W, lod, 0.75, [(0.7, 2.4, "flap"), (2.4, 4.2, "ail")], s)
        if lod == 0:
            w.box("#1c1d1f", s * 0.95, 0.12, .885, 0.5, 0.9, 0.006)        # walkway
        b_w = w
        b_w.make()
    b.loft([(1.0, .30, .60, .80, 2), (0.6, .62, .585, .80, 2.4), (-0.5, .62, .585, .80, 2.4), (-1.1, .3, .63, .8, 2)], A, lambda i, j: "paint_a") if lod < 2 else None
    tail(lod, 1.36, -3.62, 1.5, .86, 1.44, 2.62, -3.35, 1.18, .62, .62).make()
    # canopy
    arc = [0, 14, 30, 48, 68, 90, 112, 132, 150, 166, 180] if lod == 0 else [0, 35, 90, 145, 180]
    C = [(0.80, 1.50, .50), (0.62, 1.66, .515), (0.42, 1.83, .525), (0.15, 1.97, .53), (-0.2, 2.04, .53), (-0.55, 2.02, .525), (-0.9, 1.90, .51), (-1.25, 1.70, .49), (-1.55, 1.525, .45)]
    if lod:
        C = [C[i] for i in (0, 2, 4, 6, 8)]
    z0 = 1.335
    def canopy(sec):
        f, zt, hw = sec
        return [(hw * math.copysign(abs(math.cos(math.radians(a))) ** 0.8, math.cos(math.radians(a))), f, z0 + (zt - z0) * math.sin(math.radians(a)) ** 0.8) for a in arc]
    pts, faces = [], []
    for c in C:
        pts += canopy(c)
    n = len(arc)
    for i in range(len(C) - 1):
        for j in range(n - 1):
            faces.append((i * n + j, i * n + j + 1, (i + 1) * n + j + 1, (i + 1) * n + j))
    b.add(pts, faces, "glass" if lod == 0 else "glass_far")
    if lod < 2:
        for f0, r in ((2, .022), (4 if lod == 0 else 2, .018)):
            if f0 >= len(C):
                continue
            q = canopy(C[f0])
            for u, v in zip(q, q[1:]):
                b.tube("paint_a", u, v, r, 6 if lod == 0 else 4)
        for s in (0, n - 1):
            for i in range(len(C) - 1):
                b.tube("paint_a", canopy(C[i])[s], canopy(C[i + 1])[s], .02, 6 if lod == 0 else 4)
    # undercarriage
    for s in (-1, 1):
        b.tube("paint_a", (s * 1.25, -0.42, .80), (s * 1.32, -0.48, .20), .035, 8 if lod == 0 else 4, .03, 1.8, (0, 1, 0)) if lod < 2 else None
        wheel("wheel_l" if s > 0 else "wheel_r", s * 1.42, -0.48, .2, .2, .15, lod).make()
        if lod == 0:
            b.box("#3a3d40", s * 1.36, -0.48, .1, .02, .16, .16)
    leg = Part("leg_n", (0, 1.52, .45))
    if lod < 2:
        leg.tube("metal", (0, 1.48, .72), (0, 1.55, .36), .035, 10 if lod == 0 else 4)
        for s in (-1, 1):
            leg.tube("metal", (s * .1, 1.55, .38), (s * .1, 1.58, .18), .016, 6)
        leg.box("metal", 0, 1.55, .36, .24, .06, .03)
        leg.make()
    wheel("wheel_n", 0, 1.58, .18, .18, .13, lod).make()
    # engine details
    if lod == 0:
        for s in (-1, 1):
            b.box("#0d0e0f", s * .24, 2.115, 1.02, .2, .05, .13)
            b.tube("#5a5048", (s * .22, 1.35, .70), (s * .24, 1.12, .52), .03, 10, .032)
        b.box("#0d0e0f", 0, 2.10, .80, .3, .08, .1)
        b.tube("metal", (2.2, .72, .80), (2.2, 1.02, .80), .01, 6)         # pitot
        b.tube("#202224", (0, -1.75, 1.52), (0, -1.95, 1.90), .008, 5)     # aerial
        inside(b, S, A, .78, -1.25, .68, 34)
        cockpit(b, .51, .60, 1.12, 1.42, [(-.27, -.28, .98), (.27, -.28, .98)], .68, .18)
        lights(b, (4.62, .1, 0), 1.115, (0, -4.62, 1.3), (0, -2.6, 1.485), (0, 2.13, .92))
    b.make()
    prop(.9, 2.17, 1.07, lod)


# ------------------------------------------------------------------ the tourer
def whimbrel(lod):
    A = ring(lod)
    b = Part("body")
    S = [(2.52, .34, .92, 1.42, 2.2), (2.45, .44, .84, 1.50, 2.3), (2.2, .52, .77, 1.56, 2.6), (1.75, .56, .70, 1.62, 2.9), (1.32, .58, .665, 1.66, 3.2),
         (0.98, .595, .65, 1.86, 3.4), (0.62, .605, .64, 2.10, 3.6), (0.40, .61, .64, 2.16, 3.8), (-0.25, .61, .64, 2.18, 3.8), (-0.35, .61, .64, 2.18, 3.8),
         (-1.05, .60, .65, 2.16, 3.8), (-1.15, .595, .66, 2.15, 3.6), (-1.75, .54, .73, 2.06, 3.2), (-2.3, .46, .83, 1.90, 2.8), (-3.1, .35, .99, 1.80, 2.5),
         (-3.9, .245, 1.15, 1.72, 2.3), (-4.6, .145, 1.29, 1.65, 2.1), (-5.1, .06, 1.40, 1.60, 2.0)]
    if lod == 1:
        S = [S[i] for i in (0, 2, 4, 6, 7, 8, 9, 10, 12, 13, 15, 17)]
    elif lod == 2:
        S = [S[i] for i in (0, 4, 6, 12, 17)]

    gl = "glass" if lod == 0 else "glass_far"
    def key(i, j):
        m = mid(A, j)
        f = (S[i][0] + S[i + 1][0]) / 2
        if 0.62 < f < 1.32 and m > 20:
            return gl                                                 # windscreen
        if 20 < m < 48 and (0.4 < f < 0.62 or -0.25 < f < 0.4 or -1.05 < f < -0.35 or -1.75 < f < -1.15):
            return gl
        if m > 34 and f >= 1.32 and f < 2.45:
            return "#23262a"
        return stripes(m)
    b.loft(S, A, key, ("#2a2c2f", "paint_a"))
    W = [(0.0, .82, 2.24, 1.62, .125), (0.55, .82, 2.24, 1.62, .125), (2.75, .82, 2.29, 1.60, .125), (4.3, .72, 2.325, 1.36, .12), (4.9, .67, 2.34, 1.26, .11), (5.3, .56, 2.35, 1.02, .10), (5.45, .40, 2.355, .72, .08)]
    for s in (-1, 1):
        surfaces("wing", W, lod, 0.74, [(0.62, 2.75, "flap"), (2.75, 4.9, "ail")], s).make()
        n = 10 if lod == 0 else 4
        b.tube("paint_a", (s * .58, .42, .76), (s * 2.72, .30, 2.22), .06, n, .05, .42, (0, 0, 1))
        if lod < 2:
            b.tube("paint_a", (s * .57, -.05, .72), (s * 1.28, -.32, .24), .055, n, .035, .45, (0, 1, 0))
        wheel("wheel_l" if s > 0 else "wheel_r", s * 1.36, -.35, .22, .22, .16, lod).make()
        if lod == 0:                                                   # spats' fairing plate, step, door lines
            b.box("#3a3d40", s * 1.27, -.35, .12, .02, .18, .18)
            b.box("#3b3e42", s * .72, .12, .52, .16, .1, .02)
            for f in (.42, -.29):
                b.box("#33363a", s * .612, f, .86, .006, .012, .7)
            b.box("metal", s * .625, -.18, 1.36, .02, .1, .025)
    leg = Part("leg_n", (0, 1.92, .5))
    if lod < 2:
        leg.tube("metal", (0, 1.86, .76), (0, 1.93, .40), .036, 10 if lod == 0 else 4)
        for s in (-1, 1):
            leg.tube("metal", (s * .1, 1.93, .42), (s * .1, 1.96, .19), .016, 6)
        leg.box("metal", 0, 1.93, .40, .24, .06, .03)
        leg.make()
    wheel("wheel_n", 0, 1.96, .19, .19, .14, lod).make()
    tail(lod, 1.60, -4.08, 1.72, .98, 1.66, 2.95, -3.75, 1.35, .68, .82).make()
    if lod == 0:
        b.add([(0, -2.35, 1.87), (0, -4.1, 2.16), (.05, -4.1, 1.66), (-.05, -4.1, 1.66), (.02, -2.35, 1.80), (-.02, -2.35, 1.80)],
              [(0, 1, 2, 4), (0, 5, 3, 1)], "paint_b")                                                      # dorsal fin
        for s in (-1, 1):
            b.box("#0d0e0f", s * .25, 2.47, 1.13, .2, .05, .13)
        b.box("#0d0e0f", 0, 2.44, .88, .3, .08, .1)
        b.tube("#5a5048", (-.2, 1.6, .74), (-.22, 1.42, .52), .032, 10, .034)
        b.tube("metal", (2.9, .72, 2.22), (2.9, 1.0, 2.14), .01, 6)
        b.tube("#202224", (0, -.9, 2.3), (0, -1.05, 2.62), .008, 5)
        inside(b, S, A, 1.32, -1.75, .74, 20, "#8d8478")
        T = [(s[0], s[1] - .02, s[2] + .02, s[3] - .02, s[4]) for s in S if -1.75 <= s[0] <= .62]
        def lining(i, j):                                              # head lining and pillars, not over the windows
            m, f = mid(A, j), (T[i][0] + T[i + 1][0]) / 2
            if m > 48 or (m > 20 and (-.35 < f < -.25 or -1.15 < f < -1.05)):
                return "#b8b0a2"
            return None
        b.loft(T, A, lining)
        for s in (-1, 1):                                              # front pillars, between windscreen and side window
            post = [(s * .588, .62, 1.76), (s * .548, .62, 1.888), (s * .485, .62, 1.98), (s * .40, .62, 2.045)]
            for u, v in zip(post, post[1:]):
                b.tube("#b8b0a2", u, v, .024, 8)
        cockpit(b, .55, .95, 1.22, 1.55, [(-.28, .08, 1.06), (.28, .08, 1.06), (-.28, -.85, 1.02), (.28, -.85, 1.02)], .74, .36)
        lights(b, (5.45, .1, 0), 2.36, (0, -5.1, 1.5), (0, -4.88, 2.945), (0, 2.49, 1.0))
    b.make()
    prop(.95, 2.53, 1.17, lod)


# ------------------------------------------------------------------ the helicopter
def turnstone(lod):
    A = ring(lod)
    b = Part("body")
    S = [(1.72, .05, .98, 1.10, 2.0), (1.66, .22, .80, 1.26, 2.0), (1.52, .37, .68, 1.42, 2.1), (1.28, .51, .575, 1.60, 2.2), (0.95, .61, .51, 1.76, 2.3), (0.55, .665, .47, 1.87, 2.4),
         (0.12, .68, .46, 1.90, 2.5), (0.02, .68, .46, 1.90, 2.5), (-0.55, .655, .47, 1.88, 2.5), (-0.65, .65, .475, 1.875, 2.5), (-1.05, .56, .54, 1.80, 2.3), (-1.45, .41, .68, 1.68, 2.2), (-1.8, .26, .86, 1.55, 2.1),
         (-2.15, .16, 1.03, 1.42, 2.0)]
    if lod == 1:
        S = [S[i] for i in (0, 2, 3, 5, 6, 8, 10, 13)]
    elif lod == 2:
        S = [S[i] for i in (0, 3, 6, 10, 13)]
    gl = "glass" if lod == 0 else "glass_far"

    def key(i, j):
        m = mid(A, j)
        f = (S[i][0] + S[i + 1][0]) / 2
        if f > 0.12 and m > -20 or (f > 1.28 and m > -45):
            return gl
        if -0.55 < f < 0.02 and 6 < m < 62:
            return gl
        return stripes(m)
    b.loft(S, A, key, ("paint_a", "paint_a"))
    n = 14 if lod == 0 else 6
    # boom, fin, stabiliser
    b.lathe(["paint_a", "paint_b", "paint_a", "paint_a"], (0, -2.05, 1.235), (0, -1, .045), [(0, .165), (1.6, .13), (1.95, .122), (3.5, .085), (3.55, .06)], n)
    m = [7, 3, 2][lod]
    b.foil("paint_b", [(1.38, -4.95, 0, .62, .1), (2.02, -5.35, 0, .42, .1), (2.1, -5.42, 0, .3, .07)], 0, 1, m, 1, True)
    fin = [(-1.30, -4.98, 0, .55, .1), (-.78, -5.28, 0, .36, .09)]
    b.foil("paint_b", fin, 0, 1, m, 1, True)
    for s in (-1, 1):
        b.foil("paint_a", [(.08, -4.35, 1.32, .42, .1), (.72, -4.4, 1.32, .34, .09)], 0, 1, m, s)
        b.box("paint_c", s * .73, -4.56, 1.2, .025, .4, .28) if lod < 2 else None
    # mast, engine
    b.lathe("paint_a", (0, -.2, 1.84), (0, 0, 1), [(0, .3), (.16, .2), (.34, .1), (.55, .055), (.8, .045)], n)
    if lod < 2:
        b.box("#33363a", 0, -1.15, .56, .62, .5, .42)
        b.tube("#5a5048", (.2, -1.35, .75), (.24, -1.7, .7), .035, 8)
    # skids
    for s in (-1, 1):
        sk = [(s * .92, 1.55, .16), (s * .92, 1.35, .05), (s * .92, -1.15, .05)]
        for u, v in zip(sk, sk[1:]):
            b.tube("#3a3d41", u, v, .035, 8 if lod == 0 else 4)
        for f in (.75, -.6):
            b.tube("#3a3d41", (s * .4, f, .52), (s * .92, f, .06), .03, 8 if lod == 0 else 4) if lod < 2 else None
        if lod == 0:
            b.box("#2a2c2f", s * .93, .2, .09, .1, .3, .012)
    if lod == 0:
        inside(b, S, A, 1.52, -.65, .575, -20, front="")
        T = [(s[0], s[1] - .02, s[2] + .02, s[3] - .02, s[4]) for s in S if -.65 <= s[0] <= .12]
        b.loft(T, A, lambda i, j: "#6d7075" if mid(A, j) > 62 or -20 < mid(A, j) < 6 or i in (0, 2) else None)
        for s in (-1, 1):
            b.box("metal", s * .685, -.42, 1.08, .02, .1, .025)
        # window frame up the middle and over the brow
        for i in range(1, 6):
            u, v = S[i], S[i + 1]
            b.tube("paint_a", (0, u[0], u[3] + .003), (0, v[0], v[3] + .003), .018, 6)
        cockpit(b, .32, 1.02, .93, 1.27, [(-.3, -.2, .9), (.3, -.2, .9)], .58, .12)
        b.box("#2a2c2f", 0, 1.03, .58, .26, .12, .36)                          # pedestal under the panel
        for x in (-.55, .05):
            b.tube("metal", (x, -.3, .8), (x, .12, .98), .013, 6)               # collective levers
            b.tube("#141516", (x, .08, .963), (x, .2, 1.015), .02, 8)
        for s, k in ((1, "lamp_red"), (-1, "lamp_green")):
            b.lathe(k, (s * .67, -.75, 1.0), (s, 0, 0), [(0, .03), (.05, .01)], 8)
        b.lathe("lamp_white", (0, -5.62, 1.4), (0, -1, 0), [(0, .03), (.04, .015)], 8)
        b.lathe("lamp_beacon", (0, -2.9, 1.40), (0, 0, 1), [(0, .045), (.06, .04), (.09, .012)], 10)
        b.lathe("lamp_white", (0, 1.38, .60), (0, 1, -.15), [(0, .07), (.02, .07)], 12)
    b.make()
    # rotors
    r = Part("rotor", (0, -.2, 2.62))
    if lod < 2:
        r.lathe("metal", (0, -.2, 2.56), (0, 0, 1), [(0, .07), (.1, .07), (.14, .03)], 10 if lod == 0 else 5)
        r.box("#3a3d41", 0, -.2, 2.60, .5, .12, .04)
    for s in (-1, 1):
        r.foil("#25272a", [(.22, -.2 + .05, 2.625, .1, .15), (.45, -.2 + .1, 2.625, .22, .12), (3.75, -.2 + .1, 2.66, .20, .1)], 0, 1, [5, 2, 1][lod], s)
        r.foil("#f0c020", [(3.75, -.2 + .1, 2.66, .20, .1), (3.9, -.2 + .1, 2.662, .19, .1)], 0, 1, [5, 2, 1][lod], s)
    r.make()
    d = Part("rotor_disc", (0, -.2, 2.65))
    d.lathe("blur", (0, -.2, 2.65), (0, 0, 1), [(0, .3), (.03, 3.9)], 40 if lod == 0 else 16, False)
    d.make()
    x = .19
    t = Part("trotor", (x, -5.42, 1.42))
    t.tube("metal", (x - .13, -5.42, 1.42), (x + .02, -5.42, 1.42), .025, 6)
    for s in (-1, 1):
        t.box("#25272a", x, -5.42, 1.42 if s > 0 else 1.42 - .56, .014, .1, .56)
        t.box("#c8202a", x, -5.42, 1.42 + .56 if s > 0 else 1.42 - .62, .014, .1, .06)
    t.make()
    d = Part("trotor_disc", (x, -5.42, 1.42))
    d.lathe("blur", (x, -5.42, 1.42), (1, 0, 0), [(0, .06), (.001, .62)], 20 if lod == 0 else 10, False)
    d.make()


BUILD = {"dunlin": dunlin, "whimbrel": whimbrel, "turnstone": turnstone}


def main():
    a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    log = a[0] if a else os.path.join(HERE, "air_aircraft.log")
    pics = a[1] if len(a) > 1 else ""
    only = a[2] if len(a) > 2 else ""
    out = []
    try:
        for name, fn in BUILD.items():
            if only and name != only:
                continue
            for lod in (0, 1, 2):
                reset()
                fn(lod)
                out.append(export("air_" + name + ("" if lod == 0 else "_lod%d" % lod)))
                if pics:
                    for o in bpy.context.scene.objects:
                        if o.name.endswith("_disc"):
                            o.hide_render = True
                    if lod == 0:
                        eye = {"dunlin": (-.27, -.38, 1.74), "whimbrel": (-.28, -.02, 1.80), "turnstone": (-.3, -.28, 1.62)}[name]
                        render(os.path.join(pics, "bl_" + name), [("front", (6.5, 7.5, 2.8), (0, -.6, 1.2)), ("rear", (-6.5, -9.0, 3.6), (0, -.9, 1.2)),
                                ("side", (13, -1.0, 1.7), (0, -1.0, 1.3)), ("cockpit", eye, (eye[0] + .15, 3.0, eye[2] - .55), 20)])
                    else:
                        render(os.path.join(pics, "bl_" + name + "_lod%d" % lod), [("front", (6.5, 7.5, 2.8), (0, -.6, 1.2))], (640, 400), 8)
                open(log, "w").write("\n".join(out) + "\n")
        out.append("DONE")
    except Exception:
        out.append(traceback.format_exc())
        out.append("DONE with an error")
    open(log, "w").write("\n".join(out) + "\n")


main()
