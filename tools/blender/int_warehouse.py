# Interior: "Kessling Trade Supplies", an invented trade warehouse on Medway City Estate (mission 4, Sales
# Centre). Portal frame shed 40 x 30 m, 8 m to the eaves: blockwork dado and pale profiled cladding, a closed
# loading-bay roller shutter with a dock leveller, a pedestrian door (the way in and out), three runs of
# pallet racking, a forklift, a fire door on the east wall where the rivals come in, and a block-built office
# in the back corner with the cash on the desk.
#
# Run: blender-launcher.exe --background --python tools/blender/int_warehouse.py   (log: int_warehouse.log)
# Exports assets/models/int_warehouse.glb; read by scripts/interiors.gd ("warehouse").
import os, sys, math, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import int_common
importlib.reload(int_common)
from int_common import reset, group, mk, lt, wall, room_floor, finish_interior, box, beam, cyl

LOG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "int_warehouse.log")

FLOOR, BLOCK, CLAD, STEEL = "ch_conc", "ch_conc_dk", "ch_sheet_lt", "#6d7275"
RACK_UP, RACK_BEAM = "#2a4f8f", "#d8662a"
CARD, CARD_DK, WRAP, PALLET = "#b08a5a", "#94724a", "#c9c6bd", "#a7865a"
DOOR, SHUTTER, YELLOW, BLACK = "#2f5d8a", "#8a9096", "#e0b81f", "#1c1c1c"
X0, X1, Y0, Y1, H = -20.0, 20.0, 0.0, 30.0, 8.0
DADO = 2.4


def shed():
    room_floor(FLOOR, X0, Y0, X1, Y1)
    # walls: blockwork dado, cladding above; openings: the shutter (closed, a separate panel) and two doors
    for (a, b, c, d, gaps) in [
        (X0, Y0, X1, Y0, [(12.0, 5.0, 4.5), (16.5, 1.0, 2.1)]),   # south: shutter at x=-8, door at x=-3.5
        (X1, Y0, X1, Y1, [(22.0, 1.2, 2.1)]),                      # east: fire door at y=22
        (X0, Y1, X1, Y1, []),
        (X0, Y0, X0, Y1, []),
    ]:
        dado = [(g[0], g[1], min(g[2], DADO)) for g in gaps]
        wall(BLOCK, a, b, c, d, DADO, 0.3, dado)
        upper = [(g[0], g[1], g[2] - DADO) for g in gaps if g[2] > DADO]
        wall(CLAD, a, b, c, d, H - DADO, 0.3, upper, DADO)
    # closed roller shutter with slats, dock leveller and bump stops
    box(SHUTTER, -8.0, 0.08, 0.0, 5.0, 0.08, 4.5)
    for i in range(9):
        box("#767c82", -8.0, 0.14, 0.25 + i * 0.5, 5.0, 0.04, 0.06)
    box("#4a4f54", -8.0, 0.3, 4.5, 5.4, 0.5, 0.5)   # shutter box
    box("#3b3b3b", -8.0, 1.6, -0.02, 2.2, 2.6, 0.03)  # leveller plate
    for dx in (-2.2, 2.2):
        box(BLACK, -8.0 + dx, 0.25, 0.9, 0.35, 0.2, 0.45)
    for i in range(6):
        box(YELLOW if i % 2 == 0 else BLACK, -8.0 - 2.75 + i * 1.1, 1.0, 0.0, 0.55, 0.12, 0.01)
    # pedestrian door (closed) with frame and push bar: the portal
    box(DOOR, -3.5, 0.06, 0.0, 1.0, 0.06, 2.1)
    box("#c0c4c8", -3.5, 0.12, 1.0, 0.85, 0.05, 0.05)
    box("#e6e6e2", -3.5, 0.2, 2.25, 0.5, 0.04, 0.18)  # exit sign
    # fire door on the east wall
    box("#7a2a26", X1 - 0.08, 22.0, 0.0, 0.06, 1.2, 2.1)
    box("#c0c4c8", X1 - 0.14, 22.0, 1.0, 0.05, 1.0, 0.05)
    # steel portal frames and purlins
    for y in (0.4, 6.0, 12.0, 18.0, 24.0, 29.6):
        for x in (X0 + 0.25, X1 - 0.25):
            box(STEEL, x, y, 0.0, 0.3, 0.3, H)
        beam(STEEL, (X0, y, H - 0.7), (0.0, y, H - 0.1), 0.25, 0.45)
        beam(STEEL, (0.0, y, H - 0.1), (X1, y, H - 0.7), 0.25, 0.45)
    with group("Ceiling"):
        box(CLAD, 0.0, (Y0 + Y1) / 2, H, X1 - X0 + 0.6, Y1 - Y0 + 0.6, 0.3)
    # floor markings: walkway lines
    for x in (-1.2, 1.0):
        box(YELLOW, x - 4.0, 13.0, 0.0, 0.1, 24.0, 0.01)


