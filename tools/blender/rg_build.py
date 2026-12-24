# Medway Drive roof guns, their rockets, mines and ram plate, and the arena props. Original designs: things somebody
# in a Medway boatyard could weld up from scaffold tube, dockyard plate, a paint tin and dead motorbikes.
#   blender-launcher.exe --background --python <abs>/tools/blender/rg_build.py [-- [tex] [scene] [nopreview] [<name> ...]]
# Writes assets/models/rg_*.glb and tools/blender/previews/rg_*.png; log: rg_build.log, ends DONE.
# "tex" also makes the atlas again (rg_tex.py). Needs nothing else.
#
# Node contract (scripts/car_weapons.gd): guns have Base, Yaw, Pitch and an empty Muzzle, nested, y = 0 on the roof
# (only the rubber feet reach below it), barrels along +z. Yaw turns about y, Pitch about x through its origin.
import bpy, os, sys, math, traceback
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import rg_common as R
from rg_common import Model, V, log
from mathutils import Vector, Matrix

HINGE = 0.48            # height of the barrel's hinge above the roof: the barrel clears the launcher at pitch -12
TURN = 0.125            # height of the turntable
MUZZLE = 0.90           # how far in front of the hinge the shots leave


def ring(n, r, z=0.0, start=0.0):
    return [(math.cos(start + 2 * math.pi * i / n) * r, math.sin(start + 2 * math.pi * i / n) * r, z) for i in range(n)]


def gear(teeth, r0, r1):
    o = []
    for i in range(teeth):
        a = 2 * math.pi / teeth
        for t, r in ((0.05, r0), (0.25, r1), (0.5, r1), (0.7, r0)):
            o.append((math.cos((i + t) * a) * r, math.sin((i + t) * a) * r))
    return o


def rack(m, plate="tread", pad="grey"):
    """The roof rack: two scaffold bars on rubber feet, a deck plate and the old gear wheel the gun turns on."""
    m.node("Base")
    for z in (-0.19, 0.19):
        m.tube((-0.45, 0.062, z), (0.45, 0.062, z), 0.0242, "steel", 8, cap=False)
        for s in (-1, 1):
            m.tube((s * 0.43, 0.062, z), (s * 0.468, 0.062, z), 0.0275, "yellow", 6)
            m.box((s * 0.375, 0.052, z), (0.05, 0.085, 0.068), pad, 0.008 if m.name == "rg_gun_1" else 0)
            m.box((s * 0.375, -0.016, z), (0.10, 0.056, 0.105), "rubber", 0, skip=("-y",))
            m.bolt((s * 0.375, 0.0945, z), (0, 1, 0), 0.012)
    m.box((0, 0.093, 0), (0.37, 0.014, 0.47), plate, 0.004)
    for s in (-1, 1):
        for z in (-0.19, 0.19):
            m.bolt((s * 0.155, 0.10, z), (0, 1, 0), 0.012)
    with m.at((0, 0.108, 0), (-90, 0, 0)):
        m.plate(gear(10, 0.146, 0.167), 0.016, "gun", 0.0, wall="edge", back=False)


def cheeks(m, x, col, wide=0.085, t=0.014):
    """The fork: two plates from the turntable up to the hinge."""
    h = HINGE - TURN
    with m.at((0, TURN, 0), (-90, 0, 0)):
        m.lathe([(0.135, -0.008, "steel"), (0.135, 0.012, "edge"), (0.128, 0.018, "steel"), (0, 0.018)], 16, "steel")
    o = [(-wide, 0.012), (wide, 0.012), (0.045, h - 0.01)]
    o += [(0.045 * math.cos(a), h + 0.045 * math.sin(a)) for a in (0.6, 1.57, 2.54)] + [(-0.045, h - 0.01)]
    for s in (-1, 1):
        with m.at((s * x, TURN, 0), (0, -90, 0)):
            m.plate(o, t, col, 0.003)
        m.weld((s * (x + t / 2), TURN + 0.018, -wide), (s * (x + t / 2), TURN + 0.018, wide), (s, 1, 0), 0.009)
        m.bolt((s * (x + t / 2), HINGE, 0), (s, 0, 0), 0.026, h=0.016)
        m.bolts([(s * (x + t / 2), TURN + 0.05, z) for z in (-0.05, 0.05)], (s, 0, 0), 0.009)
    m.tube((-x, TURN + 0.10, -0.045), (x, TURN + 0.10, -0.045), 0.012, "steel", 6, cap=False)


def motor(m, s, z=-0.09, col="grey"):
    """A windscreen-wiper motor that turns the gun, on the side `s`."""
    m.tube((s * 0.10, TURN + 0.02, z), (s * 0.10, TURN + 0.10, z), 0.03, col, 8, ch=0.005)
    m.tube((s * 0.10, TURN + 0.10, z), (s * 0.10, TURN + 0.112, z), 0.014, "chrome", 6)


def muzzle(m):
    m.node("Muzzle", (0, HINGE, MUZZLE), "Pitch")


def sight(m, y, z):
    """An iron ring on a post."""
    m.tube((0, y, z), (0, y + 0.03, z), 0.004, "dark", 5, cap=False)
    m.sweep([(p[0], y + 0.048 + p[1], z) for p in ring(8, 0.02)], 0.0034, "dark", 3, closed=True)


def handle(m, y, z, w=0.13, grip="rubber"):
    """Bicycle handlebars, back to front; they rise, so the grips pass over the rocket launcher at full elevation."""
    m.sweep([(-w - 0.01, y + 0.040, z - 0.050), (-w, y + 0.055, z - 0.020), (-w * 0.7, y + 0.050, z), (-w * 0.25, y + 0.005, z + 0.008),
             (w * 0.25, y + 0.005, z + 0.008), (w * 0.7, y + 0.050, z), (w, y + 0.055, z - 0.020), (w + 0.01, y + 0.040, z - 0.050)],
            0.0095, "chrome", 5, cap=False)
    for s in (-1, 1):
        m.tube((s * w, y + 0.054, z - 0.022), (s * (w + 0.012), y + 0.030, z - 0.082), 0.0155, grip, 5)


def belt(m, a, b, sag, n, up=(0, 1, 0), size=0.0075, length=0.06):
    """A feed of brass rounds from a to b, humped by `sag`; rounds lie along z."""
    a, b = Vector(a), Vector(b)
    for i in range(n):
        t = i / (n - 1)
        p = a.lerp(b, t) + Vector(up) * sag * math.sin(math.pi * t)
        with m.at(p):
            m.lathe([(0, -length / 2, "brass"), (size, -length / 2, "brass"), (size, length * 0.2, "brass"), (0.001, length / 2, "brass")], 5, "brass")


