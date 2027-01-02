extends SceneTree
## Headless test of the aircraft (scripts/aircraft.gd) on a flat field off the map: models, standing still, take-off, climb, a
## whole circuit with a landing, hands off, stall with its warning and recovery, hard landing, crash into a wall, the
## helicopter's hover, run and landing, getting-out places. The joining up with the game is tools/air_game_test.gd.
##   godot --headless --path . --fixed-fps 60 --script res://tools/air_test.gd [-- <part>]

const Aircraft = preload("res://scripts/aircraft.gd")
const AircraftModel = preload("res://scripts/aircraft_model.gd")
const Layers = preload("res://scripts/layers.gd")
const O := Vector3(-20000.0, 0.0, -20000.0)

var fails := 0
var world: Node3D
var hz := 120.0


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(4000.0, true, true, true).timeout
	print("TEST air FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok: fails += 1


func wait_s(t: float) -> void:
	for i in int(t * hz): await physics_frame


func box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Layers.WORLD
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	world.add_child(b)
	b.global_position = at
	return b


func make(style: String, at := Vector3.ZERO, yaw := 0.0) -> RigidBody3D:
	var a: RigidBody3D = Aircraft.spawn(world, style, O + at, yaw, "estuary", "KT-00")
	a.auto_input = true
	return a


## Flies towards a heading and a height: what a careful beginner would do with stick and lever.
func steer(a: RigidBody3D, to: Vector3, h: float) -> void:
	var d := to - a.global_position
	d.y = 0.0
	var f: Vector3 = a.fwd()
	f.y = 0.0
	var ang := f.normalized().signed_angle_to(d.normalized(), Vector3.UP)
	a.stick.x = clampf(ang * 1.4, -0.8, 0.8)
	a.stick.y = clampf((h - a.agl) * 0.05, -0.6, 0.7)


func _run() -> void:
	hz = float(Engine.physics_ticks_per_second)
	world = Node3D.new()
	root.add_child(world)
	await process_frame
	box(O + Vector3(0, -5, 0), Vector3(9000, 10, 9000))
	var only := ""
	for x in OS.get_cmdline_user_args(): only = x if not x.begins_with("--") else only
	for p in ["looks", "standing", "takeoff", "circuit", "hands_off", "stall", "hard", "wreck", "wall", "heli", "heli_far"]:
		if only == "" or only == p: await call("t_" + p)
	print("TEST air %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func t_looks() -> void:
	for s in AircraftModel.STYLES:
		var m := AircraftModel.build(s, "marsh", "KT-01")
		var tris := [0, 0, 0]
		for i in 3:
			for mi: MeshInstance3D in (m.lods[i] as Node3D).find_children("*", "MeshInstance3D", true, false):
				for k in mi.mesh.get_surface_count(): tris[i] += (mi.mesh.surface_get_arrays(k)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
		check("model_" + s, m.from_glb and tris[0] <= 25000 and tris[1] < tris[0] and tris[2] < tris[1], "triangles %s" % [tris])
		var need := ["rotor", "trotor", "stick_l"] if s == "turnstone" else ["prop", "prop_disc", "ail_l", "ail_r", "elev", "rudder", "flap_l", "wheel_l", "wheel_n", "leg_n", "nd_speed", "nd_att"]
		var gone := need.filter(func(n): return not m.move.has(n))
		check("parts_" + s, gone.is_empty(), str(gone))
		(m.root as Node).free()


func t_standing() -> void:
	var i := 0
	for s in AircraftModel.STYLES:
		var a := make(s, Vector3(i * 40.0, 0, 0))
		i += 1
		a.auto_input = false
		await wait_s(4.0)
		check("stands_" + s, absf(a.global_position.y) < 0.12 and a.global_transform.basis.y.y > 0.995 and a.freeze and a.damage == 0.0,
			"y %.3f up %.4f frozen %s" % [a.global_position.y, a.global_transform.basis.y.y, a.freeze])
		var e: Array = a.exit_spot()
		check("exit_spot_" + s, not e.is_empty() and absf(e[0].y) < 0.1 and a.gap(e[0]) < 2.5 and a.boardable(), str(e))
		a.queue_free()
	# on a slope of 6 degrees it neither rolls nor slides away
	var hill := box(O + Vector3(0, -5, 300), Vector3(120, 10, 120))
	hill.rotation.x = deg_to_rad(6.0)
	hill.position.y += 2.5
	for s in ["dunlin", "turnstone"]:
		var a := make(s, Vector3(0, 9, 300))
		a.global_position.y = 2.5 + 0.4
		a.auto_input = false
		await wait_s(3.0)
		var p: Vector3 = a.global_position
		await wait_s(4.0)
		check("holds_on_slope_" + s, a.global_position.distance_to(p) < 0.05, "%.3f m" % a.global_position.distance_to(p))
		a.queue_free()
	hill.queue_free()


func t_takeoff() -> void:
	for s in ["dunlin", "whimbrel"]:
		for pull in [true, false]:
			var a := make(s, Vector3(0, 0, -3500))
			await wait_s(0.5)
			a.lever = 1.0
			var up_at := -1.0
			var t := 0.0
			var warned := false
			while t < 40.0:
				await physics_frame
				t += 1.0 / hz
				a.stick.y = 0.5 if pull and a.airspeed > float(a.stats().stall) * 1.15 else 0.0
				if up_at < 0.0 and a.agl > 2.0: up_at = a.global_position.z - (O.z - 3500.0)
				if up_at > 0.0: warned = warned or a.stalled
				if a.agl > 60.0: break
			check("takeoff_%s_%s" % [s, "pulled" if pull else "hands_off"], up_at > 60.0 and up_at < (420.0 if pull else 700.0) and not a.stalled and not warned and a.damage == 0.0 and (a.agl > 55.0 or not pull),
				"off the ground after %.0f m, at %.0f m after %.0f s, %.0f m/s" % [up_at, a.agl, t, a.airspeed])
			a.queue_free()


func t_circuit() -> void:
	for s in ["dunlin", "whimbrel"]:
		var a := make(s, Vector3(0, 0, -1500))
		await wait_s(0.5)
		var pts := [Vector3(0, 0, 900), Vector3(1100, 0, 900), Vector3(1100, 0, -2900), Vector3(0, 0, -2900)]
		a.lever = 1.0
		var t := 0.0
		var i := 0
		var top := 0.0
		var off := 0.0
		var stalls := 0
		while t < 260.0 and i < 4:
			await physics_frame
			t += 1.0 / hz
			var d: Vector3 = (O + (pts[i] as Vector3) - a.global_position) * Vector3(1, 0, 1)
			if a.airspeed > 28.0 or a.agl > 3.0: steer(a, O + pts[i], 120.0)
			else: a.stick = Vector2.ZERO
			a.lever = 1.0 if a.agl < 90.0 else 0.62
			top = maxf(top, a.airspeed)
			if a.stalled: stalls += 1
			off = maxf(off, a.agl)
			if d.length() < 330.0: i += 1
		check("circuit_" + s, i == 4 and stalls == 0 and off < 160.0, "round in %.0f s, top %.0f m/s, highest %.0f m" % [t, top, off])
		# down the middle line: power back, a gentle dive, then hands off for the last metres
		var sink := [0.0]
		a.touched_down.connect(func(x: float) -> void: if sink[0] == 0.0: sink[0] = x)
		var land_z := 0.0
		var t0 := t
		while t < t0 + 120.0:
			await physics_frame
			t += 1.0 / hz
			var z: float = a.global_position.z - O.z
			var ahead := O + Vector3(0, 0, z + 250.0)
			steer(a, ahead, 0.0)
			var glide := maxf(0.0, (-1100.0 - z) * 0.075)
			if "--trace" in OS.get_cmdline_user_args() and a.agl < 30.0 and int(t * hz) % 60 == 0: print("  %.1f z %.0f h %.1f V %.1f vy %.2f pitch %.2f alpha %.2f lever %.2f sy %.2f stalled %s" % [t, z, a.agl, a.airspeed, a.linear_velocity.y, a.pitch, a.alpha, a.lever, a.stick.y, a.stalled])
			if a.on_ground:
				a.stick.y = 0.0
				a.lever = 0.0
				a.brake_in = 1.0 if a.airspeed < 28.0 else 0.0
				if land_z == 0.0: land_z = z
				if a.airspeed < 0.5: break
			else:
				a.stick.y = clampf((glide - a.agl) * 0.04, -0.5, 0.3) if a.agl > 9.0 else 0.0
				a.lever = clampf((34.0 - a.airspeed) * 0.12 + 0.12, 0.0, 0.8) if a.agl > 9.0 else 0.0
		check("landing_" + s, a.on_ground and a.airspeed < 0.6 and a.damage == 0.0 and sink[0] < 2.6 and absf(a.global_position.x - O.x) < 25.0,
			"touched at %.1f m/s down, rolled %.0f m, %.0f m beside the line, damage %.0f" % [sink[0], a.global_position.z - O.z - land_z, a.global_position.x - O.x, a.damage])
		a.queue_free()


func t_hands_off() -> void:
	var a := make("dunlin")
	a.place_flying(O + Vector3(0, 200, 0), Vector3.BACK, 45.0)
	a.stick = Vector2(1.0, 0.4)
	await wait_s(4.0)
	var b0: float = a.bank
	a.stick = Vector2.ZERO
	a.lever = 0.7
	await wait_s(5.0)
	var h: float = a.agl
	await wait_s(20.0)
	check("hands_off_levels", b0 > 0.6 and absf(a.bank) < 0.03 and absf(a.agl - h) < 25.0 and not a.stalled, "bank %.2f then %.3f, height %.0f to %.0f m" % [b0, a.bank, h, a.agl])
	var s: float = a.airspeed
	check("cruise_speed", s > 45.0 and s < 60.0, "%.1f m/s at 70%% power" % s)
	a.lever = 1.0
	await wait_s(25.0)
	check("top_speed", a.airspeed > 52.0 and a.airspeed < 62.0, "%.1f m/s" % a.airspeed)
	# a full turn: how wide, how much height is lost
	a.lever = 0.8
	h = a.agl
	var p: Vector3 = a.global_position
	var far := 0.0
	var turned := 0.0
	var t := 0.0
	var y0 := atan2(a.fwd().x, a.fwd().z)
	while turned < TAU and t < 60.0:
		a.stick.x = 1.0
		await physics_frame
		t += 1.0 / hz
		var y1 := atan2(a.fwd().x, a.fwd().z)
		turned += absf(wrapf(y1 - y0, -PI, PI))
		y0 = y1
		far = maxf(far, a.global_position.distance_to(p))
	check("steep_turn", t < 40.0 and a.agl > h - 60.0 and not a.stalled, "round in %.0f s, %.0f m across, height %+.0f m" % [t, far, a.agl - h])
	a.queue_free()


func t_stall() -> void:
	for s in ["dunlin", "whimbrel"]:
		var a := make(s)
		a.place_flying(O + Vector3(0, 400, 0), Vector3.BACK, 40.0)
		a.lever = 0.0
		var log := {"warn": -1.0, "stall": -1.0}
		var t := 0.0
		var v_warn := 0.0
		var v_stall := 0.0
		while t < 40.0 and log.stall < 0.0:
			a.stick = Vector2(0, 1.0)
			await physics_frame
			t += 1.0 / hz
			if log.warn < 0.0 and a.stall_warning:
				log.warn = t
				v_warn = a.airspeed
			if a.stalled:
				log.stall = t
				v_stall = a.airspeed
		check("stall_warns_first_" + s, log.warn > 0.0 and log.stall > log.warn + 0.7, "warned at %.1f m/s, stalled at %.1f m/s %.1f s later" % [v_warn, v_stall, log.stall - log.warn])
		var h: float = a.agl
		a.stick = Vector2.ZERO
		a.lever = 1.0
		var low := h
		t = 0.0
		while t < 15.0:
			await physics_frame
			t += 1.0 / hz
			low = minf(low, a.agl)
			if not a.stalled and a.linear_velocity.y > -0.5 and t > 1.0: break
		check("stall_recovers_" + s, not a.stalled and h - low < 90.0, "lost %.0f m, flying again after %.1f s at %.0f m/s" % [h - low, t, a.airspeed])
		# power off and hands off: no stall, it comes down by itself and lands soft enough
		a.place_flying(O + Vector3(0, 60, 0), Vector3.BACK, 35.0)
		a.lever = 0.0
		a.stick = Vector2.ZERO
		var sink := [-1.0]
		a.touched_down.connect(func(x: float) -> void: if sink[0] < 0.0: sink[0] = x)
		t = 0.0
		var st := false
		while t < 90.0 and sink[0] < 0.0:
			await physics_frame
			t += 1.0 / hz
			st = st or a.stalled
		await wait_s(1.0)
		check("sinks_softly_" + s, not st and sink[0] >= 0.0 and a.damage == 0.0, "down after %.0f s at %.1f m/s, damage %.0f" % [t, sink[0], a.damage])
		a.queue_free()


func t_hard() -> void:
	# pushed at the ground: damage; the harder the more, and a dive is a wreck
	var got := []
	for v in [Vector3(0, -5.5, 30), Vector3(0, -9, 30), Vector3(0, -25, 40)]:
		var a := make("dunlin")
		a.place_flying(O + Vector3(0, 4.0, -500), Vector3.BACK, 30.0)
		a.assist = false
		a.lever = 0.0
		a.stick.y = -1.0
		a.linear_velocity = v
		await wait_s(4.0)
		got.append(a.damage)
		check("lies_still_after_%d" % int(-v.y), is_finite(a.global_position.y) and a.global_position.y > -1.0 and a.global_position.y < 6.0, "y %.2f" % a.global_position.y)
		a.queue_free()
	check("hard_landings", got[0] > 3.0 and got[0] < 70.0 and got[1] > got[0] and got[2] >= 100.0, str(got))


## Flown into the ground at speed: no bounce, no gliding on burnt out; it lies still within seconds.
func t_wreck() -> void:
	for s in ["dunlin", "whimbrel", "turnstone"]:
		for v in [Vector3(0, -30, 55), Vector3(0, -40, 35), Vector3(8, -18, 20)]:
			var a := make(s)
			a.place_flying(O + Vector3(0, 8.0, -500), Vector3.BACK, 30.0)
			a.assist = false
			a.lever = 1.0 if s != "turnstone" else 0.0
			a.linear_velocity = v * (1.0 if s != "turnstone" else 1.5)
			var t := 0.0
			while t < 5.0 and not a.wrecked:
				await physics_frame
				t += 1.0 / hz
			var was: bool = a.wrecked
			var top := 0.0
			t = 0.0
			while t < 40.0 and a.airspeed > 0.4:
				await physics_frame
				t += 1.0 / hz
				top = maxf(top, a.global_position.y)
			await wait_s(1.0)
			check("wreck_lies_still_%s_%d" % [s, int(-v.y)], was and t < 7.0 and top < 4.5 and a.airspeed < 0.4 and a.global_position.y > -1.5, "wrecked %s, after %.1f s, at most %.1f m up, up %.2f" % [was, t, top, a.global_transform.basis.y.y])
			a.queue_free()


func t_wall() -> void:
	var w := box(O + Vector3(0, 10, 300), Vector3(60, 60, 4))
	var a := make("whimbrel")
	a.place_flying(O + Vector3(0, 12, 120), Vector3.BACK, 45.0)
	var said := [0]
	a.wrecked_now.connect(func() -> void: said[0] += 1)
	await wait_s(8.0)
	check("wall_wrecks", a.wrecked and said[0] == 1 and a.global_position.z < O.z + 300.0, "damage %.0f, z %.0f" % [a.damage, a.global_position.z - O.z])
	a.lever = 1.0
	await wait_s(2.0)
	check("wreck_has_no_engine", a.rpm < 0.5 and a.airspeed < 3.0 and not a.boardable(), "rpm %.2f" % a.rpm)
	# a tap at walking pace while taxiing does nothing
	var b := make("dunlin", Vector3(0, 0, 290))
	b.lever = 0.12
	await wait_s(8.0)
	check("taxi_tap_harmless", b.damage < 1.0, "damage %.1f at %.1f m/s" % [b.damage, b.airspeed])
	# lying on its back is a wreck
	var c := make("dunlin", Vector3(200, 0, 0))
	c.global_transform = Transform3D(Basis(Vector3.BACK, PI), O + Vector3(200, 2.5, 0))
	await wait_s(6.0)
	check("on_its_back", c.wrecked)
	for n in [w, a, b, c]: n.queue_free()


func t_heli() -> void:
	var a := make("turnstone")
	a.lever = 1.0
	var t := 0.0
	while a.agl < 20.0 and t < 20.0:
		await physics_frame
		t += 1.0 / hz
	check("heli_lifts", a.agl >= 20.0 and t > 2.0, "20 m after %.1f s" % t)
	a.lever = 0.0
	await wait_s(3.0)
	var p: Vector3 = a.global_position
	await wait_s(10.0)
	check("heli_hovers", a.global_position.distance_to(p) < 3.0, "moved %.2f m in 10 s" % a.global_position.distance_to(p))
	var y0: float = atan2(a.fwd().x, a.fwd().z)
	a.stick.x = 1.0
	await wait_s(1.0)
	a.stick.x = 0.0
	var dy := wrapf(atan2(a.fwd().x, a.fwd().z) - y0, -PI, PI)
	check("heli_turns_left", dy > 0.5, "%.2f rad in a second" % dy)
	a.lever = -1.0
	var sink := [-1.0]
	a.touched_down.connect(func(x: float) -> void: if sink[0] < 0.0: sink[0] = x)
	t = 0.0
	while sink[0] < 0.0 and t < 40.0:
		await physics_frame
		t += 1.0 / hz
	a.lever = 0.0
	await wait_s(2.0)
	check("heli_lands", sink[0] >= 0.0 and sink[0] < 2.0 and a.damage == 0.0 and a.on_ground and a.airspeed < 0.2, "%.1f m/s down after %.0f s, up %.3f" % [sink[0], t, a.global_transform.basis.y.y])
	a.queue_free()


func t_heli_far() -> void:
	var a := make("turnstone")
	a.place_flying(O + Vector3(0, 60, -2000), Vector3.BACK, 1.0)
	a.stick.y = -1.0
	await wait_s(25.0)
	var v: float = a.airspeed
	check("heli_speed", v > 42.0 and v < 56.0 and absf(a.agl - 60.0) < 8.0, "%.0f m/s at %.0f m" % [v, a.agl])
	a.stick.x = 1.0
	await wait_s(3.0)
	check("heli_banks", a.bank > 0.3 and absf(a.agl - 60.0) < 14.0, "bank %.2f, %.0f m" % [a.bank, a.agl])
	a.stick = Vector2.ZERO
	await wait_s(26.0)
	check("heli_stops_by_itself", a.airspeed < 1.5, "%.1f m/s" % a.airspeed)
	# the engine gone at 60 m: it comes down turning, hard, but not like a stone
	a.damage = 100.0
	a._wreck()
	var worst := 0.0
	for i in int(12.0 * hz):
		await physics_frame
		worst = maxf(worst, -a.linear_velocity.y)
	check("heli_falls_slowly", worst < 22.0 and a.agl < 3.0, "at most %.1f m/s down" % worst)
	a.queue_free()