def rack(cx, y0, y1, seed):
    """A run of adjustable pallet racking along y: blue uprights, orange beams, loads on four levels."""
    depth = 1.1
    bays = int(round((y1 - y0) / 2.7))
    bw = (y1 - y0) / bays
    for i in range(bays + 1):
        y = y0 + i * bw
        for dx in (-depth / 2, depth / 2):
            box(RACK_UP, cx + dx, y, 0.0, 0.09, 0.09, 5.6)
    for lv in (1.6, 3.2, 4.8):
        for dx in (-depth / 2, depth / 2):
            box(RACK_BEAM, cx + dx, (y0 + y1) / 2, lv, 0.07, y1 - y0, 0.12)
    for i in range(bays):
        y = y0 + (i + 0.5) * bw
        for k, lv in enumerate((0.0, 1.72, 3.32, 4.92)):
            if (i * 7 + k * 3 + seed) % 5 == 0:
                continue
            box(PALLET, cx, y - 0.5, lv, 1.0, 1.1, 0.14)
            box(PALLET, cx, y + 0.6, lv, 1.0, 1.1, 0.14)
            hgt = 0.7 + ((i + k + seed) % 3) * 0.2
            box(CARD if (i + k) % 2 else CARD_DK, cx, y - 0.5, lv + 0.14, 0.95, 1.05, hgt)
            box(WRAP if (i + k + seed) % 3 == 0 else CARD, cx, y + 0.6, lv + 0.14, 0.95, 1.05, hgt - 0.1)


def office():
    # block office in the north-west corner: walls 2.8 m with a door and a window, flat roof
    ox0, ox1, oy0, oy1, oh = X0, -12.0, 20.0, Y1, 2.8
    wall(BLOCK, ox1, oy0, ox1, oy1, oh, 0.2, [(3.0, 1.0, 2.1)])
    wall(BLOCK, ox0, oy0, ox1, oy0, oh, 0.2, [(4.0, 2.4, 2.1)])
    box(BLOCK, -16.0, oy0, 0.0, 2.4, 0.2, 1.0)                 # under the window
    box("glass", -16.0, oy0, 1.0, 2.4, 0.04, 1.1)
    box("#e8e8e4", -16.0, oy0, 2.1, 2.4, 0.22, 0.08)
    box("#d9d6cc", (ox0 + ox1) / 2, (oy0 + oy1) / 2, oh, ox1 - ox0, oy1 - oy0, 0.15)
    box("#7a2a26", ox1 + 0.12, oy0 + 3.0, 0.0, 0.04, 0.95, 2.05)  # office door, open inwards: just the frame side
    # desk, chair, filing cabinets, safe-less petty cash pile on the desk
    box("#6b4f35", -16.5, 26.0, 0.72, 1.8, 0.8, 0.05)
    for dx in (-0.8, 0.8):
        box("#4a4f54", -16.5 + dx, 26.0, 0.0, 0.06, 0.7, 0.72)
    box("#1c1c1c", -16.5, 25.0, 0.0, 0.5, 0.5, 0.45)
    box("#1c1c1c", -16.5, 24.78, 0.45, 0.5, 0.06, 0.55)
    for i in range(3):
        box("#8f979b", X0 + 0.45, 22.0 + i * 0.55, 0.0, 0.6, 0.5, 1.3)
    box("#2b2f2e", -12.9, 29.4, 0.0, 1.6, 0.5, 2.0)   # cupboard
    box("#f0f0ee", -16.5, 29.85, 1.2, 1.6, 0.04, 0.9)  # whiteboard
    with group("IA_cash"):
        for i, (dx, dy) in enumerate([(-0.25, -0.1), (0.0, -0.1), (0.25, -0.1), (-0.12, 0.12), (0.12, 0.12)]):
            box("#3f6b3a", -16.5 + dx, 26.0 + dy, 0.77, 0.2, 0.1, 0.12 + 0.04 * (i % 2))
        box("#c9a264", -16.5, 26.0, 0.77, 0.03, 0.31, 0.05)


