extends SceneTree
## Mission play-tester (roadmap 1.5.0): loads every data/missions/*.json, checks the schema, checks every point
## lies on or next to the drivable road network (data/nav.json) inside the map, checks each timer can be beaten
## along sat-nav routes, then plays every mission with a fake player that teleports from goal to goal:
## a clean run, a timer fail + retry from checkpoint, a wrecked-car fail, a left-the-area fail, and a resume from
## the saved checkpoint in a fresh engine. Money and the story save are checked after each run.
## Never touches real saves (writes user://playtest_story_*.json and deletes them).
##
##   godot --headless --path . --script res://tools/mission_playtest.gd [--only=<id>] [--verbose]
## Prints "TEST <name> PASS|FAIL ..." lines and a final "TEST mission_playtest PASS|FAIL".

const Missions = preload("res://scripts/missions.gd")
const Settings = preload("res://scripts/settings.gd")

const ROAD_TOL := 40.0          # m: every marker must be this close to a drivable road centreline
const MAX_AVG := 14.0           # m/s: fastest believable average along a route in a 1.5.0 car (about 31 mph)
const TOWNS := ["Rochester", "Strood", "Chatham", "Gillingham", "Rainham", "Hoo", "Grain"]
## Story-system steps whose places need not be by a road (interiors, water, walls, footpaths, guards' beats).
const OFF_ROAD := ["enter_interior", "exit_interior", "interior_set", "take_object", "use_object", "set_clocks",
	"boat_to", "spawn_boat", "climb_to", "follow_unseen", "ghost", "ghost_lead", "photo", "search_objects", "loot",
	"stealth_zone", "spawn_crew", "survive_waves", "defeat_crew", "crew_action", "switch_character"]

var nav: Nav
var meta := {}
var fails := 0
var passes := 0
var verbose := false
var only := ""


func _init() -> void:
	verbose = "--verbose" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	Settings.slot_prefix = "user://playtest_story_"
	_clean_saves()
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/meta.json"))
	nav = Nav.new()
	nav.load_all()
	_report("nav_loaded", nav.ready, "%d nodes" % nav.nodes.size())

	var eng := _engine()
	_report("catalog_loads", eng.load_errors.is_empty() and eng.order.size() > 0,
		"%d missions, errors: %s" % [eng.order.size(), "; ".join(eng.load_errors) if not eng.load_errors.is_empty() else "none"])
	_coverage(eng)
	_save_upgrade()
	_schema_rejects()
	_fixture()
	_fixture_systems()
	_fixture_systems_resume()
	_offer_scan(eng)
	_car_gate(eng)
	for id in eng.order:
		if only != "" and id != only:
			continue
		var m: Dictionary = eng.catalog[id]
		var ok := _check_places(m)
		ok = _check_timers(m) and ok
		ok = _play_clean(id) and ok
		ok = _play_timer_fail(id) and ok
		ok = _play_wreck(id) and ok
		ok = _play_left_area(id) and ok
		ok = _play_resume(id) and ok
		_report("mission " + id, ok, str(m.title))
	eng.free()
	_clean_saves()
	print("TEST mission_playtest %s (%d passed, %d failed)" % ["PASS" if fails == 0 else "FAIL", passes, fails])
	quit(0 if fails == 0 else 1)


func _engine() -> Node:
	var e: Node = Missions.new()
	e.setup(null)
	return e


func _report(name: String, ok: bool, detail := "") -> void:
	if ok:
		passes += 1
	else:
		fails += 1
	print("TEST %s %s%s" % [name, "PASS" if ok else "FAIL", ("  " + detail) if detail != "" else ""])


func _sub(name: String, ok: bool, detail: String) -> bool:
	if not ok or verbose:
		print("  %s %s: %s" % ["ok  " if ok else "FAIL", name, detail])
	return ok


func _clean_saves() -> void:
	for s in range(1, Settings.SLOTS + 1):
		var p := Settings.slot_path(s)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _fresh(eng: Node) -> void:
	_clean_saves()
	eng.use_slot(1)


# ---------- static checks ----------

func _coverage(eng: Node) -> void:
	var seen := {}
	var marsh := 0
	var marsh_ok := true
	for id in eng.order:
		var m: Dictionary = eng.catalog[id]
		var cat := str(m.get("category", ""))
		seen[cat + ":" + str(m.get("town", ""))] = true
		if cat == "marsh":
			marsh += 1
			# Mags works the Hoo peninsula: everything north of the Medway (z < -2000)
			for s in m.steps:
				if s.has("x") and float(s.z) > -2000.0:
					marsh_ok = false
	var missing: Array = []
	for t in TOWNS:
		for c in ["taxi", "parcel"]:
			if not seen.has(c + ":" + t):
				missing.append(c + " " + t)
	_report("coverage_seven_towns", missing.is_empty(), "missing: " + (", ".join(missing) if not missing.is_empty() else "none"))
	_report("coverage_marsh", marsh >= 3 and marsh_ok, "%d marsh jobs, all on the peninsula: %s" % [marsh, marsh_ok])
	# two jobs must not share a start circle, or only one of them could ever be offered there
	var clash: Array = []
	for i in eng.order.size():
		var a: Dictionary = eng.catalog[eng.order[i]]
		for j in range(i + 1, eng.order.size()):
			var b: Dictionary = eng.catalog[eng.order[j]]
			var d := Vector2(float(a.start.x), float(a.start.z)).distance_to(Vector2(float(b.start.x), float(b.start.z)))
			if d < float(a.start.get("radius", 20.0)) + float(b.start.get("radius", 20.0)) + 5.0:
				clash.append("%s/%s (%.0f m)" % [a.id, b.id, d])
	_report("start_circles_apart", clash.is_empty(), "overlapping: " + (", ".join(clash) if not clash.is_empty() else "none"))


