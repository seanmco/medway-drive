# Buildings on the Strood side of the Medway Tunnel (Medway City Estate), for scripts/lm_sv_tunnel_west.gd.
#   blender-launcher.exe --background --python tools/blender/tw_build.py -- <project folder> <log file> [group ...]
# Writes assets/models/tw_<group>.glb and scripts/lm_sv_tunnel_west_data.gd (outlines, signs, heights).
# Outlines are the mapped footprints (data/tiles). Eaves and ridges are the laser survey figures of the tiles where they have
# them, and measured by eye against the mapped widths where they do not. All signs are trade words, no real shop names.
import sys, os, json, math, random, traceback
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tw_kit as K
from tw_kit import B, Edge, mid, offset, norm_ring

LOW = -1.6
OFF, MUST, DGREY, SILVER, PALE = "tw_sheet_off", "tw_sheet_must", "tw_sheet_dgrey", "tw_sheet_silver", "tw_sheet_pale"
BLUE, OLIVE, GGREEN, ROOF, WHITE = "tw_sheet_blue", "tw_sheet_olive", "tw_sheet_ggreen", "tw_sheet_roof", "tw_sheet_white"
OFFICE, LYING, LEAN = "tw_brick_office", "tw_flat_pale", "tw_sheet_lean"
RED, BUFF, OCHRE, BROWN, BDARK, BASE = "tw_brick_red", "tw_brick_buff", "tw_brick_ochre", "tw_brick_brown", "tw_brick_dark", "tw_brick_base"
PANEL, TERRA, FLAT = "#525d58", "#8c4433", "#6f7476"      # signs and trims: our own colours, no firm's
INK = "#f2f1ec"


def R(t):
    return [tuple(float(v) for v in p.split(",")) for p in t.split()]


def roller(e, u, w, h, col="#8f969a", frame=None):
    """A roller shutter door standing on the ground."""
    if frame:
        e.rect(frame, u - w / 2 - 0.18, u + w / 2 + 0.18, 0, h + 0.18, 0.04)
    e.rect(col, u - w / 2, u + w / 2, 0, h, 0.06)
    if not K.FAR:
        for i in range(1, int(h / 0.6)):
            e.rect("#7b8286" if col.startswith("#8f") else "#8f8879" if col.startswith("#b") else "#24507e", u - w / 2, u + w / 2, i * 0.6 - 0.03, i * 0.6 + 0.02, 0.07)


def door(e, u, col, w=0.95, h=2.1, step=True):
    if K.FAR:
        return
    e.rect("#d8d8d4", u - w / 2 - 0.08, u + w / 2 + 0.08, 0, h + 0.08, 0.04)
    e.rect(col, u - w / 2, u + w / 2, 0, h, 0.06)
    if step:
        e.box("#a5a39c", u - w / 2 - 0.2, u + w / 2 + 0.2, LOW, 0.12, 0.5)


def board(b, e, u, h, w, t, col, text, ink=INK, size=0.5, o=0.1):
    """A flat sign board with a line of lettering."""
    e.box(col, u - w / 2, u + w / 2, h - t / 2, h + t / 2, o, 0.0, "FLRTB", True)
    if text:
        b.sign(e, text, u, h, size, ink, w * 0.9, o + 0.03)


def parapet(b, h, col="#5b6165", roof=FLAT, drop=0.35):
    b.cap(roof, h - drop)
    for e in b.edges():
        e.f(col, [(e.L, -0.25, h - drop), (0, -0.25, h - drop), (0, -0.25, h), (e.L, -0.25, h)])
        e.f(col, [(0, 0, h), (e.L, 0, h), (e.L, -0.25, h), (0, -0.25, h)])


# ------------------------------------------------------------------------------------- petrol station and drive-through

def canopy():
    b = B("FuelCanopy", R("-1050,-1203.3 -1049.7,-1214.8 -1067.5,-1215.3 -1067.3,-1223.8 -1026.7,-1222.8 -1026.9,-1214.3 -1045.3,-1214.8 -1045.6,-1203.2"))
    b.solid = False
    H = 6.2
    b.walls("#3a6f70", H - 0.95, H)
    b.cap("#b9bbb8", H)
    b.cap("#eeeeea", H - 0.95, under=True)
    for x in (-1061, -1050, -1043.5, -1036.5, -1030):      # lights under the canopy
        for z in (-1221.2, -1217.2):
            p = norm_ring([(x - 0.8, z - 0.35), (x + 0.8, z - 0.35), (x + 0.8, z + 0.35), (x - 0.8, z + 0.35)])
            b.cap("tw_lamp", H - 0.97, p, under=True)
    for e in b.edges():
        e.box("#28494c", 0, e.L, H - 0.93, H - 0.78, 0.05, 0, "FTB", True)
        e.box("#f4f3ee", 0, e.L, H - 0.78, H - 0.55, 0.04, 0, "FTB", True)
    for x in (-1047.0, -1040.0, -1033.0):      # between the mapped lanes
        z = -1219.2
        q = lambda a, c: [(x - a, z - c), (x + a, z - c), (x + a, z + c), (x - a, z + c)]
        b.walls("#f1f1ee", LOW, H - 0.95, q(0.17, 0.17))
        b.slab("#b4b2aa", LOW, 0.16, 0, q(2.7, 0.6))
        b.boxes.append([x, z, 0.6, 5.0])
        for s in (-1, 1):
            p = [(x + s * 1.5 - 0.5, z - 0.3), (x + s * 1.5 + 0.5, z - 0.3), (x + s * 1.5 + 0.5, z + 0.3), (x + s * 1.5 - 0.5, z + 0.3)]
            b.slab("#e9e8e2", 0.16, 1.95, 0, p, False)
            b.boxes.append([x + s * 1.5, z, 0.5, 2.0])
            if not K.FAR:
                for e in [Edge(b, *t) for t in zip(norm_ring(p), norm_ring(p)[1:] + norm_ring(p)[:1])]:
                    if e.L > 0.8:
                        e.rect("#3a6f70", 0, e.L, 1.5, 1.95, 0.02)
                        e.rect("#1a1c1e", 0.2, e.L - 0.2, 1.0, 1.4, 0.02)
                        for i in range(3):
                            e.rect(("#2f7d43", "#1d1f21", "#c8a23a")[i], 0.22 + i * 0.22, 0.34 + i * 0.22, 0.45, 0.9, 0.05)
                b.slab("#565c60", 0.16, 0.9, 0, [(x + s * 2.45 - 0.18, z - 0.18), (x + s * 2.45 + 0.18, z - 0.18), (x + s * 2.45 + 0.18, z + 0.18), (x + s * 2.45 - 0.18, z + 0.18)], False)
    # a plain board on the roof edge
    e = b.edge((-1026.7, -1222.8), (-1026.9, -1214.3))
    e.box("#eceae2", e.L / 2 - 1.6, e.L / 2 + 1.6, H + 0.25, H + 1.65, 0.12, -0.1, "FLRTB", True)
    e.f("#3a6f70", [(e.L / 2 + 1.6, -0.1, H + 0.25), (e.L / 2 - 1.6, -0.1, H + 0.25), (e.L / 2 - 1.6, -0.1, H + 1.65), (e.L / 2 + 1.6, -0.1, H + 1.65)])
    b.sign(e, "FUEL", e.L / 2, H + 0.95, 0.75, "#28494c", 2.8, 0.15)
    b.sign(b.edge((-1067.3, -1223.8), (-1026.7, -1222.8)), "FUEL", 20, H - 0.3, 0.4, "#f1efe6", 3.0, 0.06)
    return b


