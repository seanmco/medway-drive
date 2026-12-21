# Crimean War Memorial Arch, Brompton Barracks, Gillingham (1860-61, Matthew Digby Wyatt): a free-standing pale
# Portland-stone triumphal arch to the Royal Engineers who fell in the Crimea. A tall round-headed centre opening
# (wide enough for a car) between two smaller round-headed side openings for walkers; engaged Corinthian columns
# flank the centre arch on both faces, pilasters mark the outer piers; full entablature breaking forward over the
# columns, an attic storey with the inscription panel and wreathed end blocks, and a crowning block on top.
# Sizes follow the game's old box builder (scripts/lm_maritime.gd _crimean_arch: 13.6 m wide, 4.2 m deep,
# piers to 8.2 m, attic to 11.5, crown block to 12.4); the arch is not in the map data.
#
# Run: blender-launcher.exe --background --python tools/blender/lm_crimean_arch.py
# (log: tools/blender/crimean_arch.log)
# Modelled in a local frame (x = u, across the arch; -y = the kit's +v face), then turned onto the kit's u axis
# game (0.400, -0.916): Blender x = game x - OX, Blender -y = game z - OZ, z = height above Y0.
import bpy, bmesh, math, os, sys, traceback
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, cyl, arch, finish, reset

LOG = os.path.join(kit.HERE, "crimean_arch.log")

OX, OZ, Y0 = 262.1, -351.4, 37.9
# kit u axis in game (x, z) = (0.40019, -0.91643); in Blender (x, -z) = (0.40019, 0.91643)
TURN = math.atan2(0.91643, 0.40019)
CAM = tuple(float(c) for c in os.environ.get("CA_CAM", "0.68,-0.95,0.3").split(","))

ST, GREY, DARK, BRONZE = "ch_ashlar_lt", "ch_greystone", "#2b2a27", "#4d463c"
TR = "#d9d1bf"   # smooth dressed stone: columns, mouldings, archivolts (flat, so they read against the ashlar)

D = 2.1            # half depth of the piers (faces at y = +-D)
TOP_PIER = 8.0     # piers and spandrels rise to the architrave


