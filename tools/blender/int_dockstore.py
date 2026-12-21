# Interior: Deacon Brice's warehouse in the old dockyard (mission 10, The Dockyard Job), fitted inside the mapped
# footprint of an existing brick shed (OSM outline round (-195, -456)). An old naval store, 24 x 40 m and 9 m to
# the wall plate: brick walls with tall round-headed windows boarded inside, cast-iron columns in two rows,
# timber king-post trusses, big double doors at the front with a wicket door (the way in), a side door on the
# east wall where the rivals and the police come in, crates in the middle, a mesh cage at the back with the cash,
# and Brice's office in the back-left corner.
#
# Run: blender-launcher.exe --background --python tools/blender/int_dockstore.py   (log: int_dockstore.log)
# Exports assets/models/int_dockstore.glb; read by scripts/interiors.gd ("dockyard").
import os, sys, math, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import int_common
importlib.reload(int_common)
from int_common import reset, group, mk, lt, wall, room_floor, finish_interior, box, beam, cyl

LOG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "int_dockstore.log")

FLOOR, BRICK, IRON, TIMBER = "ch_conc", "ch_brick_old", "#3a3f44", "#5c4632"
BOARD, CRATE, CRATE_DK, MESH, PAINT = "#4a3a2c", "#8a6a44", "#6b5236", "#55595c", "#7a2f2a"
X0, X1, Y0, Y1, H = -12.0, 12.0, 0.0, 40.0, 9.0


def shell():
    room_floor(FLOOR, X0, Y0, X1, Y1)
    wall(BRICK, X0, Y0, X1, Y0, H, 0.6, [(12.0, 4.0, 4.5)])
    wall(BRICK, X0, Y1, X1, Y1, H, 0.6)
    wall(BRICK, X0, Y0, X0, Y1, H, 0.6)
    wall(BRICK, X1, Y0, X1, Y1, H, 0.6, [(12.0, 1.2, 2.2)])
    # big doors, closed, with the wicket door cut in the right leaf
    for dx in (-1.0, 1.0):
        box(BOARD, dx, 0.35, 0.0, 1.98, 0.1, 4.5)
        for k in range(5):
            box(TIMBER, dx, 0.42, 0.4 + k * 0.95, 1.9, 0.05, 0.12)
        beam(TIMBER, (dx - 0.9, 0.43, 0.3), (dx + 0.9, 0.43, 4.2), 0.1, 0.05)
    box("#2f2a24", 0.9, 0.42, 0.0, 0.95, 0.04, 2.0)      # wicket door
    box("#b0a070", 0.55, 0.46, 1.0, 0.06, 0.04, 0.12)
    # side door (east)
    box(PAINT, X1 - 0.36, 12.0, 0.0, 0.08, 1.2, 2.2)
    # boarded windows down both long walls
    for y in (6.0, 14.0, 22.0, 30.0):
        for x, s in ((X0 + 0.32, 1.0), (X1 - 0.32, -1.0)):
            box(BOARD, x, y, 3.0, 0.05, 1.8, 3.0)
            box("#3a2e22", x + s * 0.03, y, 3.0, 0.03, 1.6, 0.12)
            box("#3a2e22", x + s * 0.03, y, 5.6, 0.03, 1.6, 0.12)
    # cast-iron columns and the timber trusses on them
    for y in (8.0, 16.0, 24.0, 32.0):
        for x in (-4.5, 4.5):
            cyl(IRON, x, y, 0.0, H - 0.6, 0.16, 8)
            cyl(IRON, x, y, 0.0, 0.4, 0.28, 8)
        box(TIMBER, 0.0, y, H - 0.6, X1 - X0, 0.3, 0.35)
        for x in (-4.5, 4.5):
            beam(TIMBER, (x - 1.2, y, H - 0.6), (x, y, H - 1.6), 0.15, 0.15)
            beam(TIMBER, (x + 1.2, y, H - 0.6), (x, y, H - 1.6), 0.15, 0.15)
    with group("Ceiling"):
        box(BOARD, 0.0, 20.0, H - 0.25, X1 - X0 + 0.6, Y1 - Y0 + 0.6, 0.25)
    # painted floor lines and a long workbench
    box("#c9b23a", -8.5, 20.0, 0.0, 0.12, 34.0, 0.01)
    box("#c9b23a", 8.5, 20.0, 0.0, 0.12, 34.0, 0.01)
    box(TIMBER, X0 + 0.9, 12.0, 0.0, 1.0, 6.0, 0.95)


def crates():
    # stacks either side of the middle aisle (static)
    for (x, y, n) in [(-7.0, 6.0, 3), (-7.0, 9.0, 2), (6.8, 7.0, 3), (7.0, 20.0, 2), (-7.2, 22.0, 3), (-7.0, 25.0, 1)]:
        for k in range(n):
            box(CRATE if k % 2 == 0 else CRATE_DK, x, y, k * 1.0, 1.6 - 0.1 * k, 1.4 - 0.1 * k, 1.0)
    for (x, y) in [(9.5, 3.0), (10.3, 3.0), (9.9, 3.8)]:
        cyl("#2d4a3a", x, y, 0.0, 1.0, 0.33, 10)          # barrels
    # the four crates to take (two hands each)
    for n, (x, y) in enumerate([(-1.6, 17.0), (0.0, 17.0), (1.6, 17.0), (0.0, 18.6)], 1):
        with group("IA_crate_%d" % n):
            box(CRATE, x, y, 0.0, 1.0, 0.8, 0.75)
            box(CRATE_DK, x, y - 0.41, 0.3, 0.8, 0.02, 0.15)     # stencilled band
    mk("crates", 0.0, 15.2)