def fuelshop():
    b = B("FuelShop", R("-1028.3,-1202.8 -1051.3,-1203.3 -1051.6,-1188.5 -1028.6,-1188"))
    H, D = 4.3, 2.6
    # the lean-to runs along the east end; the smooth grey box stands behind it
    box = R("-1031,-1202.86 -1051.3,-1203.3 -1051.6,-1188.5 -1031.3,-1188.06")
    b.walls("#565c60", LOW, H, box)
    b.cap("#7b7f80", H - 0.05, box)
    e = b.edge((-1028.3, -1202.8), (-1028.6, -1188))
    e.rect(LEAN, 0, e.L, LOW, 2.45)
    for s in (b.edge((-1028.3, -1202.8), (-1051.3, -1203.3)), b.edge((-1051.6, -1188.5), (-1028.6, -1188))):
        u = [0, 2.75] if math.dist(s.p, (-1028.3, -1202.8)) < 1 or math.dist(s.p, (-1028.6, -1188)) < 1 else [s.L - 2.75, s.L]
        s.f("#8a887e", [(u[0], 0, LOW), (u[1], 0, LOW), (u[1], 0, D + 0.5 if u[0] == 0 else 2.45), (u[0], 0, 2.45 if u[0] == 0 else D + 0.5)])
    e.f(ROOF, [(-0.1, 0.25, 2.4), (e.L + 0.1, 0.25, 2.4), (e.L + 0.1, -2.75, 3.15), (-0.1, -2.75, 3.15)])
    e.box("#3f4548", -0.1, e.L + 0.1, 2.28, 2.42, 0.25, 0, "FB", True)
    south = b.edge((-1051.6, -1188.5), (-1028.6, -1188))
    for i, u in enumerate((5.5, 11.0, 16.0)):
        if not K.FAR:
            south.rect("#d7d9d8", u - 0.75, u + 0.75, 1.1, 2.1, 0.03)
            south.rect(("#7fa6b8", "#b8a47f", "#8fb39a")[i], u - 0.65, u + 0.65, 1.2, 2.0, 0.05)
    door(south, south.L - 1.6, "#6d7376")
    for i in range(1, 9):
        if not K.FAR:
            south.rect("#4a5054", i * 2.5 - 0.02, i * 2.5 + 0.02, 0, H, 0.015)
    for u0, u1, h0, h1 in ((17.0, 19.5, H, H + 1.0), (14.0, 16.0, H, H + 0.7)):
        south.box("#b4b8b8", u0, u1, h0, h1, -0.8, -2.6, "FLRT")
        south.box("#b4b8b8", u0, u1, h0, h1, -0.8, -2.6, "FLRT")
    if not K.FAR:
        for u in (13.0, 16.6, 20.2):
            south.box("#c3c6c6", u, u + 0.05, H, H + 1.1, -0.2, -0.25)
        for h in (0.55, 1.1):
            south.box("#c3c6c6", 13.0, 20.25, H + h - 0.04, H + h, -0.2, -0.25)
        for u in (18.4, 18.9):
            south.box("#c3c6c6", u, u + 0.05, 0.4, H + 1.1, 0.25, 0.2)
        for i in range(12):
            south.box("#c3c6c6", 18.4, 18.95, 0.5 + i * 0.35, 0.54 + i * 0.35, 0.25, 0.2, "FT")
    front = b.edge((-1028.3, -1202.8), (-1051.3, -1203.3))
    f0 = 3.2 if math.dist(front.p, (-1028.3, -1202.8)) < 1 else 0.4
    n = 7
    w = (front.L - 3.6) / n
    for i in range(n):
        front.win(f0 + w * (i + 0.5), 0.25, w - 0.12, 2.4, "#3b4043", (0, 0), lit=0.95)
    board(b, front, f0 + n * w / 2, 3.3, 9.0, 0.75, "#28546b", "CORNER STORE", size=0.42)
    west = b.edge((-1051.3, -1203.3), (-1051.6, -1188.5))
    west.win(4.0, 0.25, 4.0, 2.4, "#3b4043", (1, 0), lit=0.9)
    # aerial
    p = e.pt(8.0, -1.5, 0)
    b.bar("#9a9d9d", (p[0], 3.0, p[2]), (p[0], 6.6, p[2]), 0.05)
    b.bar("#9a9d9d", (p[0], 6.4, p[2] - 0.9), (p[0], 6.5, p[2] + 0.9), 0.04)
    return b


def grill():
    b = B("DriveThrough", R("-1050.3,-1174.4 -1066.6,-1172.9 -1064.2,-1146.6 -1061.4,-1143.6 -1058.6,-1143.8 -1058.7,-1145.1 -1047.6,-1146.1"))
    H = 2.95
    b.walls("tw_brick_buff", LOW, H)
    north = R("-1050.3,-1174.4 -1066.6,-1172.9 -1065.2,-1157.9 -1048.9,-1159.6")
    south = R("-1048.9,-1159.6 -1065.2,-1157.9 -1063.9,-1143.3 -1047.6,-1144.9")
    b.hip("tw_tile_brown", H, 1.15, 1.7, 0.55, south, "#d6d3c8", "#4a3328", "#5f6263")
    b.hip("#3f5a48", H, 1.3, 1.5, 0.6, north, "#d6d3c8", "#33493b", "#5f6263")
    for e in b.edges(4):
        n = max(1, round(e.L / 3.1))
        for i, u in enumerate(e.bays(n, 0.4)):
            if i % 4 == 3:
                e.rect("tw_timber", u - 1.2, u + 1.2, 0.1, H - 0.25, 0.04)
            else:
                e.win(u, 0.55, 2.3, 2.05, "#2a2d2f", (1, 0), lit=0.9)
        if not K.FAR:
            e.box("#8f7a5a", 0, e.L, 0.3, 0.42, 0.05, 0, "FT")
    e = b.edge((-1050.3, -1174.4), (-1047.6, -1146.1))
    door(e, e.L * 0.42, "#2a2d2f", 1.9, 2.2, False)
    b.sign(e, "GRILL", e.L * 0.78, H + 0.75, 0.6, "#ece5d2", 4.0, 0.25)
    b.sign(e, "DRIVE THROUGH", e.L * 0.2, H + 0.7, 0.42, INK, 6.0, 0.25)
    s = b.edge((-1058.7, -1145.1), (-1047.6, -1146.1))
    s.box("#33373a", 2, 4.2, 1.0, 2.2, 0.45, 0, "FLRTB", True)
    return b


# ------------------------------------------------------------------------------------- Maritime Close

