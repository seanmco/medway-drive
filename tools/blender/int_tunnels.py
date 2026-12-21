# Interior: the tunnels under Fort Amherst (mission 9, Under the Lines). About 370 m of brick-lined, barrel-
# vaulted tunnel cut in the chalk, with right-angle turns, from the sally port in the bastion to a far stair
# door that comes out on the Great Lines. Two iron-sheeted doors across the tunnel can be locked by the mission
# ("in and out before the doors lock"); beyond the second door a side chamber off the west wall holds Brice's
# money. The layout is invented for the game; it follows the look of the real tunnels (red brick, a vault on
# low side walls, lamp brackets, ammunition niches) without copying their plan.
#
# Run: blender-launcher.exe --background --python tools/blender/int_tunnels.py   (log: int_tunnels.log)
# Exports assets/models/int_tunnels.glb; read by scripts/interiors.gd ("tunnels").
import os, sys, math, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import int_common
importlib.reload(int_common)
from int_common import reset, group, mk, lt, wall, room_floor, finish_interior, box, beam, cyl, vault
from mathutils import Vector

LOG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "int_tunnels.log")

BRICK, RIB, FLOOR, CHALK = "ch_brick_old", "ch_brick_red", "#5b544a", "#c9c3b2"
IRON, IRON_DK, WOOD, LAMP = "#3a3a38", "#262624", "#4a3a2c", "#e8dcb0"
W = 3.2          # clear width
WH = 2.3         # side wall height (the vault springs here)
T = 0.5          # wall thickness
R = W / 2        # vault radius: crown at WH + R = 3.9
PATH = [(0.0, 0.0), (0.0, 45.0), (30.0, 45.0), (30.0, 120.0), (-15.0, 120.0), (-15.0, 190.0), (20.0, 190.0),
        (20.0, 260.0)]
# (segment index, side "L"/"R" looking along the segment, distance from the segment start, width): wall openings
GAPS = [(4, "L", 30.0, 3.0)]   # segment 4 runs (-15,120)->(-15,190) along +y; its west wall is on the left
DOORS = {"door_1": (0, 30.0), "door_2": (3, 22.0)}   # segment, distance along


def _dir(a, b):
    d = Vector((b[0] - a[0], b[1] - a[1], 0.0))
    return d.normalized(), d.length


def _left(d):
    return Vector((-d.y, d.x, 0.0))


def tunnel():
    n = len(PATH)
    for i in range(n - 1):
        a, b = Vector((*PATH[i], 0)), Vector((*PATH[i + 1], 0))
        d, L = _dir(PATH[i], PATH[i + 1])
        nl = _left(d)
        a_in = i > 0            # an interior corner at the start
        b_in = i < n - 2
        # floor (overlapping the corners)
        c = (a + b) / 2
        ext = W / 2 + T
        if abs(d.x) > 0.5:
            box(FLOOR, c.x, c.y, -0.3, L + 2 * ext, W + 2 * T, 0.3)
        else:
            box(FLOOR, c.x, c.y, -0.3, W + 2 * T, L + 2 * ext, 0.3)
        # side walls: each runs from corner to corner of its own offset line (a 90 degree turn needs no miter
        # beyond extending the outer wall by the width and shortening the inner one)
        for side, sgn in (("L", 1.0), ("R", -1.0)):
            off = nl * sgn * (W / 2 + T / 2)
            s0 = 0.0
            s1 = L
            if a_in:
                prev, _ = _dir(PATH[i - 1], PATH[i])
                turn = prev.x * d.y - prev.y * d.x      # >0: turned left at a
                outer = (turn > 0) == (sgn < 0)
                s0 = -(W / 2 + T) if outer else W / 2
            if b_in:
                nxt, _ = _dir(PATH[i + 1], PATH[i + 2])
                turn = d.x * nxt.y - d.y * nxt.x
                outer = (turn > 0) == (sgn < 0)
                s1 = L + (W / 2 + T) if outer else L - W / 2
            gaps = [(g[2] - s0, g[3], WH) for g in GAPS if g[0] == i and g[1] == side]
            p0 = a + d * s0 + off
            p1 = a + d * s1 + off
            wall(BRICK, p0.x, p0.y, p1.x, p1.y, WH, T, gaps)
            for g in gaps:     # brick lintel band over an opening, carrying the vault
                m = p0 + d * g[0]
                if abs(d.x) > 0.5:
                    box(RIB, m.x, m.y, WH - 0.35, g[1] + 0.6, T + 0.1, 0.35)
                else:
                    box(RIB, m.x, m.y, WH - 0.35, T + 0.1, g[1] + 0.6, 0.35)
        # the vault, stopping short of each corner, and brick ribs every 12 m
        v0 = a + d * (W / 2 if a_in else -T)
        v1 = b - d * (W / 2 if b_in else -T)
        with group("Ceiling"):
            vault(BRICK, (v0.x, v0.y), (v1.x, v1.y), WH, R, T)
            k = 6.0
            while k < L - 3.0:
                p = a + d * k
                vault(RIB, (p.x, p.y), ((p + d * 0.5).x, (p + d * 0.5).y), WH, R - 0.08, 0.1)
                k += 12.0
    # corner blocks: a flat brick ceiling at the vault springing over each turn
    for i in range(1, n - 1):
        p = PATH[i]
        with group("Ceiling"):
            box(BRICK, p[0], p[1], WH, W + 2 * T, W + 2 * T, R + T + 0.2)
    # end walls with the two portal doors
    for i, (p, q) in enumerate([(PATH[0], PATH[1]), (PATH[-1], PATH[-2])]):
        d, _ = _dir(p, q)
        e = Vector((*p, 0)) - d * (T / 2)
        if abs(d.x) > 0.5:
            box(BRICK, e.x, e.y, 0.0, T, W + 2 * T, WH + R + T)
        else:
            box(BRICK, e.x, e.y, 0.0, W + 2 * T, T, WH + R + T)
        door = Vector((*p, 0)) + d * 0.05
        box(WOOD, door.x, door.y, 0.0, 1.2 if abs(d.y) > 0.5 else 0.08, 0.08 if abs(d.y) > 0.5 else 1.2, 2.1)
        box(IRON, door.x, door.y, 1.0, 1.0 if abs(d.y) > 0.5 else 0.1, 0.1 if abs(d.y) > 0.5 else 1.0, 0.06)


