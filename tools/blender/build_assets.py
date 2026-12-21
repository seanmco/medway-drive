# Medway Drive asset set modelled from the Gemini reference renders (docs/gemini): a Victorian yellow-stock
# terrace pair and end house, a 1930s semi pair, a Norman keep, a football stand with a floodlight pylon,
# and street props (guard railing, lamp column). Each is exported to assets/models/<name>.glb with a preview
# render in tools/blender/previews/<name>.png.
#
# Run: blender-launcher.exe --background --python tools/blender/build_assets.py [-- name name ...]
# Output and errors go to tools/blender/build_assets.log (the launcher drops stdout).
import bpy, math, os, sys, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, prism, poly, gable_roof, gable_end, hip_roof, bay_roof, cyl, arch, window, finish, reset

LOG = os.path.join(kit.HERE, "build_assets.log")
STOCK, RED, STONE, SLATE = "ch_stock_g", "ch_brick_red", "ch_ashlar_lt", "ch_slate"
POT, BLACK, WHITE = "#b4563c", "#1d1f21", "#efefeb"


# ------------------------------------------------------------------------------------- Victorian terrace

W, D, EAVE, RISE = 4.8, 8.6, 6.0, 2.7


def _canted_bay(cx, w_back=2.7, w_front=1.9, depth=0.75, top=3.0, pier=STOCK, frame=WHITE, roof=SLATE):
    """A ground-floor canted bay window on a wall at y=0 (front faces -y)."""
    hb, hf = w_back / 2, w_front / 2
    pts = [(cx - hb, 0.0), (cx - hf, -depth), (cx + hf, -depth), (cx + hb, 0.0)]
    prism(pier, pts, 0.0, 0.75)
    # stone sill, posts, lintel
    prism(STONE, [(cx - hb - 0.08, 0.05), (cx - hf - 0.06, -depth - 0.08), (cx + hf + 0.06, -depth - 0.08), (cx + hb + 0.08, 0.05)], 0.75, 0.87)
    prism(STONE, [(cx - hb - 0.08, 0.05), (cx - hf - 0.06, -depth - 0.08), (cx + hf + 0.06, -depth - 0.08), (cx + hb + 0.08, 0.05)], top - 0.3, top)
    for px, py in pts:
        box(STONE, px, py, 0.87, 0.2, 0.2, top - 0.3 - 0.87)
    # glass: front pane and the two canted sides
    window(cx, -depth, 0.87, w_front - 0.24, top - 0.3 - 0.87, frame=frame, bars=(1, 1), depth=0.06)
    for sgn in (-1, 1):
        ax, ay = cx + sgn * hb, 0.0
        bx, by = cx + sgn * hf, -depth
        mx, my = (ax + bx) / 2, (ay + by) / 2
        ang = math.atan2(by - ay, bx - ax)
        L = math.hypot(bx - ax, by - ay)
        box("#1b2228", mx, my, 0.87, L - 0.2, 0.05, top - 0.3 - 0.87, ang)
        box(frame, mx, my, 0.87 + (top - 1.17) / 2, L - 0.2, 0.07, 0.05, ang)
    bay_roof(roof, cx, 0.0, w_front, w_back, depth, top, 0.6)


