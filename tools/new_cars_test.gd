extends SceneTree
## Headless test for the 2.1 cars and the looks of the mods (scripts/car_model.gd, data/cars/*.tres):
##   godot --headless --path . --fixed-fps 120 --script res://tools/new_cars_test.gd
## Every style's modelled body (_test_modelled): made from the .glb files that are there now, dressed, damaged and
## repaired, with fewer triangles far off and fewer draw calls than the lofted body near, middling and far.
## Every style in CarModel.STYLES_2_1: the lofted body builds, has its doors, seats and a collision box, a parked
## mesh and dented meshes; its data/cars/<style>.tres is a VehicleSpec with an invented name, a price and the
## same engine numbers as the style; and its Car (scripts/car.gd) passes the same drive as
## tools/vehicle_spec_test.gd (0-60, 30-70, speed after 100 s, stop from 60, steady corner, turning circles),
## compared with BASELINE below within 2%, plus sanity limits that do not depend on the baseline.
## Then the mod looks: camber stays put on spinning, steered wheels; the arch gap follows the ride height;
## the fitted parts appear and go; flame, sparks and purge switch on and off; a plain body and wheel carry
## none of it (traffic pays nothing); and the 2.0.0 two-door styles' doors are where they were.
##   -- --record          print a new BASELINE table instead of comparing
##   -- --only=mini,tuner  drive only those styles
##   -- --no-drive        skip the drive (model and looks checks only)
##   -- --bodies          only the bodies (a few seconds)
## Prints "TEST new_cars PASS/FAIL (n failed)".

