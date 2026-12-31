# Paints the shared 2K trim sheet and the brand texture of the fuel station kit. Procedural only: no photographs.
# Used by fuel_kit.py (inside Blender, numpy is bundled). Letters come from Inter, the open font shipped with Blender.
import bpy, os, math
import numpy as np

N = 2048
# ---------------------------------------------------------------- the sheet: strips run the full width and repeat along U
PXM = 128.0     # strip pixels per metre along its length
STRIPS = {"fascia": (0, 128), "clad": (128, 64), "steel": (192, 48), "dark": (240, 48), "kerb": (288, 48), "hazard": (336, 32),
          "rubber": (368, 32), "gold": (400, 32), "led": (432, 32), "grey": (464, 48)}
CELLS = {
    "conc1": (0, 512, 512, 512), "conc2": (512, 512, 512, 512), "asph": (1024, 512, 512, 512),
    "under": (1536, 512, 512, 256), "wall": (1536, 768, 256, 256), "roof": (1792, 768, 256, 256),
    "pumpF": (0, 1024, 320, 512), "pumpS": (320, 1024, 128, 512), "prod1": (448, 1024, 512, 256), "prod2": (448, 1280, 512, 256),
    "fridge": (960, 1024, 384, 256), "backbar": (960, 1280, 384, 256), "front": (1344, 1024, 448, 384),
    "poster1": (1792, 1024, 128, 192), "poster2": (1920, 1024, 128, 192), "logs": (1792, 1216, 128, 128), "ice": (1920, 1216, 128, 128),
    "lab0": (1344, 1408, 224, 64), "lab1": (1568, 1408, 224, 64), "lab2": (1344, 1472, 224, 64), "lab3": (1568, 1472, 224, 64),
    "tile": (1792, 1344, 128, 128), "ceil": (1920, 1344, 128, 128), "notice": (1792, 1472, 256, 64),
    "oil1": (0, 1536, 256, 256), "oil2": (256, 1536, 256, 256), "oil3": (512, 1536, 256, 256), "patch": (768, 1536, 256, 256),
    "tyre": (0, 1792, 512, 128), "hatch": (0, 1920, 512, 128), "line": (512, 1792, 512, 32), "lane": (512, 1824, 512, 224),
    "arrow": (1024, 1536, 128, 256), "cover1": (1152, 1536, 128, 128), "cover2": (1280, 1536, 128, 128),
    "drain": (1152, 1664, 192, 64), "blank": (1344, 1664, 64, 64), "wayin": (1152, 1728, 256, 64),
    "airface": (1408, 1808, 128, 240), "washface": (1536, 1808, 256, 240), "towel": (1792, 1808, 128, 120),
    "bin": (1920, 1808, 128, 120), "brush": (1792, 1928, 256, 120), "shop": (1024, 1792, 384, 96),
    "hours": (1024, 1888, 192, 160), "till": (1216, 1888, 192, 160),
}
for i in range(10):
    CELLS["num%d" % i] = (1408 + 64 * i, 1536, 64, 64)
    CELLS["led%d" % i] = (1408 + 64 * i, 1600, 64, 112)
for i, k in enumerate(("nosmoke", "noflame", "nophone", "engine", "cctv", "extinguish")):
    CELLS[k] = (1408 + 96 * i, 1712, 96, 96)
BRAND_W, BRAND_H = 1024, 512
BRAND_CELLS = {"b_word": (0, 0, 1024, 256), "b_logo": (0, 256, 256, 256), "b_head": (256, 256, 512, 256), "b_tall": (768, 256, 256, 256)}

INK, GREEN, DEEP = (0.018, 0.045, 0.035), (0.04, 0.155, 0.115), (0.022, 0.105, 0.078)      # sRGB as painted
GOLD, GOLDL, GOLDD = (0.86, 0.64, 0.20), (0.98, 0.83, 0.42), (0.58, 0.39, 0.10)
CREAM, WHITE, BLACK = (0.80, 0.79, 0.74), (0.93, 0.93, 0.90), (0.025, 0.027, 0.03)
UNL, DSL, RED = (0.05, 0.42, 0.16), (0.035, 0.035, 0.04), (0.72, 0.06, 0.05)

rng = np.random.default_rng(77)
_font = None
_cache = {}


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def fbm(h, w, beta=1.8, lo=1.0, ax=1.0, ay=1.0):
    """Tileable noise 0..1 with a 1/f^beta spectrum; ax, ay stretch it."""
    fy, fx = np.meshgrid(np.fft.fftfreq(h) * h * ay, np.fft.rfftfreq(w) * w * ax, indexing="ij")
    k = min(h, w)
    f = np.sqrt((fx * k / w) ** 2 + (fy * k / h) ** 2)
    amp = np.where(f < (lo * 0.3 if max(h, w) > 3 * k else lo * 0.9), 0, 1 / np.maximum(f, 1e-3) ** beta)
    z = np.fft.irfft2(amp * np.exp(2j * np.pi * rng.random(f.shape)), s=(h, w))
    a, b = np.percentile(z, 1), np.percentile(z, 99)
    return np.clip((z - a) / (b - a), 0, 1)


def text_tris(s, bold):
    """Triangles of a line of text, one unit high capitals, centred."""
    global _font
    key = (s, bold)
    if key in _cache:
        return _cache[key]
    if _font is None:
        p = None
        for kind in ("LOCAL", "SYSTEM"):
            r = bpy.utils.resource_path(kind)
            q = os.path.join(r, "datafiles", "fonts", "Inter.woff2")
            if r and os.path.exists(q):
                p = q
        _font = bpy.data.fonts.load(p)
    cu = bpy.data.curves.new("t", "FONT")
    cu.body, cu.font, cu.size, cu.offset = s, _font, 1.0, 0.0
    cu.resolution_u = 6
    cu.space_character = 1.0 + bold * 1.6
    cu.fill_mode = "FRONT" if hasattr(cu, "fill_mode") else cu.fill_mode
    ob = bpy.data.objects.new("t", cu)
    me = ob.to_mesh()
    me.calc_loop_triangles()
    v = np.array([(p.co.x, p.co.y) for p in me.vertices])
    t = np.array([tuple(l.vertices) for l in me.loop_triangles])
    ob.to_mesh_clear()
    bpy.data.objects.remove(ob)
    v[:, 0] -= (v[:, 0].min() + v[:, 0].max()) / 2
    v = (v - (0, 0.364)) / 0.727       # capital height of Inter
    v[:, 1] *= -1
    _cache[key] = (v, t)
    return v, t


def tri_mask(h, w, v, t, ss=4, grow=0.0):
    m = np.zeros((h * ss, w * ss), bool)
    v = v * ss
    for a, b, c in v[t]:
        x0, x1 = int(max(0, min(a[0], b[0], c[0]) - 1)), int(min(w * ss, max(a[0], b[0], c[0]) + 2))
        y0, y1 = int(max(0, min(a[1], b[1], c[1]) - 1)), int(min(h * ss, max(a[1], b[1], c[1]) + 2))
        if x1 <= x0 or y1 <= y0:
            continue
        yy, xx = np.mgrid[y0:y1, x0:x1] + 0.5
        def e(p, q): return (q[0] - p[0]) * (yy - p[1]) - (q[1] - p[1]) * (xx - p[0])
        e0, e1, e2 = e(a, b), e(b, c), e(c, a)
        m[y0:y1, x0:x1] |= ((e0 >= 0) & (e1 >= 0) & (e2 >= 0)) | ((e0 <= 0) & (e1 <= 0) & (e2 <= 0))
    r = grow * ss                       # bold: grow the letters by a disc
    if r >= 0.7:
        out, k = m.copy(), int(r)
        for dy in range(-k, k + 1):
            for dx in range(-k, k + 1):
                if dx * dx + dy * dy <= r * r and (dx or dy):
                    out |= np.roll(np.roll(m, dy, 0), dx, 1)
        m = out
    return m.reshape(h, ss, w, ss).mean((1, 3))


class Sheet:
    def __init__(s, w, h):
        s.w, s.h = w, h
        s.col = np.zeros((h, w, 3)); s.a = np.ones((h, w)); s.rough = np.full((h, w), 0.6); s.metal = np.zeros((h, w))
        s.hgt = np.zeros((h, w)); s.glow = np.zeros((h, w, 3)); s.nstr = np.ones((h, w))

    def at(s, r):
        return C(s, *r)