func _on_map(x: float, z: float) -> bool:
	return x >= float(meta.x0) and z >= float(meta.z0) and x <= float(meta.x0) + float(meta.w) and z <= float(meta.z0) + float(meta.h)


func _road_dist(p: Vector2) -> float:
	var s := nav.snap(p)
	if s.is_empty():
		return INF
	return p.distance_to(s.point)


func _check_places(m: Dictionary) -> bool:
	var ok := true
	var pts: Array = [["start", Vector2(float(m.start.x), float(m.start.z))]]
	for i in m.steps.size():
		var s: Dictionary = m.steps[i]
		# inside an interior, on the water, up a wall or along a footpath: not road places
		if s.has("inside") or s.has("y") or str(s.get("vehicle", "")) == "boat" or str(s.type) in OFF_ROAD:
			continue
		if str(s.type) == "checkpoint" and _at_spawn(m, s):
			continue      # restarts where the mission's own spawn puts Sam or the car (Egypt Bay: no road for 2.4 km)
		if s.has("x") and s.has("z"):
			pts.append(["step %d %s" % [i, s.type], Vector2(float(s.x), float(s.z))])
		if s.has("left_area"):
			pts.append(["step %d area centre" % i, Vector2(float(s.left_area.x), float(s.left_area.z))])
	var worst := 0.0
	for p in pts:
		var q: Vector2 = p[1]
		if not _on_map(q.x, q.y):
			ok = _sub("on_map", false, "%s at %s is off the map" % [p[0], q])
			continue
		if str(p[0]).ends_with("area centre"):
			continue
		var d := _road_dist(q)
		worst = maxf(worst, d)
		if d > ROAD_TOL:
			ok = _sub("on_road", false, "%s at %s is %.0f m from a road" % [p[0], q, d])
	_sub("places", ok, "%d points, worst %.1f m from a road" % [pts.size(), worst])
	# fail areas must contain every goal that is played while they are on
	var area := {}
	for s in m.steps:
		if s.type == "fail_if" and s.has("left_area"):
			area = s.left_area
		elif s.type == "fail_clear":
			area = {}
		elif s.has("x") and not area.is_empty() and s.type in Missions.GOAL_TYPES:
			var dd := Vector2(float(s.x), float(s.z)).distance_to(Vector2(float(area.x), float(area.z)))
			if dd > float(area.radius) - 50.0:
				ok = _sub("area", false, "goal %s lies outside (or on the edge of) its fail area" % s.label)
	return ok


## A checkpoint that restarts exactly where the mission's own spawn already puts Sam (or the car).
func _at_spawn(m: Dictionary, s: Dictionary) -> bool:
	var sp = m.get("spawn")
	if not (sp is Dictionary) or not (s.has("x") and s.has("z")) or not sp.has("x"):
		return false
	var q := Vector2(float(s.x), float(s.z))
	var c: Dictionary = sp.get("car", {})
	return q.distance_to(Vector2(float(sp.x), float(sp.z))) < 5.0 \
		or (c.has("x") and q.distance_to(Vector2(float(c.x), float(c.z))) < 5.0)


## Every timed stretch must be beatable at MAX_AVG along the sat-nav routes between its goals.
func _check_timers(m: Dictionary) -> bool:
	var ok := true
	var prev := Vector2(float(m.start.x), float(m.start.z))
	var running := {}                 # timer name -> [time, metres, waits]
	for s in m.steps:
		match str(s.type):
			"timer":
				running[str(s.get("name", "Time"))] = [float(s.time), 0.0, 0.0]
			"timer_stop":
				var n := str(s.get("name", "Time"))
				var r: Array = running[n]
				var need: float = r[1] / MAX_AVG + r[2]
				ok = _sub("timer " + n, need <= r[0], "%.0f m + %.0f s waits needs %.0f s, timer %.0f s (%.1f m/s needed)" % [r[1], r[2], need, r[0], r[1] / maxf(r[0] - r[2], 1.0)]) and ok
				running.erase(n)
			"wait":
				for n in running:
					running[n][2] += float(s.time)
			"checkpoint":
				for n in running:
					running[n][0] += float(s.get("grace", 0.0))
			"goto", "drive_to", "pickup", "deliver":
				var q := Vector2(float(s.x), float(s.z))
				var L := 0.0
				if q.distance_to(prev) > float(s.get("radius", 15.0)):
					var rt := nav.route(prev, (q - prev).normalized(), q)
					if rt.is_empty():
						ok = _sub("route", false, "no road route to %s" % s.label)
						L = prev.distance_to(q) * 1.5
					else:
						L = float(rt.length)
				for n in running:
					running[n][1] += L
				if s.type == "drive_to":
					var need := L / MAX_AVG
					ok = _sub("drive_to", need <= float(s.time), "%s: %.0f m in %.0f s (%.1f m/s needed)" % [s.label, L, float(s.time), L / float(s.time)]) and ok
				prev = q
	for n in running:
		ok = _sub("timer " + n, false, "never stopped") and ok
	return ok