def _victorian_house(s, x_off=0.0, door_inner=True, chimney=True):
    """One yellow-stock two-storey Victorian house, `s` = +1 east of the party wall at x_off, -1 west."""
    X = lambda u: x_off + s * u
    lo, hi = sorted((X(0), X(W)))
    box(STOCK, (lo + hi) / 2, D / 2, -0.4, hi - lo, D, EAVE + 0.4)
    # plinth, red brick string courses and the dentil eaves band
    box("#6d5a3e", (lo + hi) / 2, -0.03, -0.4, hi - lo, 0.08, 0.7)
    for z in (2.95, 5.15):
        box(RED, (lo + hi) / 2, -0.02, z, hi - lo, 0.06, 0.15)
    box(RED, (lo + hi) / 2, -0.06, EAVE - 0.45, hi - lo, 0.14, 0.45)
    box(STOCK, (lo + hi) / 2, -0.11, EAVE - 0.35, hi - lo, 0.06, 0.12)
    # door under a red brick arch with a stone keystone, fanlight and step
    dx = X(0.95 if door_inner else W - 0.95)
    box("tint_door", dx, -0.02, 0.15, 0.92, 0.03, 2.05)
    box("#1b2228", dx, -0.015, 2.2, 0.92, 0.02, 0.42)
    for e in (-1, 1):
        box(STONE, dx + e * 0.5, -0.04, 0.0, 0.1, 0.08, 2.25)
    arch(RED, dx, -0.02, 2.25, 0.5, 0.72, 0.1, 10)
    box(STONE, dx, -0.08, 2.62, 0.22, 0.1, 0.36)
    for e in (-1, 1):
        box(STONE, dx + e * 0.62, -0.06, 2.15, 0.34, 0.12, 0.12)
    box(STONE, dx, -0.25, 0.0, 1.2, 0.5, 0.15)
    # bay on the outer side, sash windows upstairs with stone sills and lintels
    bx = X(W - 1.75 if door_inner else 1.75)
    _canted_bay(bx)
    for wx in (bx, dx):
        window(wx, 0.0, 3.55, 0.95, 1.6, frame=WHITE, bars=(1, 1), sill=STONE)
        box(STONE, wx, -0.04, 5.17, 1.25, 0.1, 0.2)
    # rear outrigger (back addition) with its own pitched roof
    ox = X(W - 1.45 if door_inner else 1.45)
    box(STOCK, ox, D + 2.0, 0.0, 2.7, 4.0, 4.9)
    gable_roof(SLATE, ox - 1.35, ox + 1.35, D, D + 4.0, 4.9, 1.2, over=0.2, axis="y")
    gable_end(STOCK, D + 4.0, ox - 1.35, ox + 1.35, 4.9, 1.2, t=0.1, axis="y")
    # gutter and downpipe at the outer end
    box(BLACK, (lo + hi) / 2, -0.32, EAVE - 0.12, hi - lo, 0.14, 0.12)
    cyl(BLACK, X(W - 0.12), -0.12, 0.0, EAVE, 0.05, 8)
    # front garden: low wall with piers and stone caps, path, gravel, bins
    gy = -3.0
    gate = X(0.95 if door_inner else W - 0.95)
    for a, b in ((X(0.05), gate - s * 0.55), (gate + s * 0.55, X(W - 0.05))):
        a, b = sorted((a, b))
        if b - a > 0.1:
            box("tint_wall", (a + b) / 2, gy, -0.2, b - a, 0.23, 1.0)
            box(STONE, (a + b) / 2, gy, 0.8, b - a + 0.04, 0.3, 0.07)
    for px in (gate - s * 0.62, gate + s * 0.62, X(W - 0.12)):
        box("tint_wall", px, gy, -0.2, 0.36, 0.36, 1.25)
        box(STONE, px, gy, 1.05, 0.44, 0.44, 0.1)
    box("tint_wall", X(0.0), gy / 2, -0.2, 0.12, -gy, 0.95)
    box("ch_paving", gate, gy / 2, -0.05, 1.1, -gy, 0.07)
    box("#7c7466", (lo + hi) / 2 + s * 0.6, gy / 2 - 0.2, -0.06, hi - lo - 1.2, -gy - 0.6, 0.06)
    for i, col in enumerate(("tint_bin", "#2f6b35")):
        bxx = X(W - 0.65 - i * 0.68)
        box(col, bxx, gy + 0.65, 0.0, 0.58, 0.72, 1.0)
        box(col, bxx, gy + 0.62, 1.0, 0.62, 0.78, 0.06)
    if chimney:
        _stack(X(0.0), D * 0.5 + 0.2)


def _stack(x, y, z0=EAVE, rise=RISE, pots=4, brick=STOCK):
    h = z0 + rise + 1.1
    box(brick, x, y, z0, 0.75, 1.3, h - z0)
    for z in (h - 0.45, h - 0.18):
        box(RED, x, y, z, 0.85, 1.4, 0.12)
    for i in range(pots):
        cyl(POT, x, y - 0.45 + i * 0.3, h, 0.55, 0.11, 8, 0.09)


