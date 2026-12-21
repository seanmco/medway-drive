# Shared helpers for the walk-in interiors (scripts/interiors.gd), on top of kit.py.
#
# An interior model is exported with these top-level nodes, which interiors.gd reads by name:
#   Shell        every static surface joined (floors, walls, furniture); the game gives it trimesh collision
#   Ceiling      the ceiling / roof slab (static too; hidden in the preview render only)
#   IA_<name>    one object per interactable (clock, safe, cash, pallet, door ...), origin at its centre
#   MK_<name>    an empty: a named marker (spawn points, loot spots, guard posts); its Z rotation is a heading
#   LT_<name>    an empty: an interior lamp (the game puts an OmniLight3D there)
# Axes as in kit.py: Blender x = game x, Blender -y = game z, z = height. The entrance door is at the origin and
# the interior runs along Blender +y (game -Z), so heading 0 faces into the building.
import bpy, bmesh, math, os, sys
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, cyl, poly, mat

GROUPS = {}


def reset():
    kit.reset()
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    GROUPS.clear()


class group:
    """with group("IA_clock_hall"): ...  every mesh made inside the block becomes one object of that name."""

    def __init__(self, name):
        self.name = name

    def __enter__(self):
        self.before = set(o.name for o in bpy.data.objects)
        return self

    def __exit__(self, *a):
        new = [o for o in bpy.data.objects if o.name not in self.before and o.type == "MESH"]
        GROUPS.setdefault(self.name, []).extend(new)
        return False


def mk(name, x, y, z=0.0, yaw=0.0):
    """Marker empty MK_<name>; yaw in radians (0 faces Blender +y, i.e. into the building)."""
    ob = bpy.data.objects.new("MK_" + name, None)
    ob.location = (x, y, z)
    ob.rotation_euler = (0.0, 0.0, yaw)
    ob.empty_display_size = 0.4
    bpy.context.collection.objects.link(ob)
    return ob


def lt(name, x, y, z):
    ob = bpy.data.objects.new("LT_" + name, None)
    ob.location = (x, y, z)
    ob.empty_display_size = 0.25
    bpy.context.collection.objects.link(ob)
    return ob


def wall(key, x0, y0, x1, y1, h, t=0.2, gaps=(), z0=0.0):
    """Axis-aligned wall on the line (x0, y0)-(x1, y1), `t` thick centred on the line, from z0 up h.
    gaps: (centre distance from (x0, y0), width, height) door or arch openings; a lintel fills above each."""
    along_x = abs(y1 - y0) < 1e-6
    a, b = (x0, x1) if along_x else (y0, y1)
    sgn = 1.0 if b >= a else -1.0
    L = abs(b - a)
    cuts = sorted(gaps, key=lambda g: g[0])
    pos = 0.0
    pieces = []
    for c, w, gh in cuts:
        pieces.append((pos, c - w / 2, 0.0, h))
        if gh < h:
            pieces.append((c - w / 2, c + w / 2, gh, h))
        pos = c + w / 2
    pieces.append((pos, L, 0.0, h))
    for s0, s1, zz0, zz1 in pieces:
        if s1 - s0 < 1e-3 or zz1 - zz0 < 1e-3:
            continue
        m = a + sgn * (s0 + s1) / 2
        if along_x:
            box(key, m, y0, z0 + zz0, s1 - s0, t, zz1 - zz0)
        else:
            box(key, x0, m, z0 + zz0, t, s1 - s0, zz1 - zz0)


def room_floor(key, x0, y0, x1, y1, z=0.0, thick=0.3):
    box(key, (x0 + x1) / 2, (y0 + y1) / 2, z - thick, abs(x1 - x0), abs(y1 - y0), thick)


def vault(key, a, b, z, r, t=0.3, segs=8):
    """Half-round barrel vault between plan points a and b (axis-aligned or not), springing at height z,
    inner radius r, `t` thick: inner and outer skins plus the two curved bands at the ends."""
    a, b = Vector((a[0], a[1], 0)), Vector((b[0], b[1], 0))
    d = b - a
    if d.length < 1e-3:
        return None
    d.normalize()
    n = Vector((-d.y, d.x, 0))
    v = []
    for end in (a, b):
        for i in range(segs + 1):
            ang = math.pi * i / segs
            for rr in (r, r + t):
                p = end + n * (math.cos(ang) * rr)
                v.append((p.x, p.y, z + math.sin(ang) * rr))
    per = (segs + 1) * 2
    f = []
    for i in range(segs):
        i0, i1 = i * 2, (i + 1) * 2
        # inner skin (faces the tunnel), outer skin
        f.append((i0, per + i0, per + i1, i1))
        f.append((i0 + 1, i1 + 1, per + i1 + 1, per + i0 + 1))
        # end bands
        f.append((i0, i1, i1 + 1, i0 + 1))
        f.append((per + i0, per + i0 + 1, per + i1 + 1, per + i1))
    return poly(key, v, f)


def _join(obs, name):
    obs = [o for o in obs if o.name in bpy.data.objects]
    if not obs:
        return None
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.active_object
    ob.name = name
    ob.data.name = name
    bpy.ops.object.material_slot_remove_unused()
    return ob


def finish_interior(name, cam=(0.35, -0.6, 1.0), lens=30, zoom=1.0, log=None):
    """Join the groups and the shell, export assets/models/<name>.glb (meshes and empties) and render a
    preview with the ceiling hidden. Returns an info line."""
    out_lines = []
    grouped = set()
    for g, obs in GROUPS.items():
        for o in obs:
            grouped.add(o.name)
    joined = []
    for g, obs in list(GROUPS.items()):
        ob = _join(obs, g)
        if ob is None:
            continue
        if g != "Ceiling":
            bpy.ops.object.origin_set(type="ORIGIN_GEOMETRY", center="BOUNDS")
        joined.append(ob.name)
    rest = [o for o in bpy.data.objects if o.type == "MESH" and o.name not in joined]
    shell = _join(rest, "Shell")
    tris = 0
    for o in bpy.data.objects:
        if o.type == "MESH":
            tris += sum(len(p.vertices) - 2 for p in o.data.polygons)
    os.makedirs(kit.MODELS, exist_ok=True)
    out = os.path.join(kit.MODELS, name + ".glb")
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", use_selection=False, export_apply=True,
                              export_materials="EXPORT", export_image_format="NONE")
    nmk = len([o for o in bpy.data.objects if o.name.startswith("MK_")])
    nlt = len([o for o in bpy.data.objects if o.name.startswith("LT_")])
    nia = len([o for o in bpy.data.objects if o.name.startswith("IA_")])
    info = "%s: %d tris, %d interactables, %d markers, %d lamps" % (name, tris, nia, nmk, nlt)
    ceil = bpy.data.objects.get("Ceiling")
    if ceil:
        ceil.hide_render = True
    for o in list(bpy.data.objects):
        if o.type == "EMPTY":
            bpy.data.objects.remove(o, do_unlink=True)
    kit.render_preview(shell, name, cam, lens, zoom)
    return info
