extends SceneTree
## Headless test for Act 1 story missions 4 "Sales Centre" and 5 "Low Tide" (data/missions/story_04.json,
## story_05.json, data/story/scenes_act1_m45.json, texts_act1_m45.json) and the climb_to change in story_02:
## the chapter chain 1 -> 5, scene / text / cast references, the phone schedule linking the missions, one
## optional challenge each, the places (warehouse markers, the Egypt Bay shore, the boat route along the Thames
## on navigable water), a clean play-through with the challenge bonus, and a resume from EVERY checkpoint in a
## fresh engine that finishes with the right money (payouts + bonus). Never touches real saves.
##   godot --headless --path . --script res://tools/story_act1_m45_test.gd
## Prints "TEST <name> PASS|FAIL" lines and "TEST story_act1_m45 PASS|FAIL (n failed)"; exit code 1 on a failure.

const Missions = preload("res://scripts/missions.gd")
const Settings = preload("res://scripts/settings.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Climb = preload("res://scripts/climb.gd")
const Boat = preload("res://scripts/boat.gd")
const BoatModel = preload("res://scripts/boat_model.gd")

const IDS := ["story_04", "story_05"]

var fails := 0
var passes := 0
var nav: Nav


func _init() -> void:
	Settings.slot_prefix = "user://story_m45_test_"
	_clean()
	Terrain.setup()
	nav = Nav.new()
	nav.load_all()
	var eng := _engine()
	_check_catalog(eng)
	_check_refs(eng)
	_check_schedule(eng)
	_check_challenges(eng)
	_check_m2_climb(eng)
	_check_m4_places(eng)
	_check_m5_places(eng)
	eng.free()
	for id in IDS:
		_play_clean(id)
		_play_resume_all(id)
	_clean()
	print("TEST story_act1_m45 %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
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


func _clean() -> void:
	for s in range(1, Settings.SLOTS + 1):
		var p := Settings.slot_path(s)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


# ---------------------------------------------------------------------------------------------- data

func _check_catalog(eng: Node) -> void:
	var errs: Array = []
	for e in eng.load_errors:
		if str(e).substr(0, 9) in ["story_01.", "story_02.", "story_03.", "story_04.", "story_05."]:
			errs.append(e)
	# the chain: chapter n is offered once chapters 1..n-1 are done
	eng.use_slot(1)
	eng.save = Settings.new_save()
	var chain: Array = []
	for n in range(1, 6):
		var id: String = eng.next_story_id()
		chain.append(id)
		eng.save.mission = n
		eng.save.done.append(id)
	var want := ["story_01", "story_02", "story_03", "story_04", "story_05"]
	var acts_ok := true
	for id in want:
		if not eng.catalog.has(id) or int(eng.catalog[id].get("act", 0)) != 1 or str(eng.catalog[id].kind) != "story":
			acts_ok = false
	_report("m45_catalog_and_chain", errs.is_empty() and chain == want and acts_ok,
		"load errors %s, chain %s" % [errs, chain])


func _check_refs(eng: Node) -> void:
	var cast := {}
	var cd = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/cast.json"))
	for k in cd.cast:
		cast[k] = true
	var bad: Array = []
	var scenes_used := 0
	for id in IDS:
		var m: Dictionary = eng.catalog[id]
		for s in m.steps:
			match str(s.type):
				"scene":
					scenes_used += 1
					var sc: Dictionary = eng.scenes.get(str(s.id), {})
					if sc.is_empty():
						bad.append("%s: no scene %s" % [id, s.id])
						continue
					var last := -1.0
					var marks: Dictionary = sc.get("marks", {})
					for c in sc.cues:
						if float(c.at) < last:
							bad.append("%s: cues out of order" % s.id)
						last = float(c.at)
						if str(c.do) == "say" and not cast.has(str(c.who)):
							bad.append("%s: unknown speaker %s" % [s.id, c.who])
						if str(c.do) in ["place", "walk"] and not cast.has(str(c.actor)):
							bad.append("%s: unknown actor %s" % [s.id, c.actor])
						for k in ["to", "from"]:
							if str(c.do) in ["cam", "place", "walk"] and c.has(k) and not marks.has(str(c[k])):
								bad.append("%s: no mark %s" % [s.id, c[k]])
				"say":
					if not cast.has(str(s.speaker)):
						bad.append("%s: say speaker %s" % [id, s.speaker])
				"phone_text":
					if str(s.get("text", "")) == "":
						bad.append("%s: text %s unresolved" % [id, s.get("ref", "")])
		# an intro and an outro scene, as every Act 1 mission has
		var first := ""
		var last_scene := ""
		for s in m.steps:
			if str(s.type) == "scene":
				if first == "":
					first = str(s.id)
				last_scene = str(s.id)
		if first == "" or first == last_scene:
			bad.append("%s: needs an intro and an outro scene" % id)
	_report("m45_scene_text_cast_refs", bad.is_empty(), "%d scenes; problems: %s" % [scenes_used, bad if not bad.is_empty() else "none"])


func _check_schedule(eng: Node) -> void:
	var links := {}
	var bad: Array = []
	for e in eng.text_schedule:
		var after := str(e.get("after", ""))
		if not eng.texts.has(str(e.get("text", ""))):
			bad.append("missing text " + str(e.get("text", "")))
		links[after] = int(links.get(after, 0)) + 1
	var ok: bool = bad.is_empty() and links.has("story_03") and links.has("story_04") and links.has("story_05")
	_report("m45_phone_schedule_links", ok, "texts after: %s; problems: %s" % [links, bad if not bad.is_empty() else "none"])


## The mission's one challenge: the mission-level "challenge", or a "challenge" step (armed part-way through, so
## story_05's clock starts at the launch, not on the beach).
func _challenge_of(m: Dictionary) -> Dictionary:
	var c = m.get("challenge")
	if c is Dictionary:
		return c
	for s in m.steps:
		if str(s.type) == "challenge":
			return s
	return {}


func _check_challenges(eng: Node) -> void:
	var out: Array = []
	var ok := true
	for id in IDS:
		var m: Dictionary = eng.catalog[id]
		var c := _challenge_of(m)
		var n := 1 if m.get("challenge") is Dictionary else 0
		for s in m.steps:
			if str(s.type) == "challenge":
				n += 1
		var cps := 0
		for s in m.steps:
			if str(s.type) == "checkpoint":
				cps += 1
		ok = ok and n == 1 and int(c.get("reward", 0)) > 0 and cps >= 3
		out.append("%s: %d challenge (%s), %d checkpoints" % [id, n, c.get("kind", "-"), cps])
	_report("m45_one_challenge_each", ok, "; ".join(out))


## story_02: the cone comes down off Waghorn by climbing (climb_to up and down), and the cone's prompt sits on top.
func _check_m2_climb(eng: Node) -> void:
	var m: Dictionary = eng.catalog["story_02"]
	var ups := 0
	var downs := 0
	var carry_y := -INF
	var order_ok := false
	var seen_up := false
	for s in m.steps:
		if str(s.type) == "climb_to" and str(s.surface) == "waghorn":
			if bool(s.get("down", false)):
				downs += 1
				order_ok = seen_up and carry_y > -INF
			else:
				ups += 1
				seen_up = true
		if str(s.type) == "carry" and str(s.get("flag", "")) == "cone":
			carry_y = float(s.get("y", -INF))
	var top := Terrain.height(Climb.STATUE_C.x, Climb.STATUE_C.y) + 0.12 + 3.45
	var ok := ups == 1 and downs == 1 and order_ok and absf(carry_y - (top + 0.9)) < 0.6
	_report("m2_cone_by_climbing", ok, "climb up %d, down %d, order %s, cone prompt y %.2f (plinth top %.2f)" % [ups, downs, order_ok, carry_y, top])


func _road(p: Vector2) -> float:
	var s := nav.snap(p)
	return INF if s.is_empty() else p.distance_to(s.point)


func _check_m4_places(eng: Node) -> void:
	var m: Dictionary = eng.catalog["story_04"]
	var bad: Array = []
	var ih: Node = Interiors.new()
	var van: Vector3 = ih.marker("warehouse", "van_out")
	for o in ["cash", "pallet_1", "pallet_2"]:
		if not ih.marker("warehouse", o).is_finite():
			bad.append("no object " + o)
	ih.free()
	var loots := 0
	var reset_first := false
	var entered := false
	for s in m.steps:
		if str(s.type) == "interior_set" and str(s.get("interior", "")) == "warehouse" and bool(s.get("reset", false)) and not entered:
			reset_first = true
		if str(s.type) == "enter_interior":
			entered = true
		if str(s.type) == "loot":
			loots += 1
			# the load prompt rides on the getaway vehicle wherever it was parked (or put back by a retry);
			# x, z (van_out) is only the headless fallback
			if str(s.get("at", "")) != "car":
				bad.append("loot is not loaded at the car")
			if Vector2(float(s.x), float(s.z)).distance_to(Vector2(van.x, van.z)) > 1.0:
				bad.append("loot fallback load point is not at van_out")
			for it in s.items:
				if not it.has("y"):
					bad.append("loot item %s not resolved inside" % it.get("object", "?"))
		if str(s.type) == "survive_waves":
			var vf := Vector2(float(s.van_from[0]), float(s.van_from[1]))
			if _road(vf) > 10.0:
				bad.append("Lantern Boys' van starts off the road")
	# a replay (or a new attempt after giving up) in the same session must find the cash and pallets back
	if not reset_first:
		bad.append("no warehouse reset before going in")
	_report("m4_warehouse_places", bad.is_empty() and loots == 2, "%d loot steps, van_out %s; problems: %s" % [loots, van, bad if not bad.is_empty() else "none"])


func _check_m5_places(eng: Node) -> void:
	var m: Dictionary = eng.catalog["story_05"]
	var bad: Array = []
	var sp := Vector2(float(m.spawn.x), float(m.spawn.z))
	if Boat.water_at(sp.x, sp.y):
		bad.append("spawn is in the water")
	var pts: Array = []
	var launch := Vector2.INF
	for s in m.steps:
		match str(s.type):
			"spawn_boat":
				launch = Vector2(float(s.x), float(s.z))
				if not Boat.navigable(launch.x, launch.y, 0.8):
					bad.append("launch spawns on mud")
			"boat_to":
				var q := Vector2(float(s.x), float(s.z))
				if not Boat.navigable(q.x, q.y, 1.2):
					bad.append("boat goal %s not navigable" % q)
				if not pts.is_empty() or q.distance_to(launch) > 20.0:
					pts.append(q)      # the boarding goal is the launch itself; the route starts after the chase
			"chase":
				var f := Vector2(float(s.from[0]), float(s.from[1]))
				for k in int(s.get("count", 1)):
					if not Boat.navigable(f.x + 8.0 * k, f.y + 6.0 * k, 1.2):
						bad.append("RIB %d spawns off the water" % k)
			"loot":
				var lp := Vector2(float(s.x), float(s.z))
				if Boat.water_at(lp.x, lp.y) and Boat.depth_at(lp.x, lp.y) > 0.3:
					bad.append("load point is in the water")
				if launch != Vector2.INF and lp.distance_to(launch) > 9.0:
					bad.append("load point is far from the launch")
				for it in s.items:
					if Boat.water_at(float(it.x), float(it.z)) and Boat.depth_at(float(it.x), float(it.z)) > 0.0:
						bad.append("box in the water")
	# the route along the shore stays on water (sampled every 10 m; a few metres of mud bank allowed)
	var dry := 0
	var total := 0.0
	for k in range(1, pts.size()):
		var a: Vector2 = pts[k - 1]
		var b: Vector2 = pts[k]
		total += a.distance_to(b)
		var n := int(a.distance_to(b) / 10.0)
		for j in n + 1:
			var q := a.lerp(b, float(j) / maxf(n, 1))
			if not Boat.navigable(q.x, q.y, 1.0):
				dry += 1
	if dry > 30:
		bad.append("%d dry samples on the route" % dry)
	# the boarding point must be reachable from the bank (car_entry REACH 3 m from the hull)
	var bank := launch + Vector2(0.0, 5.0)
	if launch != Vector2.INF and (Boat.water_at(bank.x, bank.y) and Boat.depth_at(bank.x, bank.y) > 0.6):
		bad.append("no bank beside the launch")
	# checkpoint restarts move the car to the restart point: every one must be dry land, never the launch's water
	# (a "boat" checkpoint without x, z would drop the car on the launch, its last goal)
	for s in m.steps:
		if str(s.type) == "checkpoint":
			if not (s.has("x") and s.has("z")):
				bad.append("checkpoint '%s' has no restart point" % s.name)
				continue
			var c := Vector2(float(s.x), float(s.z))
			if Boat.water_at(c.x, c.y) and Boat.depth_at(c.x, c.y) > -0.5:
				bad.append("checkpoint '%s' restarts in the water" % s.name)
			# no road within 2 km: restart only where the mission's own spawn already puts Sam or the car
			var car := Vector2(float(m.spawn.car.x), float(m.spawn.car.z))
			if c.distance_to(sp) > 5.0 and c.distance_to(car) > 5.0:
				bad.append("checkpoint '%s' restarts away from the spawn" % s.name)
	# the tide challenge is armed at the launch (after the loading and the ambush scene) and can be beaten:
	# launch -> route end, plus the outro scene, at 85 % of the launch's top speed
	var armed_at := -1
	var board_at := -1
	for i in m.steps.size():
		var s: Dictionary = m.steps[i]
		if str(s.type) == "challenge" and armed_at < 0:
			armed_at = i
		if str(s.type) == "boat_to" and board_at < 0:
			board_at = i
	if armed_at < 0 or board_at < 0 or armed_at > board_at or str(m.steps[armed_at - 1].type) != "scene":
		bad.append("under_time not armed between the ambush scene and boarding")
	var outro := 0.0
	var last_sc: Dictionary = eng.scenes.get("m5_taken", {})
	for cue in last_sc.get("cues", []):
		outro = maxf(outro, float(cue.at) + float(cue.get("dur", 0.0)))
	var route := (launch.distance_to(pts[0]) if not pts.is_empty() and launch != Vector2.INF else 0.0) + total
	var top := float(BoatModel.STYLES["launch"].top)
	var need := route / (0.85 * top) + outro
	var limit := float(_challenge_of(m).get("value", 0.0))
	if need > limit:
		bad.append("under_time %.0f s cannot be beaten (needs %.0f s)" % [limit, need])
	# camera marks over the water must sit above the surface (above_ground measures from the seabed)
	for sid in ["m5_low_tide", "m5_brice", "m5_taken"]:
		var marks: Dictionary = eng.scenes.get(sid, {}).get("marks", {})
		for k in marks:
			var d: Dictionary = marks[k]
			var p3 := Vector3(float(d.pos[0]), float(d.pos[1]), float(d.pos[2]))
			if d.has("above_ground"):
				p3.y = Terrain.height(p3.x, p3.z) + float(d.above_ground)
			var floor_y := Terrain.height(p3.x, p3.z)
			if Boat.water_at(p3.x, p3.z):
				floor_y = maxf(floor_y, Boat.surface_y())
			if p3.y < floor_y + (0.0 if str(k).ends_with("_mark") else 1.5):
				bad.append("%s mark %s at y %.1f, surface %.1f" % [sid, k, p3.y, floor_y])
	_report("m5_shore_and_route", bad.is_empty() and pts.size() >= 4,
		"%d boat goals, %.1f km of route, %d dry samples, tide clock needs %.0f of %.0f s; problems: %s" % [pts.size(),
		total / 1000.0, dry, need, limit, bad if not bad.is_empty() else "none"])


# ---------------------------------------------------------------------------------------------- play

func _payouts(m: Dictionary) -> int:
	var t := 0
	for s in m.steps:
		if s.type == "payout":
			t += int(s.amount)
	return t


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
		eng.tick(0.25)


func _begin(eng: Node, m: Dictionary) -> bool:
	eng.sim_pos = Vector3(float(m.start.x), 0.0, float(m.start.z))
	eng.sim_speed = 0.0
	eng.sim_in_vehicle = true
	eng.sim_destroyed = false
	eng.sim_hour = 12.0
	return eng.start(m.id)


func _play_clean(id: String) -> void:
	_clean()
	var eng := _engine()
	eng.use_slot(1)
	var m: Dictionary = eng.catalog[id]
	var m0: int = eng.money()
	var ok := _begin(eng, m)
	_drive(eng)
	var res: Dictionary = eng.last_result
	var bonus := int(res.get("bonus", 0))
	var met := false
	for c in res.get("challenges", []):
		met = met or bool(c.met)
	var reward := int(_challenge_of(m).get("reward", 0))
	ok = ok and res.get("passed", false) and met and bonus == reward and eng.money() == m0 + _payouts(m) + bonus
	_report(id + "_clean_with_challenge", ok, "passed %s, challenge met %s, bonus £%d (reward £%d), money £%d (want £%d), %.0f s simulated" % [
		res.get("passed", false), met, bonus, reward, eng.money() - m0, _payouts(m) + reward, float(res.get("time", 0.0))])
	eng.free()


## Resume from every checkpoint in turn in a fresh engine: back at the right step with the right flags, and the
## mission finishes with payouts + the challenge bonus (the bonus is part of the earnings).
func _play_resume_all(id: String) -> void:
	var probe := _engine()
	var m: Dictionary = probe.catalog[id]
	var cps: Array = []
	for i in m.steps.size():
		if str(m.steps[i].type) == "checkpoint":
			cps.append(i)
	probe.free()
	var out: Array = []
	var all_ok := true
	for ci in cps:
		_clean()
		var eng := _engine()
		eng.use_slot(1)
		var m0: int = eng.money()
		_begin(eng, eng.catalog[id])
		_drive(eng, func(e: Node) -> bool: return int(e.cp.step) >= ci)
		var cp_step: int = eng.cp.step
		var flags: Dictionary = eng.flags.duplicate()
		var spans: Dictionary = eng.sys.spans.duplicate()
		eng.free()
		var eng2 := _engine()
		eng2.use_slot(1)
		var resumed: bool = eng2.resume_saved()
		var state_ok: bool = eng2.step_i > cp_step and eng2.flags == flags and eng2.sys.spans.keys() == spans.keys()
		_drive(eng2)
		var res: Dictionary = eng2.last_result
		var want := m0 + _payouts(m) + int(res.get("bonus", 0))
		var ok: bool = resumed and state_ok and res.get("passed", false) and eng2.money() == want and int(res.get("bonus", 0)) > 0
		all_ok = all_ok and ok
		out.append("cp@%d %s" % [cp_step, "ok" if ok else "FAIL(resumed %s state %s passed %s money %d want %d)" % [
			resumed, state_ok, res.get("passed", false), eng2.money(), want]])
		eng2.free()
	_report(id + "_resume_every_checkpoint", all_ok and not cps.is_empty(), ", ".join(out))