# ---------- simulated play ----------

## Expected money from a clean run: the sum of payout steps.
func _payouts(m: Dictionary) -> int:
	var t := 0
	for s in m.steps:
		if s.type == "payout":
			t += int(s.amount)
	return t


func _checkpoints(m: Dictionary) -> int:
	var t := 0
	for s in m.steps:
		if s.type == "checkpoint":
			t += 1
	return t


## Put the fake player at the start, in the time window, and start the mission.
func _begin(eng: Node, m: Dictionary) -> bool:
	eng.sim_pos = Vector3(float(m.start.x), 0.0, float(m.start.z))
	eng.sim_speed = 0.0
	eng.sim_in_vehicle = true
	eng.sim_destroyed = false
	if m.has("time_window"):
		eng.sim_hour = fposmod(float(m.time_window.from) + 0.5, 24.0)
	else:
		eng.sim_hour = 12.0
	return eng.start(m.id)


## Teleport through goals until the mission ends or `stop_at` (a Callable on the engine) returns true.
func _drive(eng: Node, stop_at := Callable(), limit := 6000) -> void:
	for k in limit:
		if eng.state != "running":
			return
		if stop_at.is_valid() and stop_at.call(eng):
			return
		var g: Vector2 = eng.goal_pos()
		if g != Vector2.INF:
			eng.sim_pos = Vector3(g.x, 0.0, g.y)
			eng.sim_speed = 0.0
			var v := str(eng.goal.get("vehicle", "any"))
			eng.sim_in_vehicle = v != "foot"
			eng.sim_in_boat = v == "boat"
			eng.sim_inside = str(eng.goal.get("inside", ""))
			if eng.goal.has("as"):
				eng.sim_as = str(eng.goal.as)
		eng.tick(0.25)


func _play_clean(id: String) -> bool:
	var eng := _engine()
	_fresh(eng)
	var m: Dictionary = eng.catalog[id]
	var cps := [0]
	var passed := [false, 0]
	eng.checkpoint_reached.connect(func(_i: String, _s: int) -> void: cps[0] += 1)
	eng.mission_passed.connect(func(_i: String, e: int) -> void: passed[0] = true; passed[1] = e)
	var m0: int = eng.money()
	var ok := _sub("start", _begin(eng, m), "start in window at hour %.1f" % eng.sim_hour)
	_drive(eng)
	var want := _payouts(m) + int(eng.last_result.get("bonus", 0))      # challenges met pay a bonus
	ok = _sub("pass", passed[0] and eng.state == "idle", "passed=%s state=%s fail=%s" % [passed[0], eng.state, eng.fail_reason]) and ok
	ok = _sub("payout", passed[1] == want and eng.money() == m0 + want, "earned £%d (want £%d), money £%d" % [passed[1], want, eng.money()]) and ok
	ok = _sub("checkpoints", cps[0] == _checkpoints(m), "%d of %d reached" % [cps[0], _checkpoints(m)]) and ok
	# save round trip
	var d := Settings.load_slot(1)
	var rec: Dictionary = d.get("side", {}).get(id, {})
	ok = _sub("save", int(d.get("money", -1)) == m0 + want and int(rec.get("done", 0)) == 1 and int(rec.get("earned", 0)) == want
		and (d.resume as Dictionary).is_empty() and int(d.version) == Settings.SAVE_VERSION,
		"saved money £%s, record %s" % [d.get("money"), rec]) and ok
	# time window: closed outside it
	if m.has("time_window"):
		eng.sim_hour = fposmod(float(m.time_window.to) + 2.0, 24.0)
		var closed: bool = eng.blocked_reason(m) != "" and not eng.start(id)
		eng.sim_hour = fposmod(float(m.time_window.from) + 0.25, 24.0)
		var open: bool = eng.blocked_reason(m) == ""
		ok = _sub("time_window", closed and open, "closed at %.1f: %s, open at %.1f: %s" % [fposmod(float(m.time_window.to) + 2.0, 24.0), closed, eng.sim_hour, open]) and ok
	eng.free()
	return ok