class C:
    """A cell of the sheet with its own pixel coordinates, origin at the top left."""
    def __init__(s, sh, x, y, w, h):
        s.sh, s.x, s.y, s.w, s.h = sh, x, y, w, h
        k = (slice(y, y + h), slice(x, x + w))
        s.col, s.a, s.rough, s.metal, s.hgt, s.glow = sh.col[k], sh.a[k], sh.rough[k], sh.metal[k], sh.hgt[k], sh.glow[k]
        s.yy, s.xx = np.mgrid[0:h, 0:w] + 0.5

    def put(s, m, col=None, rough=None, metal=None, hgt=None, glow=None, add=0.0):
        if col is not None:
            s.col[:] = s.col * (1 - m[..., None]) + np.asarray(col) * m[..., None]
        if rough is not None:
            s.rough[:] = s.rough * (1 - m) + rough * m
        if metal is not None:
            s.metal[:] = s.metal * (1 - m) + metal * m
        if hgt is not None:
            s.hgt[:] = s.hgt * (1 - m) + hgt * m
        if add:
            s.hgt[:] += add * m
        if glow is not None:
            s.glow[:] = s.glow * (1 - m[..., None]) + np.asarray(glow) * m[..., None]
        elif col is not None:
            s.glow[:] *= 1 - m[..., None]

    def fill(s, col, rough=0.6, metal=0.0, hgt=0.0, glow=(0, 0, 0)):
        s.put(np.ones((s.h, s.w)), col, rough, metal, hgt, glow)

    def rmask(s, x0, y0, x1, y1, r=0.0):
        cx, cy, hx, hy = (x0 + x1) / 2, (y0 + y1) / 2, (x1 - x0) / 2, (y1 - y0) / 2
        qx, qy = np.abs(s.xx - cx) - hx + r, np.abs(s.yy - cy) - hy + r
        d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
        return np.clip(0.5 - d, 0, 1)

    def rect(s, x0, y0, x1, y1, col=None, r=0.0, **k):
        s.put(s.rmask(x0, y0, x1, y1, r), col, **k)

    def disc(s, cx, cy, r, col=None, r0=0.0, **k):
        d = np.hypot(s.xx - cx, s.yy - cy)
        s.put(np.clip(r - d + 0.5, 0, 1) * (np.clip(d - r0 + 0.5, 0, 1) if r0 else 1), col, **k)

    def seg(s, x0, y0, x1, y1, wd, col=None, **k):
        dx, dy = x1 - x0, y1 - y0
        t = np.clip(((s.xx - x0) * dx + (s.yy - y0) * dy) / max(dx * dx + dy * dy, 1e-6), 0, 1)
        s.put(np.clip(wd / 2 - np.hypot(s.xx - x0 - t * dx, s.yy - y0 - t * dy) + 0.5, 0, 1), col, **k)

    def poly(s, pts, col=None, **k):
        v = np.array(pts, float)
        # ear free: even-odd test, four by four samples
        n, acc = len(v), 0.0
        for oy in (-0.375, -0.125, 0.125, 0.375):
            for ox in (-0.375, -0.125, 0.125, 0.375):
                X, Y, ins = s.xx + ox, s.yy + oy, np.zeros((s.h, s.w), bool)
                for i in range(n):
                    (ax, ay), (bx, by) = v[i], v[(i + 1) % n]
                    if ay != by:
                        ins ^= ((ay > Y) != (by > Y)) & (X < (bx - ax) * (Y - ay) / (by - ay) + ax)
                acc = acc + ins
        s.put(acc / 16.0, col, **k)

    def text(s, t, cx, cy, cap, col=None, bold=0.02, left=False, maxw=None, **k):
        v, tr = text_tris(t, bold)
        w = v[:, 0].max() * 2 * cap
        sx = min(1.0, maxw / w) if maxw else 1.0
        v = v * (cap * sx, cap) + (cx + (w * sx / 2 if left else 0), cy)
        x0, y0 = int(max(0, v[:, 0].min() - 8)), int(max(0, v[:, 1].min() - 8))
        x1, y1 = int(min(s.w, v[:, 0].max() + 9)), int(min(s.h, v[:, 1].max() + 9))
        if x1 <= x0 or y1 <= y0:
            return
        m = np.zeros((s.h, s.w))
        m[y0:y1, x0:x1] = tri_mask(y1 - y0, x1 - x0, v - (x0, y0), tr, grow=bold * cap * 1.1)
        s.put(m, col, **k)

    # ------------------------------------------------------------ wear
    def grime(s, amt=0.5, col=(0.20, 0.17, 0.13), beta=1.7, thr=0.45, lo=1):
        n = fbm(s.h, s.w, beta, lo) * 0.75 + fbm(s.h, s.w, 0.9) * 0.25
        m = smooth(thr, 1.0, n) * amt
        g = s.glow.copy()
        s.put(m, col)
        s.glow[:] = g * (1 - m[..., None] * 0.6)
        s.rough[:] += (0.9 - s.rough) * m * 0.8

    def streaks(s, amt=0.5, col=(0.16, 0.14, 0.11), dens=0.55, length=1.0, up=False):
        a = fbm(s.h, s.w, 1.1, 2, ax=0.35, ay=9.0)
        f = np.clip(1 - (s.yy / s.h) / length, 0, 1) if not up else np.clip(1 - (1 - s.yy / s.h) / length, 0, 1)
        m = smooth(dens, 1.0, a) * f * amt
        g = s.glow.copy()
        s.put(m, col)
        s.glow[:] = g * (1 - m[..., None] * 0.5)
        s.rough[:] += (0.85 - s.rough) * m * 0.7

    def foot(s, amt=0.6, part=0.25, col=(0.17, 0.15, 0.12)):
        """Splash dirt that rises from the bottom."""
        y = 1 - s.yy / s.h
        m = np.clip(1 - y / part * (0.55 + 0.9 * fbm(s.h, s.w, 1.4, 2)), 0, 1) ** 1.3 * amt
        s.put(m, col)
        s.rough[:] += (0.92 - s.rough) * m

    def edgewear(s, amt=0.6, col=(0.62, 0.61, 0.57), px=5, tb=True, lr=True, metal=0.0):
        d = np.full((s.h, s.w), 1e3)
        if tb:
            d = np.minimum(d, np.minimum(s.yy, s.h - s.yy))
        if lr:
            d = np.minimum(d, np.minimum(s.xx, s.w - s.xx))
        m = np.clip(1 - d / (px * (0.2 + 1.8 * fbm(s.h, s.w, 1.2, 4))), 0, 1) * smooth(0.45, 0.7, fbm(s.h, s.w, 1.5, 3)) * amt
        s.put(m, col, rough=0.5, metal=metal, add=-0.6)

    def scratches(s, n, col, amt=0.5, ln=30):
        for _ in range(n):
            x, y, a, l = rng.random() * s.w, rng.random() * s.h, rng.normal(0, 0.5) + (math.pi / 2 if rng.random() < 0.3 else 0), rng.random() * ln
            dx, dy = math.cos(a) * l, math.sin(a) * l
            t = np.clip(((s.xx - x) * dx + (s.yy - y) * dy) / (l * l + 1e-6), 0, 1)
            s.put(np.clip(0.9 - np.hypot(s.xx - x - t * dx, s.yy - y - t * dy), 0, 1) * amt * rng.random(), col, add=-0.3)

    def vary(s, amt=0.06, beta=1.6):
        s.col[:] *= 1 + (fbm(s.h, s.w, beta)[..., None] - 0.5) * 2 * amt

    def grain(s, amt=0.05, h=0.0):
        n = rng.random((s.h, s.w)) - 0.5
        s.col[:] *= 1 + n[..., None] * 2 * amt
        s.hgt[:] += n * h


def seams(c, step, axis="x", col=(0.03, 0.03, 0.03), w=1.4, depth=2.0, off=0.0, amt=0.75):
    q = c.xx if axis == "x" else c.yy
    d = np.abs((q - off + step / 2) % step - step / 2)
    c.put(np.clip(w - d, 0, 1) * amt, col, rough=0.8)
    c.hgt[:] -= np.clip(1 - d / (w * 1.6), 0, 1) * depth


