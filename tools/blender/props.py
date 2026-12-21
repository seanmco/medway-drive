# Medway Drive street furniture and road kit: bus shelter, pillar box, Belisha beacon, wheelie bin,
# telegraph pole, roundabout chevron board, keep-left bollard, traffic signal head, traffic cone, crowd
# barrier, A-frame road barrier, litter bin, bench, Rochester-style Victorian lamp and cast-iron bollard.
# One glb each in assets/models/<name>.glb with a preview in tools/blender/previews/<name>.png.
# Catalogue, sizes and material names: docs/ASSETS_PROPS.md.
#
# Every prop stands on the ground at the origin (z=0 = pavement level); anything with a face (shelter
# opening, signs, signal lenses, letter-box slot) faces Blender -y = game +z. Material names are game keys;
# "glow_*" and "sig_*" are emissive night materials the game maps itself.
#
# Run: blender-launcher.exe --background --python <abs path>/tools/blender/props.py [-- name name ...]
# Output and errors go to tools/blender/props.log (the launcher drops stdout); ends with "DONE". A run with
# names rewrites the log with only those models' lines.
# Headless check of the exported files (no Godot import needed, reads the glb with GLTFDocument):
#   godot --headless --path . --script res://tools/test_props_glb.gd      -> "TEST props_glb ... PASS"
#
# ---------------------------------------------------------------------------------------------- INTEGRATION
# This module is asset data only (no GDScript, no inputs, no --test flag). What main.gd (or the road-dressing
# module that places props) must do:
#  1. Import: the 15 glb files need an editor/--import pass before load("res://assets/models/<name>.glb")
#     works (no .import files exist yet). Models: bus_shelter pillar_box belisha_beacon wheelie_bin
#     telegraph_pole chevron_board keep_left_bollard signal_head traffic_cone crowd_barrier road_barrier
#     litter_bin bench victorian_lamp bollard_iron.
#  2. Do NOT place props with LmChatham._blender(): it builds a node tree plus a ConcavePolygon wall per
#     instance (far too heavy for street furniture) and it sends every unknown key to Landmarks.mat(), which
#     returns a plain WHITE material for glow_* / sig_* (the glb's own emission is thrown away).
#  3. Take the mesh once per model at load: the glb holds one MeshInstance3D; mesh = that .mesh (an ArrayMesh
#     with one surface per material). For each surface s, the material name is
#     mesh.surface_get_material(s).resource_name. Map it ONCE per model (not per instance) with
#     mesh.surface_set_material(s, mat) on the shared mesh, using:
#       "#rrggbb"   -> LmChatham._m(key) (plain shared colour)
#       "tint_bin"  -> LmChatham._m(LmChatham.BLENDER_MATS["tint_bin"])  (#2a2d30 until a tint shader exists)
#       "glass"     -> a shared transparent StandardMaterial3D (alpha ~0.25, roughness 0.1) for the bus
#                      shelter panes; Landmarks.mat("glass") is opaque near-black and makes solid dark panels.
#       glow_* / sig_* -> the shared emissive materials below (one StandardMaterial3D each, made in setup).
#  4. Emissive materials (albedo / emission colour / energy):
#       glow_amber     #f0a020 / #ffa418 / 2.0 x on, where on = fmod(time, 1.0) < 0.5 (Belisha flash, ~1 Hz,
#                      day and night)
#       glow_lamp      #f6e7c0 / #ffd890 / 1.5 * daynight.night  (like daynight.lamp_glow; full on > 0.5)
#       glow_bollard   #f4f4f0 / #ffffff / 0.4 * daynight.night  (keep the white shell readable by day)
#       glow_sign_blue #1f55b0 / #2a64d0 / 0.6 * daynight.night
#       glow_advert    #dfe6ea / #f2f6ff / 0.6 * daynight.night
#       sig_red / sig_amber / sig_green: OFF albedo #5a0a0c / #5a3a08 / #0a4028 with emission disabled; LIT
#                      albedo = emission #ff2010 / #ffa000 / #20ffa0, energy 3.0, day and night. One set of
#                      three per signal group (stage 1.8.0 controller); until then use one shared set with
#                      red/amber/green cycling, or all off. Signal heads of different groups therefore need
#                      separate MultiMeshes (or a per-instance material_override set) per group.
#     Update energies in main.gd's _process (or a 0.1 s timer) by writing the float fields only: no new
#     materials or arrays per frame.
#  5. Placement: origin at the prop's foot on the ground, metres, working face toward local +Z (shelter
#     opening, sign faces, signal lenses, letter slot, bench front, bin front). For a prop at ground point p
#     facing unit direction f (x, z): basis = Basis(Vector3.UP, atan2(f.x, f.z)); y = Terrain.height(x, z)
#     (+ kerb/pavement lift). Batch per model per tile as one MultiMeshInstance3D (near ring only,
#     visibility_range_end ~180 m for small props, ~350 m for telegraph poles / signals / Belisha beacons),
#     cast_shadow OFF for cones, bollards, litter and wheelie bins.
#  6. Collision is not in the glb: add small StaticBody3D shapes in the near ring for solid props (pillar
#     box, poles, lamps, bollards, litter bin, shelter posts); cones, road barriers, wheelie bins and crowd
#     barriers may be pooled RigidBody3D knock-overs. Telegraph poles have no wires (ring head at 8.65 m).
# --------------------------------------------------------------------------------------------------------
import bpy, bmesh, math, os, sys, traceback

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib
import kit
importlib.reload(kit)
from kit import box, beam, poly, cyl, finish, reset
from mathutils import Vector