## First timed step: sit still until the timer runs out, check the fail, retry from the checkpoint, finish.
func _play_timer_fail(id: String) -> bool:
	var eng := _engine()
	_fresh(eng)
	var m: Dictionary = eng.catalog[id]
	# the LAST goal played against a clock, so the retry has to restore money paid out before its checkpoint
	var last_timed := -1
	var on := {}
	for i in m.steps.size():
		var s: Dictionary = m.steps[i]
		if s.type == "timer":
			on[str(s.get("name", "Time"))] = true
		elif s.type == "timer_stop":
			on.erase(str(s.get("name", "Time")))
		elif s.type == "drive_to" or (s.type in Missions.GOAL_TYPES and not on.is_empty()):
			last_timed = i
	if last_timed < 0:
		eng.free()
		return true
	_begin(eng, m)
	var m0: int = eng.money()
	_drive(eng, func(e: Node) -> bool: return e.step_i == last_timed)
	var cp_step: int = eng.cp.step
	var cp_money: int = eng.cp.money
	# sit still (away from the goal) until something gives
	eng.sim_pos += Vector3(30.0, 0.0, 0.0)
	for k in 2000:
		if eng.state != "running":
			break
		eng.tick(5.0)
	var ok := _sub("timer_fail", eng.state == "failed" and eng.fail_reason != "", "state %s, reason '%s'" % [eng.state, eng.fail_reason])
	var saved := Settings.load_slot(1)
	ok = _sub("fail_saved", int(saved.stats.failed) == 1, "failed count %s" % saved.stats.failed) and ok
	eng.retry()
	ok = _sub("retry", eng.state == "running" and eng.step_i > cp_step and eng.money() == cp_money,
		"after retry: step %d (checkpoint %d), money £%d (checkpoint £%d)" % [eng.step_i, cp_step, eng.money(), cp_money]) and ok
	_drive(eng)
	var want_r := m0 + _payouts(m) + int(eng.last_result.get("bonus", 0))      # challenges met pay a bonus
	ok = _sub("retry_pass", eng.state == "idle" and eng.last_result.get("passed", false) and eng.money() == want_r,
		"money £%d, want £%d" % [eng.money(), want_r]) and ok
	eng.free()
	return ok


func _play_wreck(id: String) -> bool:
	var eng := _engine()
	_fresh(eng)
	var m: Dictionary = eng.catalog[id]
	if not bool(m.get("fail", {}).get("car_destroyed", false)):
		eng.free()
		return true
	_begin(eng, m)
	# wreck the car once the first checkpoint is reached (or at the second goal)
	_drive(eng, func(e: Node) -> bool: return int(e.cp.step) >= 0)
	eng.sim_destroyed = true
	eng.tick(0.25)
	var ok := _sub("wreck_fail", eng.state == "failed" and eng.fail_reason.contains("wreck"), "state %s, '%s'" % [eng.state, eng.fail_reason])
	eng.retry()
	ok = _sub("wreck_retry", eng.state == "running" and not eng.sim_destroyed, "state %s" % eng.state) and ok
	_drive(eng)
	ok = _sub("wreck_pass", eng.last_result.get("passed", false), "after a wreck and retry") and ok
	eng.free()
	return ok


func _play_left_area(id: String) -> bool:
	var eng := _engine()
	_fresh(eng)
	var m: Dictionary = eng.catalog[id]
	var area := {}
	for s in m.steps:
		if s.type == "fail_if" and s.has("left_area"):
			area = s.left_area
	if area.is_empty():
		eng.free()
		return true
	_begin(eng, m)
	_drive(eng, func(e: Node) -> bool: return e.fail_rules.has("left_area"))
	eng.sim_pos = Vector3(float(area.x) + float(area.radius) + 100.0, 0.0, float(area.z))
	eng.tick(0.25)
	var ok := _sub("left_area_fail", eng.state == "failed" and eng.fail_reason == str(area.get("text", "You left the area")),
		"state %s, '%s'" % [eng.state, eng.fail_reason])
	eng.retry()
	_drive(eng)
	ok = _sub("left_area_pass", eng.last_result.get("passed", false), "finished after the retry") and ok
	eng.free()
	return ok


## Reach the first checkpoint, then start a brand-new engine from the save and finish from there.
func _play_resume(id: String) -> bool:
	var eng := _engine()
	_fresh(eng)
	var m: Dictionary = eng.catalog[id]
	if _checkpoints(m) == 0:
		eng.free()
		return true
	_begin(eng, m)
	var m0: int = eng.money()
	_drive(eng, func(e: Node) -> bool: return int(e.cp.step) >= 0)
	var cp_step: int = eng.cp.step
	var flags: Dictionary = eng.flags.duplicate()
	eng.free()
	var eng2 := _engine()
	eng2.use_slot(1)
	var ok := _sub("resume_saved", eng2.resume_saved(), "resume entry %s" % eng2.save.resume)
	ok = _sub("resume_state", eng2.step_i > cp_step and eng2.flags == flags, "step %d after checkpoint %d, flags %s vs %s" % [eng2.step_i, cp_step, eng2.flags, flags]) and ok
	_drive(eng2)
	var want_s := m0 + _payouts(m) + int(eng2.last_result.get("bonus", 0))
	ok = _sub("resume_pass", eng2.last_result.get("passed", false) and eng2.money() == want_s,
		"money £%d, want £%d" % [eng2.money(), want_s]) and ok
	eng2.free()
	return ok


# ---------- engine features not used by the 1.5.0 jobs ----------

