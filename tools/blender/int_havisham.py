# Interior: Havisham's house (mission 7, Stopped Clocks; mission 15's last scene). Estella Dorne's decaying
# house behind an invented big Victorian villa on Maidstone Road, Rochester ("Dorne House" in the game). An
# original layout, not any real house: a long hall with a boarded-up stair, the drawing room and the dining
# room (the long table still laid, the cake under dust) on the left, the study (the safe) and the library on the
# right. Five clocks, every one stopped at twenty to nine, are the puzzle's interactables.
#
# Run: blender-launcher.exe --background --python tools/blender/int_havisham.py   (log: int_havisham.log)
# Exports assets/models/int_havisham.glb; read by scripts/interiors.gd ("havisham").
import os, sys, math, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import int_common
importlib.reload(int_common)
from int_common import reset, group, mk, lt, wall, room_floor, finish_interior, box, beam, cyl

LOG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "int_havisham.log")

BOARDS, TILE_A, TILE_B = "#3a2a1f", "#6b5a4a", "#2b2622"
PAPER_RED, PAPER_GRN, PAPER_BLU, PAPER_BRN = "#4d3b33", "#4f5240", "#3e4450", "#5a4a3a"
SKIRT, PLASTER, OAK, OAK_DK = "#2a1f18", "#bdb39b", "#4a3426", "#2e1f16"
MARBLE, IRON, CLOTH, CAKE, BRASS, DIAL = "#d8d2c4", "#1e1e1e", "#cfc4a4", "#d8cfb5", "#b8a24a", "#efe8d6"
SHUTTER = "#2a221c"
H = 3.4
X0, X1, Y0, Y1 = -9.0, 9.0, 0.0, 16.0


def shell():
    room_floor(BOARDS, X0, Y0, X1, Y1)
    # hall floor: worn black-and-terracotta tiles in a coarse chequer
    for i in range(4):
        for j in range(16):
            box(TILE_A if (i + j) % 2 else TILE_B, -1.5 + i, 0.5 + j, 0.0, 1.0, 1.0, 0.01)
    # outer walls (0.4), with shuttered windows (boards over the glass)
    wall(PAPER_BRN, X0, Y0, X1, Y0, H, 0.4, [(9.0, 1.2, 2.3)])          # front: the door
    wall(PAPER_GRN, X0, Y1, X1, Y1, H, 0.4)
    wall(PAPER_RED, X0, Y0, X0, Y1, H, 0.4)
    wall(PAPER_BLU, X1, Y0, X1, Y1, H, 0.4)
    for (x, y, along_x) in [(-5.5, Y0, True), (5.5, Y0, True), (-5.5, Y1, True), (5.5, Y1, True),
                            (X0, 12.0, False), (X1, 11.5, False)]:
        if along_x:
            iy = y + (0.22 if y == Y0 else -0.22)
            box(SHUTTER, x, iy, 0.8, 1.4, 0.06, 2.0)
            box(OAK, x, iy, 0.75, 1.6, 0.12, 0.08)
        else:
            ix = x + (0.22 if x == X0 else -0.22)
            box(SHUTTER, ix, y, 0.8, 0.06, 1.4, 2.0)
    # inner walls 0.2: the hall sides, the cross walls
    wall(PAPER_BRN, -2.0, Y0, -2.0, Y1, H, 0.2, [(4.0, 1.1, 2.3), (12.0, 1.1, 2.3)])
    wall(PAPER_BRN, 2.0, Y0, 2.0, Y1, H, 0.2, [(3.5, 1.1, 2.3), (14.6, 1.1, 2.3)])
    wall(PAPER_RED, X0, 8.0, -2.0, 8.0, H, 0.2, [(3.5, 1.1, 2.3)])
    wall(PAPER_BLU, 2.0, 7.0, X1, 7.0, H, 0.2, [(3.5, 1.1, 2.3)])
    # door cases round every opening
    for (x, y, along_x) in [(-2.0, 4.0, False), (-2.0, 12.0, False), (2.0, 3.5, False), (2.0, 14.6, False),
                            (-5.5, 8.0, True), (5.5, 7.0, True)]:
        if along_x:
            for dx in (-0.62, 0.62):
                box(OAK_DK, x + dx, y, 0.0, 0.12, 0.26, 2.42)
            box(OAK_DK, x, y, 2.3, 1.36, 0.26, 0.14)
        else:
            for dy in (-0.62, 0.62):
                box(OAK_DK, x, y + dy, 0.0, 0.26, 0.12, 2.42)
            box(OAK_DK, x, y, 2.3, 0.26, 1.36, 0.14)
    # front door (closed): the portal, with fanlight
    box(OAK_DK, 0.0, 0.25, 0.0, 1.2, 0.08, 2.3)
    for dz in (0.3, 1.25):
        box(OAK, 0.0, 0.3, dz, 0.9, 0.03, 0.75)
    box(BRASS, 0.35, 0.33, 1.05, 0.08, 0.05, 0.08)
    box("glass", 0.0, 0.24, 2.4, 1.0, 0.04, 0.5)
    # skirting and picture rail all round the hall
    for x in (-1.88, 1.88):
        box(SKIRT, x, 8.0, 0.0, 0.04, 16.0, 0.18)
        box(OAK_DK, x, 8.0, 2.6, 0.04, 16.0, 0.05)
    with group("Ceiling"):
        box(PLASTER, 0.0, 8.0, H, X1 - X0 + 0.4, Y1 - Y0 + 0.4, 0.25)
    # cornice
    for y in (0.25, 15.75):
        box(PLASTER, 0.0, y, H - 0.18, X1 - X0, 0.1, 0.18)


