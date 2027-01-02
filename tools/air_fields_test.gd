extends SceneTree
## Headless test of one airfield of scripts/airfield.gd FIELDS, started from the menu: what stands there touches the ground, the strip
## and the taxiways are free, he gets in and out of every aircraft on its stand, and every aircraft of that field takes off and lands
## in both directions.  Set APPDATA to an empty folder first.
##   godot --headless --path . --fixed-fps 60 --script res://tools/air_fields_test.gd -- <rochester|stoke|farthing>

const Airfield = preload("res://scripts/airfield.gd")
const SaveGame = preload("res://scripts/savegame.gd")

var g: Node3D
var air: Node
var ce: Node
var bad := 0
var field := "stoke"
var fd: Dictionary
var strip: Array
var mine := []


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST air_field_%s_%s %s %s" % [field, n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	SaveGame.path = "user://air_fields_save.json"
	_run.call_deferred()


func secs(t: float) -> void:
	for i in int(t * Engine.physics_ticks_per_second): await physics_frame


func press(a: String, t := 0.05) -> void:
	Input.action_press(a)
	await secs(t)
	Input.action_release(a)
	await secs(0.1)


func flat(p: Vector3) -> Vector2: return Vector2(p.x, p.z)


func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty(): field = OS.get_cmdline_user_args()[0]
	fd = Airfield.FIELDS[field]
	strip = fd.strip
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.daynight.frozen = true
	g.wanted.enabled = false
	air = g.air
	ce = g.car_entry
	g.menus.start_flying(field)
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 240000: await process_frame
	await g._await_models(120000)
	await secs(3.0)
	for s in Airfield.STANDS:
		if Vector2(s[4], s[5]).distance_to(fd.start) < 300.0: mine.append(s[0])
	var pl: Vector3 = g.player.global_position
	check("menu_start", ce.state == ce.FOOT and flat(pl).distance_to(fd.arrive) < 1.0 and absf(pl.y - Terrain.ground(pl.x, pl.z)) < 0.4, "%s, his car %.0f m away at %s" % [pl, pl.distance_to(g.car.global_position), g.car.global_position])
	var eye: Camera3D = g.get_viewport().get_camera_3d()
	var ahead := flat(-eye.global_transform.basis.z).normalized()
	var seen := 0
	for id in g.air.fleet:
		var w: Vector2 = g.air.fleet[id].home - flat(eye.global_position)
		if w.length() < 40.0 and w.normalized().dot(ahead) > 0.75: seen += 1
	check("he_faces_the_aircraft", seen >= 2, "%d in front of him" % seen)
	check("on_the_map", g.nav.places.any(func(p: Array) -> bool: return p[0] == fd.name) and g.big_map.NOTES.has(fd.name))
	for k in 12:
		print("TEST info car ", g.car.global_position.y, " ground ", Terrain.ground(g.car.global_position.x, g.car.global_position.z), " frozen ", g.car.freeze)
		await secs(0.5)
	check("car_stands", absf(g.car.global_position.y - Terrain.ground(g.car.global_position.x, g.car.global_position.z)) < 1.5)
	_stands()
	_things()
	_strip()
	_taxi()
	await _in_and_out()
	for id in mine:
		for e in 2: await _fly(id, e)
	print("TEST air_field_%s %s (%d failed)" % [field, "PASS" if bad == 0 else "FAIL", bad])
	SaveGame.delete_save()
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)


