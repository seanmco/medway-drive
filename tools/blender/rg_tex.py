# Medway Drive roof guns and arena props: the shared texture atlas, made from noise (nothing photographed).
#   assets/textures/rg/rg_col.png (colour), rg_orm.png (occlusion 1, roughness, metal), rg_nrm.png (OpenGL normals)
# 2048 x 2048, 4 x 4 cells (CELLS in rg_common.py); run by rg_build.py with "tex" in its arguments.
import bpy, math, os
import numpy as np
import rg_common as R
from rg_common import log

N = 512
W = N * 4


def noise(seed, beta=1.6, sx=1.0, sy=1.0, lo=0.0):
    """Cloudy noise in 0..1 (evenly spread). beta: smoothness; sx, sy: stretch; lo: drop waves longer than N/lo."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((N, N)))
    ky, kx = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N, indexing="ij")
    k = np.hypot(kx * sx, ky * sy)
    k[0, 0] = 1
    a = k ** -beta
    a[k < lo] = 0
    a[0, 0] = 0
    g = np.real(np.fft.ifft2(f * a))
    order = np.argsort(np.argsort(g.ravel()))
    return (order.reshape(N, N) / (N * N)).astype(np.float32)


def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)
    if np.ndim(a) == 3 or np.ndim(b) == 3 or np.size(a) == 3 or np.size(b) == 3:
        t = t[..., None]
    return np.asarray(a, np.float32) * (1 - t) + np.asarray(b, np.float32) * t


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)], np.float32)


def flat(c):
    return np.ones((N, N, 1), np.float32) * c


def metal(col, seed, rough=0.42, dirt=0.35):
    """Bare metal: brushed both ways, handled, a little grime."""
    a, b, c = noise(seed, 0.7, 0.05, 1.0), noise(seed + 1, 0.7, 1.0, 0.06), noise(seed + 2, 1.7)
    v = 0.82 + 0.16 * a + 0.1 * b + 0.2 * (c - 0.5)
    g = step(noise(seed + 3, 1.3), 0.6, 1.0) * dirt
    al = mix(flat(col) * v[..., None], rgb("#2c2620"), g)
    return al, 0.92 - 0.4 * g, rough + 0.14 * (c - 0.5) + 0.35 * g + 0.08 * a, 0.10 * a + 0.08 * b


def rusty(seed):
    a, b, c = noise(seed, 1.5), noise(seed + 1, 0.9), noise(seed + 2, 1.9)
    al = mix(mix(rgb("#4a2716"), rgb("#8a4a22"), a), rgb("#b5703a"), step(b, 0.7, 1.0) * 0.7)
    s, sm, sr, _ = metal(rgb("#6d6a66"), seed + 5)
    k = step(c, 0.72, 0.86)
    return mix(al, s, k), mix(np.full((N, N), 0.15), sm, k), mix(0.88 - 0.1 * b, sr, k), 0.6 * a + 0.5 * b - 0.4 * k


def paint(col, seed, chip=0.16, under="#7a3526", rough=0.5):
    """Brushed-on workshop paint, chipped to primer and then to steel."""
    a, b, c = noise(seed, 1.25), noise(seed + 1, 1.8), noise(seed + 2, 0.55, 0.12, 1.0)
    fade = noise(seed + 4, 2.0)
    al = flat(rgb(col)) * (0.86 + 0.18 * fade + 0.07 * (c - 0.5))[..., None]
    grime = step(noise(seed + 6, 1.4, 1.0, 0.35), 0.62, 1.0)
    al = mix(al, al * 0.52, grime)
    w = a * 0.72 + b * 0.28
    e = 1.0 - chip
    q = float(np.quantile(w, e)) if chip > 0 else 9.0
    pr = step(w, q - 0.012, q)
    st = step(w, q + 0.03, q + 0.045)
    s, sm, sr, _ = metal(rgb("#8f8d88"), seed + 9)
    al = mix(mix(al, rgb(under), pr), s, st)
    return al, st * sm, mix(rough + 0.15 * grime + 0.08 * c, sr, st), 1.0 - 0.55 * pr - 0.45 * st + 0.05 * c


def grid():
    y, x = np.mgrid[0:N, 0:N].astype(np.float32) / N
    return x, y


def tread():
    al, m, r, h = metal(rgb("#77777a"), 70, 0.45, 0.6)
    x, y = grid()
    up = np.zeros((N, N), np.float32)
    n = 8
    for o, sg in ((0.0, 1), (0.5, -1)):         # five-bar style lozenges, two ways
        u, v = (x * n + o) % 1 - 0.5, (y * n + o) % 1 - 0.5
        p, q = (u + sg * v) * 0.7071, (v - sg * u) * 0.7071
        up = np.maximum(up, step(1.0 - np.hypot(p / 0.40, q / 0.10), 0.0, 0.35))
    al = mix(al * 0.62, al * 1.25, up)
    return al, m, np.clip(r + 0.2 * (1 - up), 0, 1), h * 0.3 + up * 2.2


def hazard():
    al, m, r, h = paint("#e8b10a", 80, 0.12)
    bk, _, _, _ = paint("#17171a", 80, 0.12)
    x, y = grid()
    s = ((x + y) * 3) % 1
    k = step(np.abs(s - 0.5), 0.245, 0.255)
    return mix(al, bk, k), m, r, h


def rubber():
    a, b = noise(90, 0.8), noise(91, 1.7)
    al = flat(rgb("#1c1c1d")) * (0.8 + 0.35 * b)[..., None]
    al = mix(al, rgb("#4a453d"), step(a, 0.75, 1.0) * 0.5)
    return al, np.zeros((N, N)), 0.86 - 0.08 * b, 0.35 * a


def wood():
    x, y = grid()
    al = np.zeros((N, N, 3), np.float32)
    h = np.zeros((N, N), np.float32)
    g = noise(95, 1.0, 0.04, 1.0)
    w = noise(96, 1.6, 0.15, 1.0)
    for i, tone in enumerate((1.0, 0.84, 1.08, 0.92)):         # four boards, grain along x
        k = (y * 4).astype(int) == i
        c = mix(rgb("#8c6c43") * tone, rgb("#5a4028") * tone, np.clip(0.6 * g + 0.6 * w - 0.2, 0, 1))
        al[k] = c[k]
    d = np.abs((y * 4) % 1 - 0.5)
    gap = step(d, 0.475, 0.49)
    al = mix(al, rgb("#1e1610"), gap)
    h = 0.5 * g - 2.5 * gap
    return al, np.zeros((N, N)), 0.8 + 0.1 * g, h


def heat():
    """A barrel end: blued and straw-coloured towards the top of the cell."""
    al, m, r, h = metal(rgb("#6f6f73"), 100, 0.36, 0.2)
    x, y = grid()
    t = 1.0 - y + 0.12 * (noise(105, 1.6) - 0.5)
    keys = [(0.0, "#3c3c40"), (0.35, "#565350"), (0.55, "#a8803c"), (0.68, "#8a4a5c"), (0.8, "#3f4f8c"), (0.92, "#33383f"), (1.1, "#1a1a1b")]
    c = np.stack([np.interp(t, [k[0] for k in keys], [rgb(k[1])[i] for k in keys]) for i in range(3)], -1)
    return c * (al / al.mean()) * 0.95, m, r, h


def text_mask(s, w, h, ss=3):
    """White letters (Blender's own font, thickened, cut like a stencil) stretched to fill w x h pixels."""
    cu = bpy.data.curves.new("_t", "FONT")
    cu.body = s
    cu.offset = 0.022
    cu.space_character = 1.12
    ob = bpy.data.objects.new("_t", cu)
    bpy.context.scene.collection.objects.link(ob)
    bpy.context.view_layer.update()
    me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    me.calc_loop_triangles()
    p = np.array([v.co[:2] for v in me.vertices])
    tr = np.array([t.vertices[:] for t in me.loop_triangles])
    lo, hi = p.min(0), p.max(0)
    WW, HH = w * ss, h * ss
    mx, my = 0.05 * WW, 0.17 * HH
    k = min((WW - 2 * mx) / (hi[0] - lo[0]), (HH - 2 * my) / (hi[1] - lo[1]) * 1.6)
    ky = (HH - 2 * my) / (hi[1] - lo[1])
    q = np.empty_like(p)
    q[:, 0] = WW / 2 + (p[:, 0] - (lo[0] + hi[0]) / 2) * k
    q[:, 1] = HH - my - (p[:, 1] - lo[1]) * ky
    im = np.zeros((HH, WW), np.float32)
    for a, b, c in q[tr]:
        x0, x1 = int(max(0, min(a[0], b[0], c[0]))), int(min(WW, max(a[0], b[0], c[0]) + 2))
        y0, y1 = int(max(0, min(a[1], b[1], c[1]))), int(min(HH, max(a[1], b[1], c[1]) + 2))
        X, Y = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(y0, y1) + 0.5)
        e = [(v[0] - u[0]) * (Y - u[1]) - (v[1] - u[1]) * (X - u[0]) for u, v in ((a, b), (b, c), (c, a))]
        im[y0:y1, x0:x1][((e[0] >= -1e-6) & (e[1] >= -1e-6) & (e[2] >= -1e-6)) | ((e[0] <= 1e-6) & (e[1] <= 1e-6) & (e[2] <= 1e-6))] = 1
    bpy.data.objects.remove(ob, do_unlink=True)
    im[int(HH * 0.385):int(HH * 0.42), :] = 0        # the bridge of the stencil
    return im.reshape(h, ss, w, ss).mean((1, 3))