def bulkhead(name, seg, dist):
    """A brick wall across the tunnel with a doorway and its iron-sheeted door (an interactable)."""
    a = Vector((*PATH[seg], 0))
    d, _ = _dir(PATH[seg], PATH[seg + 1])
    nl = _left(d)
    c = a + d * dist
    across_x = abs(d.y) > 0.5           # the wall runs along x when the tunnel runs along y
    p0 = c - nl * (W / 2)
    p1 = c + nl * (W / 2)
    wall(BRICK, p0.x, p0.y, p1.x, p1.y, WH, 0.4, [(W / 2, 1.4, 2.1)])
    # fill the vault above the wall
    if across_x:
        box(BRICK, c.x, c.y, WH, W + 0.2, 0.4, R + 0.1)
    else:
        box(BRICK, c.x, c.y, WH, 0.4, W + 0.2, R + 0.1)
    with group("IA_" + name):
        if across_x:
            box(IRON, c.x, c.y, 0.0, 1.38, 0.08, 2.08)
            for k in range(4):
                box(IRON_DK, c.x, c.y - 0.05, 0.3 + k * 0.5, 1.3, 0.03, 0.06)
                box(IRON_DK, c.x, c.y + 0.05, 0.3 + k * 0.5, 1.3, 0.03, 0.06)
        else:
            box(IRON, c.x, c.y, 0.0, 0.08, 1.38, 2.08)
            for k in range(4):
                box(IRON_DK, c.x - 0.05, c.y, 0.3 + k * 0.5, 0.03, 1.3, 0.06)
                box(IRON_DK, c.x + 0.05, c.y, 0.3 + k * 0.5, 0.03, 1.3, 0.06)
    mk(name + "_front", *(c - d * 1.4).xy, 0.0, math.atan2(-d.x, d.y))
    mk(name + "_back", *(c + d * 1.4).xy, 0.0, math.atan2(d.x, -d.y))


