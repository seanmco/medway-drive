# Old Gillingham Library, High Street, Gillingham: two tall storeys of dark red-brown brick on a rusticated
# stone plinth, seven bays of white six-over-six sashes in broad stone surrounds with keystones, stone quoins
# at the front corners, a stone doorcase in the centre bay (columns, entablature and a curved/segmental
# pediment) up a flight of steps, a stone string course, a modillion cornice and a balustraded parapet with
# brick piers and corner urns; a low hipped slate roof behind it. The long sides stand against the neighbours
# (Bell House and Davis, Simmonds & Donaghey) and are plain brick; the back has plain sashes.
# Built on the mapped OpenStreetMap footprint "Gillingham Library" (data/tiles/t_0_0.json): ground 35.8 m,
# walls 6.0 m, roof 11.0 m above ground. Layout follows the game's box builder (scripts/lm_gillingham.gd
# _library); look from the owner's Gemini render (docs/gemini/landmarks/gillingham_library.png).
#
# Run: blender-launcher.exe --background --python tools/blender/lm_gillingham_library.py
# (log: tools/blender/gillingham_library.log)
# Axes: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
# Everything is built in a local frame squared to the building (local +y = out to the High Street front,
# local +x along the front), then turned by ANG about the origin into the game's orientation.
import bpy, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, poly, cyl, prism, hip_roof, finish, reset

LOG = os.path.join(kit.HERE, "gillingham_library.log")
EXTRA = os.environ.get("GL_EXTRA", "")

OX, OZ, Y0 = 890.13, 137.92, 35.5      # kit centre of the old builder; LIDAR ground at the front 35.65-35.95
# mapped footprint (game x, z), first point (906.8, 138.5)
FOOT = [(906.8, 138.5), (894.7, 122.6), (884.0, 130.7), (883.4, 129.8), (874.4, 136.6), (877.0, 139.8),
        (875.9, 140.7), (884.5, 151.9), (886.2, 150.6), (888.2, 153.2)]
# the game's kit axis u (towards the street) in game (x, z); in Blender (x, -z)
AXg = Vector((0.7846, -0.6201)).normalized()
Yb = Vector((AXg.x, -AXg.y))           # Blender direction of local +y (out to the street)
Xb = Vector((Yb.y, -Yb.x))             # Blender direction of local +x
ANG = math.atan2(Xb.y, Xb.x)

BRICK, STONE, SLATE, LEAD = "ch_brick_old", "ch_ashlar_lt", "ch_slate", "#5d6065"
GLASS, FRAME, DOOR, DARK = "glass", "#eeeeea", "#5b4027", "#2a2826"

PL = 1.3          # plinth top
PAVE = 0.25       # pavement in front of the door (LIDAR 35.73-35.75 = Y0 + 0.25)
DOORZ = 0.8       # door threshold (three 0.18 m steps up from the pavement)
SC = 4.6          # first-floor string course
FR = 8.2          # cornice bottom
CORN = 8.7        # cornice top / roof flat
PAR = 9.7         # parapet rail top
PIER = 9.8        # pier caps
RTOP = 11.3       # hipped roof top (mapped roof 11.0 m above ground 35.8)
G1, GH = 1.75, 2.2   # leaves brick between the ground-floor hoods and the string course
F1, FH = 5.35, 2.0   # and between the first-floor heads and the frieze, as in the reference
WW = 1.15


def LOC(p):
    d = Vector((p[0] - OX, -(p[1] - OZ)))
    return Vector((d.dot(Xb), d.dot(Yb)))


def ccw(r):
    area = sum(r[i].x * r[(i + 1) % len(r)].y - r[(i + 1) % len(r)].x * r[i].y for i in range(len(r)))
    return r if area > 0 else list(reversed(r))


def offset(r, d):
    n = len(r)
    out = []
    for i in range(n):
        a, b, c = r[i - 1], r[i], r[(i + 1) % n]
        n1 = Vector(((b - a).y, -(b - a).x)).normalized()
        n2 = Vector(((c - b).y, -(c - b).x)).normalized()
        bis = (n1 + n2).normalized()
        out.append(b + bis * (d / max(0.35, bis.dot(n1))))
    return out


def P(r):
    return [tuple(p) for p in r]