def gun_1():
    """Light: one barrel in a scaffold-tube jacket, fed from a paint tin."""
    m = Model("rg_gun_1", 11)
    rack(m, pad="primer")
    m.node("Yaw", (0, TURN, 0), "Base")
    cheeks(m, 0.078, "primer")
    motor(m, -1)
    m.node("Pitch", (0, HINGE, 0), "Yaw")
    m.m = Matrix.Translation((0, HINGE, 0))          # from here on, measured from the hinge
    m.box((0, 0, 0.0), (0.112, 0.115, 0.36), "primer", 0.008)
    m.box((0, 0.064, 0.075), (0.09, 0.018, 0.19), "steel", 0.005)
    m.tube((-0.07, 0, 0), (0.07, 0, 0), 0.03, "steel", 10, cap=False)
    m.weld((-0.056, 0.03, 0.18), (-0.056, -0.05, 0.18), (-1, 0, 1), 0.006)
    m.weld((0.056, 0.03, 0.18), (0.056, -0.05, 0.18), (1, 0, 1), 0.006)
    # barrel and jacket: rings of scaffold tube with the barrel showing between them
    m.tube((0, 0, 0.17), (0, 0, 0.80), 0.0165, "gun", 10, cap=False)
    m.tube((0, 0, 0.18), (0, 0, 0.27), 0.037, "steel", 12, ch=0.004)
    for z in (0.30, 0.36, 0.42, 0.48):
        m.lathe([(0.026, z, "edge"), (0.0305, z, "steel"), (0.0305, z + 0.034, "edge"), (0.026, z + 0.034, "steel"), (0.026, z)], 10, "steel")
    for i in range(3):
        a = math.radians(90 + 120 * i)
        c, s = math.cos(a) * 0.0315, math.sin(a) * 0.0315
        m.tube((c, s, 0.26), (c, s, 0.525), 0.0048, "edge", 4, cap=False)
    m.tube((0, 0, 0.60), (0, 0, 0.79), 0.0172, "heat", 10, cap=False, fit=True)
    m.tube((0, 0, 0.775), (0, 0, MUZZLE - 0.012), 0.027, "gun", 12, ch=0.004, bore=0.013)
    for z in (0.805, 0.85):
        for s in (-1, 1):
            m.box((s * 0.022, 0, z), (0.014, 0.012, 0.018), "black", 0)
    sight(m, 0.026, 0.79)
    # the paint tin
    m.box((0, 0.082, -0.075), (0.07, 0.05, 0.07), "gun", 0.004)
    with m.at((-0.052, 0.185, -0.075), (0, 90, 0)):
        m.lathe([(0, 0, "yellow"), (0.082, 0, "yellow"), (0.082, 0.006, "edge"), (0.0885, 0.006, "edge"), (0.0885, 0.014, "yellow"),
                 (0.086, 0.014, "yellow"), (0.086, 0.09, "yellow"), (0.0885, 0.09, "edge"), (0.0885, 0.098, "edge"),
                 (0.079, 0.098, "chrome"), (0.079, 0.093, "chrome"), (0, 0.093)], 16, "yellow", crease=20)
    m.bolt((0.041, 0.185, -0.075), (1, 0, 0), 0.02, h=0.022)
    # back end: recoil spring, handlebars, trigger cable
    m.tube((0, -0.01, -0.18), (0, -0.01, -0.29), 0.014, "chrome", 8)
    m.spring((0, -0.01, -0.182), (0, -0.01, -0.272), 0.022, 0.0045, 4, "red", per=7, segs=3)
    m.box((0, 0.028, -0.20), (0.03, 0.03, 0.06), "steel", 0.004)
    handle(m, 0.03, -0.225)
    m.sweep([(0.125, 0.075, -0.255), (0.12, 0.10, -0.19), (0.085, 0.07, -0.12), (0.056, 0.03, -0.09)], 0.0042, "rubber", 5)
    for s in (-1, 1):
        m.bolts([(s * 0.056, y, z) for y in (-0.036, 0.036) for z in (0.13, -0.14)], (s, 0, 0), 0.007)
    muzzle(m)
    return m


def fins(r0, r1, z0, z1, n, col, a=0.45):
    """Profile of a finned motorbike cylinder."""
    p = [(0, z0, col), (r0, z0, col)]
    s = (z1 - z0) / n
    for i in range(n):
        z = z0 + s * (i + (1 - a) / 2)
        p += [(r0, z, col), (r1, z, "edge"), (r1, z + s * a, col), (r0, z + s * a, col)]
    return p + [(r0, z1, col), (0, z1)]


def gun_2():
    """Medium: a pair of barrels behind a dockyard-plate shield, belt fed from a tool box."""
    m = Model("rg_gun_2", 22)
    rack(m, pad="yellow")
    m.node("Yaw", (0, TURN, 0), "Base")
    cheeks(m, 0.105, "grey", 0.1)
    motor(m, 1, -0.085, "yellow")
    m.node("Pitch", (0, HINGE, 0), "Yaw")
    m.m = Matrix.Translation((0, HINGE, 0))          # from here on, measured from the hinge
    m.box((0, 0, -0.01), (0.165, 0.12, 0.36), "grey", 0.009)
    m.box((0, 0.068, 0.02), (0.13, 0.02, 0.25), "steel", 0.006)
    m.tube((-0.10, 0, 0), (0.10, 0, 0), 0.03, "steel", 10, cap=False)
    m.box((0, 0.086, -0.06), (0.03, 0.02, 0.06), "red", 0)
    for s in (-1, 1):
        x = s * 0.042
        with m.at((x, 0, 0)):
            m.lathe(fins(0.026, 0.040, 0.165, 0.40, 4, "gun"), 8, "gun", crease=20)
        m.tube((x, 0, 0.40), (x, 0, 0.63), 0.017, "gun", 8, cap=False)
        m.tube((x, 0, 0.62), (x, 0, 0.80), 0.0177, "heat", 8, cap=False, fit=True)
        # flash cones
        with m.at((x, 0, 0)):
            m.lathe([(0.018, 0.785, "steel"), (0.022, 0.79, "steel"), (0.031, 0.872, "edge"), (0.028, 0.878, "black"), (0.015, 0.80, "black"), (0, 0.80)],
                    8, "steel")
    for z in (0.46, 0.60):
        m.box((0, 0, z), (0.135, 0.05, 0.022), "steel", 0.004)
        m.bolts([(0, s * 0.025, z) for s in (1,)], (0, 1, 0), 0.009)
    # shield: two riveted wings swept back, and a brow plate over the barrels
    wing = [(0.0, -0.115), (0.0, 0.055), (0.03, 0.175), (0.155, 0.15), (0.185, 0.02), (0.15, -0.10)]
    for s in (-1, 1):
        with m.at((s * 0.092, 0.0, 0.215), (0, s * 24, 0)):
            o = [(s * p[0], p[1]) for p in wing]
            m.plate(o, 0.009, "grey", 0.003)
            m.bolts([(s * p[0], p[1], 0.0045) for p in ((0.018, -0.095), (0.018, 0.045), (0.14, 0.132), (0.135, -0.082))],
                    (0, 0, 1), 0.0075, "steel")
        m.tube((s * 0.08, 0.02, 0.10), (s * 0.15, 0.05, 0.185), 0.009, "steel", 6, cap=False)
    m.box((0, 0.112, 0.222), (0.20, 0.09, 0.009), "hazard", 0.003, rot=(-10, 0, 0), fit=("+z",))
    m.box((0, -0.088, 0.216), (0.186, 0.052, 0.009), "grey", 0.003)
    sight(m, 0.155, 0.215)
    # the ammunition box (somebody's tool box) and its belt
    m.box((0.215, -0.015, -0.04), (0.135, 0.15, 0.25), "yellow", 0.008, faces={"+x": "L:AMMO"}, fit=("+x",))
    m.box((0.215, 0.066, -0.04), (0.143, 0.016, 0.258), "yellow", 0)
    m.box((0.118, 0.0, -0.135), (0.085, 0.03, 0.05), "steel", 0)      # behind the fork, which it must swing past
    m.sweep([(0.215, 0.07, -0.13), (0.215, 0.10, -0.12), (0.215, 0.10, 0.04), (0.215, 0.07, 0.05)], 0.0065, "chrome", 5, cap=False)
    belt(m, (0.185, 0.082, 0.075), (0.07, 0.068, 0.075), 0.05, 7, size=0.0095, length=0.07)
    m.box((0.19, 0.075, 0.075), (0.05, 0.02, 0.075), "gun", 0)
    # back end
    for s in (-1, 1):
        m.tube((s * 0.045, -0.02, -0.18), (s * 0.045, -0.02, -0.285), 0.014, "chrome", 8)
        m.spring((s * 0.045, -0.02, -0.19), (s * 0.045, -0.02, -0.27), 0.0215, 0.0046, 3, "yellow", per=6, segs=3)
    m.box((0, 0.03, -0.205), (0.05, 0.032, 0.05), "steel", 0.004)
    handle(m, 0.035, -0.23, 0.14)
    for s in (-1, 1):
        m.bolts([(s * 0.0825, y, z) for y in (-0.04, 0.04) for z in (0.11, -0.15)], (s, 0, 0), 0.008)
    m.sweep([(-0.082, 0.02, -0.11), (-0.13, 0.05, -0.10), (-0.135, 0.01, 0.0), (-0.11, -0.04, 0.09), (-0.082, -0.03, 0.12)], 0.007, "rubber", 5)
    muzzle(m)
    return m