def showroom():
    b = B("CarShowroom", R("-1165,-1207.9 -1180,-1208.5 -1180.9,-1184 -1167.3,-1183.5 -1166.6,-1203.3 -1165.2,-1203.3"))
    H = 5.1
    b.walls("#b9bfc3", LOW, H)
    b.slab("#a7adb1", H, H + 0.16, 0.12)
    S = b.edge((-1180.9, -1184), (-1167.3, -1183.5))
    E = b.edge((-1167.3, -1183.5), (-1166.6, -1203.3))
    for e, n in ((S, 4), (E, 6)):
        for u in e.bays(n, 0.5):
            w = (e.L - 1.0) / n
            e.win(u, 0.15, w - 0.08, 2.95, "#d3d7d9", (0, 0), lit=0.95)
        for i in range(1 if K.FAR else 5):
            h = 3.2 + i * 0.16
            e.box("#4b5156", 0.2, e.L - 0.2, h, h + (0.75 if K.FAR else 0.06), 0.4, 0.05, "FTB", True)
        if not K.FAR:
            for u in e.bays(int(e.L / 2.4), 0):
                e.rect("#a3a9ad", u - 0.015, u + 0.015, 4.05, H, 0.012)
    S.box("#eceeee", S.L - 0.4, S.L + 0.02, 0, 4.05, 0.42, 0, "FLRT", True)
    b.sign(S, "NEW CARS", S.L / 2, 4.55, 0.6, "#33383c", 5.0, 0.06)
    b.sign(E, "CAR SALES", E.L * 0.34, 4.55, 0.62, "#33383c", 6.0, 0.06)
    E.box("#4d565b", E.L - 3.0, E.L + 0.6, 0, 4.7, 0.75, 0, "FLRTB", True)
    E.rect("#2a2d2f", E.L - 2.5, E.L - 0.2, 0.05, 3.2, 0.78)
    if not K.FAR:
        S.rect("#4f6f7c", 2.4, 3.9, 0.4, 2.6, 0.08)
    return b


def workshop():
    q = R("-1181.9,-1210.2 -1201.5,-1210.8 -1202.1,-1191.2 -1182.5,-1190.6")
    b = B("CarWorkshop", q)
    b.walls("tw_sheet_white", LOW, 8.6)      # by eye: it stands clear of the showroom (the survey figure, 5.4 m, hides it)
    b.gable(ROOF, "tw_sheet_white", [q[3], q[2], q[1], q[0]], 8.6, 0.7, 0.2, 0.15, "#8e9498")
    e = b.edge(q[2], q[3])
    for u in (3.6, 9.8, 16.0):
        roller(e, u, 4.2, 4.0)
    return b


def stairoffice():
    A, Bq, C, D = R("-1175.6,-1163.8 -1161.1,-1169.3 -1153.8,-1150.2 -1168.3,-1144.7")
    b = B("StairOffice", [A, Bq, C, D])
    H = 7.6
    b.walls(RED, LOW, 3.5)
    b.walls("tw_sheet_streak", 3.5, H)
    b.gable(ROOF, "tw_sheet_streak", [A, Bq, C, D], H, 1.15, 0.45, 0.6, "#e6e5dd")
    BL = "#2a62a0"
    end = b.edge(A, Bq)
    for u in end.bays(3, 0.8):
        end.win(u, 4.9, 1.15, 1.35, BL, (0, 0))
    if not K.FAR:
        end.rect("#8a8d8e", end.L * 0.3, end.L * 0.3 + 0.5, 1.6, 2.1, 0.03)
    st = b.edge(Bq, C)
    flip = math.dist(st.p, Bq) > 1
    P = lambda u: st.L - u if flip else u
    for u, w in ((3.0, 1.2), (12.4, 1.2), (17.2, 1.5)):
        st.win(P(u), 4.9, w, 1.35, BL, (0, 0))
    door(st, P(8.6), "#c9ccc9")
    st.rect("#e6e7e4", P(8.6) - 0.5, P(8.6) + 0.5, 3.6, 5.8, 0.05)
    st.win(P(13.6), 1.0, 1.4, 1.2, BL, (0, 0))
    # stair: landing by the upper door, flight running down away from the street
    K1 = "#25282a"
    a, c = sorted((P(7.2), P(10.0)))
    st.box(K1, a, c, 3.42, 3.56, 1.3, 0, "FLRTB", True)
    f0, f1 = P(10.0), P(16.0)
    for o in (0.15, 1.25):
        b.bar(K1, st.pt(f0, o, 3.5), st.pt(f1, o, 0.1), 0.08, 0.26, True)
        b.bar(K1, st.pt(f0, o, 4.55), st.pt(f1, o, 1.1), 0.05)
        b.bar(K1, st.pt(P(7.2), o, 4.6), st.pt(f0, o, 4.6), 0.05)
        for i in range(7):
            t = i / 6
            u = f0 + (f1 - f0) * t
            b.bar(K1, st.pt(u, o, 3.5 - 3.4 * t), st.pt(u, o, 4.55 - 3.45 * t), 0.04)
    for i in range(14):
        t = (i + 0.5) / 14
        u = f0 + (f1 - f0) * t
        st.box("#3b3f41", u - 0.15, u + 0.15, 3.5 - 3.4 * t - 0.03, 3.5 - 3.4 * t, 1.25, 0.15, "FTB")
    for u in (P(7.3), P(9.9)):
        b.bar(K1, st.pt(u, 1.2, 0), st.pt(u, 1.2, 3.5), 0.1)
    board(b, st, P(3.0), 3.9, 3.4, 1.4, "#e9eaec", "TRADE\nPARK", "#26407c", 0.42)
    board(b, st, P(2.6), 1.9, 2.0, 2.5, "#2a55a0", "ESTATE\nOFFICE", INK, 0.3, 0.14)
    end.box("#b9b9b1", 0.1, 0.19, 0, H, 0.12, 0.02)      # one thin rainwater pipe
    return b


def traderow():
    A, Bq, C, D = R("-1165.5,-1113.9 -1157.9,-1100.7 -1104.4,-1130.2 -1111.8,-1144.8")
    b = B("TradeRow", [A, Bq, C, D])
    H = 6.2
    b.walls("tw_sheet_streak", LOW, H)
    b.gable(ROOF, "tw_sheet_streak", [C, D, A, Bq], H, 0.8, 0.25, 0.25, "#d5d6d1")
    g = b.edge(C, D)
    e0 = 0.42
    board(b, g, g.L * e0, 4.4, 4.4, 1.5, "#5c6a63", "ELECTRICAL", "#f1ead8", 0.55)
    board(b, g, g.L * e0, 2.75, 5.6, 1.5, "#26292b", "CABLE & LIGHTING", INK, 0.4)
    y = b.edge(D, A)
    n = 7
    for i, u in enumerate(y.bays(n, 1.2)):
        roller(y, u - 1.2, 4.0, 4.2, "#2c5f94" if i % 3 == 1 else "#8f969a")
        door(y, u + 2.2, "#2c5f94")
        board(b, y, u, 5.2, 5.4, 0.85, ("#2d4f8c", "#e8e8e4", "#a8322a", "#e8e8e4", "#26292b", "#2d6a4a", "#e8e8e4")[i],
              ("ELECTRICAL", "PLUMBING", "TYRES", "PAINT", "MOTOR SPARES", "TILES", "GLASS")[i], INK if i % 2 == 0 and i != 6 else "#2b3550", 0.42)
    y.band("#2c5f94", H - 0.28, H, 0.08)
    for e in (y, g):
        for u in (0.12, e.L - 0.12):
            e.box("#2c5f94", u - 0.12, u + 0.12, 0, H, 0.1, 0, "FLR", True)
    k = b.edge(Bq, C)
    for u in k.bays(7, 1.0):
        roller(k, u, 3.0, 3.4)
    return b


