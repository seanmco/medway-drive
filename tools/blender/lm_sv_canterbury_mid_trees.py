# The laser survey behind the map took some roofs on Canterbury Street for tree tops: the houses are missing from the map and
# "trees" 6 to 10 m high stand in their place. This takes exactly those tops out of data/tiles/t_1_0.json and t_1_1.json.
#   python -I lm_sv_canterbury_mid_trees.py [project folder]     (run twice does no harm)
# Only tops inside, or within 2.0 m of, an outline of lm_sv_canterbury_mid.json that the map does not have are taken out.
import json, math, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..")
RINGS = [[tuple(p) for p in i["ring"]] for i in json.load(open(os.path.join(HERE, "lm_sv_canterbury_mid.json"), encoding="utf-8"))["houses"] if not i["mapped"]]


def close(q, r):
    c = False
    for i in range(len(r)):
        a, b = r[i], r[i - 1]
        if (a[1] > q[1]) != (b[1] > q[1]) and q[0] < (b[0] - a[0]) * (q[1] - a[1]) / (b[1] - a[1]) + a[0]:
            c = not c
        L = math.dist(a, b)
        t = max(0, min(1, ((q[0] - a[0]) * (b[0] - a[0]) + (q[1] - a[1]) * (b[1] - a[1])) / L / L))
        if math.dist(q, (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)) < 2.0:
            return True
    return c


for tile in ("t_1_0", "t_1_1"):
    p = os.path.join(ROOT, "data", "tiles", tile + ".json")
    s = open(p, encoding="utf-8", newline="").read()
    m = re.search(r'"tr":\s*\[([^\]]*)\]', s)
    v = [w.strip() for w in m.group(1).split(",")]
    keep, gone = [], []
    for k in range(0, len(v) - 3, 4):
        q = (int(v[k]) / 10, int(v[k + 1]) / 10)
        (gone if any(close(q, r) for r in RINGS) else keep).append(v[k:k + 4])
    if gone:
        sep = ", " if ", " in m.group(1) else ","
        s = s[:m.start(1)] + sep.join(w for q in keep for w in q) + s[m.end(1):]
        json.loads(s)
        open(p, "w", encoding="utf-8", newline="").write(s)
    print(tile, "taken out", len(gone), [(int(q[0]) / 10, int(q[1]) / 10) for q in gone])
