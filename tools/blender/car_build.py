# Medway Drive car bodies, batch 1: hatch, civic, fiesta, golf, wedge, gt (docs/CAR_BODIES.md).
#
# Run headless (the Store launcher detaches, so everything goes to tools/blender/car_build.log, ending "DONE"):
#   blender-launcher.exe --background --python <abs>/tools/blender/car_build.py [-- key ... [quick] [sheet]]
# No keys: all six. "quick": no AO bake, no export (previews only, for shaping). "sheet": only rebuild the
# contact sheet previews/car_batch1.png from the last renders.
#
# Writes assets/models/car_<key>.glb (LOD0, separate nodes), car_<key>_lod1.glb, car_<key>_lod2.glb,
# assets/textures/car/car_<key>_ao.png and tools/blender/previews/car_<key>.png.
#
# The shapes are the game's own invented cars (the hard points come from scripts/car_model.gd STYLES through
# car_common.Game); the Gemini sheets in docs/gemini/cars were used for stance and level of detail only, and
# every lamp, grille, window line and wheel here is deliberately a different design from the sheet's.
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_common as C
import char_render as RND
from car_common import log

KEYS = ["hatch", "civic", "fiesta", "golf", "wedge", "gt"]


# ============================================================================================ lamps and trim

def cluster(car, view, top, bot, split, n=6, m=2, bezel="trim_black", proud=0.012, bw=0.07):
    """A lamp cluster in a raised rim. split(u, v) -> "head" | "tail" | "ind" | "rev" picks each cell's lamp."""
    names = {"head": ("Lights_Head", "light_head"), "tail": ("Lights_Tail", "light_tail"),
             "ind": ("Lights_Indicator", "light_ind"), "rev": ("Lights_Reverse", "light_rev")}
    first = names[split(0.5, 0.5)]
    car.patch(first[0], first[1], view, top, bot, n=n, m=m, off=0.003, bezel=(bezel, bw, proud) if bezel else None,
              cell=lambda u, v: names[split(u, v)])


def slats(car, view, cx, cy, w, h, count, mat="trim_black", bar="trim_black", n=6, off=0.004):
    """A grille: a dark field with raised horizontal bars."""
    car.patch("Body", mat, view, [(cx - w / 2, cy + h / 2), (cx + w / 2, cy + h / 2)], [(cx - w / 2, cy - h / 2), (cx + w / 2, cy - h / 2)],
              n=n, m=1, off=off, both=False, wall=True)
    if car.lod == 0:
        for k in range(count):
            y = cy - h / 2 + h * (k + 0.5) / count
            car.patch("Body", bar, view, [(cx - w / 2 + 0.01, y + h / count * 0.22), (cx + w / 2 - 0.01, y + h / count * 0.22)],
                      [(cx - w / 2 + 0.01, y - h / count * 0.22), (cx + w / 2 - 0.01, y - h / count * 0.22)], n=n, m=1, off=off + 0.007,
                      both=False, wall=True)


# ============================================================================================ the six cars

def spec_hatch():
    return dict(
        key="hatch", wheel="Wheel_Steel", colour=(0.42, 0.02, 0.03),
        top=[(1.975, 0.42), (1.96, 0.575, 0.02), (1.92, 0.76, 0.06), (0.94, 0.93, 0.12), (0.15, 1.405, 0.25),
             (-0.65, 1.44, 0.5), (-1.43, 1.42, 0.2), (-1.80, 0.975, 0.10), (-1.93, 0.80, 0.05), (-1.95, 0.625, 0.02), (-1.965, 0.50)],
        bot=[(1.975, 0.42), (1.965, 0.27, 0.035), (1.84, 0.20, 0.06), (-1.80, 0.20, 0.06), (-1.955, 0.29, 0.035), (-1.965, 0.50)],
        belt=[(2.0, 0.74), (1.6, 0.80), (1.0, 0.83), (0.8, 0.86), (-1.3, 0.90), (-1.75, 0.93), (-2.0, 0.86)],
        crown=[(2.0, 0.02), (1.0, 0.035), (0.1, 0.05), (-1.4, 0.05), (-1.8, 0.03), (-2.0, 0.02)],
        tumble=0.31, taper_f=(1.35, 0.22, 3.0), taper_r=(-1.3, 0.14, 3.0),
        bow=[(2.0, 0.06), (1.7, 0.05), (1.0, 0.06), (0.2, 0.05), (-0.6, 0.0), (-1.4, -0.03), (-1.8, -0.05), (-2.0, -0.05)],
        bump_f=0.55, bump_r=0.60, cowl=0.94, hdr_f=0.15, hdr_r=-1.43, rear_base=-1.80, bon_f=1.895, under=(1.84, -1.80),
        sg_rear=-1.32)