LOG = os.path.join(kit.HERE, "props.log")

BLACK, IRON, GALV, WHITE = "#1d1f21", "#22262a", "#a7adb1", "#efefeb"
RED_PO, ORANGE, WOOD = "#c41e24", "#ef5a1c", "#8a6440"

# emissive night materials: key -> (base colour, emission colour, exported emission strength).
# These values go into the glb as its fallback look (and the preview); the game is expected to replace every
# glow_* / sig_* surface with its own shared material by name (see INTEGRATION above).
# Signal lenses are exported in their OFF state (dark lens, no emission), so a glb shown without the game's
# signal materials never has all three aspects lit at once.
GLOW = {
	"glow_amber": ("#f0a020", "#ffa418", 2.0),
	"glow_lamp": ("#f6e7c0", "#ffd890", 1.5),
	"glow_bollard": ("#f4f4f0", "#ffffff", 0.35),
	"glow_sign_blue": ("#1f55b0", "#2a64d0", 0.6),
	"glow_advert": ("#dfe6ea", "#f2f6ff", 0.6),
	"sig_red": ("#5a0a0c", "#ff2010", 0.0),
	"sig_amber": ("#5a3a08", "#ffa000", 0.0),
	"sig_green": ("#0a4028", "#20ffa0", 0.0),
}


def _prep():
	"""Register the emissive materials (kit.mat would make them plain grey)."""
	for key, (base, em, strength) in GLOW.items():
		m = bpy.data.materials.get(key) or bpy.data.materials.new(key)
		m.use_nodes = True
		bsdf = m.node_tree.nodes["Principled BSDF"]
		bsdf.inputs["Base Color"].default_value = (*kit._lin(kit._hex(base)), 1.0)
		bsdf.inputs["Roughness"].default_value = 0.3
		for nm in ("Emission Color", "Emission"):
			if nm in bsdf.inputs:
				bsdf.inputs[nm].default_value = (*kit._lin(kit._hex(em)), 1.0)
				break
		if "Emission Strength" in bsdf.inputs:
			bsdf.inputs["Emission Strength"].default_value = strength
		kit._mats[key] = m


def lathe(key, prof, cx=0.0, cy=0.0, seg=12, z0=0.0):
	"""Surface of revolution round the vertical axis at (cx, cy): `prof` = [(radius, z), ...] bottom to top.
	Ends with radius > 0 are capped; radius 0 closes to a point."""
	bm = bmesh.new()
	rings = []
	for r, z in prof:
		if r <= 1e-5:
			rings.append([bm.verts.new((cx, cy, z0 + z))])
		else:
			rings.append([bm.verts.new((cx + r * math.cos(math.tau * i / seg), cy + r * math.sin(math.tau * i / seg), z0 + z)) for i in range(seg)])
	for a, b in zip(rings, rings[1:]):
		for i in range(seg):
			j = (i + 1) % seg
			if len(a) == 1 and len(b) == 1:
				continue
			if len(a) == 1:
				bm.faces.new([a[0], b[i], b[j]][::-1])
			elif len(b) == 1:
				bm.faces.new([a[i], a[j], b[0]])
			else:
				bm.faces.new([a[i], a[j], b[j], b[i]])
	if len(rings[0]) > 1:
		bm.faces.new(list(reversed(rings[0])))
	if len(rings[-1]) > 1:
		bm.faces.new(rings[-1])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return kit._obj("lathe", bm, key)


