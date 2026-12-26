# Hoo St Werburgh street fronts: the small set of repeated parts that stand round the houses of Knights Road
# (front walls, fences, hedges, garages, lamps, poles ...). One .glb with one mesh per part, plus "<part>_far"
# versions of a few triangles. scripts/lm_sv_hoo_fronts.gd repeats them down the street with MultiMeshes.
#
# Axes as tools/blender/kit.py: Blender x = along the front, left to right as seen from the road; Blender -y = towards
# the road (game +Z); z = up. "Unit" parts run 0..1 along x and 0..1 up, and the game stretches them to size.
# Materials are the game's keys: hf_brick, hf_wood, hf_conc, hf_leaf (textured, tinted per instance) and hf_paint
# (the vertex colour, tinted per instance).
#   blender-launcher.exe --background --python hoo_fronts.py -- <output folder>
import bpy, bmesh, math, os, random, sys

OUT = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else os.path.dirname(os.path.abspath(__file__))
rng = random.Random(11)
V, F, M, C, U = [], [], [], [], []
PARTS = []
TINT = {"hf_brick": "#94604c", "hf_wood": "#8d7a64", "hf_conc": "#b4afa4", "hf_leaf": "#49602d", "hf_paint": "#ffffff"}


def lin(h):
    h = h.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255.0
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def face(mat, pts, col="#ffffff", uv=None):
    b = len(V)
    V.extend(pts)
    F.append(tuple(range(b, b + len(pts))))
    M.append(mat)
    C.append(lin(col))
    U.append(uv)


def box(mat, x0, x1, y0, y1, z0, z1, col="#ffffff", skip=""):
    """Box between the given limits; skip: faces left out, of l r f b t u (left right front back top under)."""
    p = [(x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0), (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)]
    for k, ix in (("f", (0, 1, 5, 4)), ("r", (1, 2, 6, 5)), ("b", (2, 3, 7, 6)), ("l", (3, 0, 4, 7)), ("t", (4, 5, 6, 7)), ("u", (3, 2, 1, 0))):
        if k not in skip:
            face(mat, [p[i] for i in ix], col)


def cbox(mat, cx, cy, sx, sy, z0, z1, col="#ffffff", skip="u"):
    box(mat, cx - sx / 2, cx + sx / 2, cy - sy / 2, cy + sy / 2, z0, z1, col, skip)


def tube(mat, pts, radii, n=6, col="#ffffff", cap=True):
    """Round member through the points, one radius a point."""
    rings = []
    for i, p in enumerate(pts):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        d = [b[k] - a[k] for k in range(3)]
        L = math.sqrt(sum(q * q for q in d)) or 1.0
        d = [q / L for q in d]
        ref = (0, 1, 0) if abs(d[1]) < 0.9 else (1, 0, 0)
        u = (d[1] * ref[2] - d[2] * ref[1], d[2] * ref[0] - d[0] * ref[2], d[0] * ref[1] - d[1] * ref[0])
        lu = math.sqrt(sum(q * q for q in u))
        u = [q / lu for q in u]
        w = (d[1] * u[2] - d[2] * u[1], d[2] * u[0] - d[0] * u[2], d[0] * u[1] - d[1] * u[0])
        r = radii[i] if isinstance(radii, (list, tuple)) else radii
        rings.append([tuple(p[k] + r * (math.cos(t) * u[k] + math.sin(t) * w[k]) for k in range(3))
                      for t in (2 * math.pi * j / n for j in range(n))])
    for a, b in zip(rings, rings[1:]):
        for j in range(n):
            k = (j + 1) % n
            face(mat, [a[j], a[k], b[k], b[j]], col)
    if cap:
        face(mat, rings[-1], col)


