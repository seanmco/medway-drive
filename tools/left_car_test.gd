extends SceneTree
## Headless test of the car he leaves behind when he flies (main.gd _hold_parked_car, traffic.gd _put).
##   godot --headless --path . --fixed-fps 60 --script res://tools/left_car_test.gd -- <rochester|stoke|farthing>
## 1. Traffic is never put on the road where his empty car stands: it was pushed through the road and fell under the map.
## 2. He flies 6 km off until the ground under his car has gone, comes back and lands: the car stands where it was, awake.
##    The same for a car left on a road some hundred metres from the airfield.
## Set APPDATA to an empty folder first.

const Airfield = preload("res://scripts/airfield.gd")
const SaveGame = preload("res://scripts/savegame.gd")

var g: Node3D
var c: RigidBody3D
var bad := 0
var field := "stoke"


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST left_car_%s_%s %s %s" % [field, n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	SaveGame.path = "user://left_car_save.json"
	_run.call_deferred()


func secs(t: float) -> void:
	for i in int(t * Engine.physics_ticks_per_second): await physics_frame


func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty(): field = OS.get_cmdline_user_args()[0]
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.daynight.frozen = true
	g.wanted.enabled = false
	g.menus.start_flying(field)
	while g.waiting_spawn: await process_frame
	await secs(3.0)
	c = g.car
	await _traffic()
	await _away("at_the_start")
	# some other road, not under the aircraft
	var p: Vector2 = Airfield.FIELDS[field].start
	for k in 8:
		var q := p + Vector2.from_angle(TAU * k / 8.0) * 600.0
		if g.snap_car_to_road(q, 4) and Vector2(c.global_position.x, c.global_position.z).distance_to(p) > 400.0: break
	g.traffic.clear()
	await secs(3.0)
	await _away("elsewhere")
	print("TEST left_car_%s %s (%d failed)" % [field, "PASS" if bad == 0 else "FAIL", bad])
	SaveGame.delete_save()
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)


## traffic.gd's own _put() is asked again and again for a car on the very piece of road where his car stands, both ways.
func _traffic() -> void:
	var tr = g.traffic
	var home: Transform3D = c.global_transform
	var people = tr._people_cb
	tr._people_cb = Callable()      # nobody near who would forbid it
	tr._pn = 0
	tr.resting = true               # none but those asked for here
	var off: Vector3 = home.origin - g.player.global_position
	for turn in 2:                  # he looks the other way
		g.car_entry.start_on_foot(g.player.global_position, atan2(off.x, off.z) + PI * turn)
		g._snap_camera()
		await secs(0.5)
		if not tr._in_view(home.origin, g.player.global_position): break
	var put := 0
	var under := 0
	var worst := 0.0
	for n in 36:
		tr.clear()
		c.global_transform = home
		c.linear_velocity = Vector3.ZERO
		c.angular_velocity = Vector3.ZERO
		await secs(0.3)
		var f: Vector3 = c.fwd() * (1.0 if n % 2 == 0 else -1.0)
		var s: Dictionary = tr.seg_near(Vector2(home.origin.x, home.origin.z), Vector2(f.x, f.z), 30.0)
		var L: float = (s.a as Vector2).distance_to(s.b)
		if not tr._put(s, clampf(s.frac + ((n / 2) % 9 - 4) / L, 0.0, 1.0), g.player.global_position): continue
		put += 1
		await secs(2.0)
		worst = maxf(worst, c.global_position.distance_to(home.origin))
		if c.global_position.y < home.origin.y - 1.5: under += 1
	check("no_traffic_on_it", put == 0 and not tr._in_view(home.origin, g.player.global_position), "put there %d times of 36, car under the ground %d times, moved %.1f m at most" % [put, under, worst])
	# ... but there is still traffic further along that road
	var far := 0
	for n in 20:
		tr.clear()
		await physics_frame
		var at := Vector2(home.origin.x, home.origin.z) + Vector2.from_angle(TAU * n / 20.0) * 60.0
		var s: Dictionary = tr.seg_near(at, Vector2(1, 0), 60.0)
		if not s.is_empty() and tr._put(s, s.frac, g.player.global_position): far += 1
	check("traffic_near_it", far > 0, "%d of 20" % far)
	tr.clear()
	c.global_transform = home
	c.linear_velocity = Vector3.ZERO
	c.angular_velocity = Vector3.ZERO
	tr._people_cb = people
	tr.resting = false
	await secs(1.0)


