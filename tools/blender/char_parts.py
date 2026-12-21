# Medway Drive characters: clothing, hair, hats, accessories and hand props as distance fields.
# Every part is a function (x, y, z, env) -> list of (material, field, blend) whose union is the part; env is the
# clothes-fitting body ("E" envelope) distance at the same points. Parts are skinned with the body's weights.
import math
import numpy as np
from mathutils import Vector, Matrix, Euler
import char_common as C
from char_common import Ell, Cone, RBox, CCyl, Torus


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def arm_param(x, y, z, side):
    """0 at the shoulder joint, 1 at the wrist, along that arm."""
    s = Vector((C.SH.x * side, C.SH.y, C.SH.z))
    w = Vector((C.WR.x * side, C.WR.y, C.WR.z))
    d = w - s
    L2 = d.length_squared
    return ((x - s.x) * d.x + (y - s.y) * d.y + (z - s.z) * d.z) / L2


def arm_mask(x, y, z, side, cuff=0.012, r=0.13):
    s = C.SH - C.D1 * 0.12
    w = C.WR + C.D2 * cuff
    a = (s.x * side, s.y, s.z)
    b = (w.x * side, w.y, w.z)
    return CCyl(a, b, r).d(x, y, z)


def torso_mask(x, y, z, zlo, zhi, r=0.3):
    return CCyl((0, 0.01, zlo), (0, 0.01, zhi), r).d(x, y, z)


def top_mask(x, y, z, zlo, zhi=1.475, sleeves=True):
    m = torso_mask(x, y, z, zlo, zhi)
    if sleeves:
        m = np.minimum(m, np.minimum(arm_mask(x, y, z, 1), arm_mask(x, y, z, -1)))
    # the shoulders sit under the neck cut: keep the slope of the shoulders but open the neck
    neck = CCyl((0, 0.01, 1.40), (0, 0.01, 1.7), 0.062).d(x, y, z)
    return np.maximum(m, -neck)


def skirt(x, y, z, z0, z1, r0, r1, yc=0.012):
    u = np.clip((z0 - z) / (z0 - z1), 0, 1)
    rx = r0[0] + (r1[0] - r0[0]) * u
    ry = r0[1] + (r1[1] - r0[1]) * u
    q = np.sqrt((x / rx) ** 2 + ((y - yc) / ry) ** 2)
    side = (q - 1.0) * np.minimum(rx, ry)
    cap = np.maximum(z - z0, z1 - z)
    return np.maximum(side, cap)


def legs_mask(x, y, z, hem, waist=1.03, r=0.15):
    pel = CCyl((0, 0.01, 0.78), (0, 0.01, waist), 0.26).d(x, y, z)
    l = CCyl((0.095, 0, 0.95), (0.10, 0.0, hem), r).d(x, y, z)
    rr = CCyl((-0.095, 0, 0.95), (-0.10, 0.0, hem), r).d(x, y, z)
    return np.minimum(pel, np.minimum(l, rr))


def collar(r=0.022, z=1.468, R=(0.078, 0.072), y=0.006, tilt=-12):
    return Torus((0, y, z), R, r, rot=Euler((math.radians(tilt), 0, 0)))


def ridges(x, y, z, period, side_blend=True):
    """Puffer baffles: round the torso by height, round the sleeves along the arm."""
    u_t = z / period
    out = np.cos(2 * np.pi * u_t)
    if side_blend:
        ax = np.abs(x)
        for side in (1, -1):
            s = arm_param(x, y, z, side) * (C.UPPER_ARM + C.FOREARM) / period
            wgt = sstep(0.17, 0.25, x * side)
            out = out * (1 - wgt) + np.cos(2 * np.pi * s) * wgt
    return out


# ---------------------------------------------------------------------------------------------- tops

def _top_base(x, y, z, env, t, hem, sleeves=True, zhi=1.475, loose=1.0):
    """Body offset by t inside the garment region, blended with a straight drape from chest to hem so the
    cloth hangs rather than clinging to the belly and waist."""
    m = top_mask(x, y, z, hem, zhi, sleeves)
    base = env - t
    if loose > 0:
        top = 1.33
        dr = RBox((0, 0.012, (max(hem, 0.84) + top) / 2), (0.168 * loose, 0.113 * loose, (top - max(hem, 0.84)) / 2), rad=0.085).d(x, y, z)
        base = C.smin(base, dr, 0.05)
    return np.maximum(base, m)