# ------------------------------------------------------------------------------------- blue-band estate blocks

def blueblock(name, ring, H=5.5, ends=(), texts=()):
    """Buff brick to the sills, pale ribbed cladding, two window bands in mid blue frames."""
    b = B(name, ring)
    BL, IN = "#3f5f80", "#587896"
    b.walls(BUFF, LOW, 1.05)
    b.walls(LYING, 1.05, H)
    parapet(b, H, "#9ea3a4")
    for e in b.edges():
        e.band(BL, H - 0.22, H + 0.02, 0.09)
        if e.L < 5:
            continue
        n = max(2, round(e.L / 4.4))
        w = (e.L - 0.8) / n
        full = any(math.dist(e.mid(), q) < 2 for q in ends)
        if full:
            e.rect(BL, 0, e.L, 1.05, H - 0.2, 0.02)
        for h, t in ((1.12, 1.15), (3.45, 1.05)):
            e.rect(BL, 0.4, e.L - 0.4, h - 0.07, h + t + 0.07, 0.035)
            for i in range(n):
                u = 0.4 + w * i
                # a pair of panes, then a blue panel; the panels keep changing sides as in life
                k = (i * 2 + int(h)) % 5
                if k == 4:
                    e.rect(IN, u + 0.08, u + w - 0.08, h, h + t, 0.05)
                    continue
                s = w * (0.36 if k % 2 else 0.0)
                e.glass(u + 0.08 + s, u + w * 0.64 - 0.03 + s, h, h + t, 0.05, lit=0.3)
                a = u + 0.08 if k % 2 else u + w * 0.64 + 0.03
                e.rect(IN, a, a + w * 0.36 - 0.11, h, h + t, 0.05)
                if not K.FAR:
                    m = u + 0.08 + s + w * 0.28
                    e.rect(BL, m - 0.03, m + 0.03, h, h + t, 0.062)
                    e.rect(BL, u + 0.08 + s, u + w * 0.64 - 0.03 + s, h + t * 0.62, h + t * 0.62 + 0.05, 0.062)
        if e.L > 14:
            for i in range(0, n, 3):
                door(e, 0.4 + w * (i + 0.86), BL, 1.0, 2.15)
        if not K.FAR and e.L > 14:
            for i in range(1, n, 4):
                e.box("#c9cbc7", 0.4 + w * i, 0.4 + w * i + 0.85, 0.15, 0.8, 0.38, 0, "FLRT")
    for (p, q, u, text, col, ink) in texts:
        e = b.edge(p, q)
        board(b, e, u * e.L, 2.85, 4.6, 0.95, col, text, ink, 0.45)
    return b


def estate481():
    return blueblock("EstateBlockA", R("-1120.1,-1116.5 -1104.9,-1124.8 -1097.1,-1110.5 -1089.7,-1095.4 -1085.3,-1086.6 -1098.5,-1078.6"), 5.5, (), [
        ((-1104.9, -1124.8), (-1097.1, -1110.5), 0.45, "WORKWEAR", "#24282b", "#e9e4d4"),
        ((-1097.1, -1110.5), (-1089.7, -1095.4), 0.7, "OFFICE SUPPLIES", "#26509c", INK)])


def estate482():
    return blueblock("EstateBlockB", R("-1155.9,-1095.6 -1127.5,-1112.2 -1118.4,-1097.6 -1147.8,-1080.8"))


def estate483():
    return blueblock("EstateBlockC", R("-1144.1,-1063.7 -1115,-1080.8 -1106.6,-1065.9 -1135.6,-1049.6"), 5.6, (), [
        ((-1135.6, -1049.6), (-1106.6, -1065.9), 0.42, "PRINT WORKS", "#e8e8e4", "#2b3550")])


def estate8():
    return blueblock("EstateBlockD", R("-1158.1,-1040.1 -1183,-1083.2 -1170.5,-1090.3 -1145.6,-1047.2"), 5.6, [mid((-1158.1, -1040.1), (-1145.6, -1047.2)), mid((-1183, -1083.2), (-1170.5, -1090.3))], [
        ((-1170.5, -1090.3), (-1145.6, -1047.2), 0.8, "CATERING", "#d9d5c6", "#2b2b2b")])


# ------------------------------------------------------------------------------------- Anthony's Way, west side

def mustard():
    A, Bq, C, D = R("-1066.7,-1033.9 -1124.2,-1000.8 -1108,-973.1 -1050.5,-1006.3")
    b = B("MustardWarehouse", [A, Bq, C, D])
    H = 7.4
    b.walls(BASE, LOW, 2.1)
    b.walls(MUST, 2.1, H)
    b.gable(ROOF, MUST, [D, A, Bq, C], H, 1.6, 0.15, 0.12, "#8c6a30")
    for e in b.edges():
        e.band("#a27a37", H - 0.32, H + 0.05, 0.08)
        e.band("#5c4a2c", 2.06, 2.2, 0.05)
        if not K.FAR:
            for u in e.bays(max(2, round(e.L / 6.5)), 0):
                e.box("#b3893f", u - 0.05, u + 0.05, 2.2, H - 0.3, 0.05, 0, "FLR")
    yard = b.edge(A, Bq)
    for u in (9.0, 17.0, 25.0, 46.0):
        roller(yard, u, 4.4, 4.8, "#8f969a", "#3a3d3f")
    board(b, yard, 34.0, 5.9, 3.6, 0.8, "#8f2a24", "RECYCLING", INK, 0.4)
    return b


def brickoffice(name, ring, gold, least=6.0, H=5.7, plain=()):
    """Red-brown brick piers and tall window panels in dark brick surrounds; the parapet steps at every other bay."""
    b = B(name, ring)
    b.walls(OFFICE, LOW, H)
    parapet(b, H, "#3f4346")
    for e in b.edges():
        if e.L < least or any(math.dist(e.mid(), q) < 2 for q in plain):
            e.band(BDARK, H - 0.24, H + 0.06, 0.05)
            continue
        n = max(1, round(e.L / 7.4))
        w = e.L / n
        for i in range(n):
            u = w * i
            step = 0.28 if i % 2 else 0.0
            if step:
                e.box(OFFICE, u, u + w * 0.42, H - 0.02, H + step, 0.0, -0.3, "FLRTB", True)
            e.box(BDARK, u, u + w * 0.42, H + step - 0.16, H + step + 0.08, 0.06, -0.3, "FLRT", True)
            p0, p1 = u + w * 0.42, u + w
            e.box(BDARK, p0, p1, H - 0.2, H + 0.08, 0.1, -0.3, "FLRT", True)
            e.rect(BDARK, p0, p1, 0.5, H - 0.2, 0.03)
            x0, x1 = p0 + 0.42, p1 - 0.42
            # olive gold panels, black at the north end: the first 27 m from the north corner
            m = e.pt((x0 + x1) / 2, 0, 0)
            far = (m[0] + 991.4) * 0.5004 + (m[2] + 930.1) * 0.8658
            col = "#8a7a48" if far > 27.0 else "#26282a"
            e.rect("#2b2622", x0 - 0.05, x1 + 0.05, 0.62, H - 0.28, 0.05)
            g = (x1 - x0) / 3
            for j in range(3):
                a, c = x0 + g * j + 0.04, x0 + g * (j + 1) - 0.04
                e.rect(col, a, c, H - 1.0, H - 0.34, 0.065)
                e.glass(a, c, 3.35, H - 1.08, 0.065, lit=0.25)
                e.rect(col, a, c, 2.25, 3.27, 0.065)
                e.glass(a, c, 0.7, 2.17, 0.065, lit=0.25)
        if not K.FAR and e.L > 40:
            for i in range(1, n, 3):
                door(e, w * i + w * 0.2, "#3a2f2a", 1.0, 2.1)
    return b


