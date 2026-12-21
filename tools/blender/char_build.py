# Medway Drive characters: builds every character asset (bodies, clothes, hair, hats, props, Sam, LOD1 meshes,
# far stand-ins, animations), their textures (assets/textures/char/) and exports assets/models/char_*.glb.
# See docs/CHARACTERS.md.
#
# Run (headless, the Store launcher detaches so everything goes to tools/blender/char_build.log, ending "DONE"):
#   blender-launcher.exe --background --python <abs>/tools/blender/char_build.py [-- sam | peds | props]
# With no stage everything is built. "sam" = Sam only (char_sam.glb), "peds" = bodies, parts, LOD1, far stand-ins.
# Then run tools/blender/char_preview.py for the preview renders (it re-imports the exported glbs).
import bpy, bmesh, math, os, sys, time, traceback, json, re, struct, shutil
import numpy as np
from mathutils import Vector, Matrix, Quaternion, Euler, kdtree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib
import char_common as C
importlib.reload(C)
import char_parts as PT
importlib.reload(PT)
import char_tex as TX
importlib.reload(TX)
from char_common import log

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
FPS = 30
TMP = os.path.join(os.environ.get("TEMP", HERE), "medway_char_build")


def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.armatures, bpy.data.actions, bpy.data.cameras, bpy.data.lights,
                 bpy.data.materials, bpy.data.images):
        for x in list(coll):
            coll.remove(x)


def dup(ob, name):
    o = ob.copy()
    o.data = ob.data.copy()
    o.name = name
    o.data.name = name
    bpy.context.scene.collection.objects.link(o)
    return o


