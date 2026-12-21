# Medway Drive characters: preview renders made from the EXPORTED glbs (so they also check the export):
#   previews/char_sam.png        Sam front / side / three-quarter (idle pose)
#   previews/char_sam_face.png   Sam's face: front, profile, three-quarter (Cycles)
#   previews/char_faces.png      three-quarter face close-ups of the eight reference pedestrians and Sam (Cycles)
#   previews/char_lineup.png     the eight reference pedestrians from char_base + char_parts + props (+ _34 view)
#   previews/char_lods.png       Sam and the worker at LOD0 / LOD1 / far stand-in, side by side
#   previews/char_coat.png       long coats walking and sitting (coat-skirt weights)
#   previews/char_anims.png      a strip of animation poses (Sam), including the new clips
#   previews/char_far.png        the far stand-ins
# Run: blender-launcher.exe --background --python <abs>/tools/blender/char_preview.py [-- sam faces lineup lods coat anims far]
# Log: tools/blender/char_preview.log (ends "DONE"); also lists the animations and meshes found in each glb.
import bpy, math, os, sys, traceback
import numpy as np
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import importlib
import char_common as C
importlib.reload(C)
import char_render as RND
importlib.reload(RND)
from char_common import log

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
TMP = os.path.join(os.environ.get("TEMP", HERE), "medway_char_tmp")
os.makedirs(TMP, exist_ok=True)
M = C.MODELS
HIDE_SAM = ("_torso", "_arms", "_legs", "_feet")


def clear():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.armatures, bpy.data.actions, bpy.data.materials, bpy.data.cameras,
                 bpy.data.lights, bpy.data.images):
        for x in list(coll):
            coll.remove(x)


def imp(path):
    before = set(bpy.data.objects)
    acts0 = set(bpy.data.actions)
    bpy.ops.import_scene.gltf(filepath=path)
    new = [o for o in bpy.data.objects if o not in before]
    acts = [a for a in bpy.data.actions if a not in acts0]
    arm = next((o for o in new if o.type == "ARMATURE"), None)
    if arm and arm.animation_data:
        for t in list(arm.animation_data.nla_tracks):
            arm.animation_data.nla_tracks.remove(t)
        arm.animation_data.action = None
    return new, arm, acts


def act_named(acts, name):
    for a in acts:
        if a.name == name or a.name.split("_Armature")[0] == name or a.name.startswith(name + "_") or a.name.startswith(name + "."):
            return a
    return None


def set_action(arm, act, frame):
    arm.animation_data_create()
    ad = arm.animation_data
    ad.action = act
    try:
        if act.slots:
            ad.action_slot = act.slots[0]
    except Exception:
        pass
    bpy.context.scene.frame_set(int(frame))


def _factor_node(m):
    if m is None or not m.node_tree:
        return None
    for nd in m.node_tree.nodes:
        if nd.type == "MIX" and getattr(nd, "blend_type", "") == "MULTIPLY":
            return nd
    return None


def tint(objs, cols):
    """The game's tint: the material's base colour factor = the look colour (it multiplies the texture)."""
    for o in objs:
        if o.type != "MESH":
            continue
        for i, slot in enumerate(o.material_slots):
            m = slot.material
            if m is None:
                continue
            base = m.name.split(".")[0]
            if base in cols:
                key = "%s|%s" % (m.name, cols[base])
                nm = bpy.data.materials.get(key)
                if nm is None:
                    nm = m.copy()
                    nm.name = key
                    nd = _factor_node(nm)
                    if nd is not None:
                        nd.inputs[7].default_value = (*C._lin(cols[base]), 1)
                    else:
                        b = nm.node_tree.nodes.get("Principled BSDF")
                        if b and not b.inputs["Base Color"].is_linked:
                            b.inputs["Base Color"].default_value = (*C._lin(cols[base]), 1)
                o.material_slots[i].material = nm


def bone_point(arm, bone, local=(0, 0, 0)):
    pb = arm.pose.bones[bone]
    return arm.matrix_world @ pb.matrix @ Vector(local)


def base(n):
    return n.split(".")[0]


def tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


# ------------------------------------------------------------------------------------------ people