const Spec = preload("res://scripts/vehicle_spec.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const Entry = preload("res://scripts/car_entry.gd")

const TOLERANCE := 0.02
const MPH := 0.44704

## Recorded 23 Dec 2026 with the specs in data/cars, 120 physics ticks a second (same columns as
## tools/vehicle_spec_test.gd, so these rows can be pasted into its BASELINE).
const BASELINE := {
	"saloon": {"t60": 11.5196, "t30_70": 12.1877, "vmax": 44.2165, "brake60": 17.4863, "lat_g": 0.8909, "circle_fwd": 11.3350, "circle_rev": 28.5755, "roll": 3.8718, "rest_y": -0.0330},
	"city": {"t60": 14.0841, "t30_70": 16.3056, "vmax": 40.9993, "brake60": 15.1821, "lat_g": 0.9431, "circle_fwd": 9.9265, "circle_rev": 28.4299, "roll": 3.5921, "rest_y": -0.0290},
	"mini": {"t60": 11.9004, "t30_70": 14.1135, "vmax": 38.7925, "brake60": 12.4536, "lat_g": 1.0072, "circle_fwd": 9.2570, "circle_rev": 28.2852, "roll": 3.7222, "rest_y": -0.0234},
	"smallvan": {"t60": 16.1366, "t30_70": 19.1696, "vmax": 40.8914, "brake60": 19.8228, "lat_g": 0.9112, "circle_fwd": 11.3435, "circle_rev": 18.2106, "roll": 2.7052, "rest_y": -0.0307},
	"hothatch": {"t60": 6.6251, "t30_70": 5.7511, "vmax": 62.2616, "brake60": 18.1377, "lat_g": 1.0527, "circle_fwd": 11.0726, "circle_rev": 27.6250, "roll": 3.0545, "rest_y": -0.0273},
	"pickup": {"t60": 14.3132, "t30_70": 16.5349, "vmax": 42.1418, "brake60": 23.4949, "lat_g": 0.8677, "circle_fwd": 12.9939, "circle_rev": 12.9056, "roll": 2.6799, "rest_y": -0.0334},
	"coupe": {"t60": 6.3528, "t30_70": 5.8896, "vmax": 65.7876, "brake60": 20.2363, "lat_g": 1.0913, "circle_fwd": 11.8298, "circle_rev": 11.7532, "roll": 3.0794, "rest_y": -0.0284},
	"tuner": {"t60": 5.4645, "t30_70": 5.0060, "vmax": 68.6263, "brake60": 20.7012, "lat_g": 1.1525, "circle_fwd": 11.6013, "circle_rev": 11.5278, "roll": 3.3039, "rest_y": -0.0273},
	"executive": {"t60": 6.4944, "t30_70": 5.8082, "vmax": 64.9995, "brake60": 22.8496, "lat_g": 1.0540, "circle_fwd": 12.3326, "circle_rev": 12.2419, "roll": 2.9638, "rest_y": -0.0209},
	"police": {"t60": 9.3667, "t30_70": 9.4823, "vmax": 54.5500, "brake60": 20.6709, "lat_g": 0.9758, "circle_fwd": 11.3932, "circle_rev": 11.3141, "roll": 3.0027, "rest_y": -0.0894},
}
const KEYS := ["t60", "t30_70", "vmax", "brake60", "lat_g", "circle_fwd", "circle_rev"]
const ABS_KEYS := {"roll": 0.15, "rest_y": 0.004}
## Limits every car must be inside whatever the baseline says: [lowest, highest].
## (The reverse circle is wide for light cars: they reach the speed where car.gd narrows the reverse lock,
## as the 2.0.0 hatch and supermini do. Light cars also stop short: car.gd's wheel brakes are not scaled by mass.)
const SANE := {"t60": [4.0, 18.0], "brake60": [12.0, 28.0], "lat_g": [0.7, 1.4], "roll": [0.5, 5.0],
	"circle_fwd": [8.5, 14.0], "circle_rev": [8.5, 30.0]}
## Words that must not appear in any car's name (real makes and models).
const REAL_NAMES := ["civic", "fiesta", "golf", "mini", "ford", "honda", "nissan", "toyota", "mazda", "subaru",
	"skyline", "silvia", "supra", "hilux", "transit", "cortina", "escort", "astra", "corsa", "polo", "clio", "micra",
	"berlingo", "kangoo", "ranger", "navara", "peugeot", "renault", "vauxhall", "volkswagen", "austin", "morris",
	"rover", "capri", "sierra", "courier", "drover", "bmw", "audi", "fiat", "citroen", "mitsubishi", "suzuki"]

var failed := 0
var checks := 0
var results := {}
var pending := 0
var dt := 1.0 / 120.0


func _initialize() -> void:
	dt = 1.0 / float(Engine.physics_ticks_per_second)
	_watchdog()
	_run.call_deferred()


func _watchdog() -> void:
	await create_timer(900.0, true, true, true).timeout
	print("TEST new_cars FAIL (timed out)")
	quit(2)


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("  FAIL ", what)


func _arg(key: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.substr(key.length() + 1)
	return ""


func _run() -> void:
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	root.add_child(ground)
	var styles: Array = CarModel.STYLES_2_1.duplicate()
	_check(styles.size() == 9, "nine 2.1 styles (%d)" % styles.size())
	CarModel.force_loft = true
	for style in styles:
		_test_model(String(style))
		_test_spec(String(style))
	CarModel.force_loft = false
	CarModel._parked.clear()
	_test_modelled()
	if "--bodies" in OS.get_cmdline_user_args():
		print("TEST new_cars %s (%d failed of %d checks, bodies only)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
		quit(1 if failed > 0 else 0)
		return
	_test_names()
	_test_sizes()
	_test_old_doors()
	_test_traffic_cost()
	_test_points()
	await _test_fx()
	await _test_camber_and_stance()
	await _test_car_hooks()
	await _test_slammed()
	if not ("--no-drive" in OS.get_cmdline_user_args()):
		var only := _arg("--only")
		if only != "":
			styles = Array(only.split(","))
		pending = styles.size()
		var lane := 0
		for style in styles:
			_measure(String(style), lane)
			lane += 1
		while pending > 0:
			await physics_frame
		if "--record" in OS.get_cmdline_user_args():
			print("const BASELINE := {")
			for style in styles:
				var r: Dictionary = results[style]
				var parts := PackedStringArray()
				for k in KEYS + ABS_KEYS.keys():
					parts.append("\"%s\": %.4f" % [k, float(r[k])])
				print("\t\"%s\": {%s}," % [style, ", ".join(parts)])
			print("}")
		for style in styles:
			_judge(String(style))
	print("TEST new_cars %s (%d failed of %d checks)" % ["PASS" if failed == 0 else "FAIL", failed, checks])
	quit(1 if failed > 0 else 0)


# ---------- the body ----------

func _count(n: Node, cls: String) -> int:
	var c := 1 if n.is_class(cls) else 0
	for ch in n.get_children():
		c += _count(ch, cls)
	return c


func _test_model(style: String) -> void:
	_check(CarModel.STYLES.has(style) and CarModel.has_style(style), "%s: is a drivable style" % style)
	if not CarModel.STYLES.has(style):
		return
	var st: Dictionary = CarModel.STYLES[style]
	var hw := float(st.hw)
	var half := float(st.len) * 0.5
	var parts: Dictionary = CarModel.body(Color(0.4, 0.5, 0.6), 1.0, true, style)
	var body: Node3D = parts.root
	root.add_child(body)
	_check(_tris((parts.shell_mi as MeshInstance3D).mesh) > 300, "%s: shell lofted" % style)
	_check(_tris((parts.glass_mi as MeshInstance3D).mesh) > 100 and _tris((parts.roof_mi as MeshInstance3D).mesh) > 50, "%s: glass and roof lofted" % style)
	var ab := (parts.shell_mi as MeshInstance3D).mesh.get_aabb()
	_check(absf(ab.size.z - float(st.len)) < 0.15 and absf(ab.size.x - hw * 2.0) < 0.05, "%s: shell is %.2f x %.2f m (style says %.2f x %.2f)" % [style, ab.size.z, ab.size.x, float(st.len), hw * 2.0])
	_check(ab.position.y > 0.1 and ab.end.y < CarModel.roof_top(style), "%s: shell between the sills and the roof" % style)
	_check((parts.lamps as PackedVector3Array).size() == 2 and (parts.head_mis as Array).size() == 2 and (parts.tail_mis as Array).size() == 2, "%s: two head lamps and two tail lamps" % style)
	for lp in (parts.lamps as PackedVector3Array):
		_check(lp.z > float(st.wz) and lp.z < half + 0.1 and absf(lp.x) < hw, "%s: head lamp on the nose" % style)
	for tm in parts.tail_mis:
		var tp: Vector3 = (tm as Node3D).position
		_check(tp.z < -CarModel.rear_axle(st) and tp.z > -half - 0.1 and absf(tp.x) < hw, "%s: tail lamp on the tail" % style)
	# doors
	var want := 2 if int(st.get("doors", 4)) == 2 else 4
	var cd: Node = parts.get("doors")
	_check(cd != null and cd is CarDoors, "%s: has a CarDoors node" % style)
	if cd != null:
		var sides: PackedStringArray = cd.sides()
		_check(sides.size() == want and cd.has_door("driver") and cd.has_door("passenger"), "%s: %d doors with driver and passenger (%s)" % [style, want, sides])
		var specs: Array = CarModel.doors_of(style)
		for i in specs.size():
			var d: Dictionary = specs[i]
			var dlen := float(d.z1) - float(d.z0)
			_check(dlen > 0.6 and dlen <= (1.44 if style == "executive" else 1.41), "%s %s: door %.2f m long" % [style, d.name, dlen])
			_check(float(d.z1) < float(st.wz) - float(st.wr) + 0.2 and float(d.z0) > -CarModel.rear_axle(st) - 0.1, "%s %s: door between the axles" % [style, d.name])
			var seat := CarModel.seat_point(style, float(d.lr), 1.0, bool(d.rear))
			_check(float(d.z0) + 0.05 < seat.z and seat.z < float(d.z1), "%s %s: seat's hips in the doorway" % [style, d.name])
			_check(absf(seat.x) < hw - 0.1 and seat.y > 0.35 and seat.y < CarModel.roof_top(style) - 0.6, "%s %s: seat inside the body (%.2f, %.2f)" % [style, d.name, seat.x, seat.y])
			_check((parts.door_mis[i] as MeshInstance3D).mesh.get_surface_count() == 2, "%s %s: panel and window" % [style, d.name])
	# seats as car_entry uses them, and its collision box for a parked or traffic car
	var es: Vector3 = Entry.seat_local(style)
	_check(es.distance_to(CarModel.seat_point(style, -1.0)) < 0.001, "%s: car_entry's seat is the model's driver's seat" % style)
	var eye_y := CarModel.roof_top(style) - 0.12
	_check(eye_y - es.y > 0.6 and eye_y - es.y < 0.8, "%s: driver's eyes %.2f m above the hips" % [style, eye_y - es.y])
	var bs: BoxShape3D = Entry._box_shape(style)
	_check(bs != null and absf(bs.size.x - hw * 2.0) < 0.001 and absf(bs.size.z - float(st.len)) < 0.001 and bs.size.y > 0.9, "%s: car_entry collision box %s" % [style, bs.size if bs else Vector3.ZERO])
	# parked and dented
	var pk := CarModel.parked_mesh(style)
	_check(pk.get_surface_count() == 8 and _tris(pk) < 2500, "%s: parked mesh, 8 surfaces, %d triangles" % [style, _tris(pk)])
	var clean: Mesh = (parts.shell_mi as MeshInstance3D).mesh
	_check(CarModel.set_damage(parts, 80.0) == 3 and (parts.shell_mi as MeshInstance3D).mesh != clean, "%s: dents with damage" % style)
	_check(CarModel.set_damage(parts, 0.0) == 0 and (parts.shell_mi as MeshInstance3D).mesh == clean, "%s: clean again" % style)
	_check(_count(body, "GPUParticles3D") == 0, "%s: a plain body has no particle emitters" % style)
	_check((parts.pipe_mis as Array).size() == int(st.get("pipes", 1)), "%s: %d tailpipe(s)" % [style, int(st.get("pipes", 1))])
	body.queue_free()


## Triangles and draw calls (surfaces) of what a node shows at one distance from the camera.
func _seen(n: Node, dist: float) -> Vector2i:
	var out := Vector2i.ZERO
	var mi := n as MeshInstance3D
	if mi != null and mi.mesh != null and mi.visible and dist >= mi.visibility_range_begin and (mi.visibility_range_end == 0.0 or dist < mi.visibility_range_end):
		out += Vector2i(_tris(mi.mesh), mi.mesh.get_surface_count())
	for ch in n.get_children():
		out += _seen(ch, dist)
	return out


## True if exactly one of these meshes shows at every distance. As the renderer decides it for a mesh it has not drawn
## before: only when it is the margins inside its range.
func _one_level(n: Node, names: Array) -> bool:
	for k in 481:
		var d := k * 0.25 + 0.1
		var on := 0
		for nm in names:
			var mi := n.get_node(NodePath(nm)) as MeshInstance3D
			if d >= mi.visibility_range_begin + mi.visibility_range_begin_margin and (mi.visibility_range_end == 0.0 or d <= mi.visibility_range_end - mi.visibility_range_end_margin):
				on += 1
		if on != 1:
			return false
	return true


## Triangles of a mesh, indexed or not.
func _tris(m: Mesh) -> int:
	var n := 0
	for s in m.get_surface_count():
		var a := m.surface_get_arrays(s)
		var idx: Variant = a[Mesh.ARRAY_INDEX]
		n += (idx.size() if idx != null and idx.size() > 0 else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


## A lamp surface seen from straight ahead (head) or behind (tail): x its area, y the part nothing else covers, m2.
func _lamp_seen(m: ArrayMesh, kind: String) -> Vector2:
	var s := CarModel.surface_of(m, kind)
	if s < 0:
		return Vector2.ZERO
	var ahead := Vector3(0.0, 0.0, 1.0 if kind == "head" else -1.0)
	var a := m.surface_get_arrays(s)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var skin := PackedVector3Array()
	for o in m.get_surface_count():
		if o != s:
			var b := m.surface_get_arrays(o)
			for i in b[Mesh.ARRAY_INDEX]:
				skin.append(b[Mesh.ARRAY_VERTEX][i])
	var out := Vector2.ZERO
	for i in range(0, ix.size(), 3):
		var p := v[ix[i]]
		var q := v[ix[i + 1]]
		var r := v[ix[i + 2]]
		var area := absf((q - p).cross(r - p).z) * 0.5
		if area < 0.000001:
			continue
		out.x += area
		var c := (p + q + r) / 3.0 + ahead * 0.0005
		var free := true
		for k in range(0, skin.size(), 3):
			if Geometry3D.segment_intersects_triangle(c, c + ahead * 0.5, skin[k], skin[k + 1], skin[k + 2]) != null:
				free = false
				break
		if free:
			out.y += area
	return out

func _a_car(style: String) -> Node3D:
	var parts := CarModel.body(Color(0.4, 0.1, 0.1), 1.0, false, style)
	var r: Node3D = parts.root
	for sx in [-1.0, -1.0, 1.0, 1.0]:
		r.add_child(CarModel.wheel(style, sx))
	return r


func _test_modelled() -> void:
	print("BODIES        near (0-25 m)   middle (25-80)   far             old near        old far   (triangles, draw calls)")
	var sum := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
	for style in CarModel.STYLES.keys() + CarModel.TRAFFIC_ONLY.keys():
		var ms := CarModel.model(style)
		_check(ms != null, "%s: has a modelled body (tools/bake_cars.gd)" % style)
		if ms == null:
			continue
		var stale := []
		for path in ms.sources:
			if FileAccess.file_exists(path) and FileAccess.get_md5(path) != ms.sources[path]:
				stale.append(path)
		_check(stale.is_empty(), "%s: made from the .glb files that are there now: run tools/bake_cars.gd again %s" % [style, stale])
		var st := CarModel.spec(style)
		var hw := float(st.hw)
		var half := float(st.len) * 0.5
		var parts: Dictionary = CarModel.body(Color(0.1, 0.3, 0.6), 1.0, true, style)
		var body: Node3D = parts.root
		_check(absf(ms.box.size.z - float(st.len)) < 0.25, "%s: %.2f m long (%.2f)" % [style, ms.box.size.z, float(st.len)])
		_check(ms.shade != null and (parts.paint as StandardMaterial3D).albedo_texture == ms.shade, "%s: shade texture on the paint" % style)
		for want in ["Body", "Glass", "Exhaust", "BodyLod1", "BodyLod2"]:
			_check(body.get_node_or_null("Model/" + want) != null, "%s: node %s" % [style, want])
		for mi in body.find_children("*", "MeshInstance3D", true, false):
			for s in (mi as MeshInstance3D).mesh.get_surface_count():
				_check((mi as MeshInstance3D).get_active_material(s) != null, "%s %s: surface %d has a material" % [style, mi.name, s])
		for kind in ["head", "tail"]:      # not sunk in a far level's flatter skin, nor shrunk to a sliver there
			var near := _lamp_seen(ms.body, kind)
			_check(near.x > 0.005 and near.y > 0.5 * near.x, "%s: %s lamps to be seen (%.3f of %.3f m2)" % [style, kind, near.y, near.x])
			for m: ArrayMesh in [ms.lod1, ms.lod2]:
				var lit := _lamp_seen(m, kind)
				_check(lit.x > 0.35 * near.x and lit.y > 0.85 * lit.x, "%s: %s lamps to be seen from afar (%.3f of %.3f m2, near %.3f)" % [style, kind, lit.y, lit.x, near.x])
		for m: ArrayMesh in [ms.body, ms.lod1, ms.lod2, ms.parked, ms.far]:
			for k in ["paint", "trim", "head", "tail"]:
				_check(CarModel.surface_of(m, k) >= 0, "%s: %s on every level" % [style, k])
			_check(m.get_surface_count() == 4, "%s: four draw calls a level" % style)
		# the trim keeps its colour out of COLOR, which a MultiMesh of parked cars tints
		var ta := ms.parked.surface_get_arrays(CarModel.surface_of(ms.parked, "trim"))
		var tones := {}
		for u: Vector2 in (ta[Mesh.ARRAY_TEX_UV2] as PackedVector2Array):
			tones[int(u.x)] = true
		_check(ta[Mesh.ARRAY_COLOR] == null and tones.size() >= 4 and tones.keys().max() < 1 << 24, "%s: trim in %d colours" % [style, tones.size()])
		# doors on the hinges the game uses, lamps on the nose, the pipe at the tail
		var specs := CarModel.doors_of(style)
		_check((parts.door_mis as Array).size() == specs.size(), "%s: %d doors" % [style, specs.size()])
		for i in specs.size():
			var at: Vector3 = (parts.door_mis[i] as Node3D).position
			_check(at.distance_to(CarModel.door_hinge(style, i, 1.0)) < 0.012, "%s %s: hinge %s, in the game %s" % [style, specs[i].name, at, CarModel.door_hinge(style, i, 1.0)])
		_check(parts.lamps.size() == 2 and parts.lamps[0].x < -0.2 and parts.lamps[1].x > 0.2, "%s: head lamps %s" % [style, parts.lamps])
		for lp: Vector3 in parts.lamps:
			_check(lp.z > float(st.wz) and lp.z < half + 0.1 and absf(lp.x) < hw and lp.y > 0.25 and lp.y < 1.2, "%s: head lamp on the nose %s" % [style, lp])
		var tip := CarModel.exhaust_points(style)[0]
		_check(tip.z < -CarModel.rear_axle(st) and tip.z > -half - 0.1 and tip.x < 0.0, "%s: pipe at the tail %s" % [style, tip])
		_check(ms.grille_z > half - 0.35 and ms.grille_z < half + 0.1, "%s: grille at %.2f" % [style, ms.grille_z])
		_check(_one_level(body, ["Model/Body", "Model/BodyLod1", "Model/BodyLod2"]), "%s: one level of detail at every distance, on a car that has just appeared" % style)
		var back := CarModel.body(Color.RED, -1.0, false, style)
		_check((back.lamps[0] as Vector3).z < 0.0 and (back.root.get_node("Model") as Node3D).basis.z.z < 0.0, "%s: nose the other way" % style)
		back.root.free()
		# lights, paint, damage and repair
		var pm: StandardMaterial3D = parts.paint
		var base := pm.albedo_color
		CarModel.set_lights(parts, true)
		_check(parts.head.emission_energy_multiplier > 2.0 and parts.tail.emission_energy_multiplier > 0.3, "%s: lamps light" % style)
		CarModel.set_brake(parts, true)
		_check(parts.tail.emission_energy_multiplier >= 4.0, "%s: brake lamps" % style)
		_check(CarModel.set_damage(parts, 50.0) == 2 and pm.albedo_color != base and pm.roughness > 0.5, "%s: damage dulls the paint" % style)
		_check(CarModel.set_damage(parts, 80.0) == 3 and parts.glass_mi.material_override == CarModel._shared("glass_crazed") and parts.head.emission_energy_multiplier == 0.0, "%s: glass crazed, head lamps out" % style)
		CarModel.set_damage(parts, 100.0, true)
		_check(pm.albedo_color == CarModel.BURNT and parts.glass_mi.material_override == CarModel._shared("glass_burnt") and parts.tail.emission_energy_multiplier == 0.0, "%s: burnt out" % style)
		CarModel.set_damage(parts, 0.0)
		_check(pm.albedo_color == base and parts.glass_mi.material_override == null and parts.head.emission_energy_multiplier > 2.0 and parts.head.albedo_color.r > 0.8, "%s: repaired" % style)
		CarModel.repaint(parts, Color(0.9, 0.2, 0.1))
		_check(pm.albedo_color == (Color.WHITE if ms.livery else Color(0.9, 0.2, 0.1).linear_to_srgb()), "%s: %s" % [style, "livery is not tinted" if ms.livery else "repainted"])
		_check(ms.livery == (style in ["bus", "police"]) and parts.has("beacons") == (style == "police"), "%s: livery and beacons" % style)
		body.free()
		# wheels: round, 0.34 in radius, the outer face outwards
		for sx in [-1.0, 1.0]:
			var w := CarModel.wheel(style, sx)
			var tyre := w.get_child(0) as MeshInstance3D
			var ab := tyre.transform * tyre.mesh.get_aabb()
			_check(absf(ab.size.y - 0.68) < 0.02 and absf(ab.size.z - 0.68) < 0.02 and ab.size.x < 0.3, "%s: wheel %s" % [style, ab.size])
			_check(_one_level(w, ["Tyre", "WheelLod1"]), "%s: one level of the wheel at every distance" % style)
			_check((tyre.basis * Vector3.UP).x * sx > 0.99, "%s: the outer face of the wheel looks outwards" % style)
			w.free()
		# what it costs beside the lofted body
		var car := _a_car(style)
		var a := _seen(car, 5.0)
		var b := _seen(car, 50.0)
		car.free()
		var c := Vector2i(_tris(ms.far), ms.far.get_surface_count())
		CarModel.force_loft = true
		TrafficCar._far_meshes.clear()
		car = _a_car(style)
		var o := _seen(car, 5.0)
		car.free()
		var fm := TrafficCar.far_mesh(style)
		var of := Vector2i(_tris(fm), fm.get_surface_count())
		CarModel.force_loft = false
		TrafficCar._far_meshes.clear()
		print("%-10s %8d %4d %10d %4d %10d %4d %10d %4d %10d %4d" % [style, a.x, a.y, b.x, b.y, c.x, c.y, o.x, o.y, of.x, of.y])
		_check(a.y < o.y and b.y < o.y / 3 and c.y < of.y, "%s: fewer draw calls than the lofted body at every distance (%d %d %d, was %d %d %d)" % [style, a.y, b.y, c.y, o.y, o.y, of.y])
		_check(b.x < 6500 and c.x < 2200, "%s: light further off (%d, %d triangles)" % [style, b.x, c.x])
		var k := 0
		for v in [a, b, c, o, of]:
			sum[k] += v.x
			sum[k + 1] += v.y
			k += 2
	var row := ["mean"]
	for v in sum:
		row.append(v / CarModel.WHEEL_OF.size())
	print("%-10s %8d %4d %10d %4d %10d %4d %10d %4d %10d %4d" % row)


func _test_spec(style: String) -> void:
	var path := "res://data/cars/%s.tres" % style
	_check(ResourceLoader.exists(path), "%s: %s exists" % [style, path])
	if not ResourceLoader.exists(path) or not CarModel.STYLES.has(style):
		return
	var sp: Resource = load(path)
	_check(sp != null and sp.get_script() == Spec, "%s: the file is a VehicleSpec" % style)
	if sp == null or sp.get_script() != Spec:
		return
	var st: Dictionary = CarModel.STYLES[style]
	_check(Spec.for_style(style) == sp or String(Spec.for_style(style).style_name) == style, "%s: for_style() finds it" % style)
	_check(String(sp.style_name) == style, "%s: style_name" % style)
	_check(int(sp.price) >= 300 and int(sp.price) <= 8000, "%s: price %d" % [style, int(sp.price)])
	_check(String(sp.display_name) != "" and String(st.name).begins_with(String(sp.display_name)), "%s: the style's name starts with the spec's (%s / %s)" % [style, st.name, sp.display_name])
	_check(String(sp.car_class) != "" and FileAccess.file_exists(String(sp.body_glb)), "%s: class set, body file %s" % [style, sp.body_glb])
	# the engine numbers a style still carries are the spec's
	_check(sp.mass == float(st.mass) and sp.power_kw == float(st.kw) and sp.efficiency == float(st.get("eff", 0.62)), "%s: mass, power and efficiency match the style" % style)
	_check(sp.top_speed == float(st.top) and sp.launch_a == float(st.launch) and sp.grip == float(st.grip) and sp.engine_n == float(st.engine), "%s: top speed, launch, grip and engine match the style" % style)
	_check(sp.wheel_radius == float(st.wr) and sp.wheel_z_front == float(st.wz) and sp.wheel_z_rear == CarModel.rear_axle(st), "%s: wheels where the body's arches are" % style)
	_check(is_equal_approx(sp.wheel_x, float(st.hw) - 0.14), "%s: wheel_x" % style)
	_check(is_equal_approx(sp.underside_y, float(st.get("sill_y", 0.225)) - 0.035), "%s: underside_y is the sills'" % style)
	# believable: power to weight, clearance, a rest height that leaves a visible arch gap
	var pw: float = sp.power_kw / sp.mass * 1000.0
	_check(pw > 40.0 and pw < 160.0, "%s: %.0f kW a tonne" % [style, pw])
	_check(sp.ground_clearance() > 0.12 and sp.ground_clearance() < 0.4, "%s: %.3f m under the sills" % [style, sp.ground_clearance()])
	_check(CarModel.arch_gap(sp.rest_origin_y()) > 0.02, "%s: %.3f m arch gap at standard height" % [style, CarModel.arch_gap(sp.rest_origin_y())])
	_check(sp.gear_tops.size() == sp.gears and sp.redline_rpm > sp.idle_rpm * 4.0, "%s: gears and redline" % style)
	_check(sp.drive in [Spec.Drive.FWD, Spec.Drive.RWD, Spec.Drive.AWD], "%s: drive" % style)


## Invented names only, each different, on every style (old and new).
func _test_names() -> void:
	var seen := {}
	var drives := {}
	for style in CarModel.STYLES:
		var sp: Resource = Spec.for_style(style)
		for nm in [String(sp.display_name), String(CarModel.STYLES[style].name)]:
			for word in nm.to_lower().replace("(", " ").replace(")", " ").split(" ", false):
				_check(not (word in REAL_NAMES), "%s: \"%s\" has no real make or model in it" % [style, nm])
			_check(not nm.to_lower().contains("-style"), "%s: \"%s\" is not named after a real car" % [style, nm])
		# what the car picker and the lock-up show (the style's name) is the spec's invented name plus a description
		_check(String(sp.display_name) != "" and String(CarModel.STYLES[style].name).begins_with(String(sp.display_name) + " ("), "%s: the style's name \"%s\" starts with the spec's \"%s\"" % [style, CarModel.STYLES[style].name, sp.display_name])
		_check(not seen.has(String(sp.display_name)), "%s: name %s used once" % [style, sp.display_name])
		seen[String(sp.display_name)] = true
		if style in CarModel.STYLES_2_1:
			drives[int(sp.drive)] = true
	_check(drives.size() == 3, "the 2.1 cars include front, rear and four-wheel drive")
	var pairs := {}
	for style in CarModel.STYLES_2_1:
		var sp: Resource = Spec.for_style(style)
		var key := "%d/%d" % [int(sp.power_kw), int(sp.mass)]
		_check(not pairs.has(key), "%s: its own power and weight" % style)
		pairs[key] = true


## car_entry tells a traffic car's style from its box (width and length): no two styles may be alike.
func _test_sizes() -> void:
	var keys: Array = CarModel.STYLES.keys()
	for i in keys.size():
		for j in range(i + 1, keys.size()):
			if not (keys[i] in CarModel.STYLES_2_1 or keys[j] in CarModel.STYLES_2_1):
				continue
			var a: Dictionary = CarModel.STYLES[keys[i]]
			var b: Dictionary = CarModel.STYLES[keys[j]]
			var d := absf(float(a.hw) - float(b.hw)) * 2.0 + absf(float(a.len) - float(b.len))
			_check(d >= 0.06, "%s and %s differ in size (%.3f m)" % [keys[i], keys[j], d])


## The door-length cap added for long-roofed two-door cars must not have moved any 2.0.0 door.
func _test_old_doors() -> void:
	for style in ["wedge", "gt", "van"]:
		var g := CarModel._profile(style, "glass")
		var zb := (g[1].x + g[2].x) * 0.5 - 0.12
		zb = minf(zb, maxf(g[1].x - 0.63, g[2].x + 0.1))
		_check(CarModel.b_pillar(style) == zb, "%s: B pillar where 2.0.0 had it (%.4f vs %.4f)" % [style, CarModel.b_pillar(style), zb])
	for style in ["hatch", "civic", "fiesta", "golf", "suv", "estate"]:
		_check(CarModel.doors_of(style).size() == 4, "%s: still four doors" % style)


## Traffic and parked cars use body() and wheel() as they are: no emitters, no camber node, nothing processing.
func _test_traffic_cost() -> void:
	var w := CarModel.wheel()
	_check(w.get_child_count() == 6 and w.get_node_or_null(^"CamberHub") == null, "wheel(): six meshes, no camber node")
	w.free()
	for style in ["civic", "tuner", "bus"]:
		var parts: Dictionary = CarModel.body(Color(0.5, 0.5, 0.5), 1.0, false, style)
		root.add_child(parts.root)
		_check(_count(parts.root, "GPUParticles3D") == 0 and _count(parts.root, "Timer") == 0, "%s body(): no emitters or timers" % style)
		_check(not parts.has("fx") and not parts.has("mod_nodes"), "%s body(): no mod parts" % style)
		var busy := 0
		for ch in (parts.root as Node).get_children():
			if not (ch is CarDoors) and (ch.is_processing() or ch.is_physics_processing()):
				busy += 1
		_check(busy == 0, "%s body(): nothing but the doors node can process (%d)" % [style, busy])
		CarModel.set_flame(parts, false)
		_check(not parts.has("fx"), "%s: flame off on a plain body makes no emitters" % style)
		parts.root.queue_free()


func _test_points() -> void:
	for style in CarModel.STYLES:
		var st: Dictionary = CarModel.STYLES[style]
		var half := float(st.get("len", 4.2)) * 0.5
		var ep := CarModel.exhaust_points(style)
		_check(ep.size() == int(st.get("pipes", 1)), "%s: exhaust points" % style)
		for p in ep:
			_check(p.z < -CarModel.rear_axle(st) and p.z > -half - 0.1 and absf(p.x) < float(st.hw) and p.y > 0.1 and p.y < 0.4, "%s: flame point at the tail %s" % [style, p])
			_check(CarModel.exhaust_points(style, -1.0)[0].z == -ep[0].z, "%s: flame point follows the nose" % style)
		var sl := CarModel.sill_points(style)
		_check(sl.size() == 5 and sl[0].x < 0.0 and sl[1].x > 0.0 and sl[3].z > float(st.wz) and sl[4].z < -CarModel.rear_axle(st), "%s: sill points" % style)
		var sp: Resource = Spec.for_style(style)
		_check(is_equal_approx(sl[0].y, sp.underside_y) and is_equal_approx(absf(sl[0].x), sp.wheel_x + 0.09), "%s: sill points are where car.gd's scrape rays look" % style)
		var pp := CarModel.purge_points(style)
		_check(pp.size() == 2 and pp[0].z > 0.0 and pp[0].z < half and pp[0].y > 0.6, "%s: purge points on the bonnet" % style)


# ---------- flame, sparks, purge and the fitted parts ----------

func _test_fx() -> void:
	for style in ["tuner", "civic"]:
		var parts: Dictionary = CarModel.body(Color(0.3, 0.1, 0.5), 1.0, true, style)
		var body: Node3D = parts.root
		root.add_child(body)
		body.global_position = Vector3(-300.0, 0.0, 50.0)
		var base := body.get_child_count()
		var pipes := CarModel.exhaust_points(style).size()
		CarModel.fit_mods(parts, null)
		_check(body.get_child_count() == base and not parts.has("fx"), "%s: fitting nothing adds nothing" % style)
		var m: Resource = Mods.new()
		m.exhaust = 1
		m.tyres = 2
		CarModel.fit_mods(parts, m)
		_check(body.get_child_count() == base and not parts.has("fx"), "%s: tyres and a mild exhaust show nothing" % style)
		m.turbo_stage = 1
		CarModel.fit_mods(parts, m)
		_check((parts.mod_nodes as Array).is_empty() and (parts.pipe_mis[0] as Node3D).visible, "%s: stage 1 keeps the standard tailpipe" % style)
		_check(parts.get("fx") != null and _count(body, "GPUParticles3D") == pipes + 3, "%s: a turbo car has its emitters ready (%d)" % [style, _count(body, "GPUParticles3D")])
		m.turbo_stage = 2
		CarModel.fit_mods(parts, m)
		_check((parts.mod_nodes as Array).size() == pipes * 2 + 7, "%s: stage 2 fits big tips and an intercooler (%d nodes)" % [style, (parts.mod_nodes as Array).size()])
		_check(not (parts.pipe_mis[0] as Node3D).visible, "%s: the standard tailpipe is hidden behind the big tip" % style)
		var st: Dictionary = CarModel.STYLES[style]
		var front_most := -INF
		for n in parts.mod_nodes:
			front_most = maxf(front_most, (n as Node3D).position.z)
		_check(front_most > float(st.wz) and front_most < float(st.len) * 0.5 + 0.1, "%s: intercooler in the nose (z %.2f)" % [style, front_most])
		CarModel.fit_mods(parts, m)
		_check((parts.mod_nodes as Array).size() == pipes * 2 + 7 and body.get_child_count() == base + 1 + pipes * 2 + 7, "%s: fitting twice does not double up" % style)
		m.turbo_stage = 0
		m.exhaust = 3
		CarModel.fit_mods(parts, m)
		_check((parts.mod_nodes as Array).size() == pipes * 2, "%s: a level 3 exhaust alone has the big tips, no intercooler" % style)
		CarModel.fit_mods(parts, null)
		_check((parts.mod_nodes as Array).is_empty() and (parts.pipe_mis[0] as Node3D).visible and body.get_child_count() == base + 1, "%s: standard again" % style)
		# flame
		var fx: CarModel.ModFx = CarModel.fx(parts)
		_check(fx != null and fx.flames.size() == pipes and not fx.any_emitting(), "%s: %d flame emitter(s), off" % [style, pipes])
		_check(fx.flames[0].position.distance_to(CarModel.exhaust_points(style)[0]) < 0.001 and fx.flames[0].local_coords, "%s: flame sits on the tailpipe" % style)
		CarModel.set_flame(parts, true)
		var all_on := true
		for f in fx.flames:
			all_on = all_on and f.emitting
		_check(all_on, "%s: nitrous flame on" % style)
		CarModel.pop_flame(parts, 0.5)
		await create_timer(0.4).timeout
		_check(fx.flames[0].emitting, "%s: a blow-off does not cut the nitrous flame" % style)
		CarModel.set_flame(parts, false)
		_check(not fx.any_emitting(), "%s: nitrous flame off" % style)
		# a refit (car.set_mods) throws away the boost model that would have said "flame off": fit_mods puts
		# the flame and sparks out itself, and a pop works again afterwards
		CarModel.set_flame(parts, true)
		CarModel.sparks(parts, body.global_position, 12.0, 0.02)
		CarModel.fit_mods(parts, m)
		_check(not fx.any_emitting() and not fx.nos_on and CarModel.fx(parts) == fx, "%s: refitting puts the flame and sparks out" % style)
		CarModel.set_flame(parts, true)
		CarModel.fit_mods(parts, null)
		_check(not fx.any_emitting() and not fx.nos_on, "%s: back to standard puts the flame out" % style)
		CarModel.pop_flame(parts, 1.0)
		_check(fx.flames[0].emitting, "%s: blow-off flame" % style)
		await create_timer(0.4).timeout
		_check(not fx.flames[0].emitting, "%s: blow-off flame goes out by itself" % style)
		# sparks
		var at := body.global_position + Vector3(0.7, 0.0, 0.3)
		CarModel.sparks(parts, at, 12.0, 0.02)
		_check(fx.spark.emitting and fx.spark.global_position.distance_to(at) < 0.05 and not fx.spark.local_coords, "%s: sparks where the sill scrapes" % style)
		_check(fx.spark.amount_ratio > 0.5, "%s: more sparks at speed (%.2f)" % [style, fx.spark.amount_ratio])
		for k in 4:
			await create_timer(0.08).timeout
			CarModel.sparks(parts, at, 2.0, 0.005)
		_check(fx.spark.emitting and fx.spark.amount_ratio < 0.5, "%s: sparks keep going while it scrapes" % style)
		await create_timer(0.35).timeout
		_check(not fx.spark.emitting, "%s: sparks stop after the scrape" % style)
		# purge
		CarModel.purge(parts)
		_check(fx.purges.size() == 2 and fx.purges[0].emitting and fx.purges[0].one_shot, "%s: purge puff" % style)
		_check(CarModel.fx(parts) == fx, "%s: one set of emitters per body" % style)
		body.queue_free()
	var sample := CarModel.fx_sample()
	_check(sample.get_child_count() == 3 and (sample.get_child(0) as GPUParticles3D).emitting, "fx_sample(): one of each emitter for the warm-up")
	_check((sample.get_child(0) as GPUParticles3D).process_material == CarModel._fx_process("flame"), "emitters share their materials")
	sample.free()


# ---------- camber on a driven car, and the lowered stance ----------

func _test_camber_and_stance() -> void:
	var car := Car.new()
	car.style = "tuner"
	car.auto_input = true
	root.add_child(car)
	car.place(Vector3(-600.0, 0.4, 0.0), Vector3(0, 0, 1))
	for i in 300:
		await physics_frame
	var y0 := car.global_position.y
	var sp: Resource = car.spec
	_check(absf(y0 - sp.rest_origin_y()) < 0.01, "tuner: rests at %.4f (spec says %.4f)" % [y0, sp.rest_origin_y()])
	var tyre_top0 := 0.0
	for w in car.wheels:
		tyre_top0 = maxf(tyre_top0, w.position.y + sp.wheel_radius)
	var m: Resource = Mods.new()
	m.ride_height_offset = -0.18
	car.set_mods(m)
	_check(car.camber < -0.01 and car.ride_drop > 0.05, "tuner slammed: camber %.2f deg, drop %.3f m" % [rad_to_deg(car.camber), car.ride_drop])
	# the hook scripts/car.gd will make in _make_wheels()
	for w in car.wheels:
		CarModel.set_camber(w.get_child(0) as Node3D, car.camber, signf(w.position.x))
	for i in 300:
		await physics_frame
	var y1 := car.global_position.y
	_check(absf((y0 - y1) - car.ride_drop) < 0.012, "tuner slammed: body %.3f m lower (drop %.3f)" % [y0 - y1, car.ride_drop])
	var gap0 := CarModel.arch_gap(y0)
	var gap1 := CarModel.arch_gap(y1)
	_check(gap0 > 0.02 and gap1 < gap0 - 0.05, "tuner: arch gap %.3f m standard, %.3f m slammed" % [gap0, gap1])
	_check(absf(CarModel.arch_gap(sp.rest_origin_y() - car.ride_drop) - gap1) < 0.012, "tuner: arch_gap() from the spec and the drop agrees with the car")
	# the wheels really sit higher in the body (the suspension places them; the model only has to show it)
	var tyre_top1 := 0.0
	for w in car.wheels:
		tyre_top1 = maxf(tyre_top1, w.position.y + sp.wheel_radius)
	_check(tyre_top1 - tyre_top0 > car.ride_drop - 0.02, "tuner slammed: tyre tops %.3f m further up the arches" % (tyre_top1 - tyre_top0))
	_check(CarModel.sill_clearance("tuner", y1) > 0.02 and CarModel.sill_clearance("tuner", y1) < CarModel.sill_clearance("tuner", y0), "tuner slammed: %.3f m under the sills" % CarModel.sill_clearance("tuner", y1))
	# drive and steer: the lean must stay put in the car's frame while the wheels spin and steer
	car.throttle_in = 0.6
	var worst := 0.0
	var leans_in := true
	var spun := 0.0
	var t := 0.0
	while t < 5.0:
		await physics_frame
		t += dt
		car.steer_in = 0.0 if t < 2.0 else 0.6
		if t < 0.5:
			continue
		var inv := car.global_transform.basis.inverse()
		for w in car.wheels:
			var hub := (w.get_child(0) as Node3D).get_node(^"CamberHub") as Node3D
			var side := signf(w.position.x)
			var axle := (inv * hub.global_transform.basis.x).normalized()
			# the axle tilts by the camber whatever the steering; negative camber lifts its outer end,
			# which leans the top of the tyre in
			worst = maxf(worst, absf(asin(clampf(axle.y, -1.0, 1.0)) - (-car.camber * side)))
			if axle.y * side <= 0.0:
				leans_in = false
		spun = maxf(spun, absf(car.wheels[2].get_rpm()))
	_check(spun > 100.0, "tuner slammed: the wheels were spinning (%.0f rpm)" % spun)
	_check(worst < deg_to_rad(0.35), "tuner slammed: camber holds on spinning, steered wheels (worst %.2f deg off)" % rad_to_deg(worst))
	_check(leans_in, "tuner slammed: the tyre tops lean in on both sides")
	# standard again: the lean goes and nothing processes
	car.throttle_in = 0.0
	car.steer_in = 0.0
	for w in car.wheels:
		CarModel.set_camber(w.get_child(0) as Node3D, 0.0, signf(w.position.x))
	var idle := true
	for w in car.wheels:
		var hub := (w.get_child(0) as Node3D).get_node(^"CamberHub")
		idle = idle and not hub.is_processing() and (hub as Node3D).basis.is_equal_approx(Basis())
	_check(idle, "camber 0: upright and not processing")
	var w2 := CarModel.wheel()
	CarModel.set_camber(w2, 0.0, 1.0)
	_check(w2.get_node_or_null(^"CamberHub") == null, "camber 0 on a plain wheel adds no node")
	w2.free()
	car.queue_free()


## The hooks scripts/car.gd is to make (docs/INTEGRATE_2_1.md), made here from outside on a real Car: its
## signals switch the flame, and fit_mods() shows what is fitted.
func _test_car_hooks() -> void:
	var car := Car.new()
	car.style = "tuner"
	car.auto_input = true
	root.add_child(car)
	car.place(Vector3(-900.0, 0.4, 0.0), Vector3(0, 0, 1))
	car.nos_flame.connect(func(on: bool) -> void: CarModel.set_flame(car._parts, on))
	car.turbo_blow_off.connect(func(strength: float) -> void: CarModel.pop_flame(car._parts, strength))
	car.nos_purge.connect(func() -> void: CarModel.purge(car._parts))
	var pops := [0]
	car.turbo_blow_off.connect(func(_s: float) -> void: pops[0] += 1)
	var m: Resource = Mods.new()
	m.turbo_stage = 2
	m.nos_capacity = 8.0
	m.nos_remaining = 8.0
	m.nos_shot_kw = 55.0
	car.set_mods(m)
	CarModel.fit_mods(car._parts, car.mods)
	var fx: CarModel.ModFx = car._parts.get("fx")
	_check(fx != null and (car._parts.mod_nodes as Array).size() == 2 * 2 + 7 and fx.flames.size() == 2, "car hooks: a stage 2 tuner shows its tips and intercooler and has its emitters")
	if fx == null:
		car.queue_free()
		return
	for i in 120:
		await physics_frame
	car.throttle_in = 1.0
	for i in 240:
		await physics_frame
	_check(not fx.flames[0].emitting, "car hooks: no flame before the nitrous button")
	car.nos_in = true
	for i in 60:
		await physics_frame
	_check(car.nos_active and fx.flames[0].emitting and fx.flames[1].emitting, "car hooks: nitrous on lights both tailpipes")
	car.nos_in = false
	for i in 30:
		await physics_frame
	_check(not car.nos_active and not fx.flames[0].emitting, "car hooks: nitrous off puts the flame out")
	# lift off with the boost up: the blow-off pops a short flame
	for i in 360:
		await physics_frame
	var before: int = pops[0]
	car.throttle_in = 0.0
	var seen := false
	for i in 40:
		await physics_frame
		seen = seen or fx.flames[0].emitting
	_check(pops[0] > before and seen, "car hooks: lifting off on boost pops a flame (%d blow-offs)" % (pops[0] - before))
	for i in 90:
		await physics_frame
	_check(not fx.flames[0].emitting, "car hooks: the pop goes out")
	# another body: standard until fitted again
	car.set_style("mini")
	_check(not car._parts.has("fx") and not car._parts.has("mod_nodes") and car.mods == null, "car hooks: a new body starts standard")
	CarModel.set_flame(car._parts, false)
	_check(not car._parts.has("fx"), "car hooks: flame off on the new body makes nothing")
	car.queue_free()

# ---------- every 2.1 car slammed: steady at rest, in a corner and up a steep hill (the plan's risk) ----------

const SLOPE := 0.12        # steeper than any road on the map (docs: 31 roads over 8.5%)

## The 2.1 cars sit higher off their sills than the 2.0.0 ones, so the lowest setting really lowers them (about
## 13 cm; the 2.0.0 hatchbacks manage 6 to 7). Short, stiff raycast suspension is where VehicleBody3D shakes.
func _test_slammed() -> void:
	var a := atan(SLOPE)
	var hill := StaticBody3D.new()
	var hs := CollisionShape3D.new()
	var hb := BoxShape3D.new()
	hb.size = Vector3(160.0, 1.0, 500.0)
	hs.shape = hb
	hill.add_child(hs)
	root.add_child(hill)
	hill.global_transform = Transform3D(Basis(Vector3.RIGHT, -a), Vector3(-6000.0, 80.0, 0.0))
	var up := hill.global_transform.basis.y
	var along := hill.global_transform.basis.z
	var top := hill.global_position + up * 0.5
	var left := [CarModel.STYLES_2_1.size()]
	var lane := 0
	for style in CarModel.STYLES_2_1:
		_slam_one(String(style), lane, top, up, along, left)
		lane += 1
	while left[0] > 0:
		await physics_frame


func _slam_one(style: String, lane: int, top: Vector3, up: Vector3, along: Vector3, left: Array) -> void:
	var car := Car.new()
	car.style = style
	car.auto_input = true
	root.add_child(car)
	car.place(Vector3(-3000.0 - lane * 60.0, 0.4, 0.0), Vector3(0, 0, 1))
	var m: Resource = Mods.new()
	m.ride_height_offset = -0.18
	car.set_mods(m)
	for w in car.wheels:
		CarModel.set_camber(w.get_child(0) as Node3D, car.camber, signf(w.position.x))
	var sp: Resource = car.spec
	for i in 360:
		await physics_frame
	var lo := INF
	var hi := -INF
	var spin := 0.0
	for i in 240:
		await physics_frame
		lo = minf(lo, car.global_position.y)
		hi = maxf(hi, car.global_position.y)
		spin = maxf(spin, car.angular_velocity.length())
	var y := (lo + hi) * 0.5
	var want: float = sp.rest_origin_y() - car.ride_drop
	var clear := CarModel.sill_clearance(style, y)
	# flat: a hard corner at 30 mph
	var t := 0.0
	var scr0 := car.scrape_count
	while t < 8.0:
		await physics_frame
		t += dt
		car.throttle_in = clampf((30.0 * MPH - _speed(car)) * 0.5, 0.0, 1.0)
		car.steer_in = 1.0 if t > 3.0 else 0.0
	var flat_ok := car.global_transform.is_finite() and car.global_transform.basis.y.y > 0.9 and not car.wrecked
	var flat_scrapes := car.scrape_count - scr0
	var flat_damage := car.damage
	# the hill: stand on it, then climb flat out
	var x := (float(lane) - 3.5) * 16.0
	car.throttle_in = 0.0
	car.steer_in = 0.0
	car.place(top + Vector3(x, 0.0, 0.0) - along * 150.0 + up * 0.45, along)
	car.driver_present = false      # left parked on the hill: car.gd holds it on all four brakes
	for i in 360:
		await physics_frame
	var s0 := (car.global_position - top).dot(along)
	var hlo := INF
	var hhi := -INF
	for i in 240:
		await physics_frame
		var h := (car.global_position - top).dot(up)
		hlo = minf(hlo, h)
		hhi = maxf(hhi, h)
	var slid := absf((car.global_position - top).dot(along) - s0)   # in two seconds, parked
	car.driver_present = true
	car.throttle_in = 1.0
	t = 0.0
	var clo := INF
	var chi := -INF
	while t < 6.0:
		await physics_frame
		t += dt
		if t > 3.0:
			var h := (car.global_position - top).dot(up)
			clo = minf(clo, h)
			chi = maxf(chi, h)
	var climb := car.linear_velocity.dot(along)
	var hill_ok := car.global_transform.is_finite() and car.global_transform.basis.y.dot(up) > 0.95 and not car.wrecked
	print("SLAMMED %s: drop %.3f m, rests %.4f (wanted %.4f), still within %.1f mm, %.3f m under the sills, camber %.2f deg; 30 mph corner %d scrapes, damage %.2f; %.0f%% hill: stands within %.1f mm (creeps %.3f m in 2 s), climbs at %.1f m/s within %.1f mm" % [
		style, car.ride_drop, y, want, (hi - lo) * 1000.0, clear, rad_to_deg(car.camber), flat_scrapes, flat_damage,
		SLOPE * 100.0, (hhi - hlo) * 1000.0, slid, climb, (chi - clo) * 1000.0])
	_check(car.ride_drop > 0.1, "%s slammed: really lowered (%.3f m)" % [style, car.ride_drop])
	_check(absf(y - want) < 0.015, "%s slammed: rests at %.4f, spec and drop say %.4f" % [style, y, want])
	_check(hi - lo < 0.003 and spin < 0.02, "%s slammed: still at rest (%.1f mm, %.3f rad/s)" % [style, (hi - lo) * 1000.0, spin])
	_check(clear > 0.015 and clear < sp.ground_clearance() - 0.1, "%s slammed: %.3f m under the sills" % [style, clear])
	_check(flat_ok, "%s slammed: on its wheels after a 30 mph full-lock corner" % style)
	_check(flat_damage < 1.0, "%s slammed: a flat corner does not grind the sills away (damage %.2f)" % [style, flat_damage])
	# (every parked car, standard 2.0.0 ones too, creeps 7 to 12 mm a second down a hill this steep: car.gd's brakes)
	_check(hhi - hlo < 0.003 and slid < 0.05, "%s slammed: stands still on a %.0f%% hill (%.1f mm, creeps %.3f m)" % [style, SLOPE * 100.0, (hhi - hlo) * 1000.0, slid])
	_check(hill_ok and climb > 5.0, "%s slammed: climbs the hill on its wheels (%.1f m/s)" % [style, climb])
	_check(chi - clo < 0.03, "%s slammed: does not bounce on the climb (%.1f mm)" % [style, (chi - clo) * 1000.0])
	car.queue_free()
	left[0] -= 1


# ---------- the drive (the same procedure as tools/vehicle_spec_test.gd) ----------

func _judge(style: String) -> void:
	var r: Dictionary = results[style]
	var sp: Resource = Spec.for_style(style)
	print("MEASURED %s: 0-60 %.2f s, 30-70 %.2f s, top %.2f m/s (%.1f mph), stop from 60 %.2f m, corner %.3f g, roll %.2f deg, circle %.2f / %.2f m, rest y %.4f" % [
		style, r.t60, r.t30_70, r.vmax, r.vmax / MPH, r.brake60, r.lat_g, r.roll, r.circle_fwd, r.circle_rev, r.rest_y])
	_check(bool(r.finite) and bool(r.upright), "%s: stayed finite and on its wheels" % style)
	_check(float(r.vmax) > 0.9 * sp.top_speed and float(r.vmax) <= sp.top_speed * 1.001, "%s: %.1f m/s after 100 s, spec top speed %.1f" % [style, r.vmax, sp.top_speed])
	_check(absf(float(r.rest_y) - sp.rest_origin_y()) < 0.01, "%s: rests at %.4f, spec says %.4f" % [style, r.rest_y, sp.rest_origin_y()])
	_check(float(r.t30_70) > 0.0 and float(r.t30_70) < 30.0, "%s: reaches 70 mph" % style)
	for k in SANE:
		_check(float(r[k]) >= float(SANE[k][0]) and float(r[k]) <= float(SANE[k][1]), "%s %s: %.3f is between %.1f and %.1f" % [style, k, float(r[k]), float(SANE[k][0]), float(SANE[k][1])])
	if "--record" in OS.get_cmdline_user_args():
		return
	if not BASELINE.has(style):
		_check(false, "%s: no baseline" % style)
		return
	var b: Dictionary = BASELINE[style]
	for k in KEYS:
		var rel := absf(float(r[k]) - float(b[k])) / maxf(absf(float(b[k])), 0.0001)
		_check(rel <= TOLERANCE, "%s %s: %.4f, baseline %.4f (%.2f%% off)" % [style, k, float(r[k]), float(b[k]), rel * 100.0])
	for k in ABS_KEYS:
		_check(absf(float(r[k]) - float(b[k])) <= float(ABS_KEYS[k]), "%s %s: %.4f, baseline %.4f" % [style, k, float(r[k]), float(b[k])])


func _speed(car: Car) -> float:
	return car.linear_velocity.length()


func _stop(car: Car) -> void:
	car.throttle_in = 0.0
	car.steer_in = 0.0
	car.brake_in = 1.0
	var t := 0.0
	while _speed(car) > 0.1 and t < 60.0:
		await physics_frame
		t += dt
	car.brake_in = 0.0
	for i in 60:
		await physics_frame


func _measure(style: String, lane: int) -> void:
	var r := {}
	var car := Car.new()
	car.style = style
	car.auto_input = true
	root.add_child(car)
	# the car's own collision box (scripts/car.gd _fit_box)
	var st: Dictionary = CarModel.STYLES[style]
	var box: BoxShape3D = null
	for ch in car.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
			box = (ch as CollisionShape3D).shape
	_check(box != null and absf(box.size.x - float(st.hw) * 2.0) < 0.001 and absf(box.size.z - float(st.len)) < 0.001 and box.size.y > 0.4, "%s: the car's collision box %s" % [style, box.size if box else Vector3.ZERO])
	_check(car.wheels.size() == 4 and car.mods == null and car.boost == null and car._scrape_rays.is_empty(), "%s: four wheels, standard, no mod nodes" % style)
	var driven := 0
	for w in car.wheels:
		if w.use_as_traction:
			driven += 1
	_check(driven == (4 if car.spec.drive == Spec.Drive.AWD else 2), "%s: %d driven wheels" % [style, driven])
	var x0 := float(lane) * 400.0
	car.place(Vector3(x0, 0.4, 0.0), Vector3(0, 0, 1))
	for i in 360:
		await physics_frame
	r["rest_y"] = car.global_position.y
	# --- flat out from rest for 100 s: 0-60, 30-70, top speed
	var t := 0.0
	var prev := 0.0
	var marks := {30.0 * MPH: -1.0, 60.0 * MPH: -1.0, 70.0 * MPH: -1.0}
	car.throttle_in = 1.0
	while t < 100.0:
		await physics_frame
		t += dt
		var v := car.linear_velocity.dot(car.fwd())
		for m in marks:
			if marks[m] < 0.0 and v >= m:
				marks[m] = t - dt * (v - m) / maxf(v - prev, 0.000001)   # where inside this tick the mark was passed
		prev = v
	r["t60"] = marks[60.0 * MPH]
	r["t30_70"] = marks[70.0 * MPH] - marks[30.0 * MPH] if marks[70.0 * MPH] > 0.0 else -1.0
	r["vmax"] = _speed(car)
	await _stop(car)
	# --- stopping distance from 60 mph
	car.throttle_in = 1.0
	while car.linear_velocity.dot(car.fwd()) < 60.0 * MPH:
		await physics_frame
	var from := car.global_position
	car.throttle_in = 0.0
	car.brake_in = 1.0
	t = 0.0
	while _speed(car) > 0.1 and t < 30.0:
		await physics_frame
		t += dt
	r["brake60"] = from.distance_to(car.global_position)
	car.brake_in = 0.0
	for i in 60:
		await physics_frame
	# --- steady corner: full lock held at 45 mph (the steering gives only what the tyres hold)
	var target := 45.0 * MPH
	t = 0.0
	var n := 0
	var lat := 0.0
	var roll := 0.0
	while t < 22.0:
		await physics_frame
		t += dt
		var sp := _speed(car)
		car.throttle_in = clampf((target - sp) * 0.5, 0.0, 1.0)
		car.steer_in = 1.0 if t > 6.0 else 0.0
		if t > 14.0:
			n += 1
			lat += sp * absf(car.angular_velocity.y)
			var b := car.global_transform.basis
			roll += absf(atan2(b.x.y, b.y.y))
	r["lat_g"] = lat / float(n) / 9.81
	r["roll"] = rad_to_deg(roll / float(n))
	await _stop(car)
	# --- turning circle, as main.gd _turning_test(): full lock at car-park speed, forwards then in reverse
	for mode in ["fwd", "rev"]:
		car.place(Vector3(x0, 0.4, -200.0), Vector3(0.9086, 0, 0.4175))
		car.steer_in = 0.0
		car.throttle_in = 0.0
		car.brake_in = 0.0
		for i in 240:
			await physics_frame
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		t = 0.0
		while t < 16.0:
			await physics_frame
			t += dt
			car.steer_in = 1.0
			car.throttle_in = clampf((5.0 - _speed(car)) * 0.3, 0.0, 0.3) if mode == "fwd" else 0.0
			car.brake_in = 0.0 if mode == "fwd" else 0.45
			if t > 6.0:
				var q := Vector2(car.global_position.x, car.global_position.z)
				lo = lo.min(q)
				hi = hi.max(q)
		r["circle_" + mode] = maxf(hi.x - lo.x, hi.y - lo.y)
	car.throttle_in = 0.0
	car.brake_in = 0.0
	car.steer_in = 0.0
	r["finite"] = car.global_transform.is_finite() and car.linear_velocity.is_finite()
	r["upright"] = car.global_transform.basis.y.y > 0.9 and not car.wrecked
	results[style] = r
	car.queue_free()
	pending -= 1