def join(objs, name):
    C.activate(objs[0])
    for o in objs[1:]:
        o.select_set(True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob


def face_normals(ob):
    n = np.empty(len(ob.data.polygons) * 3, np.float32)
    ob.data.polygons.foreach_get("normal", n)
    return n.reshape(-1, 3)


def set_face_attr(ob, name, vals):
    a = ob.data.attributes.get(name) or ob.data.attributes.new(name, "INT", "FACE")
    a.data.foreach_set("value", np.asarray(vals, np.int32))


def get_face_attr(ob, name):
    a = ob.data.attributes[name]
    v = np.empty(len(ob.data.polygons), np.int32)
    a.data.foreach_get("value", v)
    return v


def boundary_kd(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    pts = list({v.co.copy().freeze() for e in bm.edges if e.is_boundary for v in e.verts})
    bm.free()
    if not pts:
        return None
    kd = kdtree.KDTree(len(pts))
    for i, p in enumerate(pts):
        kd.insert(p, i)
    kd.balance()
    return kd


# ============================================================================================ occluders

OCC = {}


def occluder(sex):
    if sex not in OCC:
        G = C.Grid((-0.75, -0.25, -0.01), (0.75, 0.2, 1.82), 0.006)
        F = C.prims_grid(C.body_prims(sex), G)
        ob = C.field_mesh("_occ_" + sex, F, G, smooth=1)
        C.decimate(ob, 40000)
        ob.hide_render = True
        OCC[sex] = ob
    return OCC[sex]


# ============================================================================================ body

BODY_GRID = ((-0.7, -0.23, -0.01), (0.7, 0.18, 1.81))
HEAD_GRID = ((-0.11, -0.14, 1.38), (0.11, 0.13, 1.80))

REGION_TARGET = {"M": {"head": 1000, "hands": 360, "torso": 700, "arms": 420, "legs": 800, "feet": 260},
                 "F": {"head": 1000, "hands": 340, "torso": 720, "arms": 400, "legs": 800, "feet": 250},
                 "S": {"head": 1620, "hands": 520, "torso": 700, "arms": 420, "legs": 800, "feet": 260}}
LOD1_BODY = {"M": {"head": 300, "hands": 110}, "F": {"head": 300, "hands": 110}, "S": {"head": 460, "hands": 160}}
EYE_RES = {"M": (10, 8), "F": (10, 8), "S": (14, 12)}
SKIN_LOOK = {"M": dict(stubble=0.35, iris=(0.075, 0.04, 0.018)), "F": dict(stubble=0.0, iris=(0.07, 0.035, 0.016)),
             "S": dict(stubble=0.45, iris=(0.065, 0.034, 0.016))}


def region_weights(wts):
    out = []
    for wd in wts:
        r = {}
        for b, w in wd.items():
            rg = C.region_of_bone(b)
            r[rg] = r.get(rg, 0) + w
        out.append(r)
    return out


def dense_region_mesh(name, prims, grid, h, regions, thresh=0.25):
    G = C.Grid(grid[0], grid[1], h)
    F = C.prims_grid(prims, G)
    ob = C.field_mesh(name, F, G, smooth=2)
    rw = region_weights(C.weights_for(C.face_centers(ob), prims))
    C.keep_faces(ob, [sum(r.get(x, 0) for x in regions) > thresh for r in rw])
    return ob


def skin_body(ob, arm, prims):
    w = C.weights_for(C.vert_co(ob), prims)
    co = C.vert_co(ob)
    eye = np.zeros(len(co), bool)
    for c in C.eye_centres("F") + C.eye_centres("M"):
        eye |= np.linalg.norm(co - np.array(c), axis=1) < C.EYE_R * 1.3
    w = [{"Head": 1.0} if e else wd for e, wd in zip(eye, w)]
    C.skin(ob, arm, w)


def body_unit(sex, prefix, arm, key=None):
    """Body split into region meshes (head with eyes, hands, torso, arms, legs, feet) with textures, plus LOD1 head
    and hands. Returns (lod0 {region: ob}, lod1 {region: ob})."""
    key = key or sex
    tg = REGION_TARGET[key]
    prims = C.body_prims(sex)
    tex = prefix.lower().replace("body_", "body_")
    # ---- head + hands (one texture)
    hd_hi = dense_region_mesh(prefix + "_head_hi", prims, HEAD_GRID, 0.0021 if key == "S" else 0.0025, ["head"])
    hh = []
    for side in (1, -1):
        c = C.WR + C.D2 * 0.08
        c = Vector((c.x * side, c.y, c.z))
        g = (tuple(c - Vector((0.14, 0.14, 0.14))), tuple(c + Vector((0.14, 0.14, 0.14))))
        hh.append(dense_region_mesh(prefix + "_handhi%d" % side, prims, g, 0.0022, ["hands"]))
    hands_hi = join(hh, prefix + "_hands_hi")
    hd = dup(hd_hi, prefix + "_head")
    C.decimate(hd, tg["head"])
    hands = dup(hands_hi, prefix + "_hands")
    C.decimate(hands, tg["hands"])
    hd.data.materials.clear()
    names = C.add_eyes(hd, sex, *EYE_RES[key])
    C.set_mats(hd, ["skin" if n not in ("eye_white",) else n for n in names])
    C.add_eyes(hd_hi, sex, 20, 16)
    C.set_mats(hands, ["skin"] * len(hands.data.polygons))
    set_face_attr(hd, "rg", [0] * len(hd.data.polygons))
    set_face_attr(hands, "rg", [1] * len(hands.data.polygons))
    A = join([hd, hands], prefix + "_A")
    high = join([hd_hi, hands_hi], prefix + "_A_hi")
    C.shade_smooth(A)
    C.shade_smooth(high)
    ctx = TX.Ctx("skin", sex, prims=prims, ao=0.7, bump=1.0, **SKIN_LOOK[key])
    co = C.vert_co(A)
    mi = np.array([p.material_index for p in A.data.polygons])
    eye_slot = [i for i, m in enumerate(A.data.materials) if m.name.startswith("eye")]
    ev = np.zeros(len(co), bool)
    for p in A.data.polygons:
        if p.material_index in eye_slot:
            ev[list(p.vertices)] = True
    boost = [(ev & (co[:, 0] * s > 0), tuple(c), 2.2) for s, c in zip((1, -1), C.eye_centres(sex))]
    S = 2048 if key == "S" else 1024
    TX.texture_unit(tex + "_head", A, high, (S, S), TX.paint_skin, ctx, occluders=(), boost=boost, ao_dist=0.05)
    rg = get_face_attr(A, "rg")
    out = {}
    for i, r in enumerate(("head", "hands")):
        o = dup(A, prefix + "_" + r)
        C.keep_faces(o, rg == i)
        out[r] = o
    bpy.data.objects.remove(A, do_unlink=True)
    bpy.data.objects.remove(high, do_unlink=True)
    # ---- the rest of the body (only shown with no clothes over it)
    G = C.Grid(BODY_GRID[0], BODY_GRID[1], 0.005)
    F = C.prims_grid(prims, G)
    base = C.field_mesh(prefix + "_rest_hi", F, G, smooth=2)
    rw = region_weights(C.weights_for(C.face_centers(base), prims))
    rest = ("torso", "arms", "legs", "feet")
    C.keep_faces(base, [sum(r.get(x, 0) for x in rest) > 0.25 for r in rw])
    B = dup(base, prefix + "_B")
    C.decimate(B, sum(tg[r] for r in rest))
    C.shade_smooth(B)
    C.set_mats(B, ["skin"] * len(B.data.polygons))
    TX.texture_unit(tex + "_body", B, base, (1024, 1024) if key == "S" else (512, 512), TX.paint_skin, ctx, ao_dist=0.06)
    rw = region_weights(C.weights_for(C.face_centers(B), prims))
    for r in rest:
        o = dup(B, prefix + "_" + r)
        C.keep_faces(o, [w.get(r, 0) > 0.25 for w in rw])
        out[r] = o
    bpy.data.objects.remove(B, do_unlink=True)
    bpy.data.objects.remove(base, do_unlink=True)
    lod1 = {}
    for r in ("head", "hands"):
        o = dup(out[r], prefix + "_" + r + "_lod1")
        C.decimate(o, LOD1_BODY[key][r])
        lod1[r] = o
    for o in list(out.values()) + list(lod1.values()):
        C.shade_smooth(o)
        skin_body(o, arm, prims)
    log("  %s: %s = %d tris; LOD1 head %d hands %d" % (prefix, " ".join("%s %d" % (k, C.tris(o)) for k, o in out.items()),
                                                     sum(C.tris(o) for o in out.values()), C.tris(lod1["head"]), C.tris(lod1["hands"])))
    return out, lod1


# ============================================================================================ parts

ENV = {}
ENV_SEX = ["E"]


def env_prims():
    s = ENV_SEX[0]
    if s not in ENV:
        ENV[s] = C.body_prims(s)
    return ENV[s]


def band_cuts(ob, cuts):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    for co, no, filt in cuts:
        def ok(f):
            c = f.calc_center_median()
            if filt == "torso":
                return abs(c.x) < 0.24 or c.z < 0.9
            if filt == "arm1":
                return c.x > 0.18 and c.z > 0.9
            if filt == "arm-1":
                return c.x < -0.18 and c.z > 0.9
            if filt == "upper":
                return c.z > 1.235 and abs(c.x) < 0.2 and c.y < 0
            return True
        faces = [f for f in bm.faces if ok(f)]
        geom = list({v for f in faces for v in f.verts}) + list({e for f in faces for e in f.edges}) + faces
        bmesh.ops.bisect_plane(bm, geom=geom, plane_co=co, plane_no=no)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(ob.data)
    bm.free()


def cut_weights(ob, cuts):
    co = C.vert_co(ob)
    w = np.zeros(len(co))
    for c, n, _ in cuts:
        n = np.array(n, float) / np.linalg.norm(n)
        w = np.maximum(w, (np.abs((co - np.array(c)) @ n) < 4e-5).astype(float))
    return w


def lod_decimate(src, name, target, sym=True, hi=None, force=False):
    """Decimated copy keeping UVs and materials. If UV seams / material borders stall the collapse, decimate
    without UVs (from the dense mesh `hi` if given) and transfer UVs and materials back from the source."""
    o = dup(src, name)
    C.decimate(o, target, sym=sym)
    if C.tris(o) <= target * 1.3 and not force:
        return o
    log("  %s: decimation stalled at %d tris, rebuilding from %s" % (name, C.tris(o), "the dense mesh" if hi else "a UV-less copy"))
    bpy.data.objects.remove(o, do_unlink=True)
    o = dup(hi if hi is not None else src, name)
    uvn = src.data.uv_layers.active.name
    for uv in list(o.data.uv_layers):
        o.data.uv_layers.remove(uv)
    for a in [a.name for a in o.data.color_attributes]:
        o.data.color_attributes.remove(o.data.color_attributes[a])
    if hi is not None:
        o.data.materials.clear()
        for m in src.data.materials:
            o.data.materials.append(m)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
    bm.to_mesh(o.data)
    bm.free()
    C.decimate(o, target, sym=False)
    if hi is None:
        o.data.materials.clear()
        for m in src.data.materials:
            o.data.materials.append(m)
    kd = kdtree.KDTree(len(src.data.polygons))
    for p in src.data.polygons:
        kd.insert(p.center, p.index)
    kd.balance()
    mi = [src.data.polygons[kd.find(p.center)[1]].material_index for p in o.data.polygons]
    keys = [m.name.split(".")[0] for m in o.data.materials]
    if "reflective" in keys and "top" in keys:   # thin tape bands: keep them in the texture, not as faces
        mi = [keys.index("top") if keys[i] == "reflective" else i for i in mi]
    o.data.polygons.foreach_set("material_index", mi)
    o.data.update()
    C.shade_smooth(o)
    # own UVs, and the LOD0 colours (tint areas kept white) baked onto them
    TX.unwrap(o, margin=0.006)
    if uvn != o.data.uv_layers.active.name:
        o.data.uv_layers.active.name = uvn
    is_hair = any(m.name.split(".")[0] == "hair" for m in src.data.materials)
    ia = bake_colour(o, [src], name.lower() + "_alb", 512 if not is_hair else 256, extr=0.015, dist=0.04)
    mats = {}
    for i, m in enumerate(list(o.data.materials)):
        key = m.name.split(".")[0]
        if key not in mats:
            fac = (1.0, 1.0, 1.0) if key in TX.FIXED else C._lin(C.MAT_COL.get(key, "#bbbbbb"))
            mats[key] = TX.make_material(key, ia, None, fac, TX.ROUGH.get(key, 0.85))
        o.data.materials[i] = mats[key]
    log("  %s: %d tris (own UVs, colours baked from LOD0)" % (name, C.tris(o)))
    return o


def bake_colour(dst, srcs, img_name, W, extr=0.04, dist=0.1):
    """Bake the albedo of `srcs` (tinted materials temporarily white, so the tint still works) onto dst's UVs."""
    img = TX.image("_cb_bake", W, W, fill=(0.8, 0.8, 0.8, 1), data=False)
    saved = {}
    for s in srcs:
        for m in s.data.materials:
            if m is None or m.name in saved:
                continue
            for nd in m.node_tree.nodes:
                if nd.type == "MIX" and getattr(nd, "blend_type", "") == "MULTIPLY":
                    saved[m.name] = tuple(nd.inputs[7].default_value)
                    nd.inputs[7].default_value = (1, 1, 1, 1)
    sc = TX.cycles()
    sc.cycles.samples = 4
    tm = TX._tmp_mats(dst, img)
    vis = TX.isolate([dst] + list(srcs))
    TX._select(list(srcs) + [dst], dst)
    try:
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, use_selected_to_active=True, cage_extrusion=extr,
                            max_ray_distance=dist, margin=4, use_clear=False, target="IMAGE_TEXTURES")
    finally:
        TX.unisolate(vis)
        keep = [m for m in tm]
        TX._restore(dst, tm)
        for s in srcs:
            for m in s.data.materials:
                if m is not None and m.name in saved:
                    for nd in m.node_tree.nodes:
                        if nd.type == "MIX" and getattr(nd, "blend_type", "") == "MULTIPLY":
                            nd.inputs[7].default_value = saved[m.name]
    px = TX.pixels(img)[..., :3]
    lin = np.where(px <= 0.04045, px / 12.92, ((px + 0.055) / 1.055) ** 2.4)
    ia = TX.save_image(img_name, lin)
    bpy.data.images.remove(img)
    return ia


def part_weights(name, fam, co):
    if fam in ("hair", "hat"):
        w = []
        for p in co:
            if p[2] > 1.56:
                w.append({"Head": 1.0})
            else:
                u = min(max((1.56 - p[2]) / 0.12, 0), 1)
                w.append({"Head": 1 - 0.6 * u, "Neck": 0.3 * u, "Chest": 0.3 * u})
        return w
    w = C.weights_for(co, env_prims(), sigma=0.016)
    if fam == "top":
        for i, p in enumerate(co):
            if name in PT.SKIRTS and p[2] < 0.93 and abs(p[0]) < 0.33:
                # coat skirt: blend from the hips into both thighs (more of the near one) so the legs stay inside
                u = PT.sstep(0.93, 0.62, p[2]) * 0.8
                sd = min(max(p[0] / 0.09, -1.0), 1.0)
                wd = {b: v * (1 - u) for b, v in w[i].items() if b not in ("LeftLowerLeg", "RightLowerLeg")}
                s = sum(wd.values())
                if s > 0:
                    wd = {b: v * (1 - u) / s for b, v in wd.items()}
                wd["LeftUpperLeg"] = wd.get("LeftUpperLeg", 0) + u * (0.5 + 0.45 * sd)
                wd["RightUpperLeg"] = wd.get("RightUpperLeg", 0) + u * (0.5 - 0.45 * sd)
                top = sorted(wd.items(), key=lambda kv: -kv[1])[:4]
                s = sum(v for _, v in top)
                w[i] = {b: v / s for b, v in top}
            elif p[2] < 0.9 and abs(p[0]) < 0.3:
                u = min(max((0.9 - p[2]) / 0.15, 0), 1) * 0.4
                wd = {b: v * (1 - u) for b, v in w[i].items()}
                wd["Hips"] = wd.get("Hips", 0) + u
                w[i] = wd
    return w


def build_part(name, arm, prefix="", target_scale=1.0, h_scale=1.0, tex_mult=1, cards_n=None, lod1_scale=1.0):
    fn, target, matfn = PT.ALL[name]
    fam, grid = PT.FAMILY[name]
    if grid is None:
        grid = PT.hands_grid()
    lo_, hi_, h = grid
    G = C.Grid(lo_, hi_, h * h_scale)
    x, y, z = G.coords()
    env = C.prims_grid(env_prims(), G, margin=0.12)
    comps = fn(x, y, z, env)
    F = np.broadcast_to(comps[0][1], env.shape).astype(np.float32)
    for m, a, k in comps[1:]:
        F = C.smin(F, np.broadcast_to(a, env.shape), k).astype(np.float32)
    F = np.array(F)
    F[0, :, :] = F[-1, :, :] = 1
    F[:, 0, :] = F[:, -1, :] = 1
    F[:, :, 0] = F[:, :, -1] = 1
    hi = C.field_mesh(prefix + name + "_hi", F, G, smooth=2)
    del F, env, comps
    # drop the faces hidden inside the body (cut caps at cuffs, neck, waist and ankles, undersides of hair and
    # hats) and the flat floor of a coat skirt
    cen = C.face_centers(hi)
    envc = C.prims_points(env_prims(), cen)
    keep = envc > -0.004
    if name in PT.SKIRTS:
        fno = face_normals(hi)
        keep &= ~((fno[:, 2] < -0.75) & (cen[:, 2] < 0.86))
    C.keep_faces(hi, keep)
    cuts = PT.hivis_cuts() if name == "hivis" else ([((0, 0, 1.18), (0, 0, 1), "all")] if name == "tracksuit_top" else None)
    ob = dup(hi, prefix + name)
    C.decimate(ob, int(target * target_scale * (0.62 if name == "hivis" else 1.0)), sym=name not in ("scarf",))
    if cuts:
        band_cuts(ob, cuts)
    C.shade_smooth(ob)
    C.shade_smooth(hi)
    cen = C.face_centers(ob)
    envc = C.prims_points(env_prims(), cen)
    cc = fn(cen[:, 0], cen[:, 1], cen[:, 2], envc)
    stack = np.stack([np.broadcast_to(a, (len(cen),)) for m, a, k in cc])
    names = [cc[i][0] for i in np.argmin(stack, axis=0)]
    if matfn:
        over = matfn(cen)
        names = [o or n for o, n in zip(over, names)]
    C.set_mats(ob, names)
    TX.displace(hi, name)
    ctx = TX.Ctx(name, "M")
    spec = PT.CARDS.get(name) if fam == "hair" else None
    if spec is not None and cards_n:
        spec = dict(spec, n=cards_n)
    if fam == "hair":
        ctx.flow_centre = (spec or {}).get("flow", PT.HAIR_FLOW.get(name, (0, 0.02, 1.78)))
        ctx.cards = spec
        ctx.region = (0.0, 0.0, 0.5, 1.0) if spec else (0.0, 0.0, 1.0, 1.0)
        ctx.edge_kd = boundary_kd(ob)
        ctx.rag = 0.004 if name == "beard" else 0.007
        ctx.ao = 0.6
        ctx.bump = 0.7
    if name == "puffer":
        ctx.rough = {"top": 0.42}
    if name == "office_trousers":
        ctx.rough = {"legs": 0.7}
    if name == "shoes":
        ctx.rough = {"shoes": 0.35}
    if name == "leggings":
        ctx.rough = {"legs": 0.6}
    sz = PT.TEXSIZE[fam]
    sz = (sz[0] * tex_mult, sz[1] * tex_mult)
    unit = (prefix.lower() + name)
    TX.texture_unit(unit, ob, hi, sz, TX.PAINTERS[name], ctx, occluders=[occluder(ENV_SEX[0])],
                    ao_dist=0.05 if fam in ("hair", "hat", "shoes") else 0.08)
    lod1 = lod_decimate(ob, prefix + name + "_lod1", int(PT.LOD1[name] * lod1_scale), sym=name not in ("scarf",), hi=hi, force=name == "hivis")
    if spec is not None:
        cards = TX.make_cards(ob, spec, env_prims(), np.random.default_rng(sum(map(ord, name))), prefix + name + "_cards")
        nc = C.tris(cards)
        ob = join([ob, cards], prefix + name)
        log("  part %s: %d cards (%d tris)" % (name, spec["n"], nc))
    for o in (ob, lod1):
        C.shade_smooth(o)
        C.skin(o, arm, part_weights(name, fam, C.vert_co(o)))
    bpy.data.objects.remove(hi, do_unlink=True)
    log("  part %s: %d tris (LOD1 %d), mats %s" % (ob.name, C.tris(ob), C.tris(lod1), sorted(set(names))))
    return ob, lod1


# ============================================================================================ animation

def anim_idle():
    keys = []
    n = 120
    for f in range(0, n + 1, 3):
        t = f / FPS
        a = 2 * math.pi * t / 4.0
        b = 2 * math.pi * t / 2.0
        p = {"hx": 0.012 * math.sin(a), "hz": -0.008 - 0.003 * math.sin(2 * a), "roll": 1.2 * math.sin(a),
             "side": -1.2 * math.sin(a), "ch": 1.2 * math.sin(b), "sp": 1.0, "hyaw": 6 * math.sin(a + 1.0),
             "hd": -1.0 + 1.5 * math.sin(a * 0.5),
             "Laf": 4 + 1.5 * math.sin(b), "Raf": 4 + 1.5 * math.sin(b + 0.4), "Lshr": 1.0 * math.sin(b), "Rshr": 1.0 * math.sin(b),
             "Lfc": 18 + 4 * math.sin(a), "Rfc": 18 + 4 * math.sin(a + 0.5)}
        keys.append((f, p))
    return n, keys


def _gait(u, st, f_hs, f_to, lift, z_to_extra, fp_hs, fp_to):
    """Ankle forward distance, height and foot pitch at phase u of one leg."""
    if u < st:
        s = u / st
        f = f_hs - (f_hs - f_to) * s
        if s < 0.12:
            fp = fp_hs * (1 - s / 0.12)
        elif s > 0.6:
            fp = fp_to * ((s - 0.6) / 0.4) ** 1.4
        else:
            fp = 0.0
        z = 0.09 + 0.125 * max(0.0, math.sin(math.radians(-fp))) + max(0.0, math.sin(math.radians(fp))) * 0.03
        tp = -fp * 0.85 if fp < 0 else 0.0
    else:
        w = (u - st) / (1 - st)
        e = 0.5 - 0.5 * math.cos(math.pi * min(1.0, w * 1.05))
        f = f_to + (f_hs - f_to) * e
        z0 = 0.09 + 0.125 * math.sin(math.radians(-fp_to)) + z_to_extra
        z = z0 + (0.09 - z0) * w + lift * math.sin(math.pi * w ** 0.75)
        fp = fp_to + (fp_hs - fp_to) * min(1.0, w * 1.2)
        tp = max(0.0, -fp) * 0.4 * (1 - w)
    return f, z, fp, tp


def anim_walk(stride=(0.29, -0.55), arms=None, extra=None):
    n = 30
    keys = []
    for f in range(n + 1):
        u = f / n
        p = {}
        for c, ph, sx in (("L", 0.0, 0.10), ("R", 0.5, -0.10)):
            uu = (u + ph) % 1.0
            fw, z, fp, tp = _gait(uu, 0.62, stride[0], stride[1], 0.075, 0.0, 12.0, -38.0)
            p.update({c + "x": sx, c + "y": -fw, c + "z": z, c + "fp": fp, c + "tp": tp, c + "kn": 0.0})
        cs = math.cos(2 * math.pi * u)
        p.update({"hz": -0.036 + 0.016 * (0.5 - 0.5 * math.cos(4 * math.pi * u)), "hx": 0.016 * math.sin(2 * math.pi * u),
                  "yaw": -5.0 * cs, "pitch": 3.0, "roll": 2.0 * math.sin(2 * math.pi * u), "tw": 8.0 * cs, "sp": 1.5,
                  "hd": -2.5, "side": -1.5 * math.sin(2 * math.pi * u),
                  "Laf": 3 - 20 * cs, "Raf": 3 + 20 * cs, "Laa": 26, "Raa": 26,
                  "Lae": 12 + 14 * max(0.0, -cs), "Rae": 12 + 14 * max(0.0, cs), "Lfc": 20, "Rfc": 20})
        if arms:
            p.update(arms)
            p["tw"] = p["tw"] * 0.3
            p["yaw"] = p["yaw"] * 0.6
        if extra:
            p.update(extra(u, p))
        keys.append((f, p))
    return n, keys


def anim_run():
    n = 22
    keys = []
    for f in range(n + 1):
        u = f / n
        p = {}
        for c, ph, sx in (("L", 0.0, 0.085), ("R", 0.5, -0.085)):
            uu = (u + ph) % 1.0
            fw, z, fp, tp = _gait(uu, 0.30, 0.30, -0.5, 0.2, 0.06, 8.0, -30.0)
            if uu >= 0.30:
                w = (uu - 0.30) / 0.70
                fw -= 0.18 * math.sin(math.pi * min(1, w * 1.6)) * (1 - w)
                z += 0.18 * math.sin(math.pi * min(1, w * 1.4)) * (1 - w * 0.6)
            p.update({c + "x": sx, c + "y": -fw, c + "z": z, c + "fp": fp, c + "tp": tp, c + "kn": 10.0})
        cs = math.cos(2 * math.pi * u)
        p.update({"hz": -0.075 + 0.03 * (0.5 - 0.5 * math.cos(4 * math.pi * (u - 0.08))), "hx": 0.01 * math.sin(2 * math.pi * u),
                  "yaw": -8.0 * cs, "pitch": 9.0, "sp": 4.0, "ch": 2.0, "tw": 12.0 * cs, "hd": -8.0, "nk": -2.0,
                  "Laf": 12 - 42 * cs, "Raf": 12 + 42 * cs, "Laa": 22, "Raa": 22,
                  "Lae": 80 + 15 * max(0.0, -cs), "Rae": 80 + 15 * max(0.0, cs), "Lhf": 10, "Rhf": 10, "Lfc": 55, "Rfc": 55})
        keys.append((f, p))
    return n, keys


SIT = {"hx": 0.0, "hy": 0.0, "hz": 0.0, "yaw": 0.0, "pitch": -14.0, "sp": 5.0, "ch": 4.0, "nk": 5.0, "hd": 6.0,
       "Lx": 0.14, "Ly": -0.62, "Lz": 0.50, "Lfp": 12.0, "Lkn": 30.0, "Rx": -0.14, "Ry": -0.60, "Rz": 0.50, "Rfp": 18.0, "Rkn": 30.0,
       "Laf": 58.0, "Laa": 20.0, "Lae": 52.0, "Lhf": -8.0, "Raf": 58.0, "Raa": 20.0, "Rae": 52.0, "Rhf": -8.0,
       "Lat": 0.0, "Rat": 0.0, "Lfc": 75.0, "Rfc": 75.0}


def anim_sit():
    n = 60
    keys = []
    for f in range(0, n + 1, 3):
        b = 2 * math.pi * f / n
        p = dict(SIT)
        p["ch"] = SIT["ch"] + 1.0 * math.sin(b)
        p["hyaw"] = 4 * math.sin(b * 0.5)
        keys.append((f, p))
    return n, keys


STAND_DOOR = {"hx": -0.55, "hy": 0.0, "hz": 0.44, "yaw": 0.0, "pitch": 0.0, "sp": 0.0, "ch": 0.0, "nk": 0.0, "hd": 0.0,
              "Lx": -0.45, "Ly": 0.0, "Lz": 0.53, "Lfp": 0.0, "Lkn": 0.0, "Rx": -0.65, "Ry": 0.0, "Rz": 0.53, "Rfp": 0.0, "Rkn": 0.0,
              "Laf": 4.0, "Laa": 27.0, "Lae": 14.0, "Lhf": 4.0, "Raf": 4.0, "Raa": 27.0, "Rae": 14.0, "Rhf": 4.0,
              "Lfc": 15.0, "Rfc": 15.0}

GET_IN = [
    (0.0, STAND_DOOR),
    (0.3, {"yaw": 35.0, "pitch": 8.0, "hx": -0.5, "hz": 0.42, "Lx": -0.36, "Ly": -0.18, "Lz": 0.74, "Lkn": 25.0, "Lfp": 10.0,
           "Laf": 45.0, "Laa": 10.0, "Lae": 40.0, "Raf": 25.0, "Rae": 30.0, "sp": 6.0, "hd": 6.0, "Lfc": 60.0}),
    (0.65, {"yaw": 45.0, "pitch": 30.0, "sp": 12.0, "ch": 6.0, "nk": 8.0, "hd": 12.0, "hx": -0.28, "hz": 0.2,
            "Lx": 0.05, "Ly": -0.55, "Lz": 0.5, "Lkn": 30.0, "Lfp": 12.0, "Laf": 50.0, "Laa": 15.0, "Lae": 50.0,
            "Raf": 20.0, "Raa": 30.0, "Rae": 35.0}),
    (1.0, {"yaw": 22.0, "pitch": 0.0, "sp": 6.0, "ch": 4.0, "nk": 4.0, "hd": 6.0, "hx": -0.05, "hz": 0.03,
           "Rx": -0.42, "Ry": -0.35, "Rz": 0.72, "Rkn": 40.0, "Rfp": 10.0, "Lx": 0.12, "Ly": -0.6}),
    (1.25, dict(SIT, yaw=6.0, Laf=40.0, Raf=35.0)),
    (1.5, SIT),
]


def anim_get_in(reverse=False):
    n = 45
    keys = []
    for f in range(n + 1):
        t = f / FPS
        tt = 1.5 - t if reverse else t
        keys.append((f, C.interp_params(GET_IN, tt)))
    return n, keys


GUARD = {"Laf": 55.0, "Laa": 18.0, "Lae": 118.0, "Lhf": 0.0, "Raf": 50.0, "Raa": 18.0, "Rae": 125.0, "Rhf": 0.0,
         "sp": 4.0, "hz": -0.035, "yaw": -14.0, "tw": -8.0, "hd": 4.0, "Lfc": 95.0, "Rfc": 95.0,
         "Lx": 0.12, "Ly": -0.13, "Lz": 0.09, "Rx": -0.10, "Ry": 0.13, "Rz": 0.09, "Rfp": 0.0, "Lkn": 5.0, "Rkn": 5.0}

PUNCH = [
    (0.0, GUARD),
    (0.12, {"tw": -16.0, "yaw": -18.0, "Rae": 128.0}),
    (0.26, {"tw": 22.0, "yaw": 6.0, "Raf": 86.0, "Raa": 8.0, "Rae": 4.0, "Rat": 0.0, "hz": -0.045, "sp": 8.0, "Rfp": -15.0,
            "Laf": 50.0, "Lae": 125.0}),
    (0.34, {}),
    (0.6, GUARD),
]

FALL = [
    (0.0, {}),
    (0.22, {"hz": -0.2, "hy": 0.06, "pitch": -12.0, "sp": -6.0, "hd": 10.0, "Lkn": 20.0, "Rkn": 20.0,
            "Laf": 45.0, "Laa": -5.0, "Lae": 30.0, "Raf": 50.0, "Raa": -10.0, "Rae": 30.0, "Lfc": 30.0, "Rfc": 30.0}),
    (0.55, {"hz": -0.73, "hy": 0.14, "pitch": -35.0, "sp": -4.0, "hd": 18.0, "Lx": 0.15, "Ly": -0.32, "Rx": -0.15, "Ry": -0.30,
            "Lkn": 60.0, "Rkn": 60.0, "Lfp": 15.0, "Rfp": 15.0,
            "Laf": -25.0, "Laa": -15.0, "Lae": 25.0, "Raf": -30.0, "Raa": -15.0, "Rae": 25.0, "Lfc": 10.0, "Rfc": 10.0}),
    (0.9, {"hz": -0.81, "hy": 0.36, "pitch": -84.0, "sp": -4.0, "hd": 8.0, "Lx": 0.17, "Ly": -0.45, "Lz": 0.1, "Rx": -0.16, "Ry": -0.42, "Rz": 0.1,
           "Lkn": 85.0, "Rkn": 85.0, "Lfp": 40.0, "Rfp": 45.0,
           "Laf": 15.0, "Laa": -45.0, "Lae": 25.0, "Raf": 10.0, "Raa": -50.0, "Rae": 30.0}),
    (1.2, {"hz": -0.82, "hy": 0.37, "pitch": -88.0, "hd": 4.0, "Lfp": 50.0, "Rfp": 55.0, "Ly": -0.47, "Ry": -0.45, "Lfc": 25.0, "Rfc": 25.0}),
]

STAND = {"hx": 0.0, "hy": 0.0, "hz": -0.008, "yaw": 0.0, "pitch": 0.0, "roll": 0.0, "sp": 1.0, "ch": 0.0, "nk": 0.0, "hd": -1.0,
         "tw": 0.0, "side": 0.0, "hyaw": 0.0, "Lx": 0.10, "Ly": 0.0, "Lz": 0.09, "Lfp": 0.0, "Ltp": 0.0, "Lkn": 0.0,
         "Rx": -0.10, "Ry": 0.0, "Rz": 0.09, "Rfp": 0.0, "Rtp": 0.0, "Rkn": 0.0, "Laf": 4.0, "Raf": 4.0, "Laa": 27.0,
         "Raa": 27.0, "Lae": 14.0, "Rae": 14.0, "Lhf": 4.0, "Rhf": 4.0, "Lat": 0.0, "Rat": 0.0, "Lfc": 18.0, "Rfc": 18.0}

JUMP = [
    (0.0, STAND),
    (0.12, {"hz": -0.13, "pitch": 16.0, "sp": 7.0, "hd": -6.0, "Laf": -28.0, "Raf": -28.0, "Lae": 22.0, "Rae": 22.0,
            "Laa": 20.0, "Raa": 20.0, "Lkn": 0.0, "Rkn": 0.0}),
    (0.24, {"hz": 0.02, "pitch": -2.0, "sp": -2.0, "hd": 2.0, "Laf": 75.0, "Raf": 75.0, "Laa": 28.0, "Raa": 28.0, "Lae": 30.0,
            "Rae": 30.0, "Lz": 0.15, "Rz": 0.15, "Ly": 0.05, "Ry": 0.05, "Lfp": -45.0, "Rfp": -45.0, "Ltp": 20.0, "Rtp": 20.0}),
    (0.45, {"hz": 0.0, "pitch": 6.0, "sp": 4.0, "Lz": 0.34, "Rz": 0.30, "Ly": -0.14, "Ry": -0.06, "Lfp": -10.0, "Rfp": -15.0,
            "Ltp": 0.0, "Rtp": 0.0, "Laf": 45.0, "Raf": 40.0, "Laa": 42.0, "Raa": 42.0, "Lae": 45.0, "Rae": 45.0}),
    (0.62, {"Lz": 0.2, "Rz": 0.2, "Ly": -0.08, "Ry": -0.05, "Lfp": 8.0, "Rfp": 8.0, "Laf": 32.0, "Raf": 32.0, "Laa": 45.0, "Raa": 45.0}),
    (0.72, {"hz": -0.17, "pitch": 17.0, "sp": 8.0, "hd": -8.0, "Lz": 0.09, "Rz": 0.09, "Ly": -0.04, "Ry": 0.03, "Lfp": 0.0,
            "Rfp": 0.0, "Laf": 35.0, "Raf": 35.0, "Lae": 50.0, "Rae": 50.0, "Laa": 35.0, "Raa": 35.0}),
    (0.9, STAND),
]

BLOCK = dict(STAND, **{"Laf": 78.0, "Laa": 8.0, "Lae": 138.0, "Lat": 30.0, "Lhf": -10.0, "Raf": 82.0, "Raa": 8.0, "Rae": 140.0,
                       "Rat": 30.0, "Rhf": -10.0, "Lfc": 95.0, "Rfc": 95.0, "sp": 8.0, "ch": 4.0, "hd": 14.0, "nk": 4.0,
                       "hz": -0.05, "Lx": 0.13, "Ly": -0.12, "Rx": -0.11, "Ry": 0.12, "Lkn": 6.0, "Rkn": 6.0, "yaw": -10.0})


def anim_block():
    n = 30
    keys = []
    for f in range(0, n + 1, 3):
        b = 2 * math.pi * f / n
        p = dict(BLOCK)
        p["ch"] = BLOCK["ch"] + 1.5 * math.sin(b)
        p["hz"] = BLOCK["hz"] - 0.006 * math.sin(b)
        p["Laf"] = BLOCK["Laf"] + 2 * math.sin(b + 0.5)
        p["Raf"] = BLOCK["Raf"] + 2 * math.sin(b + 1.0)
        keys.append((f, p))
    return n, keys


CARRY = {"Laf": 10.0, "Raf": 10.0, "Laa": 34.0, "Raa": 34.0, "Lae": 58.0, "Rae": 58.0, "Lat": 0.0, "Rat": 0.0,
         "Lhf": -10.0, "Rhf": -10.0, "Lfc": 65.0, "Rfc": 65.0, "Lshr": 3.0, "Rshr": 3.0}
PUSH = {"Laf": 40.0, "Raf": 40.0, "Laa": 38.0, "Raa": 38.0, "Lae": 34.0, "Rae": 34.0, "Lhf": -10.0, "Rhf": -10.0,
        "Lfc": 75.0, "Rfc": 75.0, "Lat": -20.0, "Rat": -20.0}

FALL_END = C.interp_params(FALL, 1.2)
GET_UP = [
    (0.0, FALL_END),
    (0.45, {"pitch": -42.0, "hz": -0.74, "hy": 0.26, "sp": 12.0, "ch": 6.0, "hd": 10.0, "Laf": -45.0, "Laa": 12.0, "Lae": 8.0,
            "Raf": -45.0, "Raa": 12.0, "Rae": 8.0, "Lkn": 70.0, "Rkn": 70.0, "Ly": -0.36, "Ry": -0.34, "Lfp": 20.0, "Rfp": 20.0,
            "Lfc": 0.0, "Rfc": 0.0}),
    (0.85, {"pitch": 12.0, "hz": -0.6, "hy": 0.06, "sp": 18.0, "ch": 8.0, "hd": -4.0, "Lx": 0.14, "Ly": -0.12, "Lz": 0.09,
            "Rx": -0.14, "Ry": -0.04, "Rz": 0.09, "Lfp": 0.0, "Rfp": 0.0, "Lkn": 10.0, "Rkn": 10.0, "Laf": 55.0, "Raf": 55.0,
            "Lae": 30.0, "Rae": 30.0, "Laa": 22.0, "Raa": 22.0, "Lfc": 20.0, "Rfc": 20.0}),
    (1.25, {"pitch": 24.0, "hz": -0.32, "hy": 0.02, "sp": 14.0, "ch": 5.0, "hd": -6.0, "Laf": 28.0, "Raf": 28.0, "Lae": 40.0,
            "Rae": 40.0, "Ly": -0.06, "Ry": 0.0, "Lkn": 0.0, "Rkn": 0.0}),
    (1.6, dict(STAND, pitch=3.0, sp=2.0)),
    (1.8, STAND),
]


def keyed(table, n):
    return n, [(f, C.interp_params(table, f / FPS)) for f in range(n + 1)]


def _carry_extra(u, p):
    return {"pitch": -3.0, "sp": -4.0, "ch": -3.0, "hd": 2.0, "hz": p["hz"] - 0.012}


def _push_extra(u, p):
    return {"pitch": 8.0, "sp": 4.0, "hd": -4.0}


ANIMS = [
    ("idle", anim_idle, True), ("walk", anim_walk, True), ("run", anim_run, True), ("sit", anim_sit, True),
    ("car_get_in", lambda: anim_get_in(False), False), ("car_get_out", lambda: anim_get_in(True), False),
    ("punch", lambda: keyed(PUNCH, 18), False), ("fall", lambda: keyed(FALL, 36), False),
    ("jump", lambda: keyed(JUMP, 27), False), ("block", anim_block, True),
    ("carry_heavy", lambda: anim_walk((0.24, -0.44), CARRY, _carry_extra), True),
    ("get_up", lambda: keyed(GET_UP, 54), False),
    ("push_pushchair", lambda: anim_walk((0.26, -0.5), PUSH, _push_extra), True),
]


def make_anims(arm):
    sc = bpy.context.scene
    sc.render.fps = FPS
    arm.animation_data_create()
    ad = arm.animation_data
    info = []
    for name, gen, loop in ANIMS:
        act = bpy.data.actions.new(name)
        act.use_fake_user = True
        ad.action = act
        n, keys = gen()
        prev = {}
        for f, p in keys:
            L, off = C.pose_from_params(p)
            C.key_pose(arm, f, L, off, prev)
        try:
            act.use_frame_range = True
            act.frame_range = (0, n)
            act.use_cyclic = loop
        except Exception:
            pass
        info.append((name, n / FPS, loop))
        ad.action = None
    # grip points of the two-handed clips (for docs: where to put the box / the pushchair handlebar)
    for name, gen in (("carry_heavy", lambda: anim_walk((0.24, -0.44), CARRY, _carry_extra)),
                      ("push_pushchair", lambda: anim_walk((0.26, -0.5), PUSH, _push_extra))):
        L, off = C.pose_from_params(gen()[1][0][1])
        C.apply_pose(arm, L, off)
        bpy.context.view_layer.update()
        g = [arm.matrix_world @ arm.pose.bones[b].matrix @ Vector((0, 0.075, 0)) for b in ("LeftHand", "RightHand")]
        log("  %s grips (Blender x,y,z): L %s R %s" % (name, tuple(round(v, 3) for v in g[0]), tuple(round(v, 3) for v in g[1])))
    for b in arm.pose.bones:
        b.rotation_quaternion = (1, 0, 0, 0)
        b.location = (0, 0, 0)
    log("  anims: " + ", ".join("%s %.2fs%s" % (n, l, " loop" if lp else "") for n, l, lp in info))
    return info


# ============================================================================================ far stand-ins

def _eval_copy(o, dg):
    ev = o.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev)
    me.transform(o.matrix_world)
    tmp = bpy.data.objects.new("_far_src", me)
    bpy.context.scene.collection.objects.link(tmp)
    return tmp