def cuff_t(x, y, z, t, cuff_t):
    """Thinner at the cuffs."""
    out = t
    for side in (1, -1):
        s = arm_param(x, y, z, side)
        out = out - (t - cuff_t) * sstep(0.9, 0.97, s) * sstep(0.17, 0.22, x * side)
    return out


def hoodie(x, y, z, env):
    t = cuff_t(x, y, z, 0.017, 0.009)
    t = t - 0.007 * (1 - sstep(0.875, 0.905, z)) * (np.abs(x) < 0.25)
    base = _top_base(x, y, z, env, t, 0.855)
    hood = Ell((0, 0.088, 1.462), (0.118, 0.07, 0.082), rot=Euler((math.radians(-25), 0, 0))).d(x, y, z)
    hood = np.maximum(hood, -Ell((0, 0.05, 1.50), (0.07, 0.06, 0.06)).d(x, y, z))
    col = collar(0.02, 1.472, (0.08, 0.075)).d(x, y, z)
    pocket = RBox((0, -0.112, 0.965), (0.105, 0.012, 0.062), rot=Euler((math.radians(-4), 0, 0)), rad=0.01).d(x, y, z)
    pocket = np.maximum(pocket, env - 0.03)
    return [("top", base, 0), ("top", hood, 0.03), ("top", col, 0.02), ("top", pocket, 0.006)]


def tracksuit_top(x, y, z, env):
    t = cuff_t(x, y, z, 0.012, 0.007)
    base = _top_base(x, y, z, env, t, 0.865)
    col = collar(0.018, 1.49, (0.072, 0.068), tilt=-5).d(x, y, z)
    hood = Ell((0, 0.085, 1.465), (0.11, 0.06, 0.075), rot=Euler((math.radians(-25), 0, 0))).d(x, y, z)
    return [("top", base, 0), ("top", col, 0.02), ("top", hood, 0.03)]


def tracksuit_mat(c):
    x, y, z = c[:, 0], c[:, 1], c[:, 2]
    out = [None] * len(c)
    for i in range(len(c)):
        if z[i] > 1.18 and z[i] < 1.46:
            out[i] = "accessory"
    return out


def hivis(x, y, z, env):
    t = cuff_t(x, y, z, 0.024, 0.014)
    base = _top_base(x, y, z, env, t, 0.86, loose=1.06)
    col = collar(0.026, 1.49, (0.08, 0.075), tilt=-6).d(x, y, z)
    return [("top", base, 0), ("top", col, 0.02)]


HIVIS_TORSO_BANDS = [(1.055, 1.105), (1.19, 1.24)]
HIVIS_ARM_BANDS = [(0.48, 0.56), (0.74, 0.82)]


def hivis_mat(c):
    out = [None] * len(c)
    for i, (x, y, z) in enumerate(c):
        onarm = abs(x) > 0.22 and z > 0.9
        if onarm:
            s = arm_param(x, y, z, 1 if x > 0 else -1)
            if any(a <= s <= b for a, b in HIVIS_ARM_BANDS):
                out[i] = "reflective"
        else:
            if z < 0.975:
                out[i] = "accessory"
            elif any(a <= z <= b for a, b in HIVIS_TORSO_BANDS):
                out[i] = "reflective"
            elif z > 1.24 and 0.07 <= abs(x) <= 0.115:
                out[i] = "reflective"
    return out


def hivis_cuts():
    cuts = [((0, 0, z), (0, 0, 1), "torso") for z in (0.975,) + tuple(v for b in HIVIS_TORSO_BANDS for v in b) + (1.24,)]
    for side in (1, -1):
        d = (C.WR - C.SH).normalized()
        for b in HIVIS_ARM_BANDS:
            for s in b:
                p = C.SH + (C.WR - C.SH) * s
                cuts.append(((p.x * side, p.y, p.z), (d.x * side, d.y, d.z), "arm%d" % side))
        for xx in (0.07, 0.115):
            cuts.append(((xx * side, 0, 0), (1, 0, 0), "upper"))
    return cuts