def gun_3():
    """Heavy: three barrels in a water jacket, armour both sides, two bins, and a dead motorbike to work it."""
    m = Model("rg_gun_3", 33)
    rack(m, pad="hazard")
    for s in (-1, 1):                           # stays: this one needs them
        m.tube((s * 0.30, 0.075, -0.19), (s * 0.13, 0.112, -0.05), 0.011, "yellow", 5, cap=False)
        m.tube((s * 0.30, 0.075, 0.19), (s * 0.13, 0.112, 0.05), 0.011, "yellow", 5, cap=False)
    m.node("Yaw", (0, TURN, 0), "Base")
    cheeks(m, 0.122, "primer", 0.115, 0.018)
    m.node("Pitch", (0, HINGE, 0), "Yaw")
    m.m = Matrix.Translation((0, HINGE, 0))          # from here on, measured from the hinge
    m.box((0, 0, -0.02), (0.19, 0.15, 0.36), "primer", 0.01)
    m.tube((-0.115, 0, 0), (0.115, 0, 0), 0.036, "steel", 10, cap=False)
    # water jacket: a pump casing with flanges
    m.lathe([(0, 0.155), (0.092, 0.155, "edge"), (0.092, 0.177, "steel"), (0.074, 0.18, "steel"), (0.074, 0.40, "steel"), (0.092, 0.403, "edge"),
             (0.092, 0.425, "steel"), (0.05, 0.445, "steel"), (0, 0.445)], 12, "steel", crease=25)
    m.bolts([(p[0], p[1], 0.425) for p in ring(6, 0.079, start=0.5)], (0, 0, 1), 0.007)
    m.tube((0, 0.07, 0.235), (0, 0.125, 0.235), 0.017, "brass", 8)
    m.tube((0, 0.118, 0.235), (0, 0.133, 0.235), 0.025, "brass", 6)
    m.sweep([(-0.05, -0.05, 0.36), (-0.10, -0.085, 0.33), (-0.125, -0.10, 0.22), (-0.105, -0.085, 0.10), (-0.09, -0.05, 0.05)], 0.0105, "rubber", 5)
    bar = [(0.0, 0.042), (-0.04, -0.028), (0.04, -0.028)]
    for x, y in bar:
        m.tube((x, y, 0.43), (x, y, 0.66), 0.0195, "gun", 8, cap=False)
        m.tube((x, y, 0.655), (x, y, 0.79), 0.0203, "heat", 8, cap=False, fit=True)
        m.tube((x, y, 0.785), (x, y, MUZZLE - 0.01), 0.0285, "gun", 8, bore=0.0145)
        m.box((x, y, 0.84), (0.062, 0.013, 0.02), "black", 0)
    tri = []
    for i, (x, y) in enumerate(bar):
        for d in (-32, 32):
            a = math.radians((90, 210, 330)[i] + d)
            tri.append((x + math.cos(a) * 0.036, y + math.sin(a) * 0.036))
    for z, c in ((0.53, "yellow"), (0.64, "yellow")):
        with m.at((0, 0, z)):
            m.plate(tri, 0.02, c, 0.004)
    # bins either side, armour in front of them
    for s in (-1, 1):
        m.box((s * 0.215, -0.01, -0.045), (0.11, 0.16, 0.25), "grey", 0.009, faces={"+x" if s > 0 else "-x": "L:AMMO"}, fit=("+x", "-x"))
        m.box((s * 0.215, 0.076, -0.045), (0.118, 0.016, 0.258), "grey", 0)
        belt(m, (s * 0.20, 0.09, 0.03), (s * 0.085, 0.078, 0.03), 0.022, 5, size=0.013, length=0.085)
        o = [(-0.13, -0.10), (0.14, -0.085), (0.175, 0.0), (0.13, 0.115), (-0.10, 0.135)]
        with m.at((s * 0.205, 0.0, 0.135), (0, s * 28, 0)):
            q = [(s * (p[0] * 0.62 + 0.0), p[1]) for p in o]
            m.plate(q, 0.012, "hazard", 0.003, fit=True, back_cell="primer")
            m.bolts([(s * p[0] * 0.62 * 0.8, p[1] * 0.8, 0.006) for p in o[1::2]], (0, 0, 1), 0.009, "steel")
        m.tube((s * 0.09, 0.02, 0.10), (s * 0.18, 0.03, 0.125), 0.011, "steel", 6, cap=False)
    # the works: a finned cylinder on top with its two short exhausts
    with m.at((0, 0.07, -0.085), (-90, 0, 0)):
        m.lathe(fins(0.034, 0.053, 0.0, 0.105, 3, "gun"), 9, "gun", crease=20)
        m.tube((0, 0, 0.10), (0, 0, 0.125), 0.013, "white", 6)
    for s in (-1, 1):
        m.sweep([(s * 0.03, 0.12, -0.10), (s * 0.055, 0.125, -0.155), (s * 0.062, 0.155, -0.20), (s * 0.064, 0.215, -0.215)], 0.0125, "rust", 5)
        m.tube((s * 0.064, 0.205, -0.213), (s * 0.064, 0.232, -0.218), 0.0145, "rust", 6, bore=0.010)
    m.box((0, -0.005, -0.206), (0.16, 0.05, 0.012), "white", 0.004, faces={"-z": "L:KEEP BACK"}, fit=("-z",))
    for s in (-1, 1):
        m.tube((s * 0.055, -0.052, -0.19), (s * 0.055, -0.052, -0.30), 0.016, "chrome", 8)
        m.spring((s * 0.055, -0.052, -0.2), (s * 0.055, -0.052, -0.285), 0.024, 0.005, 3, "red", per=6, segs=3)
        m.bolts([(s * 0.095, 0.055, z) for z in (0.10, -0.16)], (s, 0, 0), 0.009)
    handle(m, 0.045, -0.225, 0.15)
    muzzle(m)
    return m