def far_from(objs, arm, name, target=300):
    L, off = C.pose_from_params({})
    C.apply_pose(arm, L, off)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    src = [_eval_copy(o, dg) for o in objs]
    kd_pts, kd_mat = [], []
    for s in src:
        for p in s.data.polygons:
            kd_pts.append(p.center.copy())
            nm = s.data.materials[p.material_index].name.split(".")[0] if s.data.materials else "skin"
            kd_mat.append("skin" if nm.startswith("eye") else ("top" if nm == "reflective" else nm))
    dense = join([dup(s, "_fd%d" % i) for i, s in enumerate(src)], name + "_dense")
    md = dense.modifiers.new("rm", "REMESH")
    md.mode = "VOXEL"
    md.voxel_size = 0.02
    C.activate(dense)
    bpy.ops.object.modifier_apply(modifier=md.name)
    kd = kdtree.KDTree(len(kd_pts))
    for i, p in enumerate(kd_pts):
        kd.insert(p, i)
    kd.balance()
    keys = sorted(set(kd_mat))
    lab = np.array([keys.index(kd_mat[kd.find(p.center)[1]]) for p in dense.data.polygons])
    # majority smoothing over face neighbours so no single stray faces remain
    bm = bmesh.new()
    bm.from_mesh(dense.data)
    bm.faces.ensure_lookup_table()
    nb = [[e2.index for e in f.edges for e2 in e.link_faces if e2.index != f.index] for f in bm.faces]
    bm.free()
    for _ in range(3):
        new = lab.copy()
        for i, ns in enumerate(nb):
            vals = np.bincount(lab[ns + [i]], minlength=len(keys))
            new[i] = int(np.argmax(vals))
        lab = new
    # boundary vertices between labels get a high decimation weight so the colour borders survive
    w = np.zeros(len(dense.data.vertices))
    me = dense.data
    vl = {}
    for p in me.polygons:
        for v in p.vertices:
            vl.setdefault(v, set()).add(lab[p.index])
    for v, s in vl.items():
        if len(s) > 1:
            w[v] = 1.0
    dkd = kdtree.KDTree(len(me.polygons))
    for p in me.polygons:
        dkd.insert(p.center, p.index)
    dkd.balance()
    ob = dup(dense, name)
    C.decimate(ob, target, weights=w, factor=10.0)
    names = [keys[lab[dkd.find(p.center)[1]]] for p in ob.data.polygons]
    C.set_mats(ob, names)
    C.shade_smooth(ob)
    TX.unwrap(ob, margin=0.01)
    # bake the LOD0 colours onto it with the tinted materials set to white (keeps the tint working)
    W = 256
    img = TX.image("_far_bake", W, W, fill=(0.8, 0.8, 0.8, 1), data=False)
    saved = {}
    for s in src:
        for m in s.data.materials:
            if m is None or m.name in saved:
                continue
            for nd in m.node_tree.nodes:
                if nd.type == "MIX" and getattr(nd, "blend_type", "") == "MULTIPLY":
                    saved[m.name] = tuple(nd.inputs[7].default_value)
                    nd.inputs[7].default_value = (1, 1, 1, 1)
    sc = TX.cycles()
    sc.cycles.samples = 4
    keep_mats = list(ob.data.materials)
    tm = TX._tmp_mats(ob, img)
    vis = TX.isolate([ob] + src)
    TX._select(src + [ob], ob)
    try:
        bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, use_selected_to_active=True, cage_extrusion=0.04,
                            max_ray_distance=0.1, margin=4, use_clear=False, target="IMAGE_TEXTURES")
    finally:
        TX.unisolate(vis)
        TX._restore(ob, tm)
        for s in src:
            for m in s.data.materials:
                if m is not None and m.name in saved:
                    for nd in m.node_tree.nodes:
                        if nd.type == "MIX" and getattr(nd, "blend_type", "") == "MULTIPLY":
                            nd.inputs[7].default_value = saved[m.name]
    px = TX.pixels(img)[..., :3]
    # Cycles writes linear colour into the byte image buffer as sRGB-encoded values: decode to linear
    lin = np.where(px <= 0.04045, px / 12.92, ((px + 0.055) / 1.055) ** 2.4)
    ia = TX.save_image("far_" + name.replace("Far_", "") + "_alb", lin)
    bpy.data.images.remove(img)
    mats = {}
    for i, m in enumerate(keep_mats):
        key = m.name.split(".")[0]
        if key not in mats:
            fac = (1.0, 1.0, 1.0) if key in TX.FIXED else C._lin(C.MAT_COL.get(key, "#bbbbbb"))
            mats[key] = TX.make_material(key, ia, None, fac, TX.ROUGH.get(key, 0.85))
        ob.data.materials[i] = mats[key]
    for o in src + [dense]:
        bpy.data.objects.remove(o, do_unlink=True)
    for b in arm.pose.bones:
        b.rotation_quaternion = (1, 0, 0, 0)
        b.location = (0, 0, 0)
    log("  far %s: %d tris, mats %s" % (name, C.tris(ob), sorted(mats)))
    return ob