def stair():
    # the stair rises along the hall's east side and is boarded up at the half landing
    for i in range(8):
        box(OAK, 1.2, 9.0 + i * 0.32, 0.0, 1.4, 0.32, 0.18 * (i + 1))
    box(OAK, 1.2, 12.2, 0.0, 1.4, 1.4, 1.44)               # half landing
    box(OAK_DK, 0.45, 10.2, 0.0, 0.08, 2.6, 1.0)            # balustrade
    beam(OAK_DK, (0.45, 8.9, 1.0), (0.45, 11.5, 2.4), 0.07)
    for i in range(6):
        box("#5c4a3a", 1.2, 12.85, 1.44 + i * 0.32, 1.45, 0.04, 0.26)   # boards nailed across
    box(OAK_DK, 1.2, 12.9, 1.44, 1.5, 0.08, 1.96)


def fireplace(x, y, facing):
    """Marble fireplace against a wall; facing +1 = into +x, -1 = into -x."""
    box(MARBLE, x + facing * 0.15, y, 0.0, 0.3, 1.7, 1.15)
    box(IRON, x + facing * 0.31, y, 0.1, 0.03, 0.8, 0.75)
    box(MARBLE, x + facing * 0.22, y, 1.15, 0.45, 1.9, 0.07)   # mantel shelf
    box("#2b2a28", x + facing * 0.16, y, 1.6, 0.04, 1.2, 0.9)  # tarnished mirror over it


def clock_tall(name, x, y):
    """Longcase clock standing against a wall on its -x side, facing +x."""
    with group("IA_" + name):
        box(OAK_DK, x, y, 0.0, 0.36, 0.52, 0.3)
        box(OAK, x, y, 0.3, 0.3, 0.42, 1.25)
        box(OAK_DK, x, y, 1.55, 0.36, 0.52, 0.55)
        box(DIAL, x + 0.19, y, 1.62, 0.02, 0.34, 0.38)
        box(IRON, x + 0.205, y + 0.04, 1.81, 0.01, 0.12, 0.02)   # hands at twenty to nine
        box(IRON, x + 0.205, y, 1.74, 0.01, 0.015, 0.1)
        box(OAK_DK, x, y, 2.1, 0.4, 0.58, 0.06)
        box(BRASS, x + 0.16, y, 0.7, 0.01, 0.12, 0.12)          # pendulum bob behind the glass


