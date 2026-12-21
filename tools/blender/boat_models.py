# Drivable boats for story missions 3 and 5 and the marsh side jobs (2.0.0): an open motor launch (Mags's,
# the one the player drives) and a grey RIB for Brice's pursuers. Both are invented, unbranded designs.
#
# Origin: the design waterline, midships, on the centre line. The bow points Blender -Y (game +Z, the same
# way a car's nose points), so scripts/boat.gd and scripts/boat_model.gd use the model as exported.
# Sizes must match BoatModel.STYLES in scripts/boat_model.gd (length, beam, freeboard, helm seat).
#
# Run: blender-launcher.exe --background --python tools/blender/boat_models.py   (log: tools/blender/boat_models.log)
import bpy, math, os, sys, traceback
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, poly, cyl, beam, finish, reset

LOG = os.path.join(kit.HERE, "boat_models.log")


def _sections(n, length, beam_fn, keel_fn, sheer_fn, chine=0.72, flare=1.0):
    """Hull stations from the transom (t=0, Blender +y) to the stem (t=1, Blender -y). Each station is
    (y, half-beam at the sheer, keel z, sheer z, chine half-beam, chine z)."""
    out = []
    for i in range(n + 1):
        t = i / n
        y = length * 0.5 - t * length
        b = beam_fn(t)
        zk = keel_fn(t)
        zs = sheer_fn(t)
        cb = b * chine
        cz = zk + (zs - zk) * 0.28
        out.append((y, b, zk, zs, cb, cz))
    return out


def _ring(s, inset=0.0, floor=None):
    """Half-section points from the keel to the sheer, starboard (+x) side; mirrored for port."""
    y, b, zk, zs, cb, cz = s
    k = (0.0, y, zk if floor is None else max(floor, zk + inset))
    c = (max(cb - inset, 0.0), y, cz + (inset if floor is None else max(0.0, floor - cz)))
    g = (max(b - inset, 0.0), y, zs)
    return [k, c, g]


def hull(secs, outer_lo, outer_hi, inner, rim, transom_key, sole_z, wall=0.05):
    """Outer skin (bottom below the chine in `outer_lo`, topsides in `outer_hi`), an inner skin down to a
    flat cockpit sole at `sole_z`, a gunwale cap joining them, and a transom."""
    for side in (1, -1):
        def P(p):
            return (p[0] * side, p[1], p[2])
        for i in range(len(secs) - 1):
            a, b = _ring(secs[i]), _ring(secs[i + 1])
            ai, bi = _ring(secs[i], wall, sole_z), _ring(secs[i + 1], wall, sole_z)
            # outer: keel-chine (bottom), chine-sheer (topsides)
            for j, key in ((0, outer_lo), (1, outer_hi)):
                q = [P(a[j]), P(b[j]), P(b[j + 1]), P(a[j + 1])]
                if side > 0:
                    q.reverse()       # faces point out of the hull (mirroring flips the port side back)
                poly(key, q, [(0, 1, 2, 3)])
            # inner: sole edge-chine, chine-sheer, facing in
            for j in (0, 1):
                q = [P(ai[j]), P(ai[j + 1]), P(bi[j + 1]), P(bi[j])]
                if side > 0:
                    q.reverse()
                poly(inner, q, [(0, 1, 2, 3)])
            # gunwale cap
            q = [P(a[2]), P(b[2]), P(bi[2]), P(ai[2])]
            if side > 0:
                q.reverse()
            poly(rim, q, [(0, 1, 2, 3)])
    # cockpit sole: a flat floor between the inner keel points (one strip per station pair)
    for i in range(len(secs) - 1):
        if max(secs[i][2], secs[i + 1][2]) + wall > sole_z:
            continue           # the keel has risen above the sole (the bow): no floor here
        def half(s):
            # as wide as the vee bottom is below the sole there
            y, bb, zk, zs, cb, cz = s
            return max(cb * (sole_z - zk) / max(cz - zk, 1e-3) - wall, 0.0)
        ha, hb = half(secs[i]), half(secs[i + 1])
        ya, yb = secs[i][0], secs[i + 1][0]
        q = [(-ha, ya, sole_z + 0.002), (ha, ya, sole_z + 0.002), (hb, yb, sole_z + 0.002), (-hb, yb, sole_z + 0.002)]
        poly(inner, q, [(3, 2, 1, 0)])
    # transom: the stern station closed with a flat panel
    r = _ring(secs[0])
    pts = [(-r[2][0], r[2][1], r[2][2]), (-r[1][0], r[1][1], r[1][2]), (0.0, r[0][1], r[0][2]),
           (r[1][0], r[1][1], r[1][2]), (r[2][0], r[2][1], r[2][2])]
    poly(transom_key, pts, [(4, 3, 2, 1, 0)])