# ============================================================================================ props

def sdf_object(name, comps, lo, hi, h, target, sym=True):
    G = C.Grid(lo, hi, h)
    x, y, z = G.coords()
    shape = tuple(G.n)
    F = np.broadcast_to(comps[0][1](x, y, z), shape).astype(np.float32)
    for m, fn, k in comps[1:]:
        F = C.smin(F, np.broadcast_to(fn(x, y, z), shape), k).astype(np.float32)
    ob = C.field_mesh(name, np.array(F), G, smooth=1)
    C.decimate(ob, target, sym=sym)
    ob.data.name = name
    C.shade_smooth(ob)
    cen = C.face_centers(ob)
    st = np.stack([np.broadcast_to(fn(cen[:, 0], cen[:, 1], cen[:, 2]), (len(cen),)) for m, fn, k in comps])
    C.set_mats(ob, [comps[i][0] for i in np.argmin(st, axis=0)])
    log("  prop %s: %d tris" % (name, C.tris(ob)))
    return ob


def D(p):
    return p.d


def make_props():
    R90x = Euler((math.radians(90), 0, 0))
    out = []
    RBox = C.RBox
    Torus, Cone, Ell = C.Torus, C.Cone, C.Ell
    bag = RBox((0, 0, -0.27), (0.16, 0.055, 0.15), rad=0.012)
    hdl = [Torus((0, s * 0.03, -0.1), (0.07, 0.085), 0.008, rot=R90x) for s in (1, -1)]
    cut = lambda x, y, z: np.maximum(np.minimum(hdl[0].d(x, y, z), hdl[1].d(x, y, z)), -(z + 0.12))
    out.append(sdf_object("prop_shopping_bag", [("accessory", D(bag), 0), ("accessory", cut, 0.01)],
                          (-0.2, -0.1, -0.45), (0.2, 0.1, 0.02), 0.004, 500))
    hb = RBox((0, 0, -0.16), (0.13, 0.05, 0.09), rad=0.02)
    hh = Torus((0, 0, -0.07), (0.08, 0.07), 0.008, rot=R90x)
    hcut = lambda x, y, z: np.maximum(hh.d(x, y, z), -(z + 0.075))
    clasp = RBox((0, -0.052, -0.1), (0.02, 0.004, 0.012), rad=0.002)
    out.append(sdf_object("prop_handbag", [("accessory", D(hb), 0), ("accessory", hcut, 0.008), ("metal", D(clasp), 0.002)],
                          (-0.16, -0.08, -0.27), (0.16, 0.08, 0.02), 0.003, 450))
    sh = Cone((0, 0.0, -0.02), (0, 0.0, -0.84), 0.012, 0.0095)
    crook = Torus((0, -0.045, 0.0), (0.045, 0.045), 0.012, rot=Euler((0, math.radians(90), 0)))
    ccut = lambda x, y, z: np.maximum(crook.d(x, y, z), -(z + 0.0))
    tip = Cone((0, 0, -0.82), (0, 0, -0.845), 0.0125)
    out.append(sdf_object("prop_walking_stick", [("accessory", D(sh), 0), ("accessory", ccut, 0.01), ("sole_dark", D(tip), 0.002)],
                          (-0.04, -0.12, -0.86), (0.04, 0.04, 0.07), 0.003, 350))
    return out


