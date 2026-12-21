# Temple Manor, Knight Road, Strood: the 13th-century Knights Templar hall of pale ragstone and flint rubble
# (undercroft below, first-floor hall above lit by stone-dressed lancets) under a steep old clay-tile roof,
# with 17th-century red brick additions at both ends: the taller three-storey block on the west with gables
# to north and south, a big brick stack where it meets the hall, and a lower hipped block on the east with a
# white glazed upper room. A tiled timber porch and open stair climb to the first-floor hall door on the
# north (lawn) side. Built on the mapped OpenStreetMap outline (tile t_-3_0) for Medway Drive.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_temple_manor.py
# (log: tools/blender/temple_manor.log)
# Modelled in a local frame (x = east along the hall, y = north), then turned by the mapped outline's
# slight skew: Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, gable_roof, gable_end, hip_roof, arch, finish, reset

LOG = os.path.join(kit.HERE, "temple_manor.log")

OX, OZ, Y0 = -2813.7, 63.7, 5.6
# east along the hall in game (x, z) is (0.9999, 0.0148); in Blender (x, -z) that is a turn of -0.0148 rad
TURN = math.atan2(-0.0148, 0.9999)
CAM = tuple(float(c) for c in os.environ.get("TM_CAM", "-0.55,1.0,0.42").split(","))

RAG, ASH, BRICK, TILE = "ch_rag", "ch_ashlar_lt", "ch_brick_old", "ch_tile"
TIMBER, GLASS, FRAME, PAINT, DOOR, DARK = "ch_timber", "glass", "#e8e6df", "#eeeeea", "#4a3322", "#1a1a1a"


def slab(key, face, f, pts, o0, o1):
    """A flat piece lying on a wall face: `pts` are (along, height) points on the face plane at `f`;
    it stands from o0 to o1 metres out of the wall. face: N, S, E or W (outward normal)."""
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


def casement(face, f, c, z0, w, h, nx=1, nz=1, frame=FRAME, head=BRICK):
    """Brick-headed casement: glass just proud of the wall, frame and glazing bars over it."""
    rect(GLASS, face, f, c, z0, w, h, 0.0, 0.03)
    t = 0.08
    for dc in (-w / 2 + t / 2, w / 2 - t / 2):
        rect(frame, face, f, c + dc, z0, t, h, 0.03, 0.08)
    for zz in (z0, z0 + h - t):
        rect(frame, face, f, c, zz, w, t, 0.03, 0.08)
    for i in range(1, nx + 1):
        rect(frame, face, f, c - w / 2 + w * i / (nx + 1), z0, 0.05, h, 0.03, 0.07)
    for i in range(1, nz + 1):
        rect(frame, face, f, c, z0 + h * i / (nz + 1) - 0.025, w, 0.05, 0.03, 0.07)
    if head:
        rect(head, face, f, c, z0 + h, w + 0.3, 0.22, 0.0, 0.06)      # rubbed brick head
        rect(head, face, f, c, z0 - 0.1, w + 0.2, 0.1, 0.0, 0.1)      # sill


def lancet(face, f, c, z0, w, h, glaze="#1b2228", surround=ASH):
    """Pointed lancet with a dressed stone surround."""
    s = w * 0.7
    def shape(ww, zb, hh):
        return [(c - ww / 2, zb), (c + ww / 2, zb), (c + ww / 2, zb + hh - ww * 0.75), (c, zb + hh),
                (c - ww / 2, zb + hh - ww * 0.75)]
    slab(surround, face, f, shape(w + 0.36, z0 - 0.15, h + 0.33), 0.0, 0.04)
    slab(glaze, face, f, shape(w, z0, h), 0.04, 0.07)