class Edge:
    def __init__(self, a, b):
        self.a, self.b = a, b
        self.len = (b - a).length
        self.d = (b - a).normalized()
        self.n = Vector((self.d.y, -self.d.x))
        self.rot = math.atan2(self.d.y, self.d.x)

    def p(self, t, off):
        return self.a + self.d * t + self.n * off

    def box(self, key, t, off, z0, sx, sy, sz):
        c = self.p(t, off)
        return box(key, c.x, c.y, z0, sx, sy, sz, self.rot)

    def quad(self, key, t, off, z0, w, h):
        p0, p1 = self.p(t - w / 2, off), self.p(t + w / 2, off)
        return poly(key, [(p0.x, p0.y, z0), (p1.x, p1.y, z0), (p1.x, p1.y, z0 + h), (p0.x, p0.y, z0 + h)], [(0, 1, 2, 3)])

    def arc(self, key, t, off0, off1, zc, r_in, r_out, a0, a1, segs=10):
        """Curved band (segmental pediment) in the wall plane, from off0 out to off1."""
        v, f = [], []
        for i in range(segs + 1):
            a = a0 + (a1 - a0) * i / segs
            c, s = math.cos(a), math.sin(a)
            for off in (off0, off1):
                for r in (r_in, r_out):
                    q = self.p(t - c * r, off)
                    v.append((q.x, q.y, zc + s * r))
        for i in range(segs):
            b, n = i * 4, i * 4 + 4
            # 0 back-in, 1 back-out, 2 front-in, 3 front-out
            f += [(b + 2, n + 2, n + 3, b + 3), (b + 1, b + 3, n + 3, n + 1), (b, n, n + 2, b + 2), (b, b + 1, n + 1, n)]
        f += [(0, 2, 3, 1), (segs * 4, segs * 4 + 1, segs * 4 + 3, segs * 4 + 2)]
        ob = poly(key, v, f)
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(ob.data)
        bm.free()
        return ob


def sash(e, t, z0, w, h, o=0.0, bars=True):
    """Six-over-six white sash just proud of the wall (or of a surround `o` out)."""
    e.quad(FRAME, t, 0.02 + o, z0 - 0.07, w + 0.14, h + 0.14)
    e.quad(GLASS, t, 0.035 + o, z0, w, h)
    e.quad(FRAME, t, 0.045 + o, z0 + h * 0.5 - 0.035, w, 0.07)
    if bars:
        for k in (1, 2):
            e.quad(FRAME, t - w / 2 + w * k / 3, 0.045 + o, z0, 0.04, h)
        for k in (0.25, 0.75):
            e.quad(FRAME, t, 0.045 + o, z0 + h * k - 0.02, w, 0.04)


def dressed(e, t, z0, w, h, ground, centre=False):
    """Broad stone surround with keystone, sill (and on the ground floor a corniced hood)."""
    b = 0.15
    # surround: a frame of stone strips proud of the brick, the sash sits on the brick inside it
    e.box(STONE, t - w / 2 - b / 2 - 0.07, 0.06, z0 - 0.1, b, 0.12, h + 0.2)
    e.box(STONE, t + w / 2 + b / 2 + 0.07, 0.06, z0 - 0.1, b, 0.12, h + 0.2)
    e.box(STONE, t, 0.06, z0 + h + 0.07, w + 2 * b + 0.14, 0.12, b)
    sash(e, t, z0, w, h)
    e.box(STONE, t, 0.1, z0 + h + 0.02, 0.32, 0.2, b + 0.16)                   # keystone
    if centre:
        e.box(STONE, t, 0.06, z0 - 0.2, w + 2 * b + 0.14, 0.12, 0.12)
        return
    e.box(STONE, t, 0.1, z0 - 0.25, w + 2 * b + 0.3, 0.2, 0.15)               # sill
    if ground:
        e.box(STONE, t, 0.14, z0 + h + b + 0.07, w + 2 * b + 0.34, 0.28, 0.14)  # hood
    else:
        for s in (-1, 1):                                                       # small sill brackets
            e.box(STONE, t + s * (w / 2 + 0.05), 0.08, z0 - 0.45, 0.16, 0.16, 0.2)