def make_pushchair():
    """Pushchair standing on the ground, origin under the middle of the handlebar, pushed toward -y."""
    RBox, Torus, Cone, Ell = C.RBox, C.Torus, C.Cone, C.Ell
    comps = []
    hb_z, hb_y = 1.0, 0.0
    comps.append(("sole_dark", D(Cone((-0.24, hb_y, hb_z), (0.24, hb_y, hb_z), 0.016)), 0))
    for s in (1, -1):
        comps.append(("metal", D(Cone((0.22 * s, hb_y - 0.02, hb_z - 0.02), (0.24 * s, -0.42, 0.16), 0.013)), 0.01))
        comps.append(("metal", D(Cone((0.22 * s, -0.27, 0.48), (0.24 * s, -0.78, 0.13), 0.012)), 0.01))
        comps.append(("metal", D(Cone((0.24 * s, -0.42, 0.16), (0.24 * s, 0.08, 0.13), 0.011)), 0.01))
        for wy, wr in ((0.08, 0.12), (-0.78, 0.1)):
            comps.append(("sole_dark", D(Torus((0.25 * s, wy, wr), (wr - 0.02, wr - 0.02), 0.022, rot=Euler((0, math.radians(90), 0)))), 0.0))
            comps.append(("metal", D(Cone((0.22 * s, wy, wr), (0.28 * s, wy, wr), 0.03)), 0.0))
    comps.append(("metal", D(Cone((-0.24, 0.08, 0.12), (0.24, 0.08, 0.12), 0.01)), 0.0))
    seat = RBox((0, -0.4, 0.5), (0.19, 0.2, 0.05), rot=Euler((math.radians(-20), 0, 0)), rad=0.04)
    back = RBox((0, -0.24, 0.7), (0.19, 0.05, 0.2), rot=Euler((math.radians(-30), 0, 0)), rad=0.04)
    muff = Ell((0, -0.47, 0.58), (0.17, 0.24, 0.1), rot=Euler((math.radians(-15), 0, 0)))
    comps += [("accessory", D(seat), 0.0), ("accessory", D(back), 0.04), ("accessory", D(muff), 0.04)]
    hood_o = Ell((0, -0.3, 0.86), (0.22, 0.26, 0.2), rot=Euler((math.radians(-10), 0, 0)))
    hood_i = Ell((0, -0.3, 0.86), (0.2, 0.24, 0.18), rot=Euler((math.radians(-10), 0, 0)))
    hood = lambda x, y, z: np.maximum(np.maximum(hood_o.d(x, y, z), -hood_i.d(x, y, z)),
                                      np.maximum(-(z - 0.82), (y + 0.36) - (z - 0.82) * 0.2))
    comps.append(("accessory", hood, 0.0))
    return sdf_object("pushchair", comps, (-0.33, -0.92, -0.01), (0.33, 0.16, 1.1), 0.0045, 2600)


