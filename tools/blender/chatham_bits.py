# Chatham and Gillingham buildings: the old Chatham fire station (now the Tap 'n' Tin venue with the Gurkha Fire
# restaurant), the Chatham railway station street building, and four repeatable back-street types: a Victorian
# corner pub, a two-storey shop with a flat over (6 m wide), a brick railway engine shed and a three-storey brick
# loading-door warehouse. All original designs; the two landmarks sit on their mapped OpenStreetMap footprints
# (data/tiles/t_-1_0.json and t_-1_1.json). Notes for the game: docs/ASSETS_CHATHAM.md.
#
# Run: blender-launcher.exe --background --python tools/blender/chatham_bits.py [-- name name ...]
# Output and errors go to tools/blender/chatham_bits.log (the launcher drops stdout); "DONE" at the end.
#
# The landmarks are built in a frame lined up with their street front (local x along the front, front facing
# local -y) and turned onto the map at the end, so the exported vertices are in map metres relative to the
# origin (OX, OZ): game position = (OX + bx, Y0 + bz, OZ - by). Sign boards (sign_*) and the parking marker are
# kept as separate glTF nodes with their own transforms: a sign's readable face is its node's local +Z in Godot,
# the parking marker's local -Z (Godot) is the way the parked car faces.
import bpy, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, prism, poly, gable_roof, gable_end, hip_roof, cyl, arch, beam, window, reset

LOG = os.path.join(kit.HERE, "chatham_bits.log")

RED, OLD, STOCK, STONE, SLATE = "ch_brick_red", "ch_brick_old", "ch_stock_g", "ch_ashlar_lt", "ch_slate"
WHITE, BLACK, GLASS, POT = "#efefeb", "#1d1f21", "#1b2228", "#b4563c"
SIGN = "#1a1a1a"


def log(msg):
    with open(LOG, "a") as f:
        f.write(msg + "\n")


# ------------------------------------------------------------------------------------------------ helpers

_TER = {}


def ground(x, z):
    """The game's LIDAR ground height at game (x, z): the same files and bilinear sampling as scripts/terrain.gd
    (data/terrain/h_i_j.bin, gzip of little-endian int16 decimetres, n x n samples every res metres)."""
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
        return 0.0
    fx, fz = (x - i * 1000.0) / res, (z - j * 1000.0) / res
    a, b = min(max(math.floor(fx), 0), n - 2), min(max(math.floor(fz), 0), n - 2)
    tx, tz = min(max(fx - a, 0.0), 1.0), min(max(fz - b, 0.0), 1.0)
    k = b * n + a
    return (h[k] * (1 - tx) + h[k + 1] * tx) * (1 - tz) + (h[k + n] * (1 - tx) + h[k + n + 1] * tx) * tz


def _new_since(before):
    return [o for o in bpy.data.objects if o.name not in before]


def placed(fn, M):
    """Run fn() (which builds with its own local axes) and move everything it made by matrix M."""
    before = set(o.name for o in bpy.data.objects)
    fn()
    for o in _new_since(before):
        o.matrix_world = M @ o.matrix_world


def on_edge(a, b, fn):
    """fn(L) builds a wall face along local x from 0 to L, face at y=0, outside toward -y; it lands on the
    plan edge a->b of a counter-clockwise ring (so the outside is the ring's outside)."""
    d = Vector((b[0] - a[0], b[1] - a[1]))
    L = d.length
    M = Matrix.Translation((a[0], a[1], 0.0)) @ Matrix.Rotation(math.atan2(d.y, d.x), 4, "Z")
    placed(lambda: fn(L), M)


def ccw(pts):
    r = [tuple(p) for p in pts]
    area = sum(r[i][0] * r[(i + 1) % len(r)][1] - r[(i + 1) % len(r)][0] * r[i][1] for i in range(len(r)))
    return r if area > 0 else list(reversed(r))


def edges(ring):
    n = len(ring)
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]
        d = Vector((b[0] - a[0], b[1] - a[1]))
        if d.length < 0.05:
            continue
        nrm = Vector((d.y, -d.x)).normalized()
        yield i, a, b, d.length, nrm


def sign(name, key, cx, cy, zc, w, h, t=0.1, ang=0.0):
    """A flat board centred at (cx, cy, zc), w wide, h tall, its readable face toward local -y turned by ang.
    Kept as its own node: the game adds the lettering (Label3D on the node's +Z face)."""
    ob = box(key, 0.0, 0.0, -h / 2, w, t, h)
    ob.name = name
    ob.data.name = name
    ob.matrix_world = Matrix.Translation((cx, cy, zc)) @ Matrix.Rotation(ang, 4, "Z")
    return ob


def marker(name, x, y, z, ang):
    """An empty: its local +Y (Blender) = Godot local -Z = the facing direction, turned by ang."""
    e = bpy.data.objects.new(name, None)
    e.empty_display_type = "ARROWS"
    e.matrix_world = Matrix.Translation((x, y, z)) @ Matrix.Rotation(ang, 4, "Z")
    bpy.context.collection.objects.link(e)
    return e


def halfdisc(key, cx, y, zc, r, segs=8):
    """Semicircle standing in the x-z plane at y, facing -y (fanlights, round window heads)."""
    v = [(cx, y, zc)] + [(cx + math.cos(math.pi * i / segs) * r, y, zc + math.sin(math.pi * i / segs) * r) for i in range(segs + 1)]
    return poly(key, v, [tuple(range(segs + 2))])