def labels():
    al, m, r, h = (np.zeros((N, N, 3), np.float32), np.zeros((N, N)), np.full((N, N), 0.55), np.zeros((N, N)))
    look = {"AMMO": ("#e8b10a", "#141416"), "REPAIR": ("#1f7a3c", "#f2f0e6"), "N2O": ("#f0eee6", "#1748b5"),
            "SORRY": ("#e8b10a", "#141416"), "OOPS": ("#a3231c", "#f2f0e6"), "KEEP BACK": ("#f0eee6", "#b32018")}
    n = len(R.LABELS)
    for i, s in enumerate(R.LABELS):
        y0, y1 = i * N // n, (i + 1) * N // n
        bg, fg = look[s]
        a, me, ro, he = paint(bg, 200 + i * 20, 0.05)
        t = text_mask(s, N, y1 - y0) * (0.55 + 0.45 * step(noise(300 + i, 1.0), 0.05, 0.16)[y0:y1])
        al[y0:y1] = mix(a[y0:y1], rgb(fg), t)
        m[y0:y1], r[y0:y1], h[y0:y1] = me[y0:y1], ro[y0:y1], he[y0:y1]
    return al, m, r, h


def small():
    al, m, r, h = (np.zeros((N, N, 3), np.float32), np.zeros((N, N)), np.zeros((N, N)), np.zeros((N, N)))
    x, y = grid()
    q = N // 4
    for i, nm in enumerate(R.SMALL):
        k = nm.rstrip("2")
        if k == "edge":
            c = metal(rgb("#a9a7a2"), 400 + i, 0.4, 0.5)
        elif k == "weld":
            c = metal(rgb("#8c867e"), 400 + i, 0.5, 0.6)
            c = (c[0] * (0.7 + 0.4 * np.abs(np.sin(x * math.pi * 24)))[..., None], c[1], c[2], 3 * np.abs(np.sin(x * math.pi * 24)))
        elif k == "chrome":
            c = metal(rgb("#c4c3bf"), 400 + i, 0.3, 0.3)
        else:
            c = paint({"white": "#ecebe4", "black": "#141415", "red": "#b3241c", "cream": "#d9caa0", "dark": "#2b2d30"}[k], 400 + i, 0.0)
            if k == "black":
                c = (c[0], np.zeros((N, N)), np.full((N, N), 0.9), np.zeros((N, N)))
        cy, cx = i // 4 * q, i % 4 * q
        for dst, src in zip((al, m, r, h), c):
            dst[cy:cy + q, cx:cx + q] = src[:q, :q]
    return al, m, r, h


