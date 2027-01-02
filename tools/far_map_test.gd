extends SceneTree
## The simple map that is always loaded (scripts/far_map.gd) and the tiles from the air (air.gd full_reach()).
##   godot --headless --path . --script res://tools/far_map_test.gd -- map|fly|drive      (own APPDATA; real time, not --fixed-fps)
const FarMap = preload("res://scripts/far_map.gd")
var g
var bad := 0
var gaps := 0                      # frames in which a square had no ground, or two
var frames := 0
var mode := "map"


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	if not ok: bad += 1
	print("TEST far_map_%s %s %s" % [what, "PASS" if ok else "FAIL", more])


func look() -> void:
	frames += 1
	if not g.far_map.wrong().is_empty(): gaps += 1


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--"): mode = a
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g._auto_done = true
	g.wanted.enabled = false
	if mode == "map": await _map()
	elif mode == "fly": await _fly()
	else: await _drive()
	check(mode + "_one_ground_everywhere", gaps == 0 and frames > 100, "%d of %d frames" % [gaps, frames])
	print("TEST far_map_", mode, " ", "ALL PASS" if bad == 0 else "%d FAILED" % bad)
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(0 if bad == 0 else 1)


func start(p: Vector2) -> void:
	g._start_at(p, "test")
	while g.waiting_spawn:
		await process_frame
		if g.far_map.ready_now: look()


func _map() -> void:
	var size := FileAccess.open(FarMap.FILE, FileAccess.READ).get_length()
	check("file_small", size < 25 * 1048576, "%.1f MB" % (size / 1048576.0))
	var d: Dictionary = FarMap.read()
	check("file_reads", not d.is_empty())
	var n := 0
	for key in g.index:
		if String(key).count("_") == 1 and not d.tiles.has(key): n += 1
	check("every_tile", n == 0, "%d missing" % n)
	# the heights agree with the survey, woods and water aside
	var h: PackedFloat32Array = (d.h as PackedByteArray).to_float32_array()
	var off := 0
	var of := 0
	for k in 4000:
		var a := (k * 7919) % int(d.hw)
		var b := (k * 104729) % int(d.hh)
		var x: float = d.i0 * 1000.0 + a * 20.0
		var z: float = d.j0 * 1000.0 + b * 20.0
		var y := Terrain.height(x, z)
		if Terrain.tile(floori(x / 1000.0), floori(z / 1000.0)).is_empty() or y < 2.0: continue
		of += 1
		if absf(h[b * int(d.hw) + a] - y) > 1.0: off += 1
	check("heights", of > 500 and off < of * 0.25, "%d of %d points more than 1 m off (woods stand higher)" % [off, of])
	var t := Time.get_ticks_msec()
	while not g.far_map.ready_now and Time.get_ticks_msec() - t < 30000: await process_frame
	check("loaded", g.far_map.ready_now, "%d ms after the start, made in %d ms on a worker, %.1f MB on the graphics card" % [Time.get_ticks_msec(), g.far_map.took, g.far_map.bytes / 1048576.0])
	check("memory", g.far_map.bytes < 60 * 1048576)
	await start(Vector2(-1650, -250))
	await g._await_models()
	for i in 20: await process_frame
	look()
	var left := 0
	for key in g.far_map._from:
		var e: Dictionary = g.far_map._from[key]
		if e.full and e.blocks.any(func(b): return b.visible): left += 1
	check("blocks_gone_with_models_in", left == 0, "%d tiles" % left)
	check("same_radius_on_the_ground", g._full_r() == g.load_r and not g.traffic.resting and not g.pedestrians.resting)
	# somewhere else, and back
	for p in [Vector2(12945, -7190), Vector2(1500, 600)]: await start(p)
	# without the file's right version: the bare ground as before
	g.far_map._failed = true
	for i in 3: await process_frame
	check("falls_back", g.far_map == null and g._far_parts.size() > 10)


func _place(n: RigidBody3D, p: Vector3, v: Vector3) -> void:
	n.global_position = p
	n.linear_velocity = v
	n.airspeed = v.length()
	n.agl = p.y - maxf(Terrain.height(p.x, p.z), g.water_level)
	n.on_ground = false


## Flown on rails: 50 m/s at 400 m, then down at two rates; the tiles under and before him have to be there in time.
func _fly() -> void:
	var at := Vector2(-1000, 2550)
	var f: Dictionary = g.air.fleet.trainer_1
	f.pos = Vector3(at.x, Terrain.height(at.x, at.y) + 0.5, at.y)
	f.away = true
	await start(at)
	while f.node == null: await process_frame
	var n: RigidBody3D = f.node
	g.car_entry.start_in_boat(n)
	await process_frame
	await physics_frame
	n.set_physics_process(false)
	n.freeze = true
	for plan: Array in [["gentle", 5.0, 45.0], ["quick", 12.0, 50.0], ["dive", 25.0, 65.0]]:
		var p := Vector3(at.x, 0, at.y)
		p.y = Terrain.height(p.x, p.z) + 400.0
		var v := Vector3(-0.15, 0, -1).normalized() * 50.0
		if plan[0] == "quick": v = Vector3(1, 0, 0.1).normalized() * 50.0
		var t := 0.0
		var started := 0
		var last := Time.get_ticks_usec()
		var keys := {}
		for key in g.tiles: keys[key] = true
		while t < 30.0:
			await process_frame
			var now := Time.get_ticks_usec()
			var dt := (now - last) / 1e6
			last = now
			t += dt
			p += v * dt
			p.y = maxf(Terrain.height(p.x, p.z), g.water_level) + 400.0
			_place(n, p, v)
			look()
			if t > 1.0:
				for key in g.tiles:
					if not keys.has(key): started += 1
			for key in g.tiles: keys[key] = true
		check(plan[0] + "_none_started_high", started == 0, "%d" % started)
		check(plan[0] + "_streets_empty", g.traffic.resting and g.pedestrians.resting and g.pedestrians.walker_count() == 0)
		# down
		var h := 400.0
		var fwd := v.normalized() * float(plan[2])
		t = 0.0
		var late := 0.0
		var first := -1.0
		while h > 3.0:
			await process_frame
			var now := Time.get_ticks_usec()
			var dt := (now - last) / 1e6
			last = now
			t += dt
			h -= plan[1] * dt
			p += fwd * dt
			p.y = maxf(Terrain.height(p.x, p.z), g.water_level) + h
			_place(n, p, fwd + Vector3.DOWN * plan[1])
			look()
			if first < 0.0 and g.jobs > 0: first = h
			var q := p + fwd * 3.0
			if h < 60.0 and ((g.index.has(g.air._key(p)) and not g.air.ground_ready(p)) or (g.index.has(g.air._key(q)) and not g.air.ground_ready(q))): late += dt
		check(plan[0] + "_solid_in_time", late < 0.5 or plan[0] == "dive", "first tile begun at %.0f m, %.1f s below 60 m without the ground here or 3 s on" % [first, late])
		check(plan[0] + "_streets_back", not g.traffic.resting and not g.pedestrians.resting)
		at = Vector2(p.x, p.z)


## A fast drive over unfinished squares: still one ground, and nothing of the air's rules.
func _drive() -> void:
	await start(Vector2(1500, 600))
	var p: Vector3 = g.car.global_position
	g.car.freeze = true
	var last := Time.get_ticks_usec()
	var t := 0.0
	while t < 40.0:
		await process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1e6
		last = now
		t += dt
		p.x += 60.0 * dt
		p.y = Terrain.height(p.x, p.z) + 1.0
		g.car.global_position = p
		look()
	check("drive_radius", g._full_r() == g.load_r)