def cage():
    # strong cage: back-right corner, x 4..12, y 30..40, a mesh of thin bars with an open gate at x 8
    cx0, cy0, ch = 4.0, 30.0, 3.0
    for i in range(int((X1 - cx0) / 0.35) + 1):
        x = cx0 + i * 0.35
        if abs(x - 8.0) < 0.6:
            continue
        box(MESH, x, cy0, 0.0, 0.04, 0.04, ch)
    for i in range(int((Y1 - cy0) / 0.35) + 1):
        box(MESH, cx0, cy0 + i * 0.35, 0.0, 0.04, 0.04, ch)
    for z in (0.05, 1.5, ch):
        box(IRON, (cx0 + X1) / 2, cy0, z, X1 - cx0, 0.06, 0.06)
        box(IRON, cx0, (cy0 + Y1) / 2, z, 0.06, Y1 - cy0, 0.06)
    box(MESH, 8.0 - 0.55, cy0 - 0.5, 0.0, 0.04, 1.0, 2.2)       # gate left open
    # shelving inside, cash on it
    box(IRON, 10.0, 38.5, 0.0, 3.6, 0.8, 0.05)
    for z in (0.5, 1.1, 1.7):
        box("#6d7275", 10.0, 38.5, z, 3.6, 0.8, 0.04)
    for x in (8.2, 11.8):
        for y in (38.1, 38.9):
            box(IRON, x, y, 0.0, 0.05, 0.05, 2.0)
    for n, (x, y, z) in enumerate([(9.2, 38.5, 1.14), (10.8, 38.5, 1.14)], 1):
        with group("IA_cash_%d" % n):
            for k in range(3):
                box("#3f6b3a", x + (k - 1) * 0.22, y, z, 0.2, 0.3, 0.14)
            box("#1d2a3a", x, y, z + 0.14, 0.5, 0.32, 0.1)
    mk("cage", 8.0, 31.5, 0.0, 0.0)
    mk("cage_gate", 8.0, 29.0, 0.0, 0.0)
    mk("loot_cash_1", 9.2, 37.6, 0.0, 0.0)
    mk("loot_cash_2", 10.8, 37.6, 0.0, 0.0)


def office():
    ox1, oy0, oh = -5.0, 32.0, 2.8
    wall(TIMBER, ox1, oy0, ox1, Y1, oh, 0.15, [(2.0, 1.0, 2.1)])
    wall(TIMBER, X0, oy0, ox1, oy0, oh, 0.15, [(3.5, 3.0, 2.1)])
    box(TIMBER, -8.5, oy0, 0.0, 3.0, 0.15, 1.0)
    box("glass", -8.5, oy0, 1.0, 3.0, 0.04, 1.1)
    box(TIMBER, (X0 + ox1) / 2, (oy0 + Y1) / 2, oh, ox1 - X0, Y1 - oy0, 0.12)
    box("#3a2a1f", -8.5, 37.0, 0.74, 2.0, 0.9, 0.06)          # Brice's desk, very tidy
    for dx in (-0.9, 0.9):
        box("#2e1f16", -8.5 + dx, 37.0, 0.0, 0.1, 0.8, 0.74)
    box("#1c1c1c", -8.5, 38.1, 0.0, 0.55, 0.55, 0.48)
    box("#1c1c1c", -8.5, 38.4, 0.48, 0.55, 0.08, 0.6)
    box("#e8e2d0", -8.8, 36.9, 0.8, 0.3, 0.22, 0.02)
    box("#27408f", -11.6, 36.0, 1.4, 0.04, 1.2, 0.8)           # framed ensign print (no crest)
    box("#6d7275", -11.4, 33.2, 0.0, 0.6, 0.5, 1.3)
    mk("office", -8.5, 35.0, 0.0, 0.0)
    mk("office_door", -4.2, 34.0, 0.0, math.pi / 2)
    lt("office", -8.5, 36.0, 2.6)


def build():
    reset()
    shell()
    crates()
    cage()
    office()
    for x in (-5.0, 5.0):
        for y in (6.0, 18.0, 30.0):
            lt("hall_%d_%d" % (int(x), int(y)), x, y, H - 1.5)
            cyl("#d9dcd6", x, y, H - 1.6, 0.25, 0.4, 10, 0.12)
            box(IRON, x, y, H - 1.35, 0.03, 0.03, 0.75)
    mk("door_main", 0.9, 1.0, 0.0, math.pi)
    mk("spawn_main", 0.9, 2.4, 0.0, 0.0)
    mk("side_door", 10.6, 12.0, 0.0, math.pi / 2)
    mk("guard_1", 0.0, 22.0, 0.0, math.pi)
    mk("guard_2", 6.0, 28.5, 0.0, math.pi)
    mk("guard_3", -4.2, 30.5, 0.0, math.pi)
    mk("guard_4", -9.0, 4.0, 0.0, -math.pi / 2)
    mk("rival_spawn_1", 10.6, 12.8, 0.0, math.pi / 2)
    mk("rival_spawn_2", 10.6, 11.2, 0.0, math.pi / 2)
    mk("police_spawn", 3.0, 2.0, 0.0, 0.0)
    for n, (x, y) in enumerate([(-1.6, 17.0), (0.0, 17.0), (1.6, 17.0), (0.0, 18.6)], 1):
        mk("loot_crate_%d" % n, x, y)
    mk("cover_1", -7.0, 11.0)
    mk("cover_2", 7.0, 18.5)
    mk("cover_3", -4.5, 24.6)
    return finish_interior("int_dockstore", cam=(0.3, -0.7, 1.0), lens=28)


if __name__ == "__main__":
    out = []
    try:
        out.append(build())
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