def rocket_parts(m, z0, body="cream", tail=True):
    """One rocket along +z, its middle at z0 + 0.31 from the tail end z0."""
    r = 0.034
    m.lathe([(0, z0 + 0.03), (0.027, z0 + 0.03, "black"), (0.024, z0 + 0.012, "black"), (0.030, z0, "edge"), (0.0325, z0, "steel"), (0.028, z0 + 0.04, "steel"),
             (r, z0 + 0.05, body), (r, z0 + 0.20, "red"), (r, z0 + 0.235, body), (r, z0 + 0.40, "steel"), (r + 0.004, z0 + 0.405, "steel"),
             (r + 0.004, z0 + 0.425, "red"), (r + 0.001, z0 + 0.45, "red"), (r * 0.82, z0 + 0.52, "red"), (r * 0.45, z0 + 0.575, "brass"), (0.006, z0 + 0.60, "brass"), (0, z0 + 0.60)],
            14, body, crease=30)


def rocket():
    """A length of drainpipe with sheet-metal fins, nose along +z, turned about its middle."""
    m = Model("rg_rocket", 44)
    m.node("Rocket")
    rocket_parts(m, -0.30)
    fin = [(0.0, 0.0), (0.155, 0.0), (0.075, 0.066), (-0.012, 0.074)]
    for i in range(4):
        with m.at((0, 0, 0), (0, 0, 45 + 90 * i)):
            o = [Vector((0.032 + p[1], 0, -0.285 + p[0])) for p in fin]
            t = 0.0022
            for s in (1, -1):
                f = m.rect("red", 0.16, 0.08)
                m.face([p + V(0, s * t, 0) for p in o], [f(p[0] / 0.17 + 0.07, p[1] / 0.08) for p in fin], toward=(0, s, 0))
            for a, b in ((0, 3), (3, 2), (2, 1)):
                e = o[b] - o[a]
                n = V(-e.z, 0, e.x)
                n = n if n.dot((o[a] + o[b]) / 2 - V(0.05, 0, -0.22)) > 0 else -n
                m.quad([o[a] - V(0, t, 0), o[b] - V(0, t, 0), o[b] + V(0, t, 0), o[a] + V(0, t, 0)], "edge", 0.1, 0.01, toward=n)
    m.box((0, 0.036, 0.0), (0.012, 0.008, 0.10), "steel", 0.002)
    return m


def launcher():
    """The rack for four: drainpipes strapped in a scaffold cradle. y = 0 on the roof, beside a gun at x = -0.36."""
    m = Model("rg_launcher", 55)
    m.node("Launcher")
    for z in (-0.275, 0.275):
        m.box((0, 0.05, z), (0.15, 0.11, 0.03), "grey", 0.005)
        m.box((0, -0.014, z), (0.17, 0.05, 0.07), "rubber", 0.01, edge="rubber", skip=("-y",))
    m.box((0, 0.106, 0), (0.17, 0.012, 0.60), "grey", 0.004)
    m.weld((-0.075, 0.10, 0.291), (0.075, 0.10, 0.291), (0, -1, 1), 0.006)
    for x in (-0.043, 0.043):
        for y in (0.153, 0.236):
            with m.at((x, y, 0)):
                m.lathe([(0.034, -0.29, "black"), (0.034, -0.31, "edge"), (0.041, -0.31, "edge"), (0.041, -0.295, "steel"), (0.041, 0.27, "yellow"),
                         (0.041, 0.31, "edge"), (0.036, 0.31, "black"), (0.036, 0.24, "black")], 12, "steel", crease=25)
                m.lathe([(0.033, 0.235, "red"), (0.028, 0.285, "red"), (0.015, 0.327, "brass"), (0.004, 0.345, "brass"), (0, 0.345)], 10, "red", crease=30)
                m.lathe([(0, -0.292), (0.034, -0.292)], 12, "black")
    for z in (-0.17, 0.17):                      # straps
        m.box((0, 0.1945, z), (0.176, 0.176, 0.03), "red", 0.02, edge="red")
        m.bolt((0, 0.2825, z), (0, 1, 0), 0.011)
    m.box((0, 0.285, 0), (0.06, 0.022, 0.16), "gun", 0.005)
    m.sweep([(0, 0.29, -0.07), (0.0, 0.30, -0.16), (0.06, 0.285, -0.27), (0.085, 0.17, -0.30), (0.075, 0.08, -0.285)], 0.006, "rubber", 6)
    m.box((0.092, 0.194, 0), (0.004, 0.055, 0.20), "white", 0, faces={"+x": "L:OOPS"}, fit=("+x",))
    m.box((-0.092, 0.194, 0), (0.004, 0.055, 0.20), "white", 0, faces={"-x": "L:OOPS"}, fit=("-x",))
    return m


