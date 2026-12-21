extends SceneTree
## Act 3 data checks (docs/STORY_MODE.md missions 12 to 15, the epilogue, the ghost hunts and the Lantern Boys turf
## runs). Headless: Godot --headless --path . --script res://tools/story_act3_test.gd
## Prints one TEST line per check and "TEST story_act3 PASS/FAIL (n failed)" at the end.
##
## What it checks, per mission (data/missions/story_12..16, ghost_*, turf_*):
##   - it loads without errors, has the right kind / chapter / act and a challenge;
##   - an intro scene near the start and an outro scene near the end, every scene id known;
##   - a checkpoint after every stage (at most MAX_GOALS_BETWEEN goal steps between two checkpoints);
##   - the content rules: the Gate Lads only as bystanders, no fists_only outside mission 11, known crews;
##   - the clean play-through passes, pays its payouts and every challenge is met (the sim meets them all);
## and for the act: the chapter chain 11 -> 12 -> ... -> 16 through next_story_id(), every cast id used in the act 3
## scenes and texts exists in data/story/cast.json, every cue mark is defined, every scheduled text exists and
## follows a real mission.
##
## Where things stand (act3_geometry), per mission and per act 3 scene, against the real map data (the play-tester
## only checks road distance, and skips every off-road step):
##   - every point (goals, ghost / guard / lead routes, crew posts, search objects, loot, chase paths, scene marks)
##     is on the map and not in the river (data/water_mask.png), unless it is a boat step;
##   - no point and no stretch of a walked route (ghost, guard, lead; sampled every 1.5 m) is inside a mapped
##     building footprint (data/tiles), unless it is deliberately raised (an explicit y more than 2 m above the
##     ground: a castle wall top); an explicit y is never below the ground;
##   - every chase target path point is within 12 m of a drivable road (data/nav.json);
##   - a no_alarms challenge only where an alarm does not simply fail the mission (else it can never be missed).

const Missions = preload("res://scripts/missions.gd")
const Settings = preload("res://scripts/settings.gd")

const STORY := ["story_12", "story_13", "story_14", "story_15", "story_16"]
const SIDE := ["ghost_castle", "ghost_amherst", "ghost_upnor", "ghost_bluebell", "ghost_stones",
	"turf_gillingham", "turf_rainham"]
const SCENE_FILES := ["res://data/story/scenes_act3.json", "res://data/story/scenes_act3_side.json"]
const TEXT_FILE := "res://data/story/texts_act3.json"
const CAST_FILE := "res://data/story/cast.json"
const CREWS := ["lantern_boys", "brice", "havisham", "brook_end", "player_crew", "gate_lads"]
const STAGE_TYPES := ["goto", "drive_to", "pickup", "deliver", "walk_to", "interact", "carry", "load_vehicle",
	"enter_interior", "exit_interior", "take_object", "use_object", "set_clocks", "boat_to", "climb_to",
	"follow_unseen", "ghost_lead", "photo", "search_objects", "loot", "chase", "defeat_crew", "survive_waves",
	"lose_police"]
const MAX_GOALS_BETWEEN := 3

var fails := 0
var passes := 0


