# Medway Drive characters: UV unwrapping, bakes and procedural textures for tools/blender/char_build.py.
#
# Every textured mesh (a "unit": a body's head + hands, one garment, one hairstyle ...) is UV-unwrapped, then:
#   * a numpy rasteriser writes each texel's 3D position, normal and material slot,
#   * Cycles bakes a tangent-space normal map from the dense surface-nets mesh (pockets, baffles, quilting and the
#     fold displacement that `folds()` adds to it) onto the decimated game mesh, and ambient occlusion (baked onto
#     the dense mesh's vertices with the body as occluder, then transferred the same way),
#   * numpy paints every texel from its 3D position: fabric weaves and knits, seams and topstitching, buttons,
#     laces, skin variation, brows, lips, irises, hair strands; its height detail becomes extra normal-map detail.
# Output per unit in assets/textures/char/: <unit>_alb.jpg (sRGB albedo with the AO multiplied in) and
# <unit>_nrm.jpg (OpenGL / glTF tangent-space normal); hair units write <unit>_alb.png with alpha.
# Tinted materials (skin, hair, top, legs, shoes, accessory, gloves) carry a near-white *multiplier* texture and
# their default colour as the glTF baseColorFactor, so a tint = material.albedo_color (see docs/CHARACTERS.md).
import bpy, bmesh, math, os, time
import numpy as np
from mathutils import Vector, Matrix, kdtree
import char_common as C
import char_parts as PT
from char_common import log

TEX = os.path.join(C.ROOT, "assets", "textures", "char")
TAU = 2 * math.pi

FIXED = {"eye_white", "eye_iris", "sole", "sole_dark", "reflective", "fur", "metal"}
ROUGH = {"skin": 0.62, "eye_white": 0.05, "hair": 0.72, "top": 0.88, "legs": 0.86, "shoes": 0.62, "accessory": 0.9,
         "gloves": 0.75, "sole": 0.9, "sole_dark": 0.92, "reflective": 0.32, "fur": 0.95, "metal": 0.35}


# ============================================================================================ noise

def _hash(ix, iy, iz, seed):
    M = np.uint64(0xFFFFFFFF)
    h = ((ix.astype(np.uint64) * np.uint64(73856093)) ^ (iy.astype(np.uint64) * np.uint64(19349663))
         ^ (iz.astype(np.uint64) * np.uint64(83492791)) ^ np.uint64((seed * 2654435761 + 12345) % (1 << 32)))
    h &= M
    h = ((h ^ (h >> np.uint64(15))) * np.uint64(2246822519)) & M
    h = ((h ^ (h >> np.uint64(13))) * np.uint64(3266489917)) & M
    h ^= h >> np.uint64(16)
    return (h & np.uint64(0xFFFFFF)).astype(np.float32) / np.float32(16777215.0)


def vnoise(P, f, seed=0):
    """Smooth value noise in 0..1 at points P (M, 3); f = frequency (1/m), scalar or per axis."""
    Q = P * np.asarray(f, np.float64) + seed * 0.7319
    I = np.floor(Q)
    T = Q - I
    I = I.astype(np.int64)
    T = T * T * (3 - 2 * T)
    out = np.zeros(len(P), np.float32)
    for dx in (0, 1):
        wx = T[:, 0] if dx else 1 - T[:, 0]
        for dy in (0, 1):
            wy = T[:, 1] if dy else 1 - T[:, 1]
            for dz in (0, 1):
                wz = T[:, 2] if dz else 1 - T[:, 2]
                out += (wx * wy * wz).astype(np.float32) * _hash(I[:, 0] + dx, I[:, 1] + dy, I[:, 2] + dz, seed)
    return out


def fbm(P, f, octaves=3, seed=0):
    f = np.asarray(f, np.float64)
    s, a, t = 0.0, 1.0, 0.0
    for o in range(octaves):
        s = s + a * vnoise(P, f * (2.0 ** o), seed + 31 * o)
        t += a
        a *= 0.5
    return s / t


def gauss(d, w):
    return np.exp(-(np.asarray(d) / w) ** 2).astype(np.float32)


def sst(a, b, x):
    t = np.clip((np.asarray(x) - a) / (b - a), 0.0, 1.0)
    return (t * t * (3 - 2 * t)).astype(np.float32)


def dist(P, c):
    return np.linalg.norm(P - np.asarray(c, np.float64), axis=1)


def horiz(P, N):
    """A horizontal surface coordinate in metres: x on front/back facing texels, y on side facing ones."""
    side = np.abs(N[:, 0]) > np.abs(N[:, 1])
    return np.where(side, P[:, 1] * np.sign(P[:, 0] + 1e-9), P[:, 0])


def dashes(P, per=0.0042):
    return (np.sin(TAU * P.sum(axis=1) / per) > -0.25).astype(np.float32)


def rect2(u, v, hu, hv, r=0.004):
    """Signed distance to a rounded rectangle centred at 0 in the (u, v) plane."""
    qu = np.abs(u) - hu + r
    qv = np.abs(v) - hv + r
    return np.sqrt(np.maximum(qu, 0) ** 2 + np.maximum(qv, 0) ** 2) + np.minimum(np.maximum(qu, qv), 0) - r


def srgb(x):
    x = np.clip(x, 0.0, 1.0)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.power(x, 1 / 2.4) - 0.055)


class Paint:
    """Per-texel colour (a multiplier for tinted materials, a real linear colour for fixed ones) and height (m)."""
    def __init__(self, P, N, base=0.88):
        self.P, self.N = P, N
        self.x, self.y, self.z = P[:, 0], P[:, 1], P[:, 2]
        self.col = np.full((len(P), 3), base, np.float32)
        self.h = np.zeros(len(P), np.float32)
        self.alpha = None

    def mul(self, m, f):
        f = np.broadcast_to(np.asarray(f, np.float32), (3,))
        m = np.asarray(m, np.float32)
        if m.ndim == 0:
            m = np.full(len(self.P), m, np.float32)
        self.col = self.col * (1 - m[:, None] * (1 - f[None, :]))

    def mix(self, m, c):
        m = np.asarray(m, np.float32)
        if m.ndim == 0:
            m = np.full(len(self.P), m, np.float32)
        c = np.asarray(c, np.float32)
        if c.ndim == 1:
            c = c[None, :]
        self.col = self.col * (1 - m[:, None]) + c * m[:, None]

    def noise(self, amp=0.05, f=35, fine=0.035, hfine=0.00006, seed=0):
        n0 = fbm(self.P, f, 3, seed) - 0.5
        n1 = vnoise(self.P, 1100, seed + 5) - 0.5
        self.col *= (1 + 2 * amp * n0 + 2 * fine * n1)[:, None]
        self.h += 2 * hfine * n1

    def seam(self, d, m=1.0, w=0.0010, depth=0.0005, dark=0.2, stitch=(), sw=0.00045, light=1.1):
        g = gauss(d, w) * m
        self.h -= depth * g
        self.mul(g, 1 - dark)
        for o in stitch:
            gs = gauss(np.asarray(d) - o, sw) * m * dashes(self.P)
            self.h += 0.00018 * gs
            self.mul(gs, light)

    def button(self, c, r=0.009, col=0.45, holes=True):
        d = dist(self.P, c)
        m = sst(r, r - 0.0012, d)
        self.mix(m, col * np.array((1.0, 0.96, 0.92)))
        self.h += 0.0012 * m * (1 - 0.4 * gauss(d - r * 0.75, 0.0008))
        if holes:
            for ox, oz in ((0.0022, 0.0022), (-0.0022, 0.0022), (0.0022, -0.0022), (-0.0022, -0.0022)):
                g = gauss(dist(self.P, (c[0] + ox, c[1], c[2] + oz)), 0.0009) * m
                self.mul(g, 0.4)
                self.h -= 0.0005 * g


# ============================================================================================ Cycles

_GPU = [None]


def cycles():
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    if _GPU[0] is None:
        _GPU[0] = "CPU"
        try:
            prefs = bpy.context.preferences.addons["cycles"].preferences
            for t in ("OPTIX", "CUDA"):
                try:
                    prefs.compute_device_type = t
                    prefs.get_devices()
                    if any(d.type == t for d in prefs.devices):
                        for d in prefs.devices:
                            d.use = d.type == t
                        _GPU[0] = t
                        break
                except Exception:
                    pass
        except Exception as e:
            log("  cycles prefs:", e)
        log("  cycles device:", _GPU[0])
    sc.cycles.device = "GPU" if _GPU[0] != "CPU" else "CPU"
    sc.cycles.use_denoising = False
    try:
        sc.cycles.use_adaptive_sampling = False
    except Exception:
        pass
    if sc.world is None:
        sc.world = bpy.data.worlds.new("bake_world")
    return sc


def isolate(keep):
    names = {o.name for o in keep}
    saved = {}
    for o in bpy.context.scene.objects:
        saved[o.name] = o.hide_render
        o.hide_render = o.name not in names
    return saved


def unisolate(saved):
    for n, v in saved.items():
        o = bpy.data.objects.get(n)
        if o is not None:
            o.hide_render = v


def _tmp_mats(ob, img=None, attr=None):
    saved = list(ob.data.materials)
    if not saved:
        ob.data.materials.append(None)
    for i in range(len(ob.data.materials)):
        m = bpy.data.materials.new("_bake%d" % i)
        nt = m.node_tree
        for nd in list(nt.nodes):
            nt.nodes.remove(nd)
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        em = nt.nodes.new("ShaderNodeEmission")
        if attr:
            at = nt.nodes.new("ShaderNodeAttribute")
            at.attribute_name = attr
            nt.links.new(at.outputs["Color"], em.inputs["Color"])
        nt.links.new(em.outputs[0], out.inputs["Surface"])
        if img is not None:
            tx = nt.nodes.new("ShaderNodeTexImage")
            tx.image = img
            nt.nodes.active = tx
        ob.data.materials[i] = m
    return saved


def _restore(ob, saved):
    tmp = list(ob.data.materials)
    if not saved:
        ob.data.materials.clear()
    else:
        for i, m in enumerate(saved):
            ob.data.materials[i] = m
    for m in tmp:
        if m is not None and m.name.startswith("_bake"):
            bpy.data.materials.remove(m)


