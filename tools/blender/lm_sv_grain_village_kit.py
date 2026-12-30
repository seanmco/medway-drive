# Mesh helpers for the village of Grain (tools/blender/lm_sv_grain_village.py). Everything is written in the game's own
# axes: x along the front (to the right seen from the street), y up, z towards the street; the front wall is at +z.
#
# A model has at most four surfaces, so a street of repeated houses stays cheap to draw:
#   lm_sv_grain_village_wall, lm_sv_grain_village_roof   the walls and the roof; scripts/lm_sv_grain_village.gd gives them a project texture per street
#   <project key>      brick stacks, flint panels and the like ("ch_brick_old", "lm_sv_grain_village_flint", ...)
#   lm_sv_grain_village_trim            everything painted: frames, doors, boards, glass, in vertex colours. The alpha says what it is:
#                      1 paint, 0.5 front door (coloured per house in the game), 0.25 glass (red = a number per window,
#                      which the game uses to light some of them after dark)
# Colours are stored as written (#rrggbb / 255). far() models are the same without the small parts, in the same surfaces.
import bpy, math, os
import kit

WHITE, BROWN, GREY, DARK, STONE, POT = "#e8e8e3", "#5a4334", "#8d9092", "#2b2c2e", "#b9b5aa", "#a85c3e"
BASE = -1.0       # how far the walls go down below the floor
S = {"far": False, "win": 0}
M = {}
PRE = "lm_sv_grain_village_"
SHOW = {"lm_sv_grain_village_wall": ("Bricks097", 0.6, "#8c6a55"), "lm_sv_grain_village_roof": ("clay_roof_tiles_02", 0.5, "#6a5146"),
        "lm_sv_grain_village_flint": ("flint_gemini", 0.6, "#b4b2aa")}
for _k, _v in SHOW.items():
    kit.GAME_TEX[_k] = _v


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def start(far=False, **show):
    kit.reset()
    M.clear()
    S["far"], S["win"] = far, 0
    for k, v in SHOW.items():
        kit.GAME_TEX[k] = show.get(k, v)


def emit(key, verts, faces, col=None, a=1.0):
    """key: a surface name, or a "#rrggbb" colour painted on lm_sv_grain_village_trim."""
    if key.startswith("#"):
        key, col = "lm_sv_grain_village_trim", (*rgb(key), a)
    vs, fs, cs = M.setdefault(key, ([], [], []))
    b = len(vs)
    vs.extend((v[0], -v[2], v[1]) for v in verts)
    fs.extend(tuple(b + i for i in f) for f in faces)
    cs.extend([col or (1.0, 1.0, 1.0, 1.0)] * len(faces))


def box(key, x0, x1, y0, y1, z0, z1, a=1.0, skip=""):
    """skip: faces left out, letters of l(eft) r(ight) d(own) u(p) b(ack) f(ront)."""
    v = [(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), (x0, y0, z0), (x1, y0, z0), (x1, y1, z0), (x0, y1, z0)]
    f = {"f": (0, 1, 2, 3), "b": (5, 4, 7, 6), "r": (1, 5, 6, 2), "l": (4, 0, 3, 7), "u": (3, 2, 6, 7), "d": (4, 5, 1, 0)}
    emit(key, v, [f[k] for k in f if k not in skip], a=a)