def details_hatch(car):
    # upright rounded lamps with the indicator in the outer end, a slim slot between, a wide low intake
    cluster(car, "front", [(0.33, 0.735), (0.5, 0.74), (0.64, 0.72)], [(0.34, 0.615), (0.5, 0.61), (0.63, 0.625)],
            lambda u, v: "ind" if u > 0.74 else "head")
    slats(car, "front", 0.0, 0.675, 0.58, 0.05, 2)
    slats(car, "front", 0.0, 0.335, 0.95, 0.09, 3)
    # tall lamps up the back pillars, either side of the glass
    cluster(car, "rear", [(0.60, 1.22), (0.675, 1.20)], [(0.665, 0.86), (0.75, 0.86)],
            lambda u, v: "tail" if v > 0.45 else ("ind" if v > 0.22 else "rev"), n=1, m=6, bw=0.12)
    car.side_strip("trim_black", 0.50, 0.045, -0.86, 0.86)
    car.plates(0.485, 0.72)
    car.mirrors("trim_black")
    car.handles("trim_black")
    car.wipers()
    car.exhaust()
    car.interior()


def round_lamp(car, view, cx, cy, r, kind, bezel="chrome", n=6):
    a = np.linspace(math.pi, 0, 9)
    top = [(cx + r * math.cos(t), cy + r * math.sin(t)) for t in a]
    bot = [(cx + r * math.cos(t), cy - r * math.sin(t)) for t in a]
    cluster(car, view, top, bot, lambda u, v: kind, n=n, m=2, bezel=bezel, bw=0.1, proud=0.014)


def spec_civic():
    return dict(
        key="civic", wheel="Wheel_Multi", colour=(0.80, 0.81, 0.83),
        top=[(2.26, 0.40), (2.245, 0.54, 0.02), (2.19, 0.70, 0.06), (1.08, 0.895, 0.12), (0.08, 1.385, 0.28),
             (-0.5, 1.42, 0.5), (-1.05, 1.39, 0.3), (-2.02, 0.99, 0.08), (-2.185, 0.965, 0.03), (-2.205, 0.68, 0.02), (-2.225, 0.50)],
        bot=[(2.26, 0.40), (2.25, 0.24, 0.03), (2.10, 0.18, 0.06), (-2.05, 0.19, 0.06), (-2.215, 0.30, 0.03), (-2.225, 0.50)],
        belt=[(2.3, 0.68), (1.8, 0.76), (1.1, 0.81), (0.6, 0.84), (-1.4, 0.92), (-2.0, 0.95), (-2.3, 0.90)],
        crown=[(2.3, 0.02), (1.1, 0.035), (0.1, 0.05), (-1.0, 0.05), (-2.0, 0.025), (-2.3, 0.02)],
        tumble=0.36, taper_f=(1.45, 0.24, 3.0), taper_r=(-1.4, 0.16, 3.0),
        bow=[(2.3, 0.06), (1.9, 0.05), (1.1, 0.07), (0.1, 0.05), (-0.6, 0.0), (-1.1, -0.03), (-2.0, -0.05), (-2.3, -0.05)],
        bump_f=0.54, bump_r=0.68, cowl=1.08, hdr_f=0.08, hdr_r=-1.05, rear_base=-2.02, bon_f=2.165, under=(2.10, -2.05),
        sg_rear=-1.80, skirt_mat="trim_black")