func _stands() -> void:
	var wrong := []
	for id in mine:
		var n = air.fleet[id].node
		if n == null: wrong.append(id + " not there")
		else:
			var gy := Terrain.ground(n.global_position.x, n.global_position.z)
			if id == "tourer_2": gy = Airfield.floor_of("hangar_c")
			if not n.on_ground or n.damage > 0.0 or n.global_transform.basis.y.y < 0.98 or absf(n.global_position.y - gy) > 0.15: wrong.append("%s up %.3f y %.2f" % [id, n.global_transform.basis.y.y, n.global_position.y - gy])
			if flat(n.global_position).distance_to(air.fleet[id].home) > 0.5: wrong.append("%s moved %.1f" % [id, flat(n.global_position).distance_to(air.fleet[id].home)])
			for o in mine:
				if o < id and air.fleet[o].home.distance_to(air.fleet[id].home) < 11.5: wrong.append("%s near %s" % [id, o])
	check("stands", mine.size() >= 3 and wrong.is_empty(), "%d aircraft %s" % [mine.size(), wrong])


## Small things and hangars: how far the ground round their foot lies above or below.
func _things() -> void:
	var wrong := []
	var sp := g.get_world_3d().direct_space_state
	for y in Airfield.YARDS.get(field, []):
		var r: float = maxf((y[4] as Vector3).x, (y[4] as Vector3).z) * 0.5
		var c := Terrain.ground(y[1], y[2])
		for s in [-1.0, 1.0]:
			var q: Vector2 = Vector2(y[1], y[2]) + Vector2(cos(y[3]), -sin(y[3])) * r * s
			var d := Terrain.ground(q.x, q.y) - c
			if absf(d) > (0.5 if y[0] == "hut" else 0.3): wrong.append("%s %.2f" % [y[0], d])
	for b in Airfield.SHEDS:
		var a: Array = Airfield.SHEDS[b]
		if Vector2(a[0], a[1]).distance_to(fd.start) > 400.0: continue
		var fl := Airfield.floor_of(b)
		var lo := INF
		var hi := -INF
		for k in 24:
			var q := Vector2(a[0], a[1]) + Vector2.from_angle(TAU * k / 24.0) * 14.0
			lo = minf(lo, Terrain.ground(q.x, q.y) - fl)
			hi = maxf(hi, Terrain.ground(q.x, q.y) - fl)
		var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(a[0], fl + 40, a[1]), Vector3(a[0], fl - 2, a[1]), 1))
		print("TEST info %s floor %.2f, ground round it %.2f to %.2f, roof %.1f" % [b, fl, lo, hi, (h.position.y - fl) if not h.is_empty() else 0.0])
		if lo < -1.4 or hi > 1.3 or h.is_empty() or h.position.y - fl < 3.0: wrong.append(b)
	check("nothing_floats", wrong.is_empty(), str(wrong))


func _strip() -> void:
	var sp := g.get_world_3d().direct_space_state
	var L: float = (strip[0] as Vector2).distance_to(strip[1])
	var hit := []
	var s := 0.0
	while s <= L:
		for k in 7:
			var p := Airfield.on_runway(s / L, (k - 3) / 3.0 * (float(strip[2]) * 0.5 - 0.5), strip)
			var gy := Terrain.ground(p.x, p.y)
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, gy + 30.0, p.y), Vector3(p.x, gy - 1.0, p.y), 0xFFFFFFFF))
			if h.is_empty() or absf(h.position.y - gy) > 0.15: hit.append("%.0f m: %s" % [s, "nothing" if h.is_empty() else "%.2f %s" % [h.position.y - gy, h.collider.name]])
		s += 4.0
	check("strip_free", hit.is_empty(), "%.0f m; %d %s" % [L, hit.size(), hit.slice(0, 6)])
	var ends := 0
	for k in 2:
		var q := Airfield.on_runway(float(k), (float(strip[2]) * 0.5 + 5.0) * float(fd.side), strip)
		for b: StaticBody3D in g.find_children("*", "StaticBody3D", true, false):
			if flat(b.global_position).distance_to(q) < 1.0:
				ends += 1
				break
	check("boards", ends == 2)
	# over the ends: nothing in the way of a shallow approach (1 in 7; a mapped building stands 50 m before the east end of Stoke)
	var low := []
	for e in 2:
		var d: Vector2 = ((strip[1 - e] as Vector2) - (strip[e] as Vector2)).normalized()
		for o in [-6.0, 0.0, 6.0]:
			var a: Vector2 = strip[e] + Vector2(-d.y, d.x) * o
			var far := a - d * 400.0
			var y := Terrain.ground(a.x, a.y)
			var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(a.x + d.x * 20.0, y + 1.2, a.y + d.y * 20.0), Vector3(far.x, y + 61.0, far.y), 0xFFFFFFFF))
			if not h.is_empty(): low.append("end %d: %s at %.0f m, %.0f m high" % [e, h.collider.name, flat(h.position).distance_to(a), h.position.y - y])
	check("approach_free", low.is_empty(), str(low))