def blob(mat, c, r, sub=2, rough=0.16, col="#ffffff", floor=None, seed=0):
    """Rounded leafy mass: an icosphere pushed about."""
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    q = random.Random(seed)
    for v in bm.verts:
        k = 1.0 + (q.random() - 0.5) * 2 * rough
        v.co = (c[0] + v.co.x * r[0] * k, c[1] + v.co.y * r[1] * k, c[2] + v.co.z * r[2] * k)
        if floor is not None and v.co.z < floor:
            v.co.z = floor
    for f in bm.faces:
        pts = [tuple(v.co) for v in f.verts]
        if floor is not None and max(p[2] for p in pts) <= floor + 1e-5:
            continue
        shade = 0.72 + 0.28 * max(0.0, min(1.0, (sum(p[2] for p in pts) / 3 - c[2]) / r[2] * 0.5 + 0.5))
        h = "#%02x%02x%02x" % ((int(255 * shade),) * 3)
        face(mat, pts, h)
    bm.free()


def cards(n, c, r, size, seed, floor=None):
    """Leaf cards standing about on an oval: the leaf shader cuts each to a ragged clump (it knows them by their UVs)."""
    q = random.Random(seed)
    for i in range(n):
        z = 1 - 2 * (i + .5) / n
        a = i * 2.39996
        k = q.uniform(.7, 1.0)
        rr = math.sqrt(1 - z * z)
        p = (c[0] + r[0] * rr * math.cos(a) * k, c[1] + r[1] * rr * math.sin(a) * k, c[2] + r[2] * z * k)
        if floor is not None and p[2] < floor:
            continue
        t = q.uniform(0, 2 * math.pi); e = q.uniform(-.7, .7)
        u = (math.cos(t), math.sin(t), 0)
        w = (-math.sin(t) * math.sin(e), math.cos(t) * math.sin(e), math.cos(e))
        s = size * q.uniform(.75, 1.2)
        sh = int(255 * (.66 + .34 * (z * .5 + .5)))
        face("hf_leaf", [tuple(p[j] + s * (x * u[j] + y * w[j]) for j in range(3)) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))],
             "#%02x%02x%02x" % (sh, sh, sh), ((.01, .01), (.99, .01), (.99, .99), (.01, .99)))

def part(name, smooth=False):
    """Makes the mesh object of what has been drawn since the last call."""
    global V, F, M, C, U
    bm = bmesh.new()
    lay = bm.loops.layers.float_color.new("Color")
    uvl = bm.loops.layers.uv.new("UVMap") if any(U) else None
    mats = []
    vs = [bm.verts.new(p) for p in V]
    for f, m, c, u in zip(F, M, C, U):
        if m not in mats:
            mats.append(m)
        try:
            g = bm.faces.new([vs[i] for i in f])
        except ValueError:
            continue
        g.material_index = mats.index(m)
        g.smooth = smooth
        for lp in g.loops:
            lp[lay] = c
        if u:
            for lp, q_ in zip(g.loops, u):
                lp[uvl].uv = q_
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0002)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.color_attributes.active_color = me.color_attributes["Color"]
    me.color_attributes.render_color_index = 0
    for m in mats:
        mt = bpy.data.materials.get(m)
        if mt is None:
            mt = bpy.data.materials.new(m)
            mt.use_nodes = True
            b = mt.node_tree.nodes["Principled BSDF"]
            b.inputs["Roughness"].default_value = 0.9
            vc = mt.node_tree.nodes.new("ShaderNodeVertexColor")
            vc.layer_name = "Color"
            mt.node_tree.links.new(vc.outputs["Color"], b.inputs["Base Color"])
        me.materials.append(mt)
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    PARTS.append((name, len(me.polygons), len(mats)))
    V, F, M, C, U = [], [], [], [], []


for ob in list(bpy.data.objects):
    bpy.data.objects.remove(ob, do_unlink=True)

# ---- walls -------------------------------------------------------------------------------------------------
box("hf_brick", 0, 1, -0.108, 0.108, 0, 1, skip="utlr"); part("wall")
box("hf_brick", 0, 1, -0.108, 0.108, 0, 1, skip="ulr"); part("wall_far")
box("hf_conc", 0, 1, -.108, .108, 0, 1, skip="utlr"); part("wallc")
box("hf_conc", 0, 1, -.108, .108, 0, 1, skip="ulr"); part("wallc_far")
cbox("hf_conc", 0, 0, .34, .34, 0, 1); part("pierc")
box("hf_conc", 0, 1, -.135, .135, 0, .075); part("copingc")
box("hf_brick", 0, 1, -0.135, 0.135, 0, 0.075, "#d9d2cc"); part("coping")
cbox("hf_brick", 0, 0, 0.34, 0.34, 0, 1); part("pier")
cbox("hf_brick", 0, 0, 0.34, 0.34, 0, 1); part("pier_far")
cbox("hf_conc", 0, 0, 0.44, 0.44, 0, 0.05, skip="")
for a, b in (((-.22, -.22), (.22, -.22)), ((.22, -.22), (.22, .22)), ((.22, .22), (-.22, .22)), ((-.22, .22), (-.22, -.22))):
    face("hf_conc", [(*a, .05), (*b, .05), (0, 0, .13)])
