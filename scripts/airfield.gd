extends RefCounted
## The three airfields of the map (FIELDS). Stoke (tiles 7_-7, 6_-7, 6_-6) and Farthing Corner (4_6, 5_6) are small grass strips:
## SHEDS on the mapped hangars, a hut, sign, gate, windsock and fuel trailer (YARDS). Their mown bands are in the land cover map.
##
## Rochester Airport on tile -2_4 (and the far end of its runway on -2_3): hangars, tower and club buildings on the mapped
## outlines, fence and gate, fuel point, windsock, runway boards and lights. Models: tools/blender/air_buildings.py. The looks
## and the names on the signs are ours. The ground itself (runways, taxiways, apron) is made elsewhere; if its lines move,
## RUNWAY and STANDS here are the two things to move with it.
##
## Joined up through landmark_sets.gd: SKIP (the plain mapped blocks these replace) and factories(key). Runs on a worker.

const Layers = preload("res://scripts/layers.gd")

## First point of each mapped outline replaced (LandmarkSets.skipped).
const SKIP: Array[Vector2] = [
	Vector2(-1833.9, 4686.6), Vector2(-1805.3, 4801.6), Vector2(-1622.8, 4601.6),        # hangars 1, 2, 3
	Vector2(-1803.6, 4668.3), Vector2(-1819.2, 4675.1), Vector2(-1841.6, 4665.8), Vector2(-1704.3, 4646.4),   # tower, club, school, cafe
	Vector2(7222.5, -6181.2), Vector2(7178.1, -6163.1), Vector2(7150.3, -6144.9), Vector2(7086.1, -6100.1), Vector2(7094.8, -6105.4), Vector2(7288.8, -6230.4),   # Stoke
	Vector2(4677.0, 6250.2), Vector2(4708.9, 6233.7), Vector2(4674.3, 6238.4),      # Farthing Corner (and the block behind its first hangar)
]

## model -> [middle x, z (AT in the Blender script), where its floor is measured x, z]
const BUILDINGS := {
	"hangar_a": [-1821.8, 4734.05, -1802.0, 4735.0], "hangar_b": [-1791.85, 4822.4, -1791.4, 4799.0], "hangar_c": [-1613.4, 4613.5, -1626.5, 4612.0],
	"tower": [-1795.0, 4675.0, -1797.0, 4667.0], "club": [-1811.4, 4677.45, -1811.4, 4674.0], "school": [-1832.0, 4668.6, -1832.0, 4664.5],
	"cafe": [-1727.0, 4654.0, -1727.0, 4644.0],
}
## The hangars of the two strips, as BUILDINGS.
const SHEDS := {
	"stoke_a": [7205.75, -6175.73, 7208.2, -6172.3], "stoke_b": [7173.3, -6153.98, 7176.1, -6150.1], "stoke_c": [7138.55, -6131.65, 7140.9, -6128.4],
	"stoke_d": [7066.25, -6078.45, 7068.9, -6075.3], "stoke_e": [7106.1, -6109.15, 7108.4, -6106.2],
	"farthing_a": [4663.45, 6262.25, 4677.6, 6261.5], "farthing_b": [4716.6, 6240.45, 4716.7, 6247.3],
}
const NEAR := 190.0
const MID := 650.0
const FAR := 2600.0

