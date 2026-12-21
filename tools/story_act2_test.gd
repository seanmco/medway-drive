extends SceneTree
## Headless test for the Act 2 story content ("Satis", missions 6 to 11 in docs/STORY_MODE.md):
## data integrity (chapters, scenes, texts, cast ids, one challenge each, fists only in Gillingham Front),
## the chapter chain from story_05 to story_11 played with a fake player that teleports from goal to goal,
## the challenge bonus accounting, the texts that link each mission to the next, and a rough play-time
## estimate along sat-nav routes (every mission should be 6 to 15 minutes). Never touches real saves.
##   godot --headless --path . --script res://tools/story_act2_test.gd
## Prints "TEST <name> PASS|FAIL" lines and "TEST story_act2 PASS|FAIL (n failed)"; exit code 1 on any failure.

const Missions = preload("res://scripts/missions.gd")
const Settings = preload("res://scripts/settings.gd")
const Crews = preload("res://scripts/crews.gd")

const IDS := ["story_06", "story_07", "story_08", "story_09", "story_10", "story_11"]
const TITLES := ["Ghost Walk", "Stopped Clocks", "The Lady on the Walls", "Under the Lines", "The Dockyard Job", "Gillingham Front"]
const CHALLENGES := ["no_alarms", "not_wanted", "take_over", "under_time", "no_damage"]
const SCENE_FILE := "res://data/story/scenes_act2.json"
const TEXT_FILE := "res://data/story/texts_act2.json"
## Rough time a player spends on steps the sat-nav cannot measure (seconds).
const STEP_SECS := {"enter_interior": 25.0, "exit_interior": 25.0, "set_clocks": 150.0, "use_object": 15.0,
	"take_object": 30.0, "photo": 20.0, "climb_to": 35.0, "carry": 15.0, "load_vehicle": 15.0, "defeat_crew": 75.0,
	"lose_police": 90.0, "chase": 100.0, "say": 4.0, "phone_call": 15.0, "phone_text": 3.0, "interact": 10.0}
const CAR_MS := 11.0            # m/s along a sat-nav route through town
const FOOT_MS := 3.0            # m/s on foot between stops (a jog); careful following is timed by its own speed
const MIN_MIN := 6.0
const MAX_MIN := 15.0
## The challenge bonuses the missions are meant to pay. The data files carry "reward": 0 until
## tools/mission_playtest.gd counts the bonus in its retry and resume checks; this test plays the chain with these
## values whenever a file still has 0, so the bonus accounting is exercised either way.
const INTENDED_REWARD := {"story_06": 50, "story_07": 100, "story_08": 75, "story_09": 150, "story_10": 250, "story_11": 100}
## The Corn Exchange clock as tools/blender/lm_corn_exchange.py builds it: the front runs F0 -> F1 (the first two
## points of the mapped outline in scripts/lm_rochester.gd), the clock hangs 2.1 m out from the middle of the front,
## 8.8 m above the model's base at y 6.0.
const CX_F0 := Vector2(-1836.9, -8.7)
const CX_F1 := Vector2(-1829.6, 1.5)
const CX_INSIDE := Vector2(-1815.0, -12.0)

var fails := 0
var passes := 0
var nav: Nav


func check(name: String, ok: bool, detail := "") -> void:
	if ok:
		passes += 1
	else:
		fails += 1
	print("TEST %s %s%s" % [name, "PASS" if ok else "FAIL", ("  " + detail) if detail != "" else ""])


func _clean() -> void:
	for i in range(1, Settings.SLOTS + 1):
		var p := Settings.slot_path(i)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _engine() -> Node:
	var e: Node = Missions.new()
	e.setup(null)
	_clean()
	e.use_slot(1)
	return e