def longoffice():
    # the south wing stops 3.4 m short of the mapped outline, which reaches into the carriageway of Chaucer Close
    r = R("-991.4,-930.1 -951.4,-860.9 -953.6,-852.3 -978.2,-838.6 -985.3,-840.4 -987.1,-843.6 -960.8,-858.3 -999.3,-925.5")
    b = brickoffice("BrickOffices", r, True)
    e = b.edge((-991.4, -930.1), (-951.4, -860.9))
    P = (lambda t: t * e.L) if math.dist(e.p, (-991.4, -930.1)) < 1 else (lambda t: (1 - t) * e.L)
    for t, text, col, ink in ((0.1, "OUTDOOR STORES", "#1f2123", "#d8d5cb"), (0.55, "IT SERVICES", "#e9eaec", "#25508c"), (0.72, "ENGINEERS", "#33302b", INK)):
        board(b, e, P(t), 2.75, 3.6, 1.05, col, text, ink, 0.36, 0.12)
    return b


def backoffice():
    return brickoffice("BrickOfficesRear", R("-1010,-886.1 -1000.5,-891.2 -982.8,-859.8 -991.9,-855.4"), False)


def parade():
    b = B("ShopParade", R("-1051.1,-998.9 -1064.2,-991.6 -1036.9,-943.5 -1045.6,-938.6 -1038.9,-926.8 -1007.7,-944.2 -1014.5,-956 -1023.9,-950.8"))
    H = 6.3
    b.walls("#cfc7b4", LOW, 3.3)
    b.walls("tw_brick_yellow", 3.3, H)
    b.hip("tw_tile_brown", H, 1.7, 5.2, 0.6, None, "#d9d4c6", "#4a3a32", "tw_tile_brown")
    front = b.edge((-1051.1, -998.9), (-1023.9, -950.8))
    wing = b.edge((-1014.5, -956), (-1007.7, -944.2))
    side = b.edge((-1023.9, -950.8), (-1014.5, -956))
    south = b.edge((-1007.7, -944.2), (-1038.9, -926.8))
    names = [("CARPETS", "#2a4a86", INK), ("BARBER", "#e8e6df", "#2a3a5c"), ("BLINDS", "#27477c", INK), ("SANDWICH BAR", "#2f7a4c", INK),
             ("LAUNDRY", "#e8e6df", "#345a44"), ("PET SUPPLIES", "#a5352b", INK), ("OPTICIAN", "#2a4a86", INK), ("FISH & CHIPS", "#d9b23c", "#3a2a1c")]
    for e, n, k in ((front, 8, 0), (wing, 2, 3), (side, 1, 5), (south, 5, 2)):
        w = e.L / n
        for i, u in enumerate(e.bays(n)):
            nm, col, ink = names[(i + k) % 8]
            e.win(u - w * 0.12, 0.45, w * 0.62, 2.05, "#d9d7cf", (2, 0), lit=0.9)
            door(e, u + w * 0.33, "#33424e", 1.0, 2.2, False)
            board(b, e, u, 2.98, w * 0.88, 0.62, col, nm, ink, 0.36, 0.2)
            for s in (-0.24, 0.24):
                e.win(u + s * w, 4.1, 1.3, 1.2, "#6b2a26", (1, 0), sill="#8c5a40")
        e.band("#8c5a40", 3.55, 3.75, 0.05)
        e.band("#8c5a40", H - 0.45, H - 0.25, 0.05)
    for e in b.edges(10):
        if e.mid() not in (front.mid(), wing.mid(), south.mid()):
            for u in e.bays(max(1, round(e.L / 6)), 0.8):
                e.win(u, 4.1, 1.2, 1.2, "#6b2a26", (1, 0))
                roller(e, u, 2.4, 2.6)
    return b


# ------------------------------------------------------------------------------------- Anthony's Way, east side

def modern(b, H, lo, hi):
    """Dark grey flat panels over silver ribbed metal, a line of dark windows between them left to the caller."""
    b.walls(SILVER, LOW, lo)
    b.walls(PANEL, lo, H)
    parapet(b, H, "#46504c", "#7d8284", 0.5)
    for e in b.edges():
        e.band("#46504c", H - 0.18, H + 0.05, 0.07)
        if not K.FAR:
            for u in e.bays(max(1, round(e.L / 6)), 0):
                e.rect("#48524e", u - 0.02, u + 0.02, lo, H - 0.18, 0.015)
            e.rect("#48524e", 0, e.L, (lo + H) / 2 + 0.6, (lo + H) / 2 + 0.64, 0.015)


def hood(e, u0, u1, h=5.0):
    """The glazed corner entrance: dark glass, red-brown louvres, flat dark hood."""
    e.rect("#2a2e31", u0, u1, 0, h, 0.03)
    n = max(1, round((u1 - u0) / 1.4))
    w = (u1 - u0) / n
    for i in range(n):
        for a, c in ((0.15, 2.4), (2.55, h - 0.1)):
            e.glass(u0 + w * i + 0.06, u0 + w * (i + 1) - 0.06, a, c, 0.05, lit=0.6)
    for i in range(1 if K.FAR else 5):
        e.box(TERRA, u0, u1, 2.9 + i * 0.4, 2.98 + i * 0.4, 0.5, 0.06, "FTB")
    e.box("#3b4145", u0 - 0.4, u1 + 0.9, h, h + 0.42, 1.7, 0, "FLRTB", True)