def sweep(key, path, r, segs=10, closed=False):
    """A round tube of radius r along a list of 3D points (the RIB's inflatable collar)."""
    pts = [Vector(p) for p in path]
    n = len(pts)
    verts, faces = [], []
    for i in range(n):
        if closed:
            d = pts[(i + 1) % n] - pts[i - 1]
        else:
            d = pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]
        d.normalize()
        x = d.cross(Vector((0, 0, 1)))
        if x.length < 1e-4:
            x = Vector((1, 0, 0))
        x.normalize()
        z = x.cross(d)
        for k in range(segs):
            a = 2 * math.pi * k / segs
            verts.append(tuple(pts[i] + (x * math.cos(a) + z * math.sin(a)) * r))
    rings = n if closed else n - 1
    for i in range(rings):
        j = (i + 1) % n
        for k in range(segs):
            k2 = (k + 1) % segs
            faces.append((i * segs + k, i * segs + k2, j * segs + k2, j * segs + k))
    if not closed:
        # end caps
        faces.append(tuple(reversed(range(segs))))
        faces.append(tuple((n - 1) * segs + k for k in range(segs)))
    return poly(key, verts, faces)


def outboard(x, y, z_top, scale=1.0, cowl="#1c1e21", leg="#2a2c2f"):
    """An outboard motor clamped on the transom at (x, y), cowl top at z_top; the leg reaches below the
    keel. Unbranded."""
    s = scale
    box(cowl, x, y + 0.28 * s, z_top - 0.55 * s, 0.42 * s, 0.6 * s, 0.55 * s)
    box("#3a3d42", x, y + 0.28 * s, z_top - 0.62 * s, 0.36 * s, 0.5 * s, 0.07 * s)
    box(leg, x, y + 0.22 * s, z_top - 1.45 * s, 0.13 * s, 0.24 * s, 0.85 * s)
    box(leg, x, y + 0.22 * s, z_top - 1.56 * s, 0.17 * s, 0.46 * s, 0.11 * s)    # anti-cavitation plate
    cyl(leg, x, y + 0.08 * s, z_top - 1.72 * s, 0.24 * s, 0.07 * s, 8)          # gearcase
    # propeller blades (three thin boxes round the hub, behind the gearcase)
    for k in range(3):
        a = k * 2 * math.pi / 3
        box("#6e7378", x + math.cos(a) * 0.09 * s, y + 0.36 * s, z_top - 1.62 * s + math.sin(a) * 0.09 * s,
            0.07 * s, 0.03 * s, 0.14 * s, a)
    box("#2a2c2f", x, y - 0.02 * s, z_top - 0.72 * s, 0.16 * s, 0.12 * s, 0.22 * s)  # transom clamp
    beam("#8a8d90", (x, y - 0.05 * s, z_top - 0.45 * s), (x, y - 0.55 * s, z_top - 0.62 * s), 0.025, verts=6)  # tiller arm