def build():
    reset()
    # ---------------- stone hall (e -4.2..6.2, n +-4.3), eaves 5.6, ridge 9.2
    box(RAG, 1.0, 0.0, -0.6, 10.4, 8.6, 6.2)
    box(RAG, 1.0, 0.0, -0.6, 10.6, 8.8, 0.9)                          # rubble plinth
    gable_end(RAG, 6.05, -4.3, 4.3, 5.6, 3.45, t=0.3)                  # east gable above the hipped block
    gable_roof(TILE, -7.0, 6.2, -4.3, 4.3, 5.6, 3.6, over=0.35, xover=0.3)
    for fn, fy in (("N", 4.4), ("S", -4.4)):
        for e in (4.6, 1.8) + ((-1.4,) if fn == "S" else ()):
            lancet(fn, fy, e, 3.0, 0.45, 1.7)
    for e in (4.6, 1.8, -1.4):
        lancet("S", -4.4, e, 0.55, 0.28, 0.85, glaze=DARK)            # undercroft slits
    # undercroft door (north) and the arched undercroft entrance under the porch
    slab(ASH, "N", 4.4, [(2.25, 0.0), (3.75, 0.0), (3.75, 1.75), (3.0, 2.35), (2.25, 1.75)], 0.0, 0.04)
    slab(DOOR, "N", 4.4, [(2.45, 0.0), (3.55, 0.0), (3.55, 1.65), (3.0, 2.1), (2.45, 1.65)], 0.04, 0.08)
    rect(DARK, "N", 4.4, -1.4, 0.0, 1.3, 1.3, 0.0, 0.03)
    arch(ASH, -1.4, 4.4 + 0.08, 1.3, 0.65, 0.85, 0.08, segs=8)
    rect(ASH, "N", 4.4, -2.15, 0.0, 0.2, 1.3, 0.0, 0.08)
    rect(ASH, "N", 4.4, -0.65, 0.0, 0.2, 1.3, 0.0, 0.08)
    # first-floor hall door at the head of the stair
    slab(ASH, "N", 4.4, [(-2.0, 2.65), (-0.8, 2.65), (-0.8, 4.3), (-1.4, 4.9), (-2.0, 4.3)], 0.0, 0.04)
    slab(DOOR, "N", 4.4, [(-1.85, 2.65), (-0.95, 2.65), (-0.95, 4.2), (-1.4, 4.65), (-1.85, 4.2)], 0.04, 0.08)
    # dressed quoins on the hall's exposed east corners
    for n in (-4.3, 4.3):
        for i in range(7):
            z = 0.3 + i * 0.75
            box(ASH, 6.12, n, z, 0.3 if i % 2 else 0.2, 0.2 if i % 2 else 0.3, 0.36)

    # ---------------- west brick block (e -10.1..-4.2, n +-4.75), eaves 7.0, gables N and S
    box(BRICK, -7.15, 0.0, -0.6, 5.9, 9.5, 7.6)
    for n, fn in ((4.75, "N"), (-4.75, "S")):
        gable_end(BRICK, n + (-0.15 if n > 0 else 0.15), -10.1, -4.2, 7.0, 2.75, t=0.3, axis="y")
        for zz in (3.1, 5.5):
            rect(BRICK, fn, n, -7.15, zz, 5.9, 0.2, 0.0, 0.07)        # string courses
        casement(fn, n, -7.15, 1.2, 1.9, 1.1, nx=2, nz=1)
        casement(fn, n, -7.15, 3.9, 1.9, 1.1, nx=2, nz=1)
        casement(fn, n, -7.15, 7.25, 1.0, 1.0, nx=1, nz=1)            # attic light in the gable
    for zz in (3.1, 5.5):
        rect(BRICK, "W", -10.1, 0.0, zz, 9.5, 0.2, 0.0, 0.07)
    casement("W", -10.1, 0.0, 1.2, 1.9, 1.1, nx=2, nz=1)
    casement("W", -10.1, 0.0, 3.9, 1.9, 1.1, nx=2, nz=1)
    casement("W", -10.1, -2.9, 1.2, 0.8, 1.1, nx=0, nz=1)
    casement("W", -10.1, 2.9, 3.9, 0.8, 1.1, nx=0, nz=1)
    # ground floor door into the west block (south side)
    rect(DOOR, "S", -4.75, -9.0, 0.0, 1.0, 2.1, 0.0, 0.06)
    rect(BRICK, "S", -4.75, -9.0, 2.1, 1.3, 0.25, 0.0, 0.06)
    gable_roof(TILE, -10.1, -4.2, -4.75, 4.75, 7.0, 2.9, over=0.3, xover=0.3, axis="y")
    # big brick stack on the ridge where the hall meets the west block
    box(BRICK, -4.0, 0.0, 6.6, 1.3, 1.3, 4.6)
    box(BRICK, -4.0, 0.0, 11.2, 1.5, 1.5, 0.2)
    box(BRICK, -4.0, 0.0, 11.4, 1.0, 1.0, 0.45)
    for dx in (-0.25, 0.25):
        kit.cyl("#8a4a36", -4.0 + dx, 0.0, 11.85, 0.4, 0.13, verts=8)

    # ---------------- east block (e 6.2..10.1, n +-4.0), hipped, with the glazed white upper room
    box(BRICK, 8.15, 0.0, -0.6, 3.9, 8.0, 5.2)
    box(PAINT, 8.19, 0.0, 3.0, 3.98, 8.16, 1.6)
    hip_roof(TILE, 6.2, 10.1, -4.0, 4.0, 4.6, 2.6, over=0.3)
    casement("E", 10.18, 0.0, 3.15, 6.6, 1.0, nx=5, nz=0, head=None)
    for fn, fy in (("N", 4.08), ("S", -4.08)):
        casement(fn, fy, 8.2, 3.15, 3.0, 1.0, nx=2, nz=0, head=None)
        casement(fn, fy - (0.0), 8.2, 1.0, 1.4, 1.1, nx=1, nz=1)
    rect(DOOR, "E", 10.1, 0.0, 0.0, 1.0, 2.0, 0.0, 0.06)
    rect(BRICK, "E", 10.1, 0.0, 2.0, 1.3, 0.25, 0.0, 0.06)
    # small brick stack on the east block's hip
    box(BRICK, 9.0, 2.2, 5.0, 0.7, 0.9, 2.9)
    box(BRICK, 9.0, 2.2, 7.9, 0.9, 1.1, 0.15)

    # ---------------- timber porch and stair (north side)
    box(TIMBER, -1.4, 5.35, 2.45, 2.4, 1.9, 0.2)                      # landing
    for e in (-2.5, -0.3):
        for n in (4.5, 6.2):
            box(TIMBER, e, n, -0.6, 0.16, 0.16, 4.95)                 # down to the walls' foot for the slope
        beam(TIMBER, (e, 4.5, 4.35), (e, 6.2, 4.35), 0.14)
    for e0, e1 in ((-2.5, -0.3),):
        beam(TIMBER, (e0, 6.2, 4.3), (e1, 6.2, 4.3), 0.14)
        beam(TIMBER, (e0, 6.2, 3.55), (e1, 6.2, 3.55), 0.08)          # handrail
        beam(TIMBER, (e0, 6.2, 3.0), (e1, 6.2, 3.0), 0.06)
        for i in range(1, 8):
            e = e0 + (e1 - e0) * i / 8
            box(TIMBER, e, 6.2, 2.65, 0.05, 0.05, 0.9)
    for n in (4.5, 6.2):
        beam(TIMBER, (-0.3, n, 3.0), (-0.3, n, 3.55), 0.08)
    beam(TIMBER, (-0.3, 4.5, 3.55), (-0.3, 6.2, 3.55), 0.08)
    beam(TIMBER, (-0.3, 4.5, 3.0), (-0.3, 6.2, 3.0), 0.06)
    # porch roof: tiled gable, ridge running out from the hall, open truss on its end
    gable_roof(TILE, -2.7, -0.1, 4.0, 6.3, 4.35, 1.05, over=0.2, xover=0.15, axis="y")
    beam(TIMBER, (-2.6, 6.3, 4.3), (-1.4, 6.3, 5.35), 0.1)
    beam(TIMBER, (-0.2, 6.3, 4.3), (-1.4, 6.3, 5.35), 0.1)
    beam(TIMBER, (-1.4, 6.3, 4.35), (-1.4, 6.3, 5.3), 0.08)
    # stair down to the west along the porch side, 7 risers
    steps, rise, run = 6, 2.6 / 7, 0.42
    for i in range(steps):
        e = -2.6 - (i + 0.5) * run
        box(TIMBER, e, 5.75, 2.6 - (i + 1) * rise - 0.06, run + 0.04, 1.0, 0.06)
    top, bot = (-2.6, 0, 2.6), (-2.6 - (steps + 1) * run, 0, 0.0)
    for n in (5.22, 6.28):
        beam(TIMBER, (top[0], n, top[2] - 0.15), (bot[0] - 0.4, n, -0.4), 0.07, 0.25)
    beam(TIMBER, (-2.5, 6.3, 3.55), (bot[0] + 0.1, 6.3, 0.95), 0.07)  # stair handrail
    box(TIMBER, bot[0] + 0.1, 6.3, -0.6, 0.12, 0.12, 1.6)              # newel post
    box(TIMBER, -2.6 - 3.5 * run, 6.3, -0.6, 0.1, 0.1, 2.85)
    for i in range(1, 6):
        e = -2.5 + (bot[0] + 0.1 + 2.5) * i / 6
        z = 3.55 + (0.95 - 3.55) * i / 6
        box(TIMBER, e, 6.3, z - 0.85, 0.05, 0.05, 0.85)

    # ---------------- downpipes
    for e, n in ((-4.05, 4.42), (6.05, 4.42), (-4.05, -4.42), (6.05, -4.42)):
        box("#3a3a3a", e, n, 0.0, 0.08, 0.08, 5.5)

    # turn the whole model onto the mapped outline's bearing (vertex data, objects stay unrotated)
    rot = Matrix.Rotation(TURN, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(rot)
    return finish("temple_manor", cam=CAM, lens=45, zoom=0.9)


if __name__ == "__main__":
    out = []
    try:
        out.append(build())
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