# ------------------------------------------------------------------------------------------------ strips
def paint_strips(S):
    st = {k: S.at((0, y, N, h)) for k, (y, h) in STRIPS.items()}
    c = st["fascia"]                 # 1 m high: green-black, two gold lines, a lit line below
    c.fill(GREEN, 0.32)
    c.col[:] *= (1.12 - 0.25 * c.yy / c.h)[..., None]
    c.rect(-9, 0, N + 9, 7, (0.055, 0.13, 0.10), add=1.5)
    seams(c, 320, off=160, w=1.5)
    c.rect(-9, 92, N + 9, 104, GOLD, rough=0.35, metal=0.6, add=1.0)
    c.rect(-9, 108, N + 9, 110, GOLDD, rough=0.4, metal=0.5)
    c.streaks(0.55, (0.12, 0.13, 0.10), 0.5, 1.2); c.grime(0.35, (0.14, 0.14, 0.11)); c.vary(0.08)
    w = np.exp(-(112 - c.yy) / 34)[..., None] * (c.yy < 113)[..., None]; c.glow[:] = np.array((0.10, 0.15, 0.08)) * w + np.array((0.006, 0.026, 0.019))
    c.rect(-9, 114, N + 9, 128, (0.70, 0.58, 0.30), rough=0.4)
    c.rect(-9, 114, N + 9, 125, (0.95, 0.80, 0.42), rough=0.4, glow=(1.0, 0.72, 0.25))
    c = st["clad"]                   # cream painted metal
    c.fill(CREAM, 0.42); c.vary(0.05); c.streaks(0.3, dens=0.62, length=1.3); c.grime(0.22); c.edgewear(0.5, (0.42, 0.36, 0.28), 4, lr=False); c.scratches(120, (0.45, 0.42, 0.38))
    c = st["steel"]
    c.fill((0.56, 0.57, 0.58), 0.34, 0.9)
    c.col[:] *= (0.86 + 0.28 * fbm(48, N, 0.8, 1, ax=0.05, ay=3))[..., None]
    c.grime(0.35, (0.25, 0.23, 0.2)); c.scratches(80, (0.8, 0.8, 0.8))
    c = st["dark"]
    c.fill((0.045, 0.075, 0.066), 0.45); c.vary(0.1); c.grime(0.4, (0.17, 0.16, 0.13)); c.streaks(0.3, dens=0.6); c.edgewear(0.7, (0.30, 0.30, 0.27), 4, lr=False); c.scratches(140, (0.3, 0.31, 0.29))
    c = st["kerb"]
    c.fill((0.56, 0.55, 0.52), 0.9); c.vary(0.10, 1.4); c.grain(0.10, 0.8); seams(c, 117.0, w=1.6, depth=3); c.grime(0.4, (0.24, 0.23, 0.2), 1.6, 0.4)
    c.edgewear(0.6, (0.62, 0.6, 0.55), 7, lr=False)
    m = smooth(0.62, 0.72, fbm(48, N, 1.6, 6, ax=2.5, ay=1)) * 0.6
    c.put(m * 0.32, (0.14, 0.14, 0.135), rough=0.7)           # tyre rubber
    c = st["hazard"]
    c.fill((0.83, 0.60, 0.06), 0.5)
    k = ((c.xx + c.yy) % 64)
    c.put(np.clip(16.5 - np.abs(k - 32), 0, 1), (0.04, 0.04, 0.04))
    c.grime(0.5); c.edgewear(0.9, (0.45, 0.42, 0.38), 6, lr=False); c.scratches(160, (0.5, 0.48, 0.44))
    c = st["rubber"]
    c.fill((0.035, 0.035, 0.038), 0.62); c.vary(0.2); c.grime(0.3, (0.16, 0.15, 0.13)); c.scratches(60, (0.16, 0.16, 0.16))
    c = st["gold"]
    c.fill(GOLD, 0.34, 0.65); c.vary(0.06); c.grime(0.4, (0.25, 0.19, 0.1)); c.edgewear(0.6, (0.42, 0.33, 0.2), 4, lr=False)
    c = st["led"]
    c.fill((0.5, 0.5, 0.48), 0.5)          # dark borders: no light may leak into the strips beside it
    c.rect(-9, 4, N + 9, 28, (0.95, 0.95, 0.92), rough=0.4, glow=(1.0, 0.95, 0.86))
    c = st["grey"]
    c.fill((0.36, 0.37, 0.37), 0.5); c.vary(0.08); c.streaks(0.4, dens=0.55, length=1.4); c.grime(0.45); c.edgewear(0.7, (0.55, 0.53, 0.5), 4, lr=False)


# ------------------------------------------------------------------------------------------------ surfaces
def paint_surfaces(S):
    for name, seed_tone in (("conc1", 1.0), ("conc2", 0.93)):       # one 4 m concrete bay with its joints
        c = S.at(CELLS[name])
        c.fill(np.array((0.56, 0.545, 0.51)) * seed_tone, 0.86)
        c.col[:] *= (0.80 + 0.40 * fbm(512, 512, 1.55))[..., None]
        c.grain(0.07, 0.5)
        c.hgt[:] += fbm(512, 512, 0.5, 40) * 0.7
        # brushed finish
        c.hgt[:] += fbm(512, 512, 0.6, 6, ax=0.05, ay=1) * 0.9
        ag = smooth(0.82, 0.98, fbm(512, 512, 0.35, 60)); c.put(ag * 0.35, (0.33, 0.31, 0.28))
        c.grime(0.55, (0.20, 0.19, 0.175), 1.8, 0.4)
        for _ in range(26 if name == "conc1" else 50):          # drips and chewing gum
            x, y, r = rng.random() * 480 + 16, rng.random() * 480 + 16, 1.2 + rng.random() ** 3 * 7
            d = np.hypot(c.xx - x, c.yy - y) + (fbm(512, 512, 1.2, 8) - 0.5) * r if r > 5 else np.hypot(c.xx - x, c.yy - y)
            c.put(np.clip(r - d, 0, 1) * (0.3 + 0.4 * rng.random()), (0.09, 0.085, 0.08), rough=0.55)
        if name == "conc2":                                     # a hairline crack
            x, y = 0.0, 190.0
            for _ in range(60):
                nx, ny = x + 9, y + rng.normal(1.5, 6)
                c.seg(x, y, nx, ny, 1.5, (0.12, 0.115, 0.105), add=-1.5); x, y = nx, ny
        d = np.minimum(np.minimum(c.xx, 512 - c.xx), np.minimum(c.yy, 512 - c.yy))
        c.put(np.clip(6.0 - d, 0, 1) * 0.92, (0.075, 0.072, 0.07), rough=0.75); c.hgt[:] -= np.clip(1 - d / 7, 0, 1) * 4
        c.put(np.clip(1 - (d - 4) / 14, 0, 1) * (d > 4) * 0.35 * fbm(512, 512, 1.2, 3), (0.15, 0.14, 0.13))
    c = S.at(CELLS["asph"])
    c.fill((0.185, 0.185, 0.188), 0.93)
    g = fbm(512, 512, 0.25, 70)
    c.col[:] *= (0.62 + 0.72 * g)[..., None]; c.hgt[:] += g * 2.6
    c.put(smooth(0.86, 0.96, fbm(512, 512, 0.2, 90)) * 0.5, (0.42, 0.41, 0.39))
    c.col[:] *= (0.88 + 0.24 * fbm(512, 512, 1.7, 2))[..., None]
    c = S.at(CELLS["under"])         # canopy soffit: white planks, joints, stains round the joints
    c.fill((0.83, 0.835, 0.82), 0.45); seams(c, 32, "y", (0.42, 0.42, 0.41), 1.2, 1.6, amt=0.7); seams(c, 256, "x", (0.5, 0.5, 0.48), 1.0, 1.0)
    c.glow[:] = (0.115, 0.108, 0.095); c.grime(0.2, (0.5, 0.47, 0.41), 1.6, 0.45); c.vary(0.025)
    st = smooth(0.6, 1, fbm(256, 512, 1.2, 2, ax=1.0, ay=0.2)); c.put(st * 0.18, (0.36, 0.32, 0.26))
    c = S.at(CELLS["wall"])          # composite cladding, 3 x 3.9 m bay
    c.fill((0.52, 0.54, 0.52), 0.5); seams(c, 128, "x", w=1.4, off=0); seams(c, 64, "y", w=1.3, off=0)
    c.vary(0.05); c.streaks(0.4, dens=0.6, length=1.0); c.grime(0.22); c.foot(0.6, 0.18)
    c.rect(0, 238, 256, 256, (0.20, 0.17, 0.15), rough=0.9)
    seams_c = C(S, 1536, 768 + 238, 256, 18); seams(seams_c, 9, "y", (0.42, 0.40, 0.37), 0.9, 1); seams(seams_c, 28, "x", (0.42, 0.40, 0.37), 0.9, 1)
    seams_c.grime(0.5)
    c = S.at(CELLS["roof"])
    c.fill((0.42, 0.43, 0.42), 0.85); seams(c, 128, "x", (0.3, 0.3, 0.3), 1.6, 1.4); c.grime(0.45, (0.2, 0.205, 0.18), 1.3, 0.35); c.grain(0.05, 0.3)
    c = S.at(CELLS["tile"])
    c.fill((0.62, 0.61, 0.58), 0.25); seams(c, 32, "x", (0.35, 0.34, 0.32), 0.9, 1); seams(c, 32, "y", (0.35, 0.34, 0.32), 0.9, 1); c.grime(0.3); c.vary(0.05)
    c = S.at(CELLS["ceil"])
    c.fill((0.80, 0.80, 0.77), 0.8, glow=(0.10, 0.098, 0.09)); seams(c, 64, "x", (0.5, 0.5, 0.48), 1); seams(c, 64, "y", (0.5, 0.5, 0.48), 1)
    c.rect(8, 8, 56, 56, (1, 1, 0.97), glow=(1.0, 0.97, 0.9)); c.rect(72, 72, 120, 120, (1, 1, 0.97), glow=(1.0, 0.97, 0.9))