func _ready_under() -> bool:
	return g.tiles.get("%d_%d" % [floori(c.global_position.x / 1000.0), floori(c.global_position.z / 1000.0)], {}).get("state", "") == "ready"


func _away(what: String) -> void:
	var was: Transform3D = c.global_transform
	var fd: Dictionary = Airfield.FIELDS[field]
	var a: RigidBody3D = null
	for id in g.air.fleet:
		var n = g.air.fleet[id].node
		if n != null and is_instance_valid(n) and not n.is_heli() and id != "tourer_2": a = n
	g.car_entry.start_in_boat(a)
	await secs(0.5)
	var from := Vector3(fd.start.x, 0.0, fd.start.y)
	var to := Vector3(g.meta.x0 + g.meta.w * 0.5, 0.0, g.meta.z0 + g.meta.h * 0.5)
	var d := (to - from).normalized()
	var most := 0.0
	var gone := 0
	var loose := 0         # ticks with no ground under it and the car not held
	var run := 0
	var coming := 0        # ticks with the tile drawn but its collision not all in
	a.auto_input = true
	for k in 110:           # away for 75 s, then back over the field
		var p := from + d * (minf(k * 400.0, 6000.0) if k < 75 else maxf(0.0, 6000.0 - (k - 75) * 400.0))
		p.y = Terrain.ground(p.x, p.z) + (500.0 if k < 90 else 60.0)
		a.place_flying(p, d, 45.0)
		for i in 60:
			await physics_frame
			most = maxf(most, c.global_position.distance_to(was.origin))
			if not _ready_under():
				gone += 1
				# (the tick in which the ground goes: main.gd holds the car right after this, before the physics step)
				run = run + 1 if not c.freeze else 0
				if run > 1: loose += 1
				var t: Dictionary = g.tiles.get("%d_%d" % [floori(was.origin.x / 1000.0), floori(was.origin.z / 1000.0)], {})
				if t.has("node"): coming += 1
	a.auto_input = false
	var s0: Vector2 = fd.strip[0]
	var s1: Vector2 = fd.strip[1]
	var m := s0.lerp(s1, 0.3)
	a.place(Vector3(m.x, Terrain.ground(m.x, m.y) + 0.05, m.y), Vector3(s1.x - s0.x, 0, s1.y - s0.y))
	g.car_entry.start_on_foot(Vector3(fd.arrive.x, Terrain.ground(fd.arrive.x, fd.arrive.y) + 0.1, fd.arrive.y), fd.look)
	# the workers need real time, the frames here do not
	var t0 := Time.get_ticks_msec()
	while (not _ready_under() or g.jobs > 0 or g.model_jobs > 0) and Time.get_ticks_msec() - t0 < 120000:
		await physics_frame
		most = maxf(most, c.global_position.distance_to(was.origin))
	for i in 600:
		await physics_frame
		most = maxf(most, c.global_position.distance_to(was.origin))
	check("stands_there_" + what, gone > 600 and loose == 0 and most < 0.3 and not c.freeze and c.damage < 1.0 and c.global_transform.basis.y.y > 0.95,
		"ground away %.0f s (%d ticks waiting for collision), car loose %d ticks, moved %.2f m at most, frozen %s, at %s" % [gone / 60.0, coming, loose, most, c.freeze, c.global_position])