class Wall:
    """A flat wall from p to q (x, z), left to right seen from outside."""
    def __init__(self, p, q):
        self.p = p
        self.L = math.hypot(q[0] - p[0], q[1] - p[1])
        self.u = ((q[0] - p[0]) / self.L, (q[1] - p[1]) / self.L)
        self.n = (-self.u[1], self.u[0])

    def P(self, u, y, o=0.0):
        return (self.p[0] + self.u[0] * u + self.n[0] * o, y, self.p[1] + self.u[1] * u + self.n[1] * o)

    def bx(self, key, u0, u1, y0, y1, o0, o1, back=False, a=1.0, bottom=True, ends=True):
        v = [self.P(u, y, o) for o in (o1, o0) for u, y in ((u0, y0), (u1, y0), (u1, y1), (u0, y1))]
        f = [(0, 1, 2, 3), (3, 2, 6, 7)]
        if ends:
            f += [(1, 5, 6, 2), (4, 0, 3, 7)]
        if bottom:
            f.append((4, 5, 1, 0))
        if back:
            f.append((5, 4, 7, 6))
        emit(key, v, f, a=a)

    def quad(self, key, u0, u1, y0, y1, o, a=1.0):
        emit(key, [self.P(u0, y0, o), self.P(u1, y0, o), self.P(u1, y1, o), self.P(u0, y1, o)], [(0, 1, 2, 3)], a=a)

    def skin(self, key, y0, y1, ops=(), u0=0.0, u1=None, o=0.0):
        """The wall face with holes for its windows and doors (ops: dicts of win() / door())."""
        u1 = self.L if u1 is None else u1
        if S["far"]:
            ops = ()
        us = sorted({u0, u1, *[q[k] for q in ops for k in ("a", "b")]})
        ys = sorted({y0, y1, *[q[k] for q in ops for k in ("y0", "y1")]})
        us, ys = [u for u in us if u0 <= u <= u1], [y for y in ys if y0 <= y <= y1]
        for i in range(len(us) - 1):
            j = 0
            while j < len(ys) - 1:
                um = (us[i] + us[i + 1]) / 2
                hole = lambda k: any(q["a"] < um < q["b"] and q["y0"] < (ys[k] + ys[k + 1]) / 2 < q["y1"] for q in ops)
                if hole(j):
                    j += 1
                    continue
                k = j
                while k + 1 < len(ys) - 1 and not hole(k + 1):
                    k += 1
                emit(key, [self.P(us[i], ys[j], o), self.P(us[i + 1], ys[j], o), self.P(us[i + 1], ys[k + 1], o), self.P(us[i], ys[k + 1], o)], [(0, 1, 2, 3)])
                j = k + 1
        for q in ops:                                              # the reveals
            d = o - R
            a, b, c, e = q["a"], q["b"], q["y0"], q["y1"]
            P = self.P
            emit(key, [P(a, c, d), P(a, c, o), P(a, e, o), P(a, e, d), P(b, c, o), P(b, c, d), P(b, e, d), P(b, e, o)],
                 [(0, 1, 2, 3), (4, 5, 6, 7), (3, 2, 7, 6)])

    def tri(self, key, u0, u1, y0, uc, y1, o=0.0):
        emit(key, [self.P(u0, y0, o), self.P(u1, y0, o), self.P(uc, y1, o)], [(0, 1, 2)])


R = 0.08          # how deep windows and doors sit in the wall


def win(u, w, y0, h, lights=2, frame=WHITE, sill=STONE, top=0.0, head=None, lead=False):
    return dict(a=u - w / 2, b=u + w / 2, y0=y0, y1=y0 + h, kind="w", lights=lights, frame=frame, sill=sill, top=top, head=head, lead=lead)


def door(u, w=0.95, h=2.08, y0=0.12, light=0.5, col=None, frame=WHITE, side=0.0):
    return dict(a=u - w / 2 - side, b=u + w / 2, y0=y0, y1=y0 + h, kind="d", light=light, col=col, frame=frame, side=side)