def doorcase(e, t):
    w, h = 1.5, 2.5
    F = 0.24                                                                   # face of the doorcase
    e.box(STONE, t, F / 2, DOORZ - 0.05, 2.7, F, 3.3)                          # architrave backing
    e.quad(DOOR, t, F + 0.005, DOORZ, w, h)
    e.quad(DARK, t, F + 0.01, DOORZ + 0.1, 0.04, h - 0.2)
    for s in (-1, 1):
        for zz in (0.3, 1.4):
            e.quad("#4a3320", t + s * w / 4, F + 0.01, DOORZ + zz, w / 2 - 0.25, 0.9)
    e.quad(FRAME, t, F + 0.005, DOORZ + h + 0.04, w, 0.5)
    e.quad(GLASS, t, F + 0.01, DOORZ + h + 0.08, w - 0.1, 0.38)
    for k in (-2, -1, 0, 1, 2):
        e.quad(FRAME, t + k * 0.28, F + 0.015, DOORZ + h + 0.08, 0.035, 0.38)
    ztop = DOORZ + h + 0.6
    for s in (-1, 1):
        p = e.p(t + s * 1.15, F + 0.24)
        box(STONE, p.x, p.y, DOORZ - 0.05, 0.56, 0.56, 0.35, e.rot)           # bases
        cyl(STONE, p.x, p.y, DOORZ + 0.3, ztop - DOORZ - 0.5, 0.21, 10, 0.18)  # columns
        box(STONE, p.x, p.y, ztop - 0.2, 0.52, 0.52, 0.2, e.rot)              # capitals
    e.box(STONE, t, 0.3, ztop, 3.0, 0.6, 0.38)                                 # entablature
    e.box(STONE, t, 0.33, ztop + 0.38, 3.3, 0.66, 0.12)
    # segmental pediment over it
    zb = ztop + 0.5
    R, rise, half = 2.2, 0.62, 1.65
    zc = zb + rise - R
    a0 = math.acos(half / R)
    e.arc(STONE, t, 0.0, 0.66, zc, R - 0.26, R, a0, math.pi - a0, 10)
    # tympanum (recessed face) with a carved cartouche
    ri = R - 0.26
    ai = math.asin(min(1.0, (zb - zc) / ri))
    pts = []
    for i in range(9):
        a = ai + (math.pi - 2 * ai) * i / 8
        q = e.p(t - math.cos(a) * ri, 0.42)
        pts.append((q.x, q.y, zc + math.sin(a) * ri))
    pts.reverse()           # t+ to t- over the top: faces out along the wall normal
    poly("#bfb49c", pts, [tuple(range(len(pts)))])
    e.box(STONE, t, 0.45, zb + 0.02, 0.6, 0.1, 0.33)
    # three steps up to it
    rise = (DOORZ - PAVE) / 3
    for i, (dep, wid) in enumerate(((1.3, 3.6), (1.65, 4.0), (2.0, 4.4))):
        e.box(STONE, t, dep / 2, -0.6, wid, dep, DOORZ + 0.6 - rise * i)

def baluster(p, z0):
    cyl(STONE, p.x, p.y, z0, 0.3, 0.06, 6, 0.1)
    cyl(STONE, p.x, p.y, z0 + 0.3, 0.25, 0.1, 6, 0.05)


def balustrade(e, t0, t1):
    """Baluster run between two piers along an edge, set on the parapet line."""
    L = t1 - t0
    e.box(STONE, (t0 + t1) / 2, -0.15, CORN, L, 0.4, 0.22)
    e.box(STONE, (t0 + t1) / 2, -0.15, PAR - 0.18, L, 0.42, 0.18)
    k = max(2, int(L / 0.3))
    for i in range(k):
        baluster(e.p(t0 + L * (i + 0.5) / k, -0.15), CORN + 0.22)


def pier(e, t, urn=False):
    e.box(BRICK, t, -0.15, CORN, 0.62, 0.62, PIER - CORN - 0.1)
    e.box(STONE, t, -0.15, PIER - 0.1, 0.76, 0.76, 0.14)
    if urn:
        p = e.p(t, -0.15)
        z = PIER + 0.04
        for h, r0, r1 in ((0.12, 0.22, 0.22), (0.1, 0.12, 0.08), (0.3, 0.12, 0.26), (0.25, 0.26, 0.14), (0.15, 0.08, 0.02)):
            cyl(STONE, p.x, p.y, z, h, r0, 8, r1)
            z += h