def details_civic(car):
    # slim lamps joined by a black bar across the nose; a wide low intake with corner pods
    cluster(car, "front", [(0.30, 0.69), (0.55, 0.70), (0.70, 0.685)], [(0.30, 0.635), (0.55, 0.628), (0.69, 0.632)],
            lambda u, v: "ind" if u > 0.8 else "head", bw=0.05)
    car.rect("Body", "trim_black", "front", 0.0, 0.662, 0.60, 0.05, n=6, m=1, off=0.006, both=False, wall=True)
    car.patch("Body", "trim_black", "front", [(-0.46, 0.37), (0.46, 0.37)], [(-0.38, 0.25), (0.38, 0.25)], n=6, m=1, off=0.005,
              both=False, wall=True)
    car.rect("Body", "trim_black", "front", 0.62, 0.31, 0.14, 0.07, n=2, m=1, off=0.005, wall=True)
    # one light bar right across the tail, a lip on the edge of the hatch
    cluster(car, "rear", [(0.02, 0.905), (0.40, 0.905), (0.72, 0.895)], [(0.02, 0.845), (0.40, 0.845), (0.715, 0.84)],
            lambda u, v: "rev" if u < 0.1 else ("ind" if u > 0.82 else "tail"), n=8, m=1, bw=0.03)
    if car.lod == 0:
        zl = car.zones["rb"] - 0.14
        car.part("Boot").box((0, float(car.hi(zl)) + 0.02, zl + float(car.bow(zl)) * 0.5), (1.24, 0.03, 0.12), "paint")
    car.plates(0.46, 0.76)
    car.mirrors("paint")
    car.handles("paint")
    car.wipers()
    car.exhaust(r=0.036)
    car.interior()


def spec_fiesta():
    return dict(
        key="fiesta", wheel="Wheel_Alloy5", colour=(0.08, 0.42, 0.43),
        top=[(1.965, 0.44), (1.95, 0.60, 0.02), (1.90, 0.80, 0.07), (0.95, 0.95, 0.12), (0.13, 1.44, 0.3),
             (-0.6, 1.48, 0.5), (-1.42, 1.45, 0.22), (-1.79, 1.00, 0.1), (-1.92, 0.84, 0.05), (-1.94, 0.65, 0.02), (-1.96, 0.52)],
        bot=[(1.965, 0.44), (1.955, 0.27, 0.035), (1.83, 0.20, 0.06), (-1.80, 0.20, 0.06), (-1.95, 0.30, 0.035), (-1.96, 0.52)],
        belt=[(2.0, 0.76), (1.6, 0.82), (1.0, 0.87), (0.7, 0.89), (-1.3, 0.97), (-1.8, 0.99), (-2.0, 0.90)],
        crown=[(2.0, 0.02), (1.0, 0.035), (0.1, 0.05), (-1.4, 0.05), (-1.8, 0.03), (-2.0, 0.02)],
        tumble=0.30, taper_f=(1.3, 0.26, 2.6), taper_r=(-1.3, 0.16, 3.0),
        bow=[(2.0, 0.07), (1.7, 0.06), (1.0, 0.06), (0.2, 0.05), (-0.6, 0.0), (-1.4, -0.03), (-1.8, -0.05), (-2.0, -0.05)],
        bump_f=0.595, bump_r=0.645, cowl=0.95, hdr_f=0.13, hdr_r=-1.42, rear_base=-1.79, bon_f=1.875, under=(1.83, -1.80),
        sg_rear=-1.295, pillar_mat="paint")