part("cap")
cbox("hf_conc", 0, 0, 0.42, 0.42, 0, 0.06, skip="")
tube("hf_conc", [(0, 0, .06), (0, 0, .11)], [.09, .06], 8, cap=False)
bm = bmesh.new(); bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=7, radius=.14)
for f in bm.faces:
    face("hf_conc", [(v.co.x, v.co.y, v.co.z + .24) for v in f.verts])
bm.free(); part("ball", True)
# pierced screen block, 0.3 m square
for a in ((0, .3, 0, .035), (0, .3, .265, .3), (0, .035, .035, .265), (.265, .3, .035, .265)):
    box("hf_conc", a[0], a[1], -.05, .05, a[2], a[3])
for i in range(4):
    t = math.pi / 4 + i * math.pi / 2
    cx, cz = .15 + math.cos(t) * .085, .15 + math.sin(t) * .085
    tube("hf_conc", [(.15, 0, .15), (cx, 0, cz), (.15 + math.cos(t) * .16, 0, .15 + math.sin(t) * .16)], [.05, .02, .035], 4, cap=False)
part("pierced")
# rockery: a heap of three rough stones about 0.7 m long
for i, (c, r) in enumerate((((.18, 0, .12), (.24, .18, .17)), ((.52, .03, .1), (.2, .16, .15)), ((.36, .05, .3), (.21, .15, .13)))):
    blob("hf_conc", c, r, 1, .22, seed=20 + i)
part("rock")
blob("hf_conc", (.35, 0, .16), (.42, .2, .26), 1, .1, seed=3); part("rock_far")

# ---- fences and gates ---------------------------------------------------------------------------------------
def slats(n, y, z0, z1, col, w, tip=0.0):
    for i in range(n):
        x = (i + .5) / n
        s = rng.uniform(.82, 1.0)
        c = "#%02x%02x%02x" % tuple(int(int(col[k:k + 2], 16) * s) for k in (1, 3, 5))
        dy = .008 * (i % 2)
        if tip:
            for yy, sg in ((y - .01, 1), (y + .01, -1)):
                p = [(x - w / 2, yy, z0), (x + w / 2, yy, z0), (x + w / 2, yy, z1 - tip), (x, yy, z1), (x - w / 2, yy, z1 - tip)]
                face("hf_wood", p if sg > 0 else p[::-1], c)
            for a, b in ((-w / 2, -1), (w / 2, 1)):
                q = [(x + a, y + .01 * b, z0), (x + a, y - .01 * b, z0), (x + a, y - .01 * b, z1 - tip), (x + a, y + .01 * b, z1 - tip)]
                face("hf_wood", q[::-1] if b > 0 else q[::-1], c)
        else:
            box("hf_wood", x - w / 2, x + w / 2, y - .012 - dy, y + .012, z0, z1, c, "u")
slats(11, 0, .15, .965, "#ffffff", 1 / 10.6)
box("hf_wood", 0, 1, -.03, .03, .965, .985, "#cfcfcf", "u")
box("hf_wood", 0, 1, .012, .06, .3, .35, "#bdbdbd", "u"); box("hf_wood", 0, 1, .012, .06, .75, .8, "#bdbdbd", "u")
part("panel")
box("hf_conc", 0, 1, -.025, .025, 0, .17, "#ffffff", "ulr"); part("base")
box("hf_wood", 0, 1, -.02, .02, 0, 1, skip="ulr"); part("panel_far")
cbox("hf_conc", 0, 0, .11, .11, 0, 1); part("post")
slats(7, 0, .04, 1.0, "#ffffff", .085, .07)
for z in (.25, .72):
    box("hf_wood", 0, 1, .01, .045, z, z + .075, "#c8c8c8", "")