def fill(w, ops, o=0.0):
    """Frames, glass and doors in the holes skin() left (or painted on the wall in a far model)."""
    for q in ops:
        S["win"] += 1
        a, b, c, e = q["a"], q["b"], q["y0"], q["y1"]
        glass = "#%02x2a30" % (S["win"] * 67 % 251)
        if S["far"]:
            if q["kind"] == "w":
                w.quad(q["frame"], a, b, c, e, o + 0.03)
                w.quad(glass, a + 0.09, b - 0.09, c + 0.09, e - 0.09, o + 0.06, a=0.25)
            else:
                w.quad(q["col"] or "#24508f", a, b, c, e, o + 0.04, a=1.0 if q["col"] else 0.5)
            continue
        i, f = o - R, 0.065
        fr = q["frame"]
        if q["kind"] == "w":
            w.quad(glass, a, b, c, e, i, a=0.25)
            w.bx(fr, a, a + f, c, e, i, i + 0.05, bottom=False)
            w.bx(fr, b - f, b, c, e, i, i + 0.05, bottom=False)
            w.bx(fr, a + f, b - f, c, c + f, i, i + 0.05, bottom=False, ends=False)
            w.bx(fr, a + f, b - f, e - f, e, i, i + 0.05, ends=False)
            n = q["lights"]
            for k in range(1, n):
                m = a + (b - a) * k / n
                w.bx(fr, m - 0.04, m + 0.04, c + f, e - f, i, i + 0.05, bottom=False)
            if q["top"]:
                y = e - q["top"]
                w.bx(fr, a + f, b - f, y - 0.03, y + 0.03, i, i + 0.045, ends=False)
            if q["lead"]:                                          # leaded lights: a few thin bars
                for k in range(1, 2 * n):
                    m = a + (b - a) * k / (2 * n)
                    if k % 2:
                        w.quad("#a9adae", m - 0.012, m + 0.012, c + f, e - f, i + 0.01)
                for k in range(1, 4):
                    y = c + (e - c) * k / 4
                    w.quad("#a9adae", a + f, b - f, y - 0.012, y + 0.012, i + 0.01)
            if q["sill"]:
                w.bx(q["sill"], a - 0.06, b + 0.06, c - 0.07, c, o - 0.02, o + 0.06)
        else:
            s = q["side"]
            if s:                                                  # a glazed side light on the left
                w.quad(glass, a, a + s, c, e, i, a=0.25)
                w.bx(fr, a + s - 0.04, a + s + 0.04, c, e, i, i + 0.05, bottom=False)
            w.quad(q["col"] or "#24508f", a + s, b, c, e, i, a=1.0 if q["col"] else 0.5)
            w.bx(fr, a, a + f, c, e, i, i + 0.05, bottom=False)
            w.bx(fr, b - f, b, c, e, i, i + 0.05, bottom=False)
            w.bx(fr, a + f, b - f, e - f, e, i, i + 0.05, ends=False)
            if q["light"]:
                m, g = (a + s + b) / 2, (b - a - s) * 0.24
                w.quad(glass, m - g, m + g, e - 0.2 - q["light"], e - 0.2, i + 0.012, a=0.25)
            w.bx(STONE, a - 0.08, b + 0.08, 0.0, c, o - R, o + 0.28, bottom=False)      # step
        if q.get("head"):
            w.quad(q["head"], a - 0.1, b + 0.1, e, e + 0.22, o + 0.006)


def pipe(w, u, y1, col=WHITE):
    if not S["far"]:
        w.bx(col, u - 0.04, u + 0.04, 0.1, y1, 0.0, 0.09, bottom=False)


def stack(key, x, z, sx, sz, y0, y1, pots=2, along="x"):
    """A chimney stack from y0 (inside the roof) up to y1, with an oversailing head and clay pots."""
    box(key, x - sx / 2, x + sx / 2, y0, y1 - 0.22, z - sz / 2, z + sz / 2, skip="du")
    e = 0.06
    box(key, x - sx / 2 - e, x + sx / 2 + e, y1 - 0.22, y1, z - sz / 2 - e, z + sz / 2 + e)
    if S["far"]:
        return
    for i in range(pots):
        d = (i - (pots - 1) / 2) * 0.32
        px, pz = (x + d, z) if along == "x" else (x, z + d)
        n = 6
        v = [(px + math.cos(math.tau * k / n) * r, y, pz + math.sin(math.tau * k / n) * r) for y, r in ((y1, 0.12), (y1 + 0.32, 0.1)) for k in range(n)]
        emit(POT, v, [(k, n + k, n + (k + 1) % n, (k + 1) % n) for k in range(n)] + [tuple(range(2 * n - 1, n - 1, -1))])


def slab(key, pts, t=0.1):
    """A roof slope: corner points anticlockwise seen from above, the edge boards made by the callers."""
    emit(key, pts, [tuple(range(len(pts)))])