def details_fiesta(car):
    # lamps that start on the nose and sweep back along the top of the wing; no upper grille, a low mouth
    cluster(car, "front", [(0.36, 0.79), (0.52, 0.795), (0.63, 0.78)], [(0.38, 0.675), (0.52, 0.67), (0.615, 0.68)],
            lambda u, v: "head", bw=0.06)
    cluster(car, "top", [(0.47, 1.895), (0.55, 1.895), (0.635, 1.875)], [(0.585, 1.60), (0.615, 1.58), (0.65, 1.60)],
            lambda u, v: "ind", n=2, m=5, bw=0.1, proud=0.008)
    car.rect("Body", "trim_black", "front", 0.0, 0.70, 0.46, 0.022, n=4, m=1, off=0.004, both=False)
    car.patch("Body", "trim_black", "front", [(-0.52, 0.40), (0.52, 0.40)], [(-0.40, 0.27), (0.40, 0.27)], n=6, m=1, off=0.005,
              both=False, wall=True)
    if car.lod == 0:
        car.rect("Body", "paint", "front", 0.0, 0.335, 0.86, 0.022, n=6, m=1, off=0.014, both=False, wall=True)
    # wedge-shaped clusters low on the corners of the tail
    cluster(car, "rear", [(0.48, 0.985), (0.73, 0.99)], [(0.63, 0.80), (0.745, 0.80)],
            lambda u, v: "tail" if v < 0.5 else ("ind" if v < 0.78 else "rev"), n=2, m=4, bw=0.07)
    car.plates(0.50, 0.75)
    car.mirrors("paint")
    car.handles("paint")
    car.wipers()
    car.exhaust()
    car.interior()


def spec_golf():
    return dict(
        key="golf", wheel="Wheel_Steel", colour=(0.30, 0.38, 0.32),
        top=[(2.125, 0.44), (2.115, 0.56, 0.015), (2.10, 0.80, 0.03), (1.0, 0.93, 0.05), (0.22, 1.445, 0.10),
             (-0.7, 1.49, 0.5), (-1.60, 1.46, 0.08), (-1.93, 1.00, 0.05), (-2.065, 0.90, 0.03), (-2.08, 0.61, 0.015), (-2.09, 0.48)],
        bot=[(2.125, 0.44), (2.115, 0.30, 0.02), (1.98, 0.22, 0.04), (-1.95, 0.22, 0.04), (-2.08, 0.32, 0.02), (-2.09, 0.48)],
        belt=[(2.2, 0.80), (1.0, 0.86), (-1.9, 0.90), (-2.2, 0.88)], wingdrop=0.02,
        crown=[(2.2, 0.015), (1.0, 0.02), (0.2, 0.035), (-1.6, 0.035), (-1.95, 0.02), (-2.2, 0.015)], pc=2.8,
        ins=[0.03, 0.012, 0.004, 0.0, 0.004, 0.02], rk=0.012,
        tumble=0.22, taper_f=(1.75, 0.09, 2.2), taper_r=(-1.75, 0.07, 2.2),
        bow=[(2.2, 0.035), (1.0, 0.035), (0.2, 0.03), (-0.6, 0.0), (-1.6, -0.02), (-2.2, -0.03)],
        bump_f=0.555, bump_r=0.605, cowl=1.0, hdr_f=0.22, hdr_r=-1.60, rear_base=-1.93, bon_f=2.07, under=(1.98, -1.95),
        sg_rear=-1.36, bumper_mat="trim_black", pillar_mat="paint", sail=0.09)


def details_golf(car):
    # a black panel right across an upright nose with two round lamps a side and bright bars between
    car.rect("Body", "trim_black", "front", 0.0, 0.685, 1.56, 0.19, n=10, m=1, off=0.004, both=False, wall=True)
    round_lamp(car, "front", 0.64, 0.685, 0.078, "head")
    round_lamp(car, "front", 0.46, 0.685, 0.062, "head")
    if car.lod == 0:
        for k in range(3):
            car.rect("Body", "chrome", "front", 0.0, 0.635 + 0.05 * k, 0.70, 0.012, n=4, m=1, off=0.011, both=False)
    cluster(car, "front", [(0.52, 0.525), (0.70, 0.525)], [(0.52, 0.485), (0.70, 0.485)], lambda u, v: "ind", n=2, m=1, bezel=None)
    # narrow upright stacks on the corners of the tail
    cluster(car, "rear", [(0.67, 0.895), (0.81, 0.895)], [(0.67, 0.655), (0.81, 0.655)],
            lambda u, v: "ind" if v < 0.3 else ("tail" if v < 0.8 else "rev"), n=1, m=5, bw=0.12)
    car.side_strip("trim_black", 0.52, 0.05, -0.90, 0.90)
    car.plates(0.49, 0.77)
    car.mirrors("trim_black")
    car.handles("chrome")
    car.wipers()
    car.exhaust(r=0.026)
    car.interior()
    if car.lod == 0:   # a whip aerial on the front wing
        car.part("Body").cyl((0.74, 0.86, 1.05), (0.80, 1.55, 0.85), 0.004, 4, "trim_black")