cbox("hf_wood", 0, .05, .08, .08, 0, .95, "#c0c0c0")
part("picket")
box("hf_wood", 0, 1, -.01, .01, .12, .9, skip="ulr"); part("picket_far")
for z in (.38, .82):
    box("hf_wood", 0, 1, -.025, .025, z - .075, z + .075, "#ffffff", "")
cbox("hf_wood", 0, .045, .055, .1, 0, 1, "#cccccc")
part("rails")
for z in (.38, .82):
    box("hf_wood", 0, 1, -.02, .02, z - .07, z + .07, skip="ulr")
part("rails_far")
for i in range(8):
    x = (i + .5) / 8
    box("hf_paint", x - .008, x + .008, -.008, .008, .06, 1, "#ffffff", "u")
for z in (.1, .9):
    box("hf_paint", 0, 1, -.012, .012, z, z + .03, "#ffffff", "lr")
part("railing")
box("hf_paint", 0, 1, -.008, .008, .86, .93, skip="ulr"); box("hf_paint", 0, 1, -.008, .008, .1, .15, skip="ulr"); part("railing_far")
# iron gate leaf: frame, bars, a dipped top rail and scrolls
box("hf_paint", 0, .03, -.015, .015, .04, 1); box("hf_paint", .97, 1, -.015, .015, .04, 1)
for z in (.06, .5):
    box("hf_paint", .03, .97, -.012, .012, z, z + .03, skip="lr")
top = [(.03 + .94 * i / 8, 0, .98 - .16 * math.sin(math.pi * i / 8)) for i in range(9)]
tube("hf_paint", top, .014, 4, cap=False)
for i in range(1, 10):
    x = .03 + .094 * i
    zt = .98 - .16 * math.sin(math.pi * (x - .03) / .94)
    box("hf_paint", x - .007, x + .007, -.007, .007, .09, zt, skip="ut")
for cx in (.27, .73):
    tube("hf_paint", [(cx + .1 * math.cos(t), 0, .66 + .1 * math.sin(t)) for t in (2 * math.pi * j / 8 for j in range(9))], .008, 4, cap=False)
part("gate")
box("hf_paint", 0, 1, -.008, .008, .04, .1, skip="ulr"); box("hf_paint", 0, 1, -.008, .008, .8, .88, skip="ulr"); part("gate_far")

# ---- planting ----------------------------------------------------------------------------------------------
def hedge(nx, ny, nz, rough, seed):  # open at both ends: hedgecap closes a row
    q = random.Random(seed)
    pts = {}
    def P(i, j, k):
        if (i, j, k) not in pts:
            x, y, z = i / nx, j / ny - .5, k / nz
            edge = (j in (0, ny)) + (k == nz)
            r = .05 if edge > 1 else 0
            y -= math.copysign(r, y) if edge > 1 else 0
            z -= r if edge > 1 else 0
            y += (q.random() - .5) * rough if j in (0, ny) and k else 0
            z += (q.random() - .5) * rough * .5 if k == nz else 0
            x += (q.random() - .5) * rough * .6 if 0 < i < nx else 0
            pts[(i, j, k)] = (x, y, z)
        return pts[(i, j, k)]
    def g(ix):
        z = sum(p[2] for p in ix) / 4
        s = int(255 * (.62 + .38 * min(1, z * 1.05)))
        face("hf_leaf", ix, "#%02x%02x%02x" % (s, s, s))
    for i in range(nx):
        for k in range(nz):
            g([P(i, 0, k), P(i + 1, 0, k), P(i + 1, 0, k + 1), P(i, 0, k + 1)])
            g([P(i + 1, ny, k), P(i, ny, k), P(i, ny, k + 1), P(i + 1, ny, k + 1)])
        for j in range(ny):
            g([P(i, j, nz), P(i + 1, j, nz), P(i + 1, j + 1, nz), P(i, j + 1, nz)])