def clock_small(name, x, y, z, w=0.32, rot_x=False):
    with group("IA_" + name):
        sx, sy = (0.2, w) if rot_x else (w, 0.2)
        box(OAK_DK, x, y, z, sx, sy, 0.36)
        box(BRASS, x, y, z + 0.36, sx * 0.6, sy * 0.6, 0.06)
        if rot_x:
            box(DIAL, x + 0.1 if x < 0 else x - 0.1, y, z + 0.1, 0.02, w * 0.65, 0.2)
        else:
            box(DIAL, x, y - 0.1, z + 0.1, w * 0.65, 0.02, 0.2)


def drawing_room():
    fireplace(X0 + 0.2, 4.0, 1)
    clock_small("clock_drawing", X0 + 0.55, 4.0, 1.22, 0.34, rot_x=True)
    box("#5a2d2d", -4.0, 2.5, 0.0, 0.9, 2.2, 0.45)      # sofa, dust-sheeted
    box("#5a2d2d", -3.6, 2.5, 0.45, 0.25, 2.2, 0.45)
    box("#d6d0c2", -4.0, 2.5, 0.45, 0.9, 2.3, 0.03)
    for y in (1.0, 6.5):
        box("#6a3a2a", -6.5, y, 0.0, 0.8, 0.8, 0.45)
        box("#6a3a2a", -6.5, y + (0.35 if y < 4 else -0.35), 0.45, 0.8, 0.12, 0.55)
    box(OAK, -6.0, 4.0, 0.0, 1.0, 1.0, 0.45)            # low table
    box("#141414", -7.8, 7.3, 0.0, 1.4, 0.6, 1.0)       # upright piano against the cross wall
    box("#e8e2d0", -7.8, 7.0, 0.7, 1.2, 0.04, 0.06)
    lt("drawing", -5.5, 4.0, 2.9)


def dining_room():
    fireplace(X0 + 0.2, 12.0, 1)
    # long table, cloth yellowed, the cake under dust and cobweb
    box(OAK, -5.0, 12.0, 0.72, 1.4, 5.6, 0.06)
    for dy in (-2.5, 2.5):
        for dx in (-0.55, 0.55):
            box(OAK_DK, -5.0 + dx, 12.0 + dy, 0.0, 0.08, 0.08, 0.72)
    box(CLOTH, -5.0, 12.0, 0.78, 1.5, 5.7, 0.02)
    for (r, h, z) in [(0.45, 0.25, 0.8), (0.34, 0.22, 1.05), (0.22, 0.2, 1.27)]:
        cyl(CAKE, -5.0, 12.0, z, h, r, 12)
    for i in range(5):
        for dx in (-1.05, 1.05):
            y = 9.8 + i * 1.1
            box(OAK_DK, -5.0 + dx, y, 0.0, 0.45, 0.45, 0.45)
            box(OAK_DK, -5.0 + dx * 1.2, y, 0.45, 0.06, 0.45, 0.6)
    # sideboard with the bracket clock
    box(OAK, -5.5, Y1 - 0.45, 0.0, 2.0, 0.5, 0.9)
    clock_small("clock_dining", -5.5, Y1 - 0.45, 0.9)
    for dx in (-0.7, 0.7):
        cyl(BRASS, -5.5 + dx, Y1 - 0.45, 0.9, 0.35, 0.05, 6)   # candlesticks
    lt("dining", -5.0, 12.0, 2.9)


def study():
    fireplace(X1 - 0.2, 4.6, -1)
    box(OAK, 4.8, 3.2, 0.72, 1.6, 0.9, 0.06)       # desk
    for dx in (-0.7, 0.7):
        box(OAK_DK, 4.8 + dx, 3.2, 0.0, 0.2, 0.8, 0.72)
    box("#3a2a22", 4.8, 2.3, 0.0, 0.55, 0.55, 0.48)
    box("#3a2a22", 4.8, 2.05, 0.48, 0.55, 0.08, 0.6)
    box("#e8e2d0", 4.6, 3.3, 0.78, 0.4, 0.3, 0.02)  # papers
    for i in range(3):
        box(OAK_DK, 3.0 + i * 0.6, 6.6, 0.0, 0.55, 0.45, 1.9)   # cabinets against the cross wall
    # the safe, in the corner by the window (green-black, brass dial)
    with group("IA_safe"):
        box("#20262a", 8.25, 0.85, 0.0, 0.85, 0.75, 0.95)
        box(BRASS, 8.25, 0.46, 0.45, 0.14, 0.03, 0.14)
        box(BRASS, 8.0, 0.46, 0.3, 0.05, 0.03, 0.3)
    # the wall clock on the cross wall (the study side)
    with group("IA_clock_study"):
        box(OAK_DK, 6.5, 6.84, 1.6, 0.5, 0.08, 0.5)
        box(DIAL, 6.5, 6.79, 1.66, 0.38, 0.02, 0.38)
        box(IRON, 6.46, 6.77, 1.84, 0.14, 0.01, 0.02)
    # the ledger lies in the safe (the game shows it once the safe opens)
    with group("IA_ledger"):
        box("#5a1f1a", 8.25, 0.8, 0.5, 0.3, 0.22, 0.05)
    lt("study", 5.5, 3.5, 2.9)