func _fixture() -> void:
	var eng := _engine()
	_fresh(eng)
	var m := {
		"id": "fixture_story", "title": "Fixture", "kind": "story", "start": {"x": 0.0, "z": 0.0},
		"time_window": {"from": 20.0, "to": 2.0},
		"steps": [
			{"type": "set_time", "hour": 23.5},
			{"type": "say", "speaker": "Kit", "text": "Block line.", "time": 1.0, "block": true},
			{"type": "say", "speaker": "Kit", "text": "Queued line.", "time": 1.0},
			{"type": "spawn_marker", "id": "m1", "x": 50.0, "z": 0.0, "label": "A"},
			{"type": "goto", "x": 50.0, "z": 0.0, "radius": 10.0, "vehicle": "foot", "label": "Walk there"},
			{"type": "checkpoint", "x": 50.0, "z": 0.0},
			{"type": "clear_marker", "id": "m1"},
			{"type": "fail_if", "on_foot": true},
			{"type": "goto", "x": 120.0, "z": 0.0, "radius": 10.0, "vehicle": "car", "hold": 1.0, "label": "Park and wait"},
			{"type": "fail_clear"},
			{"type": "wait", "time": 1.0},
			{"type": "payout", "amount": 5},
		],
	}
	var errs: PackedStringArray = Missions.validate(m)
	eng.add_mission(m)
	var subs := [0]
	eng.subtitle.connect(func(_a: String, _b: String, _c: float) -> void: subs[0] += 1)
	eng.sim_hour = 12.0
	var closed: bool = not eng.start("fixture_story")
	eng.sim_hour = 21.0
	var ok: bool = errs.is_empty() and closed and eng.start("fixture_story")
	var hour_set := is_equal_approx(eng.sim_hour, 23.5)
	# walking goal: arriving in the car must not count
	eng.sim_in_vehicle = true
	eng.sim_pos = Vector3(50, 0, 0)
	for k in 12: eng.tick(0.25)
	var car_refused: bool = eng.step_i == 4
	var marker_up: bool = eng.markers.has("m1")
	_drive(eng, func(e: Node) -> bool: return e.fail_rules.has("on_foot"))
	eng.sim_in_vehicle = false
	eng.tick(0.25)
	var foot_fail: bool = eng.state == "failed"
	eng.retry()
	var marker_back: bool = eng.markers.has("m1") == false  # cleared after the checkpoint, so not restored
	eng.sim_in_vehicle = true
	_drive(eng)
	var d := Settings.load_slot(1)
	ok = ok and hour_set and marker_up and car_refused and foot_fail and marker_back and eng.last_result.get("passed", false) \
		and int(d.mission) == 1 and "fixture_story" in d.done and subs[0] >= 2
	_report("fixture_all_step_types", ok, "validate %s, window %s, set_time %s, marker %s, foot-only %s, on_foot fail %s, story save mission=%s done=%s, subtitles %d" % [
		errs, closed, hour_set, marker_up, car_refused, foot_fail, d.mission, d.done, subs[0]])
	eng.free()


func _schema_rejects() -> void:
	var bad := [
		{"id": "a", "title": "t", "kind": "side", "start": {"x": 0, "z": 0}, "steps": [{"type": "teleport"}]},
		{"id": "b", "title": "t", "kind": "side", "start": {"x": 0, "z": 0}, "steps": [{"type": "deliver", "flag": "x", "x": 0, "z": 0}]},
		{"id": "c", "title": "t", "kind": "heist", "start": {"x": 0, "z": 0}, "steps": [{"type": "wait", "time": 1}]},
		{"id": "d", "title": "t", "kind": "side", "start": {"x": 0, "z": 0}, "steps": [{"type": "pickup", "flag": "x", "x": 0, "z": 0}]},
		{"id": "e", "title": "t", "kind": "side", "start": {"x": 0, "z": 0}, "steps": [{"type": "timer_stop", "name": "T"}]},
		{"title": "t", "kind": "side", "start": {"x": 0, "z": 0}, "steps": []},
	]
	var caught := 0
	for m in bad:
		if not Missions.validate(m).is_empty():
			caught += 1
	_report("schema_rejects_bad", caught == bad.size(), "%d of %d broken missions rejected" % [caught, bad.size()])


func _save_upgrade() -> void:
	var v1 := {"version": 1, "mission": 2, "checkpoint": 1, "money": 340, "done": ["m1", "m2"], "side": {}, "time": "x"}
	var d := Settings.upgrade_save(v1)
	var ok: bool = int(d.version) == Settings.SAVE_VERSION and int(d.money) == 340 and int(d.mission) == 2 \
		and d.resume is Dictionary and d.stats.has("fares") and d.phone is Array and d.done.size() == 2
	# round trip through the file
	Settings.save_slot(2, d)
	var back := Settings.load_slot(2)
	ok = ok and int(back.money) == 340 and int(back.version) == Settings.SAVE_VERSION and back.done == ["m1", "m2"]
	_report("save_upgrade_v1_to_v2", ok, "version %s, money %s, keys %s" % [back.get("version"), back.get("money"), back.keys()])