def quoins(e, t0, sgn):
    """Long-and-short stone quoins at the corner at t0 of edge e (sgn = +1 runs into the edge)."""
    z = PL + 0.15
    i = 0
    while z < FR - 0.2:
        hh = min(0.42, FR - z)
        if i % 2 == 0:
            e.box(STONE, t0 + sgn * 0.43, -0.21, z, 0.94, 0.5, hh - 0.04)
        else:
            e.box(STONE, t0 + sgn * 0.23, -0.43, z, 0.54, 0.94, hh - 0.04)
        z += hh
        i += 1


def build():
    ring = ccw([LOC(p) for p in FOOT])
    n = len(ring)
    edges = [Edge(ring[i], ring[(i + 1) % n]) for i in range(n)]
    lines = ["local footprint: " + " ".join("(%.2f,%.2f)" % (p.x, p.y) for p in ring)]
    lines.append("ANG %.3f deg" % math.degrees(ANG))

    # --- body: brick to the cornice; rusticated stone plinth, string course, cornice
    prism(BRICK, P(ring), -0.8, CORN)
    prism(STONE, P(offset(ring, 0.12)), -0.8, PL)
    prism(STONE, P(offset(ring, 0.16)), PL, PL + 0.15)
    for zz in (0.35, 0.82):                               # rustication joints
        prism("#a49b88", P(offset(ring, 0.125)), zz, zz + 0.04)
    prism(STONE, P(offset(ring, 0.07)), SC, SC + 0.24)
    prism(STONE, P(offset(ring, 0.08)), FR - 0.35, FR)     # frieze band
    prism(STONE, P(offset(ring, 0.16)), FR, FR + 0.16)
    prism(STONE, P(offset(ring, 0.36)), FR + 0.16, FR + 0.34)
    prism(STONE, P(offset(ring, 0.46)), FR + 0.34, CORN)
    prism(LEAD, P(offset(ring, -0.3)), CORN, CORN + 0.04)

    front = max(edges, key=lambda e: e.p(e.len / 2, 0).y)
    tm = front.len / 2
    lines.append("front %.2f m long, centre (%.2f,%.2f)" % (front.len, *front.p(tm, 0)))

    # --- low hipped slate roof inside the parapet, clear of the back notches
    xs = [p.x for p in ring]
    ys = [p.y for p in ring]
    hip_roof(SLATE, min(xs) + 1.7, max(xs) - 0.55, min(ys) + 2.35, max(ys) - 0.75, CORN + 0.04, RTOP - CORN - 0.04, over=0.0)
    # two chimney stacks on the party walls
    for cx, cy in ((max(xs) - 0.6, 2.0), (min(xs) + 1.25, -3.0)):
        box(BRICK, cx, cy, CORN, 0.8, 1.6, RTOP + 0.4 - CORN)
        box(STONE, cx, cy, RTOP + 0.4, 0.95, 1.75, 0.15)
        for dy in (-0.4, 0.4):
            cyl("#8a5a40", cx, cy + dy, RTOP + 0.55, 0.35, 0.11, 6)

    # --- street front: seven bays, centre doorcase
    ts = [tm + (i - 3) * 2.7 for i in range(7)]
    for i, t in enumerate(ts):
        if i != 3:
            dressed(front, t, G1, WW, GH, True)
        dressed(front, t, F1, WW, FH, False, centre=(i == 3))
    doorcase(front, ts[3])
    quoins(front, 0.0, 1)
    quoins(front, front.len, -1)
    # modillions under the cornice
    k = int(front.len / 0.55)
    for i in range(k):
        front.box(STONE, front.len * (i + 0.5) / k, 0.27, FR + 0.16, 0.12, 0.22, 0.18)

    # --- parapet: balustrade with brick piers along the front and the first 5.4 m of each return,
    # plain brick with stone coping elsewhere
    piers = [0.3, ts[0] + 1.35, ts[1] + 1.35, ts[2] + 1.35, ts[3] + 1.35, ts[4] + 1.35, ts[5] + 1.35, front.len - 0.3]
    for i in range(len(piers) - 1):
        a, b = piers[i] + 0.31, piers[i + 1] - 0.31
        if i == 3:
            # solid brick panel with a stone tablet over the doorcase bay
            front.box(BRICK, (a + b) / 2, -0.15, CORN, b - a, 0.4, PAR - CORN)
            front.box(STONE, (a + b) / 2, -0.15, PAR - 0.12, b - a, 0.46, 0.12)
            front.box(STONE, (a + b) / 2, 0.06, CORN + 0.15, 1.8, 0.06, 0.6)
        else:
            balustrade(front, a, b)
    for i, t in enumerate(piers):
        pier(front, t, urn=(i in (0, len(piers) - 1)))
    fi = edges.index(front)
    for e, at_start in ((edges[(fi + 1) % n], True), (edges[fi - 1], False)):
        # returns: the edge leaving the front (starts at the corner) and the edge arriving (ends at it)
        ps = [0.3, 2.85, 5.4] if at_start else [e.len - 0.3, e.len - 2.85, e.len - 5.4]
        for j in range(2):
            a, b = sorted((ps[j], ps[j + 1]))
            balustrade(e, a + 0.31, b - 0.31)
        for t in ps[1:]:
            pier(e, t)
        lo, hi = (5.71, e.len) if at_start else (0.0, e.len - 5.71)
        e.box(BRICK, (lo + hi) / 2, -0.15, CORN, hi - lo, 0.3, PAR - CORN - 0.15)
        e.box(STONE, (lo + hi) / 2, -0.15, PAR - 0.15, hi - lo, 0.4, 0.12)
    for e in edges:
        if e is front or e is edges[(fi + 1) % n] or e is edges[fi - 1]:
            continue
        e.box(BRICK, e.len / 2, -0.15, CORN, e.len + 0.3, 0.3, PAR - CORN - 0.15)
        e.box(STONE, e.len / 2, -0.15, PAR - 0.15, e.len + 0.4, 0.4, 0.12)
        # back walls: plain sashes with stone sills and brick heads
        if e.n.y < -0.7 and e.len > 2.5:
            k = max(1, int(e.len / 2.9))
            for i in range(k):
                t = e.len * (i + 0.5) / k
                for z0 in (G1 + 0.2, F1):
                    sash(e, t, z0, 1.1, 2.1)
                    e.box(STONE, t, 0.07, z0 - 0.22, 1.45, 0.14, 0.15)
                    e.box("#6a3a2c", t, 0.03, z0 + 2.12, 1.45, 0.06, 0.3)
    return lines