def _select(objs, active):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active


def image(name, w, h, fill=(0, 0, 0, 0), data=True):
    old = bpy.data.images.get(name)
    if old is not None:
        bpy.data.images.remove(old)
    im = bpy.data.images.new(name, w, h, alpha=True, float_buffer=data)
    if data:
        im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(np.tile(np.array(fill, np.float32), w * h))
    return im


def pixels(im):
    w, h = im.size
    a = np.empty(w * h * 4, np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(h, w, 4)


def bake_vertex_ao(high, occluders, samples=24, distance=0.08):
    sc = cycles()
    sc.world.light_settings.distance = distance
    sc.cycles.samples = samples
    me = high.data
    attr = me.color_attributes.get("ao") or me.color_attributes.new("ao", "FLOAT_COLOR", "POINT")
    me.color_attributes.active_color = attr
    saved = _tmp_mats(high)
    vis = isolate([high] + list(occluders))
    _select([high], high)
    try:
        bpy.ops.object.bake(type="AO", target="VERTEX_COLORS", margin=0)
    finally:
        unisolate(vis)
        _restore(high, saved)


def bake_pair(low, high, img, typ, attr=None, extr=0.012, dist_=0.03):
    sc = cycles()
    sc.cycles.samples = 1 if typ in ("EMIT", "NORMAL") else 8
    s_low = _tmp_mats(low, img)
    s_high = _tmp_mats(high, None, attr)
    vis = isolate([low, high])
    _select([high, low], low)
    try:
        kw = dict(type=typ, margin=0, use_clear=False, use_selected_to_active=True, cage_extrusion=extr,
                  max_ray_distance=dist_, target="IMAGE_TEXTURES", save_mode="INTERNAL")
        if typ == "NORMAL":
            kw["normal_space"] = "TANGENT"
        bpy.ops.object.bake(**kw)
    finally:
        unisolate(vis)
        _restore(low, s_low)
        _restore(high, s_high)


# ============================================================================================ UVs, rasteriser

def unwrap(ob, region=(0.0, 0.0, 1.0, 1.0), margin=0.003, boost=None):
    """Smart UV project + pack, squeezed into region (u0, v0, u1, v1). boost: [(vertex mask, centre, factor)]
    scales those (disconnected) pieces up during the unwrap so they get more texels (eyes)."""
    me = ob.data
    co0 = None
    if boost:
        co0 = C.vert_co(ob)
        co = co0.copy()
        for m, c, f in boost:
            co[m] = np.asarray(c) + (co[m] - np.asarray(c)) * f
        me.vertices.foreach_set("co", co.ravel())
        me.update()
    C.activate(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=margin, area_weight=0.0, correct_aspect=True,
                             scale_to_bounds=False)
    try:
        bpy.ops.uv.pack_islands(rotate=True, margin=margin)
    except Exception as e:
        log("  pack_islands:", e)
    bpy.ops.object.mode_set(mode="OBJECT")
    if co0 is not None:
        me.vertices.foreach_set("co", co0.ravel())
        me.update()
    u0, v0, u1, v1 = region
    if (u0, v0, u1, v1) != (0.0, 0.0, 1.0, 1.0):
        uv = np.empty(len(me.loops) * 2, np.float32)
        me.uv_layers.active.data.foreach_get("uv", uv)
        uv = uv.reshape(-1, 2)
        uv[:, 0] = u0 + uv[:, 0] * (u1 - u0)
        uv[:, 1] = v0 + uv[:, 1] * (v1 - v0)
        me.uv_layers.active.data.foreach_set("uv", uv.ravel())


def raster(ob, W, H):
    """Per texel object-space position, smooth normal and material slot (-1 = no surface)."""
    me = ob.data
    me.calc_loop_triangles()
    nt = len(me.loop_triangles)
    tl = np.empty(nt * 3, np.int32)
    me.loop_triangles.foreach_get("loops", tl)
    tl = tl.reshape(-1, 3)
    tv = np.empty(nt * 3, np.int32)
    me.loop_triangles.foreach_get("vertices", tv)
    tv = tv.reshape(-1, 3)
    tm = np.empty(nt, np.int32)
    me.loop_triangles.foreach_get("material_index", tm)
    uv = np.empty(len(me.loops) * 2, np.float32)
    me.uv_layers.active.data.foreach_get("uv", uv)
    uv = uv.reshape(-1, 2).astype(np.float64)
    co = C.vert_co(ob)
    ln = np.empty(len(me.loops) * 3, np.float32)
    me.corner_normals.foreach_get("vector", ln)
    ln = ln.reshape(-1, 3)
    P = np.zeros((H, W, 3), np.float32)
    N = np.zeros((H, W, 3), np.float32)
    ID = np.full((H, W), -1, np.int32)
    px = uv * np.array([W, H]) - 0.5
    for i in range(nt):
        a, b, c = px[tl[i]]
        x0 = max(int(math.floor(min(a[0], b[0], c[0]))), 0)
        x1 = min(int(math.ceil(max(a[0], b[0], c[0]))), W - 1)
        y0 = max(int(math.floor(min(a[1], b[1], c[1]))), 0)
        y1 = min(int(math.ceil(max(a[1], b[1], c[1]))), H - 1)
        if x1 < x0 or y1 < y0:
            continue
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        w2 = 1 - w0 - w1
        ins = (w0 >= -1e-3) & (w1 >= -1e-3) & (w2 >= -1e-3)
        if not ins.any():
            continue
        yy, xx = gy[ins], gx[ins]
        Wb = np.stack([w0[ins], w1[ins], w2[ins]], 1)
        P[yy, xx] = Wb @ co[tv[i]]
        N[yy, xx] = Wb @ ln[tl[i]]
        ID[yy, xx] = tm[i]
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    return P, N, ID


def height_grad(Hm, P, mask):
    out = []
    for axis in (1, 0):
        f = lambda a, s: np.roll(a, s, axis=axis)
        dh = (f(Hm, -1) - f(Hm, 1)) * 0.5
        dp = np.linalg.norm(f(P, -1) - f(P, 1), axis=2) * 0.5
        ok = mask & f(mask, -1) & f(mask, 1)
        med = float(np.median(dp[ok])) if ok.any() else 1e-3
        ok &= (dp < med * 2.5) & (dp > 1e-8)
        out.append(np.where(ok, dh / np.maximum(dp, 1e-8), 0.0))
    return out[0], out[1]


def dilate(img, mask, iters=10):
    img = img.copy()
    m = mask.copy()
    for _ in range(iters):
        acc = np.zeros_like(img)
        cnt = np.zeros(m.shape, np.float32)
        for ax, s in ((0, 1), (0, -1), (1, 1), (1, -1)):
            mm = np.roll(m, s, axis=ax)
            acc += np.roll(img, s, axis=ax) * mm[..., None]
            cnt += mm
        new = (~m) & (cnt > 0)
        img[new] = acc[new] / cnt[new][:, None]
        m |= new
    if (~m).any() and m.any():
        img[~m] = img[m].mean(axis=0)
    return img


def save_image(name, rgb, alpha=None, normal=False):
    H, W = rgb.shape[:2]
    old = bpy.data.images.get(name)
    if old is not None:
        bpy.data.images.remove(old)
    im = bpy.data.images.new(name, W, H, alpha=alpha is not None)
    if normal:
        im.colorspace_settings.name = "Non-Color"
    rgba = np.ones((H, W, 4), np.float32)
    rgba[..., :3] = np.clip(rgb, 0, 1) if normal else srgb(rgb)
    if alpha is not None:
        rgba[..., 3] = np.clip(alpha, 0, 1)
    im.pixels.foreach_set(rgba.ravel())
    os.makedirs(TEX, exist_ok=True)
    png = alpha is not None
    path = os.path.join(TEX, name + (".png" if png else ".jpg"))
    im.filepath_raw = path
    im.file_format = "PNG" if png else "JPEG"
    im.save(quality=92)
    return im


def make_material(key, alb, nrm, factor, rough, alpha=False):
    m = bpy.data.materials.new(key)
    nt = m.node_tree
    for nd in list(nt.nodes):
        nt.nodes.remove(nd)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bs = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bs.outputs[0], out.inputs[0])
    ta = nt.nodes.new("ShaderNodeTexImage")
    ta.image = alb
    mix = nt.nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    nt.links.new(ta.outputs["Color"], mix.inputs[6])
    mix.inputs[7].default_value = (factor[0], factor[1], factor[2], 1.0)
    nt.links.new(mix.outputs[2], bs.inputs["Base Color"])
    bs.inputs["Roughness"].default_value = rough
    if nrm is not None:
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = nrm
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bs.inputs["Normal"])
    if alpha:
        r = nt.nodes.new("ShaderNodeMath")
        r.operation = "ROUND"
        nt.links.new(ta.outputs["Alpha"], r.inputs[0])
        nt.links.new(r.outputs[0], bs.inputs["Alpha"])
    m.use_backface_culling = False
    return m


# ============================================================================================ folds (high mesh)

def _ridged(Q, f, seed):
    """Soft crease pattern: 1 - |noise| ridges (lines of folds that wander), in -0.5..0.5."""
    n = fbm(Q, f, 2, seed) * 2 - 1
    return (1 - np.abs(n)) ** 3 - 0.5