def gable_roof(x0, x1, z0, z1, eave, ridge, over=0.3, verge=0.2, board=WHITE, gutter="#3a3b3c", axis="x", key="lm_sv_grain_village_roof", dz=0.0):
    """Two slopes with the ridge along x (or z). Walls are drawn by the caller; boards close the eaves and verges.
    dz moves the ridge towards the front (+) or the back."""
    if axis == "z":
        sw = lambda x, y, z: (z, y, -x)                            # turned a quarter: local x runs to -z
        a0, a1, b0, b1 = -z1, -z0, x0, x1
    else:
        sw = lambda x, y, z: (x, y, z)
        a0, a1, b0, b1 = x0, x1, z0, z1
    c = (b0 + b1) / 2 + dz
    kf, kb = (ridge - eave) / (b1 - c), (ridge - eave) / (c - b0)
    a0, a1 = a0 - verge, a1 + verge
    yf, yb, zf, zb = eave - over * kf, eave - over * kb, b1 + over, b0 - over
    e = lambda k, vs, fs: emit(k, [sw(*v) for v in vs], fs)
    e(key, [(a0, yf, zf), (a1, yf, zf), (a1, ridge, c), (a0, ridge, c), (a1, yb, zb), (a0, yb, zb)], [(0, 1, 2, 3), (3, 2, 4, 5)])
    t = 0.17
    v = [(a0, yf, zf), (a1, yf, zf), (a1, ridge, c), (a0, ridge, c), (a1, yb, zb), (a0, yb, zb)]
    v += [(x, y - t, z) for x, y, z in v]
    e(board, v, [(6, 7, 1, 0), (10, 11, 5, 4),                    # eaves boards
                 (7, 8, 2, 1), (8, 10, 4, 2), (11, 9, 3, 5), (9, 6, 0, 3),   # verges
                 (9, 8, 7, 6), (11, 10, 8, 9)])                   # undersides
    if not S["far"] and gutter:
        for z, y, s in ((zf, yf, 1), (zb, yb, -1)):
            za, zc = (z, z + 0.1) if s > 0 else (z - 0.1, z)
            q = [(a0, y - 0.12, zc), (a1, y - 0.12, zc), (a1, y - 0.02, zc), (a0, y - 0.02, zc),
                 (a0, y - 0.12, za), (a1, y - 0.12, za), (a1, y - 0.02, za), (a0, y - 0.02, za)]
            e(gutter, q, [(0, 1, 2, 3), (5, 4, 7, 6), (3, 2, 6, 7), (4, 5, 1, 0)])
        r = 0.09                                                  # ridge tiles
        q = [(a0, ridge - 0.02, c + r), (a1, ridge - 0.02, c + r), (a1, ridge + 0.06, c), (a0, ridge + 0.06, c), (a1, ridge - 0.02, c - r), (a0, ridge - 0.02, c - r)]
        e(key, q, [(0, 1, 2, 3), (3, 2, 4, 5)])


def hip_roof(x0, x1, z0, z1, eave, ridge, over=0.35, board=WHITE, gutter="#3a3b3c", key="lm_sv_grain_village_roof", pull=1.0):
    """Four slopes; the ridge runs along the longer side. pull < 1 makes the hips steeper than the main slopes."""
    x0, x1, z0, z1 = x0 - over, x1 + over, z0 - over, z1 + over
    w, d = x1 - x0, z1 - z0
    h = min(w, d) / 2
    y = eave - over * (ridge - eave) / (h - over)
    k = h * pull
    if w >= d:
        c = (z0 + z1) / 2
        r0, r1 = (x0 + k, ridge, c), (x1 - k, ridge, c)
        f = [(0, 1, 5, 4), (2, 3, 4, 5), (1, 2, 5), (3, 0, 4)]
    else:
        c = (x0 + x1) / 2
        r0, r1 = (c, ridge, z1 - k), (c, ridge, z0 + k)
        f = [(0, 1, 4), (1, 2, 5, 4), (2, 3, 5), (3, 0, 4, 5)]
    v = [(x0, y, z1), (x1, y, z1), (x1, y, z0), (x0, y, z0), r0, r1]
    emit(key, v, f)
    t = 0.17
    u = v[:4] + [(a, b - t, e) for a, b, e in v[:4]]
    emit(board, u, [(4, 5, 1, 0), (5, 6, 2, 1), (6, 7, 3, 2), (7, 4, 0, 3), (7, 6, 5, 4)])
    if S["far"]:
        return
    if gutter:
        g = 0.09
        box(gutter, x0, x1, y - 0.12, y - 0.02, z1, z1 + g)
        box(gutter, x0, x1, y - 0.12, y - 0.02, z0 - g, z0)
        box(gutter, x1, x1 + g, y - 0.12, y - 0.02, z0, z1)
        box(gutter, x0 - g, x0, y - 0.12, y - 0.02, z0, z1)