def mine():
    """A dustbin lid, a brake drum and six prongs of studding. Base on y = 0, 0.62 m across."""
    m = Model("rg_mine", 66)
    m.span = 0.45
    m.node("Mine")
    with m.at((0, 0, 0), (-90, 0, 0)):
        m.lathe([(0.285, 0.0, "rubber"), (0.31, 0.012, "rubber"), (0.31, 0.04, "edge"), (0.295, 0.055, "yellow"), (0.20, 0.088, "yellow"),
                 (0.19, 0.088, "gun"), (0.17, 0.135, "edge"), (0.16, 0.142, "gun"), (0.075, 0.145, "gun"), (0, 0.145)], 24, "yellow", crease=24)
        m.lathe([(0.055, 0.143, "steel"), (0.055, 0.156, "edge"), (0.045, 0.16, "steel"), (0.045, 0.158, "steel"), (0, 0.158)], 12, "steel")
        m.lathe([(0.036, 0.156, "red"), (0.034, 0.176, "red"), (0.022, 0.192, "red"), (0, 0.197)], 12, "red", crease=60, mat="red")
    for i, p in enumerate(ring(6, 0.115)):
        m.bolt((p[0], 0.144, p[1]), (0, 1, 0), 0.016)
    for p in ring(6, 0.235, start=math.pi / 6):
        d = Vector((p[0], 0, p[1])).normalized()
        a = V(p[0], 0.07, p[1])
        m.tube(a, a + (d * 0.55 + V(0, 1, 0)) * 0.075, 0.010, "chrome", 6, ch=0.003)
        m.bolt(a, d * 0.4 + V(0, 1, 0), 0.02, "steel", h=0.014)
    for s in (-1, 1):                              # the lid's handles
        m.sweep([(s * 0.30, 0.03, -0.055), (s * 0.345, 0.035, -0.05), (s * 0.345, 0.035, 0.05), (s * 0.30, 0.03, 0.055)], 0.008, "steel", 6, cap=False)
    return m


def ram():
    """The ram plate, 1.7 m wide, front along +z, origin in the middle of the plate; brackets run back to z = -0.42.
    car_weapons.gd stretches it in x to the car's width."""
    m = Model("rg_ram", 77)
    m.span = 0.7
    m.node("Ram")
    w, lean = 0.85, -12
    # centre plate, leaning back at the top, and two swept wings
    with m.at((0, 0, 0.02), (lean, 0, 0)):
        m.box((0, 0, 0), (0.62, 0.40, 0.014), "grey", 0.005)
        m.box((0, 0.045, 0.012), (0.56, 0.115, 0.01), "yellow", 0.003, faces={"+z": "L:SORRY"}, fit=("+z",))
        m.bolts([(x, y, 0.007) for x in (-0.275, 0.275) for y in (-0.165, 0.165)], (0, 0, 1), 0.016)
    for s in (-1, 1):
        with m.at((s * 0.31, 0, 0.02), (0, s * 13, 0)):
            with m.at((0, 0, 0), (lean, 0, 0)):
                o = [(0, -0.20), (0.27, -0.20), (0.552, -0.13), (0.552, 0.12), (0.45, 0.20), (0, 0.20)]
                m.plate([(s * p[0], p[1]) for p in o], 0.014, "hazard", 0.005, back_cell="rust")
                m.bolts([(s * x, y, 0.007) for x, y in ((0.05, -0.165), (0.05, 0.165), (0.29, 0.165), (0.29, -0.15), (0.51, -0.10), (0.51, 0.10))], (0, 0, 1), 0.016)
    # rails: a scaffold tube along the top and a saw-toothed cutting edge of old keel plate below
    def on(x, y, z):        # a point on the bent face, z out from it
        a = abs(x)
        b = max(0.0, a - 0.31)
        return V(x, y, 0.02 + z + y * math.tan(math.radians(lean)) - b * math.tan(math.radians(13)))
    for y, r, c in ((0.205, 0.03, "yellow"), (-0.085, 0.024, "steel")):
        z = r + 0.004
        m.sweep([on(x, y, z) for x in (-w, -0.33, -0.29, 0.29, 0.33, w)], r, c, 10)
        for s in (-1, 1):
            m.bolt(on(s * 0.31, y, z + r - 0.004), (0, 0, 1), 0.017)
    for i in range(9):
        x = (i - 4) * 0.182
        p = on(x, -0.195, 0.0)
        yaw = 0 if abs(x) < 0.32 else math.copysign(13, x)
        with m.at(p, (0, yaw, 0)):
            a, b, t = V(-0.082, 0.045, 0.006), V(0.082, 0.045, 0.006), V(0, -0.03, 0.115)
            c, d = V(-0.082, -0.045, 0.0), V(0.082, -0.045, 0.0)
            f = m.rect("gun", 0.16, 0.12)
            m.face([a, b, t], [f(0, 1), f(1, 1), f(0.5, 0)], toward=(0, 1, 0.5))
            m.face([c, d, t], [f(0, 1), f(1, 1), f(0.5, 0)], toward=(0, -1, 0.2))
            m.face([a, b, d, c], [f(0, 1), f(1, 1), f(1, 0.6), f(0, 0.6)], toward=(0, 0, -1))
            m.face([a, c, t], [f(0, 1), f(0.3, 1), f(0.5, 0)], toward=(-1, 0, 0.3))
            m.face([b, d, t], [f(0, 1), f(0.3, 1), f(0.5, 0)], toward=(1, 0, 0.3))
            m.tube(t - V(0, 0, 0.022), t + V(0, 0, 0.012), 0.009, "edge", 5)
    # brackets into the car: box section, a big coil spring each, a cross tube
    for s in (-1, 1):
        x = s * 0.40
        m.box((x, 0.03, -0.215), (0.07, 0.09, 0.41), "primer", 0.007)
        m.box((x, 0.0, -0.045), (0.15, 0.24, 0.014), "steel", 0.004)
        m.spring((s * 0.56, 0.0, -0.33), (s * 0.56, 0.0, -0.05), 0.05, 0.011, 5, "yellow", per=9, segs=5)
        m.tube((s * 0.56, 0.0, -0.36), (s * 0.56, 0.0, -0.06), 0.022, "chrome", 8)
        m.box((s * 0.50, 0.0, -0.345), (0.26, 0.08, 0.03), "primer", 0.005)
        m.weld((x - 0.035, 0.078, -0.05), (x + 0.035, 0.078, -0.05), (0, 1, -1), 0.012)
    m.tube((-0.62, 0.03, -0.30), (0.62, 0.03, -0.30), 0.0242, "steel", 10)
    # tow eye
    m.sweep([(0.17 + p[0], -0.03 + p[1], 0.075) for p in ring(10, 0.036)], 0.011, "red", 6, closed=True)
    m.tube((0.17, -0.066, 0.0), (0.17, -0.066, 0.08), 0.012, "red", 6)
    return m


def skid(m, w, d):
    """The little pallet every pick-up stands on, with lamps on its corners."""
    for z in (-d / 2 + 0.05, d / 2 - 0.05):
        m.box((0, 0.04, z), (w, 0.08, 0.09), "wood", 0.008, edge="wood")
    m.box((0, 0.10, 0), (w, 0.04, d), "wood", 0.006, edge="wood")


def strip(m, w, d, y, col, h=0.035, t=0.02):
    """A glowing band all the way round."""
    for s in (-1, 1):
        m.box((0, y, s * d / 2), (w + t, h, t), "white", 0.0, mat=col)
        m.box((s * w / 2, y, 0), (t, h, d - t), "white", 0.0, mat=col)


