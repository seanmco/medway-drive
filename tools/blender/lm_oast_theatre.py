# The Oast Theatre (Oasthouse Theatre), Stratford Lane, Rainham: a 19th-century Kent oast in red-brown
# brick, now the theatre. A long two-storey stowage fronting the lane under a hipped slate roof, a lower
# hipped block on its south end, and two square kilns on the east (back) side, each under a steep tiled
# pyramid carrying a white weatherboarded cowl with its fan board. Built on the mapped OpenStreetMap outline
# (tile t_5_3, "Oasthouse Theatre": two 7 m square kilns, so square kilns, not the round one in the Gemini
# picture) for Medway Drive.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_oast_theatre.py
# (log: tools/blender/oast_theatre.log)
# Modelled in a local frame: x = u along the lane wall (north -> south, game (-0.372, 0.928)),
# y = e away from the lane (game (0.928, 0.372)), then turned onto that bearing:
# Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, hip_roof, poly, cyl, finish, reset

LOG = os.path.join(kit.HERE, "oast_theatre.log")

OX, OZ, Y0 = 5656.9, 3075.5, 37.7
_a = Vector((-0.372, 0.928)).normalized()          # u in game (x, z)
AU = (_a.x, _a.y)
AE = (_a.y, -_a.x)                                  # e in game (x, z): 90 deg clockwise from u seen from above
# local (u, e) -> Blender (x, y) = (gx, -gz)
ROT = Matrix(((AU[0], AE[0], 0, 0), (-AU[1], -AE[1], 0, 0), (0, 0, 1, 0), (0, 0, 0, 1)))
CAM = tuple(float(c) for c in os.environ.get("OT_CAM", "0.55,-1.0,0.45").split(","))   # local direction

BRICK, PLINTH, HEAD = "ch_brick_old", "ch_brick_old", "ch_brick_red"
SLATE, TILE, GLASS = "ch_slate", "ch_tile", "glass"
WHITE, FRAME, DOOR, DARK, PIPE, RIDGE = "#eeeeea", "#e8e6df", "#24303c", "#1a1a1a", "#3a3a3a", "#3c3f44"

# plan (local metres)
W0, W1 = 1.6, 13.2           # stowage lane wall (kept 1.6 m in from the mapped line: Stratford Lane runs on it) / back wall
L = 35.4                     # stowage length
EAVE, RISE = 6.4, 2.4
KILNS = ((0.0, 7.3, 20.0), (24.5, 31.6, 20.3))     # x0, x1, outer y (back wall at W1)
K_EAVE, K_TOP = 7.2, 14.0
EXT = (31.6, 37.7, 5.3, 16.9)                       # south block
X_EAVE, X_RISE = 4.6, 2.0

_TER = {}