def terrace_pair():
    """Two mirrored Victorian terrace houses sharing a party wall and chimney stack, 9.6 m wide: repeat it
    every 9.6 m along a street. Fronts face -y, the party wall is at x=0."""
    _victorian_house(-1)
    _victorian_house(+1)
    gable_roof(SLATE, -W, W, 0.0, D, EAVE, RISE, over=0.35, xover=0.0)
    # party-wall upstands through the roof and the ridge tiles
    for x in (-W, 0.0, W):
        poly(STOCK, [(x - 0.12, -0.35, EAVE - 0.05), (x + 0.12, -0.35, EAVE - 0.05), (x + 0.12, D / 2, EAVE + RISE + 0.12), (x - 0.12, D / 2, EAVE + RISE + 0.12)],
             [(0, 1, 2, 3)])
    box(RED, 0.0, D / 2, EAVE + RISE - 0.05, 2 * W, 0.28, 0.16)
    for x in (-W * 0.5, W * 0.5):
        box(BLACK, x, D * 0.3, EAVE + RISE * 0.62, 0.45, 0.3, 0.25)   # roof vents
    return finish("terrace_pair", cam=(0.9, -1.4, 0.55))


def victorian_house():
    """An end-of-terrace Victorian house: the terrace house with a gable end wall, parapet and stack."""
    _victorian_house(+1, x_off=-W / 2, chimney=False)
    gable_roof(SLATE, -W / 2, W / 2, 0.0, D, EAVE, RISE, over=0.35, xover=0.0)
    for x in (-W / 2, W / 2):
        gable_end(STOCK, x, -0.35, D + 0.35, EAVE - 0.1, RISE + 0.1, t=0.35)
        box(STONE, x, -0.35, EAVE - 0.3, 0.5, 0.5, 0.3)
    _stack(-W / 2, D * 0.5 + 0.2, pots=2)
    box(RED, 0.0, D / 2, EAVE + RISE - 0.05, W, 0.28, 0.16)
    return finish("victorian_house", cam=(0.8, -1.4, 0.55))


# ------------------------------------------------------------------------------------------ 1930s semi

SW, SD, SE, SR = 7.0, 8.4, 5.4, 3.3