def puffer(x, y, z, env):
    t = 0.03 + 0.012 * (0.5 + 0.5 * ridges(x, y, z, 0.095))
    t = cuff_t(x, y, z, t, 0.012)
    base = _top_base(x, y, z, env, t, 0.85, loose=1.12)
    col = collar(0.032, 1.495, (0.085, 0.08), tilt=-4).d(x, y, z)
    return [("top", base, 0), ("top", col, 0.025)]


def coat(x, y, z, env, hem, t, flare, quilt=False, lapels=False, fur=False, hood=False, pockets=True):
    tt = t
    if quilt:
        a = np.arctan2(x, -(y - 0.01)) * 0.16
        q = np.minimum(np.abs(np.sin(np.pi * (a + z) / 0.085)), np.abs(np.sin(np.pi * (a - z) / 0.085)))
        tt = t - 0.006 * (1 - sstep(0.0, 0.45, q))
    tt = cuff_t(x, y, z, tt, 0.012)
    base = _top_base(x, y, z, env, tt, max(hem, 0.84))
    out = [("top", base, 0)]
    if hem < 0.84:
        sk = skirt(x, y, z, 1.0, hem, (0.185, 0.14), flare)
        out.append(("top", np.minimum(sk, base), 0.03))
    out.append(("fur" if fur else "top", collar(0.03 if fur else 0.024, 1.475, (0.085, 0.08), tilt=-10).d(x, y, z), 0.02))
    if lapels:
        for s in (1, -1):
            lp = RBox((0.048 * s, -0.118, 1.33), (0.032, 0.007, 0.1), rot=Euler((math.radians(-8), math.radians(-12 * s), math.radians(14 * s))), rad=0.004).d(x, y, z)
            out.append(("top", lp, 0.004))
    if pockets:
        for s in (1, -1):
            pk = RBox((0.11 * s, -0.12, 0.92), (0.055, 0.012, 0.012), rot=Euler((math.radians(-6), 0, math.radians(-25 * s))), rad=0.004).d(x, y, z)
            pk = np.maximum(pk, env - 0.05)
            out.append(("top", pk, 0.004))
    if hood:
        hd = Ell((0, 0.095, 1.47), (0.13, 0.075, 0.09), rot=Euler((math.radians(-25), 0, 0))).d(x, y, z)
        out.append(("top", hd, 0.03))
        rim = Torus((0, 0.06, 1.5), (0.11, 0.07), 0.026, rot=Euler((math.radians(-60), 0, 0))).d(x, y, z)
        out.append(("fur", rim, 0.01))
    return out


def quilted_coat(x, y, z, env):
    return coat(x, y, z, env, 0.73, 0.02, (0.215, 0.16), quilt=True)


def parka(x, y, z, env):
    return coat(x, y, z, env, 0.70, 0.026, (0.22, 0.165), fur=True, hood=True)


def long_coat(x, y, z, env):
    return coat(x, y, z, env, 0.50, 0.018, (0.235, 0.17), lapels=True)


def tweed_coat(x, y, z, env):
    return coat(x, y, z, env, 0.52, 0.021, (0.235, 0.175), lapels=True)


def office_coat(x, y, z, env):
    return coat(x, y, z, env, 0.56, 0.016, (0.225, 0.165), lapels=True, pockets=False)


TOPS = {
    "hoodie": (hoodie, 1350, None),
    "tracksuit_top": (tracksuit_top, 1150, tracksuit_mat),
    "hivis": (hivis, 1100, hivis_mat),
    "puffer": (puffer, 1500, None),
    "quilted_coat": (quilted_coat, 1400, None),
    "parka": (parka, 1450, None),
    "long_coat": (long_coat, 1350, None),
    "tweed_coat": (tweed_coat, 1350, None),
    "office_coat": (office_coat, 1300, None),
}


# ---------------------------------------------------------------------------------------------- bottoms

