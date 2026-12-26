class_name Landmarks
## Hand-made models for landmarks the generic building shapes can't do justice to, placed on their real
## OpenStreetMap outlines: Rochester Castle keep, Rochester Cathedral, the Chatham Naval Memorial.
## Shapes follow photos and published dimensions (keep about 21 m square and 34 m high, cathedral spire about 47 m).

const NAMES := ["Rochester Castle", "Rochester Cathedral"]

const SITES := {
	"The Victorian Ropery":"The Victorian Ropery", "Guildhall Museum":"Guildhall Museum",
	"Medway Council":"Gun Wharf", "Medway League of Friends":"Medway Maritime Hospital",
	"The Pentagon Shopping Centre":"The Pentagon Shopping Centre",
	"Dockside Outlet Centre":"Dockside Outlet Centre", "Upnor Castle":"Upnor Castle",
	"The Cannon Café":"Fort Amherst"
}

static var _mats := {}


static func mat(key: String) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	# the main building materials are photo textures
	var photo := {"rag": ["castle_wall_slates", 0.33, Color(1.05, 1.03, 1.0)], "caen": ["large_sandstone_blocks_01", 0.6, Color(1.4, 1.36, 1.3)],
		"portland": ["large_sandstone_blocks_01", 0.6, Color(1.5, 1.5, 1.48)], "brick": ["Bricks097", 0.6, Color(1.15, 0.9, 0.85)],
		"slate": ["slate_gemini", 0.45, Color(0.95, 0.95, 0.97)]}
	if photo.has(key):
		_mats[key] = pbr(photo[key][0], photo[key][1], photo[key][2])
		return _mats[key]
	var m := StandardMaterial3D.new()
	match key:
		"brick":
			m.albedo_color = Color("#9b5141")
		"nhs":
			m.albedo_color = Color("#005eb8")
		"rag":   # Kentish ragstone: grey-brown rubble
			m.albedo_color = Color("#eeeae1")
			m.albedo_texture = _noise(0.08, Color("#6e665a"), Color("#a59a87"))
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.12, 0.12, 0.12)
			m.roughness = 1.0
		"caen":  # pale cream limestone
			m.albedo_color = Color("#e4e0dc")
			m.albedo_texture = _noise(0.05, Color("#c7b48c"), Color("#e6d8b6"))
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.1, 0.1, 0.1)
			m.roughness = 0.9
		"slate":
			m.albedo_color = Color("#4f5258")
			m.roughness = 0.7
		"lead":
			m.albedo_color = Color("#a8adb2")
			m.metallic = 0.4
			m.roughness = 0.45
		"glass":
			m.albedo_color = Color("#1d2430")
			m.metallic = 0.3
			m.roughness = 0.38
		"dark":
			m.albedo_color = Color("#1a1714")
			m.roughness = 1.0
		"clock":
			m.albedo_color = Color("#2a5fa8")
			m.roughness = 0.4
		"portland":
			m.albedo_color = Color("#d8d4c8")
			m.roughness = 0.85
		"copper":
			m.albedo_color = Color("#5aa58c")
			m.metallic = 0.3
			m.roughness = 0.5
		"grass":
			m.albedo_color = Color("#5d7d3c")
			m.roughness = 1.0
		"seat_blue":
			m.albedo_color = Color("#1c4f9c")
			m.roughness = 0.7
		"mast_blue":
			m.albedo_color = Color("#9fc4e8")
			m.roughness = 0.6
		"steel":
			m.albedo_color = Color("#8a8d90")
			m.metallic = 0.3
			m.roughness = 0.55
		"white":
			m.albedo_color = Color("#eeeeea")
			m.roughness = 0.8
		"pitch":
			m.albedo_color = Color("#3f8f3a")
			m.roughness = 1.0
		"roof_grey":
			m.albedo_color = Color("#9a9fa3")
			m.roughness = 0.6
		"roof_pale":   # Priestfield: near-white sheet roofs of the Medway Stand and Rainham End
			m.albedo_color = Color("#e3e6e8")
			m.roughness = 0.55
		"clad_blue":   # Priestfield: mid-blue wall cladding, doors and fascias
			m.albedo_color = Color("#3d7fd1")
			m.roughness = 0.6
		"clad_sky":    # Priestfield: pale blue corrugated sheet on the Gordon Road side
			m.albedo_color = Color("#8db9e8")
			m.roughness = 0.6
		"buff":        # Priestfield: yellow stock brick
			m.albedo_color = Color("#c6a473")
			m.roughness = 0.95
		"concrete":
			m.albedo_color = Color("#a3a39d")
			m.roughness = 0.95
		"lamp":
			m.albedo_color = Color("#f6f2dc")
			m.emission_enabled = true
			m.emission = Color("#f6f2dc")
			m.emission_energy_multiplier = 0.5
	_mats[key] = m
	return m


## Real surface textures (CC0, from Poly Haven and ambientCG, in assets/tex): colour, normal and roughness maps
## projected in world space, so they need no texture coordinates and run on unbroken across boxes.
## `per_m` is repeats per metre; `tint` multiplies the photo's colour.
static var _tex_mats := {}
const TEX_MEAN := {"castle_wall_slates": "#8a7e66", "large_sandstone_blocks_01": "#928568", "yellow_brick": "#a5896b",
	"Bricks097": "#856a54", "Bricks051": "#a8705d", "roof_slates_02": "#908675", "clay_roof_tiles_02": "#91502b",
	"black_painted_planks": "#1a1b20", "Plaster001": "#d7d3d0", "Concrete048": "#a29887", "CorrugatedSteel005": "#999b9e",
	"PavingStones099": "#898982", "flint_gemini": "#75716e", "slate_gemini": "#595f66", "cladding_gemini": "#a9adb3", "weatherboard_gemini": "#dcdcd8",
	"conc_bridge_gemini": "#b7b3a9", "brick_bridge_gemini": "#5d4438", "steel_green_gemini": "#35483c", "stock_brick_gemini": "#ab9873", "grass_bank_gemini": "#5f6339"}