def _semi_house(s):
    X = lambda u: s * u
    lo, hi = sorted((X(0), X(SW)))
    cx = (lo + hi) / 2
    box(RED, cx, SD / 2, -0.4, hi - lo, SD, 3.2)                 # red brick ground floor
    box("ch_pebble", cx, SD / 2, 2.8, hi - lo - 0.001, SD - 0.001, SE - 2.8)  # roughcast first floor
    box("#e6e2d8", cx, -0.03, 2.75, hi - lo, 0.08, 0.1)           # bellcast bead between
    # two-storey bay on the outer side: canted below, square tile-hung panel, front gable over
    bx = X(SW - 2.1)
    _canted_bay(bx, w_back=2.8, w_front=2.1, depth=0.75, top=2.6, pier=RED, roof=RED)
    prism(RED, [(bx - 1.4, 0.0), (bx - 1.05, -0.75), (bx + 1.05, -0.75), (bx + 1.4, 0.0)], 2.6, 3.4)
    prism("ch_tile", [(bx - 1.45, 0.02), (bx - 1.1, -0.8), (bx + 1.1, -0.8), (bx + 1.45, 0.02)], 2.65, 3.35)
    prism("ch_pebble", [(bx - 1.4, 0.0), (bx - 1.4, -0.75), (bx + 1.4, -0.75), (bx + 1.4, 0.0)], 3.4, SE)
    window(bx, -0.75, 3.55, 2.5, 1.3, frame="#f4f4f2", bars=(2, 1), depth=0.05)
    gable_roof("ch_tile", bx - 1.6, bx + 1.6, -1.1, SD * 0.45, SE, 2.0, over=0.25, axis="y")
    gable_end("ch_tile", -0.78, bx - 1.45, bx + 1.45, SE, 1.85, t=0.06, axis="y")
    for e in (-1, 1):  # white bargeboards
        poly(WHITE, [(bx + e * 1.75, -1.05, SE - 0.12), (bx + e * 1.75, -1.25, SE - 0.12), (bx, -1.25, SE + 2.05), (bx, -1.05, SE + 2.05)], [(0, 1, 2, 3)])
    # porch canopy on brackets, front door, side window
    dx = X(1.3)
    box("tint_door", dx, -0.02, 0.1, 0.92, 0.03, 2.05)
    box("#1b2228", dx + s * 0.75, -0.015, 0.9, 0.35, 0.02, 1.2)
    box(WHITE, dx, -0.55, 2.35, 1.9, 1.1, 0.12)
    hip_roof("ch_tile", dx - 0.95, dx + 0.95, -1.1, 0.0, 2.47, 0.55, over=0.05)
    for e in (-1, 1):
        box(WHITE, dx + e * 0.85, -0.5, 1.9, 0.08, 0.5, 0.08)
    box("ch_conc", dx, -0.6, -0.05, 1.5, 1.2, 0.17)
    window(X(1.4), 0.0, 3.4, 1.1, 1.25, frame="#f4f4f2", bars=(1, 1), sill=RED)
    # side windows on the outer flank
    for z in (0.9, 3.5):
        box("#1b2228", X(SW) + s * 0.02, 3.0, z, 0.05, 0.9, 1.15)
        box(WHITE, X(SW) + s * 0.04, 3.0, z - 0.06, 0.06, 1.0, 0.06)
    # gutters, downpipes, rear
    box(BLACK, cx, -0.32, SE - 0.12, hi - lo, 0.14, 0.12)
    cyl(BLACK, X(SW - 3.6), -0.08, 0.0, SE, 0.05, 8)
    # front garden: low red brick wall with hedge, lawn, concrete drive down the outer side, fence, bins
    gy = -5.5
    box("tint_wall", X(SW - 1.6) - s * 1.6, gy, -0.2, 3.2, 0.23, 0.95)
    box(STONE, X(SW - 1.6) - s * 1.6, gy, 0.75, 3.25, 0.28, 0.07)
    box("#3e5f2e", X(SW - 1.6) - s * 1.6, gy + 0.55, -0.1, 3.0, 0.8, 1.4)
    box("ch_lawn", X(SW / 2) - s * 0.7, gy / 2 - 0.4, -0.06, SW - 4.4, -gy - 1.9, 0.08)
    box("ch_conc", X(0.9), gy / 2 - 0.4, -0.06, 1.2, -gy - 0.7, 0.08)
    box("ch_conc", X(SW + 1.3), SD / 2 + gy / 2, -0.06, 2.6, SD - gy, 0.08)
    for i in range(3):
        box("#7a5a3a", X(SW + 2.55), SD * 0.55 + i * 1.8, 0.0, 0.06, 1.8, 1.8)
        box("#9a958c", X(SW + 2.55), SD * 0.55 + i * 1.8 - 0.9, 0.0, 0.12, 0.12, 1.9)
    box("tint_bin", X(SW + 0.6), 0.8, 0.0, 0.58, 0.72, 1.06)
    box("#2d3136", X(SW + 0.6), 1.6, 0.0, 0.58, 0.72, 1.06)


def semi_pair():
    """A 1930s semi-detached pair, 14 m across, hipped clay-tile roof with a shared central stack."""
    _semi_house(-1)
    _semi_house(+1)
    hip_roof("ch_tile", -SW, SW, 0.0, SD, SE, SR, over=0.35)
    _stack(0.0, SD * 0.5, z0=SE, rise=SR, pots=4, brick=RED)
    return finish("semi_pair", cam=(1.0, -1.45, 0.6))


# ------------------------------------------------------------------------------------------- Norman keep

def _crenel(x0, y0, x1, y1, z, key, merlon=0.9, gap=0.7, h=1.1, t=0.7):
    L = math.hypot(x1 - x0, y1 - y0)
    ux, uy = (x1 - x0) / L, (y1 - y0) / L
    ang = math.atan2(uy, ux)
    box(key, (x0 + x1) / 2, (y0 + y1) / 2, z, L, t, 0.6, ang)
    n = int(L / (merlon + gap))
    pad = (L - n * (merlon + gap) + gap) / 2
    for i in range(n):
        u = pad + i * (merlon + gap) + merlon / 2
        box(key, x0 + ux * u, y0 + uy * u, z + 0.6, merlon, t, h, ang)


