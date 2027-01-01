# The painted atlas of the story's items (assets/models/items/): 4 x 4 cells of 512 pixels, everything made here by
# numpy, no photograph, no lettering of any real maker. Used by items_build.py.
#   0 dark canvas  1 olive canvas  2 webbing | zip | felt     3 book cloth, leather
#   4 carton (shoes)  5 carton (drills)  6 brown paper | label   7 crate boards
#   8 brass, steel / black enamel, rust   9 biscuit tin   10 bank notes, page edges   11 oilcloth
#  12 sacking | earth   13 checked cloth   14 note, map / paper, watch face   15 orange, white / rubber, red
import numpy as np

CELL = 512
N = 4
SIZE = CELL * N
rng = np.random.default_rng(271)


def noise(n=CELL, beta=1.6, seed=None, m=None, stretch=(1.0, 1.0)):
    """Tileable cloud noise 0..1; beta: how smooth."""
    m = m or n
    r = np.random.default_rng(seed if seed is not None else rng.integers(1 << 30))
    f = np.fft.rfft2(r.standard_normal((n, m)))
    fy = np.fft.fftfreq(n)[:, None] * n * stretch[0]
    fx = np.fft.rfftfreq(m)[None, :] * m * stretch[1]
    k = np.sqrt(fx * fx + fy * fy)
    k[0, 0] = 1.0
    f = f / k ** beta
    f[0, 0] = 0
    a = np.fft.irfft2(f, (n, m))
    lo, hi = np.percentile(a, [1, 99])
    return np.clip((a - lo) / (hi - lo), 0, 1)