def forklift(x, y):
    box(YELLOW, x, y, 0.15, 1.1, 1.9, 1.0)
    box(BLACK, x, y + 0.5, 1.15, 1.0, 0.6, 0.3)
    for dx in (-0.5, 0.5):
        box(BLACK, x + dx, y - 0.9, 0.0, 0.25, 0.5, 0.5)
        box(BLACK, x + dx, y + 0.6, 0.0, 0.25, 0.45, 0.45)
        box(STEEL, x + dx, y - 0.95, 1.15, 0.06, 0.06, 1.1)
    box(STEEL, x, y - 1.15, 0.0, 0.9, 0.12, 2.6)
    for dx in (-0.3, 0.3):
        box(STEEL, x + dx, y - 1.9, 0.05, 0.12, 1.1, 0.05)


def build():
    reset()
    shed()
    for i, cx in enumerate((-2.0, 6.0, 14.0)):
        rack(cx, 9.0, 25.2, i)
    office()
    forklift(-12.0, 9.0)
    # pallets ready by the bay (interactables, carried in two hands)
    for n, (x, y) in enumerate([(-6.2, 4.6), (-4.6, 6.4)], 1):
        with group("IA_pallet_%d" % n):
            box(PALLET, x, y, 0.0, 1.2, 1.0, 0.14)
            box(CARD, x, y, 0.14, 1.12, 0.94, 0.55)
            box(CARD_DK, x, y, 0.69, 1.12, 0.94, 0.5)
            box(WRAP, x, y, 0.14, 1.16, 0.98, 0.02)
            box(WRAP, x, y, 1.17, 1.16, 0.98, 0.02)
    # loose stock and clutter near the bay
    for (x, y, h) in [(-13.5, 2.0, 1.2), (-14.8, 2.0, 0.8), (-13.5, 3.3, 0.6), (4.0, 3.0, 1.0)]:
        box(PALLET, x, y, 0.0, 1.2, 1.0, 0.14)
        box(CARD, x, y, 0.14, 1.1, 0.9, h)
    box("#8f979b", 18.5, 3.0, 0.0, 1.8, 0.8, 1.0)     # workbench
    box("#2a4f8f", 18.5, 6.0, 0.0, 1.2, 0.8, 1.2)     # cage trolley
    # lamps
    for x in (-12.0, 0.0, 12.0):
        for y in (8.0, 21.0):
            lt("bay_%d_%d" % (int(x), int(y)), x, y, H - 1.0)
            cyl("#e8ecef", x, y, H - 1.2, 0.3, 0.35, 10, 0.2)
    lt("office", -16.0, 25.0, 2.6)
    # markers (stable names used by missions)
    mk("door_main", -3.5, 0.7, 0.0, math.pi)
    mk("spawn_main", -3.5, 2.0, 0.0, 0.0)
    mk("loot_cash", -16.5, 25.3, 0.0, 0.0)
    mk("loot_pallet_1", -6.2, 4.6)
    mk("loot_pallet_2", -4.6, 6.4)
    mk("shutter", -8.0, 2.0, 0.0, math.pi)
    mk("office", -15.0, 23.0)
    mk("office_door", -11.0, 23.0, 0.0, -math.pi / 2)
    mk("fire_door", 18.6, 22.0, 0.0, math.pi / 2)
    mk("guard_1", -10.5, 18.0, 0.0, math.pi)
    mk("guard_2", 10.0, 27.5, 0.0, math.pi)
    mk("guard_3", 2.0, 4.0, 0.0, 0.0)
    mk("rival_spawn_1", 18.3, 22.0, 0.0, math.pi / 2)
    mk("rival_spawn_2", 18.3, 20.5, 0.0, math.pi / 2)
    mk("rival_spawn_3", 17.0, 27.0, 0.0, math.pi / 2)
    mk("cover_1", -12.0, 10.5)
    mk("cover_2", -2.0, 8.0)
    mk("cover_3", 6.0, 8.0)
    mk("cover_4", -14.0, 4.2)
    return finish_interior("int_warehouse", cam=(0.25, -0.75, 1.0), lens=28)


if __name__ == "__main__":
    out = []
    try:
        out.append(build())
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