## Driving side jobs (taxi, parcels, marsh) start only from a car; story missions and the map colours don't care.
func _car_gate(eng: Node) -> void:
	_fresh(eng)
	var wrong: Array = []
	var tried := 0
	for id in eng.order:
		var m: Dictionary = eng.catalog[id]
		var cat := str(m.get("category", ""))
		var want: bool = m.kind == "side" and cat in ["taxi", "parcel", "marsh"]
		if Missions.needs_car(m) != want:
			wrong.append("%s needs_car %s" % [id, Missions.needs_car(m)])
		if not want:
			continue
		tried += 1
		eng.sim_pos = Vector3(float(m.start.x), 0.0, float(m.start.z))
		eng.sim_hour = fposmod(float(m.time_window.from) + 0.5, 24.0) if m.has("time_window") else 12.0
		eng.sim_in_vehicle = false
		var why: String = eng.blocked_reason(m)
		if not why.contains("car") or eng.start(id) or eng.blocked_reason(m, false) != "":
			wrong.append("%s on foot: '%s'" % [id, why])
			eng.abort(false)
			continue
		eng.sim_in_vehicle = true
		if not eng.start(id):
			wrong.append("%s in a car: '%s'" % [id, eng.blocked_reason(m)])
		eng.abort(false)
	# a side job with "vehicle": "any" goals counts as driving; an all-on-foot one does not
	var any_job := {"id": "g1", "title": "t", "kind": "side", "start": {"x": 0, "z": 0}, "steps": [{"type": "goto", "x": 1, "z": 1}]}
	var foot_job := {"id": "g2", "title": "t", "kind": "side", "start": {"x": 0, "z": 0}, "steps": [{"type": "goto", "x": 1, "z": 1, "vehicle": "foot"}]}
	if not Missions.needs_car(any_job) or Missions.needs_car(foot_job):
		wrong.append("vehicle any/foot rule")
	_report("side_jobs_need_a_car", wrong.is_empty() and tried > 0, "%d driving jobs checked; wrong: %s" % [tried, wrong if not wrong.is_empty() else "none"])


func _offer_scan(eng: Node) -> void:
	_fresh(eng)
	var id: String = eng.order[0]
	var m: Dictionary = eng.catalog[id]
	eng.sim_pos = Vector3(float(m.start.x), 0.0, float(m.start.z))
	eng.sim_speed = 0.0
	eng.sim_hour = fposmod(float(m.time_window.from) + 0.5, 24.0) if m.has("time_window") else 12.0
	eng.tick(1.1)
	var markers: Array = eng.get_map_markers()
	var ok: bool = not eng.offer_here.is_empty() and eng.offer_here.id == id and not markers.is_empty() and markers.size() <= Missions.OFFER_MAX
	_report("offers_near_player", ok, "in the start circle of %s: offered %s, %d map markers" % [id, eng.offer_here.get("id", "-"), markers.size()])


# ---------- story systems (2.0.0): every new step type in one mission, played by the fake player ----------