def chamber():
    """Brice's strong room: a brick chamber off the west wall of segment 4 (x = -15, y 120..190)."""
    x0, x1, y0, y1, h = -27.0, -15.0 - W / 2 - T, 144.0, 156.0, 3.0
    room_floor(FLOOR, x0, y0, x1, y1)
    wall(BRICK, x0 - T / 2, y0 - T / 2, x0 - T / 2, y1 + T / 2, h, T)
    wall(BRICK, x0 - T, y0 - T / 2, x1, y0 - T / 2, h, T)
    wall(BRICK, x0 - T, y1 + T / 2, x1, y1 + T / 2, h, T)
    box(BRICK, (x0 + x1) / 2, (y0 + y1) / 2, h, x1 - x0 + 2 * T, y1 - y0 + 2 * T, 0.4)
    # a passage from the tunnel's opening (the gap in the side wall) to the room
    # trestle table, crates, an old army chest
    box(WOOD, -22.0, 150.0, 0.75, 1.0, 3.0, 0.06)
    for dy in (-1.3, 1.3):
        for dx in (-0.4, 0.4):
            box(WOOD, -22.0 + dx, 150.0 + dy, 0.0, 0.06, 0.06, 0.75)
    for (x, y, s) in [(-26.0, 145.2, 0.9), (-26.0, 146.3, 0.9), (-25.9, 145.7, 0.7), (-26.0, 154.8, 0.9)]:
        z = 0.9 if s < 0.8 else 0.0
        box("#6b5a3a", x, y, z, s, s, s * 0.8)
    box("#3f4a33", -24.0, 155.4, 0.0, 1.4, 0.6, 0.6)   # army chest
    for n, (x, y) in enumerate([(-22.0, 149.0), (-22.0, 151.0), (-24.0, 155.4)], 1):
        z = 0.81 if n < 3 else 0.6
        with group("IA_money_%d" % n):
            box("#1d2a3a", x, y, z, 0.6, 0.35, 0.32)       # holdall
            box("#3f6b3a", x, y, z + 0.32, 0.3, 0.2, 0.06)  # notes showing
    mk("loot_money_1", -21.2, 149.0, 0.0, -math.pi / 2)
    mk("loot_money_2", -21.2, 151.0, 0.0, -math.pi / 2)
    mk("loot_money_3", -24.0, 154.6)
    mk("chamber", -19.0, 150.0, 0.0, -math.pi / 2)
    lt("chamber", -22.0, 150.0, 2.6)


def details():
    # lamp brackets every ~24 m on the left wall, ammunition niches, chalk patches, drainage channel
    n = len(PATH)
    li = 0
    for i in range(n - 1):
        d, L = _dir(PATH[i], PATH[i + 1])
        nl = _left(d)
        a = Vector((*PATH[i], 0))
        k = 8.0
        while k < L - 4.0:
            p = a + d * k + nl * (W / 2 - 0.12)
            box(IRON, p.x, p.y, 2.05, 0.18, 0.18, 0.06)
            cyl(LAMP, p.x, p.y, 1.85, 0.2, 0.08, 6)
            lt("t%02d" % li, p.x - nl.x * 0.4, p.y - nl.y * 0.4, 2.0)
            li += 1
            k += 24.0
        k = 18.0
        while k < L - 6.0:
            p = a + d * k - nl * (W / 2 - 0.02)
            if abs(d.x) > 0.5:
                box(IRON_DK, p.x, p.y, 0.5, 0.9, 0.06, 0.9)
            else:
                box(IRON_DK, p.x, p.y, 0.5, 0.06, 0.9, 0.9)
            k += 30.0


def build():
    reset()
    tunnel()
    bulkhead("door_1", *DOORS["door_1"])
    bulkhead("door_2", *DOORS["door_2"])
    chamber()
    details()
    # portal markers: the sally port end (origin) and the Great Lines stair door at the far end
    mk("door_sally", 0.0, 0.7, 0.0, math.pi)
    mk("spawn_sally", 0.0, 2.0, 0.0, 0.0)
    mk("door_lines", 20.0, 259.3, 0.0, 0.0)
    mk("spawn_lines", 20.0, 258.0, 0.0, math.pi)
    for n, (x, y, yaw) in enumerate([(30.0, 80.0, 0.0), (-15.0, 165.0, math.pi), (-25.5, 151.5, -math.pi / 2)], 1):
        mk("guard_%d" % n, x, y, 0.0, yaw)
    for n, (x, y) in enumerate([(0.0, 40.0), (28.0, 46.0), (30.0, 110.0), (-13.0, 121.0), (-15.0, 186.0),
                                (18.0, 190.0), (20.0, 250.0)], 1):
        mk("soldier_%d" % n, x, y)
    return finish_interior("int_tunnels", cam=(0.15, -0.35, 1.0), lens=28, zoom=0.95)


if __name__ == "__main__":
    out = []
    try:
        out.append(build())
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