hedge(5, 3, 5, .1, 5)
q = random.Random(21)
for i in range(18):  # leaf cards that break up the clipped faces (UVs + 2: a long hedge, not a round bush)
    x = (i % 6 + q.uniform(.25, .75)) / 6
    on = i // 6
    y, z = ((-.47, q.uniform(.45, .9)), (q.uniform(-.35, .35), .97), (.47, q.uniform(.45, .9)))[on]
    sx, sz = q.uniform(.09, .13), q.uniform(.08, .12)
    tilt = q.uniform(-.05, .05)
    c = [(x - sx, y + tilt, z - sz), (x + sx, y - tilt, z - sz), (x + sx, y + tilt, z + sz), (x - sx, y - tilt, z + sz)]
    face("hf_leaf", c, "#e0e0e0", ((2.01, .01), (2.99, .01), (2.99, .99), (2.01, .99)))
part("hedge", True)
face("hf_leaf", [(0, .5, 0), (0, -.5, 0), (0, -.5, .95), (0, -.44, 1), (0, .44, 1), (0, .5, .95)], "#d0d0d0"); part("hedgecap")
box("hf_leaf", 0, 1, -.48, .48, 0, .98, skip="ulr"); part("hedge_far")
for i, (c, r) in enumerate((((0, 0, .42), (.5, .48, .5)), ((.24, .1, .5), (.36, .36, .42)), ((-.22, -.08, .56), (.34, .36, .4)))):
    blob("hf_leaf", c, r, 2, .17, floor=0.0, seed=40 + i)
cards(34, (0, 0, .45), (.5, .5, .52), .17, 5, .1)
part("bush", True)
blob("hf_leaf", (0, 0, .45), (.52, .5, .52), 1, .05, floor=0.0, seed=1); part("bush_far", True)
blob("hf_leaf", (0, 0, .5), (.42, .42, .56), 2, .07, floor=0.0, seed=8); part("ballbush", True)
q = random.Random(4)
for i in range(26):
    a = i * 2.4; e = q.uniform(.25, 1.35); L = q.uniform(.75, 1.05); w = .035
    dx, dy = math.cos(a) * math.cos(e), math.sin(a) * math.cos(e)
    sx, sy = -math.sin(a) * w, math.cos(a) * w
    m1 = (dx * L * .55, dy * L * .55, math.sin(e) * L * .6)
    tp = (dx * L, dy * L, math.sin(e) * L * .85)
    for s in (1, -1):
        p = [(-sx * .5, -sy * .5, 0), (sx * .5, sy * .5, 0), (m1[0] + sx, m1[1] + sy, m1[2]), tp, (m1[0] - sx, m1[1] - sy, m1[2])]
        face("hf_leaf", p if s > 0 else [(x, y, z - .004) for x, y, z in p[::-1]], "#e0e0e0")
part("spiky")
# palm-like tree crown, set on a trunk 1 m tall by the game (stretched)
for i in range(30):
    a = i * 2.4; e = q.uniform(-.35, 1.2); L = q.uniform(1.0, 1.35); w = .05
    dx, dy = math.cos(a) * math.cos(e), math.sin(a) * math.cos(e)
    sx, sy = -math.sin(a) * w, math.cos(a) * w
    m1 = (dx * L * .55, dy * L * .55, math.sin(e) * L * .55 + .08)
    tp = (dx * L, dy * L, math.sin(e) * L * .8 - .18)
    for s in (1, -1):
        p = [(0, 0, 0), (m1[0] + sx, m1[1] + sy, m1[2]), tp, (m1[0] - sx, m1[1] - sy, m1[2])]
        face("hf_leaf", p if s > 0 else [(x, y, z - .004) for x, y, z in p[::-1]], "#d8d8d8")
part("palm")
# a street tree 1 m tall in all, stretched by the game: trunk and crown apart, so each has its own colour
tube("hf_paint", [(0, 0, 0), (.005, 0, .15), (0, .008, .34), (.01, 0, .5)], [.03, .021, .018, .01], 7, "#6a5846", False)
for a, z, L in ((.4, .27, .3), (2.3, .3, .28), (4.1, .33, .28), (5.5, .36, .24)):
    tube("hf_paint", [(0, 0, z), (math.cos(a) * L * .5, math.sin(a) * L * .5, z + L * .55), (math.cos(a) * L * .85, math.sin(a) * L * .85, z + L)], [.013, .009, .004], 5, "#6a5846", False)