def lean_window(cx, y, z0, w, h, frame=WHITE, glass=GLASS, bar=True, sill=None):
    """A cheap window on a wall face at y (front toward -y): frame board, glass inset in it, one sash bar."""
    box(frame, cx, y - 0.015, z0, w, 0.03, h)
    box(glass, cx, y - 0.04, z0 + 0.07, w - 0.14, 0.03, h - 0.14)
    if bar:
        box(frame, cx, y - 0.06, z0 + h * 0.5 - 0.03, w - 0.14, 0.02, 0.06)
    if sill:
        box(sill, cx, y - 0.08, z0 - 0.1, w + 0.2, 0.16, 0.1)


def round_window(cx, y, z0, w, h, frame=WHITE, surround=STONE, glass=GLASS):
    """Round-headed window: straight part to z0 + h - w/2, then a semicircular head with a brick/stone arch."""
    hs = h - w / 2
    lean_window(cx, y, z0, w, hs, frame, glass, bar=False)
    halfdisc(glass, cx, y - 0.04, z0 + hs - 0.07, w / 2 - 0.07, 6)
    arch(surround, cx, y, z0 + hs - 0.02, w / 2 - 0.02, w / 2 + 0.18, 0.06, 6)
    box(surround, cx, y - 0.06, z0 - 0.1, w + 0.2, 0.14, 0.1)


def stack(x, y, z0, h, w=0.8, d=1.4, brick=RED, pots=3):
    box(brick, x, y, z0, w, d, h)
    box(STONE, x, y, z0 + h, w + 0.12, d + 0.12, 0.14)
    for i in range(pots):
        cyl(POT, x, y - d / 2 + d * (i + 0.5) / pots, z0 + h + 0.14, 0.5, 0.11, 8, 0.09)