## The runway the lights and boards stand along: the two ends of its middle line, and its width.
const RUNWAY := [Vector2(-1890.0, 4560.0), Vector2(-1583.0, 3722.0), 30.0]
## Every field: its strip (as RUNWAY), the boards at the two ends (who lands there reads them), on which side of the strip they
## stand, the tiles, the ways kept free for taxiing. start: the tiles are loaded round it; arrive: he stands there, looking that way.
const FIELDS := {
	"rochester": {"name": "Rochester Airport", "under": "Three hangars, a tower and a long strip", "strip": RUNWAY, "boards": ["board_02", "board_20"], "side": 1.0, "tiles": ["-2_4", "-2_3"],
		"start": Vector2(-1795.0, 4628.0), "arrive": Vector2(-1793.0, 4630.5), "look": 0.0,
		"taxi": [[Vector2(-1791.7, 4606.0), Vector2(-1819.0, 4528.0), Vector2(-1813.0, 4480.0), Vector2(-1758.0, 4350.0), Vector2(-1794.0, 4262.0)], [Vector2(-1735.0, 4604.0), Vector2(-1707.0, 4569.0), Vector2(-1688.0, 4540.0), Vector2(-1700.0, 4495.0), Vector2(-1758.0, 4350.0)]]},
	"stoke": {"name": "Stoke Airfield", "under": "A grass strip by the marsh", "strip": [Vector2(7273.0, -6205.8), Vector2(6900.6, -5919.1), 16.0], "boards": ["board_24", "board_06"], "side": -1.0, "tiles": ["7_-7", "6_-7", "6_-6"],
		"start": Vector2(7247.0, -6158.0), "arrive": Vector2(7252.9, -6152.5), "look": 1.75,
		"taxi": [[Vector2(7209.9, -6140.2), Vector2(7254.3, -6174.4), Vector2(7257.1, -6193.6)]]},
	"farthing": {"name": "Farthing Corner Airfield", "under": "A grass strip in the Downs, by the M2", "strip": [Vector2(4719.0, 6473.0), Vector2(5163.0, 6165.0), 18.0], "boards": ["board_06", "board_24"], "side": -1.0, "tiles": ["4_6", "5_6"],
		"start": Vector2(4752.0, 6258.0), "arrive": Vector2(4757.5, 6259.5), "look": PI,
		"taxi": [[Vector2(4786.0, 6279.5), Vector2(4752.0, 6279.5), Vector2(4742.0, 6300.0), Vector2(4736.0, 6350.0), Vector2(4732.0, 6430.0), Vector2(4727.0, 6466.0)]]},
}
## The small things of the two strips: [model, x, z, turn, solid box, height of its bottom, seen to].
const YARDS := {
	"stoke": [["hut", 7294.3, -6231.3, 0.514, Vector3(8.0, 3.0, 4.0), 0.0, 700.0], ["bowser", 7212.9, -6133.0, 0.66, Vector3(3.8, 1.6, 1.5), 0.0, 400.0],
		["sign_stoke", 7292.6, -6243.0, 0.475, Vector3(4.0, 1.8, 0.2), 0.0, 400.0], ["gate", 7301.0, -6241.0, 0.475, Vector3.ZERO, 0.0, 320.0], ["windsock", 7181.6, -6111.4, 0.0, Vector3(0.3, 6.0, 0.3), 0.0, 900.0]],
	"farthing": [["hut", 4738.5, 6256.0, 0.3, Vector3(8.0, 3.0, 4.0), 0.0, 700.0], ["bowser", 4730.0, 6265.5, 1.2, Vector3(3.8, 1.6, 1.5), 0.0, 400.0],
		["sign_farthing", 4806.0, 6252.0, 1.45, Vector3(6.0, 1.8, 0.2), 0.0, 400.0], ["gate", 4803.0, 6243.6, 1.5708, Vector3.ZERO, 0.0, 320.0], ["windsock", 4757.0, 6421.5, 0.0, Vector3(0.3, 6.0, 0.3), 0.0, 900.0]],
}
const FENCE := [[-1866.5, 4633.6, -1812.0, 4637.6], [-1809.0, 4636.6, -1793.6, 4637.6], [-1793.6, 4637.6, -1793.6, 4640.4], [-1793.9, 4649.2, -1794.6, 4668.0]]
const GATE := [-1793.7, 4644.8, 1.5708]                 # across the way in from the car park
const FLOODS := [[-1812.0, 4633.5], [-1757.0, 4642.0], [-1640.0, 4597.0]]

## Where the aircraft live: id, type, colours, letters, x, z, heading (0 = nose south, +Z).
const STANDS := [
	["trainer_1", "dunlin", "estuary", "KT-17", -1800.0, 4618.0, 3.0],
	["trainer_2", "dunlin", "marsh", "KT-23", -1786.0, 4618.6, 3.0],
	["tourer_1", "whimbrel", "harbour", "KT-41", -1771.0, 4619.0, 3.0],
	["heli_1", "turnstone", "sunrise", "KT-58", -1748.0, 4616.0, 2.6],
	["tourer_2", "whimbrel", "marsh", "KT-46", -1614.0, 4613.4, -1.68],        # in hangar 3, nose to the open doors
	["heli_2", "turnstone", "estuary", "KT-62", -1728.0, 4616.0, 3.4],
	["stoke_1", "dunlin", "sunrise", "KT-71", 7255.9, -6162.4, -2.485],
	["stoke_2", "whimbrel", "estuary", "KT-74", 7242.5, -6152.0, -2.485],
	["stoke_3", "turnstone", "marsh", "KT-77", 7227.4, -6140.4, -2.3],
	["farthing_1", "dunlin", "harbour", "KT-82", 4750.0, 6267.0, 0.05],
	["farthing_2", "whimbrel", "sunrise", "KT-85", 4766.0, 6267.0, -0.04],
	["farthing_3", "turnstone", "harbour", "KT-88", 4784.0, 6266.0, 0.3],
]