LOOKS = {
    "older_woman": dict(h=1.62, skin="#e9bf9f", top="#2c3753", legs="#26272b", shoes="#4a3a2c", hair="#c9c5bf", accessory="#8a7a66", gloves="#6b5a48",
                        pose={"Raf": 8, "Rae": 20, "Rfc": 70}, prop=("prop_shopping_bag", "RightHand", "#b49a6a")),
    "teen": dict(h=1.75, skin="#5a3825", top="#1b1c1f", accessory="#5a5c60", legs="#1b1c1f", shoes="#2c2e33", hair="#141110"),
    "worker": dict(h=1.82, skin="#e0b090", top="#d4e21e", accessory="#1f2a44", legs="#4a4a40", shoes="#5a4a38", hair="#5a3a22",
                   gloves="#8a7a5a", hat="#3d3f3c"),
    "young_woman": dict(h=1.66, skin="#a86f4c", top="#2b2b2e", legs="#1c1c1f", shoes="#5a3e2a", hair="#1a1210", accessory="#6e5a4c",
                        pose={"Lfc": 70}, prop=("prop_handbag", "LeftHand", "#3a2e28")),
    "elderly_man": dict(h=1.72, skin="#f1c7a5", top="#4a4632", legs="#5a4430", shoes="#4a3020", hair="#cfcac2", accessory="#6b6050",
                        pose={"Raf": 14, "Rae": 30, "Raa": 22, "Rfc": 75}, prop=("prop_walking_stick", "RightHand", "#5a3a22")),
    "office_woman": dict(h=1.70, skin="#5a3825", top="#1c1c20", legs="#1f2233", shoes="#2a1e18", hair="#120e0c",
                         pose={"Rfc": 70}, prop=("prop_handbag", "RightHand", "#3a2a26")),
    "stocky_man": dict(h=1.78, build=1.14, skin="#8a5a3c", top="#3b4532", legs="#2a3548", shoes="#2c2c2c", hair="#16120f", accessory="#2a2c30"),
    "mum": dict(h=1.64, skin="#a86f4c", top="#5a2a3a", legs="#2a3a55", shoes="#4a3a30", hair="#1a1210", gloves="#4a3a30",
                pose={"Laf": 42, "Lae": 38, "Raf": 42, "Rae": 38, "Laa": 22, "Raa": 22, "Lfc": 75, "Rfc": 75}, prop=("pushchair", None, "#3a3c40")),
}
OUTFITS = {
    "older_woman": ("F", ["quilted_coat", "office_trousers", "shoes", "short_full", "scarf", "gloves"]),
    "teen": ("M", ["tracksuit_top", "tracksuit_bottoms", "trainers", "short"]),
    "worker": ("M", ["hivis", "work_trousers", "boots", "beanie", "beard", "gloves"]),
    "young_woman": ("F", ["long_coat", "leggings", "boots_tall", "long", "scarf"]),
    "elderly_man": ("M", ["tweed_coat", "office_trousers", "shoes", "flat_cap", "scarf"]),
    "office_woman": ("F", ["office_coat", "office_trousers", "shoes", "braids"]),
    "stocky_man": ("M", ["puffer", "jeans", "boots", "beanie", "beard"]),
    "mum": ("F", ["parka", "jeans", "boots", "bun", "gloves"]),
}


def person(name, x=0.0, lod=0, pose=None, act=None, frame=0, props=True):
    """Assemble a reference pedestrian the way the game will: base skeleton + body head/hands + parts, tinted."""
    sex, outfit = OUTFITS[name]
    lk = LOOKS[name]
    a_objs, arm, acts = imp(os.path.join(M, "char_base.glb"))
    suf = "_lod1" if lod == 1 else ""
    keep_body = {"Body_%s_head%s" % (sex, suf)}
    if "gloves" not in outfit:
        keep_body.add("Body_%s_hands%s" % (sex, suf))
    for o in a_objs:
        if o.type == "MESH":
            bpy.data.objects.remove(o, do_unlink=True)
    srcs = [os.path.join(M, "char_parts.glb")] if lod == 0 else [os.path.join(M, "char_lod1.glb")]
    if lod == 0:
        srcs.append(os.path.join(M, "char_base.glb"))
    want = keep_body | {p + suf for p in outfit}
    n = 0
    for src in srcs:
        p_objs, arm_p, _ = imp(src)
        for o in p_objs:
            if o.type == "MESH":
                if base(o.name) in want:
                    for md in o.modifiers:
                        if md.type == "ARMATURE":
                            md.object = arm
                    mw = o.matrix_world.copy()
                    o.parent = arm
                    o.matrix_world = mw
                    n += tris(o)
                else:
                    bpy.data.objects.remove(o, do_unlink=True)
        if arm_p is not None:
            bpy.data.objects.remove(arm_p, do_unlink=True)
    objs = [o for o in arm.children]
    cols = {k: lk[k] for k in ("skin", "top", "legs", "shoes", "hair", "accessory", "gloves") if k in lk}
    if "hat" in lk:
        cols["accessory"] = lk["hat"]
    tint(objs, cols)
    k = lk["h"] / 1.78
    b = lk.get("build", 1.0)
    arm.scale = (k * b, k * b, k)
    arm.location = (x, 0, 0)
    if act:
        set_action(arm, act_named(acts, act), frame)
    else:
        L, off = C.pose_from_params(pose if pose is not None else lk.get("pose", {}))
        C.apply_pose(arm, L, off)
    bpy.context.view_layer.update()
    if props and "prop" in lk and not act:
        pname, bone, col = lk["prop"]
        pfile = "char_pushchair.glb" if pname == "pushchair" else "char_props.glb"
        pr, _, _ = imp(os.path.join(M, pfile))
        for o in pr:
            if base(o.name) != pname:
                bpy.data.objects.remove(o, do_unlink=True)
                continue
            tint([o], {"accessory": col})
            if bone:
                o.location = bone_point(arm, bone, (0, 0.075, 0))
            else:
                hl = bone_point(arm, "LeftHand", (0, 0.07, 0))
                hr = bone_point(arm, "RightHand", (0, 0.07, 0))
                mid = (hl + hr) * 0.5
                o.scale = (1, 1, mid.z / 1.0)
                o.location = (mid.x, mid.y, 0)
    log("  %s LOD%d: %d tris" % (name, lod, n))
    return arm, objs, k