def led_digit(c, d, x0, y0, w, h, t, on, off=None, glow=None):
    """A seven-segment digit in the box x0, y0, w, h with strokes t."""
    on_set = {0: "abcdef", 1: "bc", 2: "abged", 3: "abgcd", 4: "fgbc", 5: "afgcd", 6: "afgedc", 7: "abc", 8: "abcdefg", 9: "abcdfg"}[d]
    x1, y1, ym, g = x0 + w, y0 + h, y0 + h / 2, t * 0.62
    P = {"a": (x0 + g, y0, x1 - g, y0), "g": (x0 + g, ym, x1 - g, ym), "d": (x0 + g, y1, x1 - g, y1), "f": (x0, y0 + g, x0, ym - g),
         "b": (x1, y0 + g, x1, ym - g), "e": (x0, ym + g, x0, y1 - g), "c": (x1, ym + g, x1, y1 - g)}
    for k, (a, b, e, f) in P.items():
        if k in on_set:
            c.seg(a, b, e, f, t, on, glow=glow, rough=0.4)
        elif off is not None:
            c.seg(a, b, e, f, t, off, rough=0.4)


# ------------------------------------------------------------------------------------------------ pump
GRADES = [("UNLEADED", UNL, WHITE, "95 E10"), ("GOLD 97", GOLD, INK, "SUPER"), ("DIESEL", DSL, WHITE, "B7"), ("GOLD D", GOLDD, WHITE, "SUPER")]