def _slit(x, y, z, face, h=1.1):
    """Arrow slit / narrow window on a face: face is 'n','s','e','w'."""
    if face in "ns":
        box("#1a1714", x, y, z, 0.18, 0.2, h)
    else:
        box("#1a1714", x, y, z, 0.2, 0.18, h)


def _arched_window(x, y, z, face, w=1.0, h=1.6):
    """Round-headed window with a dressed stone surround, on the south (-y) or north (+y) face, or east/west."""
    if face in "sn":
        sgn = -1 if face == "s" else 1
        box("#1a1714", x, y, z, w, 0.3, h)
        arch("ch_greystone", x, y - sgn * 0.05 if sgn < 0 else y + 0.2, z + h, w / 2, w / 2 + 0.25, 0.25, 8)
        box("#1a1714", x, y, z + h, w * 0.7, 0.3, w * 0.35)
        for e in (-1, 1):
            box("ch_greystone", x + e * (w / 2 + 0.12), y - sgn * 0.02, z, 0.25, 0.3, h)
    else:
        box("#1a1714", x, y, z, 0.3, w, h + w * 0.3)


def castle_keep():
    """A square Norman keep in Kentish ragstone like Rochester's: 21.3 m square, corner turrets rising
    above the battlements (one round), pilaster buttresses, a forebuilding with an open stair on the north
    side, arched upper windows and arrow slits. Centred at the origin, front (forebuilding) toward -y."""
    S, H, TH = 21.3, 30.0, 34.0
    h = S / 2
    RAG, DRESS = "ch_rag", "ch_greystone"
    prism(RAG, [(-h - 0.6, -h - 0.6), (h + 0.6, -h - 0.6), (h + 0.6, h + 0.6), (-h - 0.6, h + 0.6)], -1.0, 1.6)  # battered plinth
    box(RAG, 0, 0, 1.6, S, S, H - 1.6)
    box("#5a564c", 0, 0, H - 0.05, S - 1.4, S - 1.4, 0.1)
    # corner turrets: three square, the south-east one round (rebuilt after the 1215 siege)
    for cx, cy in ((-h, -h), (h, h), (-h, h)):
        box(RAG, cx, cy, 0.0, 5.6, 5.6, TH)
        for (a, b), (c, d) in (((cx - 2.8, cy - 2.8), (cx + 2.8, cy - 2.8)), ((cx + 2.8, cy - 2.8), (cx + 2.8, cy + 2.8)),
                               ((cx + 2.8, cy + 2.8), (cx - 2.8, cy + 2.8)), ((cx - 2.8, cy + 2.8), (cx - 2.8, cy - 2.8))):
            _crenel(a, b, c, d, TH, RAG, 0.8, 0.6, 1.0, 0.6)
        for z in (7, 14, 21, 28):
            _slit(cx + (2.85 if cx > 0 else -2.85), cy, z, "e")
    cyl(RAG, h, -h, 0.0, TH, 3.2, 20)
    for i in range(12):
        a = math.tau * i / 12
        box(RAG, h + math.cos(a) * 3.0, -h + math.sin(a) * 3.0, TH, 0.8, 0.6, 1.1, a + math.pi / 2)
    for z in (7, 14, 21, 28):
        _slit(h + 3.2 * 0.7, -h - 3.2 * 0.72, z, "s")
    # pilaster buttresses mid-face and battlements between the turrets
    for e in (-1, 1):
        box(DRESS, e * 3.5, -h - 0.35, 1.6, 1.6, 0.7, H - 1.6)
        box(DRESS, e * 3.5, h + 0.35, 1.6, 1.6, 0.7, H - 1.6)
        box(DRESS, -h - 0.35, e * 3.5, 1.6, 0.7, 1.6, H - 1.6)
        box(DRESS, h + 0.35, e * 3.5, 1.6, 0.7, 1.6, H - 1.6)
    for (a, b), (c, d) in (((-h + 2.8, -h), (h - 3.2, -h)), ((h, -h + 3.2), (h, h - 2.8)), ((h - 2.8, h), (-h + 2.8, h)), ((-h, h - 2.8), (-h, -h + 2.8))):
        _crenel(a, b, c, d, H, RAG)
    # windows: big round-headed openings on the upper (state) floors, slits lower down
    for face in "sn":
        y = -h - 0.05 if face == "s" else h + 0.05
        for x in (-6.5, 0.0, 6.5):
            _arched_window(x, y, 17.0, face, 1.3, 2.4)
            _arched_window(x, y, 23.5, face, 1.0, 1.8)
            _slit(x, y, 9.0, face)
            _slit(x, y, 4.5, face, 0.9)
    for face, x in (("e", h + 0.05), ("w", -h - 0.05)):
        for y in (-6.5, 0.0, 6.5):
            _arched_window(x, y, 17.0, face, 1.3, 2.4)
            _slit(x, y, 9.0, face)
            _slit(x, y, 23.5, face, 1.6)
    # forebuilding on the south (-y) face with the stair climbing to its arched door
    fx0, fx1, fy0, fy1 = -h + 0.5, -h + 9.5, -h - 7.0, -h
    box(RAG, (fx0 + fx1) / 2, (fy0 + fy1) / 2, 0.0, fx1 - fx0, fy1 - fy0, 16.0)
    for (a, b), (c, d) in (((fx0, fy0), (fx1, fy0)), ((fx1, fy0), (fx1, fy1 - 0.5)), ((fx0, fy1 - 0.5), (fx0, fy0))):
        _crenel(a, b, c, d, 16.0, RAG, 0.8, 0.6, 1.0, 0.6)
    for x in (fx0 + 2.2, fx0 + 4.5, fx0 + 6.8):
        _slit(x, fy0 - 0.05, 11.0, "s")
        _slit(x, fy0 - 0.05, 6.0, "s")
    # door at the top of the stair on the forebuilding's east side, stair running down to the south
    box("#4a2f1e", fx1 + 0.05, fy0 + 2.0, 6.2, 0.2, 1.6, 2.4)
    sx = fx1 + 1.0
    n = 20
    for i in range(n):
        z = 6.2 * (i + 1) / n
        y = fy0 + 0.9 - (n - 1 - i) * 0.33
        box(DRESS, sx, y, 0.0, 2.0, 0.33, z)
    poly(RAG, [(sx + 1.0, fy0 + 1.1, 7.3), (sx + 1.3, fy0 + 1.1, 7.3), (sx + 1.3, fy0 + 1.1 - n * 0.33, 1.1), (sx + 1.0, fy0 + 1.1 - n * 0.33, 1.1),
               (sx + 1.0, fy0 + 1.1, 0.0), (sx + 1.3, fy0 + 1.1, 0.0), (sx + 1.3, fy0 + 1.1 - n * 0.33, 0.0), (sx + 1.0, fy0 + 1.1 - n * 0.33, 0.0)],
         [(0, 1, 2, 3), (4, 7, 6, 5), (1, 5, 6, 2), (0, 3, 7, 4), (0, 4, 5, 1), (3, 2, 6, 7)])
    box("#7b725f", 0, 0, -1.0, S + 14, S + 18, 1.0)
    return finish("castle_keep", cam=(0.9, -1.2, 0.75), lens=45)