def spec_wedge():
    return dict(
        key="wedge", wheel="Wheel_Dish", colour=(0.78, 0.20, 0.06),
        top=[(2.40, 0.35), (2.385, 0.425, 0.012), (2.30, 0.52, 0.03), (0.70, 0.745, 0.10), (-0.29, 1.13, 0.12),
             (-0.66, 1.16, 0.3), (-1.04, 1.13, 0.12), (-1.75, 0.86, 0.1), (-2.25, 0.84, 0.04), (-2.325, 0.61, 0.02), (-2.345, 0.45)],
        bot=[(2.40, 0.35), (2.385, 0.20, 0.02), (2.2, 0.17, 0.05), (-2.15, 0.17, 0.05), (-2.33, 0.27, 0.03), (-2.345, 0.45)],
        belt=[(2.45, 0.54), (2.0, 0.66), (1.75, 0.75), (1.35, 0.785), (0.95, 0.78), (0.6, 0.77), (-0.9, 0.80), (-1.35, 0.87),
              (-1.75, 0.87), (-2.3, 0.85), (-2.45, 0.7)], wingdrop=-0.25,
        crown=[(2.4, 0.0), (0.7, 0.02), (-0.3, 0.03), (-1.0, 0.03), (-1.75, 0.0), (-2.4, 0.0)], pc=3.2,
        ins=[0.04, 0.015, 0.004, 0.0, 0.006, 0.03],
        tumble=[(0.7, 0.9), (-1.0, 0.9), (-1.75, 0.6)], taper_f=(1.55, 0.22, 2.5), taper_r=(-1.6, 0.08, 2.5),
        bow=[(2.45, 0.04), (0.7, 0.05), (-0.3, 0.04), (-0.7, 0.0), (-1.75, -0.02), (-2.45, -0.03)],
        bump_f=0.42, bump_r=0.60, cowl=0.70, hdr_f=-0.29, hdr_r=-1.04, rear_base=-1.75, bon_f=2.26, under=(2.2, -2.15),
        sg_rear=-1.15, boot_glass=False, boot=(-1.79, -2.22), arch_clear=0.04, flare=0.02, f2=0.5, sail=0.16, well=0.29)


def details_wedge(car):
    # fixed slim lamps in a black band across the nose (nothing pops up), bonnet vents, a low intake
    car.rect("Body", "trim_black", "front", 0.0, 0.47, 0.84, 0.055, n=6, m=1, off=0.004, both=False)
    cluster(car, "front", [(0.44, 0.50), (0.82, 0.495)], [(0.44, 0.44), (0.82, 0.44)],
            lambda u, v: "ind" if u > 0.78 else "head", n=5, m=1, bw=0.04, proud=0.008)
    car.rect("Body", "trim_black", "front", 0.0, 0.245, 1.25, 0.06, n=6, m=1, off=0.005, both=False, wall=True)
    car.rect("Body" if car.lod else "Bonnet", "trim_black", "top", 0.3, 1.5, 0.26, 0.1, n=2, m=1, off=0.004)
    # an upright intake behind each door and a scoop in the sill; four round lamps in a black tail panel
    car.rect("Body", "trim_black", "side", -1.01, 0.60, 0.2, 0.17, n=2, m=2, off=0.004, wall=True)
    car.rect("Body", "trim_black", "side", -0.99, 0.31, 0.16, 0.07, n=1, m=1, off=0.004)
    car.rect("Body", "trim_black", "rear", 0.0, 0.715, 1.72, 0.17, n=10, m=1, off=0.004, both=False, wall=True)
    round_lamp(car, "rear", 0.64, 0.715, 0.066, "tail", bezel="trim_black")
    round_lamp(car, "rear", 0.47, 0.715, 0.066, "tail", bezel="trim_black")
    cluster(car, "rear", [(0.745, 0.765), (0.81, 0.765)], [(0.745, 0.665), (0.81, 0.665)], lambda u, v: "ind", n=1, m=1, bezel=None)
    cluster(car, "rear", [(0.30, 0.74), (0.37, 0.74)], [(0.30, 0.69), (0.37, 0.69)], lambda u, v: "rev", n=1, m=1, bezel=None)
    if car.lod == 0:
        for k in range(4):
            car.rect("Boot", "trim_black", "top", 0.0, -1.87 - 0.09 * k, 1.1, 0.045, n=4, m=1, off=0.008, both=False, wall=True)
    car.plates(0.365, 0.50)
    car.mirrors("paint", y_up=0.0, rad=(0.075, 0.04, 0.045))
    car.handles(flush=True)
    car.wipers(rear=False)
    car.exhaust(tips=2, twin=True, r=0.034, dx=0.33)
    car.interior(seats=2)