def folds(P, part):
    """Displacement (m, along the normal) of the dense garment mesh: soft wandering creases at the elbows, inner
    arms, waist, crotch, knees and ankles, coat-skirt drape. Baked into the normal map."""
    fam = PT.FAMILY[part][0] if part in PT.FAMILY else None
    x, y, z = P[:, 0], P[:, 1], P[:, 2]
    d = np.zeros(len(P), np.float32)
    amp = PT.FOLD_AMP.get(part, 1.0)
    if fam == "top":
        onarm = np.zeros(len(P), np.float32)
        for s in (1, -1):
            sp = PT.arm_param(x, y, z, s)
            on = sst(0.16, 0.21, x * s) * (z > 0.95)
            onarm = np.maximum(onarm, on)
            L = (sp * (C.UPPER_ARM + C.FOREARM))[:, None]
            # creases run around the sleeve: stretch the noise along the arm
            Q = np.concatenate([L * 1.0, P[:, 1:2] * 0.25, P[:, 0:1] * 0.25], 1)
            el = gauss(sp - 0.52, 0.12) + 0.7 * sst(0.75, 0.88, sp) * (1 - sst(0.95, 0.99, sp))
            d += on * el * 0.0016 * _ridged(Q, (38, 38, 38), 301 + s)
        tor = 1 - onarm
        Qt = P * np.array([0.35, 0.35, 1.0])
        wst = sst(0.86, 0.95, z) * (1 - sst(1.06, 1.16, z))
        d += tor * (0.4 + 0.6 * wst) * 0.0011 * _ridged(Qt, (30, 30, 30), 311)
        d += tor * 0.0008 * (fbm(P, 12, 2, 312) - 0.5)
        if part in PT.SKIRTS:
            sk = sst(0.95, 0.75, z)
            a = np.arctan2(x, -(y - 0.01))
            w1 = fbm(P, 9, 2, 91) - 0.5
            d += sk * 0.004 * np.sin(a * 7 + 4 * w1) + sk * 0.0012 * np.sin(a * 17 + 6 * w1)
    elif fam == "bottom":
        Qv = P * np.array([0.3, 0.3, 1.0])
        kn = gauss(z - 0.5, 0.08)
        st = sst(0.30, 0.17, z) * sst(0.08, 0.12, z)
        cr = gauss(z - 0.875, 0.045) * (np.abs(x) < 0.15)
        d += (0.9 * kn + 1.1 * st + 0.8 * cr + 0.25) * 0.0012 * _ridged(Qv, (40, 40, 40), 321)
        d += 0.0006 * (fbm(P, 14, 2, 322) - 0.5)
    elif fam == "shoes":
        fl = (y < -0.05) * (y > -0.14) * (z > 0.05)
        d += fl * 0.0005 * _ridged(P * np.array([0.3, 1.0, 0.3]), (60, 60, 60), 331)
        if part == "boots_tall":
            d += sst(0.11, 0.14, z) * sst(0.24, 0.18, z) * 0.0014 * _ridged(P * np.array([0.3, 0.3, 1.0]), (50, 50, 50), 332)
    elif part == "scarf":
        d += 0.001 * _ridged(P, (30, 30, 30), 341)
    elif part == "gloves":
        d += 0.0004 * (fbm(P, 60, 2, 342) - 0.5)
    return d * amp

def displace(high, part):
    co = C.vert_co(high)
    vn = np.empty(len(co) * 3, np.float32)
    high.data.vertices.foreach_get("normal", vn)
    d = folds(co, part)
    if not np.any(d):
        return
    high.data.vertices.foreach_set("co", (co + vn.reshape(-1, 3) * d[:, None]).ravel())
    high.data.update()


# ============================================================================================ painters

class Ctx:
    def __init__(self, part, sex="M", **kw):
        self.part = part
        self.sex = sex
        self.fs = 0.95 if sex == "F" else 1.0
        self.hs = 0.93 if sex == "F" else 1.0
        self.factor = {}
        self.rough = {}
        self.bump = 1.0
        self.ao = 0.85
        self.cards = None
        self.region = (0.0, 0.0, 1.0, 1.0)
        self.__dict__.update(kw)


def _seam_round(p, axis_c, r, ang0, zmin, zmax, w=0.0011, **kw):
    """Seam along a tube (leg / arm) at angle ang0 around an axis through axis_c (x, y)."""
    a = np.arctan2(p.y - axis_c[1], (p.x - axis_c[0]))
    da = np.angle(np.exp(1j * (a - ang0)))
    m = (p.z > zmin) * (p.z < zmax)
    p.seam(da * r, m, w=w, **kw)


def leg_axes(p):
    s = np.where(p.x >= 0, 1.0, -1.0)
    ax = 0.097 * s
    return s, ax