part("trunk", True)
tube("hf_paint", [(0, 0, 0), (0, 0, .4)], [.028, .016], 4, "#6a5846", False); part("trunk_far")
blob("hf_leaf", (0, 0, .66), (.24, .24, .2), 2, .25, "#a8a8a8", seed=60)
cards(150, (0, 0, .67), (.36, .36, .29), .1, 12)
part("crown", True)
blob("hf_leaf", (0, 0, .66), (.38, .38, .32), 1, .08, seed=9); part("crown_far", True)

# ---- ground details -----------------------------------------------------------------------------------------
box("hf_conc", 0, 1, -.16, .16, 0, 1, "#ffffff", "u"); part("step")
tube("hf_paint", [(0, 0, 0), (0, 0, .92), (0, -.02, .95), (0, -.98, .95), (0, -1, .92), (0, -1, 0)], .02, 5, cap=False); part("handrail", True)
tube("hf_paint", [(-.8, 0, 0), (-.8, 0, .42), (-.74, 0, .48), (.74, 0, .48), (.8, 0, .42), (.8, 0, 0)], .028, 6, cap=False); part("hoop", True)
tube("hf_paint", [(-.8, 0, 0), (-.8, 0, .48), (.8, 0, .48), (.8, 0, 0)], .028, 3, cap=False); part("hoop_far")

# ---- lamps, poles --------------------------------------------------------------------------------------------
def lamp(name, pts, rad, head, tilt, base=.085, n=8):
    for far in (0, 1):
        k = 4 if far else n
        if not far:
            tube("hf_paint", [(0, 0, -.2), (0, 0, 1.15), (0, 0, 1.22)], [base, base, rad], k, cap=False)
            tube("hf_paint", [(0, 0, 1.2)] + pts, rad, k, cap=False)
            box("hf_paint", -.05, .05, -base - .006, -base + .02, .45, .8, "#9a9a9a")
        else:
            tube("hf_paint", [(0, 0, -.2)] + pts, rad * 1.2, k, cap=False)
        hx, hy, hz = head
        c, s = math.cos(tilt), math.sin(tilt)
        def R(x, y, z):
            return (hx + x, hy + y * c - z * s, hz + y * s + z * c)
        w, l, t = .13, .6, .035
        p = [R(-w, 0, -t), R(w, 0, -t), R(w * .8, -l, -t), R(-w * .8, -l, -t), R(-w, 0, t), R(w, 0, t), R(w * .8, -l, t * .3), R(-w * .8, -l, t * .3)]
        for ix, cc in (((3, 2, 1, 0), "#f4f2e6"), ((4, 5, 6, 7), "#5c5f60"), ((0, 1, 5, 4), "#5c5f60"), ((1, 2, 6, 5), "#5c5f60"), ((2, 3, 7, 6), "#5c5f60"), ((3, 0, 4, 7), "#5c5f60")):
            face("hf_paint", [p[i] for i in ix][::-1], cc)
        part(name + ("_far" if far else ""), not far)
lamp("lamp_swan", [(0, 0, 4.7), (0, -.05, 4.95), (0, -.2, 5.2), (0, -.62, 5.72), (0, -.72, 5.8)], .04, (0, -.68, 5.78), -.5)
lamp("lamp_plain", [(0, 0, 5.8), (0, -.06, 5.9), (0, -.25, 5.98)], .05, (0, -.2, 5.97), -.12, .075)
lamp("lamp_arm", [(0, 0, 5.7), (0, -.08, 5.82), (0, -1.5, 6.1)], .045, (0, -1.45, 6.09), -.15)
tube("hf_wood", [(0, 0, -.3), (0, 0, 4), (0, 0, 8.3)], [.135, .115, .09], 9, "#ffffff"); part("pole", True)
for i in range(9):
    z = 3.0 + i * .5; s = 1 if i % 2 else -1
    tube("hf_paint", [(0, 0, z), (s * .27, 0, z), (s * .27, 0, z + .04)], .011, 4, "#3a3a3a", False)