# ============================================================================================ outfits

PEDESTRIANS = [
    ("older_woman", "F", ["quilted_coat", "office_trousers", "shoes", "short_full", "scarf", "gloves"], "prop_shopping_bag"),
    ("teen", "M", ["tracksuit_top", "tracksuit_bottoms", "trainers", "short"], None),
    ("worker", "M", ["hivis", "work_trousers", "boots", "beanie", "beard", "gloves"], None),
    ("young_woman", "F", ["long_coat", "leggings", "boots_tall", "long", "scarf"], "prop_handbag"),
    ("elderly_man", "M", ["tweed_coat", "office_trousers", "shoes", "flat_cap", "scarf"], "prop_walking_stick"),
    ("office_woman", "F", ["office_coat", "office_trousers", "shoes", "braids"], "prop_handbag"),
    ("stocky_man", "M", ["puffer", "jeans", "boots", "beanie", "beard"], None),
    ("mum", "F", ["parka", "jeans", "boots", "bun", "gloves"], "pushchair"),
]
SAM = ["hoodie", "jeans", "trainers", "short"]


def shown_body(outfit):
    """Body regions drawn under an outfit: the head, and the hands unless gloves cover them."""
    return ("head",) if "gloves" in outfit else ("head", "hands")


# ============================================================================================ export