def launch():
    """Mags's launch: a 5.6 m open clinker-look motor launch, dark green topsides, red antifouling, varnished
    gunwale and thwarts, a small helm console with a windscreen on the starboard side, outboard on the
    transom."""
    L, B = 5.6, 1.0
    def bfn(t):
        # full aft, fine bow: half-beam at the sheer
        if t < 0.55:
            return B * (0.9 + 0.1 * math.sin(t / 0.55 * math.pi * 0.5))
        u = (t - 0.55) / 0.45
        return max(B * math.cos(u * math.pi * 0.5) ** 0.85, 0.0) if t < 1.0 else 0.0
    def kfn(t):
        # keel: -0.34 aft, a forefoot curving up into the stem
        if t < 0.6:
            return -0.34
        u = (t - 0.6) / 0.4
        return -0.34 + 0.52 * u ** 2.2
    def sfn(t):
        return 0.5 + 0.22 * t ** 2.4          # sheer rising to the bow
    secs = _sections(16, L, bfn, kfn, sfn, chine=0.7)
    hull(secs, "#6e2a22", "#27463c", "#8f7c60", "#6b4a2e", "#27463c", -0.18)
    # boot-top stripe along the waterline (thin cream band laid on each side)
    for side in (1, -1):
        for i in range(len(secs) - 1):
            a, b = _ring(secs[i]), _ring(secs[i + 1])
            def at(r, f):
                k, c, g = r
                return (c[0] + (g[0] - c[0]) * f, c[1], c[2] + (g[2] - c[2]) * f)
            q = [at(a, 0.05), at(b, 0.05), at(b, 0.16), at(a, 0.16)]
            q = [(p[0] * side * 1.004 + 0.004 * side, p[1], p[2]) for p in q]
            if side > 0:
                q.reverse()
            poly("#e6dfcb", q, [(0, 1, 2, 3)])
    # rubbing strake on the sheer
    for side in (1, -1):
        for i in range(len(secs) - 1):
            a, b = secs[i], secs[i + 1]
            beam("#4e3522", (side * (a[1] + 0.02), a[0], a[3] - 0.05), (side * (b[1] + 0.02), b[0], b[3] - 0.05), 0.045, 0.07)
    # thwarts (bench seats) and a stern bench
    for y, w in ((-1.15, 1.45), (0.25, 1.78)):
        box("#7a5634", 0.0, y, 0.18, w, 0.32, 0.05)
        box("#5e4128", 0.0, y, -0.18, 0.08, 0.08, 0.36)
    box("#7a5634", 0.0, 2.25, 0.18, 1.7, 0.55, 0.05)
    box("#6b4a2e", 0.0, 2.25, -0.18, 1.7, 0.05, 0.36)
    # foredeck over the bow
    fd = [s for s in secs if s[0] < -1.75]
    pts = [(max(s[1] - 0.04, 0.0), s[0], s[3] - 0.02) for s in fd] + \
          [(-(s[1] - 0.04), s[0], s[3] - 0.02) for s in reversed(fd[:-1])]
    poly("#7a5634", pts, [tuple(reversed(range(len(pts))))])     # wound so it faces up
    # helm console on the starboard side, a windscreen and a wheel; the driver sits on the helm seat behind it
    # starboard is Blender -x (game -X, the right hand facing the bow, like a car's driver's side)
    H = -0.42
    box("#d9d4c4", H, -0.35, -0.18, 0.62, 0.55, 0.92)
    box("#2b2f33", H, -0.33, 0.74, 0.58, 0.5, 0.04)
    poly("glass", [(H + 0.31, -0.62, 0.74), (H - 0.31, -0.62, 0.74), (H - 0.31, -0.72, 1.12), (H + 0.31, -0.72, 1.12)], [(3, 2, 1, 0)])
    beam("#c8c8c4", (H - 0.31, -0.62, 0.74), (H - 0.31, -0.72, 1.12), 0.015, verts=6)
    beam("#c8c8c4", (H + 0.31, -0.62, 0.74), (H + 0.31, -0.72, 1.12), 0.015, verts=6)
    cyl("#1c1e21", H, -0.06, 0.62, 0.05, 0.03, 8)
    ring = []
    for k in range(13):
        a = 2 * math.pi * k / 12
        ring.append((H + math.cos(a) * 0.16, -0.02 + math.sin(a) * 0.03, 0.72 + math.sin(a) * 0.15))
    for k in range(12):
        beam("#1c1e21", ring[k], ring[k + 1], 0.014, verts=5)
    box("#7a5634", H, 0.45, 0.12, 0.55, 0.45, 0.1)     # helm seat
    box("#5e4128", H, 0.45, -0.18, 0.4, 0.35, 0.3)
    # cleats, fairlead, a fender, a coiled line, a lamp at the bow
    for y in (-2.45, 2.55):
        for x in (-0.5, 0.5):
            box("#b9b5aa", x * (0.35 if y < 0 else 1.6), y, 0.62 if y < 0 else 0.5, 0.18, 0.05, 0.05)
    cyl("#e8e2cf", -0.98, 1.2, 0.05, 0.45, 0.09, 10)
    cyl("#b49a62", -0.4, 1.6, -0.16, 0.08, 0.2, 12, 0.18)
    cyl("#d8c070", 0.0, -2.7, 0.7, 0.12, 0.05, 8)
    outboard(0.0, 2.8, 0.92, 1.0, "#2b2f33")
    return finish("boat_launch", cam=(1.0, -1.3, 0.75), lens=50)