# ----------------------------------------------------------------------------------------- football stand

def football_stand():
    """A covered seated stand 60 m long in the style of a lower-league ground: brick and stock-brick base,
    blue steel frame and X-braced cladding behind, 14 rows of blue seats on a concrete rake, a cantilever
    sheet roof on lattice trusses, and two dugouts. The pitch side faces -y; the back wall is at y=0."""
    L, BLUE, CLAD = 60.0, "#2f62a3", "ch_sheet_lt"
    hx = L / 2
    rows, tread, riser, z0, yfront = 14, 0.8, 0.4, 1.3, -14.0
    # back block: red brick below, stock brick above, cladding on the upper storey
    box(RED, 0, 1.5, 0.0, L, 3.0, 2.2)
    box(STOCK, 0, 1.5, 2.2, L, 3.0, 4.2)
    box(CLAD, 0, 1.5, 6.4, L, 3.0, 6.6)
    box("#9aa0a6", 0, 1.5, 13.0, L, 3.0, 0.3)
    for i in range(11):
        x = -hx + i * (L / 10)
        box(BLUE, x, 3.05, 0.0, 0.45, 0.4, 13.2)
    for z in (2.2, 6.4, 13.0):
        box(BLUE, 0, 3.05, z - 0.15, L, 0.35, 0.3)
    for i in range(10):     # X bracing on the cladding
        x = -hx + (i + 0.5) * (L / 10)
        for e in (-1, 1):
            kit.beam(BLUE, (x - e * 2.8, 3.12, 6.6), (x + e * 2.8, 3.12, 12.8), 0.2, 0.12)
    # doors and windows on the back
    for i in range(6):
        x = -hx + 5 + i * 10
        box("#5f6468", x, 3.02, 0.0, 1.6, 0.06, 2.3)
        box("#1b2228", x + 3.5, 3.02, 3.4, 1.4, 0.06, 0.6)
    # the rake: stepped concrete with a row of seats on each step, aisles every 10 m
    for r in range(rows):
        y = yfront + r * tread
        z = z0 + r * riser
        box("ch_conc", 0, y + tread / 2, 0.0, L, tread, z)
        seat = "#ffffff" if (r in (5, 6, 7)) else "#2a56b0"
        for a in range(6):
            xa = -hx + 1.0 + a * 10
            box(seat, xa + 4.5, y + 0.35, z, 8.6, 0.45, 0.42)
            box(seat, xa + 4.5, y + 0.6, z + 0.3, 8.6, 0.08, 0.45)
        for a in range(7):
            box("#d9b730", -hx + 0.5 + a * 10, y + tread / 2, z - 0.005, 0.9, tread, 0.02)
    box("ch_conc", 0, yfront - 0.6, 0.0, L, 1.2, z0 + 0.1)        # front wall
    # side walls of the rake
    for e in (-1, 1):
        poly(CLAD, [(e * hx, yfront - 1.2, 0), (e * hx, 0, 0), (e * hx, 0, 13.0), (e * hx, yfront + 3, 12.4), (e * hx, yfront - 1.2, z0 + 0.1)],
             [(0, 1, 2, 3, 4)] if e < 0 else [(4, 3, 2, 1, 0)])
    # roof: sheet deck sloping slightly down to the front, lattice trusses under it, blue fascia
    zr0, zr1, yr = 13.3, 12.4, yfront - 3.0
    poly(CLAD, [(-hx - 0.3, 3.2, zr0), (hx + 0.3, 3.2, zr0), (hx + 0.3, yr, zr1), (-hx - 0.3, yr, zr1),
                (-hx - 0.3, 3.2, zr0 - 0.12), (hx + 0.3, 3.2, zr0 - 0.12), (hx + 0.3, yr, zr1 - 0.12), (-hx - 0.3, yr, zr1 - 0.12)],
         [(0, 3, 2, 1), (4, 5, 6, 7), (3, 7, 6, 2), (0, 1, 5, 4)])
    box(BLUE, 0, yr - 0.1, zr1 - 0.7, L + 0.6, 0.25, 0.8)
    for i in range(7):
        x = -hx + i * (L / 6)
        n = 9
        for j in range(n + 1):
            yy = 3.0 + (yr - 3.0) * j / n
            zt = zr0 + (zr1 - zr0) * j / n
            box("#8c939a", x, yy, zt - 1.7, 0.12, 0.12, 1.6)
        for zz, dz in ((0.25, 0.0), (1.7, 0.0)):
            o = poly("#8c939a", [(x - 0.08, 3.0, zr0 - zz), (x + 0.08, 3.0, zr0 - zz), (x + 0.08, yr, zr1 - zz), (x - 0.08, yr, zr1 - zz),
                                 (x - 0.08, 3.0, zr0 - zz - 0.14), (x + 0.08, 3.0, zr0 - zz - 0.14), (x + 0.08, yr, zr1 - zz - 0.14), (x - 0.08, yr, zr1 - zz - 0.14)],
                     [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
    # dugouts
    for x in (-6.0, 6.0):
        box("#dcdcdc", x, yfront - 2.6, 0.0, 4.0, 1.2, 0.5)
        kit.beam("#1b3f80", (x - 2.0, yfront - 2.5, 0.5), (x + 2.0, yfront - 2.5, 0.5), 0.95, verts=14)
    box("ch_conc", 0, -6.0, -0.4, L + 4, 22.0, 0.4)
    return finish("football_stand", cam=(0.75, -1.3, 0.6), lens=40)


def floodlight():
    """A lattice floodlight pylon, 32 m, with a 4 x 5 lamp head facing -y."""
    H, galv = 32.0, "#9aa1a6"
    n = 16
    for e in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        v = []
        for (rr, zz) in ((1.2, 0.0), (0.5, H)):
            for (dx, dy) in ((-0.07, -0.07), (0.07, -0.07), (0.07, 0.07), (-0.07, 0.07)):
                v.append((e[0] * rr + dx, e[1] * rr + dy, zz))
        poly(galv, v, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)])
    for i in range(n):
        z = H * i / n
        r = 1.2 - 0.7 * i / n
        for (ax, ay, bx, by) in ((-r, -r, r, -r), (r, -r, r, r), (r, r, -r, r), (-r, r, -r, -r)):
            box(galv, (ax + bx) / 2, (ay + by) / 2, z, abs(bx - ax) + 0.08, abs(by - ay) + 0.08, 0.07)
    box(galv, 0, 0, H - 0.3, 3.4, 1.6, 0.15)
    box(galv, 0, 0.3, H, 3.4, 0.2, 2.8)
    for i in range(5):
        for j in range(4):
            box("#2b2f33", -1.36 + i * 0.68, -0.05, H + 0.2 + j * 0.65, 0.6, 0.4, 0.55)
            box("#f4f1df", -1.36 + i * 0.68, -0.26, H + 0.25 + j * 0.65, 0.5, 0.02, 0.45)
    box("ch_conc", 0, 0, -0.5, 3.4, 3.4, 0.7)
    return finish("floodlight", cam=(0.8, -1.3, 0.25), lens=50)