box("hf_paint", -.1, .1, -.22, -.1, 7.35, 7.75, "#3b3f40", "")
tube("hf_paint", [(0, 0, 7.9), (0, 0, 7.98)], .2, 8, "#6b6b68")
for i in range(8):
    t = i * math.pi / 4
    cbox("hf_paint", math.cos(t) * .18, math.sin(t) * .18, .05, .05, 7.98, 8.1, "#d5d5cf", "")
box("hf_paint", -.07, .07, -.165, -.14, 1.9, 2.1, "#e7e4d8", "")
part("irons")
tube("hf_wood", [(0, 0, -.3), (0, 0, 8.3)], [.15, .1], 4, "#ffffff"); part("pole_far")

# ---- small things ---------------------------------------------------------------------------------------------
def taper(mat, sx0, sy0, sx1, sy1, z0, z1, col):
    a = [(-sx0, -sy0, z0), (sx0, -sy0, z0), (sx0, sy0, z0), (-sx0, sy0, z0)]
    b = [(-sx1, -sy1, z1), (sx1, -sy1, z1), (sx1, sy1, z1), (-sx1, sy1, z1)]
    for i in range(4):
        j = (i + 1) % 4
        face(mat, [a[i], a[j], b[j], b[i]], col)
    face(mat, b, col)
taper("hf_paint", .23, .27, .285, .34, .06, .96, "#ffffff")
box("hf_paint", -.3, .3, -.37, .33, .96, 1.0, "#e2e2e2", ""); box("hf_paint", -.27, .27, .3, .42, 1.0, 1.05, "#c8c8c8", "")
for s in (-1, 1):
    tube("hf_paint", [(s * .22, .3, .1), (s * .3, .3, .1)], .1, 8, "#4a4a4a")
part("bin")
box("hf_paint", -.27, .27, -.32, .32, 0, 1, skip="u"); part("bin_far")
def gable(mat, x0, x1, y0, y1, z, rise, over, col):
    ym = 0.0; xm = (x0 + x1) / 2
    a, b = x0 - over, x1 + over; k = rise / (xm - x0); ze = z - over * k
    p, q_ = y0 - over, y1 + over
    face(mat, [(a, q_, ze), (a, p, ze), (xm, p, z + rise), (xm, q_, z + rise)], col)
    face(mat, [(b, p, ze), (b, q_, ze), (xm, q_, z + rise), (xm, p, z + rise)], col)
    for y, r in ((p, 0), (q_, 1)):
        v = [(a, y, ze - .1), (xm, y, z + rise - .1), (b, y, ze - .1), (b, y, ze), (xm, y, z + rise), (a, y, ze)]
        for ix in ((0, 1, 4, 5), (1, 2, 3, 4)):
            w = [v[i] for i in ix]
            face(mat, w[::-1] if r else w, "#e8e6df")
# single garage 2.7 x 5.2 x 2.35, front at -y; the door is its own part, so each can have its colour
for far in ("", "_far"):
    box("hf_brick", -1.35, 1.35, -2.6, 2.6, 0, 2.42, skip="ut"); part("garage" + far)
    if far:
        box("hf_paint", -1.45, 1.45, -2.7, 2.7, 2.32, 2.45, "#6a6a66", "")
    else:
        box("hf_paint", -1.45, 1.45, -2.7, 2.7, 2.36, 2.45, "#6a6a66", ""); box("hf_paint", -1.46, 1.46, -2.72, -2.7, 2.28, 2.47, "#c9c7be", "")
    part("rflat" + far)
    for y, r in ((-2.6, 0), (2.6, 1)):
        t = [(-1.35, y, 2.3), (1.35, y, 2.3), (0, y, 3.15)]
        face("hf_brick", t[::-1] if r else t)
    part("gablet" + far)
    gable("hf_paint", -1.35, 1.35, -2.6, 2.6, 2.3, .85, .12, "#8d6f5c"); part("rgab" + far)
box("hf_paint", -1.12, 1.12, -2.635, -2.6, 0, 2.05, "#8c8c86", "ub")
for i in range(8):
    x = -1.05 + i * .2625
    box("hf_paint", x, x + .235, -2.655, -2.63, .05, 1.98, "#ffffff", "ub")