def spec_gt():
    return dict(
        key="gt", wheel="Wheel_Alloy5", colour=(0.06, 0.15, 0.36),
        top=[(2.33, 0.40), (2.315, 0.53, 0.02), (2.24, 0.66, 0.06), (1.4, 0.80, 0.3), (0.60, 0.84, 0.12), (-0.22, 1.26, 0.25),
             (-0.6, 1.29, 0.4), (-0.99, 1.26, 0.3), (-1.84, 0.93, 0.12), (-2.20, 0.89, 0.05), (-2.27, 0.67, 0.02), (-2.29, 0.50)],
        bot=[(2.33, 0.40), (2.32, 0.22, 0.03), (2.15, 0.17, 0.06), (-2.1, 0.18, 0.06), (-2.28, 0.28, 0.03), (-2.29, 0.50)],
        belt=[(2.4, 0.62), (1.9, 0.76), (1.34, 0.84), (0.8, 0.82), (0.3, 0.82), (-0.8, 0.86), (-1.34, 0.94), (-1.9, 0.91),
              (-2.4, 0.80)], wingdrop=-0.1,
        crown=[(2.4, 0.0), (1.4, 0.0), (0.6, 0.03), (-0.2, 0.045), (-1.0, 0.045), (-1.84, 0.02), (-2.4, 0.01)], pc=2.6,
        tumble=[(0.6, 0.55), (-1.0, 0.6), (-1.84, 0.5)], taper_f=(1.5, 0.26, 2.6), taper_r=(-1.5, 0.14, 2.6),
        bow=[(2.4, 0.07), (1.9, 0.05), (0.6, 0.07), (-0.2, 0.05), (-0.7, 0.0), (-1.0, -0.03), (-1.84, -0.05), (-2.4, -0.06)],
        bump_f=0.52, bump_r=0.66, cowl=0.60, hdr_f=-0.22, hdr_r=-0.99, rear_base=-1.84, bon_f=2.20, under=(2.15, -2.1),
        sg_rear=-1.25, boot_glass=False, boot=(-1.88, -2.20), arch_clear=0.055, flare=0.016, sail=0.14, well=0.36)