def hexc(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


def fill(h, w, c):
    return np.ones((h, w, 3)) * hexc(c)


def mix(a, b, t):
    if np.ndim(t) == 2:
        t = t[..., None]
    if isinstance(b, str):
        b = hexc(b)
    return a * (1 - t) + b * t


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def grid(h, w):
    return np.mgrid[0:h, 0:w].astype(float)


def line(shape, p, q, width):
    """Coverage of a line from p to q (x, y pixels, y down)."""
    y, x = grid(*shape)
    p = np.array(p, float)
    q = np.array(q, float)
    d = q - p
    ln = max((d * d).sum(), 1e-6)
    t = np.clip(((x - p[0]) * d[0] + (y - p[1]) * d[1]) / ln, 0, 1)
    dist = np.hypot(x - p[0] - t * d[0], y - p[1] - t * d[1])
    return np.clip(width * 0.5 + 0.7 - dist, 0, 1)


def poly(shape, pts, width, closed=False):
    out = np.zeros(shape)
    n = len(pts)
    for i in range(n if closed else n - 1):
        out = np.maximum(out, line(shape, pts[i], pts[(i + 1) % n], width))
    return out


def rect(shape, x0, y0, x1, y1):
    y, x = grid(*shape)
    return ((x >= x0) & (x < x1) & (y >= y0) & (y < y1)).astype(float)


def weave(h, w, p):
    """Canvas: height of a plain weave with p pixels a thread."""
    y, x = grid(h, w)
    a = (np.floor(x / p) + np.floor(y / p)) % 2
    warp = np.sin(np.pi * ((x / p) % 1.0))
    weft = np.sin(np.pi * ((y / p) % 1.0))
    return np.where(a > 0, warp * (0.6 + 0.4 * weft), weft * (0.6 + 0.4 * warp))


def writing(shape, x0, y0, x1, rows, gap, seed, width=1.3):
    """Rows of a slanting hand that says nothing."""
    r = np.random.default_rng(seed)
    out = np.zeros(shape)
    for k in range(rows):
        x = x0 + r.uniform(0, 6)
        base = y0 + k * gap
        end = x1 - r.uniform(0, (x1 - x0) * (0.5 if k == rows - 1 else 0.12))
        while x < end:
            word = r.integers(3, 8)
            pts = [(x, base)]
            for _ in range(word):
                tall = gap * r.choice([0.28, 0.3, 0.32, 0.62])
                pts += [(x + 2.2, base - tall), (x + 3.4, base - r.uniform(0, 1.5))]
                x += r.uniform(3.6, 5.2)
            out = np.maximum(out, poly(shape, pts, width))
            x += 5.5
    return out


class Atlas:
    def __init__(self):
        self.col = np.ones((SIZE, SIZE, 3)) * 0.5
        self.h = np.zeros((SIZE, SIZE))        # height, in pixels of depth
        self.rough = np.ones((SIZE, SIZE)) * 0.8
        self.metal = np.zeros((SIZE, SIZE))

    def put(self, cell, col, h, rough, metal=0.0, sub=(0.0, 0.0, 1.0, 1.0)):
        """sub: x0, y0, x1, y1 of the cell (y down)."""
        cy, cx = divmod(cell, N)
        y0 = int((cy + sub[1]) * CELL)
        x0 = int((cx + sub[0]) * CELL)
        s = np.s_[y0:y0 + col.shape[0], x0:x0 + col.shape[1]]
        self.col[s] = np.clip(col, 0, 1)
        self.h[s] = h
        self.rough[s] = np.clip(rough, 0.04, 1)
        self.metal[s] = metal


def canvas(base, light, dirt, seed):
    w = weave(CELL, CELL, 2.5)
    big = noise(beta=1.9, seed=seed)
    mid = noise(beta=1.2, seed=seed + 1)
    c = fill(CELL, CELL, base)
    c = c * (0.78 + 0.34 * w[..., None])
    worn = smooth(0.56, 0.95, big * 0.6 + mid * 0.5)
    c = mix(c, light, worn * 0.5 * (0.45 + 0.55 * w))
    c = mix(c, dirt, smooth(0.6, 0.95, noise(beta=1.7, seed=seed + 2)) * 0.45)
    # pale crease lines where it has been folded for years
    cr = np.abs(noise(beta=1.8, seed=seed + 3) - 0.5)
    crease = np.clip(1 - cr / 0.012, 0, 1) * smooth(0.4, 0.8, noise(beta=1.6, seed=seed + 4))
    c = mix(c, light, crease * 0.45)
    speck = rng.random((CELL, CELL)) > 0.9985
    c = mix(c, "#8f8a7c", speck * 0.5)
    h = w * 0.7 + big * 7.0 + crease * 1.2
    return c, h, 0.88 - 0.1 * worn


def board(shape, base, dark, seed, along=1):
    """Sawn timber, grain along x (1) or y (0)."""
    h, w = shape
    st = (9.0, 0.7) if along else (0.7, 9.0)
    g = noise(max(h, w), 1.25, seed, stretch=(st[1], st[0]))[:h, :w]
    fine = noise(max(h, w), 0.7, seed + 1, stretch=(0.35, 14.0) if along else (14.0, 0.35))[:h, :w]
    c = fill(h, w, base)
    c = mix(c, dark, smooth(0.35, 0.9, g) * 0.55 + fine * 0.22)
    return c, g * 1.6 + fine * 1.5


def carton(seed):
    fl = noise(CELL, 1.0, seed, stretch=(0.2, 6.0))
    c = fill(CELL, CELL, "#a98456")
    c = c * (0.9 + 0.16 * fl[..., None])
    c = mix(c, "#7c5c36", smooth(0.5, 1.0, noise(beta=1.9, seed=seed + 1)) * 0.35)
    fib = rng.random((CELL, CELL))
    c = mix(c, "#6d4f2d", (fib > 0.985) * 0.25)
    y, x = grid(CELL, CELL)
    flute = np.sin(x * 2 * np.pi / 7.0)
    return c, flute * 0.25 + noise(beta=1.7, seed=seed + 2) * 2.0


def up_arrows(shape, x, y, s):
    m = np.zeros(shape)
    for k in (0, 1):
        ox = x + k * s * 1.05
        m = np.maximum(m, poly(shape, [(ox, y + s), (ox, y)], s * 0.2))
        m = np.maximum(m, poly(shape, [(ox - s * 0.36, y + s * 0.38), (ox, y), (ox + s * 0.36, y + s * 0.38)], s * 0.2))
    return np.maximum(m, line(shape, (x - s * 0.5, y + s * 1.25), (x + s * 1.55, y + s * 1.25), s * 0.16))


def build():
    a = Atlas()
    C = CELL
    S = (C, C)
    # 0, 1: the two canvases
    a.put(0, *canvas("#252b33", "#69707a", "#4a4334", 11))
    a.put(1, *canvas("#4a4a2c", "#8b8660", "#3a2f1f", 31))
    # 2: webbing (top half), zip (third quarter), felt / lining (last quarter)
    y, x = grid(C, C)
    c = fill(C, C, "#1c1f23")
    h = np.zeros(S)
    r = np.full(S, 0.8)
    m = np.zeros(S)
    t = y < 256
    rib = np.sin(y * 2 * np.pi / 10.0) * 0.5 + 0.5                       # ribs run along x
    tw = np.sin((x + (np.floor(y / 5.0) % 2) * 3) * 2 * np.pi / 6.0) * 0.5 + 0.5
    web = mix(fill(C, C, "#202327"), "#5b5f63", (rib * 0.35 + tw * 0.25) * (0.5 + 0.7 * noise(beta=1.5, seed=50)))
    edge = np.minimum(y % 128, 127 - y % 128)
    st = ((x % 12) < 7) & (np.abs(edge - 14) < 1.6)
    web = mix(web, "#9a968a", st * 0.75)
    c = np.where(t[..., None], web, c)
    h = np.where(t, rib * 1.8 + tw + st * 1.2, h)
    z = (y >= 256) & (y < 384)
    zy = y - 320
    tape = mix(fill(C, C, "#17191c"), "#3b3e42", noise(beta=0.8, seed=51) * 0.6)
    tooth = (np.abs(zy) < 13) & (((x + np.where(zy > 0, 4, 0)) % 8) < 5)
    tape = mix(tape, "#a8a294", tooth * 1.0)
    tape = mix(tape, "#77736a", ((np.abs(np.abs(zy) - 44) < 1.5) & ((x % 11) < 7)) * 0.8)
    c = np.where(z[..., None], tape, c)
    h = np.where(z, tooth * 3.0, h)
    r = np.where(z & tooth, 0.38, r)
    m = np.where(z & tooth, 0.9, m)
    f = y >= 384
    felt = mix(fill(C, C, "#101113"), "#26282b", noise(beta=0.7, seed=52))
    c = np.where(f[..., None], felt, c)
    a.put(2, c, h, r, m)
    # 3: old oxblood book cloth (left two thirds), calf leather (right third)
    c = fill(C, C, "#5a2320")
    w = weave(C, C, 3.0)
    c = c * (0.86 + 0.2 * w[..., None])
    c = mix(c, "#93604a", smooth(0.55, 1.0, noise(beta=1.7, seed=60)) * 0.5)
    c = mix(c, "#2c1210", smooth(0.6, 1.0, noise(beta=1.5, seed=61)) * 0.5)
    pores = noise(beta=0.9, seed=62)
    lea = mix(fill(C, C, "#3a261a"), "#644531", noise(beta=1.0, seed=63) * 0.45)
    lea = mix(lea, "#20140d", smooth(0.62, 0.95, pores) * 0.35)
    rgt = x > 344
    c = np.where(rgt[..., None], lea, c)
    fr = poly(S, [(26, 26), (318, 26), (318, 486), (26, 486)], 3, True) + poly(S, [(38, 38), (306, 38), (306, 474), (38, 474)], 1.4, True)
    fr = np.clip(fr, 0, 1) * smooth(0.25, 0.6, noise(beta=1.2, seed=64))
    c = mix(c, "#b08d4c", fr * 0.85)
    a.put(3, c, np.where(rgt, pores * 3.0, w * 0.7 - fr * 1.5), np.where(rgt, 0.55, 0.82), fr * 0.5)
    # 4, 5: cartons. Rows from the top: a long side (0..192), an end (left) and a plain end (right) (192..384), the taped top (384..512)
    for cell, kind in ((4, "shoe"), (5, "drill")):
        c, h = carton(70 + cell)
        ink = np.zeros(S)
        if kind == "shoe":
            # a trainer drawn with a few strokes
            def shoe(ox, oy, s):
                p = [(0, 0), (0.02, -0.34), (0.16, -0.42), (0.3, -0.3), (0.52, -0.22), (0.78, -0.12), (0.98, -0.06), (1.0, 0.0)]
                q = poly(S, [(ox + u * s, oy + v * s) for u, v in p], 4, True)
                q = np.maximum(q, line(S, (ox - 2, oy + 9), (ox + s + 2, oy + 9), 9))
                for k in range(3):
                    q = np.maximum(q, line(S, (ox + s * (0.34 + 0.09 * k), oy - s * (0.3 - 0.035 * k)), (ox + s * (0.3 + 0.09 * k), oy - s * (0.16 - 0.02 * k)), 3))
                return q
            ink = np.maximum(ink, shoe(58, 126, 150))
            ink = np.maximum(ink, shoe(46, 330, 110))
            col = "#33425c"
        else:
            def drill(ox, oy, s):
                q = line(S, (ox + s * 0.1, oy), (ox + s * 0.62, oy), s * 0.2)
                q = np.maximum(q, line(S, (ox + s * 0.62, oy), (ox + s * 0.76, oy), s * 0.12))
                q = np.maximum(q, line(S, (ox + s * 0.76, oy), (ox + s * 1.02, oy), s * 0.035))
                q = np.maximum(q, line(S, (ox + s * 0.24, oy), (ox + s * 0.17, oy + s * 0.42), s * 0.14))
                return np.maximum(q, line(S, (ox + s * 0.06, oy + s * 0.48), (ox + s * 0.3, oy + s * 0.48), s * 0.12))
            ink = np.maximum(ink, drill(54, 74, 150))
            ink = np.maximum(ink, drill(40, 258, 112))
            col = "#8a2f1c"
        ink = np.maximum(ink, up_arrows(S, 420, 66, 44))
        for k in range(3):
            ink = np.maximum(ink, line(S, (250, 78 + 18 * k), (250 + (120, 96, 62)[k], 78 + 18 * k), 6))
        ink = np.maximum(ink, rect(S, 0, 170, 512, 178) * 0.8)
        ink *= 0.55 + 0.45 * smooth(0.15, 0.5, noise(beta=0.9, seed=90 + cell))
        c = mix(c, col, ink * 0.82)
        # the taped top
        tp = rect(S, 0, 424, 512, 472)
        c = mix(c, "#c0a171", tp * 0.55)
        c = mix(c, "#5b452b", rect(S, 0, 446, 512, 449) * 0.7)
        # scuffs and rubbed edges
        for yy in (0, 192, 384):
            c = mix(c, "#cfb184", np.clip(1 - np.abs(y - yy) / 5.0, 0, 1) * noise(beta=1.0, seed=99 + yy) * 0.8)
        c = mix(c, "#caa878", smooth(0.75, 1.0, noise(beta=1.3, seed=101 + cell)) * 0.4)
        a.put(cell, c, h + tp * 1.2, 0.86 - tp * 0.45)
    # 6: brown paper (left 3/4), a parcel label (right quarter, top half), parcel tape (right quarter, below)
    cre = np.abs(noise(beta=1.6, seed=110) - 0.5)
    cre2 = np.abs(noise(beta=1.3, seed=111) - 0.5)
    c = fill(C, C, "#9c7447") * (0.92 + 0.14 * noise(C, 0.9, 112, stretch=(0.3, 5.0))[..., None])
    k1 = np.clip(1 - cre / 0.02, 0, 1)
    k2 = np.clip(1 - cre2 / 0.015, 0, 1)
    c = mix(c, "#c49c69", k1 * 0.45 + k2 * 0.25)
    c = mix(c, "#6f4f2d", smooth(0.6, 1, noise(beta=1.8, seed=113)) * 0.3)
    h = k1 * 2.5 + k2 * 1.6 + noise(beta=1.9, seed=114) * 5
    r = np.full(S, 0.8)
    lb = (x >= 384) & (y < 256)
    lab = fill(C, C, "#e6e2d6")
    q = np.zeros(S)
    xx = 396
    rr = np.random.default_rng(5)
    while xx < 498:
        ww = rr.integers(1, 5)
        q = np.maximum(q, rect(S, xx, 176, xx + ww, 236))
        xx += ww + rr.integers(2, 5)
    q = np.maximum(q, writing(S, 398, 60, 494, 5, 24, 7, 1.8))
    q = np.maximum(q, rect(S, 392, 12, 504, 32))
    lab = mix(lab, "#23262b", q * 0.88)
    c = np.where(lb[..., None], lab, c)
    tb = (x >= 384) & (y >= 256)
    c = np.where(tb[..., None], fill(C, C, "#b98f55") * (0.94 + 0.1 * noise(beta=1.0, seed=115)[..., None]), c)
    a.put(6, c, np.where(x >= 384, 0.0, h), np.where(tb, 0.32, np.where(lb, 0.5, r)))
    # 7: eight sawn boards, one above the other, 64 pixels each
    for k in range(8):
        base, dark = [("#9a7c54", "#5c4529"), ("#8d7049", "#4f3a22"), ("#a38762", "#644d30"), ("#86694a", "#4a3621")][k % 4]
        c, h = board((64, C), base, dark, 120 + k * 3)
        yy, xx = grid(64, C)
        c = mix(c, "#33261a", np.clip(1 - np.minimum(yy, 63 - yy) / 3.0, 0, 1) * 0.7)
        nails = np.zeros((64, C))
        for nx in (16, 496):
            for ny in (18, 46):
                nails = np.maximum(nails, np.clip(3.2 - np.hypot(xx - nx, yy - ny), 0, 1))
                c = mix(c, "#6a3f22", np.clip(1 - np.hypot((xx - nx) * 1.6, (yy - ny - 5) * 0.5) / 9, 0, 1) * 0.5)
        c = mix(c, "#2b2320", nails)
        c = mix(c, "#6f6a5e", smooth(0.6, 1.0, noise(C, 1.6, 150 + k)[:64]) * 0.35)
        a.put(7, c, h - nails, 0.88, 0.0, (0.0, k / 8.0, 1, 1))
    # 8: metals
    H = C // 2
    n1 = noise(H, 1.4, 160)
    n2 = noise(H, 0.9, 161)
    c = mix(fill(H, H, "#a57f3c"), "#4d3a1c", smooth(0.5, 1, n1) * 0.7)
    c = mix(c, "#d8b76a", smooth(0.7, 1, n2) * 0.4)
    a.put(8, c, n2 * 0.8, 0.34 + 0.3 * n1, 0.95, (0, 0, 1, 1))
    c = mix(fill(H, H, "#8d9093"), "#4a4642", smooth(0.45, 1, noise(H, 1.4, 162)) * 0.6)
    a.put(8, c, n2 * 0.6, 0.38 + 0.25 * n1, 0.9, (0.5, 0, 1, 1))
    chip = smooth(0.72, 0.78, noise(H, 1.25, 163))
    c = mix(fill(H, H, "#15161a"), "#2b2c31", noise(H, 1.6, 164))
    c = mix(c, "#6d4a30", chip * 0.85)
    a.put(8, c, -chip * 1.5, 0.3 + chip * 0.5, 0.25 + 0.2 * chip, (0, 0.5, 1, 1))
    c = mix(fill(H, H, "#6b3c20"), "#2e1a10", smooth(0.4, 1, noise(H, 1.2, 165)))
    c = mix(c, "#a4632f", smooth(0.65, 1, noise(H, 0.9, 166)) * 0.6)
    a.put(8, c, noise(H, 0.9, 167) * 2.5, 0.88, 0.2, (0.5, 0.5, 1, 1))
    # 9: the biscuit tin: the lid (0..320 square), a side band (320..448), below it plain tin
    c = fill(C, C, "#7c1f26")
    cx, cy = 160.0, 160.0
    rad = np.hypot(x - cx, y - cy)
    ang = np.arctan2(y - cy, x - cx)
    gold = np.zeros(S)
    for q in (14, 24):
        gold = np.maximum(gold, poly(S, [(q, q), (320 - q, q), (320 - q, 320 - q), (q, 320 - q)], 3 if q == 14 else 1.5, True))
    gold = np.maximum(gold, np.clip(2.5 - np.abs(rad - 104), 0, 1))
    star = 58 + 30 * np.cos(ang * 8)
    c = mix(c, "#e3d3a6", (np.clip(star - rad + 0.5, 0, 1)) * 0.95)
    c = mix(c, "#2f5a50", np.clip(30 + 10 * np.cos(ang * 8 + np.pi) - rad, 0, 1))
    gold = np.maximum(gold, np.clip(9 - rad, 0, 1))
    for k in range(24):
        t0 = k * np.pi / 12
        gold = np.maximum(gold, np.clip(4.2 - np.hypot(x - cx - 92 * np.cos(t0), y - cy - 92 * np.sin(t0)), 0, 1))
    for qx in (44, 276):
        for qy in (44, 276):
            gold = np.maximum(gold, np.clip(8 + 5 * np.cos(4 * np.arctan2(y - qy, x - qx)) - np.hypot(x - qx, y - qy), 0, 1))
    low = (y >= 320) & (y < 448)
    band = np.clip(14 - np.abs(((x % 64) - 32)) - np.abs(y - 384), 0, 1) + np.clip(1.6 - np.abs(np.abs(y - 384) - 40), 0, 1)
    gold = np.where(low, np.clip(band, 0, 1), np.where((y < 320) & (x < 320), gold, 0))
    c = mix(c, "#c9a552", gold * 0.95)
    plain = (y >= 448) | ((x >= 320) & (y < 320))
    c = np.where(plain[..., None], fill(C, C, "#8a8880"), c)
    rs = smooth(0.62, 0.74, noise(beta=1.35, seed=170) + 0.25 * np.clip(1 - np.minimum(np.minimum(x % 320, 319 - x % 320), np.minimum(y % 320, 319 - y % 320)) / 26.0, 0, 1))
    c = mix(c, "#5e3318", rs * 0.85)
    c = mix(c, "#3a2415", smooth(0.7, 1, noise(beta=1.0, seed=171)) * 0.4)
    a.put(9, c, gold * 1.2 - rs * 1.5 + noise(beta=1.8, seed=172) * 3, 0.36 + 0.5 * rs, 0.45 - 0.35 * rs)
    # 10: bank notes of no bank: a bundle's top (0..512 x 0..224), its other colour (224..448), page edges (448..512)
    for k, (base, ink1, ink2) in enumerate((("#cfd3bd", "#3e6a62", "#7a5a86"), ("#d6cbb4", "#8a4a36", "#4e6a86"))):
        W, Hn = 512, 224
        yy, xx = grid(Hn, W)
        n = fill(Hn, W, base)
        wv = np.zeros((Hn, W))
        for j in range(16):
            wv = np.maximum(wv, np.clip(1.1 - np.abs(yy - Hn / 2 - 74 * np.sin(xx / 41.0 + j * 0.393) * np.cos(xx / 163.0)), 0, 1))
        n = mix(n, ink1, wv * 0.9)
        n = mix(n, ink1, 0.16)
        ro = np.hypot((xx - 392), (yy - 112))
        an = np.arctan2(yy - 112, xx - 392)
        for j in range(5):
            n = mix(n, ink2, np.clip(1.6 - np.abs(ro - (26 + 11 * j + 6 * np.cos(an * 12 + j))), 0, 1) * 0.75)
        n = mix(n, ink1, np.clip(1.5 - np.abs(np.hypot((xx - 118) / 1.25, yy - 112) - 58), 0, 1) * 0.9)
        for j in range(9):
            n = mix(n, ink1, np.clip(1.2 - np.abs(np.hypot((xx - 118) / 1.25, yy - 112) - 6 * j), 0, 1) * 0.4)
        bd = np.minimum(np.minimum(xx, W - 1 - xx), np.minimum(yy, Hn - 1 - yy))
        n = mix(n, ink2, np.clip(3 - np.abs(bd - 14), 0, 1) * 0.7)
        n = n * (0.93 + 0.1 * noise(W, 1.4, 180 + k)[:Hn][..., None])
        a.put(10, n, 0.0, 0.85, 0.0, (0, k * 224 / 512.0, 1, 1))
    yy, xx = grid(64, C)
    pg = fill(64, C, "#cfc6ab") * (0.72 + 0.34 * noise(C, 0.5, 185, stretch=(20.0, 0.25))[:64][..., None])
    a.put(10, pg, np.sin(yy * np.pi) * 0.8, 0.9, 0.0, (0, 448 / 512.0, 1, 1))
    # 11: oilcloth, black green, cracked and shining on the folds
    n1 = noise(beta=1.7, seed=190)
    cr = np.clip(1 - np.abs(noise(beta=1.25, seed=191) - 0.5) / 0.014, 0, 1)
    c = mix(fill(C, C, "#1d231d"), "#4a4d38", smooth(0.45, 1, n1) * 0.75)
    c = mix(c, "#7a7358", cr * 0.35)
    c = mix(c, "#5b4a33", smooth(0.62, 1, noise(beta=1.5, seed=192)) * 0.45)
    a.put(11, c, n1 * 9 - cr * 1.6, 0.42 + 0.3 * noise(beta=1.3, seed=193))
    # 12: sacking (upper half), turned earth (lower half)
    w = weave(H, C, 3.2)
    c = fill(H, C, "#9b8660") * (0.62 + 0.5 * w[..., None])
    c = mix(c, "#5b4a30", smooth(0.5, 1, noise(C, 1.6, 200)[:H]) * 0.55)
    a.put(12, c, w * 1.6 + noise(C, 1.8, 201)[:H] * 6, 0.93)
    n1 = noise(C, 1.1, 202)[:H]
    n2 = noise(C, 0.6, 203)[:H]
    c = mix(fill(H, C, "#3d2c1c"), "#6d5236", n1 * 0.7)
    c = mix(c, "#1f150d", smooth(0.6, 1, n2) * 0.7)
    c = mix(c, "#a79a80", smooth(0.93, 0.97, n2 * 0.6 + n1 * 0.45) * 0.8)       # bits of chalk
    a.put(12, c, n1 * 9 + n2 * 4, 0.97, 0.0, (0, 0.5, 1, 1))
    # 13: a worn checked cloth
    w = weave(C, C, 4.0)
    c = fill(C, C, "#7a7566")
    bx = ((x % 64) < 26)
    by = ((y % 64) < 26)
    c = mix(c, "#3b4a55", bx * 0.42)
    c = mix(c, "#3b4a55", by * 0.42)
    c = mix(c, "#8a3a30", (((x + 19) % 64) < 4) * 0.5 + (((y + 19) % 64) < 4) * 0.5)
    c = c * (0.76 + 0.32 * w[..., None])
    c = mix(c, "#4a4032", smooth(0.55, 1, noise(beta=1.7, seed=210)) * 0.45)
    a.put(13, c, w * 1.5 + noise(beta=1.8, seed=211) * 7, 0.92)
    # 14: note, map, account sheet, watch face, 256 each
    def paper(seed, tone="#d8ccab"):
        p = fill(H, H, tone) * (0.9 + 0.14 * noise(H, 1.5, seed)[..., None])
        yy, xx = grid(H, H)
        e = np.minimum(np.minimum(xx, 255 - xx), np.minimum(yy, 255 - yy))
        p = mix(p, "#8d7347", np.clip(1 - e / 20.0, 0, 1) * 0.5 * noise(H, 1.2, seed + 1))
        f = np.clip(1 - np.abs(yy - 128) / 2.0, 0, 1) + np.clip(1 - np.abs(xx - 128) / 2.0, 0, 1)
        return mix(p, "#a08c60", np.clip(f, 0, 1) * 0.5), f
    SH = (H, H)
    p, f = paper(220)
    p = mix(p, "#1f2a44", writing(SH, 26, 62, 232, 5, 30, 21, 2.0) * 0.88)
    p = mix(p, "#1f2a44", writing(SH, 140, 226, 228, 1, 30, 22, 2.0) * 0.88)
    a.put(14, p, f * 1.5, 0.88)
    p, f = paper(223, "#cbb98c")
    ink = np.zeros(SH)
    for ox, oy, s in ((70, 60, 20), (100, 52, 15), (128, 62, 18), (86, 82, 12), (60, 176, 12), (84, 190, 14), (112, 182, 10), (134, 196, 13), (96, 210, 11), (152, 178, 12)):
        k = np.linspace(0, 2 * np.pi, 8)[:-1]
        ink = np.maximum(ink, poly(SH, [(ox + s * np.cos(t) * (1 + 0.2 * np.sin(3 * t + ox)), oy + 0.7 * s * np.sin(t)) for t in k], 2.2, True))
    ink = np.maximum(ink, poly(SH, [(206, 10), (196, 70), (210, 120), (190, 180), (200, 246)], 2.2))
    ink = np.maximum(ink, poly(SH, [(220, 10), (210, 70), (224, 120), (204, 180), (214, 246)], 2.2))
    ink = np.maximum(ink, writing(SH, 40, 128, 150, 1, 24, 31, 1.6))
    p = mix(p, "#2a2016", ink * 0.85)
    p = mix(p, "#8c1d1a", np.maximum(line(SH, (100, 170), (124, 194), 5), line(SH, (124, 170), (100, 194), 5)) * 0.95)
    a.put(14, p, f * 1.5, 0.88, 0.0, (0.5, 0, 1, 1))
    p, f = paper(226, "#dcd6c4")
    ink = np.zeros(SH)
    for k in range(9):
        ink = np.maximum(ink, line(SH, (22, 60 + 19 * k), (234, 60 + 19 * k), 1.0) * 0.5)
    ink = np.maximum(ink, line(SH, (176, 44), (176, 220), 1.2) * 0.7)
    ink = np.maximum(ink, writing(SH, 28, 57, 160, 8, 19, 41, 1.5))
    ink = np.maximum(ink, writing(SH, 186, 57, 222, 8, 19, 42, 1.5))
    ink = np.maximum(ink, writing(SH, 60, 30, 190, 1, 26, 43, 2.0))
    p = mix(p, "#22232a", ink * 0.85)
    a.put(14, p, f * 1.5, 0.86, 0.0, (0, 0.5, 1, 1))
    # the watch stopped at twenty to nine: hour hand past half way from 8 to 9, minute hand on the 8
    yy, xx = grid(H, H)
    p = fill(H, H, "#e4dcc4") * (0.94 + 0.08 * noise(H, 1.5, 229)[..., None])
    ink = np.zeros(SH)
    for k in range(60):
        t0 = k * np.pi / 30
        r0, wd = (92, 3.4) if k % 5 == 0 else (106, 1.4)
        ink = np.maximum(ink, line(SH, (128 + r0 * np.sin(t0), 128 - r0 * np.cos(t0)), (128 + 114 * np.sin(t0), 128 - 114 * np.cos(t0)), wd))
    ink = np.maximum(ink, np.clip(1.4 - np.abs(np.hypot(xx - 128, yy - 128) - 118), 0, 1))
    for t0, ln, wd in ((np.radians(260), 56, 7), (np.radians(240), 92, 4.4)):
        ink = np.maximum(ink, line(SH, (128 - 12 * np.sin(t0), 128 + 12 * np.cos(t0)), (128 + ln * np.sin(t0), 128 - ln * np.cos(t0)), wd))
    ink = np.maximum(ink, np.clip(7 - np.hypot(xx - 128, yy - 128), 0, 1))
    p = mix(p, "#15161a", ink * 0.95)
    a.put(14, p, 0.0, 0.22, 0.0, (0.5, 0.5, 1, 1))
    # 15: orange plastic, white sleeve, black rubber, red paint
    sc = smooth(0.6, 0.95, noise(H, 0.9, 230, stretch=(0.4, 3.0)))
    dirt = smooth(0.5, 1, noise(H, 1.6, 231))
    c = mix(mix(fill(H, H, "#c8481a"), "#e88a5a", sc * 0.45), "#4a3524", dirt * 0.4)
    a.put(15, c, sc * 0.8, 0.5 + 0.3 * dirt)
    yy, xx = grid(H, H)
    hx = np.clip(np.cos(xx * 0.7) * np.cos(yy * 0.4 + xx * 0.35) * np.cos(yy * 0.4 - xx * 0.35), 0, 1)
    c = mix(fill(H, H, "#c9cac6") * (0.93 + 0.07 * hx[..., None]), "#6a5c49", dirt * 0.55 + sc * 0.2)
    a.put(15, c, hx * 0.5, 0.36 + 0.3 * dirt, 0.0, (0.5, 0, 1, 1))
    c = mix(fill(H, H, "#17181a"), "#4b4a46", smooth(0.5, 1, noise(H, 1.2, 232)) * 0.6)
    a.put(15, c, noise(H, 0.7, 233) * 1.4, 0.8, 0.0, (0, 0.5, 1, 1))
    chip = smooth(0.7, 0.76, noise(H, 1.3, 234))
    c = mix(mix(fill(H, H, "#8e1b1c"), "#5a0f12", dirt * 0.6), "#4a2c1c", chip * 0.9)
    a.put(15, c, -chip * 1.4, 0.36 + chip * 0.45, 0.1, (0.5, 0.5, 1, 1))
    return a


def maps(a):
    """(albedo 2048, normal 1024, orm 1024) as float arrays, row 0 at the top."""
    h = a.h.reshape(SIZE // 2, 2, SIZE // 2, 2).mean((1, 3))
    # inside its own cell only: no ridge along the border of two cells
    dx = np.zeros_like(h)
    dy = np.zeros_like(h)
    dx[:, 1:-1] = (h[:, 2:] - h[:, :-2]) * 0.5
    dy[1:-1] = (h[2:] - h[:-2]) * 0.5
    edge = np.arange(SIZE // 2) % (CELL // 4)
    e = (edge == 0) | (edge == CELL // 4 - 1)
    dx[:, e] = 0
    dy[e] = 0
    k = 0.55
    n = np.dstack([-dx * k, dy * k, np.ones_like(h)])           # OpenGL: green up
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    r = a.rough.reshape(SIZE // 2, 2, SIZE // 2, 2).mean((1, 3))
    m = a.metal.reshape(SIZE // 2, 2, SIZE // 2, 2).mean((1, 3))
    return a.col, n * 0.5 + 0.5, np.dstack([np.ones_like(r), r, m])