func _init() -> void:
	Settings.slot_prefix = "user://test_story_act3_"
	_clean_saves()
	var eng := _engine()
	var cast := _cast_ids()
	_report("cast_loaded", cast.size() > 5, "%d cast ids" % cast.size())

	var mine: Array = STORY + SIDE
	var errs: Array = []
	for e in eng.load_errors:
		for id in mine:
			if str(e).contains(id):
				errs.append(e)
	_report("act3_loads", errs.is_empty(), "errors: %s" % ("; ".join(errs) if not errs.is_empty() else "none"))

	for id in mine:
		if not eng.catalog.has(id):
			_report("mission " + id, false, "not in the catalog")
			continue
		_check_mission(eng, id)

	_check_chain()
	_check_scenes(cast)
	_check_texts(eng, cast)
	_check_geometry(eng)

	eng.free()
	_clean_saves()
	print("TEST story_act3 %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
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


func _clean_saves() -> void:
	for s in range(1, Settings.SLOTS + 1):
		var p := Settings.slot_path(s)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _cast_ids() -> Dictionary:
	var out := {}
	var d: Variant = _json(CAST_FILE)
	if d is Dictionary:
		var c: Variant = d.get("cast", d)
		if c is Dictionary:
			for k in c:
				out[str(k)] = true
		elif c is Array:
			for e in c:
				if e is Dictionary and e.has("id"):
					out[str(e.id)] = true
	return out


# ---------- one mission ----------

func _check_mission(eng: Node, id: String) -> void:
	var m: Dictionary = eng.catalog[id]
	var why: Array = []
	var steps: Array = m.steps
	# kind, chapter, act
	if id in STORY:
		var want_ch := 12 + STORY.find(id)
		if str(m.kind) != "story" or int(m.get("chapter", 0)) != want_ch or int(m.get("act", 0)) != 3:
			why.append("kind/chapter/act %s/%s/%s (want story/%d/3)" % [m.kind, m.get("chapter"), m.get("act"), want_ch])
	else:
		if str(m.kind) != "side":
			why.append("kind %s" % m.kind)
		if id.begins_with("ghost_"):
			var tw: Variant = m.get("time_window")
			if not (tw is Dictionary) or float(tw.from) != 21.0 or float(tw.to) != 4.0:
				why.append("ghost hunts are night only (21:00 to 04:00)")
	# challenge
	var ch: Variant = m.get("challenge")
	if ch == null or (ch is Array and (ch as Array).is_empty()):
		why.append("no challenge")
	# a no_alarms challenge must be missable: some stealth zone has to answer an alarm with something but a fail
	var chs: Array = (ch as Array) if ch is Array else ([ch] if ch is Dictionary else [])
	for c in steps:
		if str(c.type) == "challenge":
			chs.append(c)
	for c in chs:
		if str(c.get("kind", "")) == "no_alarms":
			var soft := false
			for s in steps:
				if str(s.type) == "stealth_zone" and str(s.get("response", "fail")) != "fail":
					soft = true
			if not soft:
				why.append("no_alarms can never be missed: every stealth zone fails the mission on an alarm")
	# intro and outro scenes
	var first_scene := -1
	var last_scene := -1
	for i in steps.size():
		if str(steps[i].type) == "scene":
			if first_scene < 0:
				first_scene = i
			last_scene = i
			if not eng.scenes.has(str(steps[i].get("id", ""))):
				why.append("step %d: unknown scene %s" % [i, steps[i].get("id")])
	if first_scene < 0 or first_scene > 3:
		why.append("no intro scene in the first steps")
	if last_scene < steps.size() - 3:
		why.append("no outro scene in the last steps")
	# a checkpoint after every stage
	var run := 0
	var worst := 0
	var cps := 0
	for s in steps:
		if str(s.type) == "checkpoint":
			cps += 1
			run = 0
		elif str(s.type) in STAGE_TYPES:
			run += 1
			worst = maxi(worst, run)
	if worst > MAX_GOALS_BETWEEN:
		why.append("%d goal steps in a row without a checkpoint" % worst)
	if cps < (4 if id in STORY else 2):
		why.append("only %d checkpoints" % cps)
	# content rules
	if m.get("fists_only", false):
		why.append("fists_only is mission 11's")
	for i in steps.size():
		var s: Dictionary = steps[i]
		var crew := str(s.get("crew", ""))
		if crew != "" and not (crew in CREWS):
			why.append("step %d: unknown crew %s" % [i, crew])
		if crew == "gate_lads" and str(s.type) == "spawn_crew" and str(s.get("mode", "")) != "bystander":
			why.append("step %d: the Gate Lads are bystanders only" % i)
		if crew == "gate_lads" and str(s.type) in ["defeat_crew", "survive_waves", "chase"]:
			why.append("step %d: the Gate Lads never fight or chase" % i)
	# clean play-through with every challenge met
	var play := _play(eng, id)
	if play != "":
		why.append(play)
	_report("mission " + id, why.is_empty(), str(m.title) if why.is_empty() else "; ".join(why))


func _payouts(m: Dictionary) -> int:
	var t := 0
	for s in m.steps:
		if s.type == "payout":
			t += int(s.amount)
	return t


func _play(_eng: Node, id: String) -> String:
	var eng := _engine()
	eng.use_slot(1)
	var m: Dictionary = eng.catalog[id]
	var passed := [false]
	eng.mission_passed.connect(func(_i: String, _e: int) -> void: passed[0] = true)
	var m0: int = eng.money()
	eng.sim_pos = Vector3(float(m.start.x), 0.0, float(m.start.z))
	eng.sim_in_vehicle = true
	eng.sim_hour = fposmod(float(m.time_window.from) + 0.5, 24.0) if m.has("time_window") else 12.0
	var out := ""
	if not eng.start(id):
		out = "would not start: %s" % eng.blocked_reason(m)
	else:
		for k in 8000:
			if eng.state != "running":
				break
			var g: Vector2 = eng.goal_pos()
			if g != Vector2.INF:
				eng.sim_pos = Vector3(g.x, 0.0, g.y)
				eng.sim_speed = 0.0
				var v := str(eng.goal.get("vehicle", "any"))
				eng.sim_in_vehicle = v != "foot"
				eng.sim_in_boat = v == "boat"
				eng.sim_inside = str(eng.goal.get("inside", ""))
			eng.tick(0.25)
		if not passed[0]:
			out = "clean run did not pass (state %s, fail '%s')" % [eng.state, eng.fail_reason]
		else:
			var res: Dictionary = eng.last_result
			var bonus := int(res.get("bonus", 0))
			if eng.money() != m0 + _payouts(m) + bonus:
				out = "money £%d, want £%d" % [eng.money(), m0 + _payouts(m) + bonus]
			var chal: Array = res.get("challenges", [])
			if chal.is_empty():
				out = "no challenge was evaluated"
			for c in chal:
				if not c.met:
					out = "challenge %s not met in the clean run" % c.kind
	_clean_saves()
	eng.free()
	return out


# ---------- the act ----------

## next_story_id() picks chapter save.mission + 1: from mission 11 done, the chain must run 12, 13, 14, 15, 16.
func _check_chain() -> void:
	var eng := _engine()
	eng.use_slot(1)
	eng.save.mission = 11
	var got: Array = []
	for k in STORY.size():
		var id: String = eng.next_story_id()
		got.append(id)
		if id == "":
			break
		eng.save.done.append(id)
		eng.save.mission = int(eng.save.mission) + 1
	var after: String = eng.next_story_id()
	_report("chapter_chain", got == STORY and after == "", "11 -> %s, then '%s'" % [" -> ".join(got), after])
	_clean_saves()
	eng.free()


func _check_scenes(cast: Dictionary) -> void:
	var bad: Array = []
	var count := 0
	for f in SCENE_FILES:
		var d: Variant = _json(f)
		if not (d is Dictionary) or not (d.get("scenes") is Dictionary):
			bad.append("%s does not parse" % f)
			continue
		for sid in d.scenes:
			count += 1
			var sc: Dictionary = d.scenes[sid]
			var marks: Dictionary = sc.get("marks", {})
			var last_at := -1.0
			for c in sc.get("cues", []):
				var at := float(c.get("at", 0.0))
				if at < last_at:
					bad.append("%s: cue at %.1f before %.1f" % [sid, at, last_at])
				last_at = at
				var who := str(c.get("who", c.get("actor", "")))
				if who != "" and not cast.has(who):
					bad.append("%s: unknown cast %s" % [sid, who])
				for key in ["to", "from"]:
					if c.has(key) and str(c.do) in ["cam", "place", "walk"] and not marks.has(str(c[key])):
						bad.append("%s: unknown mark %s" % [sid, c[key]])
				for r in c.get("remove_cast", []):
					if not cast.has(str(r)):
						bad.append("%s: remove_cast unknown %s" % [sid, r])
				if c.has("phone_call") and not cast.has(str(c.phone_call.get("from", ""))):
					bad.append("%s: call from unknown %s" % [sid, c.phone_call.get("from")])
	_report("act3_scenes", bad.is_empty() and count >= 30, "%d scenes; %s" % [count, "; ".join(bad) if not bad.is_empty() else "cast and marks all known"])


func _check_texts(eng: Node, cast: Dictionary) -> void:
	var bad: Array = []
	var d: Variant = _json(TEXT_FILE)
	if not (d is Dictionary):
		_report("act3_texts", false, "texts_act3.json does not parse")
		return
	for tid in d.texts:
		if not cast.has(str(d.texts[tid].get("from", ""))):
			bad.append("%s from unknown %s" % [tid, d.texts[tid].get("from")])
	var after_seen := {}
	for e in d.schedule:
		if not d.texts.has(str(e.text)):
			bad.append("schedule: unknown text %s" % e.text)
		if not eng.catalog.has(str(e.after)):
			bad.append("schedule: after unknown mission %s" % e.after)
		after_seen[str(e.after)] = true
	for id in ["story_11", "story_12", "story_13", "story_14", "story_15", "story_16"]:
		if not after_seen.has(id):
			bad.append("no text after %s" % id)
	# every phone_text ref in my missions resolves
	for id in STORY + SIDE:
		if not eng.catalog.has(id):
			continue
		for s in eng.catalog[id].steps:
			if str(s.type) == "phone_text" and s.has("ref") and not eng.texts.has(str(s.ref)):
				bad.append("%s: unknown text ref %s" % [id, s.ref])
	_report("act3_texts", bad.is_empty(), "%d texts, %d scheduled; %s" % [d.texts.size(), d.schedule.size(), "; ".join(bad) if not bad.is_empty() else "all linked"])


# ---------- where things stand ----------

const RAISED := 2.0          # m: an explicit y this far above the ground stands on something (a wall top)
const ROUTE_STEP := 1.5      # m: sampling of walked routes against building footprints
const CHASE_ROAD := 12.0     # m: a chase car's path point must be this close to a drivable road

var _meta := {}
var _mask: Image = null
var _tiles := {}             # "i_j" -> [[Rect2, PackedVector2Array, name], ...]
var _nav: Nav = null


func _check_geometry(eng: Node) -> void:
	_meta = _json("res://data/meta.json")
	var tex := load("res://data/water_mask.png") as Texture2D
	if tex != null:
		_mask = tex.get_image()
		if _mask.is_compressed():
			_mask.decompress()
	_nav = Nav.new()
	_nav.load_all()
	Terrain.setup()
	var bad: Array = []
	var n := 0
	var used_scenes := {}
	for id in STORY + SIDE:
		if not eng.catalog.has(id):
			continue
		var steps: Array = eng.catalog[id].steps
		var st: Dictionary = eng.catalog[id].start
		n += _pt(bad, "%s start" % id, Vector2(float(st.x), float(st.z)), NAN, false)
		for i in steps.size():
			var s: Dictionary = steps[i]
			var t := str(s.type)
			var tag := "%s step %d %s" % [id, i, t]
			var boat: bool = str(s.get("vehicle", "")) == "boat" or t in ["boat_to", "spawn_boat"]
			if t == "scene":
				used_scenes[str(s.get("id", ""))] = true
			if s.has("x") and s.has("z") and not (s.has("interior") and s.has("object")):
				n += _pt(bad, tag, Vector2(float(s.x), float(s.z)), float(s.y) if s.has("y") else NAN, boat)
			for k in ["from", "van_from", "post"]:
				if s.get(k) is Array and (s[k] as Array).size() >= 2:
					n += _pt(bad, tag + " " + k, Vector2(float(s[k][0]), float(s[k][1])), NAN, boat)
			if s.get("escape") is Dictionary and s.escape.has("x"):
				n += _pt(bad, tag + " escape", Vector2(float(s.escape.x), float(s.escape.z)), NAN, boat)
			for k in ["objects", "items"]:
				for o in s.get(k, []):
					if o is Dictionary and o.has("x"):
						n += _pt(bad, tag + " " + k, Vector2(float(o.x), float(o.z)), float(o.y) if o.has("y") else NAN, false)
			if s.get("route") is Array and str(s.get("interior", "")) == "":
				n += _route(bad, tag + " route", s.route)
			for g in s.get("guards", []):
				if g is Dictionary and g.get("route") is Array and str(s.get("interior", "")) == "":
					n += _route(bad, tag + " guard", g.route)
			if s.get("target") is Dictionary and s.target.get("path") is Array:
				var water_ok: bool = str(s.target.get("style", "")) in ["launch", "rib"]
				for p in s.target.path:
					var q := Vector2(float(p[0]), float(p[1]))
					n += _pt(bad, tag + " path", q, NAN, water_ok, false)
					if not water_ok:
						var sn: Dictionary = _nav.snap(q)
						if sn.is_empty() or q.distance_to(sn.point) > CHASE_ROAD:
							bad.append("%s path %s is off the road" % [tag, q])
	for f in SCENE_FILES:
		var d: Variant = _json(f)
		if not (d is Dictionary) or not (d.get("scenes") is Dictionary):
			continue
		for sid in d.scenes:
			for mk in d.scenes[sid].get("marks", {}):
				var m: Dictionary = d.scenes[sid].marks[mk]
				var pos: Array = m.get("pos", [])
				if pos.size() < 3:
					continue
				var q := Vector2(float(pos[0]), float(pos[2]))
				var ag := float(m.get("above_ground", 0.0))
				# actors stand on the ground; cameras up to a few metres up must not sit inside a building either
				n += _pt(bad, "scene %s mark %s" % [sid, mk], q, NAN, false, ag <= 8.0)
	_report("act3_geometry", bad.is_empty(), "%d points; %s" % [n, "; ".join(bad.slice(0, 12)) + (" ... %d more" % (bad.size() - 12) if bad.size() > 12 else "") if not bad.is_empty() else "on land, out of buildings, chase paths on roads"])


## One point: on the map, out of the water (unless water_ok), out of building footprints (unless raised).
func _pt(bad: Array, tag: String, q: Vector2, y: float, water_ok: bool, buildings := true) -> int:
	if q.x < float(_meta.x0) or q.y < float(_meta.z0) or q.x > float(_meta.x0) + float(_meta.w) or q.y > float(_meta.z0) + float(_meta.h):
		bad.append("%s %s is off the map" % [tag, q])
		return 1
	var g := Terrain.height(q.x, q.y)
	if not is_nan(y) and y < g - 0.6:
		bad.append("%s %s: y %.1f is under the ground (%.1f)" % [tag, q, y, g])
	if not water_ok and _water(q):
		bad.append("%s %s is in the river" % [tag, q])
	var raised := not is_nan(y) and y > g + RAISED
	if buildings and not raised:
		var b := _building(q)
		if b != "":
			bad.append("%s %s is inside a building (%s)" % [tag, q, b])
	return 1


## A walked route ([x, z] or [x, y, z] points; marker names are interior routes and skipped).
func _route(bad: Array, tag: String, route: Array) -> int:
	var pts: Array = []
	for p in route:
		if p is Array and (p as Array).size() >= 2:
			var y := float(p[1]) if (p as Array).size() >= 3 else NAN
			pts.append([Vector2(float(p[0]), float(p[-1])), y])
	var n := 0
	for i in pts.size():
		n += _pt(bad, "%s[%d]" % [tag, i], pts[i][0], pts[i][1], false)
		if i == 0:
			continue
		var a: Vector2 = pts[i - 1][0]
		var b: Vector2 = pts[i][0]
		var raised: bool = not is_nan(float(pts[i][1])) and float(pts[i][1]) > Terrain.height(b.x, b.y) + RAISED
		var k := int(ceil(a.distance_to(b) / ROUTE_STEP))
		for j in range(1, k):
			var q := a.lerp(b, float(j) / float(k))
			if not raised and _building(q) != "":
				bad.append("%s[%d->%d] crosses a building (%s) at %s" % [tag, i - 1, i, _building(q), q.snapped(Vector2(0.1, 0.1))])
				break
			if _water(q):
				bad.append("%s[%d->%d] crosses the river at %s" % [tag, i - 1, i, q.snapped(Vector2(0.1, 0.1))])
				break
	return n


func _water(q: Vector2) -> bool:
	if _mask == null:
		return false
	var u: float = (q.x - float(_meta.x0)) / float(_meta.w)
	var v: float = (q.y - float(_meta.z0)) / float(_meta.h)
	if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0:
		return false
	return _mask.get_pixel(int(u * _mask.get_width()), int(v * _mask.get_height())).r > 0.5


## Name (or "yes") of the mapped building whose footprint holds q, or "".
func _building(q: Vector2) -> String:
	var key := "%d_%d" % [floori(q.x / 1000.0), floori(q.y / 1000.0)]
	if not _tiles.has(key):
		var list: Array = []
		var path := "res://data/tiles/t_%s.json" % key
		var d: Variant = _json(path) if FileAccess.file_exists(path) else []
		if d is Array:
			for f in d:
				var t: Dictionary = f.get("t", {})
				if not t.has("building") or t.has("highway"):
					continue
				var raw: Array = f.get("p", [])
				var poly := PackedVector2Array()
				for i in raw.size() / 2:
					poly.append(Vector2(float(raw[i * 2]) * 0.1, float(raw[i * 2 + 1]) * 0.1))
				if poly.size() < 3:
					continue
				var r := Rect2(poly[0], Vector2.ZERO)
				for p in poly:
					r = r.expand(p)
				list.append([r, poly, str(t.get("name", t.building))])
		_tiles[key] = list
	for e in _tiles[key]:
		if (e[0] as Rect2).has_point(q) and Geometry2D.is_point_in_polygon(q, e[1]):
			return e[2]
	return ""