def build():
    os.makedirs(R.TEX, exist_ok=True)
    make = {
        "steel": lambda: metal(rgb("#85868a"), 10), "gun": lambda: metal(rgb("#3b3e44"), 20, 0.38, 0.25), "rust": lambda: rusty(30),
        "primer": lambda: paint("#8c3b28", 40, 0.14, "#5e2a1e", 0.68), "grey": lambda: paint("#5f6b73", 50, 0.13),
        "yellow": lambda: paint("#e2a50c", 60, 0.13), "hazard": hazard, "tread": tread, "rubber": rubber, "wood": wood,
        "green": lambda: paint("#1f7f3f", 110, 0.11), "blue": lambda: paint("#1b4fc0", 120, 0.09),
        "brass": lambda: metal(rgb("#c59a45"), 130, 0.32, 0.3), "heat": heat, "label": labels, "small": small,
    }
    C = np.zeros((W, W, 3), np.float32)
    O = np.ones((W, W, 3), np.float32)
    H = np.zeros((W, W), np.float32)
    for k, (cx, cy) in R.CELLS.items():
        al, m, r, h = make[k]()
        s = (slice(cy * N, cy * N + N), slice(cx * N, cx * N + N))
        C[s], O[s + (1,)], O[s + (2,)], H[s] = al, np.clip(r, 0.15, 1), np.clip(m, 0, 1), h
        log("  cell", k)
    dy, dx = np.gradient(H)
    n = np.stack([-dx * 1.6, dy * 1.6, np.ones_like(H)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    for nm, a in (("col", np.clip(C, 0, 1)), ("orm", O), ("nrm", n * 0.5 + 0.5)):
        im = bpy.data.images.new("rg_" + nm, W, W, alpha=False)
        im.colorspace_settings.name = "sRGB" if nm == "col" else "Non-Color"
        px = np.ones((W, W, 4), np.float32)
        px[..., :3] = a[::-1]
        im.pixels.foreach_set(px.ravel())
        path = os.path.join(R.TEX, "rg_%s.png" % nm)
        im.filepath_raw, im.file_format = path, "PNG"
        im.save()
        bpy.data.images.remove(im)
        if not os.path.exists(path + ".import"):
            with open(path + ".import", "w", encoding="utf-8", newline="\n") as f:
                f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n'
                        'compress/mode=2\ncompress/high_quality=false\ncompress/lossy_quality=0.7\n'
                        'compress/normal_map=%d\nmipmaps/generate=true\nprocess/fix_alpha_border=true\n'
                        'roughness/mode=0\ndetect_3d/compress_to=0\n' % (1 if nm == "nrm" else 2))
        log("  wrote rg_%s.png (%d KB)" % (nm, os.path.getsize(path) // 1024))