func _systems_mission() -> Dictionary:
	return {
		"id": "fixture_systems", "title": "Systems fixture", "kind": "side", "start": {"x": 0.0, "z": 0.0},
		"fists_only": true,
		"challenge": {"kind": "under_time", "value": 99999, "reward": 25},
		"steps": [
			{"type": "challenge", "kind": "no_alarms", "reward": 50},
			{"type": "challenge", "kind": "not_wanted", "reward": 10},
			{"type": "challenge", "kind": "take_over", "flag": "take", "value": 300, "reward": 30, "label": "Take over £300"},
			{"type": "spawn_boat", "id": "launch1", "style": "launch", "x": 10.0, "z": 0.0, "heading": 90.0,
				"ai": {"mode": "follow", "target": "player"}},
			{"type": "boat_to", "x": 200.0, "z": 0.0, "radius": 25.0, "label": "Take the launch", "tag": "boat"},
			{"type": "remove_boat", "id": "launch1"},
			{"type": "enter_interior", "interior": "warehouse", "label": "Get inside"},
			{"type": "checkpoint", "tag": "cp_inside"},
			{"type": "stealth_zone", "interior": "warehouse", "response": "fail", "fail_text": "Seen",
				"guards": [{"route": ["guard_1", "guard_2"]}, {"route": [[0.0, 0.0], [5.0, 5.0]]}]},
			{"type": "take_object", "interior": "warehouse", "object": "cash", "flag": "cash", "tag": "take"},
			{"type": "search_objects", "interior": "warehouse", "flag": "pallet", "item": "Pallet of boxes", "kind": "hands",
				"right": "random", "objects": [{"marker": "pallet_1"}, {"marker": "pallet_2"}]},
			{"type": "stealth_end"},
			{"type": "exit_interior", "interior": "warehouse"},
			{"type": "deliver", "flag": "cash", "x": 300.0, "z": 0.0, "vehicle": "foot"},
			{"type": "deliver", "flag": "pallet", "x": 310.0, "z": 0.0, "vehicle": "foot"},
			{"type": "interior_set", "interior": "havisham", "reset": true, "portal": "front", "enabled": true},
			{"type": "enter_interior", "interior": "havisham"},
			{"type": "set_clocks", "interior": "havisham"},
			{"type": "use_object", "interior": "havisham", "object": "safe"},
			{"type": "exit_interior", "interior": "havisham"},
			{"type": "ghost", "do": "spawn", "id": "lady", "kind": "lady", "x": 400.0, "z": 0.0},
			{"type": "ghost_lead", "id": "lady", "kind": "lady", "route": [[400.0, 0.0], [450.0, 20.0]]},
			{"type": "ghost", "do": "say", "id": "lady", "text": "This way."},
			{"type": "ghost", "do": "vanish", "id": "lady"},
			{"type": "ghost", "do": "passenger", "text": "Not the bridge."},
			{"type": "photo", "spot": "fixture_spot", "x": 460.0, "z": 0.0, "label": "Take a photo"},
			{"type": "follow_unseen", "route": [[470.0, 0.0], [520.0, 0.0]], "speed": 1.2},
			{"type": "spawn_crew", "crew": "lantern_boys", "count": 3, "x": 530.0, "z": 0.0, "mode": "melee"},
			{"type": "crew_action", "do": "fists_only", "on": true},
			{"type": "crew_action", "do": "ally", "crew": "lantern_boys", "other": "brook_end"},
			{"type": "crew_action", "do": "post", "crew": "lantern_boys", "x": 535.0, "z": 0.0},
			{"type": "defeat_crew", "crew": "lantern_boys", "label": "Beat them", "tag": "defeat"},
			{"type": "survive_waves", "crew": "brook_end", "waves": [2, 3], "x": 540.0, "z": 0.0, "time": 2.0},
			{"type": "clear_crew"},
			{"type": "switch_character", "a": {"id": "sam", "kind": "foot", "x": 550.0, "z": 0.0},
				"b": {"id": "kit", "kind": "car", "x": 560.0, "z": 0.0, "style": "estate"}},
			{"type": "goto", "x": 600.0, "z": 0.0, "radius": 10.0, "as": "kit", "label": "Kit drives round", "tag": "as_kit"},
			{"type": "switch_to", "id": "sam"},
			{"type": "switch_end"},
			{"type": "climb_to", "surface": "waghorn", "label": "Climb the statue"},
			{"type": "climb_to", "surface": "waghorn", "down": true, "label": "Climb down"},
			{"type": "chase", "mode": "follow", "target": {"style": "estate", "path": [[700.0, 0.0], [900.0, 0.0]], "speed": 12.0}},
			{"type": "chase", "mode": "catch", "target": {"style": "van", "path": [[900.0, 0.0], [1000.0, 0.0]], "speed": 10.0},
				"radius": 10.0},
			{"type": "chase", "mode": "escape", "by": "police", "level": 2, "x": 1200.0, "z": 0.0},
			{"type": "wanted", "level": 2},
			{"type": "lose_police"},
			{"type": "loot", "x": 1300.0, "z": 0.0, "required": 2, "into": "loaded", "value_flag": "take",
				"items": [{"x": 1310.0, "z": 0.0, "item": "Holdall of notes", "value": 200},
					{"x": 1320.0, "z": 0.0, "item": "Crate", "kind": "hands", "value": 150}]},
			{"type": "payout", "amount": 100},
		],
	}