def _straight(x, y, z, r_knee, r_hem, hem):
    out = None
    for s in (1, -1):
        d = Cone((0.097 * s, 0.004, 0.52), (0.10 * s, 0.006, hem - 0.01), r_knee, r_hem).d(x, y, z)
        out = d if out is None else np.minimum(out, d)
    return out


def _bottom(x, y, z, env, t, hem, straight=None):
    m = legs_mask(x, y, z, hem)
    base = env - t
    if straight:
        base = C.smin(base, _straight(x, y, z, straight[0], straight[1], hem), 0.03)
    return np.maximum(base, m)


def jeans(x, y, z, env):
    return [("legs", _bottom(x, y, z, env, 0.009, 0.10, (0.06, 0.056)), 0)]


def work_trousers(x, y, z, env):
    out = [("legs", _bottom(x, y, z, env, 0.016, 0.11, (0.07, 0.068)), 0)]
    for s in (1, -1):
        pk = RBox((0.168 * s, 0.0, 0.66), (0.022, 0.055, 0.07), rot=Euler((0, math.radians(4 * s), 0)), rad=0.008).d(x, y, z)
        out.append(("legs", pk, 0.008))
    return out


def tracksuit_bottoms(x, y, z, env):
    t = 0.014 - 0.006 * (1 - sstep(0.12, 0.17, z))
    return [("legs", _bottom(x, y, z, env, t, 0.10, None), 0)]


def office_trousers(x, y, z, env):
    return [("legs", _bottom(x, y, z, env, 0.01, 0.075, (0.066, 0.064)), 0)]


def leggings(x, y, z, env):
    return [("legs", _bottom(x, y, z, env, 0.006, 0.095), 0)]


BOTTOMS = {
    "jeans": (jeans, 650, None),
    "work_trousers": (work_trousers, 700, None),
    "tracksuit_bottoms": (tracksuit_bottoms, 600, None),
    "office_trousers": (office_trousers, 600, None),
    "leggings": (leggings, 520, None),
}


# ---------------------------------------------------------------------------------------------- shoes

def _shoe(x, y, z, env, t, top, sole_h, sole_mat, toe=0.0, heel=0.0):
    up = np.maximum(env - t, z - top)
    up = np.maximum(up, -z + 0.004)
    out = [("shoes", up, 0)]
    for s in (1, -1):
        so = RBox((0.10 * s, -0.045 - toe * 0.5, sole_h * 0.5), (0.047 + 0.004 * (t > 0.012), 0.132 + toe * 0.5, sole_h * 0.5), rad=min(0.012, sole_h * 0.45)).d(x, y, z)
        so = np.maximum(so, Ell((0.10 * s, -0.04 - toe * 0.5, sole_h * 0.5), (0.062, 0.15 + toe * 0.5, 0.2)).d(x, y, z))
        out.append((sole_mat, so, 0.004))
        if heel:
            hb = RBox((0.10 * s, 0.05, heel * 0.5), (0.03, 0.03, heel * 0.5), rad=0.006).d(x, y, z)
            out.append((sole_mat, hb, 0.003))
    return out


def trainers(x, y, z, env):
    return _shoe(x, y, z, env, 0.011, 0.105, 0.03, "sole")


def boots(x, y, z, env):
    return _shoe(x, y, z, env, 0.016, 0.165, 0.034, "sole_dark", toe=0.01)


def boots_tall(x, y, z, env):
    return _shoe(x, y, z, env, 0.011, 0.33, 0.028, "sole_dark")


def shoes(x, y, z, env):
    return _shoe(x, y, z, env, 0.007, 0.075, 0.022, "sole_dark")


SHOES = {
    "trainers": (trainers, 420, None),
    "boots": (boots, 400, None),
    "boots_tall": (boots_tall, 450, None),
    "shoes": (shoes, 380, None),
}


# ---------------------------------------------------------------------------------------------- hair