## A box as wide as the widest wings (11.4 m) and two metres high goes along every taxiway.
func _taxi() -> void:
	var sp := g.get_world_3d().direct_space_state
	var hit := []
	var q := PhysicsShapeQueryParameters3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(11.4, 2.0, 3.0)
	q.shape = bx
	q.collision_mask = 0xFFFFFFFF
	for w: Array in fd.taxi:
		for i in w.size() - 1:
			var a: Vector2 = w[i]
			var b: Vector2 = w[i + 1]
			var m := int(a.distance_to(b) / 2.0) + 1
			for k in m + 1:
				var p := a.lerp(b, float(k) / m)
				var yaw := atan2(b.x - a.x, b.y - a.y)
				var top := -INF
				for c in [-5.7, 0.0, 5.7]: top = maxf(top, Terrain.ground(p.x + cos(yaw) * c, p.y - sin(yaw) * c))
				q.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, top + 1.35, p.y))
				for h in sp.intersect_shape(q, 4): hit.append("%s at %s" % [h.collider.name, p.round()])
	check("taxiways_clear", hit.is_empty(), "%d %s" % [hit.size(), hit.slice(0, 5)])


func _walk_to(a: RigidBody3D, side := -1.0) -> void:
	var p: Vector3 = a.global_transform * Vector3(1.9 * side, 0.0, -1.2)
	ce.start_on_foot(Vector3(p.x, maxf(Terrain.ground(p.x, p.z), a.global_position.y) + 0.1, p.z), 0.0)


func _in_and_out() -> void:
	for id in mine:
		var a: RigidBody3D = air.fleet[id].node
		for side in [-1.0, 1.0]:
			_walk_to(a, side)
			await secs(1.0)
			await press("enter_car")
			await secs(3.0)
			var got: bool = air.me == a
			await press("enter_car")
			await secs(3.0)
			var p: Vector3 = g.player.global_position
			var fine: bool = got and ce.state == ce.FOOT and air.me == null and p.distance_to(a.global_position) < 5.0 and absf(p.y - Terrain.ground(p.x, p.z)) < 0.9 and a.damage == 0.0
			if not fine or id == mine[0]: check("in_and_out_%s_%s" % [id, "right" if side < 0 else "left"], fine, "in %s, he %.1f m from it, %.2f over the ground" % [got, p.distance_to(a.global_position), p.y - Terrain.ground(p.x, p.z)])
		await secs(0.5)
	check("in_and_out", true, "%d aircraft tried from both sides" % mine.size())