def sam(x=0.0, lod=0, act="idle", frame=0):
    objs, arm, acts = imp(os.path.join(M, "char_sam.glb"))
    n = 0
    for o in objs:
        if o.type != "MESH":
            continue
        nm = base(o.name)
        is1 = nm.endswith("_lod1")
        if (lod == 1) != is1 or any(nm.replace("_lod1", "").endswith(r) for r in HIDE_SAM):
            o.hide_render = True
        else:
            n += tris(o)
    arm.scale = (0.989,) * 3
    arm.location = (x, 0, 0)
    set_action(arm, act_named(acts, act), frame)
    log("  Sam LOD%d: %d tris" % (lod, n))
    return arm, objs, acts


# ------------------------------------------------------------------------------------------ sheets

def do_sam():
    clear()
    arm, objs, acts = sam()
    log("char_sam.glb: meshes", sorted(o.name for o in objs if o.type == "MESH"))
    log("char_sam.glb: actions", sorted(a.name for a in acts))
    RND.setup_scene()
    paths = []
    for i, d in enumerate([(0, -1, 0.08), (1, 0, 0.08), (0.75, -1, 0.15)]):
        p = os.path.join(TMP, "s%d.png" % i)
        RND.shoot(p, (0, 0, 0.9), d, 5.2, lens=55)
        paths.append(p)
    RND.tile(paths, os.path.join(C.PREVIEWS, "char_sam.png"), 3)
    RND.setup_scene(res=(900, 900), engine="CYCLES", samples=48)
    paths = []
    for i, d in enumerate([(0, -1, 0.05), (1, -0.1, 0.05), (0.75, -1, 0.12)]):
        p = os.path.join(TMP, "sf%d.png" % i)
        RND.shoot(p, (0, -0.02, 1.63), d, 0.75, lens=70)
        paths.append(p)
    RND.tile(paths, os.path.join(C.PREVIEWS, "char_sam_face.png"), 3)


def do_faces():
    clear()
    RND.setup_scene(res=(640, 640), engine="CYCLES", samples=40)
    paths = []
    names = list(OUTFITS)
    for i, nm in enumerate(names + ["sam"]):
        for o in list(bpy.data.objects):
            if not o.name.startswith("_pv_"):
                bpy.data.objects.remove(o, do_unlink=True)
        if nm == "sam":
            sam()
            k = 0.989
        else:
            arm, objs, k = person(nm, props=False)
        p = os.path.join(TMP, "f%d.png" % i)
        RND.shoot(p, (0, -0.02 * k, 1.645 * k), (0.65, -1, 0.1), 0.85, lens=70)
        paths.append(p)
    RND.tile(paths, os.path.join(C.PREVIEWS, "char_faces.png"), 3)


def do_lineup():
    clear()
    RND.setup_scene(res=(2400, 900))
    x = 0.0
    for name in OUTFITS:
        person(name, x)
        x += 0.95 if name != "mum" else 0.0
    RND.shoot(os.path.join(C.PREVIEWS, "char_lineup.png"), (x / 2 - 0.1, -0.3, 0.85), (0.08, -1, 0.12), 9.5, lens=45)
    RND.shoot(os.path.join(TMP, "l2.png"), (x / 2 - 0.1, -0.3, 0.85), (0.5, -1, 0.15), 10.0, lens=45)
    os.replace(os.path.join(TMP, "l2.png"), os.path.join(C.PREVIEWS, "char_lineup_34.png"))