def scalp(x, y, z, front_z=1.728, back_z=1.60, drop=0.0):
    """Negative over the scalp: a plane from the front hairline down to the nape."""
    p0 = np.array([0, -0.085, front_z - drop])
    v = np.array([0, 0.19, back_z - front_z])
    n = np.array([0, -v[2], v[1]])
    n = n / np.linalg.norm(n)
    return -C.plane(x, y, z, p0, n)


def hairline(x, y, z, front_z, back_z, temples=0.008, ears=True, sideburns=True):
    """Negative over the hair-covered scalp: the front-to-nape plane, a little recession at the temples, the
    ears cut out and short sideburns in front of them."""
    sc = scalp(x, y, z, front_z, back_z)
    ax = np.abs(x)
    sc = sc + temples * 0.5 * sstep(0.04, 0.06, ax) * (1 - sstep(0.065, 0.078, ax)) * (y < -0.03)
    if ears:
        for s in (1, -1):
            sc = np.maximum(sc, -Ell((0.076 * s, 0.016, 1.652), (0.03, 0.032, 0.038)).d(x, y, z))
    if sideburns:
        for s in (1, -1):
            sc = np.minimum(sc, Ell((0.071 * s, -0.016, 1.662), (0.014, 0.011, 0.03)).d(x, y, z))
    return sc


def hair_short(x, y, z, env):
    sc = hairline(x, y, z, 1.744, 1.60)
    t = (0.003 + 0.009 * sstep(1.71, 1.79, z)) * (0.5 + 0.5 * sstep(0.0, 0.015, -sc))
    base = np.maximum(env - t, sc)
    return [("hair", base, 0)]


def hair_short_full(x, y, z, env):
    sc = hairline(x, y, z, 1.732, 1.575, temples=0.004, sideburns=False)
    t = 0.007 + 0.009 * sstep(1.68, 1.77, z)
    base = np.maximum(env - t, sc)
    out = [("hair", base, 0)]
    for s in (1, -1):
        out.append(("hair", np.maximum(Ell((0.07 * s, 0.03, 1.665), (0.024, 0.06, 0.055)).d(x, y, z), -(env - 0.002)), 0.03))
    return out


def hair_long(x, y, z, env):
    t = 0.005 + 0.004 * sstep(1.70, 1.77, z)
    base = np.maximum(env - t, hairline(x, y, z, 1.73, 1.62, temples=0.003, sideburns=False))
    back = RBox((0, 0.07, 1.53), (0.075, 0.02, 0.16), rot=Euler((math.radians(6), 0, 0)), rad=0.02).d(x, y, z)
    back = np.maximum(back, -(env - 0.004))
    out = [("hair", base, 0), ("hair", back, 0.04)]
    for s in (1, -1):
        lk = Cone((0.072 * s, 0.0, 1.69), (0.085 * s, 0.03, 1.45), 0.016, 0.012).d(x, y, z)
        out.append(("hair", np.maximum(lk, -(env - 0.004)), 0.03))
    return out


def hair_bun(x, y, z, env):
    t = 0.004 + 0.003 * sstep(1.70, 1.77, z)
    base = np.maximum(env - t, hairline(x, y, z, 1.732, 1.60, temples=0.003, sideburns=False))
    bun = Ell((0, 0.105, 1.705), (0.036, 0.03, 0.034)).d(x, y, z)
    return [("hair", base, 0), ("hair", bun, 0.015)]


def hair_braids(x, y, z, env):
    base = np.maximum(env - 0.005, hairline(x, y, z, 1.732, 1.60, temples=0.004, sideburns=False))
    out = [("hair", base, 0)]
    tie = (0, 0.112, 1.665)
    out.append(("hair", Ell(tie, (0.022, 0.02, 0.02)).d(x, y, z), 0.01))
    for i in range(5):
        a = (i - 2) * 0.016
        bt = Cone(tie, (a * 1.6, 0.125 + abs(a) * 0.3, 1.43), 0.0085, 0.006).d(x, y, z)
        out.append(("hair", bt, 0.004))
    return out