def library():
    fireplace(X1 - 0.2, 11.5, -1)
    for y, xs in ((7.6, (3.0, 7.0)), (15.6, (3.0, 4.3, 5.6, 6.9))):
        for i, x in enumerate(xs):
            box(OAK_DK, x, y, 0.0, 1.2, 0.35, 2.6)
            for k in range(5):
                box(("#5a1f1a", "#2f3d2a", "#3e3226", "#24304a")[(i + k) % 4], x, y + (0.03 if y < 10 else -0.03), 0.15 + k * 0.5, 1.05, 0.3, 0.32)
    box(OAK, 5.5, 12.0, 0.75, 1.2, 2.0, 0.05)     # reading table with the carriage clock
    for dy in (-0.85, 0.85):
        box(OAK_DK, 5.5, 12.0 + dy, 0.0, 1.0, 0.1, 0.75)
    clock_small("clock_library", 5.5, 12.3, 0.8, 0.22)
    box("#6a3a2a", 4.0, 13.5, 0.0, 0.8, 0.8, 0.45)
    box("#6a3a2a", 4.0, 13.85, 0.45, 0.8, 0.12, 0.6)
    lt("library", 5.5, 11.5, 2.9)


def build():
    reset()
    shell()
    stair()
    clock_tall("clock_hall", -1.7, 6.0)
    box("#3a2a22", 1.65, 6.0, 0.0, 0.4, 1.2, 0.85)   # hall table
    box(BRASS, 1.65, 6.0, 0.85, 0.2, 0.2, 0.35)       # lamp base
    drawing_room()
    dining_room()
    study()
    library()
    lt("hall_front", 0.0, 3.0, 3.0)
    lt("hall_back", 0.0, 11.0, 3.0)
    mk("door_front", 0.0, 0.7, 0.0, math.pi)
    mk("spawn_front", 0.0, 1.8, 0.0, 0.0)
    mk("safe", 8.0, 1.8, 0.0, math.pi)
    mk("loot_ledger", 8.25, 1.6)
    for nm, (x, y) in {"clock_hall": (-1.0, 6.0), "clock_drawing": (-8.0, 4.0), "clock_dining": (-5.5, 14.9),
                       "clock_study": (6.5, 6.0), "clock_library": (5.5, 13.4)}.items():
        mk("at_" + nm, x, y)
    mk("guard_post_1", 0.0, 13.8, 0.0, math.pi)
    mk("guard_post_2", 2.9, 5.0, 0.0, -math.pi / 2)
    route = [(0.0, 3.0), (-5.5, 4.2), (-5.5, 8.0), (-6.8, 12.0), (-2.6, 12.0), (-0.5, 12.0), (-0.5, 14.6),
             (3.0, 14.6), (5.5, 11.0), (5.5, 7.0), (5.5, 4.8), (2.6, 3.5)]
    for i, (x, y) in enumerate(route, 1):
        mk("guard_route_%d" % i, x, y)
    mk("hide_1", -4.0, 1.0)
    mk("hide_2", 8.3, 9.0)
    mk("hide_3", -0.9, 9.6)
    mk("lady", -5.0, 14.6, 0.0, math.pi)     # where Havisham stands in mission 15's last scene
    return finish_interior("int_havisham", cam=(0.3, -0.7, 1.1), lens=30)


if __name__ == "__main__":
    out = []
    try:
        out.append(build())
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