def _write_glb(path, js, binary):
    j = json.dumps(js, separators=(",", ":")).encode("utf-8")
    j += b" " * ((4 - len(j) % 4) % 4)
    binary += b"\0" * ((4 - len(binary) % 4) % 4)
    total = 12 + 8 + len(j) + (8 + len(binary) if binary else 0)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(j), 0x4E4F534A))
        f.write(j)
        if binary:
            f.write(struct.pack("<II", len(binary), 0x004E4942))
            f.write(binary)


def export(path, objs, arm, anims):
    """glTF export, then repacked as a .glb whose images point at ../textures/char/<file> (no copies inside), and
    with Blender's ".001" suffixes taken off the material names (so every surface keeps its plain key name)."""
    for o in bpy.context.scene.objects:
        o.select_set(False)
    if arm:
        arm.select_set(True)
        if arm.animation_data:
            arm.animation_data.action = None
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = arm or objs[0]
    d = os.path.join(TMP, "gltf")
    shutil.rmtree(d, ignore_errors=True)
    os.makedirs(d, exist_ok=True)
    gl = os.path.join(d, "x.gltf")
    kw = dict(filepath=gl, export_format="GLTF_SEPARATE", use_selection=True, export_animations=anims, export_skins=True,
              export_materials="EXPORT", export_yup=True, export_apply=False, export_image_format="AUTO",
              export_tangents=True)
    if anims:
        kw["export_animation_mode"] = "ACTIONS"
    bpy.ops.export_scene.gltf(**kw)
    js = json.load(open(gl, encoding="utf-8"))
    binpath = os.path.join(d, js["buffers"][0]["uri"]) if js.get("buffers") else None
    binary = open(binpath, "rb").read() if binpath else b""
    for im in js.get("images", []):
        bi = bpy.data.images.get(im.get("name", ""))
        fn = os.path.basename(bi.filepath_raw) if bi is not None and bi.filepath_raw else os.path.basename(im["uri"])
        im["uri"] = "../textures/char/" + fn
        im.pop("bufferView", None)
    for m in js.get("materials", []):
        m["name"] = re.sub(r"\.\d+$", "", m.get("name", ""))
    if js.get("buffers"):
        js["buffers"] = [{"byteLength": len(binary)}]
    _write_glb(path, js, binary)
    log("  exported %s (%.0f KB, %d images)" % (os.path.basename(path), os.path.getsize(path) / 1024, len(js.get("images", []))))