def beard(x, y, z, env):
    """Short beard: a thin shell over jaw, chin and upper lip."""
    reg = Ell((0, -0.03, 1.585), (0.085, 0.09, 0.062)).d(x, y, z)
    reg = np.maximum(reg, -(Ell((0, -0.07, 1.68), (0.06, 0.06, 0.07)).d(x, y, z)))
    mouth = Ell((0, -0.09, 1.59), (0.02, 0.03, 0.006)).d(x, y, z)
    reg = np.maximum(reg, -mouth)
    return [("hair", np.maximum(env - 0.0045, reg), 0)]


# LOD0 targets below are for the opaque cap (hair shell); the cards come on top (n * segs * 2 tris).
HAIR = {
    "short": (hair_short, 260, None),
    "short_full": (hair_short_full, 320, None),
    "long": (hair_long, 420, None),
    "bun": (hair_bun, 300, None),
    "braids": (hair_braids, 650, None),
    "beard": (beard, 180, None),
}

# Hair cards: alpha-tested strips with the strand texture. centre = where the hair flows from (crown) or to (bun).
CARDS = {
    "short": dict(n=46, length=(0.035, 0.055), width=0.026, segs=3, lift=0.003, off=0.0015, centre=(0, 0.03, 1.775),
                  bias=(0, -0.05, 0), gravity=0.05, stick=1.0, quiff=0.25, zmin=1.69, flow=(0, 0.03, 1.775)),
    "short_full": dict(n=52, length=(0.06, 0.09), width=0.03, segs=3, lift=0.007, off=0.004, centre=(0, 0.02, 1.785),
                       gravity=0.45, stick=1.0, bias=(0, -0.02, 0), zmin=1.62, flow=(0, 0.02, 1.785)),
    "long": dict(n=46, length=(0.2, 0.3), width=0.034, segs=5, lift=0.008, off=0.004, centre=(0, 0, 1.8), part=True,
                 gravity=1.2, stick=0.5, zmin=1.64, nzmin=-0.2, ymin=-0.02, flow=(0, 0.0, 1.80)),
    "bun": dict(n=36, length=(0.04, 0.08), width=0.022, segs=2, lift=0.003, off=0.0025, centre=(0, 0.105, 1.705),
                toward=True, zmin=1.6, flow=(0, 0.105, 1.705)),
    "braids": None,
    "beard": dict(n=44, length=(0.012, 0.02), width=0.013, segs=1, lift=0.003, off=0.002, centre=(0, -0.03, 1.70),
                  gravity=1.0, zmin=0.0, flow=(0, -0.03, 1.70)),
}
HAIR_FLOW = {"braids": (0, -0.03, 1.80)}


# ---------------------------------------------------------------------------------------------- hats, scarf, gloves

def beanie(x, y, z, env):
    pl = scalp(x, y, z, 1.708, 1.625, 0.0)
    d = -pl
    t = 0.014 + 0.003 * (1 - sstep(0.0, 0.025, d))
    base = np.maximum(env - t, pl)
    top = Ell((0, 0.012, 1.786), (0.055, 0.06, 0.018)).d(x, y, z)
    return [("accessory", base, 0), ("accessory", top, 0.03)]


def flat_cap(x, y, z, env):
    pl = scalp(x, y, z, 1.725, 1.66)
    base = np.maximum(env - 0.01, pl)
    crown = Ell((0, -0.018, 1.768), (0.094, 0.118, 0.03), rot=Euler((math.radians(9), 0, 0))).d(x, y, z)
    brim = RBox((0, -0.108, 1.726), (0.07, 0.03, 0.0045), rot=Euler((math.radians(-14), 0, 0)), rad=0.004).d(x, y, z)
    return [("accessory", base, 0), ("accessory", crown, 0.02), ("accessory", brim, 0.012)]


def scarf(x, y, z, env):
    r1 = Torus((0, 0.006, 1.478), (0.088, 0.083), 0.03, rot=Euler((math.radians(-14), 0, 0))).d(x, y, z)
    r2 = Torus((0, 0.0, 1.44), (0.1, 0.095), 0.026, rot=Euler((math.radians(-20), 0, 0))).d(x, y, z)
    tail = RBox((0.045, -0.152, 1.3), (0.042, 0.014, 0.12), rot=Euler((math.radians(-10), 0, math.radians(6))), rad=0.008).d(x, y, z)
    tail2 = RBox((-0.035, -0.146, 1.34), (0.04, 0.013, 0.09), rot=Euler((math.radians(-12), 0, math.radians(-8))), rad=0.008).d(x, y, z)
    out = C.smin(r1, r2, 0.02)
    return [("accessory", out, 0), ("accessory", tail, 0.025), ("accessory", tail2, 0.025)]