def export(name, Rz=0.0, cam=(1.0, -1.25, 0.6), lens=45, zoom=1.0, origin=None, cam2=None):
    """Turn everything by Rz about the origin, join all but the sign boards into one mesh, export the .glb with the
    signs and markers as their own nodes, render the preview. `origin` = (OX, Y0, OZ) to log map positions."""
    R = Matrix.Rotation(Rz, 4, "Z")
    for o in bpy.context.scene.objects:
        o.matrix_world = R @ o.matrix_world
    bpy.context.view_layer.update()
    keep = [o for o in bpy.context.scene.objects if o.type == "EMPTY" or o.name.startswith("sign_")]
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.name.startswith("sign_")]
    for o in meshes:
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix.Identity(4)
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    ob.data.name = name
    bpy.ops.object.material_slot_remove_unused()
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bm.to_mesh(ob.data)
    bm.free()
    for o in keep:
        o.select_set(True)
    os.makedirs(kit.MODELS, exist_ok=True)
    out = os.path.join(kit.MODELS, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=True, export_apply=True,
                              export_materials="EXPORT", export_image_format="NONE")
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    tris += sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in keep if o.type == "MESH")
    lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
    log("%s: %d tris, %d materials, bbox x %.1f..%.1f y %.1f..%.1f z %.1f..%.1f" % (name, tris, len(ob.data.materials), lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
    for o in keep:
        p = o.matrix_world.translation
        f = o.matrix_world.to_3x3() @ Vector((0, -1, 0) if o.type == "MESH" else (0, 1, 0))
        what = "readable face toward" if o.type == "MESH" else "car faces"
        if origin:
            OX, Y0, OZ = origin
            log("  node %s: game (%.2f, %.2f, %.2f), %s game dir (%.3f, %.3f); local (%.2f, %.2f, %.2f)"
                % (o.name, OX + p.x, Y0 + p.z, OZ - p.y, what, f.x, -f.y, p.x, p.z, -p.y))
        else:
            log("  node %s: Godot local (%.2f, %.2f, %.2f), %s local dir (%.3f, %.3f)" % (o.name, p.x, p.z, -p.y, what, f.x, -f.y))
    for o in bpy.context.scene.objects:
        o.select_set(False)
    cam_v = R @ Vector(cam)
    kit.render_preview(ob, name, tuple(cam_v), lens, zoom)
    if cam2:
        kit.render_preview(ob, name + "_b", tuple(R @ Vector(cam2)), lens, zoom)
    return name


class Frame:
    """Map <-> model frame. ax = unit direction (game x, z) of local +x; the front (local -y) faces
    game (-ax.z, ax.x)."""

    def __init__(self, ox, oz, ax):
        self.o = Vector((ox, oz))
        self.ax = Vector(ax).normalized()
        self.front = Vector((-self.ax.y, self.ax.x))
        self.rz = math.atan2(-self.ax.y, self.ax.x)

    def local(self, p):
        d = Vector(p) - self.o
        return (d.dot(self.ax), -d.dot(self.front))

    def game(self, lx, ly):
        """Game (x, z) of the local plan point (lx, ly): the inverse of local()."""
        g = self.o + self.ax * lx - self.front * ly
        return (g.x, g.y)

    def check(self, foot):
        """Largest error (m) between the mapped points and where the turned model puts them."""
        R = Matrix.Rotation(self.rz, 2)
        err = 0.0
        for p in foot:
            q = R @ Vector(self.local(p))
            g = Vector((self.o.x + q.x, self.o.y - q.y))
            err = max(err, (g - Vector(p)).length)
        return err


# ------------------------------------------------------------------------------- 1. the old fire station

# OpenStreetMap "Tap 'n' Tin" (amenity=nightclub, OS outline), tile -1_0: _g 11.6 m, _hw 6.5 m, _hr 13.0 m
FS_FOOT = [(-524.8, 886.8), (-541.9, 914.0), (-544.5, 912.9), (-563.3, 900.3), (-553.4, 884.8), (-545.3, 889.5), (-538.5, 878.4)]
FS_O = (-544.0, 896.0)
# Model level (not the footprint's _g of 11.6): the game's LIDAR ground along the Railway Street front rises from
# 12.0 at the north end to 13.7 at the south end (12.87 at the middle door), the north face is level at 11.6-12.0,
# and the New Road Avenue embankment (about 21 m) runs along the south-west face. The model stands at 13.2 so the
# highest door is buried by under 0.5 m, the walls go down to -2.0 and each door reaches down to the ground in
# front of it (scripts sample the same LIDAR files as scripts/terrain.gd).
FS_Y0 = 13.2
FS_BASE = -2.0
# local +x runs along the Railway Street front from its south end (B, z 914) towards the north end (A, z 886.8), so
# the front faces east-south-east onto Railway Street: ax = (A - B) normalised
FS_AX = (-524.8 - -541.9, 886.8 - 914.0)


def fire_station():
    F = Frame(FS_O[0], FS_O[1], FS_AX)
    log("fire_station frame check: %.3f m" % F.check(FS_FOOT))
    ring = ccw([F.local(p) for p in FS_FOOT])
    loc = [F.local(p) for p in FS_FOOT]
    xA, yF = loc[0]
    xB = loc[1][0]
    x0, x1 = min(xA, xB), max(xA, xB)
    yF = (loc[0][1] + loc[1][1]) / 2 - 0.03     # facade plane, 3 cm proud of the footprint wall
    L = x1 - x0
    xc = (x0 + x1) / 2
    yb = yF + 10.0                # back wall line of the front range
    EAVE, RISE, PAR = 8.4, 3.4, 7.0
    DOOR = "#7a1f1f"
    B0 = FS_BASE

    def g_front(lx):
        """Ground in front of the facade at local x, relative to the model level."""
        return ground(*F.game(lx, yF - 0.6)) - FS_Y0

    def door_foot(lx):
        """Bottom of a door at local x: down to the ground when it falls below the model level."""
        return min(0.0, g_front(lx)) - 0.12

    # rear block on the whole footprint, flat felt roof and brick parapet with stone coping
    prism(RED, ring, B0, PAR)
    prism("#3b3d40", ring, PAR, PAR + 0.03)
    for i, a, b, Le, nrm in edges(ring):
        if nrm.y < -0.9 and Le > 25:
            continue
        on_edge(a, b, lambda l: (box(RED, l / 2, 0.15, PAR, l, 0.3, 0.55), box(STONE, l / 2, 0.12, PAR + 0.55, l + 0.1, 0.42, 0.12),
                                 box("#5a3a30", l / 2, -0.03, B0, l, 0.08, 0.4 - B0)))
    # front range: two tall storeys under a slate roof
    box(RED, xc, (yF + yb) / 2, B0, L + 0.06, yb - yF, EAVE - B0)
    gable_roof(SLATE, x0, x1, yF, yb, EAVE, RISE, over=0.35, xover=0.15)
    for gx in (x0 + 0.15, x1 - 0.15):
        gable_end(RED, gx, yF, yb, EAVE, RISE, t=0.3)
    # stone plinth, broken at the door openings (fire engines drive straight out)
    gaps = sorted([(bx - 2.14, bx + 2.14) for bx in (xc - 8.0, xc, xc + 8.0)] +
                  [(ex - 0.56, ex + 0.56) for ex in (xc - (L / 2 - 2.2), xc + (L / 2 - 2.2))])
    px = x0 - 0.05
    for g0, g1 in gaps + [(x1 + 0.05, x1 + 0.05)]:
        if g0 - px > 0.02:
            box(STONE, (px + g0) / 2, yF - 0.08, B0, g0 - px, 0.12, 0.4 - B0)
        px = g1
    box(STONE, xc, yF - 0.08, 5.2, L + 0.1, 0.14, 0.25)               # first-floor band
    box(STONE, xc, yF - 0.15, 8.05, L + 0.3, 0.3, 0.35)               # cornice
    for e in (-1, 1):
        for px in (4.0, 12.0):
            box(RED, xc + e * px, yF - 0.1, 0.4, 0.7, 0.2, 7.65)       # pilasters between the bays
            box(STONE, xc + e * px, yF - 0.12, 4.9, 0.8, 0.24, 0.3)
        box(RED, xc + e * (L / 2 - 0.35), yF - 0.1, 0.4, 0.7, 0.2, 7.65)
    # three appliance bays: tall doors under stone arches with fanlights, keystones
    for bx in (xc - 8.0, xc, xc + 8.0):
        d0 = door_foot(bx)
        log("  appliance door at local x %.1f: ground %+.2f m from the model level, door foot %+.2f" % (bx, g_front(bx), d0))
        box(DOOR, bx, yF - 0.03, d0, 3.6, 0.06, 2.9 - d0)
        box("#4a1212", bx, yF - 0.07, d0, 0.08, 0.04, 2.9 - d0)
        for k in (-1, 1):
            box("#4a1212", bx + k * 0.9, yF - 0.07, d0, 0.05, 0.03, 2.9 - d0)
        box("#4a1212", bx, yF - 0.07, 1.6, 3.6, 0.03, 0.08)
        halfdisc(GLASS, bx, yF - 0.045, 2.9, 1.8, 8)
        for ang in (math.pi / 3, 2 * math.pi / 3):
            beam(WHITE, (bx, yF - 0.05, 2.9), (bx + math.cos(ang) * 1.78, yF - 0.05, 2.9 + math.sin(ang) * 1.78), 0.05)
        box(WHITE, bx, yF - 0.05, 2.88, 3.6, 0.04, 0.08)
        arch(STONE, bx, yF, 2.9, 1.8, 2.15, 0.12, 8)
        box(STONE, bx, yF - 0.12, 4.7, 0.45, 0.24, 0.55)
        for k in (-1, 1):
            box(STONE, bx + k * 1.97, yF - 0.07, d0, 0.34, 0.14, 2.9 - d0)
    # first floor: paired sashes over the outer bays, the venue board over the middle bay
    for bx in (xc - 8.0, xc + 8.0):
        for k in (-1, 1):
            window(bx + k * 1.6, yF, 5.9, 1.3, 1.9, frame=WHITE, bars=(1, 1), sill=STONE)
            box(STONE, bx + k * 1.6, yF - 0.08, 7.8, 1.6, 0.16, 0.25)
    sign("sign_tapntin", SIGN, xc, yF - 0.08, 6.75, 5.2, 1.3, 0.1)
    # end bays: a side door and a window over it
    for e in (-1, 1):
        ex = xc + e * (L / 2 - 2.2)
        d0 = door_foot(ex)
        box(DOOR, ex, yF - 0.03, d0, 1.1, 0.06, 2.3 - d0)
        box(STONE, ex, yF - 0.1, 2.3, 1.5, 0.2, 0.3)
        lean_window(ex, yF, 5.9, 1.2, 1.9, sill=STONE)
        box(STONE, ex, yF - 0.08, 7.8, 1.5, 0.16, 0.25)
    # shaped gable over the middle bay with a stone date panel and coping
    gable_end(RED, yF - 0.15, xc - 4.2, xc + 4.2, EAVE, 2.6, t=0.4, axis="y")
    for e in (-1, 1):
        beam(STONE, (xc + e * 4.45, yF - 0.17, EAVE + 0.05), (xc, yF - 0.17, EAVE + 2.85), 0.5, 0.3)
    box(STONE, xc, yF - 0.38, EAVE + 0.5, 1.6, 0.06, 0.9)
    box(STONE, xc, yF - 0.17, EAVE + 2.75, 0.4, 0.4, 0.6)
    # chimney stacks on the front-range ridge
    for e in (-1, 1):
        stack(xc + e * 9.0, (yF + yb) / 2 + 0.6, EAVE + 1.0, 3.6, brick=RED)
    # drill / hose tower in the back yard corner of the rear wing
    tx = min(p[0] for p in loc) + 4.0
    ty = max(p[1] for p in loc) - 3.6
    box(RED, tx, ty, B0, 3.6, 3.6, 13.0 - B0)
    for z in (7.0, 12.2):
        box(STONE, tx, ty, z, 3.8, 3.8, 0.25)
    for ang in (0.0, math.pi / 2, math.pi, -math.pi / 2):
        placed(lambda: (box("#2a2624", 0, -1.81, 10.6, 1.4, 0.04, 1.4), box(WHITE, 0, -1.84, 10.6 + 0.6, 1.4, 0.03, 0.1)),
               Matrix.Translation((tx, ty, 0)) @ Matrix.Rotation(ang, 4, "Z"))
    hip_roof(SLATE, tx - 1.8, tx + 1.8, ty - 1.8, ty + 1.8, 13.0, 1.9, over=0.25)
    cyl(BLACK, tx, ty, 14.9, 1.0, 0.03, 6)
    # windows on the other faces; the Gurkha Fire entrance and board on the north face (local +x, the 16 m face
    # toward St John's, where the ground is level at about 11.7 m). The long south-west face (local -x) is
    # against the New Road Avenue embankment, so in the game its lower storey is in the ground: windows only.
    for i, a, b, Le, nrm in edges(ring):
        if nrm.y < -0.9 and Le > 25:
            continue
        north = nrm.x > 0.9 and Le > 15
        mid = ((a[0] + b[0]) / 2 + nrm.x * 1.5, (a[1] + b[1]) / 2 + nrm.y * 1.5)
        gz = ground(*F.game(*mid)) - FS_Y0
        if north:
            log("  north face: ground %+.2f m from the model level" % gz)

        def deco(l, north=north, gz=gz):
            n = int(l / 4.2)
            for k in range(n):
                cx = l * (k + 0.5) / n
                if north and abs(cx - l / 2) < 2.5:
                    continue
                lean_window(cx, 0.0, 1.0, 1.1, 1.9, sill=STONE)
                lean_window(cx, 0.0, 4.4, 1.1, 1.8, sill=STONE)
            if north:
                # the restaurant door stands on the ground here, below the model level
                z = min(0.0, gz)
                box("#3a2a20", l / 2, -0.03, z - 0.12, 1.8, 0.06, 2.62)
                box(GLASS, l / 2, -0.07, z + 0.3, 1.4, 0.03, 1.9)
                box(STONE, l / 2, -0.1, z + 2.5, 2.3, 0.2, 0.3)
                box("#3a2a20", l / 2, -0.7, z + 2.75, 3.0, 1.4, 0.1)      # small entrance canopy
                sign("sign_gurkha", SIGN, l / 2, -0.09, z + 3.65, 5.0, 0.9, 0.1)
        on_edge(a, b, deco)
    # story parking spot on the apron in front of the middle appliance door, facing north-north-east up Railway
    # Street (local +x), on the game's ground there
    pz = ground(*F.game(xc, yF - 3.3)) - FS_Y0
    marker("parking_spot", xc, yF - 3.3, round(pz, 2), -math.pi / 2)
    return export("old_fire_station", Rz=F.rz, cam=(0.55, -1.0, 0.45), lens=40, zoom=0.95, origin=(FS_O[0], FS_Y0, FS_O[1]),
                  cam2=(-1.0, -0.6, 0.4))


# ------------------------------------------------------------------------------- 2. Chatham station building

# OpenStreetMap "Chatham Railway Station" (building=train_station, layer 2), tile -1_1: _g 16.5 m, _hw 7.8, _hr 11.6.
# It stands on the deck over the cutting: the forecourt level used by scripts/lm_chatham.gd _station() is 21.0 m.
ST_FOOT = [(-615.8, 1061.6), (-627.1, 1080.6), (-615.1, 1088.5), (-612.3, 1084.0), (-600.4, 1065.6), (-591.7, 1052.1),
           (-608.3, 1041.8), (-612.3, 1048.0), (-613.0, 1049.1), (-608.8, 1051.6), (-614.3, 1060.4)]
ST_O = (-611.2, 1065.5)
ST_Y0 = 21.0
ST_AX = (-0.511, 0.859)   # the long axis; the forecourt (Railway Street) front faces game (-0.859, -0.511)


def station():
    F = Frame(ST_O[0], ST_O[1], ST_AX)
    log("chatham_station frame check: %.3f m" % F.check(ST_FOOT))
    loc = [F.local(p) for p in ST_FOOT]
    ring = ccw(loc)
    EAVE = 4.4
    BR = "ch_stock"
    prism(BR, ring, -0.5, EAVE)
    # the concrete deck over the cutting that the building and its forecourt stand on (44 x 25 m, as the box-built
    # LmChatham._station() it replaces had it): without it the cutting floor (16.7-19.2 m) shows under the walls
    box("ch_conc", 0.0, -2.5, -0.5, 44.0, 25.0, 0.5)
    for p in ST_FOOT:
        log("  station corner (%.1f, %.1f): ground %.2f" % (p[0], p[1], ground(*p)))
    xs = [p[0] for p in loc]
    ys = [p[1] for p in loc]
    xlo, xhi = min(xs), max(xs)
    yfront = loc[0][1]                       # the entrance front (points 1-2)
    hip_roof(SLATE, xlo + 0.2, xhi - 0.2, yfront, max(ys) - 0.6, EAVE, 3.0, over=0.45)
    wing_y0 = min(ys)
    hip_roof(SLATE, xlo + 0.2, -13.2, wing_y0, yfront + 0.8, EAVE, 1.8, over=0.4)
    for sx in (2.0, -12.0):
        stack(sx, yfront + 8.0, EAVE + 1.2, 3.0, w=0.9, d=0.9, brick=BR, pots=2)
    # iron cresting along the top of the main roof
    box("#3a3d40", (xlo + xhi) / 2, (yfront + max(ys) - 0.6) / 2, EAVE + 2.95, xhi - xlo - 15.8, 0.05, 0.4)
    for i, a, b, Le, nrm in edges(ring):
        entrance = abs(a[1] - yfront) < 0.05 and abs(b[1] - yfront) < 0.05 and Le > 15

        def deco(l, entrance=entrance):
            box("ch_brick_red", l / 2, -0.04, EAVE - 0.55, l, 0.1, 0.3)            # red brick band under the eaves
            box("ch_brick_red", l / 2, -0.04, -0.5, l, 0.08, 0.95)                 # plinth
            if entrance:
                # glazed front: a full-height screen of glass and slim mullions across the middle, doors in it
                g0, g1 = 4.0, l - 4.0
                gw = g1 - g0
                box(GLASS, (g0 + g1) / 2, -0.04, 0.0, gw, 0.04, 3.6)
                n = int(gw / 1.8)
                for k in range(n + 1):
                    box("#2d3236", g0 + gw * k / n, -0.08, 0.0, 0.09, 0.06, 3.6)
                for z in (2.4, 3.55):
                    box("#2d3236", (g0 + g1) / 2, -0.08, z, gw, 0.06, 0.08)
                for k in (n // 2 - 1, n // 2 + 1):
                    box("#3c4247", g0 + gw * (k + 0.5) / n, -0.09, 0.0, gw / n - 0.12, 0.04, 2.3)
                for cx in (2.0, l - 2.0):
                    round_window(cx, 0.0, 0.9, 1.3, 2.4, surround="ch_brick_red")
                # white canopy on cantilever brackets, valance, the station name board standing on its front edge
                box("#eeeeea", l / 2, -1.35, 3.3, l - 1.0, 2.7, 0.16)
                box("#f4f4f0", l / 2, -2.7, 2.85, l - 1.0, 0.05, 0.6)
                for e in (-1, 1):
                    box("#f4f4f0", l / 2 + e * (l - 1.0) / 2, -1.35, 2.85, 0.05, 2.7, 0.6)
                nb = int((l - 2.0) / 3.4)
                for k in range(nb + 1):
                    bx = 1.0 + (l - 2.0) * k / nb
                    beam("#5c6a66", (bx, -0.05, 2.0), (bx, -2.4, 3.3), 0.08)
                    box("#5c6a66", bx, -0.05, 2.0, 0.12, 0.1, 1.3)
                sign("sign_station", "#1f2f7a", l / 2, -2.76, 3.72, 7.0, 0.7, 0.08)
            else:
                n = int(l / 3.6)
                for k in range(n):
                    round_window(l * (k + 0.5) / n, 0.0, 0.9, 1.2, 2.3, surround="ch_brick_red")
        on_edge(a, b, deco)
    return export("chatham_station", Rz=F.rz, cam=(0.3, -1.0, 0.35), lens=40, zoom=0.9, origin=(ST_O[0], ST_Y0, ST_O[1]))


# ------------------------------------------------------------------------- 3. repeatable back-street types
# Origin at the middle of the street front at pavement level, front facing -y (game +Z before the game turns it).

def corner_pub():
    """Victorian corner pub, 10 x 11 m, three storeys: glazed green tiles and big windows on the ground floor,
    black fascia board (sign_pub) and a hanging board (sign_pub_hang) on the splayed corner. The corner is at
    +x; the -x side is a party wall (attach a terrace to it)."""
    GT, GT_DK = "#2f5d4a", "#24463a"
    W0, W1, D, C = -5.0, 5.0, 11.0, 1.5
    ring = ccw([(W0, 0.0), (W1 - C, 0.0), (W1, C), (W1, D), (W0, D)])
    GF, F1, F2, TOP = 4.0, 7.0, 9.8, 10.4
    prism(RED, ring, -0.5, TOP)
    hip_roof(SLATE, W0, W1, 0.0, D, TOP, 2.6, over=0.25)
    stack(W0 + 0.4, D * 0.55, TOP + 0.6, 2.6, brick=RED, pots=4)
    stack(W1 - 1.5, D - 1.0, TOP + 0.4, 2.4, brick=RED, pots=2)
    for i, a, b, Le, nrm in edges(ring):
        if nrm.x < -0.9:
            continue                                      # party wall
        corner = Le < 3.0
        back = nrm.y > 0.9
        front = nrm.y < -0.9

        def deco(l, corner=corner, back=back, front=front):
            box(STONE, l / 2, -0.1, TOP - 0.45, l + 0.15, 0.25, 0.4)              # cornice
            for z in (F1, F2):
                box(STONE, l / 2, -0.05, z - 0.2, l + 0.02, 0.1, 0.18)            # string courses
            if back:
                lean_window(l * 0.3, 0.0, 1.2, 1.0, 1.6)
                box("#3a2a20", l * 0.7, -0.03, 0.0, 1.0, 0.06, 2.2)
                lean_window(l * 0.5, 0.0, 4.8, 1.0, 1.6)
                return
            # ground floor: tiled stallriser and pilasters, big windows, fascia
            box(GT_DK, l / 2, -0.06, -0.5, l, 0.12, 1.4)
            box(GT, l / 2, -0.08, GF - 0.25, l + 0.1, 0.16, 0.3)
            if not front:
                box(SIGN, l / 2, -0.3, 3.07, l - 0.2, 0.08, 0.62)           # fascia (the lettered board is on the front)
            if corner:
                box("#3a2a20", l / 2, -0.03, 0.0, 1.2, 0.06, 2.6)
                box(GLASS, l / 2, -0.07, 0.4, 0.9, 0.03, 1.8)
                box(GLASS, l / 2, -0.03, 2.75, 1.2, 0.04, 0.5)
            else:
                n = max(1, int(l / 2.6))
                for k in range(n):
                    cx = l * (k + 0.5) / n
                    box(GLASS, cx, -0.04, 0.9, l / n - 0.6, 0.04, 2.1)
                    box(WHITE, cx, -0.07, 2.4, l / n - 0.6, 0.04, 0.06)
                    box(WHITE, cx, -0.07, 0.9, 0.06, 0.04, 2.1)
                for k in range(n + 1):
                    box(GT, l * k / n, -0.1, -0.5, 0.5, 0.2, 3.9)
                    box(GT_DK, l * k / n, -0.12, 3.2, 0.62, 0.24, 0.35)
            # upper floors: sashes with stone sills and heads
            n = 1 if corner else max(1, int(l / 2.8))
            for k in range(n):
                cx = l * (k + 0.5) / n
                for z0 in (F1 - 2.45, F2 - 2.2):
                    window(cx, 0.0, z0, 1.0 if corner else 1.1, 1.75, frame=WHITE, bars=(0, 1), sill=STONE)
                    box(STONE, cx, -0.06, z0 + 1.78, 1.4, 0.12, 0.22)
            if corner:
                # hanging board on an iron bracket over the corner door
                beam(BLACK, (l / 2, 0.0, 5.0), (l / 2, -1.3, 5.0), 0.04)
                sign("sign_pub_hang", SIGN, l / 2, -0.9, 4.25, 0.9, 1.2, 0.05, ang=math.pi / 2)
        on_edge(a, b, deco)
    # the fascia board runs round the front and the splay
    sign("sign_pub", SIGN, (W0 + W1 - C) / 2, -0.3, 3.38, (W1 - C - W0) - 0.4, 0.62, 0.08)
    return export("corner_pub", cam=(1.0, -1.2, 0.55), lens=45)


def shop_house():
    """Two-storey shop with a flat over, 6 m wide x 10 m deep: shopfront below with a recessed door, side door
    to the flat, fascia (tint_door: tinted per instance), two sashes above, slate roof with the ridge along the
    street. Repeat every 6 m (x from -3 to +3)."""
    W, D, GF, EAVE, RISE = 6.0, 10.0, 3.6, 6.4, 2.4
    box(STOCK, 0.0, D / 2, -0.5, W, D, EAVE + 0.5)
    gable_roof(SLATE, -W / 2, W / 2, 0.0, D, EAVE, RISE, over=0.3, xover=0.0)
    for x in (-W / 2, W / 2):
        poly(STOCK, [(x - 0.12, -0.3, EAVE - 0.05), (x + 0.12, -0.3, EAVE - 0.05), (x + 0.12, D / 2, EAVE + RISE + 0.12), (x - 0.12, D / 2, EAVE + RISE + 0.12)],
             [(0, 1, 2, 3)])
    stack(W / 2 - 0.4, D / 2 + 0.6, EAVE + RISE - 0.6, 1.6, brick=STOCK, pots=2)
    # shopfront: pilasters, stallriser, big window, recessed shop door; side door to the flat
    box("#2a2d30", -1.12, -0.05, -0.5, 3.45, 0.1, 1.1)
    box(GLASS, -1.0, -0.04, 0.6, 3.2, 0.04, 2.3)
    box(WHITE, -1.0, -0.07, 2.4, 3.2, 0.04, 0.06)
    box(WHITE, -1.0, -0.07, 0.6, 0.06, 0.04, 2.3)
    box("#3c4247", 1.25, -0.03, 0.0, 1.1, 0.06, 2.6)
    box(GLASS, 1.25, -0.07, 0.3, 0.8, 0.03, 1.9)
    box("tint_door", 2.4, -0.03, 0.0, 0.9, 0.06, 2.3)
    box(GLASS, 2.4, -0.04, 2.35, 0.9, 0.04, 0.4)
    for x in (-W / 2 + 0.15, 1.9, W / 2 - 0.15):
        box(STONE, x, -0.12, -0.5, 0.3, 0.24, GF + 0.5)
    box("tint_door", 0.0, -0.17, GF - 0.85, W, 0.18, 0.75)          # fascia
    box(STONE, 0.0, -0.22, GF - 0.1, W + 0.1, 0.36, 0.14)            # cornice over it
    for x in (-W / 2 + 0.15, W / 2 - 0.15):
        box(STONE, x, -0.2, GF - 1.0, 0.36, 0.4, 0.9)                 # consoles
    # flat: two sashes, string course, gutter
    for x in (-1.4, 1.4):
        window(x, 0.0, 4.2, 1.1, 1.6, frame=WHITE, bars=(0, 1), sill=STONE)
        box(STONE, x, -0.05, 5.82, 1.35, 0.1, 0.22)
    box("ch_brick_red", 0.0, -0.03, GF + 0.15, W, 0.06, 0.2)
    box(BLACK, 0.0, -0.32, EAVE - 0.12, W, 0.14, 0.12)
    # back: a window and a door
    box("#3a2a20", 1.5, D + 0.03, 0.0, 0.9, 0.06, 2.1)
    box(GLASS, -1.2, D + 0.03, 1.0, 1.0, 0.04, 1.3)
    box(GLASS, 0.0, D + 0.03, 4.3, 1.0, 0.04, 1.4)
    return export("shop_house", cam=(0.9, -1.4, 0.55), lens=45)


def engine_shed():
    """Two-road brick railway engine shed, 15 m wide x 36 m long, gable end with two arched track openings
    facing -y, pilastered side bays with round-headed windows, slate roof with a smoke vent along the ridge."""
    W, D, EAVE, RISE = 15.0, 36.0, 6.5, 3.6
    box(OLD, 0.0, D / 2, -0.5, W, D, EAVE + 0.5)
    gable_roof(SLATE, -W / 2, W / 2, 0.0, D, EAVE, RISE, over=0.35, xover=0.3, axis="y")
    for y in (0.0, D):
        gable_end(OLD, y + (0.15 if y == 0 else -0.15), -W / 2, W / 2, EAVE, RISE, t=0.3, axis="y")
    # smoke vent: a raised louvred box along the ridge with its own small roof
    box("#2a2624", 0.0, D / 2, EAVE + RISE - 0.3, 1.4, D - 4.0, 0.9)
    gable_roof(SLATE, -0.9, 0.9, 2.0, D - 2.0, EAVE + RISE + 0.6, 0.4, over=0.15, xover=0.1, axis="y")
    # front: two arched openings (dark inside), brick arches, pilasters, stone kneelers and a roundel
    for cx in (-3.6, 3.6):
        box("#141414", cx, -0.02, 0.0, 4.4, 0.04, 4.2)
        halfdisc("#141414", cx, -0.025, 4.2, 2.2, 8)
        arch("ch_brick_red", cx, 0.0, 4.2, 2.2, 2.65, 0.14, 8)
        for e in (-1, 1):
            box(STONE, cx + e * 2.4, -0.07, 4.05, 0.6, 0.14, 0.25)
        box(STONE, cx, -0.15, 6.55, 0.5, 0.15, 0.6)
    for x in (-W / 2 + 0.3, 0.0, W / 2 - 0.3):
        box(OLD, x, -0.12, -0.5, 0.6, 0.24, EAVE + 0.4)
    for e in (-1, 1):
        box(STONE, e * (W / 2 - 0.15), -0.2, EAVE - 0.1, 0.6, 0.5, 0.35)
    placed(lambda: halfdisc("#141414", 0.0, 0.0, 0.0, 0.6, 8), Matrix.Translation((0, -0.03, EAVE + 1.4)))
    placed(lambda: halfdisc("#141414", 0.0, 0.0, 0.0, 0.6, 8), Matrix.Translation((0, -0.03, EAVE + 1.4)) @ Matrix.Rotation(math.pi, 4, "Y"))
    placed(lambda: arch(STONE, 0.0, 0.0, 0.0, 0.6, 0.78, 0.1, 10), Matrix.Translation((0, -0.02, EAVE + 1.4)))
    placed(lambda: arch(STONE, 0.0, 0.0, 0.0, 0.6, 0.78, 0.1, 10), Matrix.Translation((0, -0.02, EAVE + 1.4)) @ Matrix.Rotation(math.pi, 4, "Y"))
    # side bays every 4.5 m: pilasters and round-headed windows
    for sx, ang in ((W / 2, math.pi / 2), (-W / 2, -math.pi / 2)):
        def side(l=D, s=sx):
            nb = 8
            for k in range(nb + 1):
                box(OLD, l * k / nb, -0.12, -0.5, 0.55, 0.24, EAVE + 0.3)
            for k in range(nb):
                round_window(l * (k + 0.5) / nb, 0.0, 2.2, 1.6, 3.0, frame="#3a3d40", surround="ch_brick_red")
            box("ch_brick_red", l / 2, -0.06, EAVE - 0.45, l, 0.12, 0.35)
        if sx > 0:
            placed(side, Matrix.Translation((sx, 0.0, 0.0)) @ Matrix.Rotation(ang, 4, "Z"))
        else:
            placed(side, Matrix.Translation((sx, D, 0.0)) @ Matrix.Rotation(ang, 4, "Z"))
    return export("engine_shed", cam=(0.9, -1.2, 0.55), lens=40)


def brick_warehouse():
    """Three-storey brick warehouse, 20 m wide x 14 m deep: a stack of timber loading doors up the middle under a
    gabled hoist housing (cathead) with its beam, rows of segmental-headed windows, low slate roof."""
    W, D, EAVE, RISE = 20.0, 14.0, 11.0, 2.6
    FL = (0.0, 3.9, 7.4)
    box(OLD, 0.0, D / 2, -0.5, W, D, EAVE + 0.5)
    gable_roof(SLATE, -W / 2, W / 2, 0.0, D, EAVE, RISE, over=0.3, xover=0.2)
    for x in (-W / 2 + 0.15, W / 2 - 0.15):
        gable_end(OLD, x, 0.0, D, EAVE, RISE, t=0.3)
    box("#5a3a30", 0.0, -0.04, -0.5, W, 0.08, 1.0)
    for z in (3.75, 7.25):
        box("ch_brick_red", 0.0, -0.04, z, W, 0.08, 0.2)
    box("ch_brick_red", 0.0, -0.08, EAVE - 0.5, W + 0.05, 0.16, 0.5)
    # loading doors up the middle, with a brick surround, a big ground-floor cart door
    for i, z in enumerate(FL):
        w, h = (3.4, 3.4) if i == 0 else (2.0, 2.6)
        z0 = 0.0 if i == 0 else z + 0.3
        box("ch_timber", 0.0, -0.03, z0, w, 0.06, h)
        box("#3a2c22", 0.0, -0.07, z0, 0.08, 0.04, h)
        for e in (-1, 1):
            box("ch_brick_red", e * (w / 2 + 0.2), -0.07, z0, 0.4, 0.14, h + 0.2)
        box("ch_brick_red", 0.0, -0.08, z0 + h, w + 0.8, 0.16, 0.35)
        if i:
            box("#3a3d40", 0.0, -0.4, z0 - 0.06, w + 0.2, 0.8, 0.08)     # landing plate
    # hoist housing: a small gable standing out of the roof with the hoist beam
    box(OLD, 0.0, 0.55, EAVE - 0.3, 3.0, 2.9, 1.5)
    gable_roof(SLATE, -1.6, 1.6, -0.9, 1.6, EAVE + 1.2, 1.0, over=0.15, xover=0.0, axis="y")
    gable_end(OLD, -0.9, -1.5, 1.5, EAVE + 1.2, 1.0, t=0.1, axis="y")
    beam("ch_timber", (0.0, 0.2, EAVE + 0.6), (0.0, -1.9, EAVE + 0.6), 0.22, 0.28)
    beam(BLACK, (0.0, -1.8, EAVE + 0.5), (0.0, -1.8, EAVE - 1.8), 0.015, verts=4)
    cyl(BLACK, 0.0, -1.8, EAVE - 2.0, 0.2, 0.1, 6)
    # windows: segmental heads, three each side of the doors per floor
    for i, z in enumerate(FL):
        for e in (-1, 1):
            for k in range(3):
                cx = e * (3.6 + k * 2.4)
                z0 = z + (1.0, 0.7, 0.5)[i]
                lean_window(cx, 0.0, z0, 1.3, 1.8, frame="#e2e0d8", bar=True, sill=STONE)
                arch("ch_brick_red", cx, 0.0, z0 + 1.65, 0.7, 0.88, 0.06, 4)
    # gable-end windows and a downpipe at each corner
    for sx, ang in ((W / 2, math.pi / 2), (-W / 2, -math.pi / 2)):
        def side():
            for z in (1.0, 4.6, 8.1):
                for cx in (-3.5, 3.5):
                    lean_window(cx, 0.0, z, 1.2, 1.7, frame="#e2e0d8")
        placed(side, Matrix.Translation((sx, D / 2, 0.0)) @ Matrix.Rotation(ang, 4, "Z"))
    for x in (-W / 2 + 0.25, W / 2 - 0.25):
        cyl(BLACK, x, -0.12, 0.0, EAVE, 0.06, 6)
    return export("brick_warehouse", cam=(0.9, -1.3, 0.5), lens=45)


ALL = {"old_fire_station": fire_station, "chatham_station": station, "corner_pub": corner_pub,
       "shop_house": shop_house, "engine_shed": engine_shed, "brick_warehouse": brick_warehouse}

if __name__ == "__main__":
    with open(LOG, "w") as f:
        f.write("")
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    names = argv or list(ALL)
    for nm in names:
        try:
            reset()
            ALL[nm]()
        except Exception:
            log("%s FAILED\n%s" % (nm, traceback.format_exc()))
    log("DONE")
