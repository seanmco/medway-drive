# Medway Drive police road props: spike strip, cone, barrier, stop sign (docs/POLICE_MODELS.md).
#
#   blender-launcher.exe --background --python <abs>/tools/blender/pol_props.py [-- quick]
# Log: tools/blender/pol_props.log, ends "DONE". Writes assets/models/pol_spikes.glb, pol_cone.glb, pol_barrier.glb,
# pol_sign.glb, pol_spike_link.glb (one node Body each, origin on the ground in the middle, traffic side +Z) and previews/pol_props.png.
import bpy, os, sys, math
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import pol_common as C
import pol_kit as K
from pol_kit import loft, rrect, clip2
from pol_common import Part, log, _nrm
import char_render as RND
import pol_build as B

C.MAT.update({"cone_orange": ((0.85, 0.13, 0.01), 1, 0.0, 0.55, None),
              "sign_red": ((0.62, 0.012, 0.015), 1, 0.0, 0.4, None),
              "reflect_white": ((0.88, 0.89, 0.9), 1, 0.0, 0.3, None)})

_letter = K.letter


def letter(ch, w=0.64, s=0.21, c=0.2):
    """pol_kit's block letters plus S and T for the stop sign."""
    R = lambda x0, y0, x1, y1: [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    t, m = s * 0.88, 0.5
    if ch == "T":
        return w, [R(0, 1 - t, w, 1), R(w / 2 - s / 2, 0, w / 2 + s / 2, 1 - t)]
    if ch == "S":
        k = 0.12
        return w, [[(k, 1 - t), (w - k, 1 - t), (w - k, 1), (k, 1)], [(w - k, 1 - t), (w, 1 - t), (w, 1 - k), (w - k, 1)],
                   [(0, m + k), (s, m + t / 2), (s, 1 - t), (0, 1 - k)], [(0, 1 - k), (s, 1 - t), (k, 1 - t), (k, 1)],
                   [(k, m - t / 2), (w - k, m - t / 2), (w - k, m + t / 2), (k, m + t / 2)], [(0, m + k), (k, m - t / 2), (k, m + t / 2), (s, m + t / 2)],
                   [(w - s, t), (w, k), (w, m - k), (w - s, m - t / 2)], [(w - s, m - t / 2), (w, m - k), (w - k, m + t / 2), (w - k, m - t / 2)],
                   [(k, 0), (w - k, 0), (w - k, t), (k, t)], [(w - k, 0), (w, k), (w - s, t), (w - k, t)], [(0, k), (k, 0), (k, t), (0, t)]]
    return _letter(ch, w, s, c)


K.letter = letter


class Panel:
    """A flat board: draw() lays convex 2D shapes (u right, v up as the reader sees them) on its face."""

    def __init__(s, pt, c, up, nrm):
        s.pt, s.c, s.up, s.n = pt, np.array(c, float), _nrm(np.array(up, float)), _nrm(np.array(nrm, float))
        s.r = np.cross(s.up, s.n)

    def draw(s, q, mat, off=0.002):
        s.pt.flat([s.c + s.r * a + s.up * b + s.n * off for a, b in q], mat, s.n)

    def text(s, t, h, u0, v0, mat, off=0.004):
        qs, w = K.word(t, h)
        for q in qs:
            s.draw([(u0 + a - w / 2, v0 + b - h / 2) for a, b in q], mat, off)


def spikes():
    """6 m strip across the road (along X): folding lattice, yellow and black pads, three rows of steel spikes."""
    p = Part()
    n, L = 20, 6.0
    w = L / n
    for i in range(n):
        x = -L / 2 + (i + 0.5) * w
        mat = "police_yellow" if i % 2 == 0 else "trim_black"
        p.obox((x, 0.013, 0), ((1, 0, 0), (0, 1, 0), (0, 0, 1)), (w - 0.012, 0.026, 0.40), mat, skip=((1, -1),))
        for k, z in enumerate((-0.12, 0.0, 0.12)):
            for dx in (-0.075, 0.075):
                a = np.array([x + dx + (0.0375 if k == 1 else 0), 0.024, z])
                p.cyl(a, a + np.array([0, 0.062, 0]), 0.011, 4, "chrome", r2=0.001)
    for sg in (1, -1):      # bright end blocks with a pull loop, so the ends of the strip show
        x = sg * (L / 2 + 0.07)
        p.box((x, 0.05, 0), (0.14, 0.10, 0.44), "reflect_white", skip=((1, -1),))
        p.box((x, 0.05, 0), (0.145, 0.045, 0.445), "sign_red", skip=((1, -1), (1, 1)))
        p.beam((x + sg * 0.07, 0.06, 0.09), (x + sg * 0.17, 0.05, 0.09), 0.02, 0.02, "trim_black")
        p.beam((x + sg * 0.07, 0.06, -0.09), (x + sg * 0.17, 0.05, -0.09), 0.02, 0.02, "trim_black")
        p.beam((x + sg * 0.17, 0.05, -0.10), (x + sg * 0.17, 0.05, 0.10), 0.02, 0.02, "trim_black")
    return p


def spike_link():
    """One link of the strip for a MultiMesh rolled out link by link (police_roadblocks.gd, LINK 0.35 m along X): the
    pad comes first (surface 0, white, for the instance colour), then the spikes."""
    p, w = Part(), 0.33
    p.obox((0, 0.013, 0), ((1, 0, 0), (0, 1, 0), (0, 0, 1)), (w, 0.026, 0.42), "reflect_white", skip=((1, -1),))
    for k, z in enumerate((-0.13, 0.0, 0.13)):
        for dx in (-0.09, 0.07):
            a = np.array([dx + (0.02 if k == 1 else 0), 0.024, z])
            p.cyl(a, a + np.array([0, 0.062, 0]), 0.011, 4, "chrome", r2=0.001)
    return p


def cone():
    """0.75 m, orange with a white sleeve carrying a blue band."""
    p, sg = Part(), 14
    rad = lambda y: 0.155 + (0.035 - 0.155) * (y - 0.04) / 0.71
    loft(p, [[(a * k, y, b * k) for a, b in rrect(0.42, 0.42, 0.06, 2)] for y, k in ((0.0, 1.0), (0.028, 1.0), (0.042, 0.93))], "trim_black", crease=0.5, cap=(False, True))
    ys = [0.04, 0.27, 0.36, 0.44, 0.53, 0.72, 0.75]
    mt = ["cone_orange", "reflect_white", "police_blue", "reflect_white", "cone_orange", "cone_orange"]
    for a, b, m in zip(ys[:-1], ys[1:], mt):
        g = 0.003 if m in ("reflect_white", "police_blue") else 0.0
        p.cyl((0, a, 0), (0, b, 0), rad(a) + g, sg, m, r2=(rad(b) + g) if b < 0.74 else 0.02, cap_b="trim_black" if b > 0.74 else None)
    return p


def barrier():
    """2.4 m folding barrier: a chevron board and a word board, both faces, on two A legs, two blue lamps."""
    p = Part()
    for sg in (1, -1):
        x = sg * 1.0
        for z in (0.30, -0.30):
            p.beam((x, 0.0, z), (x, 1.0, 0.0), 0.05, 0.035, "steel", (0, 0, 1))
            p.box((x, 0.015, z), (0.09, 0.03, 0.12), "rubber", skip=((1, -1),))
        p.beam((x, 0.28, -0.22), (x, 0.28, 0.22), 0.03, 0.03, "steel")
        c = np.array([x, 1.03, 0])
        p.box(c, (0.14, 0.07, 0.10), "trim_black")
        loft(p, [[c + np.array([a * k, y, b * k]) for a, b in rrect(0.12, 0.09, 0.03, 1)] for y, k in ((0.035, 1), (0.12, 1), (0.145, 0.75))], "light_blue", cap=(False, True))
    for y, h in ((0.80, 0.30), (0.42, 0.22)):
        p.box((0, y, 0), (2.4, h, 0.05), "reflect_white")
        for nz in (1, -1):
            pn = Panel(p, (0, y, nz * 0.025), (0, 1, 0), (0, 0, nz))
            box = [(-1.19, -h / 2 + 0.01), (1.19, -h / 2 + 0.01), (1.19, h / 2 - 0.01), (-1.19, h / 2 - 0.01)]
            if y < 0.6:         # leaning blocks
                for i in range(-1, 13):
                    x = -1.2 + i * 0.2
                    q = clip2([(x, -h / 2), (x + 0.2, -h / 2), (x + 0.2 + 0.2, h / 2), (x + 0.2, h / 2)], box)
                    if q:
                        pn.draw(q, "police_yellow" if i % 2 else "police_blue")
            else:
                for sg in (1, -1):
                    for i in range(3):
                        x = 0.56 + 0.22 * i
                        q = clip2([(sg * x, -h / 2), (sg * (x + 0.22), -h / 2), (sg * (x + 0.22), h / 2), (sg * x, h / 2)], box)
                        pn.draw(q, "police_yellow" if i % 2 else "police_blue")
                pn.text("POLICE", 0.21, 0, 0, "police_blue")
    return p


def sign():
    """A two-sided folding board: POLICE in white on blue over STOP in white on red."""
    p = Part()
    H, W = 1.12, 0.84
    for nz in (1, -1):
        up = _nrm(np.array([0, 1.0, -nz * 0.22]))
        nr = _nrm(np.array([0, 0.22, nz * 1.0]))
        c = np.array([0, 0.09, nz * 0.29]) + up * (H / 2)
        p.obox(c - nr * 0.012, ((1, 0, 0), up, nr), (W, H, 0.024), "trim_black")
        pn = Panel(p, c, up, nr)
        r = lambda y0, y1, e: [(-W / 2 + e, y0), (W / 2 - e, y0), (W / 2 - e, y1), (-W / 2 + e, y1)]
        pn.draw(r(-H / 2 + 0.02, H / 2 - 0.02, 0.02), "reflect_white", 0.002)
        pn.draw(r(0.10, H / 2 - 0.045, 0.045), "police_blue", 0.004)
        pn.draw(r(-H / 2 + 0.045, 0.075, 0.045), "sign_red", 0.004)
        pn.text("POLICE", 0.165, 0, 0.31, "reflect_white", 0.006)
        pn.text("STOP", 0.235, 0, -0.22, "reflect_white", 0.006)
        for sx in (1, -1):
            a = np.array([sx * (W / 2 - 0.05), 0.0, nz * 0.31])
            p.beam(a, a + up * 0.16, 0.05, 0.03, "steel", (0, 0, 1))
    p.box((0, 1.185, 0), (0.30, 0.05, 0.07), "trim_black")
    return p


MODELS = {"spikes": spikes, "spike_link": spike_link, "cone": cone, "barrier": barrier, "sign": sign}


def main(quick):
    C.reset()
    obs = {}
    for k, f in MODELS.items():
        p = f()
        V = np.array(p.v)
        o = C.make_object("Body", p)
        log("pol_%s %d tris, %d materials, size %s, min %s" % (k, p.tris(), len(set(p.m)), np.round(V.max(0) - V.min(0), 3), np.round(V.min(0), 3)))
        if not quick:
            C.export(os.path.join(C.MODELS, "pol_%s.glb" % k), [o])
        o.name = "pol_" + k
        obs[k] = o
    RND.setup_scene(res=(960, 600))
    shots = [("spikes", (0.35, -1, 0.45), 7.5, 50, (0, 0, 0)), ("spikes", (0.5, -1, 0.5), 1.3, 50, (2.6, 0, 0.03)), ("cone", (0.4, -1, 0.35), 1.9, 50, (0, 0, 0.36)),
             ("barrier", (0.4, -1, 0.25), 4.2, 50, (0, 0, 0.55)), ("barrier", (-0.5, 1, 0.3), 4.2, 50, (0, 0, 0.55)), ("sign", (0.45, -1, 0.25), 2.8, 50, (0, 0, 0.6))]
    paths = []
    for i, (k, d, dist, lens, tgt) in enumerate(shots):
        for kk, o in obs.items():
            o.hide_render = kk != k
        q = os.path.join(C.TMP, "pol_props_%d.png" % i)
        RND.shoot(q, tgt, d, dist, lens=lens)
        paths.append(q)
    B.tile(paths, os.path.join(C.PREVIEWS, "pol_props.png"), 3)
    log("preview pol_props.png")


if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "pol_props.log"))
    try:
        main("quick" in sys.argv)
    except Exception:
        import traceback
        log(traceback.format_exc())
    log("DONE")
