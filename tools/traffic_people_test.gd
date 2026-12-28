extends SceneTree
## Traffic and people together, in the whole game, headless: five minutes at the busiest corner of Gillingham, where cars
## turn close past people who wait at the kerb. The player's car hangs 60 m above the road, so that it blocks nobody.
##   godot --headless --path . --fixed-fps 60 --script res://tools/traffic_people_test.gd [-- --mins=5 --seed=6]
## Everything is measured from where cars and people are, frame by frame:
##   standoff   seconds that cars stand with somebody waiting right in front of them (each waits for the other)
##   jam        cars that stand 90 s;  hits: people knocked over;  steps: longer than anybody walks;  turns without rolling
var bad := 0


func check(n: String, ok: bool, d: String) -> void:
	if not ok: bad += 1
	print("TEST traffic_people_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var mins := 5.0
	var sd := 6
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mins="): mins = float(a.substr(7))
		if a.begins_with("--seed="): sd = int(a.substr(7))
	seed(sd)
	var g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5: await process_frame
	g.menu.visible = false
	g.playing = true
	g.wanted.enabled = false
	g.police.enabled = false
	g.traffic._rng.seed = sd
	g.pedestrians._rng.seed = sd
	await g._spawn_at(Vector2(1300, 365))
	await g._await_models()
	g.daynight.set_hour(13.0)
	g.car.freeze = true
	g.pedestrians.focus_override = g.car.global_position
	g.car.global_position.y += 60.0
	g.traffic.clear()
	g.pedestrians.clear()
	for i in 600: await process_frame
	var P: Node3D = g.pedestrians
	var hits := [0]
	P.knocked.connect(func(_i: int, by_car: bool, _s: float) -> void: hits[0] += 1 if by_car else 0)
	var n: int = P.MAX_WALKERS
	var was := PackedVector3Array(); was.resize(n)
	var st := PackedByteArray(); st.resize(n)
	var longest := 0.0
	var known := {}          # car -> [place, yaw, where it stopped, seconds there, turned, rolled]
	var spun := {}
	var stand := 0.0
	var jams := 0
	var off := 0.0
	var moving := 0.0
	var all := 0.0
	for f in int(mins * 3600.0):
		await process_frame
		for i in n:
			var s: int = P._state[i]
			if s != 0 and st[i] != 0 and s < 5 and st[i] < 5:
				longest = maxf(longest, Vector2(P._pos[i].x - was[i].x, P._pos[i].z - was[i].z).length())
			st[i] = s
			was[i] = P._pos[i]
		for c in g.traffic.cars:
			var q := Vector2(c.position.x, c.position.z)
			var b: Vector3 = c.global_transform.basis.z
			var y := atan2(b.x, b.z)
			all += 1.0
			moving += 1.0 if c.speed > 0.5 else 0.0
			var e: Array = known.get(c, [q, y, q, 0.0, 0.0, 0.0])
			e[4] += absf(wrapf(y - float(e[1]), -PI, PI))
			e[5] += q.distance_to(e[0])
			if f % 30 == 0:
				if e[4] > e[5] / 2.4 + 0.07: spun[c.get_instance_id()] = true
				e[4] = 0.0
				e[5] = 0.0
				if c.speed < 0.3 and c.mode == "road":
					for i in n:
						if P._state[i] != 2: continue
						var r := Vector2(P._pos[i].x, P._pos[i].z) - q
						if r.dot(c.f2) > 0.0 and r.dot(c.f2) < c.half_len + 2.4 and absf(r.cross(c.f2)) < c.half_w + 0.9:
							off += 0.5
							break
			e[0] = q
			e[1] = y
			if q.distance_to(e[2]) < 1.0:
				e[3] += 1.0 / 60.0
				if absf(e[3] - 90.0) < 0.009: jams += 1
				stand = maxf(stand, e[3])
			else:
				e[2] = q
				e[3] = 0.0
			known[c] = e
		if f % 60 == 0:
			for c in known.keys():
				if not is_instance_valid(c) or not g.traffic.cars.has(c): known.erase(c)
	check("no_standoff", off < 18.0 * mins, "cars stood %.0f s in all before somebody who waited, %.1f min" % [off, mins])
	check("no_jam", jams <= 2, "%d cars stood 90 s, the longest %.0f s; %.0f %% of the cars moving" % [jams, stand, 100.0 * moving / maxf(all, 1.0)])
	check("hardly_anybody_hit", hits[0] <= maxf(2.0, mins * 0.6), "%d" % hits[0])
	check("steps", longest < 0.15, "the longest %.3f m in a frame" % longest)
	check("turns_by_rolling", spun.is_empty(), "%d cars turned without rolling" % spun.size())
	print("TEST traffic_people %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(1 if bad > 0 else 0)