def pickup_ammo():
    """Low, wide and amber, with three huge brass rounds standing out of it."""
    m = Model("rg_pickup_ammo", 88)
    m.span = 0.8
    m.node("Pickup")
    skid(m, 0.92, 0.56)
    m.box((0, 0.31, 0), (0.86, 0.38, 0.50), "yellow", 0.012, faces={"+z": "yellow"})
    for s in (-1, 1):
        m.box((0, 0.35, s * 0.252), (0.72, 0.15, 0.012), "yellow", 0.004, faces={"+z" if s > 0 else "-z": "L:AMMO"}, fit=("+z", "-z"))
        for x in (-0.405, 0.405):
            m.box((x, 0.31, s * 0.232), (0.07, 0.40, 0.055), "gun", 0.008)
        m.sweep([(s * 0.43, 0.38, -0.09), (s * 0.485, 0.37, -0.08), (s * 0.485, 0.37, 0.08), (s * 0.43, 0.38, 0.09)], 0.012, "steel", 6, cap=False)
    strip(m, 0.86, 0.50, 0.185, "amber")
    m.box((0, 0.503, 0), (0.80, 0.02, 0.44), "black", 0)
    for s in (-1, 1):
        m.box((0, 0.515, s * 0.236), (0.88, 0.035, 0.045), "yellow", 0.008)
        m.box((s * 0.418, 0.515, 0), (0.045, 0.035, 0.43), "yellow", 0.008)
    for x, z, h in ((-0.25, 0.0, 0.0), (0.0, 0.02, 0.05), (0.25, 0.0, 0.0)):
        with m.at((x, 0.42 + h, z), (-90, 0, 0)):
            m.lathe([(0.098, 0.0, "brass"), (0.098, 0.31, "brass"), (0.092, 0.33, "brass"), (0.076, 0.365, "brass"), (0.076, 0.40, "edge"),
                     (0.07, 0.402, "steel"), (0.066, 0.46, "steel"), (0.045, 0.545, "steel"), (0.014, 0.60, "steel"), (0, 0.605)], 16, "brass", crease=32)
    return m


def spanner_outline(L, w, r):
    """A double open-ended spanner, upright, middle at the origin."""
    o = []
    y = L / 2 - r
    for i in range(17):                               # head from the lower right round to the lower left, mouth at the top
        a = math.radians(-58 + 296 * i / 16)
        if 62 < math.degrees(a) < 118:
            continue
        o.append((math.cos(a) * r, y + math.sin(a) * r))
    right = [p for p in o if p[0] > 0]
    left = [p for p in o if p[0] <= 0]
    mouth = [(r * 0.42, y + r * 0.10), (r * 0.18, y - r * 0.20), (-r * 0.18, y - r * 0.20), (-r * 0.42, y + r * 0.10)]
    top = [(w / 2, y - r * 1.05)] + right + mouth + left + [(-w / 2, y - r * 1.05)]
    return top + [(-p[0], -p[1]) for p in top]


def pickup_repair():
    """A green tool box with a spanner as tall as a child standing in it."""
    m = Model("rg_pickup_repair", 99)
    m.span = 0.8
    m.node("Pickup")
    skid(m, 0.80, 0.56)
    m.box((0, 0.27, 0), (0.74, 0.30, 0.46), "green", 0.014)
    strip(m, 0.74, 0.46, 0.165, "green")
    # sloping lid
    with m.at((0, 0.42, 0), (0, 90, 0)):
        m.plate([(-0.23, 0.0), (0.23, 0.0), (0.10, 0.12), (-0.10, 0.12)], 0.74, "green", 0.010, wall="green")
    for s in (-1, 1):
        m.box((0, 0.30, s * 0.232), (0.64, 0.135, 0.012), "green", 0.004, faces={"+z" if s > 0 else "-z": "L:REPAIR"}, fit=("+z", "-z"))
        m.box((s * 0.22, 0.415, 0.232), (0.05, 0.075, 0.018), "chrome", 0.005)
        m.box((s * 0.22, 0.415, -0.232), (0.05, 0.075, 0.018), "chrome", 0.005)
        for z in (-0.19, 0.19):
            m.box((s * 0.352, 0.27, z), (0.05, 0.31, 0.10), "gun", 0.008)
    m.box((0, 0.545, 0), (0.24, 0.03, 0.14), "gun", 0.006)
    with m.at((0, 0.86, 0), (0, 0, -14)):
        m.plate(spanner_outline(0.84, 0.10, 0.145), 0.055, "white", 0.012, edge="chrome", wall="chrome")
        for s in (-1, 1):
            m.box((0, 0, s * 0.0275), (0.045, 0.36, 0.008), "white", 0, mat="green")
    return m


def pickup_nos():
    """A tall blue bottle in a scaffold cage."""
    m = Model("rg_pickup_nos", 111)
    m.span = 0.8
    m.node("Pickup")
    skid(m, 0.56, 0.56)
    m.box((0, 0.15, 0), (0.50, 0.06, 0.50), "tread", 0.008)
    with m.at((0, 0.17, 0), (-90, 0, 0)):
        m.lathe([(0.15, 0, "blue"), (0.168, 0.025, "blue"), (0.168, 0.30, "blue"), (0.168, 0.62, "blue"), (0.158, 0.70, "blue"), (0.125, 0.76, "blue"),
                 (0.075, 0.795, "blue"), (0.05, 0.81, "chrome"), (0.05, 0.86, "edge"), (0.03, 0.865, "brass"), (0.03, 0.93, "brass"), (0, 0.93)], 22, "blue", crease=34)
        # the label, twice round
        f = m.rect("L:N2O", 1, 1)
        for h in (0, 1):
            for k in range(9):
                a0, a1 = [math.radians(-90 + 180 * h - 78 + 156 * (k + j) / 9) for j in (0, 1)]
                p, q = V(math.cos(a0), math.sin(a0), 0), V(math.cos(a1), math.sin(a1), 0)
                z = V(0, 0, 1)
                m.face([p * 0.1705 + z * 0.375, q * 0.1705 + z * 0.375, q * 0.1705 + z * 0.555, p * 0.1705 + z * 0.555],
                       [f(k / 9, 0), f((k + 1) / 9, 0), f((k + 1) / 9, 1), f(k / 9, 1)], normals=[p, q, q, p])
        for z in (0.32, 0.605):
            m.lathe([(0.169, z, "blue"), (0.176, z, "blue"), (0.176, z + 0.03, "blue"), (0.169, z + 0.03)], 22, "blue", crease=20, mat="blue")
    m.tube((0, 1.06, 0), (0.10, 1.06, 0), 0.02, "brass", 8)
    m.sweep([(p[0], 1.115, p[1]) for p in ring(12, 0.062)], 0.011, "red", 6, closed=True)
    m.tube((-0.06, 1.115, 0), (0.06, 1.115, 0), 0.008, "red", 5, cap=False)
    m.tube((0, 1.06, 0), (0, 1.125, 0), 0.012, "brass", 6)
    for x in (-0.215, 0.215):
        for z in (-0.215, 0.215):
            m.tube((x, 0.17, z), (x, 0.80, z), 0.0242, "steel", 8)
            m.tube((x, 0.79, z), (x, 0.825, z), 0.028, "yellow", 8)
    for y in (0.36, 0.74):
        for s in (-1, 1):
            m.tube((-0.25, y, s * 0.215), (0.25, y, s * 0.215), 0.0242 if y > 0.5 else 0.018, "steel", 8)
            m.tube((s * 0.215, y - 0.045, -0.25), (s * 0.215, y - 0.045, 0.25), 0.0242 if y > 0.5 else 0.018, "steel", 8)
    strip(m, 0.50, 0.50, 0.15, "blue", 0.03)
    return m