def fplate(key, pts, y, depth=0.0):
	"""A flat plate in the x-z plane at y (facing -y): `pts` = [(x, z), ...] convex outline. With depth > 0
	it is a slab from y back to y + depth."""
	if depth <= 0:
		v = [(x, y, z) for x, z in pts]
		ob = poly(key, v, [tuple(range(len(v)))])
		# make it face -y
		n = ob.data.polygons[0].normal
		if n.y > 0:
			kit._flip(ob)
		return ob
	n = len(pts)
	v = [(x, y, z) for x, z in pts] + [(x, y + depth, z) for x, z in pts]
	f = [tuple(range(n)), tuple(range(n, 2 * n))]
	for i in range(n):
		j = (i + 1) % n
		f.append((i, j, n + j, n + i))
	bm = bmesh.new()
	vs = [bm.verts.new(p) for p in v]
	for q in f:
		bm.faces.new([vs[i] for i in q])
	bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
	return kit._obj("plate", bm, key)


def disc_y(key, cx, y, cz, r, depth, seg=12):
	"""A round lens or sign disc facing -y, from y back to y + depth."""
	return beam(key, (cx, y, cz), (cx, y + depth, cz), r, verts=seg)


# --------------------------------------------------------------------------------------------- props

def bus_shelter():
	"""3.2 m three-bay glazed bus shelter: dark aluminium frame, glass back and ends, flat roof, perch seat,
	timetable case and an internally lit advert panel at the east end. Open side (the kerb) faces -y."""
	F = "#3b4046"
	W, D, H = 3.2, 1.35, 2.35
	hx = W / 2
	for x in (-hx, -hx / 3, hx / 3, hx):
		for y in (0.0, D):
			box(F, x, y, 0.0, 0.07, 0.07, H)
	# back glass in three bays, kick rails and top rail
	for i in range(3):
		x = -hx + W / 6 + i * W / 3
		box("glass", x, D, 0.15, W / 3 - 0.08, 0.02, H - 0.25)
	box(F, 0, D, 0.08, W, 0.06, 0.08)
	box(F, 0, D, H - 0.1, W, 0.08, 0.1)
	box(F, 0, 0.0, H - 0.1, W, 0.08, 0.1)
	# west end: glass, east end: lit advert case
	box("glass", -hx, D / 2, 0.15, 0.02, D - 0.08, H - 0.25)
	box(F, -hx, D / 2, H - 0.1, 0.08, D, 0.1)
	box(F, hx, D / 2 + 0.15, 0.1, 0.14, D - 0.3, H - 0.25)
	box("glow_advert", hx - 0.075, D / 2 + 0.15, 0.25, 0.01, D - 0.5, H - 0.55)
	box("glow_advert", hx + 0.075, D / 2 + 0.15, 0.25, 0.01, D - 0.5, H - 0.55)
	# roof: thin slab overhanging the kerb side, with a fascia
	box(F, 0, D / 2 - 0.12, H, W + 0.2, D + 0.45, 0.08)
	box("#5a6068", 0, -0.33, H - 0.12, W + 0.2, 0.05, 0.2)
	# perch seat and timetable case on the back wall
	box(F, -hx / 3 - 0.55, D - 0.25, 0.68, 1.1, 0.3, 0.06)
	for x in (-hx / 3 - 1.0, -hx / 3 - 0.1):
		box(F, x, D - 0.14, 0.3, 0.05, 0.06, 0.38)
	box("#e8e8e2", hx / 3 + 0.5, D - 0.03, 1.1, 0.6, 0.02, 0.75)
	box(F, hx / 3 + 0.5, D - 0.02, 1.05, 0.66, 0.03, 0.85)
	return finish("bus_shelter", cam=(0.8, -1.3, 0.5))