func _fly(id: String, e: int) -> void:
	# a whole one on its stand, then he sits in it at the end of the strip
	ce.start_on_foot(Vector3(fd.arrive.x, Terrain.ground(fd.arrive.x, fd.arrive.y) + 0.1, fd.arrive.y), 0.0)
	air.send_home(id)
	await secs(1.5)
	var a: RigidBody3D = air.fleet[id].node
	if a == null:
		check("fly_" + id, false, "not there")
		return
	ce.start_in_boat(a)
	await secs(0.3)
	var A: Vector2 = strip[e]
	var B: Vector2 = strip[1 - e]
	var L := A.distance_to(B)
	var d := (B - A).normalized()
	var what := "%s_%s" % [a.style, fd.boards[e].trim_prefix("board_")]
	var s0 := A + d * 6.0
	a.place(Vector3(s0.x, Terrain.ground(s0.x, s0.y) + 0.05, s0.y), Vector3(d.x, 0, d.y))
	await secs(1.0)
	if a.is_heli():
		Input.action_press("air_power")
		await secs(8.0)
		Input.action_release("air_power")
		check("up_" + what, a.agl > 8.0 and a.damage == 0.0, "%.0f m" % a.agl)
		var q := B - d * 30.0
		a.place_flying(Vector3(q.x, Terrain.ground(q.x, q.y) + 18.0, q.y), Vector3(d.x, 0, d.y), 0.0)
		Input.action_press("air_less")
		await secs(14.0)
		Input.action_release("air_less")
		check("down_" + what, a.on_ground and a.damage == 0.0 and a.global_transform.basis.y.y > 0.97, "damage %.0f" % a.damage)
	else:
		var from: Vector3 = a.global_position
		Input.action_press("air_power")
		var t := 0.0
		var off := -1.0
		while t < 50.0 and a.agl < 60.0:
			await physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			if a.airspeed > 25.0: Input.action_press("air_up", 0.45)
			if off < 0.0 and a.agl > 2.0: off = from.distance_to(a.global_position)
		Input.action_release("air_up")
		Input.action_release("air_power")
		check("up_" + what, a.agl >= 60.0 and a.damage == 0.0 and off > 0.0 and off < L - 20.0, "up after %.0f of %.0f m, damage %.0f" % [off, L, a.damage])
		var e0 := A - d * 480.0
		var base := Terrain.ground(A.x, A.y)
		a.place_flying(Vector3(e0.x, base + 42.0, e0.y), Vector3(d.x, 0, d.y), 36.0)
		a.auto_input = true
		var sink := [-1.0]
		var felt := func(x: float) -> void: if sink[0] < 0.0: sink[0] = x
		a.touched_down.connect(felt)
		t = 0.0
		var touch := -1.0
		while t < 90.0 and not (a.on_ground and a.airspeed < 1.0):
			await physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			var along: float = (flat(a.global_position) - A).dot(d)
			var to := A + d * (along + 200.0)
			var f: Vector3 = a.fwd()
			f.y = 0.0
			a.stick.x = clampf(f.normalized().signed_angle_to(Vector3(to.x - a.global_position.x, 0, to.y - a.global_position.z).normalized(), Vector3.UP) * 1.6, -0.6, 0.6)
			a.stick.y = clampf((base + maxf(0.0, (60.0 - along) * 0.09) - a.global_position.y) * 0.05, -0.49, 0.4) if a.agl > 8.0 else 0.0
			a.lever = clampf((33.0 - a.airspeed) * 0.1 + 0.15, 0.0, 0.8) if a.agl > 8.0 else 0.0
			a.brake_in = 1.0 if a.on_ground else 0.0
			if touch < 0.0 and a.on_ground: touch = along
		a.auto_input = false
		a.touched_down.disconnect(felt)
		var p2 := flat(a.global_position) - A
		check("down_" + what, a.on_ground and a.damage == 0.0 and sink[0] < 3.0 and touch > 0.0 and p2.dot(d) < L and absf(p2.cross(d)) < float(strip[2]) * 0.5,
			"touched %.0f m in at %.1f m/s, stopped %.0f of %.0f m along, %.1f m beside the middle, damage %.0f" % [touch, sink[0], p2.dot(d), L, p2.cross(d), a.damage])
	await secs(0.5)
	await press("enter_car")
	await secs(3.0)
	var pp: Vector3 = g.player.global_position
	check("out_there_" + what, ce.state == ce.FOOT and air.me == null and absf(pp.y - Terrain.ground(pp.x, pp.z)) < 0.5, "%.2f over the ground" % (pp.y - Terrain.ground(pp.x, pp.z)))
	air.send_home(id)