def write_import_files():
    """Godot import settings for the textures: VRAM compressed with mipmaps, normal maps flagged."""
    n = 0
    for fn in sorted(os.listdir(TX.TEX)):
        if not fn.lower().endswith((".jpg", ".png")):
            continue
        p = os.path.join(TX.TEX, fn + ".import")
        if os.path.exists(p):
            continue
        nrm = "_nrm." in fn
        with open(p, "w", encoding="utf-8") as f:
            f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                    'compress/mode=2\ncompress/high_quality=false\ncompress/lossy_quality=0.7\n'
                    'compress/normal_map=%d\nmipmaps/generate=true\nprocess/fix_alpha_border=true\n'
                    'roughness/mode=0\ndetect_3d/compress_to=0\n' % (1 if nrm else 2))
        n += 1
    log("  wrote %d texture .import files" % n)


# ============================================================================================ main

def build_peds():
    arm = C.make_armature("Armature")
    log("== bodies")
    bodies, blod1 = {}, {}
    for s in ("M", "F"):
        bodies[s], blod1[s] = body_unit(s, "Body_" + s, arm)
    log("== animations")
    make_anims(arm)
    export(os.path.join(C.MODELS, "char_base.glb"), [o for b in bodies.values() for o in b.values()], arm, True)
    log("== parts")
    ENV_SEX[0] = "E"
    parts, plod1 = {}, {}
    for nm in PT.ALL:
        t0 = time.time()
        parts[nm], plod1[nm] = build_part(nm, arm)
        log("    (%s %.0fs)" % (nm, time.time() - t0))
    export(os.path.join(C.MODELS, "char_parts.glb"), list(parts.values()), arm, False)
    export(os.path.join(C.MODELS, "char_lod1.glb"), [o for b in blod1.values() for o in b.values()] + list(plod1.values()), arm, False)
    log("== far stand-ins")
    fars = []
    for pname, sex, outfit, prop in PEDESTRIANS:
        objs = [bodies[sex][r] for r in shown_body(outfit)] + [parts[p] for p in outfit]
        fars.append(far_from(objs, arm, "Far_" + pname))
    for pname, sex, outfit, prop in PEDESTRIANS:
        t0 = sum(C.tris(bodies[sex][r]) for r in shown_body(outfit)) + sum(C.tris(parts[p]) for p in outfit)
        t1 = sum(C.tris(blod1[sex][r]) for r in shown_body(outfit)) + sum(C.tris(plod1[p]) for p in outfit)
        log("  outfit %-13s LOD0 %5d tris, LOD1 %5d tris (%s)" % (pname, t0, t1, ", ".join(outfit)))
    return arm, fars


def build_sam(fars_out=None):
    log("== sam")
    arm_s = C.make_armature("Armature_Sam")
    body, lod1 = body_unit("M", "Sam", arm_s, key="S")
    ENV_SEX[0] = "M"
    sp, sl = [], []
    for nm in SAM:
        a, b = build_part(nm, arm_s, prefix="Sam_", target_scale=1.4, h_scale=0.8 if nm == "short" else 1.0,
                          tex_mult=2, cards_n=80 if nm == "short" else None, lod1_scale=1.3)
        sp.append(a)
        sl.append(b)
    ENV_SEX[0] = "E"
    for a in list(bpy.data.actions):   # the pedestrian clips would otherwise be exported a second time
        bpy.data.actions.remove(a)
    make_anims(arm_s)
    export(os.path.join(C.MODELS, "char_sam.glb"), list(body.values()) + sp + list(lod1.values()) + sl, arm_s, True)
    vis0 = sum(C.tris(body[r]) for r in ("head", "hands")) + sum(C.tris(o) for o in sp)
    vis1 = sum(C.tris(lod1[r]) for r in ("head", "hands")) + sum(C.tris(o) for o in sl)
    log("  Sam visible: LOD0 %d tris, LOD1 %d tris" % (vis0, vis1))
    if fars_out is not None:
        fars_out.append(far_from([body["head"], body["hands"]] + sp, arm_s, "Far_sam"))


def main_build():
    clear()
    os.makedirs(C.MODELS, exist_ok=True)
    os.makedirs(TX.TEX, exist_ok=True)
    stages = ARGS or ["peds", "sam", "props"]
    fars = []
    if "peds" in stages:
        arm, fars = build_peds()
    if "sam" in stages:
        build_sam(fars if "peds" in stages else None)
    if "peds" in stages:
        export(os.path.join(C.MODELS, "char_far.glb"), fars, None, False)
    if "props" in stages:
        log("== props")
        props = make_props()
        export(os.path.join(C.MODELS, "char_props.glb"), props, None, False)
        pc = make_pushchair()
        export(os.path.join(C.MODELS, "char_pushchair.glb"), [pc], None, False)
    write_import_files()


def main():
    C.log_to(os.path.join(HERE, "char_build.log"))
    log("char_build", ARGS, "blender", bpy.app.version_string)
    try:
        main_build()
    except Exception:
        log("ERROR\n" + traceback.format_exc())
    log("DONE")


main()