def pillar_box():
	"""Type-B style cylindrical pillar box, 1.6 m: red body, black plinth, moulded cap, slot and plate."""
	lathe(BLACK, [(0.27, -0.05), (0.27, 0.12), (0.255, 0.12)], seg=16)
	lathe(RED_PO, [(0.245, 0.12), (0.245, 1.3), (0.275, 1.32), (0.275, 1.38), (0.25, 1.4), (0.2, 1.5),
	               (0.12, 1.56), (0.0, 1.58)], seg=16)
	# letter slot with its hood, collection plate and door outline
	box("#0f0f10", 0, -0.24, 1.12, 0.26, 0.03, 0.035)
	box(RED_PO, 0, -0.255, 1.165, 0.32, 0.05, 0.035)
	box("#f2f2ee", 0, -0.238, 0.82, 0.18, 0.02, 0.17)
	box("#a3181d", 0, -0.236, 0.32, 0.26, 0.02, 0.38)
	box("#d4b24a", 0, -0.24, 1.22, 0.1, 0.02, 0.05)   # crown badge (plain cipher plate)
	return finish("pillar_box", cam=(0.8, -1.4, 0.45), zoom=1.05)


def belisha_beacon():
	"""Zebra crossing beacon: 2.9 m black and white banded pole, amber globe on top (glow_amber)."""
	r, H, band = 0.05, 2.6, 0.3
	z = 0.0
	i = 0
	while z < H - 1e-3:
		h = min(band, H - z)
		cyl(BLACK if i % 2 == 0 else WHITE, 0, 0, z, h, r, 10)
		z += h
		i += 1
	cyl(BLACK, 0, 0, H, 0.06, 0.07, 10)
	bm = bmesh.new()
	bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=8, radius=0.165)
	for v in bm.verts:
		v.co = Vector((v.co.x, v.co.y, v.co.z + H + 0.21))
	kit._obj("globe", bm, "glow_amber")
	return finish("belisha_beacon", cam=(0.9, -1.3, 0.35))