def do_lods():
    clear()
    RND.setup_scene(res=(2400, 900))
    sam(0.0, 0)
    sam(0.8, 1)
    far, _, _ = imp(os.path.join(M, "char_far.glb"))
    for o in far:
        if base(o.name) == "Far_sam":
            o.location.x = 1.6
            o.scale = (0.989,) * 3
        elif base(o.name) == "Far_worker":
            o.location.x = 4.6
            k = 1.82 / 1.78
            o.scale = (k, k, k)
            tint([o], {k2: LOOKS["worker"][k2] for k2 in ("skin", "top", "legs", "shoes", "hair", "gloves")} | {"accessory": LOOKS["worker"]["hat"]})
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    person("worker", 3.0, 0)
    person("worker", 3.8, 1)
    RND.shoot(os.path.join(C.PREVIEWS, "char_lods.png"), (2.3, 0, 0.9), (0.15, -1, 0.1), 7.5, lens=45)


def do_coat():
    clear()
    RND.setup_scene(res=(2400, 800))
    shots = [("young_woman", "walk", 8), ("young_woman", "walk", 23), ("young_woman", "sit", 0),
             ("elderly_man", "walk", 0), ("office_woman", "walk", 15), ("office_woman", "sit", 0)]
    for i, (nm, an, f) in enumerate(shots):
        person(nm, i * 1.1, act=an, frame=f, props=False)
    RND.shoot(os.path.join(C.PREVIEWS, "char_coat.png"), (2.75, 0, 0.8), (1, -0.35, 0.12), 8.5, lens=40)


STRIP = [("idle", 0), ("walk", 0), ("walk", 8), ("walk", 15), ("walk", 23), ("run", 0), ("run", 6), ("run", 11),
         ("sit", 0), ("car_get_in", 0), ("car_get_in", 10), ("car_get_in", 20), ("car_get_in", 30), ("car_get_in", 45),
         ("punch", 0), ("punch", 8), ("fall", 7), ("fall", 18), ("fall", 27), ("fall", 36),
         ("jump", 0), ("jump", 4), ("jump", 8), ("jump", 14), ("jump", 22), ("block", 0), ("carry_heavy", 0), ("carry_heavy", 15),
         ("push_pushchair", 0), ("push_pushchair", 15), ("get_up", 0), ("get_up", 12), ("get_up", 24), ("get_up", 36), ("get_up", 46),
         ("idle", 60), ("block", 15), ("run", 16), ("walk", 4), ("sit", 30)]


def do_anims():
    clear()
    arm, objs, acts = sam()
    RND.setup_scene(res=(480, 640))
    paths = []
    for i, (an, f) in enumerate(STRIP):
        set_action(arm, act_named(acts, an), f)
        side = an in ("walk", "run", "sit", "fall", "punch", "jump", "carry_heavy", "push_pushchair", "get_up")
        d = (1, -0.25, 0.12) if side else (0.6, -1, 0.2)
        tgt = (0, -0.1, 0.8) if an not in ("fall", "get_up") else (0, 0.0, 0.5)
        if an == "car_get_in":
            tgt = (-0.3, -0.1, 1.2)
        if an == "jump":
            tgt = (0, -0.1, 0.9)
        p = os.path.join(TMP, "a%02d.png" % i)
        RND.shoot(p, tgt, d, 5.0, lens=45)
        paths.append(p)
    RND.tile(paths, os.path.join(C.PREVIEWS, "char_anims.png"), 10)


def do_far():
    clear()
    objs, _, _ = imp(os.path.join(M, "char_far.glb"))
    meshes = sorted([o for o in objs if o.type == "MESH"], key=lambda o: o.name)
    for i, o in enumerate(meshes):
        o.location.x = i * 0.8
        nm = base(o.name).replace("Far_", "")
        if nm in LOOKS:
            lk = LOOKS[nm]
            cols = {k: lk[k] for k in ("skin", "top", "legs", "shoes", "hair", "accessory", "gloves") if k in lk}
            if "hat" in lk:
                cols["accessory"] = lk["hat"]
            tint([o], cols)
        log("far", o.name, tris(o), "tris")
    RND.setup_scene(res=(2000, 700))
    RND.shoot(os.path.join(C.PREVIEWS, "char_far.png"), (len(meshes) * 0.4 - 0.4, 0, 0.85), (0.15, -1, 0.1), 9.0, lens=50)


def main():
    C.log_to(os.path.join(HERE, "char_preview.log"))
    jobs = {"sam": do_sam, "faces": do_faces, "lineup": do_lineup, "lods": do_lods, "coat": do_coat, "anims": do_anims, "far": do_far}
    for s in (ARGS or list(jobs)):
        try:
            log("==", s)
            jobs[s]()
        except Exception:
            log("ERROR\n" + traceback.format_exc())
    log("DONE")


main()