def ground(x, z):
    """The game's ground height at game (x, z): same files and bilinear sampling as scripts/terrain.gd."""
    import gzip, json, struct
    if "info" not in _TER:
        with open(os.path.join(kit.ROOT, "data", "terrain", "terrain.json")) as f:
            _TER["info"] = json.load(f)
    res, n = float(_TER["info"]["res"]), int(_TER["info"]["n"])
    i, j = math.floor(x / 1000.0), math.floor(z / 1000.0)
    if (i, j) not in _TER:
        p = os.path.join(kit.ROOT, "data", "terrain", "h_%d_%d.bin" % (i, j))
        raw = gzip.decompress(open(p, "rb").read()) if os.path.exists(p) else b""
        _TER[(i, j)] = [v * 0.1 for v in struct.unpack("<%dh" % (len(raw) // 2), raw)]
    h = _TER[(i, j)]
    if not h:
        return Y0
    fx, fz = (x - i * 1000.0) / res, (z - j * 1000.0) / res
    a, b = min(max(math.floor(fx), 0), n - 2), min(max(math.floor(fz), 0), n - 2)
    tx, tz = min(max(fx - a, 0.0), 1.0), min(max(fz - b, 0.0), 1.0)
    k = b * n + a
    return (h[k] * (1 - tx) + h[k + 1] * tx) * (1 - tz) + (h[k + n] * (1 - tx) + h[k + n + 1] * tx) * tz


def gl(u, e):
    """Game ground above Y0 at local (u, e). The site climbs ~1.5 m from the kilns (Y0) to the south end of
    the lane front, so the floor and doors are set on it rather than on Y0."""
    return ground(OX + u * AU[0] + e * AE[0], OZ + u * AU[1] + e * AE[1]) - Y0


# ground floor level of the stowage and south block: the lane ground at the entrance (about 0.95 above Y0)
F = round(gl(17.7, W0 - 0.5), 2)


def slab(key, face, f, pts, o0, o1):
    """A flat piece lying on a wall face: `pts` are (along, height) points on the face plane at `f`; it stands
    from o0 to o1 metres out of the wall. face: N (+y), S (-y, the lane), E (+x, south), W (-x, north)."""
    def P(t, z, o):
        if face == "N":
            return (t, f + o, z)
        if face == "S":
            return (t, f - o, z)
        if face == "E":
            return (f + o, t, z)
        return (f - o, t, z)
    bm = bmesh.new()
    a = [bm.verts.new(P(t, z, o0)) for t, z in pts]
    b = [bm.verts.new(P(t, z, o1)) for t, z in pts]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([a[i], a[j], b[j], b[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return kit._obj("slab", bm, key)


def rect(key, face, f, c, z0, w, h, o0, o1):
    return slab(key, face, f, [(c - w / 2, z0), (c + w / 2, z0), (c + w / 2, z0 + h), (c - w / 2, z0 + h)], o0, o1)


def casement(face, f, c, z0, w, h, nx=1, nz=1, head=HEAD):
    """White-framed window: glass just proud of the wall, frame and glazing bars over it, brick head, white sill."""
    rect(GLASS, face, f, c, z0, w, h, 0.0, 0.03)
    t = 0.08
    for dc in (-w / 2 + t / 2, w / 2 - t / 2):
        rect(FRAME, face, f, c + dc, z0, t, h, 0.03, 0.08)
    for zz in (z0, z0 + h - t):
        rect(FRAME, face, f, c, zz, w, t, 0.03, 0.08)
    for i in range(1, nx + 1):
        rect(FRAME, face, f, c - w / 2 + w * i / (nx + 1), z0, 0.05, h, 0.03, 0.07)
    for i in range(1, nz + 1):
        rect(FRAME, face, f, c, z0 + h * i / (nz + 1) - 0.025, w, 0.05, 0.03, 0.07)
    if head:
        rect(head, face, f, c, z0 + h, w + 0.3, 0.24, 0.0, 0.05)      # red brick head
    rect(WHITE, face, f, c, z0 - 0.09, w + 0.2, 0.09, 0.0, 0.1)       # sill


def door(face, f, c, w, h, key=DOOR, glazed=False, z0=0.0):
    rect(FRAME, face, f, c, z0, w + 0.16, h + 0.08, 0.0, 0.04)
    rect(GLASS if glazed else key, face, f, c, z0, w, h, 0.04, 0.07)
    if glazed:
        rect(FRAME, face, f, c, z0, 0.08, h, 0.07, 0.1)
        rect(FRAME, face, f, c, z0 + 0.95, w, 0.1, 0.07, 0.1)
    rect(HEAD, face, f, c, z0 + h + 0.08, w + 0.4, 0.24, 0.0, 0.05)


def pyramid(key, x0, x1, y0, y1, zb, zt, top_half, over=0.3):
    """Steep kiln roof: square base overhanging by `over`, cut off at zt in a small square for the cowl."""
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 + over, (y1 - y0) / 2 + over
    k = (zt - zb) / (min(hx, hy) - over - top_half)
    ze = zb - over * k
    v = [(cx - hx, cy - hy, ze), (cx + hx, cy - hy, ze), (cx + hx, cy + hy, ze), (cx - hx, cy + hy, ze),
         (cx - top_half, cy - top_half, zt), (cx + top_half, cy - top_half, zt),
         (cx + top_half, cy + top_half, zt), (cx - top_half, cy + top_half, zt)]
    f = [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7), (3, 2, 1, 0)]
    poly(key, v, f)
    for i in range(4):                                                 # hip cappings
        beam(key, v[i], v[4 + i], 0.16)


def cowl(cx, cy, z):
    """White weatherboarded cowl on its frame: drum, conical cap, open side (facing -x) and the fan board."""
    box(WHITE, cx, cy, z - 0.05, 1.0, 1.0, 0.25)                      # curb on the roof top
    cyl(WHITE, cx, cy, z + 0.2, 2.0, 0.9, verts=12)
    cyl(WHITE, cx, cy, z + 2.2, 1.1, 0.95, verts=12, r_top=0.12)
    box(DARK, cx - 0.84, cy, z + 0.4, 0.14, 1.2, 1.6)                  # the open mouth
    for dy in (-0.65, 0.65):                                           # cheeks either side of the mouth
        box(WHITE, cx - 0.98, cy + dy, z + 0.2, 0.22, 0.07, 2.05)
    box(WHITE, cx + 2.0, cy, z + 1.65, 2.3, 0.08, 0.8)                 # fan (vane) board behind
    beam(WHITE, (cx + 0.8, cy, z + 1.6), (cx + 3.0, cy, z + 1.75), 0.06)  # its stay
    cyl("#2b2b2b", cx, cy, z + 3.25, 0.6, 0.035, verts=6)               # finial rod


def build():
    reset()
    # ---------------- stowage: two storeys, hipped slate roof
    cy = (W0 + W1) / 2
    box(BRICK, L / 2, cy, -1.2, L, W1 - W0, EAVE + 1.2)
    box(PLINTH, L / 2, cy, -1.2, L + 0.12, W1 - W0 + 0.12, F + 1.65)     # dark brick plinth to floor + 0.45
    box(HEAD, L / 2, cy, F + 2.7, L + 0.08, W1 - W0 + 0.08, 0.2)         # floor band
    box(WHITE, L / 2, cy, 6.12, L + 0.6, W1 - W0 + 0.6, 0.2)             # white eaves fascia
    over = 0.35
    hip_roof(SLATE, 0.0, L, W0, W1, EAVE, RISE, over=over)
    h = (W1 - W0 + 2 * over) / 2
    ze = EAVE - over * RISE / h
    r0, r1 = (-over + h, cy, EAVE + RISE), (L + over - h, cy, EAVE + RISE)
    beam(RIDGE, r0, r1, 0.22)
    for c, r in (((-over, W0 - over), r0), ((-over, W1 + over), r0), ((L + over, W0 - over), r1), ((L + over, W1 + over), r1)):
        beam(RIDGE, (c[0], c[1], ze + 0.05), r, 0.16)

    # lane front (S face at y = W0): seven bays, entrance with a canopy in the middle one
    bays = [3.0 + i * 4.9 for i in range(7)]
    G1, G2 = F + 0.95, F + 3.2                                          # ground / upper floor sill levels
    for i, x in enumerate(bays):
        if i != 3:
            casement("S", W0, x, G1, 1.2, 1.4, nx=1, nz=1)
        casement("S", W0, x, G2, 1.2, 1.3, nx=1, nz=1)
    door("S", W0, 17.7, 2.0, 2.3, glazed=True, z0=F)
    box(WHITE, 17.7, W0 - 0.65, F + 2.42, 3.4, 1.3, 0.16)               # flat canopy
    box("#1f2a44", 17.7, W0 - 1.31, F + 2.35, 3.4, 0.05, 0.3)           # its dark name fascia
    for dx in (-1.4, 1.4):
        beam(WHITE, (17.7 + dx, W0 - 0.02, F + 1.7), (17.7 + dx, W0 - 1.1, F + 2.42), 0.07)
    # north end (W face at x = 0) and south end above the south block (E face at x = L)
    for y in (4.6, 10.2):
        casement("W", 0.0, y, G1, 1.2, 1.4)
        casement("W", 0.0, y, G2, 1.2, 1.3)
    casement("E", L, 3.45, G2, 1.0, 1.3)
    casement("E", L, 3.45, G1, 1.0, 1.4)
    # back (N face at y = W1) between the kilns
    for x in (11.0, 15.6, 20.2):
        casement("N", W1, x, G2, 1.2, 1.3)
    for x in (11.0, 20.2):
        casement("N", W1, x, G1, 1.2, 1.4)
    door("N", W1, 15.6, 1.6, 2.2, z0=round(gl(15.6, W1 + 0.6), 2))   # back door at the yard's (lower) ground
    # downpipes
    for x, y, fc in ((0.15, W0 - 0.1, 0), (L - 0.15, W0 - 0.1, 0), (7.6, W1 + 0.1, 0), (24.2, W1 + 0.1, 0)):
        box(PIPE, x, y, 0.0, 0.09, 0.09, 6.2)

    # ---------------- south block: one tall storey under a hipped slate roof
    x0, x1, y0, y1 = EXT
    box(BRICK, (x0 + x1) / 2, (y0 + y1) / 2, -1.2, x1 - x0, y1 - y0, X_EAVE + 1.2)
    box(PLINTH, (x0 + x1) / 2, (y0 + y1) / 2, -1.2, x1 - x0 + 0.12, y1 - y0 + 0.12, F + 1.65)
    box(WHITE, (x0 + x1) / 2, (y0 + y1) / 2, X_EAVE - 0.26, x1 - x0 + 0.5, y1 - y0 + 0.5, 0.2)
    hip_roof(SLATE, x0, x1, y0, y1, X_EAVE, X_RISE, over=0.3)
    hx = (x1 - x0 + 0.6) / 2
    # ridge capping only where the ridge comes out of the stowage's back slope (it ran on inside that roof)
    y_out = W1 + over - (X_EAVE + X_RISE + 0.1 - ze) * h / RISE - 0.15
    beam(RIDGE, ((x0 + x1) / 2, y_out, X_EAVE + X_RISE), ((x0 + x1) / 2, y1 + 0.3 - hx, X_EAVE + X_RISE), 0.2)
    for y in (9.0, 12.4, 15.2):
        casement("E", x1, y, F + 0.6, 1.2, 1.7)
    door("E", x1, 6.6, 1.5, 2.2, z0=round(gl(x1 + 0.6, 6.6), 2))      # fire exit, at the ground outside it
    casement("N", y1, 34.65, F + 0.6, 1.2, 1.7)
    casement("S", y0, 36.6, F + 0.8, 1.0, 1.4)

    # ---------------- the two square kilns on the back
    for kx0, kx1, ky1 in KILNS:
        kcx, kcy = (kx0 + kx1) / 2, (W1 + ky1) / 2
        box(BRICK, kcx, kcy, -1.2, kx1 - kx0, ky1 - W1, K_EAVE + 1.2)
        box(PLINTH, kcx, kcy, -1.2, kx1 - kx0 + 0.12, ky1 - W1 + 0.12, 1.65)
        box(HEAD, kcx, kcy, K_EAVE - 0.45, kx1 - kx0 + 0.16, ky1 - W1 + 0.16, 0.3)   # corbelled brick eaves
        box(WHITE, kcx, kcy, K_EAVE - 0.15, kx1 - kx0 + 0.5, ky1 - W1 + 0.5, 0.18)
        pyramid(TILE, kx0, kx1, W1, ky1, K_EAVE, K_TOP, 0.45, over=0.3)
        cowl(kcx, kcy, K_TOP)
        casement("N", ky1, kcx, 1.1, 0.9, 1.1, nx=0, nz=0)            # small kiln lights
        casement("N", ky1, kcx, 4.4, 0.9, 1.1, nx=0, nz=0)
    casement("W", 0.0, 16.6, 4.4, 0.9, 1.1, nx=0, nz=0)
    casement("W", 0.0, 16.6, 1.1, 0.9, 1.1, nx=0, nz=0)
    casement("E", 31.6, 18.6, 5.0, 0.8, 1.0, nx=0, nz=0)
    casement("W", 24.5, 16.8, 4.4, 0.9, 1.1, nx=0, nz=0)
    casement("E", 7.3, 16.8, 4.4, 0.9, 1.1, nx=0, nz=0)

    # turn onto the lane's bearing (vertex data; objects stay unrotated)
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(ROT)
    cam = ROT @ Vector((CAM[0], CAM[1], CAM[2], 0.0))
    return finish("oast_theatre", cam=(cam.x, cam.y, cam.z), lens=45, zoom=0.9)


def foot():
    pts = [(L, W0), (L, EXT[2]), (EXT[1], EXT[2]), (EXT[1], EXT[3]), (EXT[0], EXT[3]), (31.6, 20.3), (24.5, 20.3),
           (24.5, W1), (7.3, W1), (7.3, 20.0), (0.0, 20.0), (0.0, W0)]
    out = []
    for u, e in pts:
        out += [round(OX + u * AU[0] + e * AE[0], 1), round(OZ + u * AU[1] + e * AE[1], 1)]
    return "foot: " + ", ".join("%.1f" % v for v in out)


if __name__ == "__main__":
    out = []
    try:
        out.append(build())
        out.append(foot())
        out.append("floor F = %.2f above Y0; ground above Y0: lane N end %.2f, entrance %.2f, lane S end %.2f, "
                   "south block E %.2f, back door %.2f, kiln backs %.2f / %.2f"
                   % (F, gl(0.5, W0 - 0.5), gl(17.7, W0 - 0.5), gl(35.0, W0 - 0.5), gl(38.3, 6.6),
                      gl(15.6, W1 + 0.6), gl(3.6, 20.5), gl(28.0, 20.8)))
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