def tradeblock():
    A, Bq, C, D = R("-1044.6,-1074.7 -1023.9,-1086.9 -995.1,-1036.3 -1017,-1025.3")
    b = B("TradeCounters", [A, Bq, C, D])
    H = 10.0
    modern(b, H, 7.3, H)
    f = b.edge(A, D)
    P = (lambda u: u) if math.dist(f.p, A) < 1 else (lambda u: f.L - u)
    span = lambda a, c: sorted((P(a), P(c)))
    for a, c in ((21.0, 24.8), (38.8, 42.2)):
        u0, u1 = span(a, c)
        f.box(TERRA, u0, u1, LOW, 7.35, 0.14, 0, "FLRT", True)
    for a, c, text, col, ink in ((4.8, 20.4, "TOOL SHOP", "#5a4a3c", INK), (25.2, 38.4, "BATHROOMS", "#3c5a62", INK), (42.6, 55.6, "PAINT & PAPER", "#e6e3d8", "#2f4a3c")):
        u0, u1 = span(a, c)
        n = 9
        w = (u1 - u0) / n
        f.rect("#2c3033", u0, u1, 5.5, 7.3, 0.03)
        for i in range(n):
            f.glass(u0 + w * i + 0.05, u0 + w * (i + 1) - 0.05, 5.6, 7.2, 0.05, "tw_glass_blue", 0.3)
        m = (u0 + u1) / 2
        door(f, P(c - 2.0), "#565c61")
        board(b, f, P((a + c) / 2 - 1), 8.6, 7.0, 1.5, col, text, ink, 0.62)
        if not K.FAR:
            f.box("#cfd2d2", m - 0.2, m + 0.2, 4.6, 4.85, 0.2)
    board(b, f, P(30), 3.6, 6.0, 1.0, "#e9e9e6", "SHOWROOM", "#2f4149", 0.5)
    n = b.edge(A, Bq)
    Q = (lambda u: u) if math.dist(n.p, A) < 1 else (lambda u: n.L - u)
    u0, u1 = sorted((Q(n.L - 7.2), Q(n.L - 0.3)))      # the glazed entrance is at the east end of the north face
    hood(n, u0, u1)
    board(b, n, Q(6), 8.6, 6.0, 1.3, "#5a4a3c", "TOOL SHOP", INK, 0.6)
    s = b.edge(C, D)
    board(b, s, s.L * 0.5, 8.6, 7.0, 1.4, "#e6e3d8", "PAINT & PAPER", "#2f4a3c", 0.6)
    k = b.edge(Bq, C)
    for u in k.bays(6, 2):
        roller(k, u, 4.2, 4.6, "#2c5f94")
    return b


def tradeunit():
    r = R("-1003.1,-1100.6 -985.2,-1110.7 -971.9,-1086.8 -960.3,-1092.8 -945.6,-1068.7 -976,-1052.6")
    b = B("ModernUnit", r)
    H = 8.8
    modern(b, H, 5.2, H)
    f = b.edge(r[0], r[5])
    P = (lambda u: u) if math.dist(f.p, r[0]) < 1 else (lambda u: f.L - u)
    s = lambda a, c: sorted((P(a), P(c)))
    hood(f, *s(0.3, 6.5), h=4.8)
    roller(f, P(24.0), 4.6, 4.6, "#35587c", "#46504c")
    door(f, P(12.0), "#565c61")
    for a in (17.5, 28.5):
        u0, u1 = s(a, a + 2.4)
        f.box(TERRA, u0, u1, LOW, 5.25, 0.12, 0, "FLRT", True)
    board(b, f, P(10), 7.1, 5.0, 1.4, "#e9e9e6", "KITCHENS", "#2f4149", 0.6)
    n = b.edge(r[0], r[1])
    Q = (lambda u: u) if math.dist(n.p, r[0]) < 1 else (lambda u: n.L - u)
    hood(n, *sorted((Q(0.3), Q(6.0))), h=4.8)
    door(n, Q(12.0), "#565c61")
    board(b, n, Q(14), 7.1, 5.0, 1.4, "#e9e9e6", "KITCHENS", "#2f4149", 0.6)
    k = b.edge(r[4], r[5])
    for u in k.bays(5, 2):
        roller(k, u, 3.8, 4.4)
    return b


def buildershed():
    A, Bq, C, D = R("-978,-990.1 -929.3,-1019.1 -904.3,-975 -953.3,-947")
    b = B("BuildersShed", [A, Bq, C, D])
    H = 11.4
    b.walls(SILVER, LOW, 8.9)
    b.walls(PANEL, 8.9, H)
    parapet(b, H, "#3d4347", "#8a8e8f", 0.6)
    YEL, CREAM = "#6b3a3c", "#efe9da"      # maroon and cream: our own
    f = b.edge(A, D)
    P = (lambda u: u) if math.dist(f.p, A) < 1 else (lambda u: f.L - u)
    for e in b.edges():
        e.band("#3b4145", H - 0.2, H + 0.05, 0.08)
        e.box(YEL, 0, e.L, 9.5, 10.6, 0.06, 0, "FTB", True)
    for a, c in ((0.0, 3.4), (43.2, 46.6)):
        u0, u1 = sorted((P(a), P(c)))
        f.box(TERRA, u0, u1, LOW, 9.45, 0.1, 0, "FLRT", True)
    b.sign(f, "TIMBER   PLUMBING   LANDSCAPING   KITCHENS", P(11.0), 10.05, 0.5, CREAM, 15.0, 0.1)
    b.sign(f, "TOOLS   BRICKS   BATHROOMS   PAINT", P(40.5), 10.05, 0.5, CREAM, 12.0, 0.1)
    m = P(26.0)
    f.box(YEL, m - 5.6, m + 5.6, 7.4, 10.9, 0.5, 0, "FLRTB", True)
    b.sign(f, "TRADE\nYARD", m, 9.15, 1.25, CREAM, 9.6, 0.55)
    hood(f, *sorted((P(3.6), P(8.8))), h=4.6)
    for a, text in ((17.5, "ENTRANCE"), (33.0, "EXIT")):
        u = P(a)
        f.win(u, 0.05, 4.2, 2.7, "#33373a", (1, 0), lit=1.0)
        board(b, f, u, 3.2, 5.0, 0.7, "#4a4f52", text, INK, 0.42, 0.25)
    if not K.FAR:
        for u in (4.0, 12.0, 20.0, 28.0, 36.0):
            f.box("#cfd2d2", P(u) - 0.2, P(u) + 0.2, 8.5, 8.75, 0.25)
    s = b.edge(C, D)
    board(b, s, s.L * 0.5, 7.4, 12, 2.2, YEL, "TRADE YARD", CREAM, 0.9)
    n = b.edge(A, Bq)
    for u in n.bays(5, 3):
        roller(n, u, 4.8, 5.2)
    board(b, n, n.L * 0.5, 7.4, 13, 1.6, "#4a4f52", "YARD COLLECTIONS", CREAM, 0.9)
    return b


def ochreoffice():
    A, Bq, C, D = R("-937.1,-928.5 -954.8,-918.2 -935.2,-885.2 -916.9,-895.2")
    b = B("OchreOffices", [A, Bq, C, D])
    t = 0.36
    M, N = mid(Bq, C, t), mid(A, D, t)
    H = 7.6
    front, back = [A, Bq, M, N], [N, M, C, D]
    b.walls(OCHRE, LOW, H, front)
    b.cap(FLAT, H - 0.05, front)
    b.walls(DGREY, LOW, 6.6, back)
    b.gable(ROOF, DGREY, [M, N, D, C], 6.6, 0.75, 0.15, 0.1, "#4c5256")
    for p, q in ((A, Bq), (Bq, M), (A, N)):
        e = b.edge(p, q)
        for h in (0.75, 4.35, H - 1.35):
            e.band("#8a4a35", h, h + 0.2, 0.03)
        for h, th in ((1.45, 1.35), (4.75, 1.25)):
            e.rect("#26282a", 0.9, e.L - 0.5, h - 0.06, h + th + 0.06, 0.03)
            n = max(2, round((e.L - 1.4) / 1.25))
            w = (e.L - 1.4) / n
            for i in range(n):
                if h < 2 and i % 7 > 1:
                    e.rect("#8d9294", 0.9 + w * i + 0.04, 0.9 + w * (i + 1) - 0.04, h, h + th, 0.05)     # shuttered below
                else:
                    e.glass(0.9 + w * i + 0.05, 0.9 + w * (i + 1) - 0.05, h, h + th, 0.05, lit=0.2)
        e.band("#b28a52", H - 0.12, H + 0.1, 0.06)
    e = b.edge(M, C)
    roller(e, e.L * 0.35, 4.2, 4.6)
    door(e, e.L * 0.6, "#5a6064")
    return b