def tyre(m, x, y, z, r=0.33, h=0.19, top=False):
    """The outside of a tyre in a stack (the inside is never seen)."""
    with m.at((x, y, z), (-90, 0, 0)):
        m.lathe([(r * 0.86, 0.0, "rubber"), (r, h * 0.24, "rubber"), (r, h * 0.76, "rubber"), (r * 0.86, h)], 11, "rubber", crease=60, start=m.rnd.random())
        if top:                         # looked down into through the gap under the boards
            m.lathe([(r * 0.86, h - 0.004), (0, h - 0.004)], 11, "black")


def wbeam(m, y, z, s, L, seg, cells):
    """A crash rail: the usual folded section, pressed out of dockyard plate, facing s * z."""
    sec = [(-0.155, 0.0), (-0.125, 0.0), (-0.085, 0.07), (-0.045, 0.07), (0.0, 0.012), (0.045, 0.07), (0.085, 0.07), (0.125, 0.0), (0.155, 0.0)]
    for i in range(seg):
        x0, x1 = -L / 2 + L * i / seg, -L / 2 + L * (i + 1) / seg
        f = m.rect(cells[i % len(cells)], L / seg, 0.36)
        for k in range(len(sec) - 1):
            (a, p), (b, q) = sec[k], sec[k + 1]
            n = Vector((0, -(q - p), b - a)).normalized()
            n.z *= s
            va, vb = k / (len(sec) - 1), (k + 1) / (len(sec) - 1)
            pts = [(x0, y + a, z + s * p), (x1, y + a, z + s * p), (x1, y + b, z + s * q), (x0, y + b, z + s * q)]
            for d, o in ((n, V(0, 0, 0)), (-n, n * -0.0008)):      # both sides: the back shows at the end of a wall
                m.face([Vector(p) + o for p in pts], [f(0, va), f(1, va), f(1, vb), f(0, vb)], toward=d)
    for x in (-L / 2 + 0.06, 0.0, L / 2 - 0.06):
        m.bolts([(x, y, z + s * 0.012)], (0, 0, s), 0.022)


def barrier():
    """Arena wall, 3.0 m long (x), 0.62 m thick, 1.0 m high: tyres between crash rails. Ends butt together."""
    m = Model("rg_barrier", 122)
    m.span = 0.9
    m.node("Barrier")
    for x in (-1.245, -0.747, -0.249, 0.249, 0.747, 1.245):
        for k in range(4):
            tyre(m, x + m.rnd.uniform(-0.012, 0.012), 0.205 * k, m.rnd.uniform(-0.01, 0.01), 0.235, 0.205, k == 3)
    for s in (-1, 1):
        wbeam(m, 0.30, s * 0.236, s, 3.0, 3, ["rust", "grey", "rust"])
        wbeam(m, 0.68, s * 0.236, s, 3.0, 3, ["hazard", "yellow", "hazard"])
        for x in (-1.32, -0.5, 0.5, 1.32):
            m.box((x, 0.43, s * 0.185), (0.09, 0.86, 0.075), "rust", 0.006, skip=("-y",))
    for i in range(3):
        m.box((-1.0 + i, 0.885, 0), (0.992, 0.05, 0.56), "wood", 0.008, edge="wood")
    for s in (-1, 1):
        m.tube((-1.5, 0.935, s * 0.20), (1.5, 0.935, s * 0.20), 0.0265, "yellow", 8)
        for x in (-1.0, 1.0):
            m.box((x, 0.925, s * 0.20), (0.08, 0.05, 0.09), "gun", 0.006)
    return m


RAMP_W, RAMP_L, RAMP_H = 3.4, 5.2, 1.15


def ramp():
    """Arena ramp: drive up from -z to the lip at +z. 3.4 m wide, 5.2 m long, 1.15 m high (12.5 degrees)."""
    m = Model("rg_ramp", 133)
    m.span = 1.3
    m.node("Ramp")
    W, L, H = RAMP_W, RAMP_L, RAMP_H
    z0, z1 = -L / 2, L / 2
    def top(z):
        return H * (z - z0) / L
    slope = V(0, L, -H).normalized()
    nz, nx = 4, 3
    for i in range(nz):                      # tread plates, the outer ones edged in yellow and black
        for j in range(nx):
            za, zb = z0 + L * i / nz, z0 + L * (i + 1) / nz
            xa, xb = -W / 2 + 0.2 + (W - 0.4) * j / nx, -W / 2 + 0.2 + (W - 0.4) * (j + 1) / nx
            m.quad([(xb, top(za), za), (xa, top(za), za), (xa, top(zb), zb), (xb, top(zb), zb)], "tread", 1.0, 1.3, toward=slope)
        for s in (-1, 1):
            for k in range(2):
                za, zb = z0 + L * (i + k / 2) / nz, z0 + L * (i + (k + 1) / 2) / nz
                a, b = s * (W / 2 - 0.2), s * W / 2
                f = m.rect("hazard", 0.4, 1.3)
                m.face([(a, top(za), za), (b, top(za), za), (b, top(zb), zb), (a, top(zb), zb)], [f(0, 0), f(1, 0), f(1, 1), f(0, 1)], toward=slope)
    for i in range(1, nz):                   # weld seams across, flush enough to drive on
        z = z0 + L * i / nz
        m.weld((-W / 2 + 0.2, top(z), z), (W / 2 - 0.2, top(z), z), slope, 0.014)
    for s in (-1, 1):
        x = s * W / 2
        # side sheets under a rolled edge, set in behind the frame
        for i in range(nz):
            za, zb = z0 + L * i / nz, z0 + L * (i + 1) / nz
            c = ("rust", "grey", "rust", "primer")[i]
            f = m.rect(c, 1.3, 1.15)
            q = [(x - s * 0.05, 0, za), (x - s * 0.05, 0, zb), (x - s * 0.05, top(zb) - 0.01, zb), (x - s * 0.05, max(0, top(za) - 0.01), za)]
            m.face(q, [f(0, 0), f(1, 0), f(1, top(zb) / H), f(0, top(za) / H)], toward=(s, 0, 0))
        m.tube((x - s * 0.028, top(z0 + 0.12) - 0.03, z0 + 0.12), (x - s * 0.028, H - 0.03, z1 - 0.02), 0.03, "yellow", 8)
        m.tube((x - s * 0.028, 0.03, z0 + 0.35), (x - s * 0.028, 0.03, z1 - 0.02), 0.03, "steel", 8)
        for i in range(1, nz + 1):
            z = z0 + L * i / nz - (0.03 if i == nz else 0)
            m.tube((x - s * 0.028, 0.03, z), (x - s * 0.028, top(z) - 0.03, z), 0.026, "steel", 8, cap=False)
            zp = z0 + L * (i - 1) / nz
            if i > 1:
                m.tube((x - s * 0.028, 0.03, z), (x - s * 0.028, top(zp) - 0.03, zp), 0.02, "steel", 6, cap=False)
    # the back: scaffold boards with a sign, closed so nothing drives in underneath
    for i in range(3):
        x = -W / 3 + i * W / 3
        m.box((x, (H - 0.09) / 2, z1 - 0.045), (W / 3 - 0.012, H - 0.09, 0.05), "wood", 0.006, edge="wood", skip=("-y", "-z"))
    m.box((0, 0.62, z1 - 0.012), (1.5, 0.26, 0.016), "white", 0.004, faces={"+z": "L:KEEP BACK"}, fit=("+z",))
    for s in (-1, 1):
        m.box((s * 1.18, 0.62, z1 - 0.012), (0.62, 0.62, 0.016), "hazard", 0.004)
    m.tube((-W / 2, H - 0.045, z1 - 0.045), (W / 2, H - 0.045, z1 - 0.045), 0.045, "yellow", 10)
    m.tube((-W / 2, 0.035, z1 - 0.03), (W / 2, 0.035, z1 - 0.03), 0.03, "steel", 8)
    return m


