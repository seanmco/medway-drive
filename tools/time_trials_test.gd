extends SceneTree
## Headless test of the time trials (scripts/time_trials.gd, data/time_trials.json) on the real road network:
## every gate on a mapped road of the right name and facing the way the road runs, the gates reachable in
## order by the sat nav (one-way streets obeyed), timing to a fraction of a tick, the rules (wrong way, a
## missed gate, a false start, leaving the route, out of time), best times per car and their save, and the
## ghost: recorded, saved, loaded and replayed.
##   godot --headless --path . --script res://tools/time_trials_test.gd
## Prints "TEST time_trials PASS/FAIL (n failed of N checks)".

const Trials = preload("res://scripts/time_trials.gd")

const DT := 1.0 / 120.0


class FakeMissions extends Node:
	var active := {}


class FakeMenu extends Node:
	var is_open := false


class FakeMeet extends Node:
	var on := false
	func racing() -> bool:
		return on


class FakeGame extends Node3D:
	var car: Node3D
	var missions: Node
	var tuning: Node
	var night_meet: Node
	var playing := true


var fails := 0
var count := 0
var nav: Nav
var events: Array = []


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(240.0, true, true, true).timeout
	print("TEST time_trials FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	count += 1
	if not ok:
		fails += 1
	if not ok or detail != "":
		print("  %s %s %s" % ["ok  " if ok else "FAIL", name, detail])


func _xf(p: Vector2, dir: Vector2, y := 0.0) -> Transform3D:
	# a car's nose is its +Z
	var f := Vector3(dir.x, 0.0, dir.y).normalized()
	return Transform3D(Basis.looking_at(-f, Vector3.UP), Vector3(p.x, y, p.y))


func _new_trials(game: Node) -> Node:
	var tt: Node = Trials.new()
	root.add_child(tt)
	tt.setup(game)
	tt.trial_started.connect(func(id: String) -> void: events.append(["start", id]))
	tt.gate_passed.connect(func(id: String, i: int, t: float) -> void: events.append(["gate", id, i, t]))
	tt.trial_finished.connect(func(id: String, t: float, nb: bool, medal: String) -> void: events.append(["finish", id, t, nb, medal]))
	tt.trial_abandoned.connect(func(id: String, why: String) -> void: events.append(["abandon", id, why]))
	return tt


## Stand still through the countdown, then follow the polyline at `speed`; returns the metres driven when the
## run ended (finish or abandon), or -1 if it never did.
func _drive(tt: Node, line: PackedVector2Array, speed: float, max_s := 600.0) -> float:
	var dir0 := (line[1] - line[0]).normalized()
	var guard := 0
	while tt.state == "countdown" and guard < 1000:
		tt.step(_xf(line[0], dir0), 0.0, DT)
		guard += 1
	var seg := 0
	var at := 0.0
	var gone := 0.0
	var t := 0.0
	while tt.state == "running" and t < max_s:
		var move := speed * DT
		gone += move
		at += move
		while seg < line.size() - 2 and at > line[seg].distance_to(line[seg + 1]):
			at -= line[seg].distance_to(line[seg + 1])
			seg += 1
		var d := (line[seg + 1] - line[seg]).normalized()
		tt.step(_xf(line[seg] + d * at, d), speed, DT)
		t += DT
	return gone if tt.state != "running" else -1.0


## The road line from the start through every gate (the sat nav's legs), run on 60 m past the finish.
func _road_line(t: Dictionary) -> Dictionary:
	var pts := PackedVector2Array()
	var fwd: Vector2 = (t.start_gate as Array)[1]
	var from: Vector2 = (t.start_gate as Array)[0]
	var to_finish := 0.0
	var ok := true
	var worst_ratio := 0.0
	for g in (t.gate_list as Array):
		var r: Dictionary = nav.route(from, fwd, g[0])
		if r.is_empty():
			ok = false
			break
		var leg: PackedVector2Array = r.pts
		var leg_len := 0.0
		for k in range(1, leg.size()):
			leg_len += leg[k].distance_to(leg[k - 1])
		worst_ratio = maxf(worst_ratio, leg_len / (float(t.length) / float((t.gate_list as Array).size())))
		to_finish += leg_len
		for k in leg.size():
			if pts.is_empty() or pts[pts.size() - 1].distance_to(leg[k]) > 0.01:
				pts.append(leg[k])
		fwd = g[1]
		from = g[0]
	if ok:
		pts.append(from + fwd * 60.0)
	return {"ok": ok, "pts": pts, "len": to_finish, "ratio": worst_ratio}


func _run() -> void:
	await process_frame
	Terrain.setup()
	nav = Nav.new()
	nav.load_all()
	check("nav data loads", nav.ready)
	Trials.ghost_path = "user://test_trial_ghosts.json"
	if FileAccess.file_exists(Trials.ghost_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Trials.ghost_path))
	var game := FakeGame.new()
	root.add_child(game)
	game.missions = FakeMissions.new()
	game.add_child(game.missions)
	game.car = Node3D.new()
	game.add_child(game.car)
	var tt := _new_trials(game)
	await process_frame

	# ---- the data ----
	var want := ["blue_bell_hill", "m2_bridge", "medway_tunnel", "chatham_loop"]
	check("four trials load", tt.trials.size() == 4 and Array(tt.ids()) == want, str(tt.ids()))
	check("map markers", tt.get_map_markers().size() == 4)
	var lines := {}
	for t in tt.trials:
		var id := str(t.id)
		var bad := 0
		var worst := 0.0
		var wrong_name := 0
		var wrong_way := 0
		var all: Array = [t.start]
		all.append_array(t.gates)
		for g in all:
			var p := Vector2(float(g.x), float(g.z))
			var d := Vector2(float(g.dx), float(g.dz)).normalized()
			var sn: Dictionary = nav.snap(p, d)
			if sn.is_empty():
				bad += 1
				continue
			var off := p.distance_to(sn.point)
			worst = maxf(worst, off)
			if off > 1.5:
				bad += 1
			var nm := String(nav.names[nav.e_name[sn.e]])
			if nm != str(g.road) or not (nm == "" or nm in (t.roads as Array)):
				wrong_name += 1
			var tan := (nav.pts[int(sn.k) + 1] - nav.pts[int(sn.k)]).normalized()
			var along := tan.dot(d) * (1.0 if nav.e_dir[sn.e] >= 0 else -1.0)
			if (nav.e_dir[sn.e] == 0 and absf(along) < 0.7) or (nav.e_dir[sn.e] != 0 and along < 0.7):
				wrong_way += 1
		check(id + ": start and gates on a mapped road", bad == 0, "(%d points, furthest %.2f m from the centre line)" % [all.size(), worst])
		check(id + ": on the roads the trial names", wrong_name == 0, "(%d off)" % wrong_name)
		check(id + ": gates face the way the road runs", wrong_way == 0, "(%d against)" % wrong_way)
		var rl := _road_line(t)
		lines[id] = rl
		check(id + ": gates reachable in order by road", bool(rl.ok))
		if rl.ok:
			check(id + ": gates evenly spaced by road, no detours", float(rl.ratio) < 1.35, "(longest leg %.2f x the average)" % float(rl.ratio))
			check(id + ": length as listed", absf(float(rl.len) - float(t.length)) < float(t.length) * 0.02 + 10.0,
				"(%.0f m by road, listed %.0f m, %d gates)" % [float(rl.len), float(t.length), (t.gates as Array).size()])
		var m: Dictionary = t.medals
		check(id + ": medal times in order", float(m.gold) < float(m.silver) and float(m.silver) < float(m.bronze) and float(m.gold) > 20.0,
			"(gold %s silver %s bronze %s)" % [Trials.clock_text(float(m.gold)), Trials.clock_text(float(m.silver)), Trials.clock_text(float(m.bronze))])
	var bbh: Dictionary = tt.trial("blue_bell_hill")
	var fin: Dictionary = (bbh.gates as Array)[-1]
	var rise := Terrain.height(float(fin.x), float(fin.z)) - Terrain.height(float(bbh.start.x), float(bbh.start.z))
	check("Blue Bell Hill climbs", rise > 80.0, "(%.0f m up over %.0f m)" % [rise, float(bbh.length)])
	var over_water := 0
	for g in (tt.trial("m2_bridge").gates as Array):
		if Terrain.height(float(g.x), float(g.z)) < 0.0:
			over_water += 1
	check("the M2 sprint crosses the river", over_water >= 1, "(%d gate over water)" % over_water)
	var in_tunnel := 0
	for g in (tt.trial("medway_tunnel").gates as Array):
		if str(g.road) == "A289 Medway Tunnel":
			in_tunnel += 1
	check("the tunnel run goes through the tunnel", in_tunnel >= 2, "(%d gates in it)" % in_tunnel)
	var loop: Dictionary = tt.trial("chatham_loop")
	var lf: Dictionary = (loop.gates as Array)[-1]
	var gap := Vector2(float(lf.x), float(lf.z)).distance_to(Vector2(float(loop.start.x), float(loop.start.z)))
	check("the Chatham loop ends where it starts", gap < 45.0, "(%.0f m apart)" % gap)
	var oneway := 0
	for g in (loop.gates as Array):
		var sn: Dictionary = nav.snap(Vector2(float(g.x), float(g.z)), Vector2(float(g.dx), float(g.dz)))
		if nav.e_dir[sn.e] != 0:
			oneway += 1
	check("the Chatham loop uses one-way carriageways", oneway >= 6, "(%d of %d gates on one-way road)" % [oneway, (loop.gates as Array).size()])

	# ---- timing on the real roads: every trial driven at a steady 30 m/s ----
	for t in tt.trials:
		var id := str(t.id)
		var rl: Dictionary = lines[id]
		if not rl.ok:
			continue
		events.clear()
		check(id + ": begins", tt.begin(id, "civic", Vector3((rl.pts as PackedVector2Array)[0].x, 0.0, (rl.pts as PackedVector2Array)[0].y)))
		var gone := _drive(tt, rl.pts, 30.0)
		var fin_ev: Array = events[-1] if not events.is_empty() else []
		var ok: bool = fin_ev.size() == 5 and fin_ev[0] == "finish"
		var expect := float(rl.len) / 30.0
		var gates_seen := 0
		for e in events:
			if e[0] == "gate":
				gates_seen += 1
		check(id + ": finishes through every gate", ok and gates_seen == (t.gates as Array).size(), "(%d gates, %.0f m driven)" % [gates_seen, gone])
		if ok:
			check(id + ": time is distance over speed", absf(float(fin_ev[2]) - expect) < 0.03,
				"(%.3f s timed, %.3f s by the map)" % [float(fin_ev[2]), expect])
			check(id + ": first run is a best", bool(fin_ev[3]) and absf(tt.best_time(id, "civic") - float(fin_ev[2])) < 0.0001)
		# let the result screen pass
		for i in int(Trials.RESULT_S / DT) + 5:
			tt.step(_xf(Vector2(1.0e5, 1.0e5), Vector2(0, 1)), 0.0, DT)
		check(id + ": back to idle", tt.state == "idle")

	# ---- a ruler-straight trial, for exact numbers ----
	var straight := {"id": "straight", "name": "Straight", "length": 300.0,
		"start": {"x": 0.0, "z": 0.0, "dx": 1.0, "dz": 0.0}, "medals": {"gold": 8.0, "silver": 9.0, "bronze": 10.0},
		"gates": [{"x": 100.0, "z": 0.0, "dx": 1.0, "dz": 0.0, "w": 10.0}, {"x": 200.0, "z": 0.0, "dx": 1.0, "dz": 0.0, "w": 10.0},
			{"x": 300.0, "z": 0.0, "dx": 1.0, "dz": 0.0, "w": 10.0}],
		"line": [0.0, 0.0, 100.0, 0.0, 200.0, 0.0, 300.0, 0.0, 360.0, 0.0]}
	Trials._prepare(straight)
	tt.trials.append(straight)
	var sline := PackedVector2Array([Vector2(0, 0), Vector2(400, 0)])
	events.clear()
	tt.begin("straight", "civic", Vector3.ZERO)
	_drive(tt, sline, 33.3)
	var fe: Array = events[-1]
	check("straight: timed to a fraction of a tick", fe[0] == "finish" and absf(float(fe[2]) - 300.0 / 33.3) < 0.0005,
		"(%.5f s against %.5f s; a tick is %.5f s)" % [float(fe[2]), 300.0 / 33.3, DT])
	var g1: Array = events[1]
	check("straight: split at the first gate", g1[0] == "gate" and int(g1[2]) == 0 and absf(float(g1[3]) - 100.0 / 33.3) < 0.0005)
	check("straight: bronze for 9.01 s, gold under 8", fe[4] == "bronze" and Trials.medal_for(straight, 8.5) == "silver" and Trials.medal_for(straight, 7.9) == "gold" and Trials.medal_for(straight, 10.1) == "")
	check("clock text", Trials.clock_text(83.456) == "1:23.46" and Trials.clock_text(9.5) == "0:09.50" and Trials.clock_text(-1.0) == "-",
		"(%s, %s)" % [Trials.clock_text(83.456), Trials.clock_text(9.5)])
	_settle(tt)

	# gate rules, on the function itself
	var gate: Array = Trials.gate_of({"x": 100.0, "z": 0.0, "dx": 1.0, "dz": 0.0, "w": 10.0})
	check("gate: crossed the right way", absf(Trials.gate_cross(Vector2(99, 2), Vector2(101, 2), gate) - 0.5) < 0.001)
	check("gate: the wrong way does not count", Trials.gate_cross(Vector2(101, 0), Vector2(99, 0), gate) < 0.0)
	check("gate: wide of it does not count", Trials.gate_cross(Vector2(99, 10.5), Vector2(101, 10.5), gate) < 0.0)
	check("gate: short of it does not count", Trials.gate_cross(Vector2(90, 0), Vector2(99.9, 0), gate) < 0.0)
	check("gate: already past does not count", Trials.gate_cross(Vector2(100.5, 0), Vector2(103, 0), gate) < 0.0)

	# a missed gate: drive round the first one, the second does not count and the run does not finish
	events.clear()
	tt.begin("straight", "civic", Vector3.ZERO)
	_drive(tt, PackedVector2Array([Vector2(0, 0), Vector2(60, 0), Vector2(80, 14), Vector2(120, 14), Vector2(140, 0), Vector2(330, 0)]), 30.0, 12.0)
	var passed := 0
	for e in events:
		if e[0] == "gate":
			passed += 1
	check("a missed gate stops the count", passed == 0 and tt.next_gate == 0 and tt.state == "running", "(passed %d, state %s)" % [passed, tt.state])
	tt.cancel()

	# false start
	events.clear()
	tt.begin("straight", "civic", Vector3.ZERO)
	for i in 60:
		tt.step(_xf(Vector2(float(i) * 0.06, 0.0), Vector2(1, 0)), 7.0, DT)
	check("false start", tt.state == "idle" and events.size() == 1 and events[0][0] == "abandon" and events[0][2] == "False start", str(events))

	# leaving the route
	events.clear()
	tt.begin("straight", "civic", Vector3.ZERO)
	_drive(tt, PackedVector2Array([Vector2(0, 0), Vector2(50, 0), Vector2(50, 400)]), 40.0, 20.0)
	check("leaving the route ends the run", not events.is_empty() and events[-1][0] == "abandon" and events[-1][2] == "Left the route", str(events[-1] if not events.is_empty() else []))

	# out of time (bronze 10 s, so 25 s)
	events.clear()
	tt.begin("straight", "civic", Vector3.ZERO)
	_drive(tt, sline, 2.0, 40.0)
	check("out of time", not events.is_empty() and events[-1][0] == "abandon" and events[-1][2] == "Out of time" and absf(tt.run_t - 25.0) < 0.05, "(after %.2f s)" % tt.run_t)

	# nobody at the wheel
	events.clear()
	tt.begin("straight", "civic", Vector3.ZERO)
	tt.step(_xf(Vector2.ZERO, Vector2(1, 0)), 0.0, DT, false)
	check("getting out calls it off", tt.state == "idle" and events[-1][0] == "abandon")

	# ---- best times per car ----
	var t_civic: float = tt.best_time("straight", "civic")
	events.clear()
	tt.begin("straight", "civic", Vector3.ZERO)
	_drive(tt, sline, 25.0)
	check("a slower run keeps the best", events[-1][0] == "finish" and not bool(events[-1][3]) and absf(tt.best_time("straight", "civic") - t_civic) < 0.0001)
	_settle(tt)
	events.clear()
	tt.begin("straight", "gt", Vector3.ZERO)
	_drive(tt, sline, 28.0)
	check("another car has its own best", bool(events[-1][3]) and absf(tt.best_time("straight", "gt") - 300.0 / 28.0) < 0.001
		and absf(tt.best_time("straight", "civic") - t_civic) < 0.0001 and tt.best_time("straight", "van") < 0.0)
	_settle(tt)
	events.clear()
	tt.begin("straight", "civic", Vector3.ZERO)
	_drive(tt, sline, 40.0)
	check("a quicker run is the new best", bool(events[-1][3]) and absf(tt.best_time("straight", "civic") - 7.5) < 0.001 and events[-1][4] == "gold")
	check("best overall", tt.best_overall("straight")[1] == "civic" and absf(float(tt.best_overall("straight")[0]) - 7.5) < 0.001)
	check("split against the best at the last gate", tt.last_delta < -0.5, "(%+.2f s)" % tt.last_delta)
	_settle(tt)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(tt.to_save()))
	var t2 := _new_trials(game)
	t2.from_save(saved)
	var same := true
	for id in tt.best:
		for s in tt.best[id]:
			if absf(t2.best_time(id, s) - tt.best_time(id, s)) > 0.00001:
				same = false
	check("best times survive the save (JSON and back)", same and t2.best.size() == tt.best.size() and (t2.best.straight.civic.splits as Array).size() == 3,
		"(%d trials, straight: %s)" % [t2.best.size(), str((t2.best.get("straight", {}) as Dictionary).keys())])
	t2.from_save({"straight": {"civic": {"t": "fast"}, "gt": 4, "van": {"t": -3.0}}, "x": 7})
	check("a broken save is ignored", t2.best.is_empty())
	t2.from_save(null)
	check("no save is no bests", t2.best.is_empty())

	# ---- the ghost ----
	var gh: Dictionary = tt.ghost_for("straight", "civic")
	var rec: PackedFloat32Array = gh.rec
	var n := rec.size() / Trials.GHOST_FLOATS
	check("the best run was recorded", not gh.is_empty() and absf(float(gh.t) - 7.5) < 0.001 and n >= 75 and n <= 78, "(%d transforms for a 7.5 s run)" % n)
	var worst_pos := 0.0
	for tq in [0.0, 0.05, 1.0, 2.37, 5.0, 7.4]:
		worst_pos = maxf(worst_pos, Trials.ghost_pose(rec, tq).origin.distance_to(Vector3(40.0 * tq, 0.0, 0.0)))
	check("replay puts the ghost where the car was", worst_pos < 0.4, "(furthest %.3f m out at 40 m/s)" % worst_pos)
	var nose := Trials.ghost_pose(rec, 3.0).basis.z
	check("replay faces the way the car faced", nose.dot(Vector3(1, 0, 0)) > 0.999)
	check("replay holds at both ends", Trials.ghost_pose(rec, -5.0).origin.distance_to(Vector3.ZERO) < 0.5
		and Trials.ghost_pose(rec, 99.0).origin.distance_to(Vector3(300.0, 0.0, 0.0)) < 0.5)
	check("the gt's ghost is its own", absf(float(tt.ghost_for("straight", "gt").t) - 300.0 / 28.0) < 0.001)
	check("a car with no ghost chases the quickest", tt.ghost_for("straight", "van").get("style", "") == "civic")
	check("no ghost for an untried trial", tt.ghost_for("nowhere", "civic").is_empty())
	# on the real road: the Chatham loop's ghost against the line it was driven on
	var cg: Dictionary = tt.ghost_for("chatham_loop", "civic")
	var cl: Dictionary = lines["chatham_loop"]
	if cl.ok and not cg.is_empty():
		var pts: PackedVector2Array = cl.pts
		var worst_line := 0.0
		var turned := 0.0
		for tq in [5.0, 20.0, 41.3, 60.0, 80.0, 100.0]:
			var gp := Trials.ghost_pose(cg.rec, tq)
			var at := _along(pts, 30.0 * tq)
			worst_line = maxf(worst_line, Vector2(gp.origin.x, gp.origin.z).distance_to(at))
			turned = maxf(turned, absf(gp.basis.z.x))
		check("the loop's ghost follows the road it was driven on", worst_line < 0.6 and turned > 0.5, "(furthest %.2f m from the car's place)" % worst_line)
	check("ghosts were written to their file", FileAccess.file_exists(Trials.ghost_path),
		"(%d bytes)" % (FileAccess.get_file_as_bytes(Trials.ghost_path).size() if FileAccess.file_exists(Trials.ghost_path) else 0))
	var t3 := _new_trials(game)
	var gh3: Dictionary = t3.ghost_for("straight", "civic")
	var drift := 0.0
	if not gh3.is_empty():
		for tq in [0.0, 1.0, 2.37, 5.0, 7.4]:
			drift = maxf(drift, Trials.ghost_pose(gh3.rec, tq).origin.distance_to(Trials.ghost_pose(rec, tq).origin))
	check("ghosts load again, the same", not gh3.is_empty() and (gh3.rec as PackedFloat32Array).size() == rec.size() and drift < 0.02
		and t3.ghosts.size() == tt.ghosts.size(), "(%.4f m apart after the round trip)" % drift)
	# a game that was not saved after the run: the ghost file still knows the time
	check("an unsaved best is taken from its ghost", t3.best.is_empty() and absf(t3.best_time("straight", "civic") - 7.5) < 0.001 and t3.best_time("straight", "van") < 0.0
		and t3.best_overall("straight")[1] == "civic")
	t3.from_save({"straight": {"civic": {"t": 9.9, "splits": [3.0, 6.0, 9.9]}}})
	check("an older saved time does not hide a quicker ghost", absf(t3.best_time("straight", "civic") - 7.5) < 0.001)
	var gsp: Array = t3.best_splits("straight", "civic")
	check("the ghost keeps its gate times, and they are the ones to beat", gsp.size() == 3 and absf(float(gsp[2]) - 7.5) < 0.001 and absf(float(gsp[0]) - 2.5) < 0.01, str(gsp))
	var sv3: Dictionary = t3.to_save()
	check("saving now keeps the unsaved best", absf(float(sv3.straight.civic.t) - 7.5) < 0.001 and (sv3.straight.civic.splits as Array).size() == 3
		and absf(float(sv3.straight.gt.t) - 300.0 / 28.0) < 0.001 and absf(float(t3.best.straight.civic.t) - 9.9) < 0.001)
	events.clear()
	t3.trials.append(straight)
	t3.begin("straight", "civic", Vector3.ZERO)
	_drive(t3, sline, 35.0)
	check("so a slower run does not replace the ghost", events[-1][0] == "finish" and not bool(events[-1][3]) and absf(float(t3.ghost_for("straight", "civic").t) - 7.5) < 0.001)
	check("and its split is against the ghost's run, not the older save", t3._has_delta and absf(t3.last_delta - (300.0 / 35.0 - 7.5)) < 0.01, "(%+.2f s)" % t3.last_delta)
	# a best with no gate times kept (a ghost file from before they were written): no made-up "+0.00"
	(t3.ghosts.straight.civic as Dictionary).erase("splits")
	t3.best = {}
	_settle(t3)
	t3.begin("straight", "civic", Vector3.ZERO)
	_drive(t3, sline, 35.0)
	check("no gate times to compare with: no split is shown", not t3._has_delta and t3.best_splits("straight", "civic").is_empty())
	_settle(t3)
	# the ghost car itself
	tt.begin("straight", "civic", Vector3.ZERO)
	var ghost: Node3D = tt._ghost
	var meshes := 0
	var solid := 0
	if ghost != null:
		var stack: Array = [ghost]
		while not stack.is_empty():
			var nd: Node = stack.pop_back()
			if nd is MeshInstance3D:
				meshes += 1
				var mo := (nd as MeshInstance3D).get_active_material(0) as StandardMaterial3D
				if mo == null or mo.albedo_color.a > 0.5 or mo.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
					solid += 1
			if nd is CollisionObject3D:
				solid += 1
			stack.append_array(nd.get_children())
	check("a see-through ghost car is made for the next run", ghost != null and meshes > 8 and solid == 0, "(%d meshes, %d not see-through)" % [meshes, solid])
	_drive(tt, sline, 20.0, 2.0)
	tt._process(0.016)
	check("the ghost runs its recorded line", ghost != null and ghost.visible and ghost.global_position.distance_to(Trials.ghost_pose(rec, tt.run_t).origin) < 0.01
		and ghost.global_position.x > tt._prev.x + 10.0, "(ghost at %.1f m, car at %.1f m)" % [ghost.global_position.x if ghost != null else -1.0, tt._prev.x])
	tt.cancel()
	await process_frame
	check("the ghost goes when the run ends", tt._ghost == null)

	# ---- the start box ----
	_settle(tt)
	var sg: Array = bbh.start_gate
	var sp: Vector2 = sg[0]
	events.clear()
	tt._armed = true
	for i in 100:      # rolling through at speed: nothing
		tt.step(_xf(sp + sg[1] * 1.0, sg[1]), 8.0, DT)
	check("driving through the box starts nothing", tt.state == "idle")
	for i in int(1.0 / DT):
		tt.step(_xf(sp + sg[1] * 1.0, -sg[1]), 0.0, DT)
	for i in int(1.0 / DT):
		tt.step(_xf(sp + sg[1] * 1.0, -sg[1]), 0.0, DT)
	check("facing the wrong way starts nothing", tt.state == "idle")
	game.missions.active = {"id": "job"}
	for i in int(2.5 / DT):
		tt.step(_xf(sp + sg[1] * 1.0, sg[1]), 0.0, DT)
	check("no trials during a job", tt.state == "idle" and tt.busy())
	game.missions.active = {}
	var menu := FakeMenu.new()
	var meet := FakeMeet.new()
	game.tuning = menu
	game.night_meet = meet
	menu.is_open = true
	for i in int(2.5 / DT):
		tt.step(_xf(sp + sg[1] * 1.0, sg[1]), 0.0, DT)
	check("nor with the tuning menu up", tt.state == "idle" and tt.busy())
	menu.is_open = false
	meet.on = true
	for i in int(2.5 / DT):
		tt.step(_xf(sp + sg[1] * 1.0, sg[1]), 0.0, DT)
	check("nor in a meet sprint", tt.state == "idle" and tt.busy())
	meet.on = false
	check("free again", not tt.busy())
	menu.free()
	meet.free()
	game.tuning = null
	game.night_meet = null
	var ticks := 0
	while tt.state == "idle" and ticks < 600:
		tt.step(_xf(sp + sg[1] * 1.0, sg[1]), 0.0, DT)
		ticks += 1
	check("holding still in the box starts the countdown", tt.state == "countdown" and str(tt.current.id) == "blue_bell_hill"
		and absf(float(ticks) * DT - Trials.HOLD) < 0.25, "(after %.2f s)" % (float(ticks) * DT))
	ticks = 0
	while tt.state == "countdown" and ticks < 1000:
		tt.step(_xf(sp + sg[1] * 1.0, sg[1]), 0.0, DT)
		ticks += 1
	check("the countdown is three seconds", tt.state == "running" and absf(float(ticks) * DT - Trials.COUNT) < 0.02, "(%.3f s)" % (float(ticks) * DT))
	tt.cancel()
	for i in int(3.0 / DT):
		tt.step(_xf(sp + sg[1] * 1.0, sg[1]), 0.0, DT)
	check("it does not start again until you leave the box", tt.state == "idle")

	# a jump on the map or a saved game: main.gd cancels, then puts the car down in the box
	for i in 30:
		tt.step(_xf(sp + Vector2(40.0, 0.0), sg[1]), 0.0, DT)
	tt._armed = false
	tt.cancel()
	ticks = 0
	while tt.state == "idle" and ticks < 600:
		tt.step(_xf(sp + sg[1] * 1.0, sg[1]), 0.0, DT)
		ticks += 1
	check("put down in the box from elsewhere, it is offered", tt.state == "countdown")
	while tt.state == "countdown" and ticks < 2000:
		tt.step(_xf(sp + sg[1] * 1.0, sg[1]), 0.0, DT)
		ticks += 1
	game.missions.active = {"id": "job"}
	for i in int(1.0 / DT):
		tt.step(_xf(sp + sg[1] * 1.0, sg[1]), 0.0, DT)
	game.missions.active = {}
	check("a job that starts calls the run off", tt.state == "idle" and tt.message == "Trial called off", tt.message)
	tt.from_save({"straight": {"civic": {"t": 9.0, "splits": [1.0, null, {}, "x", 3]}}})
	check("a damaged save's gate times are left out", tt.best.straight.civic.splits == [1.0, 3.0], str(tt.best))

	# ---- through the node: a body in the box, physics frames ----
	_settle(tt)
	tt._armed = true
	game.car.global_transform = _xf(sp, sg[1])
	tt._near_check()
	check("start board appears near a start", tt._boards.has("blue_bell_hill") and tt._any_near)
	for i in 300:
		await physics_frame
		if tt.state != "idle":
			break
	check("the node starts the countdown by itself", tt.state == "countdown")
	game.car.global_transform = _xf(Vector2(5000.0, 5000.0), Vector2(0, 1))
	await physics_frame
	await physics_frame
	check("a teleport in the countdown is a false start", tt.state == "idle")
	tt._near_check()
	await process_frame
	check("start board goes when you are far away", not tt._boards.has("blue_bell_hill") and not tt._any_near)
	check("well away from every start, the boxes are ready again", tt._armed)

	if FileAccess.file_exists(Trials.ghost_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Trials.ghost_path))
	print("TEST time_trials %s (%d failed of %d checks)" % ["PASS" if fails == 0 else "FAIL", fails, count])
	quit(0 if fails == 0 else 1)


## Sit far away until the result screen is over and the box is armed again.
func _settle(tt: Node) -> void:
	var far := _xf(Vector2(1.0e5, 1.0e5), Vector2(0, 1))
	for i in int(Trials.RESULT_S / DT) + 30:
		tt.step(far, 0.0, DT)
		if tt.state == "idle" and i > 30:
			break


func _along(pts: PackedVector2Array, dist: float) -> Vector2:
	for k in range(1, pts.size()):
		var d := pts[k].distance_to(pts[k - 1])
		if dist <= d:
			return pts[k - 1].lerp(pts[k], dist / maxf(d, 0.0001))
		dist -= d
	return pts[pts.size() - 1]
