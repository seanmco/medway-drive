# Medway Drive characters: preview rendering helpers (used by char_preview.py).
# Daylight: a sky/horizon/ground gradient world (HDRI-like fill) plus a warm sun with soft shadows.
import bpy, math, os
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PREVIEWS = os.path.join(HERE, "previews")


def _world(sc, strength=1.0):
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
    w = sc.world
    nt = w.node_tree
    for n in list(nt.nodes):
        nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -1.0
    mr.inputs["From Max"].default_value = 1.0
    nt.links.new(tc.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], ramp.inputs["Fac"])
    cr = ramp.color_ramp
    # Generated z for the world runs 0 (straight down) .. 1 (straight up)
    cr.elements[0].position = 0.0
    cr.elements[0].color = (0.16, 0.15, 0.13, 1)
    cr.elements[1].position = 1.0
    cr.elements[1].color = (0.32, 0.45, 0.72, 1)
    e = cr.elements.new(0.49)
    e.color = (0.42, 0.41, 0.38, 1)
    e = cr.elements.new(0.52)
    e.color = (0.82, 0.84, 0.86, 1)
    e = cr.elements.new(0.65)
    e.color = (0.6, 0.68, 0.82, 1)
    nt.links.new(ramp.outputs["Color"], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = strength
    nt.links.new(bg.outputs[0], out.inputs[0])


def setup_scene(res=(1280, 800), ground=True, engine="EEVEE", samples=32):
    sc = bpy.context.scene
    engines = [e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items]
    if engine == "CYCLES" and "CYCLES" in engines:
        sc.render.engine = "CYCLES"
        sc.cycles.samples = samples
        sc.cycles.use_denoising = True
        try:
            prefs = bpy.context.preferences.addons["cycles"].preferences
            prefs.compute_device_type = "OPTIX"
            prefs.get_devices()
            for d in prefs.devices:
                d.use = d.type == "OPTIX"
            sc.cycles.device = "GPU"
        except Exception:
            pass
    else:
        sc.render.engine = next((e for e in engines if "EEVEE" in e), "BLENDER_WORKBENCH")
        for k, v in (("taa_render_samples", 32), ("use_raytracing", True), ("use_shadows", True),
                     ("shadow_ray_count", 2), ("use_gtao", True)):
            try:
                setattr(sc.eevee, k, v)
            except Exception:
                pass
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = False
    _world(sc, 0.9)
    try:
        sc.view_settings.view_transform = "AgX"
        sc.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        try:
            sc.view_settings.look = "None"
        except Exception:
            pass
    for o in list(sc.objects):
        if o.name.startswith("_pv_"):
            bpy.data.objects.remove(o, do_unlink=True)
    if ground:
        me = bpy.data.meshes.new("_pv_ground")
        s = 30
        me.from_pydata([(-s, -s, 0), (s, -s, 0), (s, s, 0), (-s, s, 0)], [], [(0, 1, 2, 3)])
        g = bpy.data.objects.new("_pv_ground", me)
        sc.collection.objects.link(g)
        m = bpy.data.materials.get("_pv_ground") or bpy.data.materials.new("_pv_ground")
        m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.32, 0.32, 0.31, 1)
        m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.9
        me.materials.append(m)
    for nm, en, rot, col, ang in (("_pv_sun", 4.2, (48, 6, -38), (1.0, 0.95, 0.88), 2.5),
                                  ("_pv_rim", 1.2, (70, 0, 160), (0.85, 0.9, 1.0), 8.0)):
        ld = bpy.data.lights.new(nm, "SUN")
        ld.energy = en
        ld.color = col
        ld.angle = math.radians(ang)
        lo = bpy.data.objects.new(nm, ld)
        lo.rotation_euler = tuple(math.radians(a) for a in rot)
        sc.collection.objects.link(lo)
    cd = bpy.data.cameras.new("_pv_cam")
    co = bpy.data.objects.new("_pv_cam", cd)
    sc.collection.objects.link(co)
    sc.camera = co
    return co


def shoot(path, target, direction, dist, lens=60, ortho=None):
    sc = bpy.context.scene
    co = sc.camera
    d = Vector(direction).normalized()
    co.location = Vector(target) + d * dist
    co.rotation_euler = (Vector(target) - co.location).to_track_quat("-Z", "Y").to_euler()
    if ortho:
        co.data.type = "ORTHO"
        co.data.ortho_scale = ortho
    else:
        co.data.type = "PERSP"
        co.data.lens = lens
    co.data.clip_start = 0.02
    co.data.clip_end = 200
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)


def tile(paths, out, cols):
    """Join PNG renders (same size) into a grid with Blender's image API."""
    imgs = [bpy.data.images.load(p, check_existing=False) for p in paths]
    w, h = imgs[0].size
    rows = (len(imgs) + cols - 1) // cols
    canvas = np.ones((rows * h, cols * w, 4), dtype=np.float32)
    for i, im in enumerate(imgs):
        px = np.array(im.pixels[:], dtype=np.float32).reshape(h, w, 4)
        r, c = divmod(i, cols)
        r = rows - 1 - r
        canvas[r * h:(r + 1) * h, c * w:(c + 1) * w] = px
    img = bpy.data.images.new("_tile", cols * w, rows * h, alpha=True)
    img.pixels = canvas.ravel()
    img.filepath_raw = out
    img.file_format = "PNG"
    img.save()
    for im in imgs:
        bpy.data.images.remove(im)
    bpy.data.images.remove(img)
    for p in paths:
        try:
            os.remove(p)
        except OSError:
            pass