# name -> (maker, occlusion reach in metres, ground height or None, preview direction (x, y, z), ground in the preview)
ALL = {
    "rg_gun_1": (gun_1, 0.16, -0.02, (0.9, 0.55, 0.8)),
    "rg_gun_2": (gun_2, 0.16, -0.02, (0.9, 0.55, 0.8)),
    "rg_gun_3": (gun_3, 0.16, -0.02, (0.9, 0.55, 0.8)),
    "rg_rocket": (rocket, 0.10, None, (0.9, 0.45, 0.6)),
    "rg_launcher": (launcher, 0.14, -0.02, (0.9, 0.55, 0.8)),
    "rg_mine": (mine, 0.16, 0.0, (0.5, 0.75, 1.0)),
    "rg_ram": (ram, 0.22, None, (0.55, 0.35, 1.0)),
    "rg_pickup_ammo": (pickup_ammo, 0.35, 0.0, (0.5, 0.4, 1.0)),
    "rg_pickup_repair": (pickup_repair, 0.35, 0.0, (0.5, 0.4, 1.0)),
    "rg_pickup_nos": (pickup_nos, 0.30, 0.0, (0.5, 0.4, 1.0)),
    "rg_barrier": (barrier, 0.45, 0.0, (0.5, 0.45, 1.0)),
    "rg_ramp": (ramp, 0.6, 0.0, (0.9, 0.5, -0.8)),
}


def shoot(path, lo, hi, d, res=(1100, 760), zoom=1.0):
    import char_render as RND
    RND.setup_scene(res=res)
    g = bpy.data.objects.get("_pv_ground")
    if g:
        g.location.z = lo[1] - 0.002
    mid = [(a + b) / 2 for a, b in zip(lo, hi)]
    size = math.dist(lo, hi)
    RND.shoot(path, (mid[0], -mid[2], mid[1]), (d[0], -d[2], d[1]), size * 1.75 / zoom, lens=60)


def preview(name, m, d):
    import char_render as RND
    lo, hi = m.bounds()
    path = os.path.join(R.PREVIEWS, name + ".png")
    parts = []
    for i, dd in enumerate((d, (-d[0], d[1], -d[2]))):
        R.wipe()
        R.load_glb(os.path.join(R.MODELS, name + ".glb"))
        p = path[:-4] + "_%d.png" % i
        shoot(p, lo, hi, dd, zoom=0.93)
        parts.append(p)
    R.wipe()
    RND.tile(parts, path, 2)


def scene_on_car():
    """All of it fitted to a car, from the chase camera's side, and the arena props together."""
    M = lambda n: os.path.join(R.MODELS, n + ".glb")
    for n, (gun, style, roof, hw, nose) in enumerate(((1, "hatch", 1.42, 0.87, 2.24), (2, "golf", 1.47, 0.895, 2.16), (3, "gt", 1.27, 0.975, 2.41))):
        R.wipe()
        z = {"hatch": -0.69, "golf": -0.695, "gt": -0.575}[style]
        for o in R.load_glb(M("car_" + style)):
            if o.type == "MESH" and ("_lod" in o.name):
                o.hide_render = True
        R.load_glb(M("rg_gun_%d" % gun), (0, roof, z))
        R.load_glb(M("rg_launcher"), (-0.36, roof, z))
        R.load_glb(M("rg_ram"), (0, 0.48, nose + 0.06), scale=(hw / 0.9, 1, 1))
        R.load_glb(M("rg_mine"), (1.7, 0, 1.6))
        R.load_glb(M("rg_rocket"), (-0.36, roof + 0.7, z + 1.6))
        shoot(os.path.join(R.PREVIEWS, "rg_on_car_%d.png" % gun), (-1, 0, -2.2), (1, 1.9, 2.6), [(0.9, 0.35, 1.0), (-0.8, 0.45, 1.0), (0.7, 0.5, -1.0)][n], (1400, 800), 1.25)
    R.wipe()
    for i, n in enumerate(("rg_pickup_ammo", "rg_pickup_repair", "rg_pickup_nos")):
        R.load_glb(M(n), (-2.2 + 2.2 * i, 0, 2.0), 20)
    for i in range(3):
        R.load_glb(M("rg_barrier"), (-3.0 + 3.0 * i, 0, -3.0))
    R.load_glb(M("rg_ramp"), (6.2, 0, -0.5), 200)
    shoot(os.path.join(R.PREVIEWS, "rg_arena.png"), (-5, 0, -3), (8, 2, 3), (-0.15, 0.32, 1.0), (1500, 700), 1.5)
    R.wipe()


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    R.log_to(os.path.join(HERE, "rg_build.log"))
    try:
        only = [a for a in args if a.startswith("rg_")]
        R.wipe()
        if "tex" in args:
            import rg_tex
            rg_tex.build()
        for name, (make, dist, ground, d) in ALL.items():
            if only and name not in only:
                continue
            m = make()
            m.bake(dist, ground=ground)
            m.write()
            if "nopreview" not in args:
                preview(name, m, d)
        if "scene" in args:
            scene_on_car()
            log("scenes rendered")
    except Exception:
        log(traceback.format_exc())
    log("DONE")