def gloves(x, y, z, env):
    out = None
    for s in (1, -1):
        w = C.WR - C.D2 * 0.02
        cut = -C.plane(x, y, z, (w.x * s, w.y, w.z), (C.D2.x * s, C.D2.y, C.D2.z))
        g = np.maximum(env - 0.005, cut)
        out = g if out is None else np.minimum(out, g)
    return [("gloves", out, 0)]


ACCESSORIES = {
    "beanie": (beanie, 300, None),
    "flat_cap": (flat_cap, 320, None),
    "scarf": (scarf, 380, None),
    "gloves": (gloves, 380, None),
}

# grids per family: (lo, hi, h)
GRID_TOP = ((-0.72, -0.30, 0.38), (0.72, 0.27, 1.64), 0.005)
GRID_BOTTOM = ((-0.34, -0.23, 0.04), (0.34, 0.24, 1.12), 0.005)
GRID_SHOE = ((-0.2, -0.27, -0.01), (0.2, 0.13, 0.36), 0.003)
GRID_HEAD = ((-0.14, -0.16, 1.36), (0.14, 0.17, 1.84), 0.003)
GRID_NECK = ((-0.16, -0.16, 1.12), (0.16, 0.14, 1.56), 0.003)


def hands_grid():
    c = C.WR + C.D2 * 0.08
    return ((-c.x - 0.15, c.y - 0.15, c.z - 0.15), (c.x + 0.15, c.y + 0.15, c.z + 0.15), 0.0028)


FAMILY = {}
for k in TOPS:
    FAMILY[k] = ("top", GRID_TOP)
for k in BOTTOMS:
    FAMILY[k] = ("bottom", GRID_BOTTOM)
for k in SHOES:
    FAMILY[k] = ("shoes", GRID_SHOE)
for k in HAIR:
    FAMILY[k] = ("hair", GRID_HEAD)
FAMILY["beanie"] = ("hat", GRID_HEAD)
FAMILY["flat_cap"] = ("hat", GRID_HEAD)
FAMILY["scarf"] = ("scarf", GRID_NECK)
FAMILY["gloves"] = ("gloves", None)

ALL = {}
for dct in (TOPS, BOTTOMS, SHOES, HAIR, ACCESSORIES):
    ALL.update(dct)

# LOD1 (12-40 m) targets; hair LOD1 is the cap alone.
LOD1 = {"hoodie": 420, "tracksuit_top": 400, "hivis": 450, "puffer": 450, "quilted_coat": 430, "parka": 450,
        "long_coat": 430, "tweed_coat": 430, "office_coat": 420, "jeans": 220, "work_trousers": 240,
        "tracksuit_bottoms": 210, "office_trousers": 210, "leggings": 190, "trainers": 120, "boots": 120,
        "boots_tall": 140, "shoes": 110, "short": 110, "short_full": 140, "long": 200, "bun": 130, "braids": 220,
        "beard": 70, "beanie": 100, "flat_cap": 100, "scarf": 120, "gloves": 110}

# coats whose skirt hangs below the crotch: their lower part is weighted to the hips and both thighs
SKIRTS = {"quilted_coat": 0.73, "parka": 0.70, "long_coat": 0.50, "tweed_coat": 0.52, "office_coat": 0.56}
FOLD_AMP = {"puffer": 0.5, "quilted_coat": 0.7, "leggings": 0.35, "tracksuit_top": 0.8, "hivis": 0.9, "jeans": 1.1}

# texture size per family (Sam's own parts use twice this)
TEXSIZE = {"top": (1024, 1024), "bottom": (1024, 1024), "shoes": (512, 512), "hair": (1024, 512), "hat": (512, 512),
           "scarf": (512, 512), "gloves": (512, 512)}