func _fixture_systems() -> void:
	var eng := _engine()
	_fresh(eng)
	var m := _systems_mission()
	var errs: PackedStringArray = Missions.validate(m)
	eng.add_mission(m)
	var m0: int = eng.money()
	eng.sim_pos = Vector3.ZERO
	eng.sim_in_vehicle = true
	var ok: bool = errs.is_empty() and eng.start("fixture_systems")
	var tag := func(e: Node, t: String) -> bool:
		return e.state == "running" and e.step_i >= 0 and str(e.active.steps[e.step_i].get("tag", "")) == t
	# a boat goal: being there in the car does not count
	_drive(eng, func(e: Node) -> bool: return tag.call(e, "boat"))
	var g: Vector2 = eng.goal_pos()
	eng.sim_pos = Vector3(g.x, 0, g.y)
	eng.sim_in_vehicle = true
	eng.sim_in_boat = false
	for k in 6: eng.tick(0.25)
	var boat_refused: bool = tag.call(eng, "boat")
	eng.sim_in_boat = true
	for k in 3: eng.tick(0.25)
	var boat_ok: bool = not tag.call(eng, "boat")
	# inside goals: at the same x, z out on the street does not count
	_drive(eng, func(e: Node) -> bool: return tag.call(e, "take"))
	var inside_now: String = eng.sim_inside
	g = eng.goal_pos()
	eng.sim_pos = Vector3(g.x, 0, g.y)
	eng.sim_in_vehicle = false
	eng.sim_inside = ""
	for k in 6: eng.tick(0.25)
	var outside_refused: bool = tag.call(eng, "take")
	var stealth_span: bool = eng.sys.spans.has("stealth")
	# an alarm in a "fail" zone fails the mission; the retry goes back inside with the guards
	eng.sim_alarm = true
	eng.tick(0.25)
	var alarm_fail: bool = eng.state == "failed" and eng.fail_reason == "Seen"
	eng.retry()
	var back_inside: bool = eng.sim_inside == "warehouse" and eng.sys.spans.has("stealth") and eng.sys.alarms == 0
	# defeat_crew waits while they stand; "as" goals wait for the right character
	_drive(eng, func(e: Node) -> bool: return tag.call(e, "defeat"))
	eng.sim_crews_standing = true
	for k in 6: eng.tick(0.25)
	var crew_wait: bool = tag.call(eng, "defeat")
	eng.sim_crews_standing = false
	_drive(eng, func(e: Node) -> bool: return tag.call(e, "as_kit"))
	var switched: bool = eng.sim_as == "sam"
	g = eng.goal_pos()
	eng.sim_pos = Vector3(g.x, 0, g.y)
	for k in 6: eng.tick(0.25)
	var as_refused: bool = tag.call(eng, "as_kit")
	_drive(eng)
	var res: Dictionary = eng.last_result
	var chal: Array = res.get("challenges", [])
	var met := {}
	for c in chal:
		met[str(c.kind)] = bool(c.met)
	var bonus_ok: bool = int(res.get("bonus", -1)) == 105 and met.get("no_alarms", false) and met.get("under_time", false) \
		and met.get("take_over", false) and not met.get("not_wanted", true)
	var paid_ok: bool = eng.money() == m0 + 100 + 105 and int(res.get("earned", 0)) == 205
	var tidy: bool = eng.sys.spans.is_empty() and eng.sys.boats.is_empty() and eng.state == "idle"
	ok = ok and boat_refused and boat_ok and inside_now == "warehouse" and outside_refused and stealth_span and alarm_fail \
		and back_inside and crew_wait and switched and as_refused and res.get("passed", false) and bonus_ok and paid_ok and tidy
	_report("fixture_story_systems", ok, "validate %s, boat refused %s / ok %s, inside %s, outside refused %s, stealth span %s, alarm fail %s, back inside %s, crew wait %s, switch %s, as refused %s, passed %s, bonus %s %s, money %d (want %d), tidy %s" % [
		errs, boat_refused, boat_ok, inside_now, outside_refused, stealth_span, alarm_fail, back_inside, crew_wait, switched,
		as_refused, res.get("passed", false), res.get("bonus", -1), met, eng.money() - m0, 205, tidy])
	# every new step type appears in the fixture
	var seen := {}
	for s in m.steps:
		seen[str(s.type)] = true
	var missing: Array = []
	for t in Missions.MissionSystems.TYPES:
		if not seen.has(t):
			missing.append(t)
	_report("fixture_covers_new_types", missing.is_empty(), "missing: %s" % (missing if not missing.is_empty() else "none"))
	# broken story-system steps are rejected
	var bad_steps := [
		{"type": "enter_interior", "interior": "castle"},
		{"type": "stealth_zone", "guards": []},
		{"type": "spawn_crew", "crew": "nobody", "count": 2, "x": 0, "z": 0},
		{"type": "switch_character", "a": {"id": "sam", "kind": "foot"}},
		{"type": "search_objects", "flag": "x", "objects": [{"x": 0, "z": 0}], "right": 3},
		{"type": "chase", "mode": "follow", "target": {"path": [[0, 0]], "speed": 0}},
		{"type": "challenge", "kind": "speedrun"},
		{"type": "ghost", "do": "spawn", "id": "g", "kind": "dragon", "x": 0, "z": 0},
		{"type": "loot", "items": [{"x": 0, "z": 0}], "required": 3, "x": 0, "z": 0},
		{"type": "boat_to", "x": 0, "z": 0, "vehicle": "hovercraft"},
		{"type": "climb_to", "surface": "nowhere"},
		{"type": "take_object", "interior": "warehouse", "object": "nothing_here", "flag": "a"},
	]
	var caught := 0
	for bs in bad_steps:
		var bm := {"id": "bad", "title": "t", "kind": "side", "start": {"x": 0, "z": 0}, "steps": [bs]}
		if not Missions.validate(bm).is_empty():
			caught += 1
	_report("schema_rejects_bad_systems", caught == bad_steps.size(), "%d of %d broken story-system steps rejected" % [caught, bad_steps.size()])
	eng.free()


## Checkpoint inside the warehouse, quit, and resume in a fresh engine: back inside, guards back, finish.
func _fixture_systems_resume() -> void:
	var eng := _engine()
	_fresh(eng)
	var m := _systems_mission()
	eng.add_mission(m)
	var m0: int = eng.money()
	eng.sim_pos = Vector3.ZERO
	eng.start("fixture_systems")
	_drive(eng, func(e: Node) -> bool: return int(e.cp.step) >= 0 and e.step_i > int(e.cp.step) + 1)
	var cp_step: int = eng.cp.step
	eng.free()
	var eng2 := _engine()
	eng2.use_slot(1)
	eng2.add_mission(_systems_mission())
	var resumed: bool = eng2.resume_saved()
	var inside_ok: bool = eng2.sim_inside == "warehouse" and eng2.sys.spans.has("stealth") and eng2.step_i > cp_step
	_drive(eng2)
	var ok: bool = resumed and inside_ok and eng2.last_result.get("passed", false) and eng2.money() == m0 + 205
	_report("fixture_systems_resume", ok, "resumed %s, inside %s (%s), passed %s, money %d (want %d)" % [
		resumed, inside_ok, eng2.sim_inside, eng2.last_result.get("passed", false), eng2.money() - m0, 205])
	eng2.free()