func _initialize() -> void:
	Settings.slot_prefix = "user://storytest_act2_"
	_clean()
	nav = Nav.new()
	nav.load_all()
	var e := _engine()
	_test_catalog(e)
	_test_cast_scenes_texts(e)
	_test_rules(e)
	_test_places(e)
	_test_world_rules(e)
	e.free()
	_test_chain()
	_test_missed_challenges()
	_test_estimates()
	_clean()
	print("TEST story_act2 %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails > 0 else 0)


func _mine(e: Node) -> Array:
	var out := []
	for id in IDS:
		if e.catalog.has(id):
			out.append(e.catalog[id])
	return out


# ---------------- catalogue ----------------

func _test_catalog(e: Node) -> void:
	var errs := []
	for s in e.load_errors:
		for id in IDS:
			if str(s).contains(id):
				errs.append(s)
	check("act2_load_without_errors", errs.is_empty(), str(errs))
	var bad := []
	for i in IDS.size():
		var m: Dictionary = e.catalog.get(IDS[i], {})
		if m.is_empty():
			bad.append(IDS[i] + " missing")
			continue
		if str(m.title) != TITLES[i] or int(m.get("chapter", 0)) != 6 + i or int(m.get("act", 0)) != 2 \
				or str(m.kind) != "story" or str(m.get("category", "")) != "story":
			bad.append("%s title/chapter/act/kind" % IDS[i])
	check("act2_missions_present", bad.is_empty(), str(bad))


# ---------------- cast, scenes and texts ----------------

func _test_cast_scenes_texts(e: Node) -> void:
	var cast: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/cast.json")).cast
	var sf = JSON.parse_string(FileAccess.get_file_as_string(SCENE_FILE))
	var tf = JSON.parse_string(FileAccess.get_file_as_string(TEXT_FILE))
	check("act2_files_parse", sf is Dictionary and tf is Dictionary and sf.has("scenes") and tf.has("texts"))
	if not (sf is Dictionary and tf is Dictionary):
		return
	var bad := []
	var used := {}
	var bookends := []
	for m in _mine(e):
		var n_scenes := 0
		for s in m.steps:
			match str(s.type):
				"scene":
					n_scenes += 1
					used[str(s.id)] = true
					if not e.scenes.has(str(s.id)):
						bad.append("%s scene %s not loaded" % [m.id, s.id])
				"say":
					# a cast id, or a plain name for a stranger ("Havisham's man")
					var sp := str(s.speaker)
					if sp == "" or (sp == sp.to_lower() and not cast.has(sp)):
						bad.append("%s say speaker %s" % [m.id, sp])
				"phone_text":
					if not cast.has(str(s.get("from", ""))) or str(s.get("text", "")) == "":
						bad.append("%s phone_text %s" % [m.id, s.get("ref", "?")])
				"phone_call":
					if not cast.has(str(s.from)):
						bad.append("%s phone_call from %s" % [m.id, s.from])
				"actor":
					if not (cast.get(str(s.id), {}).get("look") is Dictionary):
						bad.append("%s actor %s undressed" % [m.id, s.id])
		if n_scenes < 2:
			bookends.append(m.id)
	for sid in sf.scenes:
		var sc: Dictionary = sf.scenes[sid]
		var marks: Dictionary = sc.get("marks", {})
		var last := -1.0
		var end := 0.0
		for c in sc.cues:
			if float(c.at) < last:
				bad.append("%s cues out of order at %.1f" % [sid, float(c.at)])
			last = float(c.at)
			end = maxf(end, float(c.at) + float(c.get("dur", 0.0)))
			match str(c.do):
				"say":
					if not cast.has(str(c.who)) or str(c.text) == "":
						bad.append("%s say who %s" % [sid, c.who])
				"place", "walk":
					if not (cast.get(str(c.actor), {}).get("look") is Dictionary):
						bad.append("%s %s undressed" % [sid, c.actor])
				"call":
					for r in c.get("remove_cast", []):
						if not cast.has(str(r)):
							bad.append("%s remove_cast %s" % [sid, r])
					if c.has("phone_call") and not cast.has(str(c.phone_call.from)):
						bad.append("%s call from %s" % [sid, c.phone_call.from])
			for k in ["to", "from"]:
				if c.has(k) and c[k] is String and not marks.has(c[k]):
					bad.append("%s mark %s missing" % [sid, c[k]])
		if end > 60.0:
			bad.append("%s runs %.0f s (keep scenes short)" % [sid, end])
		if not used.has(sid):
			bad.append("scene %s never played" % sid)
	for t in tf.texts:
		if not cast.has(str(tf.texts[t].from)) or str(tf.texts[t].text) == "":
			bad.append("text %s" % t)
	for s in tf.schedule:
		if not tf.texts.has(str(s.text)) or not e.catalog.has(str(s.after)):
			bad.append("schedule %s" % s)
	check("act2_cast_scenes_texts", bad.is_empty(), str(bad))
	check("act2_intro_and_outro_scenes", bookends.is_empty(), str(bookends))
	# every mission (and the end of Act 1) sends a text that points at the next one
	var linked := []
	for a in ["story_05", "story_06", "story_07", "story_08", "story_09", "story_10"]:
		var found := false
		for s in tf.schedule:
			if str(s.after) == a:
				found = true
		if not found:
			linked.append(a)
	check("act2_texts_link_missions", linked.is_empty(), "no text after: %s" % [linked])


# ---------------- rules: challenges, checkpoints, fists only ----------------

func _test_rules(e: Node) -> void:
	var bad := []
	for m in _mine(e):
		var ch = m.get("challenge", null)
		var n_ch := 0
		if ch is Dictionary:
			n_ch = 1
		elif ch is Array:
			n_ch = ch.size()
		for s in m.steps:
			if str(s.type) == "challenge":
				n_ch += 1
		if n_ch != 1 or not (ch is Dictionary) or not (str(ch.kind) in CHALLENGES) or str(ch.get("label", "")) == "":
			bad.append("%s challenge" % m.id)
		var cps := 0
		for s in m.steps:
			if str(s.type) == "checkpoint":
				cps += 1
		if cps < 4:
			bad.append("%s only %d checkpoints" % [m.id, cps])
	check("act2_one_challenge_and_checkpoints", bad.is_empty(), str(bad))
	# Gillingham Front: fists only, every crew comes to fight hand to hand, never a weapon
	var m11: Dictionary = e.catalog.get("story_11", {})
	var fists: bool = bool(m11.get("fists_only", false))
	var rule_on := false
	var armed := []
	for s in m11.get("steps", []):
		if str(s.type) == "crew_action" and str(s.get("do", "")) == "fists_only" and bool(s.get("on", false)):
			rule_on = true
		if str(s.type) in ["spawn_crew", "survive_waves"] and str(s.get("crew", "")) != "gate_lads" and str(s.get("mode", "")) != "melee":
			armed.append(str(s.crew))
		if str(s.type) == "spawn_crew" and str(s.get("crew", "")) == "gate_lads" and str(s.get("mode", "")) != "bystander":
			armed.append("gate_lads not bystanders")
	check("act2_gillingham_fists_only", fists and rule_on and armed.is_empty(), "fists_only %s, rule step %s, armed %s" % [fists, rule_on, armed])


# ---------------- places in the world ----------------

func _poly_len_to(pts: PackedVector2Array, p: Vector2) -> Array:
	# [distance from p to the route, metres along the route to that nearest point]
	var best := INF
	var along := 0.0
	var acc := 0.0
	for i in range(1, pts.size()):
		var q := Geometry2D.get_closest_point_to_segment(p, pts[i - 1], pts[i])
		var d := p.distance_to(q)
		if d < best:
			best = d
			along = acc + pts[i - 1].distance_to(q)
		acc += pts[i - 1].distance_to(pts[i])
	return [best, along]


func _test_places(e: Node) -> void:
	# Ghost Walk: the clock photographed is the Corn Exchange clock on the model, and the tour stops under it
	var c := (CX_F0 + CX_F1) * 0.5
	var a := (CX_F1 - CX_F0).normalized()
	var d := Vector2(a.y, -a.x)
	if (CX_INSIDE - c).dot(d) < 0.0:
		d = -d
	var clock := c - d * 2.1
	var clock_y := 6.0 + 8.8
	var bad := []
	var m6: Dictionary = e.catalog.get("story_06", {})
	var steps: Array = m6.get("steps", [])
	var photo_ok := false
	for k in steps.size():
		var s: Dictionary = steps[k]
		if str(s.type) == "photo" and str(s.spot) == "corn_exchange_clock":
			photo_ok = Vector2(float(s.x), float(s.z)).distance_to(clock) < 1.0 and absf(float(s.get("y", 0.0)) - clock_y) < 1.0
			if not photo_ok:
				bad.append("photo spot (%.1f, %.1f, %.1f), clock at (%.1f, %.1f, %.1f)" % [s.x, s.get("y", 0.0), s.z, clock.x, clock_y, clock.y])
		if str(s.type) == "scene" and str(s.id) == "m6_corn_exchange":
			var w: Dictionary = steps[k - 1]
			var wp := Vector2(float(w.x), float(w.z))
			var h: Dictionary = nav.snap(wp)
			if wp.distance_to(clock) > 15.0 or h.is_empty() or nav.names[nav.e_name[h.e]] != "High Street":
				bad.append("tour stop (%.1f, %.1f) is %.0f m from the clock" % [wp.x, wp.y, wp.distance_to(clock)])
	if not photo_ok and bad.is_empty():
		bad.append("no corn_exchange_clock photo")
	check("act2_corn_exchange_clock", bad.is_empty(), str(bad))
	# Gillingham Front: the minibus is out before the Brook End van comes, on the way it will follow
	var m11: Dictionary = e.catalog.get("story_11", {})
	var st11: Array = m11.get("steps", [])
	var bi := -1
	var ci := -1
	var from := Vector2.INF
	for k in st11.size():
		var s: Dictionary = st11[k]
		if str(s.type) == "crew_action" and str(s.get("do", "")) == "block_road":
			bi = k
		if str(s.type) == "chase" and str(s.get("crew", "")) == "brook_end":
			ci = k
		if ci < 0 and str(s.type) == "checkpoint" and s.has("x"):
			from = Vector2(float(s.x), float(s.z))
	var why := ""
	if bi < 0 or ci < 0:
		why = "block %d chase %d" % [bi, ci]
	elif bi > ci:
		why = "the minibus comes out after the chase (step %d > %d): the chase clears the van first" % [bi, ci]
	elif str(st11[bi].get("stop_crew", "")) != "brook_end":
		why = "stop_crew %s" % st11[bi].get("stop_crew", "")
	else:
		var ch: Dictionary = st11[ci]
		var goal := Vector2(float(ch.x), float(ch.z))
		var rt: Dictionary = nav.route(from, Vector2.ZERO, goal)
		var bp := Vector2(float(st11[bi].x), float(st11[bi].z))
		if rt.is_empty():
			why = "no route"
		else:
			var r: Array = _poly_len_to(rt.pts, bp)
			if float(r[0]) > Crews.BLOCK_R * 0.5 or float(r[1]) > float(rt.length) - float(ch.get("radius", 20.0)) - 10.0:
				why = "minibus %.1f m off the route, %.0f m along it of %.0f" % [r[0], r[1], rt.length]
	check("act2_minibus_on_the_chase_route", why == "", why)


func _test_world_rules(e: Node) -> void:
	var bad := []
	for m in _mine(e):
		var steps: Array = m.steps
		var value := 0
		var has_loot := false
		for k in steps.size():
			var s: Dictionary = steps[k]
			if str(s.type) == "loot":
				has_loot = true
				var n: int = (s.items as Array).size()
				for it in s.items:
					value += int(it.get("value", 0))
				# "required" lets the player leave by driving 25 m from the loading point; at the car that point
				# moves with the van, so a partial take could never end the step
				if int(s.get("required", n)) < n and str(s.get("at", "")) == "car":
					bad.append("%s step %d: required %d of %d at the car" % [m.id, k, s.required, n])
			if str(s.type) == "spawn_vehicle":
				# a mission car is not in the save: after each checkpoint before the car is used, it is made again
				var sp := Vector2(float(s.x), float(s.z))
				for j in range(k + 1, steps.size()):
					var g: Dictionary = steps[j]
					if not (str(g.type) in ["goto", "load_vehicle"]) or not g.has("x"):
						continue
					if Vector2(float(g.x), float(g.z)).distance_to(sp) > 10.0:
						continue
					var cp := -1
					for q in range(j - 1, -1, -1):
						if str(steps[q].type) == "checkpoint":
							cp = q
							break
					var again := false
					for q in range(cp + 1, j):
						if str(steps[q].type) == "spawn_vehicle" and str(steps[q].id) == str(s.id):
							again = true
					if cp > k and not again:
						bad.append("%s: %s used at step %d after checkpoint %d, not spawned again" % [m.id, s.id, j, cp])
					break
		var ch = m.get("challenge", {})
		if ch is Dictionary and str(ch.get("kind", "")) == "take_over" and has_loot and int(ch.value) != value:
			bad.append("%s take_over %d but the loot is worth %d" % [m.id, ch.value, value])
	check("act2_loot_and_mission_cars", bad.is_empty(), str(bad))


func _test_missed_challenges() -> void:
	# headless play meets every challenge; here a guard raises the alarm once, so the challenge is missed and no
	# bonus is paid, while the mission itself still passes (no response fails these zones)
	var bad := []
	for id in ["story_06", "story_07", "story_08", "story_09"]:
		var e := _engine()
		var m: Dictionary = e.catalog[id]
		m.challenge["reward"] = maxi(int(m.challenge.get("reward", 0)), int(INTENDED_REWARD[id]))
		e.sim_pos = Vector3(float(m.start.x), 0.0, float(m.start.z))
		e.sim_in_vehicle = true
		var m0: int = e.money()
		e.start(id, true)
		var raised := false
		for k in 8000:
			if e.state != "running":
				break
			if not raised and e.sys != null and e.sys.spans.has("stealth"):
				e.sim_alarm = true
				raised = true
			var g: Vector2 = e.goal_pos()
			if g != Vector2.INF:
				e.sim_pos = Vector3(g.x, 0.0, g.y)
				e.sim_speed = 0.0
				var v := str(e.goal.get("vehicle", "any"))
				e.sim_in_vehicle = v != "foot"
				e.sim_inside = str(e.goal.get("inside", ""))
			e.tick(0.25)
		var res: Dictionary = e.last_result
		var pay := 0
		for s in m.steps:
			if str(s.type) == "payout":
				pay += int(s.amount)
		var met := false
		for c in res.get("challenges", []):
			met = met or bool(c.get("met", false))
		if not raised or not res.get("passed", false) or met or int(res.get("bonus", 0)) != 0 or e.money() != m0 + pay:
			bad.append("%s raised %s passed %s met %s bonus %d money +%d (%s)" % [id, raised, res.get("passed", false), met,
				int(res.get("bonus", 0)), e.money() - m0, e.fail_reason])
		e.abort(false)
		e.free()
	check("act2_missed_challenge_no_bonus", bad.is_empty(), str(bad))


# ---------------- the chain from story_05 to story_11 ----------------

func _drive(e: Node, limit := 8000) -> void:
	for k in limit:
		if e.state != "running":
			return
		var g: Vector2 = e.goal_pos()
		if g != Vector2.INF:
			e.sim_pos = Vector3(g.x, 0.0, g.y)
			e.sim_speed = 0.0
			var v := str(e.goal.get("vehicle", "any"))
			e.sim_in_vehicle = v != "foot"
			e.sim_in_boat = v == "boat"
			e.sim_inside = str(e.goal.get("inside", ""))
			if e.goal.has("as"):
				e.sim_as = str(e.goal.as)
		e.tick(0.25)


func _test_chain() -> void:
	var e := _engine()
	e.save.mission = 5
	var bad := []
	var money_bad := []
	var texts_bad := []
	for i in IDS.size():
		var id: String = IDS[i]
		if e.next_story_id() != id:
			bad.append("before %s next is %s" % [id, e.next_story_id()])
		var m: Dictionary = e.catalog[id]
		if int(m.challenge.get("reward", 0)) == 0:
			m.challenge["reward"] = int(INTENDED_REWARD[id])
		e.sim_pos = Vector3(float(m.start.x), 0.0, float(m.start.z))
		e.sim_speed = 0.0
		e.sim_in_vehicle = true
		e.sim_destroyed = false
		var m0: int = e.money()
		var pending0: int = e._pending_texts.size()
		if not e.start(id, true):
			bad.append("%s would not start" % id)
			continue
		_drive(e)
		var res: Dictionary = e.last_result
		if not res.get("passed", false):
			bad.append("%s failed: %s" % [id, e.fail_reason])
			continue
		if int(e.save.mission) != 6 + i:
			bad.append("%s left chapter %d" % [id, int(e.save.mission)])
		var pay := 0
		for s in m.steps:
			if str(s.type) == "payout":
				pay += int(s.amount)
		var reward := int(m.challenge.get("reward", 0))
		var met := 0
		for c in res.get("challenges", []):
			if c is Dictionary and c.get("met", false):
				met += 1
		var bonus := int(res.get("bonus", 0))
		if e.money() != m0 + pay + bonus or bonus != (reward if met == 1 else 0) or met != 1 or reward <= 0 \
				or (res.get("challenges", []) as Array).size() != 1:
			money_bad.append("%s money +%d (payouts %d, bonus %d, met %d, challenges %s)" % [id, e.money() - m0, pay, bonus, met, res.get("challenges", [])])
		if i < IDS.size() - 1 and e._pending_texts.size() <= pending0:
			texts_bad.append("%s queued no text" % id)
		for k in 260:
			e.tick(1.0)
	check("act2_chain_plays", bad.is_empty() and e.next_story_id() != "story_06", str(bad))
	check("act2_payouts_and_bonus", money_bad.is_empty(), str(money_bad))
	check("act2_texts_after_each", texts_bad.is_empty(), str(texts_bad))
	e.abort(false)
	e.free()


# ---------------- rough play time ----------------

func _route_len(a: Vector2, b: Vector2) -> float:
	if a.distance_to(b) < 15.0:
		return a.distance_to(b)
	var rt: Dictionary = nav.route(a, (b - a).normalized(), b)
	return float(rt.length) if not rt.is_empty() else a.distance_to(b) * 1.4


func _path_len(pts: Array) -> float:
	var t := 0.0
	for i in range(1, pts.size()):
		var a = pts[i - 1]
		var b = pts[i]
		if a is Array and b is Array:
			var pa := Vector2(float(a[0]), float(a[a.size() - 1]))
			var pb := Vector2(float(b[0]), float(b[b.size() - 1]))
			t += pa.distance_to(pb)
		else:
			t += 25.0
	return t


func _test_estimates() -> void:
	var e := _engine()
	var scenes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCENE_FILE)).scenes
	var out := []
	var bad := []
	for id in IDS:
		var m: Dictionary = e.catalog[id]
		var pos := Vector2(float(m.start.x), float(m.start.z))
		var secs := 0.0
		var credit := 0.0        # metres a chase or a police escape has already covered towards the next drive
		for s in m.steps:
			var t := str(s.type)
			if t in ["goto", "drive_to", "walk_to"] and s.has("x") and not s.has("inside"):
				var q := Vector2(float(s.x), float(s.z))
				var foot: bool = t == "walk_to" or str(s.get("vehicle", "any")) == "foot"
				if foot:
					secs += pos.distance_to(q) * 1.3 / FOOT_MS
				else:
					secs += maxf(_route_len(pos, q) - credit, 0.0) / CAR_MS
					credit = 0.0
				pos = q
			elif t == "follow_unseen":
				secs += _path_len(s.route) / float(s.get("speed", 1.4)) + 20.0
			elif t == "ghost_lead":
				secs += _path_len(s.route) / 1.6 + 10.0
			elif t == "scene" and scenes.has(str(s.id)):
				var end := 0.0
				for c in scenes[str(s.id)].cues:
					end = maxf(end, float(c.at) + float(c.get("dur", 0.0)))
				secs += end
			elif t == "loot":
				secs += 35.0 * float(s.get("required", (s.items as Array).size()))
			elif t == "survive_waves":
				secs += 45.0 * (s.waves as Array).size()
			elif t == "stealth_zone":
				secs += 20.0
			elif STEP_SECS.has(t):
				secs += float(STEP_SECS[t])
				if t in ["chase", "lose_police"]:
					credit += float(STEP_SECS[t]) * CAR_MS * 0.5
			if s.has("x") and t in ["load_vehicle", "checkpoint", "chase"]:
				pos = Vector2(float(s.x), float(s.z))
		var mins := secs / 60.0
		out.append("%s %.1f min" % [id, mins])
		if mins < MIN_MIN or mins > MAX_MIN:
			bad.append("%s %.1f min" % [id, mins])
	check("act2_play_time_6_to_15_min", bad.is_empty(), ", ".join(out))
	e.free()