def rib():
    """A 6.4 m rigid inflatable for Brice's men: dark deep-vee hull, grey tube collar round the sides and the
    bow, a centre console with a grab rail, a jockey seat, a stern A-frame, and a bigger outboard."""
    L, B = 6.4, 1.05
    def bfn(t):
        if t < 0.6:
            return B
        u = (t - 0.6) / 0.4
        return max(B * math.cos(u * math.pi * 0.5) ** 0.7, 0.0) if t < 1.0 else 0.0
    def kfn(t):
        if t < 0.55:
            return -0.42
        u = (t - 0.55) / 0.45
        return -0.42 + 0.62 * u ** 2.0
    def sfn(t):
        return 0.16 + 0.12 * t ** 2
    secs = _sections(16, L, bfn, kfn, sfn, chine=0.55)
    hull(secs, "#24272b", "#33373c", "#4a4e52", "#33373c", "#24272b", -0.1)
    # the tube collar: along both sides and round the bow, ending in two cones past the transom
    path = []
    for s in secs[:-2]:
        path.append((s[1] + 0.12, s[0], s[3] + 0.14))
    tip = secs[-2]
    path.append((0.18, tip[0] - 0.18, tip[3] + 0.16))
    path.append((0.0, tip[0] - 0.25, tip[3] + 0.17))
    path.append((-0.18, tip[0] - 0.18, tip[3] + 0.16))
    for s in reversed(secs[:-2]):
        path.append((-(s[1] + 0.12), s[0], s[3] + 0.14))
    path.insert(0, (B + 0.12, L * 0.5 + 0.35, secs[0][3] + 0.14))
    path.append((-(B + 0.12), L * 0.5 + 0.35, secs[0][3] + 0.14))
    sweep("#5b6066", path, 0.26, 12)
    # centre console, screen, wheel, grab rail
    box("#d8d8d4", 0.0, -0.4, -0.1, 0.8, 0.9, 1.05)
    box("#2b2f33", 0.0, -0.35, 0.95, 0.75, 0.75, 0.05)
    poly("glass", [(-0.36, -0.82, 0.95), (0.36, -0.82, 0.95), (0.3, -0.92, 1.35), (-0.3, -0.92, 1.35)], [(0, 1, 2, 3)])
    for x in (-0.48, 0.48):
        beam("#b9bcc0", (x, -0.8, 0.5), (x, -0.8, 1.15), 0.02, verts=6)
        beam("#b9bcc0", (x, -0.8, 1.15), (x, 0.05, 1.15), 0.02, verts=6)
        beam("#b9bcc0", (x, 0.05, 1.15), (x, 0.05, 0.5), 0.02, verts=6)
    ring = []
    for k in range(13):
        a = 2 * math.pi * k / 12
        ring.append((math.cos(a) * 0.17, 0.08 + math.sin(a) * 0.03, 0.82 + math.sin(a) * 0.16))
    for k in range(12):
        beam("#1c1e21", ring[k], ring[k + 1], 0.014, verts=5)
    # jockey seat (the helm), a second seat behind it, and the bow locker cushion
    box("#1d1f22", 0.0, 0.55, -0.1, 0.62, 0.5, 0.55)
    box("#2c2f33", 0.0, 0.55, 0.45, 0.66, 0.55, 0.14)
    box("#1d1f22", 0.0, 1.45, -0.1, 0.62, 0.45, 0.5)
    box("#2c2f33", 0.0, 1.45, 0.4, 0.66, 0.5, 0.12)
    box("#2c2f33", 0.0, -2.05, -0.1, 0.9, 0.9, 0.45)
    # stern A-frame with a mast lamp and a radar dome
    for x in (-0.85, 0.85):
        beam("#b9bcc0", (x, 2.95, 0.2), (x * 0.55, 2.85, 1.9), 0.035, verts=8)
    beam("#b9bcc0", (-0.48, 2.85, 1.9), (0.48, 2.85, 1.9), 0.035, verts=8)
    cyl("#e8e8e4", 0.0, 2.85, 1.93, 0.22, 0.28, 14, 0.25)
    cyl("#e8e8e4", 0.42, 2.85, 1.93, 0.25, 0.03, 6)
    outboard(0.0, 3.2, 0.82, 1.2, "#1c1e21")
    return finish("boat_rib", cam=(1.0, -1.2, 0.7), lens=50)


if __name__ == "__main__":
    out = []
    for fn in (launch, rib):
        try:
            reset()
            out.append(fn())
        except Exception:
            out.append("%s FAILED\n%s" % (fn.__name__, traceback.format_exc()))
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
