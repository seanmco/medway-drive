extends SceneTree
## The Star Hill junction in Rochester in the whole game, headless: traffic, people, crossings and lights together, as the player has them.
##   godot --headless --path . --fixed-fps 60 --script res://tools/star_hill_test.gd [-- --mins=12 --seeds=1,2,3 --away --list]
## The player's car hangs 60 m over the junction, where it blocks nobody (--away: 120 m to the side of it).
## PASS: no car stands 90 s on one spot within 150 m of it, and as many cars get over the junction in the second half as in the first.
const AT := Vector2(-1546, 470)
var bad := 0
var g: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	var mins := 12.0
	var seeds := PackedStringArray(["1", "2", "3"])
	var away := false
	var show := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mins="): mins = float(a.substr(7))
		if a.begins_with("--seeds="): seeds = a.substr(8).split(",")
		if a == "--away": away = true
		if a == "--list": show = true
	seed(1)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.menu.visible = false
	g.playing = true
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	await g._spawn_at(AT)
	await g._await_models()
	g.daynight.set_hour(13.0)
	g.daynight.frozen = true
	g.car.freeze = true
	g.car.global_position = Vector3(AT.x + (120.0 if away else 0.0), g.car.global_position.y + 60.0, AT.y)
	g.pedestrians.focus_override = Vector3(AT.x, 6.0, AT.y)
	for s in seeds: await _one(int(s), mins, show)
	print("TEST star_hill: %d failed" % bad)
	quit(1 if bad else 0)


func _one(sd: int, mins: float, show: bool) -> void:
	seed(sd)
	g.traffic._rng.seed = sd
	g.pedestrians._rng.seed = sd
	g.traffic.clear()
	g.pedestrians.clear()
	for i in 10 * Engine.physics_ticks_per_second: await physics_frame
	var stood := {}
	var was := {}
	var over := [0, 0]
	var longest := 0.0
	var where := Vector2.ZERO
	var stands := {}
	var hz := Engine.physics_ticks_per_second      # (120 in this game)
	var n := int(mins * 60.0 * hz)
	for f in n:
		await physics_frame
		if f % (hz / 2) != 0: continue
		for c in g.traffic.cars:
			if not is_instance_valid(c) or not c.alive or c.mode != "road": continue
			var id: int = c.get_instance_id()
			var q := Vector2(c.position.x, c.position.z)
			if q.distance_to(AT) > 150.0:
				stood.erase(id)
				was.erase(id)
				continue
			var near := q.distance_to(AT) < 30.0
			if was.get(id, false) and not near: over[0 if f < n / 2 else 1] += 1
			was[id] = near
			var e: Array = stood.get(id, [q, 0.0])
			if q.distance_to(e[0]) < 1.0: e[1] += 0.5
			else: e = [q, 0.0]
			stood[id] = e
			if show and (e[1] == 45.0 or e[1] == 120.0): print("  t %.0f stands %.0f s: %s" % [float(f) / hz, e[1], _why(c)])
			if e[1] >= 90.0: stands[id] = true
			if e[1] > longest:
				longest = e[1]
				where = q
	var ok: bool = stands.is_empty() and over[1] >= over[0] * 0.5 and over[0] > 3
	if not ok: bad += 1
	print("TEST star_hill %s seed %d: %d cars stood 90 s, the longest %.0f s at %.0v; over the junction %d, then %d; %d cars and %d people about" % ["PASS" if ok else "FAIL", sd,
		stands.size(), longest, where, over[0], over[1], g.traffic.cars.size(), g.pedestrians.walker_count()])


## What holds it, for whoever looks into a jam.
func _why(c: TrafficCar) -> String:
	var t: Traffic = g.traffic
	var q := Vector2(c.position.x, c.position.z)
	var rd: Array = c._at(c.s)[3].road
	var ppl := []
	for p in g.pedestrians.people_near(c.position, 7.0):
		var r := Vector2(p.x, p.z) - q
		ppl.append("%.1f/%.1f" % [r.dot(c.f2), r.dot(Vector2(c.f2.y, -c.f2.x))])
	var room: float = t._cross_cb.call(c.position, c.f2, 12.0 + c.half_len, c.speed) if t._cross_cb.is_valid() else INF
	var jn: Array = c.junction_ahead(70.0)
	var by := ""
	for o in t.cars:
		if o.get_instance_id() == c.waits_for: by = "#%d at %.1f,%.1f" % [t.cars.find(o), o.position.x, o.position.z]
	return "#%d %s at %.1f,%.1f on '%s' (%s) heading %.2v; target %.2f limit %.1f bend %.2f; waits for %s room %.1f stuck %.0f; crossing room %.1f; junction %s; people ahead/left %s; turning %s" % [t.cars.find(c), c.style, q.x, q.y,
		rd[0], rd[2], c.f2, c.target_speed, c.limit, c.bend_speed(), by, c.waits_room, c.stuck_t, room - c.half_len, "" if jn.is_empty() else "%.1f jk %d lights %s wait %.0f" % [jn[0], int(jn[1].jk),
		t.signal_state(jn[1].jp, jn[1].ja) if int(jn[1].jk) == 2 else "-", c.jwait], ppl, c.turning]