box("hf_paint", -.09, .09, -2.68, -2.655, .95, 1.0, "#707070", "b")
part("gdoor")
box("hf_paint", -1.1, 1.1, -2.65, -2.6, 0, 2.0, skip="ub"); part("gdoor_far")
# shed 2.4 wide, 1.8 deep, gable to the front, boards
box("hf_wood", -1.2, 1.2, -.9, .9, 0, 1.75, skip="ut")
for y, r in ((-.9, 0), (.9, 1)):
    t = [(-1.2, y, 1.75), (1.2, y, 1.75), (0, y, 2.3)]
    face("hf_wood", t[::-1] if r else t)
box("hf_wood", -.4, .4, -.925, -.9, .05, 1.7, "#c4c4c4", "b"); part("shed")
gable("hf_paint", -1.2, 1.2, -.9, .9, 1.75, .55, .1, "#4c4a47"); part("shroof")
box("hf_wood", -1.2, 1.2, -.9, .9, 0, 1.75, skip="ut"); part("shed_far"); gable("hf_paint", -1.2, 1.2, -.9, .9, 1.75, .55, .1, "#4c4a47"); part("shroof_far")
# carport 2.8 x 5
for x in (-1.35, 1.35):
    for y in (-2.4, 0, 2.4):
        cbox("hf_paint", x, y, .08, .08, 0, 2.15)
box("hf_paint", -1.45, 1.45, -2.55, 2.55, 2.2, 2.26, "#dfe3e4", ""); box("hf_paint", -1.45, 1.45, -2.6, -2.55, 2.08, 2.28, "#ffffff", ""); part("carport")
box("hf_paint", -1.45, 1.45, -2.6, 2.55, 2.12, 2.26, "#dfe3e4", ""); part("carport_far")
# street name board on two posts: the lettering is real text in the game
for x in (-.46, .46):
    cbox("hf_paint", x, .03, .07, .07, 0, .78, "#1c1d1e")
box("hf_paint", -.55, .55, -.02, 0, .5, .74, "#f0efe9", ""); part("board")
cbox("hf_paint", 0, 0, .85, .42, 0, .1, "#8f8f8a"); cbox("hf_paint", 0, 0, .8, .38, .1, 1.3); box("hf_paint", -.42, .42, -.21, .21, 1.3, 1.36, "#d4d4d4", "")
box("hf_paint", -.005, .005, -.196, -.19, .15, 1.25, "#555555", "b"); part("cabinet")
taper("hf_paint", .4, .27, .47, .33, 0, .5, "#ffffff")
face("hf_paint", [(-.5, -.37, .5), (.5, -.37, .5), (.5, .36, .78), (-.5, .36, .78)], "#f2f2f2"); face("hf_paint", [(.5, -.37, .5), (.5, .36, .5), (.5, .36, .78)], "#e4e4e4"); face("hf_paint", [(-.5, .36, .5), (-.5, -.37, .5), (-.5, .36, .78)], "#e4e4e4"); face("hf_paint", [(.5, .36, .5), (-.5, .36, .5), (-.5, .36, .78), (.5, .36, .78)], "#e4e4e4"); part("gritbin")
tube("hf_paint", [(0, 0, 0), (0, 0, 2.75)], .038, 7, "#9da1a3"); box("hf_paint", .03, .43, -.012, .012, 2.2, 2.7, "#d9dcdc", ""); box("hf_paint", .06, .4, -.016, .016, 2.45, 2.65, "#2f6e4d", ""); box("hf_paint", -.16, .16, -.055, -.04, 1.25, 1.75, "#e9e9e4", ""); part("busflag")
tube("hf_paint", [(0, 0, 0), (0, 0, .85), (0, 0, .93), (0, 0, .97)], [.085, .075, .06, .02], 8, "#26282a"); part("bollard", True)
bpy.ops.object.select_all(action="SELECT")
os.makedirs(OUT, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "hoo_fronts.glb"), export_format="GLB", use_selection=True, export_apply=True,
                          export_materials="EXPORT", export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False)
with open(os.path.join(OUT, "hoo_fronts.log"), "w") as f:
    f.write("part: triangles, surfaces\n" + "".join("%s: %d, %d\n" % p for p in PARTS))