static func pbr(id: String, per_m: float, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "%s|%.2f|%s" % [id, per_m, tint.to_html(false)]
	if _tex_mats.has(key):
		return _tex_mats[key]
	var m := StandardMaterial3D.new()
	var base := "res://assets/tex/%s/" % id
	if ResourceLoader.exists(base + "col.jpg"):
		m.albedo_texture = _tex(base + "col.jpg")
		m.albedo_color = tint
		if ResourceLoader.exists(base + "nrm.jpg"):
			m.normal_enabled = true
			m.normal_texture = _tex(base + "nrm.jpg")
			m.normal_scale = 0.6
		if ResourceLoader.exists(base + "rgh.jpg"):
			m.roughness_texture = _tex(base + "rgh.jpg")
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		# walls are rarely square to the map; a sharp blend stops two projections of the same brick interfering
		m.uv1_triplanar_sharpness = 14.0
		m.uv1_scale = Vector3(per_m, per_m, per_m)
	else:
		m.albedo_color = Color(TEX_MEAN.get(id, "#888888")) * tint
	m.roughness = 1.0
	_tex_mats[key] = m
	return m


static func _tex(path: String) -> Texture2D:
	var known := ResourceLoader.has_cached(path)
	var t: Texture2D = load(path)
	if not known:
		pace(PACE_TEXTURE_US)
	return t


## A photo texture tinted so its average matches a flat colour the model was built with.
static func pbr_like(id: String, per_m: float, flat: Color) -> StandardMaterial3D:
	var mean := Color(TEX_MEAN.get(id, "#888888"))
	var tint := Color(clampf(flat.r / maxf(mean.r, 0.05), 0.2, 2.2), clampf(flat.g / maxf(mean.g, 0.05), 0.2, 2.2), clampf(flat.b / maxf(mean.b, 0.05), 0.2, 2.2))
	# keep some of the photo's own colour so brick still reads as brick
	return pbr(id, per_m, tint.lerp(Color.WHITE, 0.25))


## Give a flat-coloured landmark material a real surface, chosen from the name it was registered under.
static var _textured := {}   # material -> its textured version, worked out once

static func textured(m: Material) -> Material:
	if _textured.has(m):
		return _textured[m]
	var out := _textured_pick(m)
	_textured[m] = out
	return out


static func _textured_pick(m: Material) -> Material:
	var sm := m as StandardMaterial3D
	if sm == null or sm.albedo_texture != null or sm.emission_enabled or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		return m
	var key := ""
	for k in _mats:
		if _mats[k] == m:
			key = String(k).to_lower()
			break
	if key == "":
		return m
	var c := sm.albedo_color
	var yellowish := c.r > 0.55 and c.g > 0.45 and c.b < c.r * 0.8 and c.g > c.r * 0.72
	if key.contains("glass") or key.contains("lamp") or key.contains("seat") or key.contains("pitch") or key.contains("water") or key.contains("gold") or key.contains("sign") or key.contains("steel") or key.contains("metal") or key.contains("iron") or key.contains("lead") or key.contains("copper"):
		return m
	if key.contains("clad") or key.contains("shed") or key.contains("corrug"):
		return pbr_like("cladding_gemini", 0.35, c)
	if key.contains("flint"):
		return pbr_like("flint_gemini", 0.5, c)
	if key.contains("rag") or key.contains("rubble") or key.contains("stone_dark") or key.contains("kent"):
		return pbr_like("castle_wall_slates", 0.33, c)
	if key.contains("brick") or key.contains("stock"):
		return pbr_like("yellow_brick" if yellowish else "Bricks097", 0.6, c)
	if key.contains("slate") or key.contains("shingle"):
		return pbr_like("slate_gemini" if key.contains("slate") else "roof_slates_02", 0.45, c)
	if key.contains("tile") or key.contains("clay"):
		return pbr_like("clay_roof_tiles_02", 0.5, c)
	if key.contains("board") and c.r > 0.6 and c.g > 0.6:
		return pbr_like("weatherboard_gemini", 0.6, c)   # painted white boards
	if key.contains("board") or key.contains("timber") or key.contains("plank") or key.contains("wood"):
		return pbr_like("black_painted_planks", 0.5, c)
	if key.contains("ashlar") or key.contains("portland") or key.contains("caen") or key.contains("stone") or key.contains("lime"):
		return pbr_like("large_sandstone_blocks_01", 0.6, c)
	if key.contains("render") or key.contains("plaster") or key.contains("stucco") or key.contains("cream") or key.contains("white"):
		return pbr_like("Plaster001", 0.5, c)
	if key.contains("conc"):
		return pbr_like("Concrete048", 0.4, c)
	return m


static func _noise(freq: float, a: Color, b: Color) -> Texture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	var g := Gradient.new()
	g.set_color(0, a)
	g.set_color(1, b)
	t.color_ramp = g
	return t


## Oriented box of a footprint: [centre, along (unit), across (unit), length, width].
static func frame(ring: PackedVector2Array) -> Array:
	var best := 0.0
	var ax := Vector2.RIGHT
	for i in ring.size():
		var d := ring[(i + 1) % ring.size()] - ring[i]
		if d.length() > best:
			best = d.length()
			ax = d.normalized()
	var ay := Vector2(-ax.y, ax.x)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in ring:
		var q := Vector2(p.dot(ax), p.dot(ay))
		lo = lo.min(q)
		hi = hi.max(q)
	var mid := (lo + hi) * 0.5
	var c := ax * mid.x + ay * mid.y
	return [c, ax, ay, hi.x - lo.x, hi.y - lo.y]


static var _boxes := {}

## Cylinders and prisms are shared by size (rounded to the millimetre), so each size is generated only once.
static func _cyl_mesh(r_top: float, r_bot: float, h: float, sides: int) -> CylinderMesh:
	var k := "%d|%d|%d|%d" % [roundi(r_top * 1000.0), roundi(r_bot * 1000.0), roundi(h * 1000.0), sides]
	if not _boxes.has(k):
		var cm := CylinderMesh.new()
		cm.top_radius = r_top
		cm.bottom_radius = r_bot
		cm.height = h
		cm.radial_segments = sides
		cm.rings = 1
		_boxes[k] = cm
	return _boxes[k]


static func _prism_mesh(size: Vector3) -> PrismMesh:
	var k := "p%d|%d|%d" % [roundi(size.x * 1000.0), roundi(size.y * 1000.0), roundi(size.z * 1000.0)]
	if not _boxes.has(k):
		var pm := PrismMesh.new()
		pm.size = size
		_boxes[k] = pm
	return _boxes[k]



static var _mesh_arrays := {}

## A mesh's triangles as [vertices, normals, indices]. The shapes the models are made of are worked out here: asking
## the engine (PrimitiveMesh.get_mesh_arrays too) uploads the mesh and reads it back off the graphics card, which
## stops the main thread until the card has finished everything it was given, once per size of cylinder or roof.
static func _arrays(m: Mesh) -> Array:
	if _mesh_arrays.has(m):
		return _mesh_arrays[m]
	var made := _shape(m)
	if not made.is_empty():
		_mesh_arrays[m] = made
		return made
	var a: Array = (m as PrimitiveMesh).get_mesh_arrays() if m is PrimitiveMesh else m.surface_get_arrays(0)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if ix.is_empty():
		ix.resize(vs.size())
		for i in vs.size():
			ix[i] = i
	var out := [vs, ns, ix]
	if m is PrimitiveMesh:
		_mesh_arrays[m] = out   # only shared, unchanging primitives are kept
	return out

## The engine's own box, prism, cylinder and sphere as plain triangles; [] for any other mesh.
static func _shape(m: Mesh) -> Array:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	if m is BoxMesh:
		var h := (m as BoxMesh).size * 0.5
		for ax in 3:
			for sg: float in [-1.0, 1.0]:
				var n := Vector3.ZERO
				n[ax] = sg
				var u := Vector3.ZERO
				u[(ax + 1) % 3] = h[(ax + 1) % 3]
				var v := Vector3.ZERO
				v[(ax + 2) % 3] = h[(ax + 2) % 3]
				var c := n * h[ax]
				_quad(vs, ns, [c - u - v, c + u - v, c + u + v, c - u + v], [n, n, n, n])
	elif m is PrismMesh and is_equal_approx((m as PrismMesh).left_to_right, 0.5):
		var s := (m as PrismMesh).size
		var h := s * 0.5
		var nr := Vector3(s.y, s.x * 0.5, 0.0).normalized()
		var nl := Vector3(-nr.x, nr.y, 0.0)
		for sg: float in [-1.0, 1.0]:
			var n := Vector3(0, 0, sg)
			_tri(vs, ns, [Vector3(0, h.y, sg * h.z), Vector3(-h.x, -h.y, sg * h.z), Vector3(h.x, -h.y, sg * h.z)], [n, n, n])
		_quad(vs, ns, [Vector3(0, h.y, -h.z), Vector3(0, h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, -h.y, -h.z)], [nr, nr, nr, nr])
		_quad(vs, ns, [Vector3(0, h.y, -h.z), Vector3(0, h.y, h.z), Vector3(-h.x, -h.y, h.z), Vector3(-h.x, -h.y, -h.z)], [nl, nl, nl, nl])
		var d := Vector3.DOWN
		_quad(vs, ns, [Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, -h.y, h.z), Vector3(-h.x, -h.y, h.z)], [d, d, d, d])
	elif m is CylinderMesh and (m as CylinderMesh).cap_top and (m as CylinderMesh).cap_bottom:
		var cm := m as CylinderMesh
		var h := cm.height * 0.5
		var ny := (cm.bottom_radius - cm.top_radius) / cm.height
		var up := Vector3(0, h, 0)
		for i in cm.radial_segments:
			var a0 := TAU * i / cm.radial_segments
			var a1 := TAU * (i + 1) / cm.radial_segments
			var d0 := Vector3(sin(a0), 0, cos(a0))
			var d1 := Vector3(sin(a1), 0, cos(a1))
			var n0 := (d0 + Vector3(0, ny, 0)).normalized()
			var n1 := (d1 + Vector3(0, ny, 0)).normalized()
			var t0 := d0 * cm.top_radius + up
			var t1 := d1 * cm.top_radius + up
			var b0 := d0 * cm.bottom_radius - up
			var b1 := d1 * cm.bottom_radius - up
			# the same rings as the engine's, so normals spread over a taper in the same way
			for r in cm.rings + 1:
				var f0 := float(r) / (cm.rings + 1)
				var f1 := float(r + 1) / (cm.rings + 1)
				_tri(vs, ns, [t0.lerp(b0, f0), t1.lerp(b1, f0), t0.lerp(b0, f1)], [n0, n1, n0])
				_tri(vs, ns, [t1.lerp(b1, f0), t1.lerp(b1, f1), t0.lerp(b0, f1)], [n1, n1, n0])
			if cm.top_radius > 0.0:
				_tri(vs, ns, [up, t0, t1], [Vector3.UP, Vector3.UP, Vector3.UP])
			if cm.bottom_radius > 0.0:
				_tri(vs, ns, [-up, b0, b1], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	elif m is SphereMesh and not (m as SphereMesh).is_hemisphere:
		var sm := m as SphereMesh
		var hh := sm.height * 0.5
		var pt := func(i: int, j: int) -> Array:
			var v := PI * j / (sm.rings + 1)
			var a := TAU * i / sm.radial_segments
			var d := Vector3(sin(a) * sin(v), cos(v), cos(a) * sin(v))
			return [d * Vector3(sm.radius, hh, sm.radius), (d * Vector3(hh, sm.radius, hh)).normalized()]
		for j in sm.rings + 1:
			for i in sm.radial_segments:
				var p00: Array = pt.call(i, j)
				var p10: Array = pt.call(i + 1, j)
				var p01: Array = pt.call(i, j + 1)
				var p11: Array = pt.call(i + 1, j + 1)
				_tri(vs, ns, [p00[0], p10[0], p01[0]], [p00[1], p10[1], p01[1]])
				_tri(vs, ns, [p10[0], p11[0], p01[0]], [p10[1], p11[1], p01[1]])
	if vs.is_empty():
		return []
	var ix := PackedInt32Array()
	ix.resize(vs.size())
	for i in vs.size():
		ix[i] = i
	return [vs, ns, ix]


## A triangle turned to face the way its normals point (Godot draws clockwise faces); a flat one is left out.
static func _tri(vs: PackedVector3Array, ns: PackedVector3Array, p: Array, n: Array) -> void:
	var c: Vector3 = (p[1] - p[0]).cross(p[2] - p[0])
	if c.length_squared() < 1e-14:
		return
	var order := [0, 2, 1] if c.dot(n[0] + n[1] + n[2]) > 0.0 else [0, 1, 2]
	for k: int in order:
		vs.append(p[k])
		ns.append(n[k])


static func _quad(vs: PackedVector3Array, ns: PackedVector3Array, p: Array, n: Array) -> void:
	_tri(vs, ns, [p[0], p[1], p[2]], [n[0], n[1], n[2]])
	_tri(vs, ns, [p[0], p[2], p[3]], [n[0], n[2], n[3]])


## One piece of a Kit while a model is being put together. It carries its shape in `pm` (scaled by `ps`) or `raw`
## and never sets `mesh`: a MeshInstance3D given a mesh makes the renderer upload that mesh at once, and a model of
## a thousand boxes, all merged and thrown away by _batch, used to hand the main thread a thousand box uploads.
class Part extends MeshInstance3D:
	var pm: Mesh = null
	var ps := Vector3.ONE
	var raw: Array = []                 # [vertices, normals, indices] when the shape is no shared mesh

	func arrays() -> Array:
		return raw if pm == null else Landmarks._arrays(pm)


## The main thread runs every upload the model workers have queued at once, in whichever frame it next reaches the
## renderer, so a tile's twenty models finished inside one frame used to cost that frame 20 to 30 ms. While the game
## is being played a model worker calls this after each upload with its rough cost, and waits for the next frame
## once a frame has PACE_US of them. Nothing waits behind a loading screen, in the aerial view or in tests (`game`
## is set by Interiors.setup). All callers hold main.build_lock, so the two counters need no lock of their own.
const PACE_US := 3500.0
const PACE_SURFACE_US := 90.0         # one mesh surface: its buffers, and its share of the scene's bookkeeping
const PACE_VERTEX_US := 0.03
const PACE_TEXTURE_US := 1200.0
static var game: Node = null
static var _pace_frame := -1
static var _pace_sum := 0.0

static func pace(us: float) -> void:
	if OS.get_thread_caller_id() == OS.get_main_thread_id() or not is_instance_valid(game):
		return
	if not game.playing or game.waiting_spawn or game.aerial:
		return
	var f := Engine.get_process_frames()
	if f != _pace_frame:
		_pace_frame = f
		_pace_sum = 0.0
	_pace_sum += us
	if _pace_sum < PACE_US:
		return
	var t0 := Time.get_ticks_msec()
	while Engine.get_process_frames() == f and Time.get_ticks_msec() - t0 < 100:
		OS.delay_usec(1000)


static var _unit_box: BoxMesh = null

## A box piece, from a single unit box shared by every box.
static func box_part(size: Vector3) -> Part:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	var p := Part.new()
	p.pm = _unit_box
	p.ps = size
	return p


static func mesh_part(m: PrimitiveMesh) -> Part:
	var p := Part.new()
	p.pm = m
	return p


## A piece from plain triangles (vertices and one normal each, not indexed).
static func raw_part(vs: PackedVector3Array, ns: PackedVector3Array) -> Part:
	var p := Part.new()
	var ix := PackedInt32Array()
	ix.resize(vs.size())
	for i in vs.size():
		ix[i] = i
	p.raw = [vs, ns, ix]
	return p


## Collision triangles of a piece, in its own frame.
static func part_faces(p: Part) -> PackedVector3Array:
	var arr := p.arrays()
	var vs: PackedVector3Array = arr[0]
	var out := PackedVector3Array()
	for i: int in (arr[2] as PackedInt32Array):
		out.append(vs[i] * p.ps)
	return out


class Kit:
	var root := Node3D.new()
	var shapes := PackedVector3Array()   # collision faces
	var c := Vector2.ZERO
	var ax := Vector2.RIGHT
	var ay := Vector2.DOWN
	var y0 := 0.0

	## World point from local (along, up, across) metres.
	func at(u: float, h: float, v: float) -> Vector3:
		var p := c + ax * u + ay * v
		return Vector3(p.x, y0 + h, p.y)

	func basis() -> Basis:
		return Basis(Vector3(ax.x, 0, ax.y), Vector3.UP, Vector3(ay.x, 0, ay.y))

	func box(u: float, h: float, v: float, su: float, sh: float, sv: float, m: String, solid := true) -> void:
		var mi := Landmarks.box_part(Vector3(su, sh, sv))
		mi.material_override = Landmarks.mat(m)
		mi.transform = Transform3D(basis(), at(u, h + sh * 0.5, v))
		root.add_child(mi)
		if solid:
			var f := Landmarks.part_faces(mi)
			for i in f.size():
				shapes.append(mi.transform * f[i])

	func cyl(u: float, h: float, v: float, r_top: float, r_bot: float, sh: float, m: String, sides := 8) -> void:
		var mi := Landmarks.mesh_part(Landmarks._cyl_mesh(r_top, r_bot, sh, sides))
		mi.material_override = Landmarks.mat(m)
		mi.transform = Transform3D(basis(), at(u, h + sh * 0.5, v))
		root.add_child(mi)

	## Pitched roof along u: a triangular prism.
	func roof(u: float, h: float, v: float, su: float, rise: float, sv: float, m: String) -> void:
		var mi := Landmarks.mesh_part(Landmarks._prism_mesh(Vector3(sv, rise, su)))
		mi.material_override = Landmarks.mat(m)
		mi.transform = Transform3D(basis() * Basis(Vector3.UP, PI * 0.5), at(u, h + rise * 0.5, v))
		root.add_child(mi)

	## A row of battlements along a wall top.
	func merlons(u0: float, v0: float, u1: float, v1: float, h: float, m: String) -> void:
		var L := Vector2(u1 - u0, v1 - v0).length()
		var n := int(L / 1.6)
		for k in n:
			var t := (k + 0.5) / n
			var mi := Landmarks.box_part(Vector3(0.9, 1.1, 0.9))
			mi.material_override = Landmarks.mat(m)
			mi.transform = Transform3D(basis(), at(lerpf(u0, u1, t), h + 0.55, lerpf(v0, v1, t)))
			root.add_child(mi)

	func finish() -> Node3D:
		if not shapes.is_empty():
			var body := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var sh := ConcavePolygonShape3D.new()
			sh.backface_collision = true
			sh.set_faces(shapes)
			cs.shape = sh
			body.add_child(cs)
			root.add_child(body)
		return root


static func make(name: String, ring: PackedVector2Array, ground: float, height := 0.0, rise := 0.0) -> Node3D:
	var f := frame(ring)
	var k := Kit.new()
	k.c = f[0]
	k.ax = f[1]
	k.ay = f[2]
	k.y0 = ground - 0.3
	match name:
		"Rochester Castle":
			# The mapped forebuilding extends the long axis on the north-east.
			k.c-=k.ax*2.85
			var along:=k.ax
			k.ax=k.ay
			k.ay=-along
			_castle(k, f[4], f[4])
		"Rochester Cathedral":
			_cathedral(k, f[3], f[4])
		_:
			_details(k,name,f[3],f[4],height+0.28,rise)
	return _batch(k,name)


static var batch_us := 0
static var batch_n := 0

static func _batch(k:Kit,name:String) -> Node3D:
	var bt0 := Time.get_ticks_usec()
	var r_ := _batch_inner(k, name)
	batch_us += Time.get_ticks_usec() - bt0
	batch_n += 1
	return r_


static func _batch_inner(k:Kit,name:String) -> Node3D:
	var root := k.finish()
	# Batch static stonework by material while preserving the original collision.
	var batches := {}   # material -> [vertices, normals]
	for child in root.get_children():
		if not child is MeshInstance3D: continue
		var piece := child as Part
		if piece == null and child.mesh == null: continue
		var m: Material = textured(child.material_override)
		if not batches.has(m):
			batches[m] = [PackedVector3Array(), PackedVector3Array()]
		var arr := piece.arrays() if piece != null else _arrays(child.mesh)
		var vs: PackedVector3Array = arr[0]
		var ns: PackedVector3Array = arr[1]
		var ix: PackedInt32Array = arr[2]
		var xf: Transform3D = child.transform
		var nb: Basis = xf.basis.inverse().transposed()
		if piece != null:
			xf = xf * Transform3D(Basis.from_scale(piece.ps), Vector3.ZERO)
		var bv: PackedVector3Array = batches[m][0]
		var bn: PackedVector3Array = batches[m][1]
		var base := bv.size()
		bv.resize(base + ix.size())
		bn.resize(base + ix.size())
		for i in ix.size():
			var j := ix[i]
			bv[base + i] = xf * vs[j]
			bn[base + i] = (nb * ns[j]).normalized() if j < ns.size() else Vector3.UP
		batches[m][0] = bv
		batches[m][1] = bn
		child.free()
	for m in batches:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = batches[m][0]
		arrays[Mesh.ARRAY_NORMAL] = batches[m][1]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		pace(PACE_SURFACE_US + PACE_VERTEX_US * (batches[m][0] as PackedVector3Array).size())
		var mesh := MeshInstance3D.new()
		mesh.mesh = am
		mesh.material_override = m
		root.add_child(mesh)
	root.name = name.replace(".","")
	for child in root.get_children():
		if child is MeshInstance3D:
			child.visibility_range_end = 1800 if name in NAMES else 950
			child.visibility_range_end_margin = 70
	return root


# Retain the surveyed footprint and wall collision. Roof ornaments and
# facade bands are visual only, so they cannot obstruct adjacent streets.
static func _details(k:Kit,nm:String,l:float,w:float,h:float,rise:float) -> void:
	# "Guildhall Museum" and "Upnor Castle" have no case: their footprints are in LmRochester.SKIP and
	# LmStrood.SKIP (Blender models), and tile_builder skips them before the SITES lookup, so _details never sees them.
	match nm:
		"The Victorian Ropery":
			k.roof(0,h,0,l,2.2,w,"slate")
			for i in 12:
				k.box((i-5.5)*l/12,h+1,0,1.2,2,1,"brick",false)
		"Mountbatten House":
			for i in 13:
				for side in [-1,1]:
					k.box(0,h-3.15*(i+1),side*w*0.5,l,0.54,0.55,"portland",false)
			k.box(0,h,0,l*0.48,3,w*0.54,"slate",false)
			k.cyl(0,h+3,0,0.06,0.15,7,"lead")
		"Dockside Outlet Centre","The Pentagon Shopping Centre":
			var length := maxf(l,w)*0.65
			for side in [-1,1]:
				k.box(0,h,side*5,length if l>w else 18,0.6,0.6,"lead",false)
			k.roof(0,h,0,length if l>w else 18,3.5,10 if l>w else length,"glass")
			for i in 8:
				k.box((i-3.5)*l*0.07,h,0,0.45,3.6,10,"lead",false)
		"Gun Wharf","Medway Maritime Hospital":
			for i in 4:
				k.box((i-1.5)*l*0.09,h,0,5.2,1.8,4.5,"lead",false)
			var cross := nm=="Medway Maritime Hospital"
			k.box(0,h,0,13,4,1,"nhs" if cross else "slate",false)
			for side in [-1,1]:
				var label := Label3D.new()
				label.text = "NHS" if cross else "Medway Council"
				label.font_size = 84
				label.pixel_size = 0.041 if cross else 0.018
				label.transform = Transform3D(k.basis()*Basis(Vector3.UP,PI if side<0 else 0.0),k.at(0,h+2,side*0.55))
				k.root.add_child(label)
		"Fort Amherst":
			for side in [-1,1]:
				k.box(side*l*0.39,h,0,2.2,1.1,2.2,"brick",false)
				var barrel := mesh_part(_cyl_mesh(0.23,0.34,3.5,64))
				barrel.material_override=mat("dark")
				barrel.transform=Transform3D(k.basis()*Basis(Vector3.RIGHT,1.32),k.at(side*l*0.39,h+1.4,1))
				k.root.add_child(barrel)
		_:
			if nm.contains("Covered Slipway"):
				var radius := maxf(3,rise)
				for i in 12:
					var a := PI*i/12.0
					var b := PI*(i+1)/12.0
					var start := Vector2(w*0.5*cos(a),radius*sin(a))
					var end := Vector2(w*0.5*cos(b),radius*sin(b))
					var mid := (start+end)*0.5
					k.box(0,h+mid.y-0.13,mid.x,l,0.26,start.distance_to(end)+0.12,"glass" if i in [4,7] else "slate",false)
					var panel := k.root.get_child(-1) as MeshInstance3D
					panel.basis=k.basis()*Basis(Vector3.RIGHT,-(end-start).angle())


# Rochester facades. Local x follows the shopfront, z faces the street.
static func historic_fronts() -> Node3D:
	var k:=Kit.new()
	k.c=Vector2(-1844.15,-22.85)
	k.ax=Vector2(0.522,0.853).normalized()
	k.ay=Vector2(-k.ax.y,k.ax.x)
	k.y0=Terrain.ground(k.c.x,k.c.y)-0.28
	k.box(0,0,-6.1,9.35,11.75,12.2,"brick",false)
	k.roof(0,11.73,-6.1,9.55,2.3,12.4,"slate")
	for x in [-4.45,-2.05,2.05,4.45]:
		k.box(x,0,0.12,0.38,11.7,0.38,"brick",false)
		for i in 18: k.box(x,0.55+i*0.6,0.28,0.49,0.17,0.16,"brick",false)
	for x in [-3.26,-1.19,1.19,3.26]:
		k.box(x,6,0.12,1.26,4.35,0.28,"portland",false)
		k.box(x,6.14,0.27,1.03,4.05,0.06,"glass",false)
		k.box(x,8.17,0.32,1.03,0.08,0.07,"portland",false)
		k.box(x,6.14,0.32,0.06,4.05,0.06,"portland",false)
	for x in [-3.25,3.25]:
		k.box(x,0.72,0.1,1.2,3.9,0.19,"portland",false)
		k.box(x,0.85,0.2,0.96,3.6,0.12,"glass",false)
		k.box(x,2.6,0.28,1,0.06,0.04,"portland",false)
	k.box(0,0,0.16,4.0,4.7,0.56,"caen",false)
	k.box(0,0,0.49,3.12,4.15,0.14,"dark",false)
	for x in [-1.86,1.86]:
		k.cyl(x,0,0.62,0.18,0.24,4.64,"portland")
	for j in 19:
		var a:=PI*j/18.0
		k.box(cos(a)*1.58,3.04+sin(a)*1.55,0.57,0.36,0.38,0.19,"portland",false)
	for i in range(-4,5): k.box(i*0.34,0,0.58,0.3,3.0,0.14,"portland",false)
	k.box(0,4.87,0.36,4.63,0.32,0.85,"portland",false)
	k.box(0,11.38,0.16,9.95,0.4,0.76,"portland",false)
	for j in range(-12,13): k.box(j*0.38,11.12,0.27,0.16,0.29,0.32,"caen",false)
	for j in 20:
		k.box(0,11.75+j*0.11,0.04,9.52-j*0.46,0.12,0.22,"brick",false)
	for side in [-1,1]:
		k.box(side*2.4,12.85,0.1,5.56,0.28,0.64,"portland",false)
		k.root.get_child(-1).basis=k.basis()*Basis(Vector3.BACK,-side*0.45)
	k.cyl(0,13.3,-1.9,1.15,1.25,2.86,"dark",8)
	for j in 8:
		var a:=TAU*j/8
		k.cyl(cos(a)*1.16,13.5,-1.9+sin(a)*1.16,0.105,0.105,2.8,"portland")
	k.cyl(0,16.22,-1.9,0.06,1.55,1.47,"slate",8)
	k.cyl(0,17.65,-1.9,0.025,0.065,1.19,"lead")
	# Double-sided projecting clock, hour markers and hands.
	k.box(0,10.26,1.75,0.46,0.54,3.6,"portland",false)
	k.cyl(0,10.23,3.64,1.48,1.48,0.60,"dark",48)
	k.root.get_child(-1).basis=k.basis()*Basis(Vector3.BACK,PI/2)
	for side in [-1,1]:
		k.cyl(side*0.32,10.51,3.64,1.31,1.31,0.04,"portland",48)
		k.root.get_child(-1).basis=k.basis()*Basis(Vector3.BACK,PI/2)
		for j in 12:
			var a:=TAU*j/12
			k.box(side*0.36,10.41+cos(a)*1.09,3.64+sin(a)*1.09,0.045,0.22,0.076,"dark",false)
			k.root.get_child(-1).basis=k.basis()*Basis(Vector3.RIGHT,a)
		for a in [-1.05,0.98]:
			var l:=0.94 if a>0 else 0.64
			k.box(side*0.39,10.53+(cos(a)-1)*l/2,3.64+side*sin(a)*l/2,0.04,l,0.085,"dark",false)
			k.root.get_child(-1).basis=k.basis()*Basis(Vector3.RIGHT,side*a)
	return _batch(k,"Corn Exchange")


static func eastgate() -> Node3D:
	# the whole house is modelled on its mapped outline in lm_rochester.gd
	return LmRochester.eastgate_house()


## A stepped seating rake. a0..a1 is the stand's length, f the front and b the back edge, rising from
## h0 to h1 in n steps. along_u: the stand runs along u (rake across v), otherwise the reverse.
## slab > 0 makes each step a thin deck (open underneath) instead of a block down to the ground.
static func _rake(k: Kit, a0: float, a1: float, f: float, b: float, h0: float, h1: float, n: int, along_u: bool, m: String, slab := 0.0) -> void:
	var d := absf(b - f) / n
	for i in n:
		var pc := lerpf(f, b, (i + 0.5) / n)
		var top := lerpf(h0, h1, (i + 1.0) / n)
		var bot := top - slab if slab > 0.0 else 0.0
		if along_u:
			k.box((a0 + a1) * 0.5, bot, pc, a1 - a0, top - bot, d, m, false)
		else:
			k.box(pc, bot, (a0 + a1) * 0.5, d, top - bot, a1 - a0, m, false)


## A thin stay in the v-h plane from (h_top, v_top) down to (h_bot, v_bot), with v_bot > v_top.
static func _stay(k: Kit, u: float, h_top: float, v_top: float, h_bot: float, v_bot: float, m: String) -> void:
	var run := v_bot - v_top
	var drop := h_top - h_bot
	k.box(u, (h_top + h_bot) * 0.5 - 0.05, (v_top + v_bot) * 0.5, 0.1, 0.1, sqrt(run * run + drop * drop), m, false)
	k.root.get_child(-1).basis = k.basis() * Basis(Vector3.RIGHT, atan2(drop, run))


## White lattice floodlight pylon with a lamp head panel turned towards the pitch centre.
static func _pylon(k: Kit, u: float, v: float, H: float) -> void:
	var s := 0.8
	var bay := 3.0
	var L := sqrt(4.0 * s * s + bay * bay)
	var a := atan2(bay, 2.0 * s)
	k.box(u, 0, v, 2.2, 1.2, 2.2, "concrete")
	for su in [-1.0, 1.0]:
		for sv in [-1.0, 1.0]:
			k.box(u + su * s, 0, v + sv * s, 0.16, H, 0.16, "white", false)
	for i in int(H / bay):
		var hb := i * bay
		var dir := 1.0 if i % 2 == 0 else -1.0
		for sd in [-1.0, 1.0]:
			k.box(u, hb + bay - 0.05, v + sd * s, 2.0 * s, 0.1, 0.1, "white", false)
			k.box(u + sd * s, hb + bay - 0.05, v, 0.1, 0.1, 2.0 * s, "white", false)
			k.box(u, hb + bay * 0.5 - 0.05, v + sd * s, L, 0.1, 0.1, "white", false)
			k.root.get_child(-1).basis = k.basis() * Basis(Vector3.BACK, a * dir)
			k.box(u + sd * s, hb + bay * 0.5 - 0.05, v, 0.1, 0.1, L, "white", false)
			k.root.get_child(-1).basis = k.basis() * Basis(Vector3.RIGHT, a * dir)
	var yaw := atan2(-u, -v)
	var face := Vector2(-u, -v).normalized() * 0.3
	k.box(u, H, v, 5.0, 3.6, 0.5, "white", false)
	k.root.get_child(-1).basis = k.basis() * Basis(Vector3.UP, yaw)
	k.box(u + face.x, H + 0.2, v + face.y, 4.6, 3.2, 0.1, "lamp", false)
	k.root.get_child(-1).basis = k.basis() * Basis(Vector3.UP, yaw)


## MEMS Priestfield Stadium, Gillingham. Local u runs along the mapped pitch (east-south-east),
## v across it (positive towards Gordon Road): Medway Stand at -v, Rainham End at +u,
## Gordon Road Stand at +v, Brian Moore Stand at -u.
static func priestfield() -> Node3D:
	# Surfaces, made explicit so nothing here depends on the automatic guess: photo textures for the
	# yellow stock brick street walls and the concrete apron; sheet cladding, roofs, paint, steel and
	# seats are flat colours (registered under keys the guess leaves alone).
	if not _mats.has("pf_brick"):
		_mats["pf_brick"] = pbr_like("yellow_brick", 0.6, Color("#c2a274"))
		_mats["pf_conc"] = pbr("Concrete048", 0.4)
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color("#eeeeea")
		paint.roughness = 0.8
		_mats["pf_paint"] = paint
	var k := Kit.new()
	k.c = Vector2(2136.05, 639.35)
	k.ax = Vector2(0.9086, 0.4175).normalized()
	k.ay = Vector2(-k.ax.y, k.ax.x)
	# A level playing surface: the highest ground under the pitch, so the terrain never shows through.
	var g := Terrain.height(k.c.x, k.c.y)
	for iu in [-1, 0, 1]:
		for iv in [-1, 0, 1]:
			var q: Vector2 = k.c + k.ax * (iu * 52.0) + k.ay * (iv * 34.0)
			g = maxf(g, Terrain.height(q.x, q.y))
	k.y0 = g + 0.1
	# apron under the whole ground (the mapped stadium outline), carried down to meet the slope
	k.box(-5.5, -4, -6.2, 153, 4, 97.6, "pf_conc")
	# pitch 105 x 68 with a grass surround and markings
	k.box(0, 0, 0, 112, 0.05, 74, "pitch", false)
	for sv in [-1.0, 1.0]:
		k.box(0, 0.05, sv * 34.0, 105.12, 0.03, 0.12, "pf_paint", false)
		k.box(sv * 52.5, 0.05, 0, 0.12, 0.03, 68.12, "pf_paint", false)
		k.box(sv * 36.0, 0.05, 0, 0.12, 0.03, 40.3, "pf_paint", false)
		for sw in [-1.0, 1.0]:
			k.box(sv * 44.25, 0.05, sw * 20.15, 16.5, 0.03, 0.12, "pf_paint", false)
			k.box(sv * 52.5, 0.05, sw * 3.66, 0.12, 2.44, 0.12, "pf_paint", false)
		k.box(sv * 52.5, 2.44, 0, 0.12, 0.12, 7.44, "pf_paint", false)
	k.box(0, 0.05, 0, 0.12, 0.03, 68.0, "pf_paint", false)

	# Street level outside, relative to the playing surface (Redfern Avenue lies lower, Gordon Road about level).
	var pn: Vector2 = k.c + k.ay * -57.0
	var hn := clampf(Terrain.ground(pn.x, pn.y) - k.y0, -4.0, 0.0)
	var ps: Vector2 = k.c + k.ay * 44.5
	var hs := clampf(Terrain.ground(ps.x, ps.y) - k.y0, -4.0, 0.5)
	# roof level of the Medway Stand from the LIDAR top of the mapped block (ground 34.6 + 14.8 m)
	var rh := clampf(49.4 - k.y0, 13.0, 17.0)

	# Medway Stand (north): two tiers under a deep, almost white sheet roof hung from pale blue
	# A-frame masts along the rear. Its back is what Redfern Avenue sees: yellow brick ground floor
	# with blue shutters, cream bays with two bands of dark windows, every third bay solid blue cladding.
	k.box(1, -4, -54.7, 118, rh + 4.0, 0.6, "pf_paint")
	for u in [-58.0, 60.0]:
		k.box(u, -4, -46.5, 0.5, rh + 4.0, 17, "clad_blue")
	k.box(1, 0, -38, 118, 1.2, 0.4, "pf_paint")
	_rake(k, -57.7, 59.7, -38.2, -45.5, 1.2, 4.6, 6, true, "seat_blue")
	k.box(1, 4.6, -45.9, 117.4, 2.4, 0.8, "pf_paint", false)
	_rake(k, -57.7, 59.7, -45.5, -54.4, 7.0, rh - 2.8, 7, true, "seat_blue", 1.2)
	k.box(1, rh, -46, 120, 0.4, 19.5, "roof_pale", false)
	k.box(1, rh - 0.9, -36.35, 120, 0.9, 0.2, "clad_blue", false)
	var bay := 118.0 / 12.0
	var fv := -55.08
	var eave := rh - 1.3
	k.box(1, eave, fv, 118.2, 1.3, 0.2, "clad_blue", false)
	k.box(1, hn, fv, 118.2, 3.2, 0.2, "pf_brick", false)
	for i in 12:
		var bu := -58.0 + (i + 0.5) * bay
		if i % 3 == 1:
			k.box(bu, hn + 3.2, fv, bay, eave - hn - 3.2, 0.2, "clad_blue", false)
			k.box(bu, hn, fv - 0.05, 2.0, 2.6, 0.2, "clad_blue", false)
		else:
			for wy in [0.4, 0.68]:
				k.box(bu, lerpf(hn + 3.2, eave, wy), fv, bay - 1.4, 1.5, 0.22, "glass", false)
			k.box(bu, hn, fv - 0.05, bay - 3.2, 2.8, 0.2, "clad_blue", false)
	var leg := sqrt(1.6 * 1.6 + 4.5 * 4.5)
	for i in 13:
		var mu := -58.0 + i * bay
		k.box(mu, hn, fv - 0.05, 0.9, eave - hn, 0.3, "pf_brick", false)
		k.box(mu, rh + 0.4, -46, 0.25, 0.12, 19.5, "mast_blue", false)
		k.cyl(mu, rh, -54.2, 0.08, 0.14, 6.5, "mast_blue")
		for sd in [-1.0, 1.0]:
			k.box(mu + sd * 0.8, rh + 2.25 - 0.07, -54.2, leg, 0.14, 0.14, "mast_blue", false)
			k.root.get_child(-1).basis = k.basis() * Basis(Vector3.BACK, -sd * atan2(4.5, 1.6))
		_stay(k, mu, rh + 4.5, -54.2, rh + 0.5, -41.0, "mast_blue")
	# floodlights on this side sit on the stand roof, on short lattice stubs at the rear
	for lu in [-43.25, -13.75, 15.75, 45.25]:
		for sd in [-0.5, 0.5]:
			k.box(lu + sd, rh + 0.4, -52.6, 0.12, 5.0, 0.12, "pf_paint", false)
		k.box(lu, rh + 5.2, -52.6, 4.2, 2.4, 0.4, "pf_paint", false)
		k.box(lu, rh + 5.3, -52.35, 3.9, 2.2, 0.1, "lamp", false)
	# club shop / offices block closing the north-west corner (inside the mapped outline)
	k.box(-70.15, -4, -47.35, 23.7, 12.0, 14.7, "clad_blue")
	k.box(-70.15, 8.0, -47.35, 24.1, 0.3, 15.1, "slate", false)

	# Rainham End (east): single tier under a deep pale cantilever roof that joins the Medway Stand's.
	k.box(70.7, -4, -2.25, 0.6, 16, 70.5, "pf_paint")
	for v in [-37.5, 33.0]:
		k.box(64, -4, v, 14, 16, 0.5, "clad_blue")
	k.box(57, 0, -2.25, 0.4, 1.2, 70.5, "pf_paint")
	_rake(k, -37.2, 32.7, 57.2, 70.4, 1.2, 9.5, 9, false, "seat_blue")
	k.box(63.0, 12.0, -2.25, 18.5, 0.4, 72, "roof_pale", false)
	k.box(53.85, 11.1, -2.25, 0.2, 0.9, 72, "clad_blue", false)
	k.box(66.0, 12.0, -46.5, 12.5, 0.4, 17, "roof_pale", false)
	# conference and banqueting block behind the north-east corner (not mapped: size approximate)
	k.box(84.5, -4, -37, 25, 13, 30, "pf_paint")
	k.box(84.5, 7.6, -37, 25.2, 1.2, 30.2, "clad_blue", false)
	k.box(84.5, 9.0, -37, 25.6, 0.35, 30.6, "roof_pale", false)

	# Gordon Road Stand (south): low, long, single tier under a narrow grey roof. From Gordon Road:
	# yellow brick below, pale blue corrugated sheet above.
	k.box(-4, -4, 42.3, 120, 9.9, 0.4, "pf_brick")
	k.box(-4, hs + 2.9, 42.56, 120.2, 5.9 - hs - 2.9, 0.12, "clad_sky", false)
	for u in [-64.0, 56.0]:
		k.box(u, -4, 40, 0.4, 9.6, 5, "clad_sky")
	k.box(-4, 0, 37.5, 120, 1.0, 0.3, "pf_paint")
	_rake(k, -63.8, 55.8, 37.7, 42.1, 1.0, 3.4, 4, true, "seat_blue")
	k.box(-4, 5.6, 39.6, 121, 0.3, 6.4, "roof_grey", false)

	# Brian Moore Stand (west): open temporary stand, blue seating decks on a grey steel scaffold.
	# It stops short of the Gordon Road corner; a low pale blue strip runs behind its northern half.
	_rake(k, -30, 22, -59.5, -80.5, 1.5, 11.0, 10, false, "seat_blue", 0.4)
	for i in 6:
		var pu := -60.0 - i * 4.1
		var top := lerpf(1.1, 10.6, i / 5.0)
		for j in 8:
			k.box(pu, 0, -30.0 + j * 7.43, 0.15, top, 0.15, "steel", false)
		k.box(pu, top - 0.12, -4, 0.12, 0.12, 52, "steel", false)
		if i > 1:
			k.box(pu, top * 0.5, -4, 0.1, 0.1, 52, "steel", false)
	var bl := sqrt(7.43 * 7.43 + 10.6 * 10.6)
	for j in 7:
		k.box(-80.5, 5.25, -26.285 + j * 7.43, 0.1, 0.1, bl, "steel", false)
		k.root.get_child(-1).basis = k.basis() * Basis(Vector3.RIGHT, atan2(10.6, 7.43) * (1.0 if j % 2 == 0 else -1.0))
	for v in [-30.0, 22.0]:
		k.box(-70, 5.8, v, 23.05, 0.15, 0.15, "steel", false)
		k.root.get_child(-1).basis = k.basis() * Basis(Vector3.BACK, -atan2(9.5, 21.0))
		k.box(-70, 0, v, 22, 1.1, 0.12, "steel")
	k.box(-81, 0, -4, 0.12, 1.1, 52.2, "steel")
	k.box(-80.9, 11.0, -4, 0.06, 1.1, 52, "steel", false)
	k.box(-59, 0, -4, 0.3, 1.1, 52, "pf_paint")
	k.box(-84.8, -4, -17, 5.0, 7.0, 26, "pf_paint")
	k.box(-84.8, 3.0, -17, 5.3, 0.25, 26.3, "clad_sky", false)

	# lattice floodlight pylons stand only at the two Gordon Road corners
	_pylon(k, 65, 38, 30.0)
	_pylon(k, -74, 36, 30.0)
	return _batch(k, "MEMS Priestfield Stadium")


## The keep: a roofless square tower of ragstone with three square corner turrets and one round one
## (rebuilt after the siege of 1215), a lower forebuilding, and rows of round-headed window openings.
static func _castle(k: Kit, L: float, W: float) -> void:
	LmRochester._materials()
	var s := clampf(maxf(L, W), 19.0, 23.0)
	var hs := s * 0.5
	var H := 34.5
	var t := 3.4   # wall thickness
	k.box(0, 0, -hs + t * 0.5, s, H, t, "rag")
	k.box(0, 0, hs - t * 0.5, s, H, t, "rag")
	k.box(-hs + t * 0.5, 0, 0, t, H, s - 2 * t, "rag")
	k.box(hs - t * 0.5, 0, 0, t, H, s - 2 * t, "rag")
	k.box(0, 0, 0.0, s - 2 * t, 6.0, s - 2 * t, "grass")   # floor of the ruined interior
	k.box(0, 0, 0, t * 0.6, H - 4.0, s - 2 * t, "rag")      # the cross wall that divides the keep
	var corners := [[-1, -1], [1, -1], [1, 1], [-1, 1]]
	for i in 4:
		var cu: float = corners[i][0] * (hs - 2.2)
		var cv: float = corners[i][1] * (hs - 2.2)
		if i == 2:
			k.cyl(cu, 0, cv, 3.0, 3.1, H + 3.8, "rag", 16)
		else:
			k.box(cu, 0, cv, 5.4, H + 3.8, 5.4, "rag")
			# pale ashlar quoins up the outer corner
			var qu: float = corners[i][0]
			var qv: float = corners[i][1]
			k.box(cu + qu * 2.72, 0, cv + qv * 2.35, 0.12, H + 3.8, 0.8, "rx_dress", false)
			k.box(cu + qu * 2.35, 0, cv + qv * 2.72, 0.8, H + 3.8, 0.12, "rx_dress", false)
		k.merlons(cu - 2.4, cv - 2.6, cu + 2.4, cv - 2.6, H + 3.8, "rag")
		k.merlons(cu - 2.4, cv + 2.6, cu + 2.4, cv + 2.6, H + 3.8, "rag")
	k.merlons(-hs + 5, -hs + 0.5, hs - 5, -hs + 0.5, H, "rag")
	k.merlons(-hs + 5, hs - 0.5, hs - 5, hs - 0.5, H, "rag")
	k.merlons(-hs + 0.5, -hs + 5, -hs + 0.5, hs - 5, H, "rag")
	k.merlons(hs - 0.5, -hs + 5, hs - 0.5, hs - 5, H, "rag")
	# window openings on every face, four storeys
	for lvl in [7.0, 14.0, 21.5, 28.0]:
		var wh := 2.6 if lvl < 20.0 else 3.4
		for side in 4:
			for col in [-0.25, 0.25]:
				var u: float = col * s
				var pos: Array
				match side:
					0: pos = [u, -hs - 0.02, 1.4, 0.15]
					1: pos = [u, hs + 0.02, 1.4, 0.15]
					2: pos = [-hs - 0.02, u, 0.15, 1.4]
					_: pos = [hs + 0.02, u, 0.15, 1.4]
				k.box(pos[0], lvl, pos[1], pos[2], wh, pos[3], "dark", false)
				k.box(pos[0], lvl-0.14, pos[1],pos[2]+0.26,0.17,pos[3]+0.26,"rx_dress",false)
				# ashlar surround: a pale slab behind the opening and a ring round its head
				k.box(pos[0], lvl-0.3, pos[1], (pos[2]+0.7) if side<2 else 0.08, wh+0.3, 0.08 if side<2 else (pos[3]+0.7), "rx_dress", false)
				k.cyl(pos[0],lvl+wh-0.06,pos[1],1.05,1.05,0.1,"rx_dress",12)
				k.root.get_child(-1).basis=k.basis()*Basis(Vector3.RIGHT if side<2 else Vector3.BACK,PI/2)
				k.cyl(pos[0],lvl+wh-0.10,pos[1],0.7,0.7,0.2,"dark",12)
				k.root.get_child(-1).basis=k.basis()*Basis(Vector3.RIGHT if side<2 else Vector3.BACK,PI/2)
				if lvl>20: k.box(pos[0],lvl,pos[1],0.23,wh,0.23,"rag",false)
	# forebuilding on one face: the entrance stair tower, two-thirds height
	k.box(0, 0, -hs - 3.5, s * 0.55, H * 0.62, 7.0, "rag")
	for fe in [-1.0, 1.0]:
		k.box(fe * (s * 0.275 + 0.02), 0, -hs - 6.7, 0.12, H * 0.62, 0.7, "rx_dress", false)
		k.box(fe * (s * 0.275 - 0.3), 0, -hs - 7.02, 0.7, H * 0.62, 0.12, "rx_dress", false)
	# flat pilaster buttress up the middle of each face, and a plinth course
	for pe in [-1.0, 1.0]:
		k.box(0, 0, pe * (hs + 0.12), 2.2, H - 1.0, 0.3, "rag", false)
		k.box(pe * (hs + 0.12), 0, 0, 0.3, H - 1.0, 2.2, "rag", false)
	k.merlons(-s * 0.27, -hs - 6.6, s * 0.27, -hs - 6.6, H * 0.62, "rag")


## The cathedral: long nave and aisles, transepts, central tower with lead spire and clock, and the
## pale west front with its four turrets, great window and round-arched doorway.
static func _cathedral(k: Kit, L: float, W: float) -> void:
	L = clampf(L, 70.0, 110.0)
	W = clampf(W, 24.0, 45.0)
	var west := -L * 0.5    # the end with the lower x (west); flip if the long axis points west
	var dir := 1.0
	if k.ax.x < 0.0:
		dir = -1.0
		west = L * 0.5
	var u0 := west
	var u1 := -west
	var nave_w := 12.0
	# nave and choir
	k.box((u0 + u1) * 0.5, 0, 0, L - 2.0, 19.0, nave_w, "rag")
	k.roof((u0 + u1) * 0.5, 19.0, 0, L - 2.0, 6.5, nave_w + 0.8, "slate")
	# aisles
	for sv in [-1.0, 1.0]:
		k.box(u0 + dir * L * 0.3, 0, sv * (nave_w * 0.5 + 3.5), L * 0.56, 10.0, 7.0, "rag")
		k.roof(u0 + dir * L * 0.3, 10.0, sv * (nave_w * 0.5 + 3.5), L * 0.56, 2.5, 7.4, "slate")
	# transepts (two pairs, as at Rochester)
	for tu in [0.5, 0.78]:
		var u: float = u0 + dir * L * tu
		k.box(u, 0, 0, 11.0, 17.0, minf(W, 38.0), "rag")
		var r := mesh_part(_prism_mesh(Vector3(11.8, 5.5, minf(W, 38.0) + 0.6)))
		r.material_override = mat("slate")
		r.transform = Transform3D(k.basis(), k.at(u, 17.0 + 2.75, 0))
		k.root.add_child(r)
	# central tower and spire at the first crossing
	var tc := u0 + dir * L * 0.5
	k.box(tc, 0, 0, 12.5, 33.0, 12.5, "rag")
	for pu in [-1.0, 1.0]:
		for pv in [-1.0, 1.0]:
			k.box(tc + pu * 6.0, 0, pv * 6.0, 1.3, 33.0, 1.3, "caen", false)      # ashlar angle buttresses
			k.cyl(tc + pu * 5.9, 33.0, pv * 5.9, 0.05, 0.75, 4.2, "caen", 8)      # corner pinnacles
	k.merlons(tc - 6, -6, tc + 6, -6, 33.0, "caen")
	k.merlons(tc - 6, 6, tc + 6, 6, 33.0, "caen")
	k.cyl(tc, 33.0, 0, 0.12, 5.4, 17.0, "lead", 8)
	k.cyl(tc,50,0,0.06,0.09,2,"lead")
	k.box(tc,51,0,1.2,0.1,0.1,"lead",false)
	for z in [-1.0,1.0]:
		for i in 8:
			var u := u0+dir*L*(0.065+0.049*i)
			k.box(u,0,z*13,0.8,10.5,1.45,"rag",false)
			k.box(u+dir*1.9,3,z*13,1.7,5,0.16,"glass",false)
			k.box(u+dir*1.9,3,z*13,0.14,5,0.24,"portland",false)
			k.box(u+dir*1.9,13,z*6,1.5,4,0.18,"glass",false)
			k.box(u+dir*1.9,13,z*6,0.13,4,0.24,"caen",false)
		for a in [0.5,0.78]:
			for j in range(-2,3):
				k.box(u0+dir*L*a+1.6*j,6,z*minf(W,38)*0.5,1.1,8-abs(j)*0.7,0.17,"glass",false)
		for j in [-4,-2,2,4]:
			k.box(j,26,z*6.25,1.1,5,0.18,"dark",false)
			k.box(z*6.25,26,j,0.18,5,1.1,"dark",false)
		k.box(0,32,z*6.25,13,0.65,0.65,"portland",false)
		k.box(z*6.25,32,0,0.65,0.65,13,"portland",false)
	for sv in [-1.0, 1.0]:
		k.cyl(tc, 28.0, sv * 6.3, 1.3, 1.3, 0.2, "clock", 20)
		k.root.get_child(-1).basis=k.basis()*Basis(Vector3.RIGHT,PI*0.5)
		k.box(tc,28,sv*6.45,0.11,1.0,0.12,"portland",false)
		k.box(tc,28,sv*6.45,0.74,0.10,0.12,"portland",false)
	# west front: wide screen wall, four turrets with conical caps, great window, doorway
	var wf := u0 - dir * 0.8
	k.box(wf, 0, 0, 2.5, 22.0, 13.5, "caen")
	for sv in [-1.0, 1.0]:
		k.box(wf, 0, sv * 10.6, 2.5, 13.0, 8.0, "caen")                     # lower aisle ends
		k.box(wf - dir * 1.3, 2.0, sv * 10.6, 0.12, 6.0, 2.2, "glass", false)
		k.box(wf - dir * 1.32, 12.4, sv * 10.6, 0.16, 0.5, 8.0, "portland", false)
	for tv in [-14.5, -6.5, 6.5, 14.5]:
		var th := 27.0 if absf(tv) < 10.0 else 26.0
		k.cyl(wf - dir * 0.3, 0, tv, 1.9, 2.1, th, "caen", 8)
		k.cyl(wf - dir * 0.3, th, tv, 0.05, 2.1, 6.0, "caen", 8)
		for ring in [5.0, 9.5, 14.0, 18.5, 23.0]:
			if ring < th: k.cyl(wf - dir * 0.3, ring, tv, 2.22, 2.22, 0.3, "portland", 8)   # arcaded stages
		k.cyl(wf - dir * 0.3, th - 0.4, tv, 2.3, 2.3, 0.4, "portland", 8)
	k.box(wf - dir * 1.28, 9.5, 0, 0.12, 9.5, 7.0, "glass", false)     # great west window
	k.box(wf - dir * 1.28, 0, 0, 0.12, 5.0, 3.0, "dark", false)       # doorway
	for i in range(-3,4):
		k.box(wf-dir*1.38,9.5,i,0.2,9.5,0.12,"caen",false)
	for y in [9.3,13.2,17.1,19.0]:
		k.box(wf-dir*1.38,y,0,0.2,0.24,7.6,"caen",false)
	k.merlons(wf, -6, wf, 6, 22.0, "caen")


## Chatham Naval Memorial on the Great Lines: a Portland stone obelisk on a stepped base,
## topped by a copper globe carried on four ship's prows.
static func naval_memorial(pos: Vector2, ground: float) -> Node3D:
	var k := Kit.new()
	k.c = pos
	k.y0 = ground - 0.2
	k.box(0, 0, 0, 14.0, 1.0, 14.0, "portland")
	k.box(0, 1.0, 0, 10.0, 1.0, 10.0, "portland")
	k.box(0, 2.0, 0, 6.5, 4.0, 6.5, "portland")
	k.cyl(0, 6.0, 0, 1.6, 2.6, 22.0, "portland", 4)
	for i in 4:
		var a := i * PI * 0.5 + PI * 0.25
		k.box(cos(a) * 1.4, 26.0, sin(a) * 1.4, 0.6, 2.2, 0.6, "copper", false)
	var ball := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.6
	sm.height = 3.2
	ball.mesh = sm
	ball.material_override = mat("copper")
	ball.position = k.at(0, 29.4, 0)
	k.root.add_child(ball)
	# drawn piece by piece, not merged: the pieces take their shapes now
	for ch in k.root.get_children():
		var p := ch as Part
		if p != null:
			p.mesh = p.pm
			p.basis = p.basis * Basis.from_scale(p.ps)
	return k.finish()


## Robson, who is always outside KFC in Gillingham.
static func robson() -> Node3D:
	var root := Node3D.new()
	root.name = "Robson"
	var skin := StandardMaterial3D.new()
	skin.albedo_color = Color("#8d5b3e")
	skin.roughness = 0.8
	var hoodie := StandardMaterial3D.new()
	hoodie.albedo_color = Color("#2b2f38")
	hoodie.roughness = 0.9
	var jeans := StandardMaterial3D.new()
	jeans.albedo_color = Color("#2f4a6e")
	jeans.roughness = 0.9
	var shoe := StandardMaterial3D.new()
	shoe.albedo_color = Color("#f2f2f2")
	var hair := StandardMaterial3D.new()
	hair.albedo_color = Color("#16110d")
	hair.roughness = 1.0
	var parts := [
		[Vector3(-0.11, 0.42, 0), Vector3(0.15, 0.84, 0.17), jeans], [Vector3(0.11, 0.42, 0), Vector3(0.15, 0.84, 0.17), jeans],
		[Vector3(-0.11, 0.05, 0.04), Vector3(0.16, 0.1, 0.28), shoe], [Vector3(0.11, 0.05, 0.04), Vector3(0.16, 0.1, 0.28), shoe],
		[Vector3(0, 1.18, 0), Vector3(0.46, 0.66, 0.26), hoodie],
		[Vector3(0, 1.58, 0), Vector3(0.12, 0.12, 0.12), skin],
		[Vector3(0, 1.75, 0), Vector3(0.23, 0.26, 0.24), skin],
		[Vector3(0, 1.9, -0.01), Vector3(0.25, 0.07, 0.26), hair],
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = p[1]
		mi.mesh = bm
		mi.material_override = p[2]
		mi.position = p[0]
		root.add_child(mi)
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.name = "ArmL" if side < 0 else "ArmR"
		arm.position = Vector3(side * 0.3, 1.47, 0)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.13, 0.62, 0.15)
		mi.mesh = bm
		mi.material_override = hoodie
		mi.position = Vector3(0, -0.3, 0)
		arm.add_child(mi)
		var hand := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.1, 0.12, 0.1)
		hand.mesh = hm
		hand.material_override = skin
		hand.position = Vector3(0, -0.66, 0)
		arm.add_child(hand)
		root.add_child(arm)
	var lb := Label3D.new()
	lb.text = "Robson"
	lb.font_size = 48
	lb.pixel_size = 0.006
	lb.outline_size = 10
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.position = Vector3(0, 2.3, 0)
	lb.no_depth_test = false
	lb.visibility_range_end = 120.0
	root.add_child(lb)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.9
	cs.shape = cap
	cs.position = Vector3(0, 0.95, 0)
	body.add_child(cs)
	root.add_child(body)
	return root