def wheelie_bin():
	"""240 l wheelie bin, 1.07 m: tapered body and lid (tint_bin), black wheels and axle, handle at the
	back (+y). Lid hinge at the back, the front (-y) faces the street."""
	k = "tint_bin"
	w0, d0, w1, d1, h = 0.5, 0.6, 0.58, 0.72, 1.0
	v = [(-w0 / 2, -d0 / 2 - 0.02, 0.05), (w0 / 2, -d0 / 2 - 0.02, 0.05), (w0 / 2, d0 / 2, 0.05), (-w0 / 2, d0 / 2, 0.05),
	     (-w1 / 2, -d1 / 2, h), (w1 / 2, -d1 / 2, h), (w1 / 2, d1 / 2 - 0.04, h), (-w1 / 2, d1 / 2 - 0.04, h)]
	poly(k, v, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
	box(k, 0, -0.01, h, w1 + 0.04, d1 + 0.06, 0.06)                 # lid
	box(k, 0, -d1 / 2 - 0.035, h - 0.06, w1, 0.04, 0.08)            # lid lip
	box(k, 0, d1 / 2 + 0.02, h - 0.12, w1 - 0.04, 0.08, 0.1)        # hinge / handle block
	beam(k, (-0.22, d1 / 2 + 0.07, h - 0.04), (0.22, d1 / 2 + 0.07, h - 0.04), 0.022, verts=6)  # handle
	box(k, 0, -0.04, 0.0, w0 - 0.06, 0.12, 0.12)                    # front foot
	beam(BLACK, (-0.3, d0 / 2 - 0.02, 0.1), (0.3, d0 / 2 - 0.02, 0.1), 0.015, verts=6)
	for x in (-0.27, 0.27):
		beam(BLACK, (x - 0.03, d0 / 2 - 0.02, 0.1), (x + 0.03, d0 / 2 - 0.02, 0.1), 0.1, verts=12)
	return finish("wheelie_bin", cam=(0.9, -1.3, 0.55))


def telegraph_pole():
	"""9 m creosoted timber telephone pole with step bolts, a distribution ring head and a short crossarm
	with insulators. Wires are not included (the game strings them between poles if it wants them)."""
	T = "#4e3d2c"
	lathe(T, [(0.14, -0.2), (0.13, 3.0), (0.1, 9.0), (0.0, 9.12)], seg=10)
	for i in range(10):
		z = 2.6 + i * 0.42
		a = (i % 2) * math.pi
		beam(GALV, (0, 0, z), (0.32 * math.cos(a), 0.0, z), 0.014, verts=5)
	# ring head: a galvanised collar with drop brackets all round
	lathe(GALV, [(0.15, 8.55), (0.15, 8.75)], seg=10)
	for i in range(8):
		a = math.tau * i / 8
		c, s = math.cos(a), math.sin(a)
		beam(GALV, (c * 0.14, s * 0.14, 8.65), (c * 0.4, s * 0.4, 8.65), 0.018, verts=4)
		box("#2a2c2e", c * 0.42, s * 0.42, 8.5, 0.06, 0.06, 0.16)
	# crossarm a little lower, with four porcelain insulators
	box(T, 0, 0, 7.9, 1.6, 0.1, 0.1)
	for x in (-0.7, -0.3, 0.3, 0.7):
		cyl("#e8e6de", x, 0, 8.0, 0.14, 0.04, 8)
	box("#d9d4c2", 0, -0.135, 2.2, 0.12, 0.01, 0.18)   # number plate
	return finish("telegraph_pole", cam=(1.0, -1.2, 0.25), lens=50)


def chevron_board():
	"""Roundabout chevron board, 2.4 x 0.6 m on two posts (bottom edge 0.9 m): black board, white border
	and four white chevrons pointing left (traffic round a UK roundabout goes left). Face toward -y."""
	W, Hb, z0 = 2.4, 0.6, 0.9
	hx = W / 2
	for x in (-0.75, 0.75):
		cyl(GALV, x, 0.06, 0.0, z0 + Hb, 0.038, 8)
	box(BLACK, 0, 0.02, z0, W, 0.04, Hb)
	y = -0.003
	bt = 0.035
	box(WHITE, 0, y, z0, W, 0.005, bt)
	box(WHITE, 0, y, z0 + Hb - bt, W, 0.005, bt)
	box(WHITE, -hx + bt / 2, y, z0, bt, 0.005, Hb)
	box(WHITE, hx - bt / 2, y, z0, bt, 0.005, Hb)
	# chevrons "<": each two quads meeting at the tip
	n, arm, th = 4, 0.42, 0.13
	zc = z0 + Hb / 2
	hh = Hb / 2 - 0.08
	for i in range(n):
		xt = -hx + 0.28 + i * (W - 0.4) / n
		for e in (-1, 1):
			fplate(WHITE, [(xt, zc), (xt + th, zc), (xt + th + arm * 0.62, zc + e * hh), (xt + arm * 0.62, zc + e * hh)][::e], y - 0.002)
	return finish("chevron_board", cam=(0.5, -1.4, 0.3))


def keep_left_bollard():
	"""Internally lit keep-left bollard for traffic islands, 1.1 m: white shell (glow_bollard) on a grey
	base, blue disc with a white down-left arrow (glow_sign_blue) facing -y."""
	box("#4a4d50", 0, 0, 0.0, 0.52, 0.42, 0.14)
	wb, wt, db, dt, h = 0.46, 0.38, 0.36, 0.3, 1.0
	z0 = 0.14
	v = [(-wb / 2, -db / 2, z0), (wb / 2, -db / 2, z0), (wb / 2, db / 2, z0), (-wb / 2, db / 2, z0),
	     (-wt / 2, -dt / 2, z0 + h), (wt / 2, -dt / 2, z0 + h), (wt / 2, dt / 2, z0 + h), (-wt / 2, dt / 2, z0 + h)]
	poly("glow_bollard", v, [(3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)])
	box("#4a4d50", 0, 0, z0 + h, wt + 0.03, dt + 0.03, 0.05)
	# sign: blue disc on the front face, white arrow pointing down-left
	zc = z0 + h - 0.24
	yf = -(db / 2 - (db - dt) / 2 * (zc - z0) / h) - 0.005
	disc_y("glow_sign_blue", 0, yf - 0.012, zc, 0.15, 0.012, 16)
	ya = yf - 0.016
	a = math.radians(-135)                         # down-left
	ux, uz = math.cos(a), math.sin(a)
	px, pz = -uz, ux
	L, sw, hw, hl = 0.2, 0.025, 0.065, 0.08
	tail = (-ux * L / 2, -uz * L / 2)
	neck = (ux * (L / 2 - hl), uz * (L / 2 - hl))
	tip = (ux * L / 2, uz * L / 2)
	fplate(WHITE, [(tail[0] + px * sw, zc + tail[1] + pz * sw), (neck[0] + px * sw, zc + neck[1] + pz * sw),
	               (neck[0] - px * sw, zc + neck[1] - pz * sw), (tail[0] - px * sw, zc + tail[1] - pz * sw)], ya)
	fplate(WHITE, [(neck[0] + px * hw, zc + neck[1] + pz * hw), (tip[0], zc + tip[1]), (neck[0] - px * hw, zc + neck[1] - pz * hw)], ya)
	return finish("keep_left_bollard", cam=(0.6, -1.4, 0.35))


def signal_head():
	"""Three-aspect traffic signal on a 3.3 m grey pole: black head with hoods and a white-edged backing
	board, lenses sig_red / sig_amber / sig_green (top to bottom) facing -y, push-button box on the pole."""
	P = "#555a5e"
	cyl(P, 0, 0, 0.0, 3.3, 0.057, 10)
	cyl(P, 0, 0, 0.0, 0.5, 0.075, 10)
	zb, hh = 2.15, 1.0
	box(BLACK, 0, -0.17, zb, 0.32, 0.26, hh)                 # head
	box(WHITE, 0, -0.03, zb - 0.08, 0.62, 0.02, hh + 0.16)  # backing board border
	box(BLACK, 0, -0.045, zb - 0.03, 0.52, 0.02, hh + 0.06)
	box(P, 0, -0.06, zb + 0.2, 0.08, 0.12, 0.6)              # bracket to the pole
	for i, lens in enumerate(("sig_red", "sig_amber", "sig_green")):
		zc = zb + hh - 0.17 - i * 0.33
		disc_y(lens, 0, -0.305, zc, 0.1, 0.012, 14)
		# hood: a three-sided visor over the lens
		box(BLACK, 0, -0.37, zc + 0.115, 0.26, 0.14, 0.02)
		for e in (-1, 1):
			box(BLACK, e * 0.125, -0.36, zc - 0.03, 0.015, 0.12, 0.16)
	box("#d8d4c4", 0.0, -0.11, 1.0, 0.16, 0.1, 0.24)        # push-button unit
	box(BLACK, 0.0, -0.165, 1.08, 0.06, 0.01, 0.06)
	return finish("signal_head", cam=(0.8, -1.3, 0.3))


def traffic_cone():
	"""750 mm road cone: black square base, orange cone with a white reflective sleeve."""
	box(BLACK, 0, 0, 0.0, 0.38, 0.38, 0.04)
	r = lambda z: 0.15 - (0.15 - 0.03) * (z - 0.04) / 0.71
	lathe(ORANGE, [(r(0.04), 0.04), (r(0.34), 0.34)], seg=12)
	lathe(WHITE, [(r(0.34), 0.34), (r(0.52), 0.52)], seg=12)
	lathe(ORANGE, [(r(0.52), 0.52), (0.03, 0.75), (0.0, 0.76)], seg=12)
	return finish("traffic_cone", cam=(0.9, -1.3, 0.55), zoom=1.05)


def crowd_barrier():
	"""2.3 m galvanised steel crowd-control barrier, 1.1 m high, on two splayed flat feet."""
	L, H = 2.3, 1.1
	hx = L / 2
	r = 0.02
	beam(GALV, (-hx, 0, 0.15), (-hx, 0, H), r, verts=6)
	beam(GALV, (hx, 0, 0.15), (hx, 0, H), r, verts=6)
	beam(GALV, (-hx, 0, H), (hx, 0, H), r, verts=6)
	beam(GALV, (-hx, 0, 0.2), (hx, 0, 0.2), r, verts=6)
	for i in range(1, 15):
		x = -hx + L * i / 15
		box(GALV, x, 0, 0.2, 0.014, 0.014, H - 0.2)
	for x in (-hx + 0.12, hx - 0.12):
		box(GALV, x, 0, 0.0, 0.05, 0.75, 0.03)
		beam(GALV, (x, -0.36, 0.03), (x, 0, 0.2), 0.015, verts=4)
		beam(GALV, (x, 0.36, 0.03), (x, 0, 0.2), 0.015, verts=4)
	return finish("crowd_barrier", cam=(0.5, -1.4, 0.45))


def road_barrier():
	"""1.5 m A-frame road works barrier: red and white striped rail at 0.95 m and a lower white rail, on two
	folding A-frame legs."""
	L, z = 1.5, 0.95
	hx = L / 2
	n = 6
	for i in range(n):
		x = -hx + (i + 0.5) * L / n
		box("#d42a2a" if i % 2 == 0 else WHITE, x, 0, z, L / n, 0.03, 0.15)
	box(WHITE, 0, 0, 0.35, L - 0.2, 0.03, 0.1)
	for x in (-hx + 0.06, hx - 0.06):
		for e in (-1, 1):
			beam("#e9e9e4", (x, e * 0.3, 0.0), (x, 0.03 * e, z + 0.2), 0.025, 0.04)
		box("#2a2c2e", x, 0, z + 0.18, 0.06, 0.1, 0.05)
		box("#2a2c2e", x, -0.3, 0.0, 0.07, 0.12, 0.03)
		box("#2a2c2e", x, 0.3, 0.0, 0.07, 0.12, 0.03)
	return finish("road_barrier", cam=(0.6, -1.4, 0.45))


def litter_bin():
	"""Cast-style black street litter bin, 0.95 m, with a gold band, a ribbed body and a domed hood over the
	posting aperture (facing -y)."""
	lathe(BLACK, [(0.24, 0.0), (0.26, 0.06), (0.26, 0.1), (0.24, 0.12), (0.24, 0.7), (0.27, 0.72), (0.27, 0.76)], seg=16)
	lathe("#c9a227", [(0.245, 0.5), (0.245, 0.55)], seg=16)
	lathe(BLACK, [(0.27, 0.76), (0.27, 0.8), (0.22, 0.88), (0.12, 0.93), (0.0, 0.95)], seg=16)
	box("#0b0b0c", 0, -0.24, 0.58, 0.24, 0.025, 0.1)         # posting aperture
	box(BLACK, 0, -0.265, 0.68, 0.3, 0.05, 0.03)             # rain hood over it
	for i in range(8):
		a = math.tau * (i + 0.5) / 8
		box(BLACK, math.cos(a) * 0.245, math.sin(a) * 0.245, 0.14, 0.03, 0.03, 0.42, a)
	return finish("litter_bin", cam=(0.9, -1.3, 0.5), zoom=1.05)


def bench():
	"""1.8 m park / high-street bench: two black cast-iron ends, five hardwood slats (seat and back). The
	sitter faces -y."""
	L = 1.8
	hx = L / 2
	for x in (-hx + 0.1, hx - 0.1):
		beam(IRON, (x, -0.22, 0.0), (x, -0.2, 0.44), 0.05, 0.035)          # front leg
		beam(IRON, (x, 0.2, 0.0), (x, 0.24, 0.44), 0.05, 0.035)            # back leg
		beam(IRON, (x, -0.26, 0.42), (x, 0.24, 0.42), 0.05, 0.035)         # seat rail
		beam(IRON, (x, 0.22, 0.42), (x, 0.32, 0.85), 0.05, 0.035)          # back upright
		beam(IRON, (x, -0.24, 0.44), (x, -0.24, 0.64), 0.05, 0.035)        # arm post
		beam(IRON, (x, -0.28, 0.64), (x, 0.26, 0.66), 0.06, 0.035)         # arm rest
	for y in (-0.2, -0.08, 0.04, 0.16):
		box(WOOD, 0, y, 0.445, L, 0.1, 0.035)
	for z in (0.58, 0.72):
		# back slats stand upright (0.03 thick in y, 0.1 tall), on the sitter's side of the back uprights;
		# beam() along x puts w along y and h along z
		dy = 0.22 + (z - 0.42) * 0.1 / 0.43
		beam(WOOD, (-hx + 0.02, dy - 0.035, z), (hx - 0.02, dy - 0.035, z), 0.03, 0.1)
	return finish("bench", cam=(0.8, -1.3, 0.5))


def victorian_lamp():
	"""Rochester-style cast-iron street lamp, 4.6 m: fluted base, tapering column with collars, ladder bar,
	and a four-sided tapered lantern (glow_lamp panes) under a pyramid roof and finial."""
	K = "#1b1e20"
	lathe(K, [(0.2, 0.0), (0.2, 0.12), (0.17, 0.16), (0.15, 0.85), (0.12, 0.95), (0.1, 1.05)], seg=12)
	for i in range(8):   # flutes on the base
		a = math.tau * (i + 0.5) / 8
		box(K, math.cos(a) * 0.155, math.sin(a) * 0.155, 0.2, 0.035, 0.035, 0.6, a)
	lathe(K, [(0.085, 1.05), (0.06, 3.5)], seg=10)
	for z in (1.1, 2.3, 3.45):
		lathe(K, [(0.1, z - 0.03), (0.1, z + 0.03)], seg=10)
	# ladder bar
	beam(K, (-0.32, 0, 3.4), (0.32, 0, 3.4), 0.025, verts=6)
	for x in (-0.32, 0.32):
		cyl(K, x, 0, 3.36, 0.06, 0.035, 6)
	# lantern carrier spigot
	lathe(K, [(0.07, 3.5), (0.12, 3.62), (0.12, 3.68)], seg=8)
	# lantern: square frustum, narrow at the bottom, glass panes and corner posts
	zb, zt, rb, rt = 3.68, 4.25, 0.13, 0.21
	lathe("glow_lamp", [(rb, zb), (rt, zt)], seg=4)
	for i in range(4):
		a = math.tau * i / 4
		beam(K, (rb * math.cos(a), rb * math.sin(a), zb), (rt * math.cos(a), rt * math.sin(a), zt), 0.018)
	lathe(K, [(rt + 0.03, zt), (rt + 0.03, zt + 0.05), (0.06, zt + 0.3), (0.03, zt + 0.32), (0.035, zt + 0.4), (0.0, zt + 0.46)], seg=4)
	lathe(K, [(rb + 0.015, zb - 0.02), (rb + 0.015, zb + 0.03)], seg=4)
	return finish("victorian_lamp", cam=(0.9, -1.3, 0.35))


def bollard_iron():
	"""0.95 m cast-iron cannon-style bollard, black, with a raised ring and a ball top."""
	lathe(BLACK, [(0.12, 0.0), (0.125, 0.05), (0.11, 0.1), (0.095, 0.7), (0.115, 0.72), (0.115, 0.77), (0.09, 0.79),
	              (0.075, 0.82), (0.07, 0.85), (0.08, 0.88), (0.07, 0.92), (0.04, 0.95), (0.0, 0.96)], seg=12)
	return finish("bollard_iron", cam=(0.9, -1.3, 0.45), zoom=1.1)


ALL = [bus_shelter, pillar_box, belisha_beacon, wheelie_bin, telegraph_pole, chevron_board, keep_left_bollard,
       signal_head, traffic_cone, crowd_barrier, road_barrier, litter_bin, bench, victorian_lamp, bollard_iron]

if __name__ == "__main__":
	want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
	lines = []
	for fn in ALL:
		if want and fn.__name__ not in want:
			continue
		try:
			reset()
			for o in list(bpy.data.lights):
				bpy.data.lights.remove(o)
			for o in list(bpy.data.cameras):
				bpy.data.cameras.remove(o)
			_prep()
			lines.append(fn())
		except Exception:
			lines.append("%s FAILED\n%s" % (fn.__name__, traceback.format_exc()))
		with open(LOG, "w") as f:
			f.write("\n".join(lines) + "\n")
	with open(LOG, "a") as f:
		f.write("DONE\n")
