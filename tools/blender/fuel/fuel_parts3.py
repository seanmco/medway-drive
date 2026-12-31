# The parts of the fuel station kit that scripts/fuel_stations.gd puts together, each at three levels of detail, and the price
# digits: fuel_parts.glb and fuel_parts.json (where the digits go on the tall sign). The painted sheets are fuel_kit.py's own.
#   blender-launcher.exe --background --python fuel_parts3.py -- <log file> <folder for the result>
import bpy, sys, os, json, time, traceback, ctypes
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import fuel_kit as K

SHOPS = "6_10 6_18 5_18 8_14 7_14 5_7 6_5 11_7 5_14 5_10 6_7 2_5 4_18 3_7 4_7 4_5 6_14 2_10 10_10".split()
DOOR = {2: 0, 3: 1, 4: 1, 5: 1, 6: 2}
ALL = {"deck": K.deck, "fascia": lambda: K.fascia(5), "corner": K.fascia_corner, "panel": K.brand_panel, "column": K.column, "pump": K.pump,
       "island_1": lambda: K.island(4.6), "island_2": lambda: K.island(8.0), "sign": lambda: K.price_sign()[0], "lamp": K.lamp_post, "wash": K.car_wash}
NEARER = {"signs": K.column_signs, "bollard": K.bollard, "hoop": K.hoop, "bin": K.bin_, "towels": K.towels, "logs": lambda: K.cage("logs"), "ice": lambda: K.cage("ice"), "air": K.air_unit}


def num(n):
    m = K.Mesh(); K.number(m, 0, 0, 0, n); return m


def main(log, out):
    K.clear(); tris = {}
    for lod, tail in enumerate(("near", "mid", "far")):
        K.LOD = lod
        todo = dict(ALL)
        if lod < 2:
            todo.update(NEARER)
            for n in range(1, 21):
                todo["num_%d" % n] = lambda n=n: num(n)
        for s in SHOPS:
            b, d = map(int, s.split("_")); todo["shop_" + s] = lambda b=b, d=d: K.shop(b, float(d), DOOR.get(b, 3))
        for i, (nm, fn) in enumerate(todo.items()):
            q = fn()
            if q.f:
                q.obj("%s_%s" % (nm, tail)).location = (i * 40, lod * 40, 0); tris.setdefault(nm, []).append(q.tris())
    K.LOD = 0
    for i in range(10):
        q = K.Mesh(); q.quad((-0.5, 0, -0.5), (0.5, 0, -0.5), (0.5, 0, 0.5), (-0.5, 0, 0.5), "led%d" % i); q.obj("digit_%d" % i).location = (i, -20, 0)
    slots = []
    for a, r, i, cx, y, cz, dw, dh in K.price_sign()[1]:
        c, s = K.math.cos(K.math.radians(a)), K.math.sin(K.math.radians(a))
        slots.append([r, i, round(-y * s, 4), round(cz, 4), round(-(cx * s), 4), a, dw, dh])
    K.export(os.path.join(out, "fuel_parts.glb"))
    with open(os.path.join(out, "fuel_parts.json"), "w", newline="\n") as f:
        json.dump(dict(brand=K.BRAND, digits=slots), f)
        f.write("\n")
    for k, v in tris.items(): log("%s %s" % (k, v))


if __name__ == "__main__":
    ctypes.windll.kernel32.SetPriorityClass(ctypes.c_void_p(-1), 0x4000)
    A = sys.argv[sys.argv.index("--") + 1:]
    log = lambda s: open(A[0], "a", encoding="utf-8").write(s + "\n")
    try:
        main(log, A[1]); log("DONE")
    except Exception:
        log(traceback.format_exc() + "\nFAIL")