def paint_hoodie(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    p.noise(0.05, 30, 0.05, 0.00008, 1)
    p.col *= (1 + 0.06 * (vnoise(P, (500, 500, 90), 3) - 0.5))[:, None]   # marl
    x, y, z = p.x, p.y, p.z
    on = np.zeros(len(P), np.float32)
    for s in (1, -1):
        sp = PT.arm_param(x, y, z, s)
        o = sst(0.16, 0.2, x * s) * (z > 0.95)
        on = np.maximum(on, o)
        cuff = o * sst(0.905, 0.915, sp)
        a = horiz(P, N)
        rib = np.sin(TAU * np.arctan2(z - 1.0, x * s) * 0.05 / 0.004)
        p.h += cuff * 0.0004 * rib
        p.mul(cuff, 0.95)
        p.seam(np.abs(sp - 0.91) * 0.55, o, w=0.0012, depth=0.0006)
        p.seam(np.abs(sp - 0.035) * 0.55, o * (z > 1.25), w=0.001, dark=0.12, stitch=(0.004,))
    tor = 1 - on
    hem = tor * sst(0.915, 0.905, z)
    a = horiz(P, N)
    p.h += hem * 0.0004 * np.sin(TAU * a / 0.0045)
    p.seam(np.abs(z - 0.91), tor, w=0.0012, depth=0.0006)
    # side seams and shoulder seams
    p.seam((y - 0.012), tor * (np.abs(x) > 0.1) * (z < 1.33), dark=0.12)
    p.seam((y - 0.01), (np.abs(x) > 0.07) * (np.abs(x) < 0.19) * (z > 1.38), dark=0.12)
    # kangaroo pocket outline (matches the pocket in char_parts.hoodie)
    fr = (y < -0.07)
    d = rect2(x, z - 0.965, 0.105, 0.062, 0.01)
    p.seam(d, fr * (d < 0.004), w=0.0011, dark=0.25, stitch=(-0.006,))
    op = np.abs(np.abs(x) - (0.085 + (z - 0.91) * 0.25))
    p.seam(op, fr * (z > 0.915) * (z < 1.02), w=0.0016, depth=0.0012, dark=0.35)
    # drawstrings with aglets
    for s in (1, -1):
        dx = np.abs(x - 0.034 * s + (1.45 - z) * 0.02 * s)
        m = (z > 1.27) * (z < 1.445) * (y < -0.06)
        g = sst(0.0028, 0.0018, dx) * m
        p.mix(g, p.col * 0.0 + np.array((0.95, 0.95, 0.95)) * 0.9)
        p.h += g * 0.0016 * np.sqrt(np.clip(1 - (dx / 0.0028) ** 2, 0, 1))
        ag = g * sst(1.29, 1.285, z)
        p.mul(ag, 0.55)
        ey = gauss(dist(P, (0.034 * s, -0.1, 1.448)), 0.003) * (y < -0.05)
        p.mul(ey, 0.5)
    # hood: centre-back seam and opening hem
    p.seam(x, (y > 0.03) * (z > 1.43), dark=0.12)
    return p


def paint_tracksuit_top(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    p.noise(0.03, 30, 0.03, 0.00005, 2)
    x, y, z = p.x, p.y, p.z
    fr = y < -0.05
    zp = fr * (np.abs(x) < 0.006) * (z < 1.48) * (z > 0.86)
    p.mix(zp, np.array((0.25, 0.25, 0.26)))
    p.h += zp * 0.0004 * np.sin(TAU * z / 0.0028)
    p.seam(np.abs(x) - 0.006, fr * (z < 1.48), w=0.0009, dark=0.2, stitch=(0.004,))
    p.seam(z - 1.18, 1.0, w=0.0011, dark=0.22, stitch=(0.004, -0.004))
    for s in (1, -1):
        sp = PT.arm_param(x, y, z, s)
        o = sst(0.16, 0.2, x * s) * (z > 0.95)
        cuff = o * sst(0.915, 0.925, sp)
        p.h += cuff * 0.0004 * np.sin(TAU * np.arctan2(z - 1.0, x * s) * 0.05 / 0.004)
        p.seam(np.abs(sp - 0.92) * 0.55, o, w=0.0012)
        p.seam(np.abs(sp - 0.035) * 0.55, o * (z > 1.25), w=0.001, dark=0.12)
    hem = sst(0.915, 0.905, z)
    p.h += hem * 0.0004 * np.sin(TAU * horiz(P, N) / 0.0045)
    p.seam(z - 0.91, 1.0, w=0.0012)
    pull = gauss(dist(P, (0.0, -0.118, 1.42)), 0.005) * fr
    p.mul(pull, 0.45)
    return p


def paint_hivis(P, N, K, ctx):
    p = Paint(P, N, 0.92)
    x, y, z = p.x, p.y, p.z
    top = K == "top"
    tape = K == "reflective"
    acc = K == "accessory"
    # polyester mesh, light soiling
    g = np.sin(TAU * x / 0.003) * np.sin(TAU * z / 0.003)
    p.h += top * 0.00012 * g
    p.noise(0.04, 25, 0.03, 0.00004, 3)
    dirt = sst(0.55, 0.8, fbm(P, 7, 3, 4)) * (top | acc)
    p.mul(dirt * 0.5, (0.85, 0.82, 0.72))
    # tape: silver with a micro-prism grid, stitched along both edges
    tp = np.ones(len(P), np.float32) * 0.48 + 0.05 * (vnoise(P, 900, 5) - 0.5)
    prism = 0.5 + 0.5 * np.sin(TAU * x / 0.0024) * np.sin(TAU * z / 0.0024)
    tcol = np.stack([tp, tp * 1.01, tp * 1.0], 1) * (0.92 + 0.08 * prism)[:, None]
    p.col = np.where(tape[:, None], tcol, p.col)
    p.h += tape * 0.00008 * prism
    ed = np.full(len(P), 1.0, np.float32)
    for a, b in PT.HIVIS_TORSO_BANDS:
        ed = np.minimum(ed, np.minimum(np.abs(z - a), np.abs(z - b)))
    ed = np.minimum(ed, np.minimum(np.abs(np.abs(x) - 0.07), np.abs(np.abs(x) - 0.115)) + (z < 1.24))
    for s in (1, -1):
        sp = PT.arm_param(x, y, z, s)
        onarm = (x * s > 0.22) & (z > 0.9)
        for a, b in PT.HIVIS_ARM_BANDS:
            e = np.minimum(np.abs(sp - a), np.abs(sp - b)) * 0.545
            ed = np.where(onarm, np.minimum(ed, e), ed)
    p.seam(ed - 0.003, tape, w=0.0004, depth=0.0002, dark=0.25)
    # navy oxford lower band
    p.h += acc * 0.00012 * np.sin(TAU * (z + horiz(P, N)) / 0.0025)
    p.seam(z - 0.975, 1.0, w=0.0012, dark=0.2, stitch=(0.004,))
    # zip and chest pockets
    fr = y < -0.06
    zp = fr * (np.abs(x) < 0.007)
    p.mix(zp * top, np.array((0.2, 0.2, 0.2)))
    p.h += zp * 0.0004 * np.sin(TAU * z / 0.0028)
    p.seam(np.abs(x) - 0.007, fr, w=0.0009, dark=0.25, stitch=(0.005,))
    for s in (1, -1):
        d = rect2(x - 0.09 * s, z - 1.27, 0.045, 0.05, 0.004)
        p.seam(d, fr * (d < 0.004) * top, w=0.001, dark=0.25, stitch=(-0.004,))
        p.seam(z - 1.3, fr * (np.abs(x - 0.09 * s) < 0.045) * top, w=0.0012, dark=0.3)
    for s in (1, -1):
        sp = PT.arm_param(x, y, z, s)
        o = sst(0.16, 0.2, x * s) * (z > 0.95)
        p.seam(np.abs(sp - 0.95) * 0.55, o, w=0.0012)
    return p


def paint_puffer(P, N, K, ctx):
    p = Paint(P, N, 0.88)
    p.noise(0.025, 20, 0.02, 0.00003, 6)
    x, y, z = p.x, p.y, p.z
    r = PT.ridges(x, y, z, 0.095)
    st = sst(-0.93, -0.985, r)
    p.mul(st, 0.6)
    p.h -= st * 0.0006
    p.h += st * dashes(P, 0.004) * 0.0002
    rip = np.maximum(gauss(np.abs(((x + y) / 0.005) % 1 - 0.5), 0.05), gauss(np.abs((z / 0.005) % 1 - 0.5), 0.05))
    p.h += 0.00005 * rip
    fr = y < -0.08
    zp = fr * (np.abs(x) < 0.007) * (z < 1.5)
    p.mix(zp, np.array((0.18, 0.18, 0.19)))
    p.h += zp * 0.0005 * np.sin(TAU * z / 0.003)
    p.seam(np.abs(x) - 0.008, fr, w=0.001, dark=0.3)
    return p


def _coat_common(p, buttons=True, front_edge=True, hem=None, vent=True, zip_=False):
    x, y, z = p.x, p.y, p.z
    fr = (y < -0.06)
    if front_edge:
        e = x + 0.012
        p.seam(e, fr * (z < 1.26), w=0.0014, depth=0.0012, dark=0.35, stitch=(0.006,))
    if buttons:
        for bz in (1.16, 1.05, 0.94) + ((0.83,) if (hem or 1) < 0.7 else ()):
            yy = -0.145 if bz < 1.0 else -0.13
            p.button((0.0, yy, bz), r=0.0095, col=0.25)
    if zip_:
        zp = fr * (np.abs(x) < 0.007) * (z < 1.5)
        p.mix(zp, np.array((0.2, 0.2, 0.2)))
        p.h += zp * 0.0005 * np.sin(TAU * z / 0.003)
        p.seam(np.abs(x) - 0.024, fr * (z < 1.48), w=0.001, dark=0.2, stitch=(-0.004,))
    if hem is not None:
        p.seam(z - hem - 0.025, 1.0, w=0.0008, dark=0.15, stitch=(0.0,))
    if vent:
        p.seam(x, (y > 0.06) * (z < 0.86), w=0.001, dark=0.3)
    for s in (1, -1):
        sp = PT.arm_param(x, y, z, s)
        o = sst(0.16, 0.2, x * s) * (z > 0.95)
        p.seam(np.abs(sp - 0.035) * 0.55, o * (z > 1.25), w=0.001, dark=0.14)
        p.seam(np.abs(sp - 0.88) * 0.55, o, w=0.0008, dark=0.12, stitch=(0.0,))
    p.seam(y - 0.012, (np.abs(x) > 0.1) * (z < 1.3) * (z > 0.86), dark=0.12)
    for s in (1, -1):
        d = rect2(x - 0.11 * s, z - 0.92, 0.06, 0.02, 0.004)
        p.seam(d, fr * (d < 0.004), w=0.0009, dark=0.25, stitch=(-0.004,))


def paint_quilted(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    p.noise(0.03, 25, 0.02, 0.00004, 7)
    x, y, z = p.x, p.y, p.z
    a = np.arctan2(x, -(y - 0.01)) * 0.16
    q = np.minimum(np.abs(np.sin(np.pi * (a + z) / 0.085)), np.abs(np.sin(np.pi * (a - z) / 0.085)))
    on = np.zeros(len(P), np.float32)
    for s in (1, -1):
        on = np.maximum(on, sst(0.17, 0.21, x * s) * (z > 0.95))
    st = sst(0.09, 0.02, q) * (1 - on * 0.0)
    p.mul(st, 0.62)
    p.h -= st * 0.0005
    p.h += st * dashes(P, 0.0045) * 0.00025
    col = z > 1.44
    p.h += col * 0.0005 * np.sin(TAU * horiz(P, N) / 0.004)
    p.mul(col, (0.75, 0.62, 0.48))
    _coat_common(p, buttons=False, front_edge=False, hem=0.73, vent=False, zip_=True)
    for bz in (1.32, 1.2, 1.08, 0.96, 0.84):
        p.button((0.0, -0.14, bz), r=0.005, col=0.6, holes=False)
    return p


def paint_parka(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    x, y, z = p.x, p.y, p.z
    fur = K == "fur"
    p.noise(0.035, 25, 0.03, 0.00005, 8)
    tw = np.sin(TAU * (z + horiz(P, N)) / 0.003)
    p.h += (~fur) * 0.0001 * tw
    _coat_common(p, buttons=False, front_edge=False, hem=0.70, vent=False, zip_=True)
    p.seam(z - 0.98, (np.abs(y) > 0.0) * (z < 1.0) * (z > 0.96), w=0.001, dark=0.2, stitch=(0.006, -0.006))
    for s in (1, -1):
        d = rect2(x - 0.11 * s, z - 0.935, 0.065, 0.022, 0.006)
        p.seam(d, (y < -0.06) * (d < 0.004), w=0.0012, dark=0.35)
    # fur: cream with darker tips and strand streaks
    ps = vnoise(P, (700, 700, 700), 9)
    fc = np.stack([0.62 + 0.15 * ps, 0.56 + 0.13 * ps, 0.46 + 0.1 * ps], 1) * (0.75 + 0.25 * fbm(P, 60, 2, 10))[:, None]
    p.col = np.where(fur[:, None], fc, p.col)
    p.h += fur * 0.0008 * (ps - 0.5)
    return p


def paint_wool_coat(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    x, y, z = p.x, p.y, p.z
    tweed = ctx.part == "tweed_coat"
    if tweed:
        a = horiz(P, N)
        colw = 0.008
        c = np.floor(a / colw)
        sgn = np.where(c % 2 == 0, 1.0, -1.0)
        hb = np.sin(TAU * (z + sgn * (a - c * colw)) / 0.004)
        p.h += 0.00022 * hb
        p.mul(0.5 + 0.5 * hb, 0.9)
        fl = vnoise(P, 600, 11)
        p.mul(sst(0.82, 0.9, fl), (1.25, 1.05, 0.8))
        p.mul(sst(0.18, 0.1, fl), (0.75, 0.8, 0.85))
        p.noise(0.07, 18, 0.05, 0.00008, 12)
    else:
        p.noise(0.04, 30, 0.04, 0.00007, 13)
        p.h += 0.00008 * np.sin(TAU * (z + horiz(P, N)) / 0.0025)
    hem = {"long_coat": 0.5, "tweed_coat": 0.52, "office_coat": 0.56}[ctx.part]
    _coat_common(p, buttons=True, front_edge=True, hem=hem, vent=True)
    for s in (1, -1):
        sp = PT.arm_param(x, y, z, s)
        for k in range(3):
            c = C.SH + (C.WR - C.SH) * (0.93 - 0.025 * k)
            p.button((c.x * s + 0.02 * s, c.y - 0.03, c.z), r=0.0055, col=0.25)
    return p


def _leg_frame(p):
    s = np.where(p.x >= 0, 1.0, -1.0)
    xs = p.x * s
    ang = np.arctan2(p.y - 0.004, xs - 0.097)   # 0 = outer side, -pi/2 = front, +pi/2 = back
    return s, xs, ang


def _bottom_common(p, waist=True, flyz=None, loops=True, hem=0.11):
    x, y, z = p.x, p.y, p.z
    s, xs, ang = _leg_frame(p)
    legs = z < 0.86
    p.seam(0.06 * ang, (z < 1.0) * (np.abs(ang) < 0.5), w=0.0011, dark=0.2, stitch=(0.005,))
    p.seam(0.06 * (np.pi - np.abs(ang)), legs * (np.abs(ang) > 2.5), w=0.0011, dark=0.2, stitch=(0.005,))
    if waist:
        p.seam(z - 0.995, 1.0, w=0.0012, dark=0.25, stitch=(0.004, 0.027))
    if hem:
        p.seam(z - hem - 0.016, legs, w=0.0007, dark=0.1, stitch=(0.0, 0.005))
    if loops:
        for lx, ly in ((0.07, -1), (0.15, -1), (0.06, 1), (0.0, 1)):
            for ss in ((1, -1) if lx > 0 else (1,)):
                m = (np.abs(x - lx * ss) < 0.0065) * (z > 0.985) * (z < 1.035) * ((y * ly) > 0.03)
                p.h += m * 0.001
                p.seam(np.abs(x - lx * ss) - 0.0065, (z > 0.985) * (z < 1.035) * ((y * ly) > 0.03), w=0.0007, dark=0.3)
    if flyz:
        fr = y < -0.05
        d = np.where(z > 0.9, np.abs(x - 0.032), np.abs(np.sqrt(x ** 2 + (z - 0.9) ** 2) - 0.032))
        p.seam(d, fr * (x > -0.002) * (z < 0.99) * (z > 0.86), w=0.0009, dark=0.15, stitch=(0.0,))
        p.seam(x, fr * (z < 0.99) * (z > 0.87), w=0.0011, dark=0.3)
    return s, xs, ang


def paint_jeans(P, N, K, ctx):
    p = Paint(P, N, 0.8)
    x, y, z = p.x, p.y, p.z
    slub = vnoise(P, (160, 160, 22), 21)
    p.col *= (0.88 + 0.24 * slub)[:, None]
    tw = np.sin(TAU * (z + 0.7 * horiz(P, N)) / 0.0032)
    p.h += 0.00012 * tw
    p.col *= (1 + 0.04 * tw)[:, None]
    p.noise(0.05, 18, 0.04, 0.00005, 22)
    s, xs, ang = _bottom_common(p, flyz=True)
    fr = y < -0.03
    # wear: lighter fronts of the thighs and knees, whiskers at the hip crease, dark back of the knee
    fade = fr * sst(0.4, 0.0, np.abs(ang + np.pi / 2)) * (gauss(z - 0.7, 0.13) + 0.6 * gauss(z - 0.5, 0.05))
    p.col *= (1 + 0.22 * fade * (0.7 + 0.6 * fbm(P, 15, 2, 23)))[:, None]
    for k in range(5):
        zz = 0.905 - k * 0.011
        wl = gauss(z - zz - (xs - 0.05) * 0.25, 0.0022) * fr * (xs > 0.02) * (xs < 0.12)
        p.col *= (1 + 0.18 * wl)[:, None]
    p.mul((y > 0.02) * gauss(z - 0.52, 0.04) * 0.6, 0.85)
    # front pockets, coin pocket, back pockets, rivets, button
    e = np.sqrt(((xs - 0.158) / 0.066) ** 2 + ((z - 1.0) / 0.075) ** 2) - 1
    pk = fr * (xs < 0.158) * (z < 1.0)
    p.seam(e * 0.07, pk, w=0.0013, depth=0.001, dark=0.35, stitch=(0.005,))
    for ss in (1, -1):
        d = rect2(x - 0.075 * ss, z - 0.905, 0.065, 0.07, 0.003)
        bk = (y > 0.03)
        p.seam(d, bk * (d < 0.004) * (z < 0.985), w=0.0011, dark=0.3, stitch=(-0.004, -0.009))
        arc = np.abs(z - 0.92 - 0.02 * np.cos((x - 0.075 * ss) / 0.06 * np.pi))
        p.seam(arc, bk * (d < -0.01), w=0.0006, dark=0.0, stitch=(0.0,))
        p.button((0.092 * ss, -0.13, 0.985), r=0.003, col=0.7, holes=False)
    p.button((0.0, -0.14, 1.012), r=0.0075, col=0.55, holes=False)
    return p


def paint_work_trousers(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    x, y, z = p.x, p.y, p.z
    cw = np.sin(TAU * horiz(P, N) / 0.0026) * np.sin(TAU * z / 0.0026)
    p.h += 0.00012 * cw
    p.noise(0.06, 15, 0.04, 0.00005, 31)
    s, xs, ang = _bottom_common(p, flyz=True)
    fr = (np.abs(ang + np.pi / 2) < 0.9)
    pad = fr * (np.abs(z - 0.51) < 0.085)
    p.mul(pad, 0.88)
    d = rect2(0.06 * (ang + np.pi / 2), z - 0.51, 0.05, 0.085, 0.006)
    p.seam(d, (d < 0.004) * (np.abs(ang + np.pi / 2) < 1.2), w=0.001, dark=0.25, stitch=(-0.004,))
    side = xs > 0.14
    d = rect2(y - 0.0, z - 0.66, 0.055, 0.07, 0.008)
    p.seam(d, side * (d < 0.004), w=0.0012, dark=0.3, stitch=(-0.005,))
    p.seam(z - 0.715, side * (np.abs(y) < 0.055), w=0.0015, depth=0.001, dark=0.35)
    dirt = sst(0.5, 0.75, fbm(P, 6, 3, 32)) * (0.4 + 0.6 * sst(0.7, 0.15, z))
    p.mul(dirt * 0.7, (0.8, 0.74, 0.62))
    p.mul(pad * sst(0.4, 0.7, fbm(P, 12, 2, 33)) * 0.6, (0.82, 0.78, 0.68))
    return p


def paint_tracksuit_bottoms(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    p.noise(0.03, 25, 0.03, 0.00005, 41)
    x, y, z = p.x, p.y, p.z
    s, xs, ang = _bottom_common(p, flyz=False, loops=False, hem=None)
    cuff = sst(0.165, 0.155, z)
    p.h += cuff * 0.0004 * np.sin(TAU * horiz(P, N) / 0.004)
    p.seam(z - 0.16, 1.0, w=0.0012, dark=0.2)
    wb = sst(0.975, 0.985, z)
    p.h += wb * 0.0004 * np.sin(TAU * horiz(P, N) / 0.004)
    for ss in (1, -1):
        dc = np.abs(x - 0.012 * ss)
        m = (z > 0.93) * (z < 0.985) * (y < -0.1)
        p.mul(sst(0.0022, 0.0015, dc) * m, 0.6)
    return p


def paint_office_trousers(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    p.noise(0.03, 30, 0.025, 0.00004, 51)
    x, y, z = p.x, p.y, p.z
    s, xs, ang = _bottom_common(p, flyz=True, hem=0.075)
    for a0 in (-np.pi / 2, np.pi / 2):
        d = 0.06 * np.angle(np.exp(1j * (ang - a0)))
        m = (z < 0.82) * (z > 0.08)
        p.h += m * 0.0009 * gauss(d, 0.0035)
        p.col *= (1 + 0.06 * m * gauss(d, 0.002))[:, None]
    return p


def paint_leggings(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    p.noise(0.02, 30, 0.02, 0.00003, 61)
    _bottom_common(p, waist=True, flyz=False, loops=False, hem=None)
    return p


def _foot(p):
    s = np.where(p.x >= 0, 1.0, -1.0)
    xs = p.x * s - 0.10
    return s, xs


def _laces(p, xs, y0, y1, zmin, col=0.95, w=0.017):
    y = p.y
    reg = (np.abs(xs) < w) * (y > y0) * (y < y1) * (p.z > zmin) * (p.N[:, 2] > 0.25)
    per = 0.016
    l1 = np.abs(((y + 0.75 * xs) / per) % 1 - 0.5)
    l2 = np.abs(((y - 0.75 * xs) / per) % 1 - 0.5)
    lace = np.maximum(sst(0.14, 0.08, l1), sst(0.14, 0.08, l2)) * reg
    p.mix(lace, np.array((col, col, col)))
    p.h += lace * 0.0012
    p.mul(reg * (1 - lace) * 0.6, 0.55)
    for side in (1, -1):
        ey = np.abs(((y - y0) / per) % 1 - 0.5) * per
        e = gauss(np.sqrt((xs - side * (w + 0.002)) ** 2 + ey ** 2), 0.0016) * (y > y0) * (y < y1) * (p.z > zmin)
        p.mul(e, 0.35)
    return reg


def paint_trainers(P, N, K, ctx):
    p = Paint(P, N, 0.92)
    x, y, z = p.x, p.y, p.z
    sole = K == "sole"
    up = ~sole
    s, xs = _foot(p)
    p.h += up * 0.00008 * (vnoise(P, 900, 71) - 0.5)
    p.noise(0.02, 25, 0.02, 0.0, 72)
    _laces(p, xs, -0.155, -0.035, 0.07)
    toe = y - (-0.13 - 0.025 * np.cos(np.clip(xs / 0.05, -1, 1) * np.pi / 2))
    p.seam(toe, up * (z > 0.02), w=0.0009, dark=0.18, stitch=(0.004,))
    perf = (y < -0.16) * (z > 0.045) * up
    dots = gauss(np.abs((xs / 0.006) % 1 - 0.5) * 0.006, 0.0007) * gauss(np.abs((y / 0.006) % 1 - 0.5) * 0.006, 0.0007)
    p.mul(perf * dots, 0.5)
    q = z - (0.045 + 0.3 * (y + 0.07))
    p.seam(q, up * (y > -0.09) * (z > 0.035), w=0.0009, dark=0.15, stitch=(-0.004,))
    p.mul(up * (y > 0.04) * (z > 0.065), 0.8)
    p.seam(y - 0.04, up * (z > 0.06), w=0.0009, dark=0.15)
    p.mul(up * sst(0.095, 0.105, z), 0.85)
    # sole: off-white rubber, sidewall grooves, grey tread underneath
    sc = np.stack([np.full(len(P), 0.84), np.full(len(P), 0.83), np.full(len(P), 0.79)], 1)
    sc *= (1 - 0.35 * sst(-0.3, -0.7, N[:, 2]))[:, None]
    p.col = np.where(sole[:, None], sc * (0.94 + 0.06 * fbm(P, 40, 2, 73))[:, None], p.col)
    for zz in (0.012, 0.021):
        p.seam(z - zz, sole * (N[:, 2] > -0.3), w=0.0006, depth=0.0003, dark=0.2)
    tread = (N[:, 2] < -0.6) * sole
    p.h += tread * 0.0006 * np.sign(np.sin(TAU * xs / 0.008) * np.sin(TAU * y / 0.008))
    p.mul(tread * sst(0.4, 0.7, fbm(P, 30, 2, 74)), 0.7)
    return p


def paint_boots(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    x, y, z = p.x, p.y, p.z
    sole = K == "sole_dark"
    up = ~sole
    s, xs = _foot(p)
    tall = ctx.part == "boots_tall"
    if tall:
        p.noise(0.07, 20, 0.06, 0.00004, 81)
        p.seam(xs, up * (y > 0.03) * (z > 0.05), w=0.0008, dark=0.2, stitch=(0.003, -0.003))
        zp = up * (np.abs(y + 0.0) < 0.004) * (xs < -0.03) * (z > 0.07) * (z < 0.31)
        p.mul(zp, 0.55)
        p.h += zp * 0.0004 * np.sin(TAU * z / 0.0028)
    else:
        grain = vnoise(P, 700, 82)
        p.h += up * 0.00015 * (grain - 0.5)
        p.noise(0.05, 25, 0.03, 0.0, 83)
        p.mul(up * sst(0.5, 0.75, fbm(P, 30, 2, 84)) * 0.5, 1.15)
        _laces(p, xs, -0.12, 0.0, 0.08, col=0.3, w=0.016)
        p.seam(z - 0.042, up, w=0.0007, dark=0.2, stitch=(0.004,))
        p.seam(np.abs(xs) - 0.0, up * (y > 0.035) * (z > 0.06), w=0.0008, dark=0.2)
        p.mul(up * sst(0.155, 0.16, z), 0.75)
    sc = np.full((len(P), 3), 0.055, np.float32) * np.array((1.0, 0.95, 0.9))
    lug = (N[:, 2] < -0.5)
    sc *= (1 + 0.4 * (fbm(P, 40, 2, 85) - 0.5))[:, None]
    p.col = np.where(sole[:, None], sc, p.col)
    p.h += sole * lug * 0.001 * np.sign(np.sin(TAU * (y + 0.5 * xs) / 0.014))
    p.h += sole * (~lug) * 0.0003 * np.sin(TAU * z / 0.004)
    return p


def paint_shoes(P, N, K, ctx):
    p = Paint(P, N, 0.88)
    x, y, z = p.x, p.y, p.z
    sole = K == "sole_dark"
    up = ~sole
    s, xs = _foot(p)
    p.noise(0.03, 30, 0.015, 0.00003, 91)
    p.mul(up * sst(0.55, 0.8, fbm(P, 25, 2, 92)), 1.15)
    _laces(p, xs, -0.1, -0.03, 0.055, col=0.25, w=0.012)
    toe = y - (-0.14 - 0.02 * np.cos(np.clip(xs / 0.05, -1, 1) * np.pi / 2))
    p.seam(toe, up, w=0.0008, dark=0.2, stitch=(0.003,))
    p.seam(z - 0.028, up, w=0.0006, dark=0.25, stitch=(0.003,))
    sc = np.full((len(P), 3), 0.06, np.float32)
    p.col = np.where(sole[:, None], sc, p.col)
    return p


def _rib_head(p, period=0.006):
    a = np.arctan2(p.x, -p.y) * 0.09
    return np.sin(TAU * a / period)


def paint_beanie(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    rib = _rib_head(p)
    p.h += 0.0006 * rib
    p.mul(0.5 - 0.5 * rib, 0.85)
    p.h += 0.00015 * np.sin(TAU * p.z / 0.004)
    p.noise(0.04, 30, 0.05, 0.00006, 101)
    rim = -PT.scalp(p.x, p.y, p.z, 1.708, 1.625, 0.0)
    p.seam(rim - 0.045, 1.0, w=0.002, depth=0.0015, dark=0.3)
    return p


def paint_flat_cap(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    a = horiz(P, N)
    c = np.floor(a / 0.008)
    sgn = np.where(c % 2 == 0, 1.0, -1.0)
    hb = np.sin(TAU * (p.y + sgn * (a - c * 0.008)) / 0.004)
    p.h += 0.0002 * hb
    p.mul(0.5 + 0.5 * hb, 0.9)
    p.noise(0.06, 25, 0.05, 0.00006, 111)
    p.seam(p.x, (p.z > 1.75), w=0.001, dark=0.2, stitch=(0.004, -0.004))
    brim = (p.y < -0.09) * (p.z < 1.745)
    for k in range(4):
        p.seam(p.y + 0.1 + k * 0.006, brim, w=0.0005, dark=0.0, stitch=(0.0,))
    p.button((0.0, -0.018, 1.799), r=0.006, col=0.7, holes=False)
    return p


def paint_scarf(P, N, K, ctx):
    p = Paint(P, N, 0.88)
    a = horiz(P, N)
    rib = np.sin(TAU * a / 0.005)
    p.h += 0.0005 * rib
    chk = (np.sin(TAU * p.x / 0.045) > 0.55).astype(np.float32) + (np.sin(TAU * p.z / 0.045) > 0.55).astype(np.float32)
    p.mul(np.clip(chk, 0, 1) * 0.8, 0.78)
    p.mul((chk > 1.5) * 0.7, 0.8)
    p.noise(0.05, 30, 0.05, 0.00008, 121)
    fr = sst(1.19, 1.175, p.z)
    p.h += fr * 0.0008 * np.sin(TAU * a / 0.004)
    p.mul(fr * sst(0.5, 0.2, vnoise(P, (400, 400, 30), 122)), 0.5)
    return p


def hand_local(P, hs):
    """(side, finger-box local coords (M, 3), palm local coords (M, 3)) for the hand on each texel's side."""
    s = np.where(P[:, 0] >= 0, 1.0, -1.0)
    Pl = P * np.stack([s, np.ones_like(s), np.ones_like(s)], 1)
    a, n, t = C.hand_frame(1)
    R = Matrix((t, a, n)).transposed()
    rot = Matrix.Rotation(math.radians(18), 3, t)
    fr = rot @ R
    fa = rot @ a
    fc = C.WR + a * 0.09 * hs + fa * 0.04 * hs + n * 0.004
    pc = C.WR + a * 0.045 * hs
    Lf = (Pl - np.array(fc)) @ np.array(fr)
    Lp = (Pl - np.array(pc)) @ np.array(R)
    return s, Lf, Lp


def _fingers(p, hs, nails=True):
    s, Lf, Lp = hand_local(p.P, hs)
    lx, ly, lz = Lf[:, 0], Lf[:, 1], Lf[:, 2]
    box = (np.abs(lx) < 0.045 * hs) * (np.abs(ly) < 0.055 * hs) * (np.abs(lz) < 0.025) * (p.z < 1.2)
    fing = box * sst(-0.03 * hs, -0.015 * hs, ly)
    g = np.zeros(len(p.P), np.float32)
    for b in (-0.018, 0.0, 0.018):
        g = np.maximum(g, gauss(lx - b * hs, 0.0011))
    p.h -= 0.0016 * g * fing
    p.mul(g * fing, 0.72)
    back = lz < -0.002
    for j in (-0.012, 0.012):
        cr = gauss(ly - j * hs, 0.0012) * fing * back * (1 - g)
        p.mul(cr * 0.6, 0.85)
        p.h -= cr * 0.0002
    pcr = gauss(ly + 0.006 * hs, 0.001) * fing * (lz > 0.002)
    p.mul(pcr, 0.8)
    if nails:
        for cx in (-0.027, -0.009, 0.009, 0.027):
            dx = np.abs(lx - cx * hs)
            nl = sst(0.0068, 0.0055, dx) * sst(0.025, 0.028, ly / hs) * sst(0.0465, 0.043, ly / hs) * (lz < -0.003) * box
            p.mix(nl, np.array((0.98, 0.9, 0.88)))
            p.h += nl * 0.0003
            p.mul(nl * sst(0.0045, 0.0068, dx), 0.85)
            tip = nl * sst(0.0425, 0.0445, ly / hs)
            p.mix(tip, np.array((1.0, 0.97, 0.94)))
    lpx, lpy, lpz = Lp[:, 0], Lp[:, 1], Lp[:, 2]
    palm = (np.abs(lpx) < 0.045) * (np.abs(lpy) < 0.05) * (lpz > 0.004) * (p.z < 1.2)
    for c0, sl in ((0.01, 0.3), (-0.008, -0.25), (0.022, 0.0)):
        ln = gauss(lpy - c0 - sl * lpx, 0.0012) * palm
        p.mul(ln, 0.82)
        p.h -= ln * 0.0003
    return box


def paint_gloves(P, N, K, ctx):
    p = Paint(P, N, 0.86)
    p.noise(0.05, 30, 0.04, 0.0001, 131)
    _fingers(p, 1.0, nails=False)
    s, Lf, Lp = hand_local(P, 1.0)
    cuff = sst(-0.025, -0.035, Lp[:, 1])
    p.h += cuff * 0.0004 * np.sin(TAU * Lp[:, 0] / 0.004)
    p.mul(cuff, 0.85)
    p.seam(Lp[:, 1] + 0.03, 1.0, w=0.001, dark=0.25)
    kn = (Lf[:, 2] < -0.003) * gauss(Lf[:, 1] + 0.035, 0.01) * (np.abs(Lf[:, 0]) < 0.04)
    p.mul(kn, 0.8)
    return p


def eye_centre(side, sex):
    return np.array((C.EYE_L[0] * side * (0.95 if sex == "F" else 1.0), C.EYE_L[1] + 0.0015, C.EYE_L[2]))


def paint_skin(P, N, K, ctx):
    p = Paint(P, N, 0.88)
    x, y, z = p.x, p.y, p.z
    fs, F = ctx.fs, ctx.sex == "F"
    eye = K == "eye_white"
    sk = ~eye
    m0 = fbm(P, 45, 3, 141) - 0.5
    p.col *= (1 + 0.09 * m0)[:, None]
    p.mul(sst(0.5, 0.75, fbm(P, 28, 2, 142)) * 0.5, (1.0, 0.9, 0.9))
    pores = vnoise(P, 1500, 143) - 0.5
    p.h += sk * 0.00006 * pores
    p.col *= (1 + 0.03 * pores)[:, None]
    head = sk * (z > 1.48)
    ax = np.abs(x)
    red = np.zeros(len(P), np.float32)
    red += 0.8 * gauss(np.sqrt((ax - 0.048 * fs) ** 2 + (y + 0.068) ** 2 + (z - 1.633) ** 2), 0.019)
    red += 0.45 * gauss(np.sqrt((ax - 0.077 * fs) ** 2 + (y - 0.012) ** 2 + (z - 1.66) ** 2), 0.02)
    red += 0.6 * gauss(dist(P, (0, -0.105, 1.623)), 0.012)
    red += 0.3 * gauss(dist(P, (0, -0.07, 1.563)), 0.015)
    red += 0.25 * gauss(z - 1.71, 0.03) * (y < -0.05)
    p.mul(np.clip(red, 0, 1) * head * (0.55 if F else 0.45), (1.0, 0.8, 0.8))
    # lips
    lp = [q for q in ctx.prims if q.tag == "lips"]
    dl = np.min(np.stack([q.d(x, y, z) for q in lp]), axis=0)
    lips = sst(0.003, 0.0008, dl) * (y < -0.075) * head
    p.mul(lips, (0.9, 0.7, 0.72) if F else (0.93, 0.78, 0.78))
    ml = gauss(z - 1.5905, 0.0008) * (ax < 0.0185) * (y < -0.084)
    p.mul(ml * head, 0.3)
    for sd in (1, -1):
        p.mul(gauss(dist(P, (0.0195 * sd, -0.0845, 1.5905)), 0.0018) * head, 0.6)
    # nostrils
    for sd in (1, -1):
        p.mul(gauss(dist(P, (0.0085 * sd * fs, -0.1005, 1.6125)), 0.0035) * head, 0.35)
    # brows (texture, not geometry), lash lines, lid creases, inner corners, under-eye
    for sd in (1, -1):
        ex = 0.032 * fs * sd
        t = (ax * (x * sd > 0) - 0.012 * fs) / (0.05 * fs)
        arch = 0.0105 if F else 0.0085
        zc = 1.6845 + arch * np.sin(np.clip(t, 0, 1) * np.pi * 0.8) + (0.001 if F else 0.0)
        th = (0.0024 if F else 0.0044) * (1 - np.clip(t, 0, 1)) + (0.0012 if F else 0.0016)
        band = sst(th, th * 0.55, np.abs(z - zc)) * sst(-0.06, 0.04, t) * sst(1.05, 0.95, t) * (y < -0.055) * (x * sd > 0)
        hairs = vnoise(np.stack([x * 1.0, y, z + (x * sd) * (0.6 - t * 0.9)], 1), (130, 130, 2200), 150 + sd)
        bm = np.clip(band * (0.7 + 0.5 * hairs), 0, 1) * (0.6 if F else 1.0)
        p.mul(bm * head, (0.1, 0.085, 0.075))
        p.h += bm * 0.00012
        dx = (x - ex) / 0.0138
        cz = 1.662
        dz = np.where(z > cz, (z - cz) / 0.0046, (z - cz) / 0.0047)
        e = np.sqrt(dx ** 2 + dz ** 2)
        near = (y < -0.066) * (x * sd > 0) * head
        up_l = gauss(e - 1.08, 0.13) * (z > cz - 0.0005) * near
        p.mul(up_l * (1.0 + 0.3 * sst(0.3, 1.0, dx * sd)), (0.25, 0.21, 0.2))
        lo_l = gauss(e - 1.1, 0.1) * (z < cz) * near
        p.mul(lo_l * 0.45, (0.55, 0.47, 0.45))
        cre = gauss(np.sqrt((dx * 0.95) ** 2 + ((z - cz - 0.0015) / 0.0085) ** 2) - 1.0, 0.07) * (z > cz + 0.002) * near
        p.mul(cre * 0.7, (0.82, 0.76, 0.75))
        p.h -= cre * 0.0002
        car = gauss(dist(P, (ex - 0.0128 * sd, -0.072, cz)), 0.0022) * near
        p.mul(car, (1.0, 0.65, 0.65))
        bag = gauss(np.sqrt(((x - ex) / 1.4) ** 2 + (z - (cz - 0.0105)) ** 2), 0.0055) * near
        p.mul(bag * 0.55, (0.9, 0.84, 0.88))
    # male stubble shadow on jaw, chin and upper lip
    if not F and ctx.stubble > 0:
        jaw = sst(1.625, 1.6, z) * sst(1.535, 1.555, z) * (y < 0.025) * head
        lipz = sst(1.612, 1.606, z) * (z > 1.598) * (ax < 0.026) * (y < -0.08)
        st = np.clip(jaw + lipz, 0, 1) * (1 - lips) * (1 - gauss(dist(P, (0, -0.1, 1.622)), 0.012))
        sp = vnoise(P, 2200, 151)
        p.mul(st * ctx.stubble * (0.5 + 0.5 * sp), (0.8, 0.8, 0.84))
    # ears: inner darker
    ear = gauss(np.sqrt((ax - 0.083 * fs) ** 2 + (y - 0.01) ** 2 + (z - 1.66) ** 2), 0.012) * head
    p.mul(ear * 0.5, (0.85, 0.75, 0.72))
    # hands: finger separations, nails, knuckle and palm creases
    _fingers(p, ctx.hs)
    # eyes: sclera, iris, pupil, limbal ring, catch-light
    if eye.any():
        sd = np.where(x >= 0, 1, -1)
        cen = np.stack([eye_centre(1, ctx.sex), eye_centre(-1, ctx.sex)])[(sd < 0).astype(int)]
        v = P - cen
        v /= np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-9)
        th = np.degrees(np.arccos(np.clip(-v[:, 1], -1, 1)))
        ph = np.arctan2(v[:, 2], v[:, 0] * sd)
        scl = np.stack([np.full(len(P), 0.74), np.full(len(P), 0.7), np.full(len(P), 0.66)], 1)
        scl = scl * (1 - 0.25 * sst(45, 80, th))[:, None] + np.array((0.08, 0.0, 0.0)) * sst(55, 85, th)[:, None]
        ir_c = np.asarray(ctx.iris, np.float32)
        strk = vnoise(np.stack([np.cos(ph) * 3, np.sin(ph) * 3, th * 0.02], 1), (6, 6, 2), 152)
        ir = ir_c[None, :] * (0.6 + 0.8 * strk[:, None]) * (1 + 0.6 * gauss(th - 15, 4))[:, None]
        ir *= (1 - 0.6 * sst(26, 31, th))[:, None]
        col = np.where((th < 31.5)[:, None], ir, scl)
        col = np.where((th < 11.5)[:, None], np.array((0.01, 0.01, 0.012)), col)
        hl = np.array((-0.3, -1.0, 0.45))
        hl = hl / np.linalg.norm(hl)
        ang = np.degrees(np.arccos(np.clip(v @ hl, -1, 1)))
        col = col * (1 - gauss(ang, 3.2)[:, None] * 0.0) + np.array((0.85, 0.85, 0.85)) * gauss(ang, 2.4)[:, None] * 0.9
        p.col = np.where(eye[:, None], col, p.col)
        p.h += eye * (-0.0004 * sst(30, 5, th))
    return p


# ---------------------------------------------------------------------------------------------- hair

def _strands(P, centre, k_th=220.0, k_ph=7.0, seed=0):
    v = P - np.asarray(centre)
    th = np.arctan2(v[:, 0], -v[:, 1])
    ph = np.arctan2(np.sqrt(v[:, 0] ** 2 + v[:, 1] ** 2), v[:, 2])
    Q = np.stack([np.cos(th) * k_th / TAU * 6.3, np.sin(th) * k_th / TAU * 6.3, ph * k_ph], 1)
    a = vnoise(Q, 1.0, seed)
    b = vnoise(Q * np.array([0.25, 0.25, 1.0]), 1.0, seed + 1)
    return a, b, th, ph


def paint_hair(P, N, K, ctx):
    p = Paint(P, N, 0.8)
    c = ctx.flow_centre
    a, b, th, ph = _strands(P, c, 260, 6, 161)
    st = 0.55 + 0.45 * a
    p.col = np.repeat((st * (0.85 + 0.3 * (b - 0.5)))[:, None], 3, axis=1).astype(np.float32)
    p.h += 0.00025 * (a - 0.5)
    if ctx.part == "braids":
        rows = np.sin(th * 26)
        p.h += 0.0012 * np.abs(rows)
        p.mul(sst(0.3, 0.05, np.abs(rows)), 0.45)
        tube = (P[:, 2] < 1.68) * (P[:, 1] > 0.09)
        ch = np.maximum(np.sin(TAU * (P[:, 2] + P[:, 0] * 1.5) / 0.012), np.sin(TAU * (P[:, 2] - P[:, 0] * 1.5) / 0.012))
        p.h += tube * 0.0008 * ch
        p.mul(tube * sst(0.2, -0.6, ch), 0.55)
    # ragged alpha along the open edges of the cap (hairline, nape, ends of the long hair)
    kd = ctx.edge_kd
    d = np.array([kd.find(Vector(q))[2] for q in P], np.float32) if kd is not None else np.full(len(P), 1.0, np.float32)
    rag = ctx.rag * (0.35 + 0.65 * a)
    p.alpha = sst(0.0, 0.004, d - rag)
    p.col *= (0.8 + 0.2 * sst(0.0, 0.01, d))[:, None]
    return p


def card_atlas(W, H, rng):
    """Strand clumps for hair cards: (H, W) alpha, brightness, height for one card column set (4 variants)."""
    A = np.zeros((H, W), np.float32)
    Lm = np.zeros((H, W), np.float32)
    Hh = np.zeros((H, W), np.float32)
    cw = W // 4
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    for c in range(4):
        x0 = c * cw
        sub = slice(x0, x0 + cw)
        X = xx[:, sub] - x0
        V = yy[:, sub] / H
        acc = np.zeros_like(X)
        lum = np.zeros_like(X)
        hh = np.zeros_like(X)
        ns = 150
        for i in range(ns):
            u0 = rng.uniform(0.08, 0.92) * cw
            lf = rng.uniform(0.55, 1.0)
            wv = rng.uniform(0.5, 2.0)
            ph = rng.uniform(0, TAU)
            w = rng.uniform(1.0, 2.4) * cw / 128
            taper = 1 - 0.85 * np.clip(V / lf, 0, 1) ** 2
            cx = u0 + wv * np.sin(V * 9 + ph) * cw / 128 + (V ** 2) * rng.uniform(-6, 6) * cw / 128
            dd = np.abs(X - cx)
            a = np.clip(1 - dd / (w * (0.5 + 0.5 * taper)), 0, 1) * (V < lf) * (0.6 + 0.4 * taper)
            br = rng.uniform(0.55, 1.0)
            lum = np.maximum(lum, a * br)
            acc = 1 - (1 - acc) * (1 - a * 0.9)
            hh = np.maximum(hh, a)
        edge = np.clip(np.minimum(X, cw - X) / (cw * 0.08), 0, 1)
        A[:, sub] = acc * edge
        Lm[:, sub] = np.where(acc > 0.02, lum / np.maximum(acc, 0.3), 0.6) * (0.65 + 0.35 * np.clip(V * 3, 0, 1))
        Hh[:, sub] = hh
    return A, Lm, Hh


def make_cards(cap, spec, prims, rng, name):
    """Hair cards over the cap: strips that start under the cap and follow the head (or fall with gravity),
    UVs in the right half of the hair atlas (4 strand variants). Returns a mesh object."""
    me = cap.data
    cen = C.face_centers(cap)
    area = np.empty(len(me.polygons), np.float32)
    me.polygons.foreach_get("area", area)
    fn = np.empty(len(me.polygons) * 3, np.float32)
    me.polygons.foreach_get("normal", fn)
    fn = fn.reshape(-1, 3)
    ok = (cen[:, 2] > spec.get("zmin", 0.0)) & (fn[:, 2] > spec.get("nzmin", -1.0))
    if "ymax" in spec:
        ok &= cen[:, 1] < spec["ymax"]
    if "ymin" in spec:
        ok &= cen[:, 1] > spec["ymin"]
    pr = area * ok
    pr = pr / pr.sum()
    n = spec["n"]
    fi = rng.choice(len(cen), n, p=pr)
    roots = cen[fi] - fn[fi] * 0.002
    sdf = lambda Q: C.prims_points(prims, Q)

    def grad(Q):
        e = 0.002
        g = np.stack([sdf(Q + np.array(v) * e) - sdf(Q - np.array(v) * e) for v in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], 1)
        return g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)

    c = np.asarray(spec["centre"], np.float64)
    if spec.get("toward"):
        d = c - roots
    elif spec.get("part"):
        d = roots - np.stack([np.zeros(n), roots[:, 1], np.full(n, 1.80)], 1)
        d[:, 1] += 0.02
        d[:, 2] -= 0.04
    else:
        d = roots - c + np.asarray(spec.get("bias", (0, 0, 0)))
    if spec.get("quiff"):
        fr = (roots[:, 1] < -0.04) & (roots[:, 2] > 1.72)
        d[fr] += np.array((0, -0.3, 0.9)) * spec["quiff"]
    d += rng.normal(0, 0.08, d.shape)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    L = rng.uniform(*spec["length"], n)
    segs = spec["segs"]
    pts = [roots.copy()]
    p = roots.copy()
    off0 = spec.get("off", 0.002)
    for k in range(1, segs + 1):
        nrm = grad(p)
        dd = d - nrm * np.sum(d * nrm, axis=1, keepdims=True) * spec.get("stick", 0.8)
        dd += np.array((0, 0, -1.0)) * spec.get("gravity", 0.0) * (k / segs)
        dd /= np.maximum(np.linalg.norm(dd, axis=1, keepdims=True), 1e-9)
        d = dd
        p = p + d * (L / segs)[:, None]
        sv = sdf(p)
        off = off0 + spec["lift"] * (k / segs)
        push = np.maximum(off - sv, 0)
        p = p + grad(p) * push[:, None]
        pts.append(p.copy())
    pts = np.stack(pts, 1)   # (n, segs+1, 3)
    verts, faces, uvs = [], [], []
    col = rng.integers(0, 4, n)
    tw = rng.uniform(-0.2, 0.2, n)
    for i in range(n):
        base = len(verts)
        for k in range(segs + 1):
            q = pts[i, k]
            t = k / segs
            dirv = pts[i, min(k + 1, segs)] - pts[i, max(k - 1, 0)]
            dirv /= max(np.linalg.norm(dirv), 1e-9)
            nn = grad(q[None, :])[0]
            wv = np.cross(nn, dirv)
            wv /= max(np.linalg.norm(wv), 1e-9)
            wv = wv * math.cos(tw[i]) + nn * math.sin(tw[i])
            hw = spec["width"] * 0.5 * (1 - 0.45 * t)
            verts.append(q - wv * hw)
            verts.append(q + wv * hw)
            u0 = 0.5 + (col[i] + 0.03) * 0.125
            u1 = 0.5 + (col[i] + 0.97) * 0.125
            v = 0.005 + 0.99 * t
            uvs.append((u0, v))
            uvs.append((u1, v))
        for k in range(segs):
            a = base + 2 * k
            faces.append((a, a + 1, a + 3, a + 2))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    mesh.update()
    uvl = mesh.uv_layers.new(name=cap.data.uv_layers.active.name)
    loop_uv = np.zeros((len(mesh.loops), 2), np.float32)
    lv = np.empty(len(mesh.loops), np.int32)
    mesh.loops.foreach_get("vertex_index", lv)
    loop_uv[:] = np.array(uvs, np.float32)[lv]
    uvl.data.foreach_set("uv", loop_uv.ravel())
    ob = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(ob)
    for m in cap.data.materials:
        mesh.materials.append(m)
    C.shade_smooth(ob)
    return ob


# ============================================================================================ the unit

def texture_unit(unit, low, high, size, painter, ctx, occluders=(), boost=None, ao_dist=0.08, ao_samples=24):
    """UV-unwrap `low`, bake and paint it, save <unit>_alb / _nrm and give `low` textured materials (one per slot,
    named by the slot's material key)."""
    t0 = time.time()
    W, H = size
    names = [m.name.split(".")[0] if m else "skin" for m in low.data.materials] or ["skin"]
    if not low.data.materials:
        low.data.materials.append(C.mat("skin"))
    unwrap(low, ctx.region, boost=boost)
    P, N, ID = raster(low, W, H)
    mask = ID >= 0
    T = np.zeros((H, W, 3), np.float32)
    T[..., 2] = 1
    AO = np.ones((H, W), np.float32)
    if high is not None:
        try:
            bake_vertex_ao(high, occluders, ao_samples, ao_dist)
            ai = image("_bk_ao", W, H, fill=(1, 1, 1, 1))
            bake_pair(low, high, ai, "EMIT", attr="ao")
            AO = pixels(ai)[..., 0]
        except Exception as e:
            log("  AO bake failed:", e)
        tn = image("_bk_tn", W, H, fill=(0.5, 0.5, 1, 1))
        bake_pair(low, high, tn, "NORMAL")
        T = pixels(tn)[..., :3] * 2 - 1
        for im in (tn, bpy.data.images.get("_bk_ao")):
            if im is not None:
                bpy.data.images.remove(im)
    K = np.array(names)[ID[mask]]
    p = painter(P[mask].astype(np.float64), N[mask].astype(np.float64), K, ctx)
    ao = np.clip(AO[mask], 0, 1)
    s = np.where(np.isin(K, ["eye_white"]), 0.3, ctx.ao)
    col = np.clip(p.col, 0, 1) * (1 - s * (1 - ao ** 1.4))[:, None]
    alb = np.zeros((H, W, 3), np.float32)
    alb[mask] = col
    Hm = np.zeros((H, W), np.float32)
    Hm[mask] = p.h
    gx, gy = height_grad(Hm, P, mask)
    nrm = np.stack([T[..., 0] - gx * ctx.bump, T[..., 1] - gy * ctx.bump, np.maximum(T[..., 2], 0.2)], -1)
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    A = None
    full = mask.copy()
    if p.alpha is not None:
        A = np.zeros((H, W), np.float32)
        A[mask] = p.alpha
    if ctx.cards is not None:
        u0 = int(W * 0.5)
        ca, cl, ch = card_atlas(W - u0, H, np.random.default_rng(7))
        alb[:, u0:] = cl[..., None] * np.array((1.0, 1.0, 1.0))[None, None, :]
        gyc, gxc = np.gradient(ch * 0.0004, 1.0 / (H * 0.0012), 1.0 / ((W - u0) * 0.0012))
        cn = np.stack([-gxc, -gyc, np.ones_like(ch)], -1)
        cn /= np.linalg.norm(cn, axis=2, keepdims=True)
        nrm[:, u0:] = cn
        A[:, u0:] = ca
        full[:, u0:] = True
    alb = dilate(alb, full, 12)
    nrm = dilate(nrm, full, 12)
    ia = save_image(unit + "_alb", alb, alpha=A)
    inr = save_image(unit + "_nrm", nrm * 0.5 + 0.5, normal=True)
    mats = {}
    for i, key in enumerate(names):
        if key not in mats:
            fac = (1.0, 1.0, 1.0) if key in FIXED else C._lin(ctx.factor.get(key, C.MAT_COL.get(key, "#bbbbbb")))
            mats[key] = make_material(key, ia, inr, fac, ctx.rough.get(key, ROUGH.get(key, 0.85)), alpha=A is not None)
        low.data.materials[i] = mats[key]
    log("  tex %s %dx%d: %.0f%% covered, %.1fs" % (unit, W, H, 100.0 * mask.mean(), time.time() - t0))
    return mats


PAINTERS = {
    "hoodie": paint_hoodie, "tracksuit_top": paint_tracksuit_top, "hivis": paint_hivis, "puffer": paint_puffer,
    "quilted_coat": paint_quilted, "parka": paint_parka, "long_coat": paint_wool_coat, "tweed_coat": paint_wool_coat,
    "office_coat": paint_wool_coat, "jeans": paint_jeans, "work_trousers": paint_work_trousers,
    "tracksuit_bottoms": paint_tracksuit_bottoms, "office_trousers": paint_office_trousers, "leggings": paint_leggings,
    "trainers": paint_trainers, "boots": paint_boots, "boots_tall": paint_boots, "shoes": paint_shoes,
    "beanie": paint_beanie, "flat_cap": paint_flat_cap, "scarf": paint_scarf, "gloves": paint_gloves,
}
for _h in PT.HAIR:
    PAINTERS[_h] = paint_hair