def blueshed():
    A, Bq, C, D, E, F = R("-893.2,-884.8 -885.1,-869.9 -910.5,-855.7 -903.7,-843.5 -914.4,-836.5 -928.5,-863.3")
    b = B("BlueShed", [A, Bq, C, D, E, F])
    H = 6.9
    b.walls(BLUE, LOW, H)
    G = (F[0] + Bq[0] - A[0], F[1] + Bq[1] - A[1])
    b.gable(ROOF, BLUE, [Bq, A, F, G], H, 1.4, 0.15, 0.12, "#d5dadd")
    b.slab("#7d8486", H - 0.02, H + 0.02, 0, [C, D, E, G], False)
    for e in b.edges():
        e.band("#d5dadd", H - 0.1, H + 0.06, 0.08)
    w = b.edge(E, F)
    for u in w.bays(8, 1.2):
        w.win(u, 4.3, 2.2, 1.2, "#eceeee", (1, 0))
        w.win(u, 1.1, 2.2, 1.2, "#eceeee", (1, 0))
    n = b.edge(A, F)
    P = (lambda u: u) if math.dist(n.p, F) < 1 else (lambda u: n.L - u)
    for i in range(4):
        n.win(P(3.0 + i * 3.6), 4.3, 2.4, 1.1, "#eceeee", (2, 0))
        n.win(P(3.0 + i * 3.6), 1.1, 2.4, 1.1, "#eceeee", (2, 0))
    for a in (22.0, 31.0):
        roller(n, P(a), 4.2, 4.6)
    board(b, n, P(15.6), 5.9, 2.6, 0.8, "#223c7a", "JOINERY", INK, 0.34)
    return b


def hipoffice():
    b = B("HipOffice", R("-958.8,-815.7 -940.9,-799.2 -929.6,-811.1 -938.2,-819.4 -941.9,-814 -952.6,-823.7"))
    H = 5.9
    b.walls(BROWN, LOW, H)
    b.hip("tw_tile_grey", H + 0.35, 1.9, 4.6, 0.95, None, "#dcd9cf", "#e2dfd5", "tw_tile_grey")
    for e in b.edges(4):
        n = max(1, round(e.L / 2.7))
        back = math.dist(e.mid(), mid((-958.8, -815.7), (-940.9, -799.2))) < 1
        for i, u in enumerate(e.bays(n, 0.5)):
            if back and i in (2, 3):      # the stair window of six panes, and a door beside it
                if i == 2:
                    e.win(u, 1.5, 1.7, 3.3, "#e4e3dd", (1, 2))
                else:
                    e.win(u, 3.85, 0.85, 1.0, "#eceae3", (0, 0))
                    door(e, u, "#d9d8d2", 1.0, 2.1)
                continue
            e.win(u, 3.85, 0.85, 1.0, "#eceae3", (0, 0))
            if i == n // 2 and e.L > 16:
                door(e, u, "#e4e3dd", 1.5, 2.2)
            else:
                e.win(u, 1.05, 0.85, 1.0, "#eceae3", (0, 0))
    return b


def yardunits():
    A, Bq, C, D, E = R("-960.6,-802.2 -881.5,-735.1 -891.7,-725 -941.9,-768 -970.4,-791.3")
    b = B("YardUnits", [A, Bq, C, D, E])
    H = 6.3
    b.walls("tw_brick_unit", LOW, 2.7)
    b.walls(GGREEN, 2.7, H)
    b.gable(ROOF, GGREEN, [Bq, C, E, A], H, 1.1, 0.25, 0.15, "#48555a")
    f = b.edge(A, Bq)
    P = (lambda u: u) if math.dist(f.p, A) < 1 else (lambda u: f.L - u)
    n = 9
    w = f.L / n
    cols = [("DOORS", "#e8e8e4", "#a3361f"), ("GLAZING", "#e8e8e4", "#25508c"), ("FLOORING", "#26292b", INK), ("CATERING", "#e8e8e4", "#2b5a3c"), ("SIGNS", "#4c5f5a", INK),
            ("TILES", "#e8e8e4", "#26292b"), ("LOCKSMITH", "#a3361f", INK), ("SAFETY WEAR", "#d9d5c6", "#26292b"), ("FIXINGS", "#4a4f52", INK)]
    for i in range(n):
        at = lambda m: P(w * i + m)
        roller(f, at(2.9), 3.8, 4.5, "#b3ab9a", "#8d8b82")
        door(f, at(6.0), "#4a5a5c")
        f.win(at(8.4), 0.95, 1.7, 1.2, "#48555a", (1, 0))
        f.win(at(7.6), 4.3, 1.8, 1.1, "#48555a", (1, 0))
        nm, c, k = cols[i]
        board(b, f, at(7.6), 3.2, 3.6, 0.8, c, nm, k, 0.36)
    e = b.edge(Bq, C)
    board(b, e, e.L * 0.36, 5.2, 3.0, 0.9, "#d9d5c6", "TRADE", "#26292b", 0.42)
    board(b, e, e.L * 0.68, 5.3, 4.4, 0.95, "#4c5f5a", "TOOLS", INK, 0.55)
    for x in b.edges(20):
        x.band("#48555a", H - 0.2, H + 0.04, 0.1)
    return b


def vanworkshop():
    r = R("-964.3,-727.9 -925.6,-693.4 -967.8,-646.9 -990.5,-667.2 -987.5,-670.6 -1003.9,-685.2 -1007.3,-681.5 -1020.3,-693.2 -968.5,-750.3 -954.9,-738.2")
    b = B("VanWorkshop", r)
    H = 5.9
    b.walls("tw_sheet_white", LOW, H)
    b.cap("#a4a9ab", H)
    P, Q = r[0], r[1]
    d = (r[2][0] - Q[0], r[2][1] - Q[1])
    d = (d[0] * 0.7, d[1] * 0.7)
    M = mid(P, Q)
    T = lambda p: (p[0] + d[0], p[1] + d[1])
    for p, q in ((P, M), (M, Q)):
        b.gable(ROOF, "tw_sheet_white", [p, q, T(q), T(p)], H, 1.7, 0.1, 0.1, "#2f62a0")
        g = b.edge(p, q)
        for a, c in (((0, H), (g.L / 2, H + 1.7)), ((g.L / 2, H + 1.7), (g.L, H))):
            g.poly("#2f62a0", [(a[0], a[1] - 0.45), (c[0], c[1] - 0.45), c, a], 0.16)
        for u in (g.L * 0.3, g.L * 0.7):
            roller(g, u, 4.6, 4.8, "#8f969a", "#2f62a0")
    b.sign(b.edge(P, Q), "VAN CENTRE", 13, 5.4, 0.6, "#25508c", 8.0)
    return b


# ------------------------------------------------------------------------------------- the south roundabout