def turn_all():
    m = Matrix.Rotation(ANG, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(m)
            ob.data.update()


if __name__ == "__main__":
    out = []
    try:
        reset()
        kit.mat(GLASS, "#1e2a33")
        kit.mat(STONE, "#ddd3bd")
        lines = build()
        turn_all()
        out += lines
        # camera from the street side (local +y, a little to the right), turned with the model
        cd = Matrix.Rotation(ANG, 3, "Z") @ Vector((0.75, 1.15, 0.45))
        out.append(finish("gillingham_library", cam=tuple(cd), lens=45, zoom=1.0))
        if EXTRA:
            sc = bpy.context.scene
            co = sc.camera
            ob = bpy.data.objects["gillingham_library"]
            bb = [ob.matrix_world @ Vector(cc) for cc in ob.bound_box]
            mid = sum(bb, Vector((0, 0, 0))) / 8
            size = max((a - b).length for a in bb for b in bb)
            R3 = Matrix.Rotation(ANG, 3, "Z")
            for nm, d, k, tgt in (("back", (-0.6, -1.0, 0.6), 1.3, None), ("front", (0.05, 1.0, 0.12), 0.85, None),
                                  ("door", (0.25, 1.0, 0.15), 0.35, (0.0, 13.0, 3.5)),
                                  ("roof", (-0.4, 0.8, 1.0), 1.2, None)):
                c0 = mid if tgt is None else Matrix.Rotation(ANG, 4, "Z") @ Vector(tgt)
                dv = (R3 @ Vector(d)).normalized()
                co.location = c0 + dv * size * k
                co.rotation_euler = (c0 - co.location).to_track_quat("-Z", "Y").to_euler()
                sc.render.filepath = os.path.join(EXTRA, "gl_%s.png" % nm)
                bpy.ops.render.render(write_still=True)
    except Exception:
        out.append("FAILED\n%s" % traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