def paint_pump(S):
    c = S.at(CELLS["pumpF"])         # 1.2 m wide, 1.93 m high, 266 px to the metre
    c.fill(CREAM, 0.36)
    c.rect(0, 0, 320, 168, (0.05, 0.085, 0.075), rough=0.3)
    c.rect(0, 166, 320, 172, GOLD, rough=0.35, metal=0.6, add=0.8)
    # sale screen
    c.rect(20, 12, 214, 104, (0.02, 0.022, 0.024), r=5, rough=0.2, add=-1.5)
    c.rect(28, 19, 206, 97, (0.60, 0.68, 0.60), r=2, rough=0.15, glow=(0.34, 0.44, 0.36))
    for y, txt, val in ((34, "£", "045.60"), (59, "LITRES", "032.11"), (84, "PENCE / LITRE", "142.0")):
        c.text(txt, 33, y, 6.5 if len(txt) > 1 else 11, (0.05, 0.07, 0.05), left=True, glow=(0.02, 0.03, 0.02), bold=0.01)
        x = 201 - 13.2 * len(val.replace(".", "")) - 2
        for ch in val:
            if ch == ".":
                c.disc(x - 1.8, y + 8.5, 1.5, (0.04, 0.05, 0.04), glow=(0.02, 0.03, 0.02))
            else:
                led_digit(c, int(ch), x + 1.5, y - 8, 7.6, 16, 2.1, (0.04, 0.05, 0.04), glow=(0.02, 0.03, 0.02)); x += 13.2
    # card reader and pin pad
    c.rect(226, 12, 306, 152, (0.09, 0.10, 0.10), r=5, rough=0.35, add=0.8)
    c.rect(234, 20, 298, 58, (0.03, 0.10, 0.13), r=2, rough=0.12, glow=(0.05, 0.32, 0.36))
    c.text("PAY HERE", 266, 32, 8, (0.8, 0.95, 0.9), glow=(0.6, 0.8, 0.75)); c.text("OR IN SHOP", 266, 46, 6, (0.8, 0.95, 0.9), glow=(0.5, 0.7, 0.65))
    for i in range(12):
        c.rect(236 + (i % 3) * 14, 68 + (i // 3) * 13, 247 + (i % 3) * 14, 78 + (i // 3) * 13, (0.55, 0.56, 0.55), r=2, rough=0.35, metal=0.5, add=0.8)
    c.rect(280, 70, 299, 80, (0.01, 0.01, 0.01)); c.rect(281, 88, 298, 108, (0.12, 0.16, 0.17), r=3, glow=(0.06, 0.20, 0.10), add=0.6)
    c.rect(236, 128, 298, 145, (0.02, 0.02, 0.02), r=1); c.text("RECEIPT", 267, 136, 5, (0.6, 0.6, 0.58))
    # grade buttons with their prices
    for i, (nm, col, ink, sub) in enumerate(GRADES):
        x = 20 + i * 49.5
        c.rect(x, 112, x + 45, 134, col, r=3, rough=0.4, add=1.0); c.text(nm, x + 22.5, 120, 6.4, ink, maxw=40); c.text(sub, x + 22.5, 129, 4.6, ink)
        c.rect(x, 138, x + 45, 156, (0.02, 0.02, 0.02), r=2, rough=0.2)
        for j, ch in enumerate(("1429", "1549", "1487", "1619")[i]):
            led_digit(c, int(ch), x + 5.5 + j * 10, 142, 5, 10, 1.5, (1, 0.72, 0.25), glow=(0.95, 0.55, 0.10))
    # nozzle recess, a coloured bay for each grade
    c.rect(12, 184, 308, 372, (0.035, 0.04, 0.04), r=7, rough=0.6, hgt=-5)
    for i, (nm, col, ink, sub) in enumerate(GRADES):
        x = 18 + i * 72
        c.rect(x, 190, x + 68, 366, np.array(col) * 0.62 + 0.015, r=4, rough=0.5, hgt=-4)
        c.rect(x + 3, 193, x + 65, 214, col, r=3, rough=0.4, hgt=-2); c.text(nm, x + 34, 203.5, 9.5, ink, maxw=58)
        c.rect(x + 17, 238, x + 51, 330, (0.02, 0.022, 0.022), r=8, rough=0.7, hgt=-8)
        m = np.clip((c.yy - 190) / 60, 0, 1); c.put((1 - m) * c.rmask(x, 214, x + 68, 366) * 0.55, (0.01, 0.01, 0.01))
    # lower door
    c.rect(12, 384, 308, 504, None, r=4, add=0.9); c.rect(14, 386, 306, 502, None, r=4, add=-0.6)
    for x in (24, 296):
        c.disc(x, 396, 3.4, (0.3, 0.3, 0.3), metal=0.8, rough=0.4)
    c.rect(26, 408, 170, 446, WHITE, r=2, rough=0.5); c.text("CHECK YOU HAVE THE", 98, 418, 7, (0.05, 0.05, 0.05), bold=0.01, maxw=134); c.text("RIGHT FUEL", 98, 434, 11, RED)
    for i, k in enumerate(("nosmoke", "noflame", "nophone")):
        a = S.at(CELLS[k]); x0 = 186 + i * 38
        C(S, x0, 1024 + 408, 32, 32).col[:] = a.col.reshape(32, 3, 32, 3, 3).mean((1, 3))
    for i in range(7):
        c.rect(196, 462 + i * 5, 296, 464.4 + i * 5, (0.10, 0.10, 0.10), add=-1.2)
    c.text("MIN 2 L", 60, 478, 6, (0.25, 0.25, 0.24), bold=0.0)
    c.grime(0.16, (0.30, 0.26, 0.20), 1.6, 0.5); c.foot(0.55, 0.12); c.edgewear(0.6, (0.35, 0.33, 0.29), 3, tb=False); c.scratches(60, (0.5, 0.48, 0.44), 0.5, 20)
    b = C(S, 0, 1024 + 372, 320, 140); b.streaks(0.42, (0.20, 0.17, 0.11), 0.68, 0.8)        # drips of diesel
    c = S.at(CELLS["pumpS"])
    c.fill(CREAM, 0.38); c.rect(0, 0, 128, 168, (0.05, 0.085, 0.075), rough=0.3); c.rect(0, 166, 128, 172, GOLD, metal=0.6, rough=0.35, add=0.8)
    c.rect(20, 190, 108, 480, None, r=5, add=0.8); c.rect(22, 192, 106, 478, None, r=5, add=-0.6)
    for i in range(12):
        c.rect(34, 400 + i * 6, 94, 402.6 + i * 6, (0.09, 0.09, 0.09), add=-1.2)
    c.disc(64, 215, 5, (0.25, 0.25, 0.25), metal=0.8)
    c.streaks(0.3, dens=0.68); c.grime(0.18); c.foot(0.6, 0.14); c.edgewear(0.6, (0.35, 0.33, 0.29), 3, tb=False); c.scratches(40, (0.4, 0.38, 0.34), 0.6, 24)


# ------------------------------------------------------------------------------------------------ shop
PACK = [(0.72, 0.10, 0.08), (0.90, 0.72, 0.10), (0.10, 0.30, 0.62), (0.12, 0.48, 0.22), (0.86, 0.42, 0.08), (0.45, 0.14, 0.45), (0.90, 0.88, 0.82),
        (0.30, 0.16, 0.08), (0.06, 0.52, 0.55), (0.78, 0.22, 0.42), (0.10, 0.10, 0.12), (0.55, 0.66, 0.20)]


def shelf(c, y0, y1, kind, x0=4, x1=None, glow=0.10):
    """A row of invented packets standing on a shelf between y0 and y1."""
    x, x1 = x0, x1 or c.w - 4
    c.rect(x0, y0, x1, y1, (0.055, 0.052, 0.05), hgt=-6, rough=0.8, glow=(glow * 0.25,) * 3)
    H = y1 - y0 - 4
    while x < x1 - 5:
        w = {"bag": rng.uniform(13, 18), "bar": rng.uniform(8, 14), "bottle": rng.uniform(7, 9), "can": 8, "mag": rng.uniform(16, 20), "tin": rng.uniform(9, 13)}[kind]
        h = H * {"bag": rng.uniform(0.8, 0.95), "bar": rng.uniform(0.35, 0.6), "bottle": rng.uniform(0.82, 0.95), "can": 0.55, "mag": 0.95, "tin": rng.uniform(0.5, 0.8)}[kind]
        col = np.array(PACK[rng.integers(len(PACK))]) * rng.uniform(0.75, 1.05)
        col2 = np.array(PACK[rng.integers(len(PACK))])
        for _ in range(int(rng.integers(2, 5))):
            if x + w > x1:
                break
            top = y1 - h + rng.uniform(-1, 1)
            g = tuple(col * glow)
            if kind == "bottle":
                c.rect(x + 1, top + h * 0.25, x + w - 1, y1, col, r=2, rough=0.2, hgt=0, glow=g); c.rect(x + w * 0.33, top, x + w * 0.67, top + h * 0.3, col * 0.8, rough=0.2, hgt=0, glow=g)
                c.rect(x + 1, top + h * 0.5, x + w - 1, top + h * 0.75, col2, glow=tuple(col2 * glow))
            else:
                c.rect(x + 0.6, top, x + w - 0.6, y1, col, r=1.5, rough=0.35, hgt=0, glow=g)
                c.rect(x + 2, top + h * 0.22, x + w - 2, top + h * 0.45, col2, glow=tuple(col2 * glow)); c.rect(x + 3, top + h * 0.6, x + w - 3, top + h * 0.68, WHITE, glow=(glow,) * 3)
            x += w
        x += rng.choice([0, 0, 0, 5])
    c.rect(x0, y1, x1, y1 + 5, (0.75, 0.75, 0.72), rough=0.4, hgt=1, glow=(glow,) * 3)
    for xx in np.arange(x0 + 8, x1 - 12, 23):
        c.rect(xx, y1 + 0.6, xx + 10, y1 + 4.6, (0.95, 0.88, 0.35), glow=(glow * 1.1, glow, glow * 0.4))


def paint_shop(S):
    c = S.at(CELLS["prod1"]); c.fill((0.3, 0.3, 0.29), 0.5)
    for i, k in enumerate(("bag", "bag", "tin", "bar", "tin")):
        shelf(c, 6 + i * 50, 46 + i * 50, k)
    c = S.at(CELLS["prod2"]); c.fill((0.3, 0.3, 0.29), 0.5)
    for i, k in enumerate(("mag", "bar", "bar", "bag", "tin")):
        shelf(c, 6 + i * 50, 46 + i * 50, k)
    c = S.at(CELLS["fridge"]); c.fill((0.10, 0.11, 0.11), 0.4)
    for d in range(3):
        x = 4 + d * 126
        c.rect(x, 22, x + 122, 250, (0.72, 0.75, 0.78), r=2, glow=(0.42, 0.46, 0.50))
        for i in range(5):
            shelf(c, 28 + i * 44, 66 + i * 44, "bottle" if i % 2 == 0 else "can", x + 5, x + 117, 0.75)
        c.rect(x, 22, x + 4, 250, (0.03, 0.03, 0.03), hgt=2); c.rect(x + 118, 22, x + 122, 250, (0.03, 0.03, 0.03), hgt=2)
        c.rect(x + 110, 110, x + 114, 170, (0.7, 0.7, 0.7), metal=0.8, rough=0.3, hgt=4)
    c.rect(0, 0, 384, 20, GREEN, glow=(0.02, 0.10, 0.07)); c.text("COLD DRINKS", 192, 10, 10, GOLDL, glow=(0.8, 0.6, 0.2))
    c = S.at(CELLS["backbar"]); c.fill((0.13, 0.11, 0.09), 0.5)
    c.rect(0, 0, 384, 26, GREEN, glow=(0.02, 0.10, 0.07)); c.text("HOT DRINKS   PIES   COFFEE", 192, 13, 11, GOLDL, glow=(0.8, 0.6, 0.2))
    c.rect(8, 34, 184, 168, (0.32, 0.33, 0.33), rough=0.5, glow=(0.05, 0.05, 0.05))
    for i in range(16):
        c.rect(10, 36 + i * 8, 182, 38 + i * 8, (0.2, 0.2, 0.2), add=-1)
    for i in range(3):
        c.rect(196 + i * 62, 34, 252 + i * 62, 120, (0.04, 0.05, 0.05), r=2, glow=(0.10, 0.08, 0.04)); c.text(("COFFEE", "ROLLS", "PIES")[i], 224 + i * 62, 48, 8, GOLDL, glow=(0.7, 0.5, 0.2))
        for j in range(4):
            c.rect(202 + i * 62, 62 + j * 13, 236 + i * 62, 65 + j * 13, (0.7, 0.7, 0.66), glow=(0.35, 0.35, 0.33)); c.rect(240 + i * 62, 62 + j * 13, 248 + i * 62, 66 + j * 13, GOLD, glow=(0.6, 0.4, 0.1))
    c.rect(200, 134, 244, 214, (0.08, 0.08, 0.085), r=4, rough=0.25, hgt=3); c.rect(206, 140, 238, 158, (0.1, 0.35, 0.45), glow=(0.1, 0.35, 0.45)); c.rect(212, 172, 232, 206, (0.02, 0.02, 0.02), hgt=0)
    c.rect(256, 128, 376, 170, (0.45, 0.28, 0.10), glow=(0.40, 0.25, 0.08)); shelf(c, 132, 166, "bar", 260, 372, 0.3)
    c.rect(0, 214, 384, 256, (0.30, 0.20, 0.12), rough=0.5, hgt=2); shelf(c, 176, 208, "tin", 256, 378, 0.12); shelf(c, 176, 208, "bar", 8, 184, 0.12)
    c = S.at(CELLS["till"]); c.fill((0.04, 0.04, 0.045), 0.3); c.rect(10, 10, 182, 118, (0.1, 0.2, 0.2), glow=(0.08, 0.22, 0.2))
    for i in range(12):
        p = PACK[i % len(PACK)]
        c.rect(18 + (i % 4) * 41, 18 + (i // 4) * 32, 54 + (i % 4) * 41, 45 + (i // 4) * 32, p, r=3, glow=tuple(np.array(p) * 0.6))
    # the far shop front: what you see through one 3 m bay of glass
    c = S.at(CELLS["front"]); c.fill((0.16, 0.155, 0.14), 0.35, glow=(0.10, 0.095, 0.08))
    c.rect(0, 0, 448, 70, (0.62, 0.62, 0.58), glow=(0.34, 0.33, 0.29))
    for x in (30, 180, 330):
        c.poly([(x, 24), (x + 80, 24), (x + 92, 40), (x - 12, 40)], (1, 1, 0.95), glow=(1, 0.96, 0.85))
    fr = S.at(CELLS["fridge"])
    c.col[74:202, 28:220] = fr.col.reshape(128, 2, 192, 2, 3).mean((1, 3)); c.glow[74:202, 28:220] = fr.glow.reshape(128, 2, 192, 2, 3).mean((1, 3))
    c.col[74:202, 228:420] = fr.col.reshape(128, 2, 192, 2, 3).mean((1, 3)); c.glow[74:202, 228:420] = fr.glow.reshape(128, 2, 192, 2, 3).mean((1, 3))
    pr = S.at(CELLS["prod1"])
    for x in (0, 230):
        c.col[186:314, x:x + 210] = pr.col[::2, 40:460:2] * 0.9; c.glow[186:314, x:x + 210] = pr.col[::2, 40:460:2] * 0.22
    c.rect(0, 314, 448, 340, (0.40, 0.39, 0.36), glow=(0.12, 0.115, 0.10)); c.rect(0, 340, 448, 384, (0.05, 0.075, 0.068), rough=0.5)
    ref = smooth(0.35, 0.8, fbm(384, 448, 1.8, 1, ax=1, ay=0.6)); c.col[:340] = c.col[:340] * 0.72 + ref[:340, :, None] * np.array((0.10, 0.12, 0.13))
    c.rough[:340] = 0.12
    for x in (0, 224, 440):
        c.rect(x, 0, x + 8, 384, (0.05, 0.07, 0.065), rough=0.4, hgt=3)
    # posters, offers of nothing in particular
    for k, bg, a, b, d in (("poster1", GREEN, "HOT", "COFFEE", "£2"), ("poster2", GOLD, "MEAL", "DEAL", "£4")):
        c = S.at(CELLS[k]); c.fill(bg, 0.4); ink = GOLDL if k == "poster1" else INK
        c.text(a, 64, 24, 20, ink); c.text(b, 64, 52, 20, ink, maxw=112)
        if k == "poster1":
            c.poly([(38, 84), (90, 84), (82, 150), (46, 150)], WHITE); c.rect(36, 76, 92, 86, (0.3, 0.17, 0.08), r=3); c.rect(41, 104, 87, 128, (0.45, 0.28, 0.12))
        else:
            for dy, cc in ((0, (0.93, 0.80, 0.52)), (13, (0.26, 0.48, 0.14)), (19, (0.80, 0.16, 0.10)), (25, (0.96, 0.84, 0.35)), (31, (0.93, 0.80, 0.52))):       # a sandwich seen from its cut side
                c.poly([(16, 92 + dy), (72, 80 + dy), (112, 100 + dy), (112, 114 + dy), (16, 106 + dy)], cc)
            c.poly([(16, 92), (72, 80), (112, 100)], (0.80, 0.62, 0.34))
        c.disc(100, 160, 25, RED if k == "poster1" else GREEN); c.text(d, 100, 160, 20, WHITE)
    c = S.at(CELLS["logs"]); c.fill((0.10, 0.07, 0.045), 0.9, hgt=-4)
    for iy in range(5):
        for ix in range(6):
            x, y, r = 11 + ix * 21 + (iy % 2) * 9, 14 + iy * 25, 10.5 + rng.uniform(-1, 1)
            c.disc(x, y, r, (0.27, 0.17, 0.10), hgt=0); c.disc(x, y, r - 2, np.array((0.68, 0.50, 0.31)) * rng.uniform(0.8, 1.05), hgt=0.5)
            for q in (3, 5.5):
                c.disc(x, y, q + 0.6, (0.52, 0.36, 0.2), r0=q)
    for y in (0, 126):
        c.rect(0, y, 128, y + 3, (0.5, 0.5, 0.5), metal=0.8, rough=0.4, hgt=4)
    for x in range(0, 128, 14):
        c.rect(x, 0, x + 1.6, 128, (0.5, 0.5, 0.5), metal=0.8, rough=0.4, hgt=4)
    c = S.at(CELLS["ice"]); c.fill((0.70, 0.78, 0.82), 0.35); c.rect(5, 5, 123, 123, (0.10, 0.30, 0.42), r=5, add=1); c.text("ICE", 64, 40, 34, WHITE)
    for k in range(6):
        a = k * math.pi / 3
        c.seg(64, 92, 64 + 22 * math.cos(a), 92 + 22 * math.sin(a), 3.4, WHITE); c.seg(64 + 13 * math.cos(a), 92 + 13 * math.sin(a), 64 + 20 * math.cos(a + 0.4), 92 + 20 * math.sin(a + 0.4), 2.4, WHITE)
        c.seg(64 + 13 * math.cos(a), 92 + 13 * math.sin(a), 64 + 20 * math.cos(a - 0.4), 92 + 20 * math.sin(a - 0.4), 2.4, WHITE)
    c.grime(0.3); c.foot(0.5, 0.2)
    c = S.at(CELLS["shop"]); c.fill(GREEN, 0.35, glow=(0.012, 0.05, 0.035)); c.text("SHOP", 192, 48, 52, GOLDL, bold=0.03, glow=(1.0, 0.76, 0.32))
    c = S.at(CELLS["hours"]); c.fill(WHITE, 0.4); c.rect(0, 0, 192, 40, GREEN); c.text("OPEN", 96, 20, 18, GOLDL); c.text("24", 66, 88, 48, INK); c.text("HRS", 138, 88, 20, INK)
    c.text("NIGHT PAY WINDOW", 96, 136, 9, INK, bold=0.01, maxw=170)


# ------------------------------------------------------------------------------------------------ signs, decals
def paint_signs(S):
    for k, bad in (("nosmoke", 1), ("noflame", 1), ("nophone", 1), ("engine", 1), ("cctv", 0), ("extinguish", 0)):
        c = S.at(CELLS[k]); c.fill(WHITE, 0.45)
        if bad:
            if k == "nosmoke":
                c.rect(20, 48, 66, 57, BLACK); c.rect(68, 48, 74, 57, BLACK)
                for q in (0, 6):
                    c.seg(69 + q, 43, 66 + q, 36, 2.4, BLACK); c.seg(66 + q, 36, 70 + q, 29, 2.4, BLACK)
            elif k == "noflame":
                c.poly([(48, 18), (60, 36), (62, 46), (56, 56), (48, 59), (40, 56), (34, 46), (38, 34), (44, 38)], BLACK); c.poly([(48, 38), (54, 48), (48, 55), (42, 48)], WHITE); c.rect(46, 60, 51, 82, BLACK)
            elif k == "nophone":
                c.rect(35, 20, 61, 76, BLACK, r=5); c.rect(39, 27, 57, 63, WHITE); c.disc(48, 69.5, 2.6, WHITE)
            else:
                c.disc(40, 48, 12, BLACK, r0=6); c.rect(50, 45, 76, 51, BLACK); c.rect(64, 50, 68, 58, BLACK); c.rect(71, 50, 75, 57, BLACK)
            c.disc(48, 48, 43, RED, r0=35); c.seg(20, 20, 76, 76, 7.5, RED)
        elif k == "cctv":
            c.fill((0.88, 0.70, 0.08), 0.45); c.poly([(18, 34), (66, 24), (70, 44), (22, 54)], BLACK); c.poly([(68, 28), (80, 24), (83, 42), (72, 42)], BLACK)
            c.seg(38, 50, 38, 72, 5, BLACK); c.seg(24, 74, 52, 74, 6, BLACK)
        else:
            c.fill(RED, 0.45); c.rect(36, 34, 58, 80, WHITE, r=6); c.rect(42, 24, 52, 36, WHITE); c.seg(52, 27, 66, 22, 5, WHITE); c.seg(42, 28, 28, 40, 4, WHITE); c.seg(28, 40, 27, 60, 4, WHITE)
        c.grime(0.2)
    for i, (nm, col, ink, _s) in enumerate((("UNLEADED", UNL, WHITE, ""), ("DIESEL", DSL, WHITE, ""), ("GOLD 97", GOLD, INK, ""), ("GOLD DIESEL", GOLDD, WHITE, ""))):
        c = S.at(CELLS["lab%d" % i]); c.fill(col, 0.35, glow=tuple(np.array(col) * 0.55 + 0.01)); c.text(nm, 112, 32, 27, ink, maxw=196, glow=tuple(np.array(ink) * 0.85) if ink is WHITE else (0.02, 0.03, 0.02))
    for i in range(10):
        c = S.at(CELLS["num%d" % i]); c.fill(GREEN, 0.35, glow=(0.01, 0.04, 0.03)); c.text(str(i), 32, 32, 42, GOLDL, bold=0.03, glow=(0.85, 0.62, 0.22))
        c = S.at(CELLS["led%d" % i]); c.fill((0.012, 0.013, 0.014), 0.25)
        led_digit(c, i, 15, 14, 34, 84, 9, (1.0, 0.98, 0.92), (0.035, 0.036, 0.038), (1.0, 0.94, 0.80))
    S.at(CELLS["blank"]).fill((0.012, 0.013, 0.014), 0.25)
    c = S.at(CELLS["notice"]); c.fill(WHITE, 0.45); c.rect(3, 3, 253, 61, (0.86, 0.68, 0.1), r=4); c.text("SWITCH OFF ENGINE", 128, 21, 15, BLACK, maxw=236); c.text("NO SMOKING  NO PHONES", 128, 44, 12, BLACK, maxw=236); c.grime(0.3)
    c = S.at(CELLS["wayin"]); c.fill(GREEN, 0.4, glow=(0.01, 0.04, 0.03)); c.text("WAY IN", 104, 32, 28, GOLDL, glow=(0.7, 0.5, 0.18)); c.seg(196, 32, 240, 32, 7, GOLDL, glow=(0.7, 0.5, 0.18)); c.seg(224, 16, 241, 32, 7, GOLDL, glow=(0.7, 0.5, 0.18)); c.seg(224, 48, 241, 32, 7, GOLDL, glow=(0.7, 0.5, 0.18))
    c = S.at(CELLS["airface"]); c.fill((0.10, 0.22, 0.40), 0.4); c.rect(8, 8, 120, 62, WHITE, r=3); c.text("AIR", 40, 34, 20, (0.05, 0.15, 0.35)); c.text("WATER", 88, 34, 12, (0.05, 0.15, 0.35), maxw=48)
    c.rect(20, 74, 76, 100, (0.02, 0.02, 0.02), r=2)
    for i, d in enumerate((3, 2)):
        led_digit(c, d, 32 + i * 18, 79, 9, 16, 2.6, (1, 0.35, 0.1), glow=(1, 0.3, 0.05))
    for i in range(4):
        c.disc(28 + i * 24, 118, 7, (0.6, 0.62, 0.62), metal=0.7, rough=0.3, add=1.5)
    c.rect(88, 74, 108, 100, (0.5, 0.5, 0.5), metal=0.8, rough=0.35); c.rect(97, 80, 99, 94, (0.02, 0.02, 0.02)); c.text("50p", 98, 107, 5, WHITE)
    c.disc(40, 172, 22, (0.03, 0.03, 0.03), r0=9, hgt=2); c.disc(88, 172, 22, (0.05, 0.16, 0.1), r0=9, hgt=2)
    c.streaks(0.4); c.grime(0.35); c.foot(0.7, 0.18); c.edgewear(0.8, (0.45, 0.44, 0.42), 3)
    c = S.at(CELLS["washface"]); c.fill(GREEN, 0.35, glow=(0.012, 0.045, 0.035)); c.text("CAR WASH", 128, 34, 30, GOLDL, bold=0.03, maxw=232, glow=(0.95, 0.7, 0.28))
    c.rect(18, 60, 238, 64, GOLD, glow=(0.5, 0.35, 0.1))
    c.poly([(48, 170), (60, 146), (92, 142), (112, 116), (160, 116), (182, 142), (208, 150), (212, 170)], GOLDL, glow=(0.85, 0.62, 0.25)); c.disc(84, 171, 14, GREEN); c.disc(84, 171, 10, GOLDL, glow=(0.8, 0.6, 0.2)); c.disc(178, 171, 14, GREEN); c.disc(178, 171, 10, GOLDL, glow=(0.8, 0.6, 0.2))
    c.poly([(116, 122), (134, 122), (134, 140), (103, 140)], GREEN); c.poly([(139, 122), (157, 122), (170, 140), (139, 140)], GREEN)
    for x in (70, 100, 130, 160, 190):
        c.disc(x, 90 + (x % 4) * 2, 4.4, GOLDL, glow=(0.6, 0.5, 0.25)); c.poly([(x - 3.6, 88 + (x % 4) * 2), (x + 3.6, 88 + (x % 4) * 2), (x, 77 + (x % 4) * 2)], GOLDL, glow=(0.6, 0.5, 0.25))
    c.text("TOKENS IN SHOP", 128, 210, 13, WHITE, glow=(0.4, 0.4, 0.38))
    c = S.at(CELLS["towel"]); c.fill((0.10, 0.28, 0.42), 0.4); c.rect(14, 14, 114, 44, WHITE, r=3); c.text("TOWELS", 64, 29, 13, (0.05, 0.15, 0.3)); c.rect(34, 58, 94, 68, (0.01, 0.01, 0.01), r=3, hgt=-4); c.poly([(42, 62), (86, 62), (80, 92), (46, 88)], (0.72, 0.80, 0.88)); c.grime(0.3); c.foot(0.5, 0.25)
    c = S.at(CELLS["bin"]); c.fill((0.06, 0.10, 0.085), 0.45); c.rect(18, 12, 110, 40, (0.008, 0.008, 0.008), r=8, hgt=-8); c.text("LITTER", 64, 62, 15, GOLDL); c.rect(18, 78, 110, 80, GOLD); c.grime(0.4); c.foot(0.7, 0.3); c.streaks(0.4)
    c = S.at(CELLS["brush"]); c.fill((0.10, 0.34, 0.58), 0.9)
    v = fbm(120, 256, 0.7, 3, ax=0.10, ay=4); c.col[:] *= (0.45 + 1.1 * v)[..., None]; c.hgt[:] += v * 6
    for i in range(8):
        c.rect(i * 32, 0, i * 32 + 13, 120, None, add=-3); c.put(c.rmask(i * 32, 0, i * 32 + 13, 120) * 0.75, (0.62, 0.14, 0.10))


def paint_decals(S):
    def blank(k, col):
        c = S.at(CELLS[k]); c.fill(col, 0.5); c.a[:] = 0; return c
    for k, n, rough in (("oil1", 5, 0.35), ("oil2", 11, 0.45), ("oil3", 3, 0.5)):
        c = blank(k, (0.035, 0.032, 0.03)); wob = fbm(256, 256, 1.7, 2) - 0.5; acc = np.zeros((256, 256))
        for i in range(n):
            q = 128 if k != "oil2" else 100
            x, y = 128 + rng.normal(0, q * 0.28), 128 + rng.normal(0, q * 0.28); r = rng.uniform(14, 52 if k != "oil2" else 26)
            x, y = np.clip(x, r + 14, 242 - r), np.clip(y, r + 14, 242 - r)
            d = np.hypot(c.xx - x, c.yy - y) + wob * r * 1.5
            acc = np.maximum(acc, smooth(r, r * 0.35, d) * rng.uniform(0.45, 0.95))
        fade = np.clip(np.minimum(np.minimum(c.xx, 256 - c.xx), np.minimum(c.yy, 256 - c.yy)) / 20, 0, 1)
        c.a[:] = acc * fade * (0.55 + 0.5 * fbm(256, 256, 1.2, 3)) * 0.85; c.rough[:] = rough
        if k == "oil3":                 # spilt diesel with a faint rainbow
            ph = (acc * 9 + wob * 5)[..., None] + np.array((0, 2.1, 4.2)); c.col[:] = 0.05 + 0.055 * (1 + np.sin(ph)); c.rough[:] = 0.16
    c = blank("patch", (0.12, 0.12, 0.122)); m = c.rmask(14, 14, 242, 242, 3); c.a[:] = m * 0.9; c.rough[:] = 0.92; g = fbm(256, 256, 0.25, 40); c.col[:] *= (0.7 + 0.7 * g)[..., None]; c.hgt[:] = g * 2
    c.put(np.clip(3 - np.abs(np.maximum(np.abs(c.xx - 128), np.abs(c.yy - 128)) - 113), 0, 1), (0.03, 0.03, 0.03), rough=0.4)
    c = blank("tyre", (0.045, 0.043, 0.042)); f = np.clip(np.minimum(c.xx, 512 - c.xx) / 130, 0, 1)
    tw = sum(np.clip(1 - np.abs(c.yy - y0 - 3 * np.sin(c.xx / 90)) / 13, 0, 1) for y0 in (28, 100)); tread = 0.65 + 0.35 * (((c.xx + np.abs(c.yy % 24 - 12)) % 9) > 3.5)
    c.a[:] = np.clip(tw * 1.6, 0, 1) * f * tread * 0.55 * (0.3 + fbm(128, 512, 1.2, 2, ax=0.5)); c.rough[:] = 0.7
    c = blank("lane", (0.07, 0.065, 0.06)); f = smooth(0, 90, c.xx) * smooth(0, 90, 512 - c.xx)
    l = np.exp(-((c.yy - 62) / 30) ** 2) + np.exp(-((c.yy - 162) / 30) ** 2) + 0.7 * np.exp(-((c.yy - 112) / 18) ** 2)
    c.a[:] = np.clip(l * f * (0.12 + 0.62 * fbm(224, 512, 1.5, 1, ax=0.5)), 0, 1) * 0.62 * smooth(0, 24, np.minimum(c.yy, 224 - c.yy)); c.rough[:] = 0.62
    def worn(c, m, lo=0.30):
        c.a[:] = np.clip(m, 0, 1) * (0.30 + 0.66 * smooth(lo, lo + 0.22, fbm(c.h, c.w, 1.0, 5))); c.rough[:] = 0.75; c.grime(0.5, (0.3, 0.29, 0.26))
    c = blank("line", (0.80, 0.80, 0.76)); worn(c, c.rmask(-9, 5, 521, 27))
    c = blank("hatch", (0.80, 0.62, 0.08)); m = np.clip(9 - np.abs(((c.xx + c.yy) % 64) - 32), 0, 1); m = np.maximum(m * c.rmask(0, 8, 512, 120), np.clip(5 - np.abs(np.abs(c.yy - 64) - 57), 0, 1)); worn(c, m)
    c = blank("arrow", (0.80, 0.80, 0.76)); a = S.a[1536:1792, 1024:1152]
    T = Sheet(128, 256); t = T.at((0, 0, 128, 256)); t.fill((0, 0, 0)); t.rect(52, 96, 76, 246, (1, 1, 1)); t.poly([(64, 8), (112, 104), (16, 104)], (1, 1, 1)); worn(c, t.col[..., 0])
    for k, rim, w in (("cover1", UNL, "U"), ("cover2", (0.08, 0.08, 0.08), "D")):
        c = blank(k, (0.20, 0.20, 0.195)); c.disc(64, 64, 60, rim, rough=0.6); c.disc(64, 64, 50, (0.24, 0.24, 0.235), rough=0.55, metal=0.4)
        g = ((c.xx.astype(int) // 7 + c.yy.astype(int) // 7) % 2) * (np.hypot(c.xx - 64, c.yy - 64) < 46); c.put(g * 0.4, (0.36, 0.36, 0.35), add=1.5)
        c.disc(64, 64, 15, (0.2, 0.2, 0.2)); c.text(w, 64, 64, 18, (0.75, 0.75, 0.7)); c.grime(0.5); c.a[:] = np.clip(60.5 - np.hypot(c.xx - 64, c.yy - 64), 0, 1)
    c = blank("drain", (0.16, 0.16, 0.16)); c.a[:] = 1; c.metal[:] = 0.4
    for i in range(24):
        c.rect(i * 8 + 1.5, 10, i * 8 + 5.5, 54, (0.008, 0.008, 0.008), hgt=-6)
    c.rect(0, 0, 192, 5, (0.4, 0.39, 0.36), metal=0); c.rect(0, 59, 192, 64, (0.4, 0.39, 0.36), metal=0); c.grime(0.6)


# ------------------------------------------------------------------------------------------------ brand
def logo(c, cx, cy, r, glow=1.0, ring=True):
    """Our own mark: a drop of fuel cut like a gold nugget."""
    g = lambda col: tuple(np.array(col) * glow)
    if ring:
        c.disc(cx, cy, r, GOLD, glow=g((0.62, 0.44, 0.13))); c.disc(cx, cy, r * 0.91, DEEP, glow=g((0.006, 0.03, 0.022)))
    s = r * 0.76
    P = lambda *q: [(cx + x * s, cy + y * s) for x, y in q]
    L, M, Dk, H = GOLDL, GOLD, GOLDD, (1.0, 0.94, 0.68)
    for col, pts in ((M, P((0, -1), (0.36, -0.30), (0, -0.12))), (L, P((0, -1), (-0.36, -0.30), (0, -0.12))), (L, P((-0.36, -0.30), (-0.68, 0.26), (-0.22, 0.24), (0, -0.12))),
                     (Dk, P((0.36, -0.30), (0.68, 0.26), (0.24, 0.24), (0, -0.12))), (H, P((0, -0.12), (0.24, 0.24), (0, 0.52), (-0.22, 0.24))), (M, P((-0.68, 0.26), (-0.55, 0.70), (0, 0.52), (-0.22, 0.24))),
                     (Dk, P((0.68, 0.26), (0.55, 0.70), (0, 0.52), (0.24, 0.24))), (M, P((-0.55, 0.70), (0, 0.98), (0, 0.52))), ((0.45, 0.29, 0.07), P((0.55, 0.70), (0, 0.98), (0, 0.52)))):
        c.poly(pts, col, glow=g(np.array(col) * 0.92))


def paint_brand(name):
    B = Sheet(BRAND_W, BRAND_H); bg = (0.008, 0.032, 0.024)
    a, b = (name.split(" ", 1) + [""])[:2]
    c = B.at(BRAND_CELLS["b_word"]); c.fill(DEEP, 0.3, glow=bg); logo(c, 128, 128, 104)
    c.text(name, 624, 122, 112, GOLDL, bold=0.035, maxw=740, glow=(0.98, 0.74, 0.30)); c.rect(256, 212, 990, 218, GOLD, glow=(0.6, 0.42, 0.12))
    c = B.at(BRAND_CELLS["b_logo"]); c.fill(DEEP, 0.3, glow=bg); logo(c, 128, 128, 118)
    c = B.at(BRAND_CELLS["b_head"]); c.fill(DEEP, 0.3, glow=bg); logo(c, 104, 128, 90)
    c.text(a, 352, 88, 74, GOLDL, bold=0.035, maxw=280, glow=(0.98, 0.74, 0.30)); c.text(b, 352, 178, 74, GOLDL, bold=0.035, maxw=280, glow=(0.98, 0.74, 0.30))
    c = B.at(BRAND_CELLS["b_tall"]); c.fill(DEEP, 0.3, glow=bg); logo(c, 128, 88, 78); c.text(name, 128, 212, 36, GOLDL, bold=0.03, maxw=234, glow=(0.98, 0.74, 0.30))
    return B


def save(path, rgb, a=None):
    h, w = rgb.shape[:2]
    im = bpy.data.images.new(os.path.basename(path), w, h, alpha=a is not None)
    im.colorspace_settings.name = "Non-Color"       # numbers are already as they must be stored
    px = np.ones((h, w, 4), np.float32); px[..., :3] = np.clip(rgb, 0, 1)
    if a is not None:
        px[..., 3] = np.clip(a, 0, 1)
        im.alpha_mode = "CHANNEL_PACKED"
    im.pixels.foreach_set(px[::-1].ravel()); im.filepath_raw = path; im.file_format = "PNG"; im.save(); bpy.data.images.remove(im)


def build(folder, name):
    S = Sheet(N, N)
    paint_strips(S); paint_surfaces(S); paint_signs(S); paint_pump(S); paint_shop(S); paint_decals(S)
    h = S.hgt
    gx, gy = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.22, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.22
    n = np.stack([-gx, gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True)
    save(os.path.join(folder, "fuel_trim_color.png"), S.col, S.a)
    save(os.path.join(folder, "fuel_trim_normal.png"), n * 0.5 + 0.5)
    save(os.path.join(folder, "fuel_trim_orm.png"), np.stack([np.ones_like(h), np.clip(S.rough, 0.05, 1), np.clip(S.metal, 0, 1)], -1))
    save(os.path.join(folder, "fuel_trim_glow.png"), S.glow)
    B = paint_brand(name)
    save(os.path.join(folder, "fuel_brand_color.png"), B.col); save(os.path.join(folder, "fuel_brand_glow.png"), B.glow)