# ---------------------------------------------------------------------------------------------- props

def guard_railing():
    """2 m bay of galvanised pedestrian guard railing (vertical bars, top and bottom rails, end post)."""
    g = "#a7adb1"
    box(g, -0.97, 0, 0.0, 0.07, 0.07, 1.1)
    box(g, 0.0, 0, 1.03, 2.0, 0.06, 0.06)
    box(g, 0.0, 0, 0.12, 2.0, 0.05, 0.05)
    box(g, 0.0, 0, 0.9, 2.0, 0.04, 0.04)
    for i in range(16):
        box(g, -0.88 + i * 0.118, 0, 0.12, 0.02, 0.02, 0.92)
    return finish("guard_railing", cam=(0.5, -1.4, 0.45), lens=50)


def lamp_column():
    """8 m swan-neck steel street lighting column with a flat LED lantern, arm reaching toward -y."""
    g = "#a3a9ad"
    cyl(g, 0, 0, 0.0, 6.6, 0.085, 12, 0.07)
    cyl(g, 0, 0, 0.0, 1.6, 0.11, 12)
    n = 10
    r = 0.9
    for i in range(n):
        a0 = math.pi * 0.5 * i / n
        a1 = math.pi * 0.5 * (i + 1) / n
        y0, z0 = -r + r * math.cos(a0), 6.6 + r * math.sin(a0)
        y1, z1 = -r + r * math.cos(a1), 6.6 + r * math.sin(a1)
        kit.beam(g, (0, y0, z0), (0, y1, z1), 0.065, verts=10)
    box(g, 0, -r - 0.4, 6.6 + r - 0.05, 0.08, 0.9, 0.08)
    box("#7f868b", 0, -r - 1.1, 6.6 + r - 0.12, 0.34, 0.75, 0.12)
    box("#f7f3dc", 0, -r - 1.1, 6.6 + r - 0.13, 0.28, 0.6, 0.01)
    return finish("lamp_column", cam=(1.2, -0.9, 0.35), lens=45)


ALL = [terrace_pair, victorian_house, semi_pair, castle_keep, football_stand, floodlight, guard_railing, lamp_column]

if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    lines = []
    for fn in ALL:
        if want and fn.__name__ not in want:
            continue
        try:
            reset()
            lines.append(fn())
        except Exception:
            lines.append("%s FAILED\n%s" % (fn.__name__, traceback.format_exc()))
        with open(LOG, "w") as f:
            f.write("\n".join(lines) + "\n")
    with open(LOG, "a") as f:
        f.write("DONE\n")