def lean_roof(x0, x1, z0, z1, y_low, y_high, over=0.15, board=WHITE, key="lm_sv_grain_village_roof", ends=True):
    """A single slope falling towards the front (z1)."""
    a, b, zf = x0 - over * ends, x1 + over * ends, z1 + over
    k = (y_high - y_low) / (z1 - z0)
    yl = y_low - over * k
    v = [(a, yl, zf), (b, yl, zf), (b, y_high, z0), (a, y_high, z0)]
    emit(key, v, [(0, 1, 2, 3)])
    u = v + [(x, y - 0.12, z) for x, y, z in v]
    emit(board, u, [(4, 5, 1, 0), (5, 6, 2, 1), (7, 4, 0, 3), (7, 6, 5, 4)])


def flat_roof(x0, x1, z0, z1, y, over=0.12, board=DARK, top="#55575a", t=0.22):
    box(board, x0 - over, x1 + over, y - t, y, z0 - over, z1 + over, skip="u")
    emit(top, [(x0 - over, y, z1 + over), (x1 + over, y, z1 + over), (x1 + over, y, z0 - over), (x0 - over, y, z0 - over)], [(0, 1, 2, 3)])


def room(x0, x1, z0, z1, y1, key="lm_sv_grain_village_wall", front=(), back=(), left=(), right=(), y0=BASE, sides="fblr", gable=None, ends=None):
    """Four walls with their windows. gable="x": triangles up to `ends` on the left and right walls (ridge along x),
    "z": on the front and back walls."""
    W = {"f": Wall((x0, z1), (x1, z1)), "r": Wall((x1, z1), (x1, z0)), "b": Wall((x1, z0), (x0, z0)), "l": Wall((x0, z0), (x0, z1))}
    for s, ops in (("f", front), ("r", right), ("b", back), ("l", left)):
        if s not in sides:
            continue
        W[s].skin(key, y0, y1, ops)
        fill(W[s], ops)
        if gable and s in ("lr" if gable == "x" else "fb"):
            W[s].tri(key, 0, W[s].L, y1, W[s].L / 2, ends)
    return W


def flush(name):
    """One object with a surface per key and the painted colours on its corners."""
    vs, fs, mi, cs, keys = [], [], [], [], list(M)
    for i, k in enumerate(keys):
        v, f, c = M[k]
        b = len(vs)
        vs += v
        fs += [tuple(b + j for j in q) for q in f]
        mi += [i] * len(f)
        cs += c
    me = bpy.data.meshes.new(name)
    me.from_pydata(vs, [], fs)
    for k in keys:
        me.materials.append(kit.mat(k))
    at = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for p in me.polygons:
        p.material_index = mi[p.index]
        for li in p.loop_indices:
            at.data[li].color = cs[p.index]
    me.color_attributes.active_color = at
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    M.clear()
    return ob


def export(name):
    ob = flush(name)
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob
    kw = {}
    if "export_vertex_color" in bpy.ops.export_scene.gltf.get_rna_type().properties.keys():
        kw = dict(export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(kit.MODELS, name + ".glb"), export_format="GLB", use_selection=True,
                              export_apply=True, export_materials="EXPORT", export_image_format="NONE", **kw)
    me = ob.data
    bb = [[round(f(v.co[i] for v in me.vertices), 2) for f in (min, max)] for i in range(3)]
    return "%s: %d tris, %d surfaces, x %s z %s y %s" % (name, sum(len(p.vertices) - 2 for p in me.polygons), len(me.materials), bb[0], [-bb[1][1], -bb[1][0]], bb[2])