def panelunit():
    b = B("PanelUnit", R("-972,-597.7 -942.5,-565.7 -952.1,-557.1 -968.2,-574.4 -965.8,-576.2 -969.1,-580.6 -972.2,-578.8 -980.2,-587.7"))
    H = 5.2
    b.walls("tw_sheet_dgrey", LOW, H)
    parapet(b, H, "#8b2f28")
    f = b.edge((-972, -597.7), (-942.5, -565.7))
    for e in b.edges():
        e.band("#a3332a", H - 0.35, H + 0.05, 0.1)
    cols = ("#a83a30", "#d8b53a", "#4c8a55", "#3f9a98")
    n = 14
    w = f.L / n
    for i in range(n):
        if i % 3 == 2:
            roller(f, w * (i + 0.5), w - 0.4, 3.2)
        else:
            f.rect(cols[(i * 3 + i // 3) % 4], w * i + 0.12, w * (i + 1) - 0.12, 0.4, 3.3, 0.04)
    e = b.edge((-942.5, -565.7), (-952.1, -557.1))
    for i in range(4):
        e.rect(cols[i], 0.6 + i * 3.0, 3.2 + i * 3.0, 0.4, 3.3, 0.04)
    return b


def olive(name, quad, H, rise, text="", doors=0, ring=None, board2=False):
    """Dark olive ribbed shed with bright yellow corners and verge; the gable is on the side quad[0]-quad[1]."""
    b = B(name, ring or quad)
    Y = "#cdb32a"
    b.walls(OLIVE, LOW, H)
    b.gable(ROOF, OLIVE, quad, H, rise, 0.12, 0.1, Y)
    ends = [b.edge(quad[0], quad[1]), b.edge(quad[2], quad[3])]
    for e in b.edges(4):
        for u in (0.16, e.L - 0.16):
            e.box(Y, u - 0.16, u + 0.16, LOW, H, 0.12, 0, "FLR", True)
        if any(math.dist(e.mid(), g.mid()) < 1 for g in ends):
            for a, c in (((0, H), (e.L / 2, H + rise)), ((e.L / 2, H + rise), (e.L, H))):
                e.poly(Y, [(a[0], a[1] - 0.3), (c[0], c[1] - 0.3), c, a], 0.13)
        else:
            e.band(Y, H - 0.25, H + 0.03, 0.12)
    f = ends[0]
    if doors:
        u = f.L * (0.72 if doors == 1 else 0.3)
        f.rect(Y, u - 1.9, u + 1.9, 0, 2.9, 0.04)
        f.rect("#6f6648" if doors == 1 else "#c9b01c", u - 1.7, u + 1.7, 0, 2.7, 0.06)
    if text:
        board(b, f, f.L * 0.24, H - 1.7, f.L * 0.26, 0.95, "#e6e5de", text, "#33353a", 0.34)
    if board2:
        board(b, f, f.L * 0.72, H - 1.45, f.L * 0.4, 1.1, "#a3332a", "TYRES & BRAKES", INK, 0.36)
    for e in b.edges(9)[1:3]:
        door(e, e.L * 0.5, Y)
    return b


def olive172():
    A, Bq, C, D = R("-934.4,-524.1 -928.1,-514.1 -913.8,-522.9 -920.1,-533")
    b = olive("OliveShedA", [C, D, A, Bq], 5.2, 0.8, "LIFTS", 1)
    f = b.edge(C, D)
    board(b, f, f.L * 0.74, 3.9, 3.4, 0.9, "#e6e5de", "SERVICE", "#33353a", 0.36)
    return b


def olive173():
    A, Bq, C, D = R("-904.3,-515.7 -895.6,-502 -881.2,-511.1 -889.9,-524.8")
    return olive("OliveShedB", [D, A, Bq, C], 5.9, 0.6, "PARTS", 2, None, True)


def olive174():
    # 1.2 m short of the mapped outline, which reaches into the service lane
    r = R("-912.5,-510.5 -940.7,-494.1 -933,-481.1 -904.8,-497.4")
    return olive("OliveShedC", [r[3], r[0], r[1], r[2]], 5.8, 0.6, "", 2)


def olive171():
    r = R("-948.7,-507.4 -940.7,-494.1 -931.5,-499.5 -939.5,-512.9")
    return olive("OliveShedD", [r[3], r[0], r[1], r[2]], 5.3, 0.8, "", 1)


def paleshed():
    b = B("PaleShed", R("-838.5,-499.9 -826.6,-477.5 -798.5,-491.9 -796,-486.8 -780.8,-493.8 -798.5,-526.7 -812.4,-519.7 -810.2,-513.8"))
    b.walls("tw_sheet_white", LOW, 7.0)
    b.hip(ROOF, 7.0, 0.9, 7.5, 0.15, None, "#b9bdbd", "#8e9498", ROOF)
    for e in b.edges(20):
        for u in e.bays(round(e.L / 9), 1):
            roller(e, u, 4.2, 4.6)
    return b


GROUPS = {
    "fuel": [canopy, fuelshop, grill],
    "maritime": [showroom, workshop, stairoffice, traderow],
    "estate": [estate481, estate482, estate483, estate8],
    "west": [mustard, longoffice, backoffice, parade],
    "east": [tradeblock, tradeunit, buildershed, ochreoffice, blueshed, hipoffice, yardunits, vanworkshop],
    "south": [panelunit, olive172, olive173, olive174, olive171, paleshed],
}


def main():
    a = sys.argv[sys.argv.index("--") + 1:]
    root, log = a[0], a[1]
    only = a[2:]
    out, lines = {}, []
    for g, fns in GROUPS.items():
        objs = []
        out[g] = []
        for i, fn in enumerate(fns):
            tri = []
            for far in (False, True):
                K.FAR = far
                K.rng = random.Random(100 + i)
                b = fn()
                objs.append((b, b.name + ("_far" if far else "")))
                tri.append(b.tris())
                if not far:
                    near = b
            solid = near.solid
            out[g].append({"n": near.name, "o": list(near.o), "r": [c for p in near.ring for c in p] if solid else [], "h": round(near.top, 1), "b": [[round(v, 2) for v in q] for q in near.boxes], "s": near.signs, "t": tri})
            lines.append("%-9s %-18s near %6d far %5d  top %.1f  %d materials" % (g, near.name, tri[0], tri[1], near.top, len(near.mats)))
        if not only or g in only:
            K.export(os.path.join(root, "assets", "models", "tw_%s.glb" % g), objs)
    with open(os.path.join(root, "scripts", "lm_sv_tunnel_west_data.gd"), "w", newline="\n", encoding="utf-8") as f:
        f.write("class_name LmSvTunnelWestData\n## Written by tools/blender/tw_build.py, do not edit by hand.\n## n name, o origin (x, z), r outline (x, z pairs) that is solid, h height of the solid outline,\n## b solid boxes (x, z, half size, height), s signs, t triangles near and far.\n\nconst GROUPS := {\n")
        for g, l in out.items():
            f.write("\t\"%s\": [\n" % g)
            for d in l:
                f.write("\t\t" + json.dumps(d, separators=(", ", ": ")) + ",\n")
            f.write("\t],\n")
        f.write("}\n")
    with open(log, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\nOK\n")


try:
    main()
except Exception:
    with open(sys.argv[sys.argv.index("--") + 2], "w", encoding="utf-8") as f:
        f.write(traceback.format_exc())