def details_gt(car):
    # thin blade lamps, one wide low mouth split by a painted bar, outboard intakes
    cluster(car, "front", [(0.40, 0.665), (0.62, 0.66), (0.80, 0.63)], [(0.42, 0.60), (0.62, 0.585), (0.78, 0.57)],
            lambda u, v: "ind" if u > 0.82 else "head", bw=0.04, proud=0.008)
    car.patch("Body", "trim_black", "front", [(-0.56, 0.50), (0.56, 0.50)], [(-0.44, 0.26), (0.44, 0.26)], n=6, m=2, off=0.005,
              both=False, wall=True)
    if car.lod == 0:
        car.rect("Body", "paint", "front", 0.0, 0.40, 1.0, 0.03, n=6, m=1, off=0.016, both=False, wall=True)
    car.rect("Body", "trim_black", "front", 0.73, 0.33, 0.14, 0.11, n=2, m=1, off=0.005, wall=True)
    car.rect("Body", "trim_black", "side", 0.76, 0.60, 0.045, 0.17, n=1, m=2, off=0.004)
    # straight slim lamps on the tail, a dark diffuser with a pipe each side
    cluster(car, "rear", [(0.28, 0.805), (0.60, 0.80), (0.82, 0.79)], [(0.28, 0.755), (0.60, 0.75), (0.80, 0.745)],
            lambda u, v: "rev" if u < 0.12 else ("ind" if u > 0.8 else "tail"), bw=0.04, proud=0.008)
    car.patch("Body", "trim_black", "rear", [(-0.66, 0.42), (0.66, 0.42)], [(-0.60, 0.26), (0.60, 0.26)], n=6, m=1, off=0.005,
              both=False, wall=True)
    car.plates(0.345, 0.585)
    car.mirrors("paint", y_up=0.01, rad=(0.08, 0.045, 0.045))
    car.handles(flush=True)
    car.wipers(rear=False)
    car.exhaust(tips=2, r=0.046, y=0.30)
    car.interior(seats=4, rear_z=-1.45, rear_low=True)


SPECS = {"hatch": spec_hatch, "civic": spec_civic, "fiesta": spec_fiesta, "golf": spec_golf, "wedge": spec_wedge, "gt": spec_gt}
DETAILS = {"hatch": details_hatch, "civic": details_civic, "fiesta": details_fiesta, "golf": details_golf,
           "wedge": details_wedge, "gt": details_gt}


# ============================================================================================ build, export, preview

def build_lod(key, lod):
    car = C.Car(SPECS[key](), lod)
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
    log("  seat driver %s; exhaust tip %s (game %s)" % (np.round(g.seat(-1.0), 3), np.round(getattr(car, "tip", np.zeros(3)), 3), np.round(g.exhaust(), 3)))
    wheels = C.fit_wheels(car, spec["wheel"])
    meshes = [o for o in obs.values() if o.type == "MESH"]
    lods = {}
    if not quick:
        img = C.bake_ao(car, meshes + wheels, "car_%s_ao" % key)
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
    RND.setup_scene(res=(960, 600))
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
             ("cf", 0, (0.9, -1.0, 0.25), 0.3 * L, 50, (0.6, -L * 0.47, 0.5)), ("cr", 0, (-0.7, 1.0, 0.3), 0.75 * L, 50, (-0.3, L * 0.42, 0.6)),
             ("lod1", 1, (1.0, -1.25, 0.42), 1.75 * L, 50, False), ("lod2", 2, (1.0, -1.25, 0.42), 1.75 * L, 50, False)]
    paths = []
    for name, k, d, dist, lens, door in shots:
        show(k)
        if door is True and "Door_FR" in obs:
            obs["Door_FR"].rotation_euler = (0, 0, math.radians(60))
        p = os.path.join(C.TMP, "car_%s_%s.png" % (key, name))
        RND.shoot(p, door if isinstance(door, tuple) else tgt, d, dist, lens=lens)
        if door and "Door_FR" in obs:
            obs["Door_FR"].rotation_euler = (0, 0, 0)
        paths.append(p)
    tile([p for p in paths if "_cf" not in p and "_cr" not in p], os.path.join(C.PREVIEWS, "car_%s.png" % key), 4)
    log("  preview car_%s.png" % key)


def sheet():
    paths = [os.path.join(C.TMP, "car_%s_f34.png" % k) for k in KEYS]
    paths = [p for p in paths if os.path.exists(p)]
    if paths:
        tile(paths, os.path.join(C.PREVIEWS, "car_batch1.png"), 3)
        log("contact sheet car_batch1.png (%d cars)" % len(paths))


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "car_build.log"))
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    keys = [a for a in args if a in SPECS] or [k for k in KEYS if k in SPECS]
    try:
        if "sheet" not in args:
            for k in keys:
                build(k, "quick" in args)
        sheet()
    except Exception:
        import traceback
        log(traceback.format_exc())
    log("DONE")
