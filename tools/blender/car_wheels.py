# Medway Drive: the shared car wheels (docs/CAR_BODIES.md). Writes assets/models/car_wheels.glb and
# tools/blender/previews/car_wheels.png.
#   blender-launcher.exe --background --python <abs>/tools/blender/car_wheels.py     (log: car_wheels.log, ends DONE)
# Nodes: Wheel_Steel, Wheel_Alloy5, Wheel_Multi, Wheel_Dish (each with a _lod1 twin) and BrakeDisc, all at
# unit radius about their own origin, axle along x, outer face towards +x. Scale by the style's wr; mirror
# (scale.x = -wr) on the -x side.
import bpy, os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import car_common as C
import char_render as RND
from car_common import log

if __name__ == "__main__":
    C.log_to(os.path.join(HERE, "car_wheels.log"))
    try:
        C.reset()
        obs = []
        for i, name in enumerate(C.WHEELS):
            for lod in (0, 1):
                pt = C.wheel_part(name, lod)
                ob = C.make_object(name + ("_lod1" if lod else ""), pt)
                obs.append(ob)
                log("%s%s: %d tris" % (name, "_lod1" if lod else "", pt.tris()))
        pt = C.disc_part()
        obs.append(C.make_object("BrakeDisc", pt))
        log("BrakeDisc: %d tris" % pt.tris())
        C.export(os.path.join(C.MODELS, "car_wheels.glb"), obs)
        # preview: the four designs in a row, turned three-quarters, their far models behind
        RND.setup_scene(res=(1600, 700))
        for ob in obs:
            n = ob.name
            if n == "BrakeDisc":
                ob.location = (2.6 * 4, 0, 1.0)
            else:
                i = C.WHEELS.index(n.replace("_lod1", ""))
                ob.location = (2.6 * i, 3.0 if n.endswith("_lod1") else 0.0, 1.0)
            ob.rotation_euler = (0, 0, math.radians(-90))
        RND.shoot(os.path.join(C.PREVIEWS, "car_wheels.png"), (5.6, 0.8, 1.0), (0.45, -1.0, 0.3), 18.0, lens=50)
    except Exception:
        import traceback
        log(traceback.format_exc())
    log("DONE")