def pierced(key, x0, x1, zs, ztop, cx, r, y0, y1, segs=12):
    """A slab filling x0..x1, zs..ztop in the x-z plane, from y0 to y1, with a semicircular head of radius r
    centred (cx, zs) cut out of its foot: arch spandrels whose arc faces make the soffit."""
    pts = [(x0, ztop), (x0, zs)]
    for i in range(segs + 1):
        a = math.pi - math.pi * i / segs
        pts.append((cx + math.cos(a) * r, zs + math.sin(a) * r))
    pts += [(x1, zs), (x1, ztop)]
    clean = []
    for p in pts:
        if not clean or (abs(p[0] - clean[-1][0]) > 1e-4 or abs(p[1] - clean[-1][1]) > 1e-4):
            clean.append(p)
    if abs(clean[0][0] - clean[-1][0]) < 1e-4 and abs(clean[0][1] - clean[-1][1]) < 1e-4:
        clean.pop()
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in clean]
    b = [bm.verts.new((x, y1, z)) for x, z in clean]
    bm.faces.new(a)
    bm.faces.new(list(reversed(b)))
    n = len(clean)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([a[i], a[j], b[j], b[i]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return kit._obj("pierced", bm, key)


def disc(key, x, yf, z, r, t, sgn):
    """A round boss / wreath standing t out of the face at yf (sgn -1 = front face, +1 = back)."""
    beam(key, (x, yf, z), (x, yf + sgn * t, z), r, verts=12)


def words(x0, x1, z, yf, sgn, n, h=0.16):
    """A line of inscription: n bronze word-blocks between x0 and x1."""
    gap = 0.18
    w = (x1 - x0 - gap * (n - 1)) / n
    for i in range(n):
        cx = x0 + w / 2 + i * (w + gap)
        box(BRONZE, cx, yf + sgn * 0.015, z, w * (0.75 + 0.25 * ((i * 7) % 3) / 2), 0.03, h)


def build():
    reset()
    # ---------------- piers on a grey plinth
    for s in (-1, 1):
        for cx, w in ((s * 6.05, 1.5), (s * 2.8, 1.2)):
            box(ST, cx, 0, -0.4, w, 2 * D, TOP_PIER + 0.4)
            box(GREY, cx, 0, -0.4, w + 0.2, 2 * D + 0.2, 1.3)                  # plinth
            box(TR, cx, 0, 0.9, w + 0.12, 2 * D + 0.12, 0.14)                  # plinth moulding
            box(TR, cx, 0, 3.3, w + 0.12, 2 * D + 0.12, 0.22)                 # side-arch impost band
        box(TR, s * 2.8, 0, 5.2, 1.32, 2 * D + 0.12, 0.26)                    # centre-arch impost
        # side openings (1.9 m wide, crown 4.2) and their spandrels up to the architrave
        pierced(ST, s * 4.35 - 0.95, s * 4.35 + 0.95, 3.5, TOP_PIER, s * 4.35, 0.95, -D, D, segs=10)
        for yf, sg in ((-D, -1), (D, 1)):
            y_out = yf + sg * 0.1
            arch(TR, s * 4.35, y_out if sg > 0 else yf, 3.5, 0.95, 1.2, 0.1, segs=10)   # archivolt
            box(TR, s * 4.35, yf + sg * 0.08, 4.3, 0.34, 0.16, 0.5)                    # keystone
            # sunk panel with a laurel wreath above each side arch
            box(GREY, s * 4.35, yf + sg * 0.02, 5.15, 1.45, 0.04, 2.15)
            box(TR, s * 4.35, yf + sg * 0.03, 5.05, 1.65, 0.06, 0.1)
            box(TR, s * 4.35, yf + sg * 0.03, 7.3, 1.65, 0.06, 0.1)
            disc(TR, s * 4.35, yf + sg * 0.04, 6.22, 0.45, 0.08, sg)
            disc(GREY, s * 4.35, yf + sg * 0.12, 6.22, 0.3, 0.02, sg)
            # outer-pier pilasters with base and capital
            px = s * 6.05
            box(TR, px, yf + sg * 0.06, 0.9, 0.9, 0.12, 6.6)
            box(TR, px, yf + sg * 0.08, 0.9, 1.05, 0.16, 0.3)
            box(TR, px, yf + sg * 0.09, 7.4, 1.1, 0.18, 0.6)
            box(GREY, px, yf + sg * 0.13, 1.6, 0.5, 0.02, 1.2)                     # tablet low on the pier
            # engaged Corinthian columns either side of the centre arch
            cx = s * 2.8
            cy = yf + sg * 0.18
            box(GREY, cx, yf + sg * 0.27, -0.4, 0.95, 0.55, 1.3)                   # pedestal
            box(TR, cx, yf + sg * 0.29, 0.9, 1.05, 0.6, 0.16)                      # pedestal cap
            cyl(TR, cx, cy, 1.06, 0.22, 0.42, verts=12)                            # base torus
            cyl(TR, cx, cy, 1.28, 5.9, 0.33, verts=12, r_top=0.29)                 # shaft
            cyl(TR, cx, cy, 7.18, 0.52, 0.29, verts=12, r_top=0.43)                # bell of the capital
            box(TR, cx, cy, 7.7, 0.95, 0.95, 0.3)                                  # abacus
            # entablature breaking forward over the column
            box(TR, cx, yf + sg * 0.33, TOP_PIER, 1.05, 0.66, 1.0)
            box(TR, cx, yf + sg * 0.42, 9.0, 1.3, 0.84, 0.4)
        # end faces of the outer piers: tall sunk panel
        box(GREY, s * 6.81, 0, 1.6, 0.04, 2.6, 5.4)

    # ---------------- centre opening (4.4 m wide, springing 5.3, crown 7.5)
    pierced(ST, -2.2, 2.2, 5.3, TOP_PIER, 0.0, 2.2, -D, D, segs=16)
    for yf, sg in ((-D, -1), (D, 1)):
        arch(TR, 0.0, yf + 0.12 if sg > 0 else yf, 5.3, 2.2, 2.62, 0.12, segs=16)       # archivolt
        box(TR, 0.0, yf + sg * 0.12, 7.25, 0.62, 0.24, 0.85)                           # keystone
        disc(GREY, -1.55, yf + sg * 0.02, 7.25, 0.32, 0.06, sg)                         # spandrel roundels
        disc(GREY, 1.55, yf + sg * 0.02, 7.25, 0.32, 0.06, sg)
    # coffer ribs across the vault
    for y in (-1.2, -0.4, 0.4, 1.2):
        arch(GREY, 0.0, y + 0.06, 5.3, 2.08, 2.2, 0.12, segs=16)
    for s in (-1, 1):
        box(GREY, s * 2.14, 0, 5.3, 0.12, 2 * D, 0.06)

    # ---------------- entablature 8.0-9.4
    box(ST, 0, 0, TOP_PIER, 13.6, 2 * D, 0.5)                  # architrave
    box(TR, 0, 0, TOP_PIER + 0.38, 13.75, 2 * D + 0.1, 0.12)    # architrave fascia
    box(ST, 0, 0, 8.5, 13.6, 2 * D, 0.5)                        # frieze
    box(TR, 0, 0, 9.0, 14.0, 2 * D + 0.2, 0.18)                 # bed moulding
    box(TR, 0, 0, 9.18, 14.4, 2 * D + 0.7, 0.22)                # corona
    for s in (-1, 1):
        for yf, sg in ((-D, -1), (D, 1)):
            for x in (s * 4.35,):
                box(GREY, x, yf + sg * 0.02, 8.58, 1.4, 0.04, 0.34)  # frieze panel over the side arches
        for i in range(10):                                         # modillion blocks under the corona
            x = s * (0.6 + i * 0.68)
            for yf, sg in ((-D, -1), (D, 1)):
                box(TR, x, yf + sg * 0.21, 9.0, 0.16, 0.22, 0.18)

    # ---------------- attic 9.4-11.2 with end blocks over the outer piers
    box(ST, 0, 0, 9.4, 10.0, 2 * D - 0.2, 1.8)
    box(GREY, 0, 0, 9.4, 10.2, 2 * D, 0.25)                    # attic base course
    for s in (-1, 1):
        box(ST, s * 6.05, 0, 9.4, 2.0, 2 * D + 0.1, 1.8)
        box(TR, s * 6.05, 0, 9.4, 2.1, 2 * D + 0.2, 0.3)
        for yf, sg in ((-(D + 0.05), -1), (D + 0.05, 1)):
            disc(TR, s * 6.05, yf, 10.35, 0.5, 0.1, sg)                 # wreath
            disc(GREY, s * 6.05, yf + sg * 0.08, 10.35, 0.33, 0.03, sg)
        # (end faces)
        box(GREY, s * 7.06, 0, 9.85, 0.04, 2.6, 1.0)
    for yf, sg in ((-(D - 0.1), -1), (D - 0.1, 1)):
        box(GREY, 0, yf + sg * 0.02, 9.75, 7.6, 0.04, 1.2)             # inscription panel
        for z in (9.72, 10.92):
            box(TR, 0, yf + sg * 0.04, z, 7.9, 0.08, 0.1)
        for x in (-3.9, 3.9):
            box(TR, x, yf + sg * 0.04, 9.72, 0.12, 0.08, 1.3)
        words(-3.2, 3.2, 10.5, yf + sg * 0.04, sg, 3, 0.2)
        words(-3.5, 3.5, 10.1, yf + sg * 0.04, sg, 5, 0.15)
    # attic cornice
    box(TR, 0, 0, 11.2, 14.2, 2 * D + 0.4, 0.12)
    box(TR, 0, 0, 11.32, 14.5, 2 * D + 0.6, 0.2)

    # ---------------- crowning block 11.5-12.4 with its own cornice, raised panel and acroteria blocks
    box(ST, 0, 0, 11.52, 5.2, 3.0, 0.9)
    box(GREY, 0, 0, 11.52, 5.4, 3.2, 0.18)
    box(TR, 0, 0, 12.42, 5.5, 3.3, 0.14)
    for yf, sg in ((-1.5, -1), (1.5, 1)):
        box(GREY, 0, yf + sg * 0.02, 11.8, 3.4, 0.04, 0.45)
    for s in (-1, 1):
        box(ST, s * 6.05, 0, 11.52, 1.6, 2.6, 0.35)                # low pedestals at the attic ends
        box(TR, s * 6.05, 0, 11.87, 1.7, 2.7, 0.08)

    # turn the whole model onto the kit's u axis (vertex data, objects stay unrotated)
    rot = Matrix.Rotation(TURN, 4, "Z")
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.transform(rot)
    return finish("crimean_arch", cam=CAM, lens=45, zoom=0.95)


if __name__ == "__main__":
    out = []
    try:
        out.append(build())
    except Exception:
        out.append("FAILED\n" + traceback.format_exc())
    with open(LOG, "w") as f:
        f.write("\n".join(out) + "\nDONE\n")