## Lit things share these: air.gd sets their strength each time the light changes.
static var _mats := {}
static var _mx := Mutex.new()        # _mats is filled by the model worker and read by the main thread
static var _scenes := {}


static func on_runway(t: float, off: float, strip: Array = RUNWAY) -> Vector2:
	var a: Vector2 = strip[0]
	var b: Vector2 = strip[1]
	var d := (b - a).normalized()
	return a.lerp(b, t) + Vector2(-d.y, d.x) * off


static func runway_yaw(strip: Array = RUNWAY) -> float:
	var d: Vector2 = (strip[1] as Vector2) - (strip[0] as Vector2)
	return atan2(d.x, d.y)


static func set_night(n: float) -> void:
	_mx.lock()
	for k in _mats:
		var e: float = {"lamp_white": 5.0, "lamp_red": 5.0, "lamp_green": 5.0, "lamp_beacon": 4.0, "window": 0.5, "glow": 5.0}.get(k, 0.0)
		if e > 0.0 and _mats[k] is StandardMaterial3D: (_mats[k] as StandardMaterial3D).emission_energy_multiplier = e * n
	_mx.unlock()


static func _mat(key: String) -> Material:
	if _mats.has(key): return _mats[key]
	var same := {"clad_a": "ch_clad_lt", "clad_b": "ch_shed_blue", "brick": "ch_brick_red", "render": "ch_render", "conc": "ch_conc", "timber": "ch_timber"}
	var m: Material = null
	if same.has(key):
		m = LmChatham._m(same[key]).duplicate()
	else:
		var s := StandardMaterial3D.new()
		s.roughness = 0.8
		match key:
			"roofsheet":
				s = LmChatham._m("ch_sheet_lt").duplicate()
				s.albedo_color = s.albedo_color.darkened(0.25)
			"rooflight":
				s.albedo_color = Color("#cfd8d8")
				s.roughness = 0.35
			"felt": s.albedo_color = Color("#4a4d50")
			"metal":
				s.albedo_color = Color("#a9adb2")
				s.metallic = 0.6
				s.roughness = 0.45
			"window":
				s.albedo_color = Color("#1d262e")
				s.roughness = 0.12
				s.metallic_specular = 0.7
				s.emission_enabled = true
				s.emission = Color(1.0, 0.78, 0.48)
				s.emission_energy_multiplier = 0.0
			"glass":
				s.albedo_color = Color(0.45, 0.58, 0.62, 0.28)
				s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				s.roughness = 0.06
			"sock": s.albedo_color = Color("#e8641e")
			"board_y": s.albedo_color = Color("#f0c020")
			"board_k": s.albedo_color = Color("#17181a")
			"wire":
				# chain link: drawn once as a small picture of crossed wires
				s.albedo_texture = _wire()
				s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				s.uv1_triplanar = true
				s.uv1_scale = Vector3.ONE * 2.2
			"lamp_white", "lamp_red", "lamp_green", "lamp_beacon":
				var c: Color = {"lamp_white": Color(1.0, 0.94, 0.82), "lamp_red": Color(1.0, 0.12, 0.06), "lamp_green": Color(0.1, 1.0, 0.35), "lamp_beacon": Color(1.0, 0.15, 0.06)}[key]
				s.albedo_color = c.darkened(0.25)
				s.emission_enabled = true
				s.emission = c
				s.emission_energy_multiplier = 0.0
			_:
				s.albedo_color = Color.html(key) if key.begins_with("#") else Color(0.6, 0.6, 0.6)
		m = s
	if m is BaseMaterial3D: (m as BaseMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	_mx.lock()
	_mats[key] = m
	_mx.unlock()
	return m


static func _wire() -> Texture2D:
	var n := 64
	var img := Image.create(n, n, true, Image.FORMAT_RGBA8)
	for y in n:
		for x in n:
			var a := absf(fposmod(float(x + y), 16.0) - 8.0)
			var b := absf(fposmod(float(x - y), 16.0) - 8.0)
			img.set_pixel(x, y, Color(0.42, 0.45, 0.47, 1.0 if minf(a, b) < 1.0 else 0.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _scene(name: String) -> PackedScene:
	if not _scenes.has(name):
		var p := "res://assets/models/ap_%s.glb" % name
		_scenes[name] = load(p) if ResourceLoader.exists(p) else null
	return _scenes[name]


static func _dressed(name: String) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var ps := _scene(name)
	if ps == null: return out
	var inst := ps.instantiate()
	for mi: MeshInstance3D in inst.find_children("*", "MeshInstance3D", true, false):
		var c := MeshInstance3D.new()
		c.name = mi.name
		c.mesh = mi.mesh
		c.transform = mi.transform
		for s in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(s)
			c.set_surface_override_material(s, _mat(src.resource_name if src else ""))
		out.append(c)
	inst.free()
	return out


static func factories(key: String) -> Array:
	var out := []
	if key == "-2_4":
		for b in BUILDINGS: out.append(_building.bind(b))
	for b in SHEDS:
		if _mine(key, SHEDS[b][0], SHEDS[b][1]): out.append(_building.bind(b))
	for f in FIELDS:
		if key in FIELDS[f].tiles: out.append(_furniture.bind(key, f))
	return out


static func floor_of(b: String) -> float:
	var r: Array = BUILDINGS[b] if BUILDINGS.has(b) else SHEDS[b]
	if b == "hangar_c":
		# it stands open: its floor has to be over the ground everywhere inside (the ground is not cut away for it)
		var top := -INF
		for i in 9:
			for k in 9:
				top = maxf(top, Terrain.ground(lerpf(-1625.2, -1601.7, i / 8.0), lerpf(4601.6, 4625.4, k / 8.0)))
		return top + 0.02
	return Terrain.ground(r[2], r[3]) + 0.04


static func _building(b: String) -> Node3D:
	var r: Array = BUILDINGS[b] if BUILDINGS.has(b) else SHEDS[b]
	var at := Vector3(r[0], floor_of(b), r[1])
	var root := Node3D.new()
	root.name = "Airport " + b
	var box := AABB()
	var three := [_dressed(b), _dressed(b + "_lod1"), _dressed(b + "_lod2")]
	for k in 3:
		for mi in three[k]:
			box = mi.mesh.get_aabb() if box.size == Vector3.ZERO else box.merge(mi.mesh.get_aabb())
	var half := maxf(box.size.x, box.size.z) * 0.5
	for k in 3:
		for mi in three[k]:
			mi.position = at
			mi.custom_aabb = box.grow(0.5)
			mi.visibility_range_begin = [0.0, NEAR + half, MID + half][k]
			mi.visibility_range_end = [NEAR + half, MID + half, FAR][k]
			root.add_child(mi)
	# solid: the far version's own faces, walls and roof (one may land on them); hangar 3 is open and has a floor
	if not three[2].is_empty():
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		body.position = at
		var cs := CollisionShape3D.new()
		var sh := (three[2][0] as MeshInstance3D).mesh.create_trimesh_shape()
		sh.backface_collision = true
		cs.shape = sh
		body.add_child(cs)
		if b == "hangar_c":
			# floor and the ramp up to it, in the hangar's own directions
			var u := Vector2(-1622.8, 4601.6).direction_to(Vector2(-1601.7, 4603.9))
			var turn := Basis(Vector3.UP, -atan2(u.y, u.x))
			for pts in [[[-10.65, 0.05], [10.6, 0.05], [10.6, -2.0], [-10.65, -2.0]], [[-16.6, -0.85], [-10.6, 0.05], [-10.6, -2.0], [-16.6, -2.0]]]:
				var hull := PackedVector3Array()
				for p in pts:
					for side in [-10.5, 10.5]: hull.append(turn * Vector3(p[0], p[1], side))
				var f := CollisionShape3D.new()
				var cv := ConvexPolygonShape3D.new()
				cv.points = hull
				f.shape = cv
				body.add_child(f)
		root.add_child(body)
	return root


static func _mine(key: String, x: float, z: float) -> bool:
	return "%d_%d" % [floori(x / 1000.0), floori(z / 1000.0)] == key


static func _put(root: Node3D, name: String, x: float, z: float, yaw: float, far: float, solid := Vector3.ZERO, at_y := 0.0) -> Array[MeshInstance3D]:
	var xf := Transform3D(Basis(Vector3.UP, yaw), Vector3(x, Terrain.ground(x, z), z))
	var ms := _dressed(name)
	for mi in ms:
		mi.transform = xf * mi.transform
		mi.visibility_range_end = far
		root.add_child(mi)
	if solid != Vector3.ZERO:
		var body := StaticBody3D.new()
		body.collision_layer = Layers.WORLD
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = solid
		cs.shape = bs
		cs.position = Vector3(0, solid.y * 0.5 + at_y, 0)
		body.transform = xf
		body.add_child(cs)
		root.add_child(body)
	return ms


## Many of one thing in one go.
static func _many(root: Node3D, name: String, xfs: Array[Transform3D], far: float) -> void:
	if xfs.is_empty(): return
	for mi in _dressed(name):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mi.mesh.duplicate()
		for s in mm.mesh.get_surface_count(): (mm.mesh as ArrayMesh).surface_set_material(s, mi.get_surface_override_material(s))
		mm.instance_count = xfs.size()
		var mid := Vector3.ZERO
		for x in xfs: mid += x.origin / xfs.size()
		for i in xfs.size(): mm.set_instance_transform(i, Transform3D(xfs[i].basis, xfs[i].origin - mid))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = name
		mmi.multimesh = mm
		mmi.position = mid
		mmi.visibility_range_end = far
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
		mi.free()


## The lights as they are seen at night from far off (shaders/airfield_light.gdshader).
static func _glows(root: Node3D, at: Array, up: float) -> void:
	if at.is_empty(): return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var q := QuadMesh.new()
	if not _mats.has("glow"):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/airfield_light.gdshader")
		_mx.lock()
		_mats["glow"] = m
		_mx.unlock()
	q.material = _mats["glow"]
	mm.mesh = q
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(), (at[i][0] as Vector3) + Vector3.UP * up))
		mm.set_instance_color(i, at[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.name = "Glows"
	mi.multimesh = mm
	mi.extra_cull_margin = 10.0
	mi.visibility_range_end = 5000.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _stand(p: Vector2, yaw := 0.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, Terrain.ground(p.x, p.y), p.y))


static func _furniture(key: String, field := "rochester") -> Node3D:
	var root := Node3D.new()
	root.name = "Airfield " + key
	var fd: Dictionary = FIELDS[field]
	var strip: Array = fd.strip
	var a: Vector2 = strip[0]
	var b: Vector2 = strip[1]
	var w: float = strip[2]
	var n := int(a.distance_to(b) / 60.0)
	var edge: Array[Transform3D] = []
	for i in n + 1:
		for s in [-1.0, 1.0]:
			var p := on_runway(float(i) / n, s * (w * 0.5 + 1.0), strip)
			if _mine(key, p.x, p.y): edge.append(_stand(p))
	# by day: white ridge tiles between the lights, and three close together at each corner
	var tiles: Array[Transform3D] = []
	var L0 := a.distance_to(b)
	var along := [0.6, 4.6, 8.6, L0 - 0.6, L0 - 4.6, L0 - 8.6]
	for i in n: along.append(L0 * (i + 0.5) / n)
	for d in along:
		for s in [-1.0, 1.0]:
			var p := on_runway(d / L0, s * (w * 0.5 + 0.4), strip)
			if _mine(key, p.x, p.y): tiles.append(_stand(p, runway_yaw(strip)))
	_many(root, "marker", tiles, 1400.0)
	_many(root, "light_edge", edge, 700.0)
	var glow := []
	for x in edge: glow.append([x.origin, Color(1.0, 0.93, 0.8)])
	for e in 2:                                   # each end: green for who comes in, red for who runs out of runway
		var green: Array[Transform3D] = []
		var red: Array[Transform3D] = []
		var L := a.distance_to(b)
		for i in 6:
			var off := -w * 0.5 + w * (i + 0.5) / 6.0
			var pg := on_runway((-2.0 / L) if e == 0 else (1.0 + 2.0 / L), off, strip)
			var pr := on_runway((-3.2 / L) if e == 0 else (1.0 + 3.2 / L), off, strip)
			if _mine(key, pg.x, pg.y):
				green.append(_stand(pg))
				red.append(_stand(pr))
		_many(root, "light_start", green, 700.0)
		_many(root, "light_end", red, 700.0)
		for x in green: glow.append([x.origin, Color(0.15, 1.0, 0.4)])
		for x in red: glow.append([x.origin, Color(1.0, 0.12, 0.06)])
		var q := on_runway(0.0 if e == 0 else 1.0, (w * 0.5 + 5.0) * float(fd.side), strip)
		if _mine(key, q.x, q.y):
			_put(root, fd.boards[e], q.x, q.y, runway_yaw(strip), 500.0, Vector3(2.0, 1.1, 0.2))
	_glows(root, glow, 0.36)
	if field != "rochester":
		for y in YARDS[field]:
			if not _mine(key, y[1], y[2]): continue
			var ms := _put(root, y[0], y[1], y[2], y[3], y[6], y[4], y[5])
			if y[0] == "gate": _open_gate(ms)
			for mi in ms:
				if String(mi.name) == "sock": mi.add_to_group("airfield_sock")
		return root
	if key != "-2_4": return root
	var t := on_runway(0.03, -(w * 0.5 + 9.0))
	_put(root, "board_A", t.x, t.y, runway_yaw() + 0.6, 400.0, Vector3(1.3, 1.1, 0.2))
	# windsock, fuel, floodlights
	var ws := on_runway(0.10, -(w * 0.5 + 22.0))
	for mi in _put(root, "windsock", ws.x, ws.y, 0.0, 900.0, Vector3(0.3, 6.0, 0.3)):
		if String(mi.name) == "sock":
			mi.add_to_group("airfield_sock")
	_put(root, "fuel", -1846.0, 4622.0, 0.05, 700.0, Vector3(9.0, 2.6, 2.8), 0.0)
	for f in FLOODS: _put(root, "flood", f[0], f[1], PI, 900.0, Vector3(0.3, 8.0, 0.3))
	# fence and gate
	var posts: Array[Transform3D] = []
	var fence := StaticBody3D.new()
	fence.collision_layer = Layers.WORLD
	for f in FENCE:
		var p0 := Vector2(f[0], f[1])
		var p1 := Vector2(f[2], f[3])
		var m := maxi(1, roundi(p0.distance_to(p1) / 3.0))
		var yaw := -atan2(p1.y - p0.y, p1.x - p0.x)
		for i in m:
			var c := p0.lerp(p1, (i + 0.5) / m)
			var x := _stand(c, yaw)
			posts.append(Transform3D(x.basis * Basis.from_scale(Vector3(p0.distance_to(p1) / m / 3.0, 1.0, 1.0)), x.origin))
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(p0.distance_to(p1) / m, 2.4, 0.1)
			cs.shape = bs
			cs.transform = Transform3D(x.basis, x.origin + Vector3.UP * 1.1)
			fence.add_child(cs)
	root.add_child(fence)
	_many(root, "fence", posts, 320.0)
	# the gate stands open: each half swung in
	_open_gate(_put(root, "gate", GATE[0], GATE[1], GATE[2], 320.0))
	return root


static func _open_gate(ms: Array[MeshInstance3D]) -> void:
	for mi in ms:
		if String(mi.name) == "gate_l": mi.basis = mi.basis * Basis(Vector3.UP, 1.45)
		elif String(mi.name) == "gate_r": mi.basis = mi.basis * Basis(Vector3.UP, -1.45)


## Lamp places for the pool of street lamp lights (as LandmarkSets.lamp_heads): the floodlights of the apron.
static func lamp_heads(key: String) -> Array:
	var out := []
	if key == "-2_4":
		for f in FLOODS: out.append([Vector3(f[0], Terrain.ground(f[0], f[1]) + 8.6, f[1] - 6.0), Vector2(1, 0), 0.4, 0.3, 32.0, 1.6])
		var y := floor_of("hangar_c") + 4.6
		for x in [-1618.0, -1609.0]: out.append([Vector3(x, y, 4613.0), Vector2(0, 1), 0.3, 0.1, 17.0, 0.9])      # inside hangar 3
	return out
