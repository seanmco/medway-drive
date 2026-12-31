extends SceneTree
## Headless test for the Act 1 story content (missions 1 to 3) and the engine's story / on-foot steps:
## data integrity (scenes, texts, cast ids, chapters), the scripted patrol car in "The Cone", prompts through a
## fake interact module, scenes through a fake director, calls through a fake phone, the story offer on the map,
## and texts scheduled after a mission. Never touches real saves.
##   godot --headless --path . --script res://tools/story_act1_test.gd
## Prints "TEST <name> PASS|FAIL" lines and "TEST story_act1 PASS|FAIL"; exit code 1 on any failure.

const Missions = preload("res://scripts/missions.gd")
const Settings = preload("res://scripts/settings.gd")
const Director = preload("res://scripts/director.gd")

const FAKE_GAME := """extends Node
var interact = null
var director = null
var phone = null
var playing := true
var waiting_spawn := false
var pos := Vector3.ZERO
var in_car := false
func player_position() -> Vector3:
	return pos
func player_in_vehicle() -> bool:
	return in_car
"""

const FAKE_INTERACT := """extends Node
var items := {}
var hands := {}
var bag: Array = []
var _next := 1
func add(def: Dictionary) -> int:
	items[_next] = def
	_next += 1
	return _next - 1
func remove(id: int) -> void:
	items.erase(id)
func use(id: int) -> void:
	(items[id].callback as Callable).call(id)
func hold_in_hands(n: String, w: float, _p = null) -> bool:
	if not hands.is_empty():
		return false
	hands = {"name": n, "weight": w, "prop": null}
	return true
func bag_add(n: String, w: float) -> bool:
	bag.append({"name": n, "weight": w})
	return true
func bag_items() -> Array:
	return bag
func bag_take_all() -> Array:
	var o := bag
	bag = []
	return o
func drop_hands(_put_down := true) -> Dictionary:
	var h := hands
	hands = {}
	return h
"""

const FAKE_DIRECTOR := """extends Node
signal done(skipped: bool)
var played: Array = []
func play(scene: Dictionary) -> Signal:
	played.append(str(scene.get("id", "")))
	return done
"""

const FAKE_PHONE := """extends Node
var calls: Array = []
func phone_call(from: String, lines: Array = [], on_end: Callable = Callable()) -> void:
	calls.append([from, lines, on_end])
"""

## A game with main.gd's spawn behaviour: _spawn_at starts a load (waiting_spawn), snap_car_to_road can fail.
const FAKE_MAIN := """extends Node
var playing := true
var waiting_spawn := false
var car_entry = null
var phone = null
var interact = null
var spawned: Array = []
var snapped: Array = []
var snap_ok := false
var pos := Vector3.ZERO
var in_car := true
func player_position() -> Vector3:
	return pos
func player_in_vehicle() -> bool:
	return in_car
func _spawn_at(p: Vector2) -> void:
	spawned.append(p)
	waiting_spawn = true
func snap_car_to_road(p: Vector2, _cells: int) -> bool:
	snapped.append(p)
	return snap_ok
"""

const FAKE_CAR_ENTRY := """extends Node
var seats: Array = []
func start_on_foot(p: Vector3, h := 0.0) -> void:
	seats.append(["foot", Vector2(p.x, p.z), h])
func start_in_car() -> void:
	seats.append(["car"])
"""

const FAKE_PHONE_FULL := """extends Node
var texts: Array = []
var toggle_with_action := true
var is_open := false
func text(from: String, body: String) -> void:
	texts.append([from, body])
func busy() -> bool:
	return false
"""

var fails := 0
var passes := 0


func check(name: String, ok: bool, detail := "") -> void:
	if ok:
		passes += 1
	else:
		fails += 1
	print("TEST %s %s%s" % [name, "PASS" if ok else "FAIL", ("  " + detail) if detail != "" else ""])


func _make(src: String) -> Node:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	var n := Node.new()
	n.set_script(s)
	return n


func _clean() -> void:
	for i in range(1, Settings.SLOTS + 1):
		var p := Settings.slot_path(i)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _engine(game: Node = null) -> Node:
	var e: Node = Missions.new()
	e.setup(game)
	_clean()
	e.use_slot(1)
	return e


func _step_index(m: Dictionary, type: String, nth := 0) -> int:
	var k := 0
	for i in m.steps.size():
		if m.steps[i].type == type:
			if k == nth:
				return i
			k += 1
	return -1


func _initialize() -> void:
	Settings.slot_prefix = "user://storytest_story_"
	_clean()
	_test_data()
	_test_patrol()
	_test_prompts_scene_call()
	_test_offer_and_texts()
	_test_main_glue()
	_test_director_cues()
	_test_texts_survive_quit()
	_clean()
	print("TEST story_act1 %s (%d passed, %d failed)" % ["PASS" if fails == 0 else "FAIL", passes, fails])
	quit(1 if fails > 0 else 0)


# ---------------- data ----------------

func _test_data() -> void:
	var e := _engine()
	check("catalog_no_errors", e.load_errors.is_empty(), "; ".join(e.load_errors))
	var ids := ["story_01", "story_02", "story_03"]
	var titles := ["Home Again", "The Cone", "Mags"]
	var ok := true
	for i in 3:
		var m: Dictionary = e.catalog.get(ids[i], {})
		if m.is_empty() or m.title != titles[i] or int(m.get("chapter", 0)) != i + 1 or m.kind != "story":
			ok = false
	check("act1_missions_present", ok)
	var cast := {}
	var cd = JSON.parse_string(FileAccess.get_file_as_string("res://data/story/cast.json"))
	cast = cd.cast
	var bad := []
	var used := {}
	for id in ids:
		for s in e.catalog[id].steps:
			if s.type == "scene":
				used[s.id] = true
			if s.type == "say" and not cast.has(str(s.speaker)):
				bad.append("%s say speaker %s" % [id, s.speaker])
			if s.type == "phone_text" and (not cast.has(str(s.from)) or str(s.text) == ""):
				bad.append("%s phone_text %s" % [id, s.get("ref", "?")])
	# a scene counts as used when any mission plays it, story or side job (missions 4 and 5 have their own scenes
	# file, checked in detail by tools/story_act1_m45_test.gd; later acts and the side-job chains add theirs)
	for mid in e.catalog:
		for s in e.catalog[mid].steps:
			if s.type == "scene":
				used[s.id] = true
	for sid in e.scenes:
		var sc: Dictionary = e.scenes[sid]
		var marks: Dictionary = sc.get("marks", {})
		var last := -1.0
		for c in sc.cues:
			if float(c.at) < last:
				bad.append("%s cues out of order at %.1f" % [sid, float(c.at)])
			last = float(c.at)
			if c.do == "say" and (not cast.has(str(c.who)) or str(c.text) == ""):
				bad.append("%s say who %s" % [sid, c.who])
			for k in ["to", "from"]:
				if c.has(k) and c[k] is String and not marks.has(c[k]):
					bad.append("%s mark %s missing" % [sid, c[k]])
		if not used.has(sid):
			bad.append("scene %s never played" % sid)
	for t in e.texts:
		if not cast.has(str(e.texts[t].from)):
			bad.append("text %s from %s" % [t, e.texts[t].from])
	for s in e.text_schedule:
		if not e.texts.has(str(s.text)) or not e.catalog.has(str(s.after)):
			bad.append("schedule %s" % s)
	check("act1_cast_scenes_texts", bad.is_empty(), str(bad))
	# every character a scene or an actor step moves has a figure look; every mission has an intro and an outro
	var undressed := []
	for sid in e.scenes:
		for c in e.scenes[sid].cues:
			if str(c.do) in ["walk", "place"] and not (cast.get(str(c.actor), {}).get("look") is Dictionary):
				undressed.append("%s %s" % [sid, c.actor])
	for id in ids:
		for s in e.catalog[id].steps:
			if s.type == "actor" and not (cast.get(str(s.id), {}).get("look") is Dictionary):
				undressed.append("%s actor %s" % [id, s.id])
	check("act1_cast_dressed", undressed.is_empty(), str(undressed))
	var bookends := []
	for id in ids:
		var sc := []
		for s in e.catalog[id].steps:
			if s.type == "scene":
				sc.append(s.id)
		if sc.size() < 2:
			bookends.append(id)
	check("act1_intro_and_outro_scenes", bookends.is_empty(), str(bookends))
	# the "no wanted level" rule: The Cone's police are a scripted patrol step
	var has_patrol: bool = _step_index(e.catalog.story_02, "patrol") >= 0 and _step_index(e.catalog.story_02, "patrol_stop") >= 0
	check("cone_patrol_is_scripted", has_patrol)
	e.free()


# ---------------- the patrol in The Cone ----------------

func _drive_until(e: Node, stop: Callable, limit := 4000) -> void:
	for k in limit:
		if e.state != "running" or stop.call(e):
			return
		var g: Vector2 = e.goal_pos()
		if g != Vector2.INF:
			e.sim_pos = Vector3(g.x, 0.0, g.y)
			e.sim_speed = 0.0
			e.sim_in_vehicle = str(e.goal.get("vehicle", "any")) != "foot"
		e.tick(0.25)


func _test_patrol() -> void:
	var e := _engine()
	var m: Dictionary = e.catalog.story_02
	e.sim_pos = Vector3(float(m.start.x), 0, float(m.start.z))
	e.start("story_02")
	var load_i := _step_index(m, "load_vehicle")
	_drive_until(e, func(x: Node) -> bool: return x.step_i == load_i)
	var pp: Array = e.patrol_positions()
	check("patrol_running", e.flags.get("cone", 0) == 1 and pp.size() == 1, "cone %s, patrols %d" % [e.flags.get("cone", 0), pp.size()])
	# not seen while far away; the car moves at its speed
	var p0: Vector2 = pp[0]
	for k in 20:
		e.tick(0.25)
	var p1: Vector2 = e.patrol_positions()[0]
	# 45 m along a path that bends, so the straight line between is a little shorter
	check("patrol_moves", p0.distance_to(p1) > 20.0 and p0.distance_to(p1) <= 45.5 and e.state == "running", "moved %.1f m in 5 s" % p0.distance_to(p1))
	# walk into its sight with the cone: caught
	e.sim_in_vehicle = false
	e.sim_pos = Vector3(p1.x + 5.0, 0, p1.y)
	e.tick(0.25)
	check("patrol_spots_cone", e.state == "failed" and e.fail_reason.contains("cone"), "state %s '%s'" % [e.state, e.fail_reason])
	# retry from the statue: the patrol starts its lap again
	e.retry()
	check("patrol_reset_on_retry", e.state == "running" and e.patrol_positions().is_empty() == false
		and e.flags.get("cone", 0) == 0 and e.patrol_positions()[0].distance_to(Vector2(-928.6, 691.1)) < 1.0,
		"patrols %s" % [e.patrol_positions()])
	# near the patrol without the cone: nothing happens
	var q: Vector2 = e.patrol_positions()[0]
	e.sim_pos = Vector3(q.x, 0, q.y)
	e.sim_in_vehicle = false
	e.tick(0.25)
	check("patrol_ignores_empty_hands", e.state == "running", "state %s '%s'" % [e.state, e.fail_reason])
	# the visible timer is the Patrol countdown, never the patrol's own clock
	var td: Array = e.timer_display()
	check("patrol_clock_hidden", not td.is_empty() and td[0] == "Patrol" and float(td[1]) <= 80.0, str(td))
	# finish: the patrol is gone after patrol_stop
	_drive_until(e, func(_x: Node) -> bool: return false)
	check("cone_passes", e.last_result.get("passed", false) and e.patrol_positions().is_empty() and e.money() == 20,
		"money %d" % e.money())
	e.free()


# ---------------- prompts, scenes and calls with the modules present ----------------

func _test_prompts_scene_call() -> void:
	var g := _make(FAKE_GAME)
	root.add_child(g)
	var it := _make(FAKE_INTERACT)
	var dir := _make(FAKE_DIRECTOR)
	var ph := _make(FAKE_PHONE)
	g.add_child(it)
	g.add_child(dir)
	g.add_child(ph)
	g.set("interact", it)
	g.set("director", dir)
	g.set("phone", ph)
	var e := _engine(g)
	var m: Dictionary = e.catalog.story_03
	g.set("pos", Vector3(float(m.start.x), 0, float(m.start.z)))
	g.set("in_car", true)
	e.start("story_03")
	# drive to the track end, walk to the boat
	for k in 3:
		var gp: Vector2 = e.goal_pos()
		g.set("pos", Vector3(gp.x, 0, gp.y))
		g.set("in_car", str(e.goal.get("vehicle", "any")) != "foot")
		for t in 3: e.tick(0.25)
		if e.active.steps[e.step_i].type == "scene":
			break
	check("scene_via_director", dir.played == ["m3_boat"] and e.active.steps[e.step_i].type == "scene", "played %s" % [dir.played])
	for t in 8: e.tick(0.25)
	var still: bool = e.active.steps[e.step_i].type == "scene"
	dir.done.emit(false)
	e.tick(0.25)
	check("scene_waits_for_director", still and e.active.steps[e.step_i].type != "scene")
	# on to the lock-up prompt
	var shutter := _step_index(m, "interact")
	for k in 40:
		if e.step_i >= shutter:
			break
		var gp: Vector2 = e.goal_pos()
		if gp != Vector2.INF:
			g.set("pos", Vector3(gp.x, 0, gp.y))
			g.set("in_car", str(e.goal.get("vehicle", "any")) != "foot")
		e.tick(0.25)
	check("prompt_registered", e.step_i == shutter and it.items.size() == 1 and str(it.items.values()[0].text) == "Heave the shutter up",
		"step %d items %d" % [e.step_i, it.items.size()])
	for t in 12: e.tick(0.25)
	var waited: bool = e.step_i == shutter      # standing there is not enough: the prompt must be used
	it.use(it.items.keys()[0])
	e.tick(0.25)
	check("prompt_completes_step", waited and e.step_i > shutter and it.items.size() == 1, "step %d" % e.step_i)
	# the non-blocking call went to the phone
	check("call_via_phone", ph.calls.size() == 1 and ph.calls[0][0] == "mags" and (ph.calls[0][1] as Array).size() == 3)
	# carry: into the hands; a second box refused while the hands are full
	var carry_id: int = it.items.keys()[0]
	it.use(carry_id)
	e.tick(0.25)
	check("carry_into_hands", e.flags.get("box", 0) == 1 and str(it.hands.get("name", "")) == "Box of trainers")
	# load: the box leaves the hands, the van count goes up
	var lid: int = it.items.keys()[0]
	it.use(lid)
	e.tick(0.25)
	check("load_takes_box", it.hands.is_empty() and e.flags.get("box", 0) == 0 and e.flags.get("van", 0) == 1,
		"hands %s flags %s" % [it.hands, e.flags])
	# carry again, then fail: the box is taken back off the player
	it.use(it.items.keys()[0])
	e.tick(0.25)
	e.fail("test")
	check("fail_drops_mission_items", it.hands.is_empty() and it.items.is_empty(), "hands %s items %d" % [it.hands, it.items.size()])
	e.retry()
	check("retry_at_lockups", e.state == "running" and e.flags.get("van", 0) == 0 and e.step_i == shutter, "step %d" % e.step_i)
	e.abort(false)
	e.free()
	g.queue_free()


# ---------------- story offer and scheduled texts ----------------

func _test_offer_and_texts() -> void:
	var e := _engine()
	check("next_story_first", e.next_story_id() == "story_01")
	var m: Dictionary = e.catalog.story_01
	e.sim_pos = Vector3(float(m.start.x), 0, float(m.start.z))
	e.sim_speed = 0.0
	e.tick(1.1)
	check("story_offered_on_map", e.offer_here.get("id", "") == "story_01", "offer %s" % e.offer_here.get("id", "-"))
	e.start("story_01", true)
	check("spawn_on_foot", e.sim_in_vehicle == false and Vector2(e.sim_pos.x, e.sim_pos.z).distance_to(Vector2(-2057.5, -697)) < 0.5)
	_drive_until(e, func(_x: Node) -> bool: return false)
	check("story_01_passes", e.last_result.get("passed", false) and int(e.save.mission) == 1 and e.next_story_id() == "story_02")
	var before: int = e.save.phone.size()
	for k in 100:
		e.tick(1.0)
	var last: Dictionary = e.save.phone[-1] if not e.save.phone.is_empty() else {}
	check("text_after_mission", e.save.phone.size() == before + 1 and last.get("from", "") == "kit" and str(last.text).contains("Waghorn"),
		str(last))
	# replaying a passed story mission does not move the story on
	e.start("story_01", true)
	_drive_until(e, func(_x: Node) -> bool: return false)
	check("replay_keeps_chapter", int(e.save.mission) == 1)
	e.free()


# ---------------- the glue to main.gd: story menu, load-screen spawns, phone ----------------

func _test_main_glue() -> void:
	var g := _make(FAKE_MAIN)
	root.add_child(g)
	var ce := _make(FAKE_CAR_ENTRY)
	var ph := _make(FAKE_PHONE_FULL)
	var it := _make(FAKE_INTERACT)
	g.add_child(ce)
	g.add_child(ph)
	g.add_child(it)
	g.set("car_entry", ce)
	g.set("phone", ph)
	g.set("interact", it)
	var e := _engine(g)
	# "New story": a fresh slot, a load-screen spawn, and the on-foot start waits for the load to finish
	e.save.money = 999
	var ok: bool = e.new_story(1)
	check("new_story_spawns_with_load", ok and e.active.get("id", "") == "story_01" and g.spawned.size() == 1
		and g.waiting_spawn and (ce.seats as Array).is_empty() and e.money() == 0,
		"ok %s spawned %s seats %s money %d" % [ok, g.spawned, ce.seats, e.money()])
	# main finishes the spawn (and seats the player in the car, player.gd step 3); then the engine's on-foot start
	g.waiting_spawn = false
	ce.start_in_car()
	e._process(0.016)
	var last: Array = ce.seats[-1] if not (ce.seats as Array).is_empty() else []
	check("on_foot_start_after_load", not last.is_empty() and last[0] == "foot" and (last[1] as Vector2).distance_to(Vector2(-2057.5, -697)) < 0.5,
		"seats %s" % [ce.seats])
	# texts go to phone.gd directly (once)
	check("text_to_phone_once", (ph.texts as Array).size() == 1 and ph.texts[0][0] == "kit", "texts %s" % [ph.texts])
	# the phone key belongs to phone.gd while it toggles itself
	var ev := InputEventAction.new()
	ev.action = "phone"
	ev.pressed = true
	var took: bool = e.handle_input(ev)
	check("phone_key_left_to_phone_gd", not took and not e.phone_open)
	# a restart nearby whose road snap fails falls back to a full spawn
	g.pos = Vector3(-2050.0, 0.0, -700.0)
	e.fail("test")
	e.retry()
	check("snap_fail_falls_back_to_spawn", g.snapped.size() == 1 and g.spawned.size() == 2, "snapped %d spawned %d" % [g.snapped.size(), g.spawned.size()])
	# a double press on a prompt takes one item, not two
	g.waiting_spawn = false
	e.abort(false)
	e.start("story_01", true)
	for k in 200:
		if e.active.is_empty() or e.active.steps[e.step_i].type == "carry":
			break
		e.tick(0.25)
	var cid: int = it.items.keys()[0] if not (it.items as Dictionary).is_empty() else -1
	if cid >= 0:
		it.use(cid)
		it.use(cid)
	check("prompt_double_press_once", cid >= 0 and (it.bag as Array).size() == 1, "prompt %d bag %s" % [cid, it.bag])
	# "Continue" with no checkpoint saved starts the next chapter from a load-screen spawn
	e.abort(false)
	var n0: int = g.spawned.size()
	var cont: bool = e.continue_story(1)
	check("continue_story_starts_next", cont and e.active.get("id", "") == e.next_story_id() and g.spawned.size() == n0 + 1,
		"cont %s id %s" % [cont, e.active.get("id", "")])
	e.abort(false)
	e.free()
	g.queue_free()


# ---------------- the real director: call cues, subtitles, cast ----------------

func _cue_mission(e: Node) -> void:
	e.scenes["t_cues"] = {"id": "t_cues", "letterbox": false, "cues": [
		{"at": 0.0, "do": "say", "who": "kit", "text": "Scene line.", "dur": 2.0},
		{"at": 0.0, "do": "place", "actor": "kit", "to": [1, 0, 1]},
		{"at": 0.5, "do": "call", "name": "phone_call", "from": "mags", "lines": ["Ahoy.", {"who": "sam", "text": "Evening."}]},
		{"at": 0.6, "do": "call", "name": "t_text", "text_ref": "m3_kit_tide"},
		{"at": 1.5, "do": "call", "name": "t_off", "phone_call": {"from": "kit", "lines": ["Second call."]}}]}
	e.add_mission({"id": "t_cues", "title": "T", "kind": "story", "chapter": 99, "start": {"x": 0.0, "z": 0.0}, "steps": [
		{"type": "say", "speaker": "kit", "text": "Before.", "time": 1.0},
		{"type": "scene", "id": "t_cues"},
		{"type": "say", "speaker": "kit", "text": "After.", "time": 1.0}]})


func _test_director_cues() -> void:
	var g := _make(FAKE_GAME)
	root.add_child(g)
	var d: Node = Director.new()
	g.add_child(d)
	d.set_process(false)
	d.setup(g, false)
	g.set("director", d)
	var e := _engine(g)
	_cue_mission(e)
	var subs := []          # [text, director active when shown]
	e.subtitle.connect(func(_w: String, t: String, _s: float) -> void: subs.append([t, d.active]))
	var held_in_scene := [true]
	e.start("t_cues", true)
	for k in 64:
		d.tick(0.25)
		e.tick(0.25)
		if d.active and not e.subs_held():
			held_in_scene[0] = false
	var shown_in_scene := subs.filter(func(x: Array) -> bool: return x[1])
	var texts_shown := subs.map(func(x: Array) -> String: return x[0])
	check("no_double_subtitles", shown_in_scene.is_empty() and held_in_scene[0], "shown during the scene: %s" % [shown_in_scene])
	check("held_lines_shown_after", texts_shown == ["Before.", "Ahoy.", "Evening.", "Second call.", "After."]
		or texts_shown == ["Before.", "Ahoy.", "Evening.", "After.", "Second call."], str(texts_shown))
	check("cue_text_ref_sent", not e.save.phone.is_empty() and str(e.save.phone[-1].text).contains("TIDE"), str(e.save.phone))
	check("mission_end_clears_cast", e.last_result.get("passed", false) and not d.has_cast("kit"), "passed %s" % e.last_result.get("passed", false))
	# with a phone: the call cues ring it (after the scene); a skipped scene still makes its calls
	var ph := _make(FAKE_PHONE)
	g.add_child(ph)
	g.set("phone", ph)
	e.start("t_cues", true)
	d.tick(0.25)
	e.tick(0.25)
	var cast_in: bool = d.has_cast("kit")
	d.skip()
	check("cue_calls_phone_on_skip", ph.calls.size() == 2 and ph.calls[0][0] == "mags" and (ph.calls[0][1] as Array).size() == 2
		and ph.calls[1][0] == "kit", "calls %s" % [ph.calls.map(func(c): return c[0])])
	check("scene_figure_spawned", cast_in)
	for k in 20:
		e.tick(0.25)
	check("skipped_scene_mission_goes_on", e.last_result.get("passed", false))
	# abandoned mid-scene: the scene stops at once and makes no calls
	e.start("t_cues", true)
	for k in 6:
		d.tick(0.25)
		e.tick(0.25)
	var in_scene: bool = d.active
	var n_calls: int = ph.calls.size()
	e.abort(false)
	check("abort_stops_scene", in_scene and not d.active and ph.calls.size() == n_calls and not d.has_cast("kit"),
		"in scene %s active %s calls %d -> %d" % [in_scene, d.active, n_calls, ph.calls.size()])
	# a scene started while the load screen is up waits for it (no cue fires, the clock stays at 0)
	g.set("waiting_spawn", true)
	d.play({"id": "t_load", "letterbox": false, "cues": [{"at": 0.0, "do": "place", "actor": "kit", "to": [2, 0, 2]},
		{"at": 0.5, "do": "say", "who": "kit", "text": "Loaded.", "dur": 0.5}]})
	for k in 8:
		d._process(0.25)
	var held: bool = d.active and float(d.t) == 0.0 and not d.has_cast("kit")
	g.set("waiting_spawn", false)
	for k in 8:
		d._process(0.25)
	check("scene_waits_for_load", held and not d.active and d.has_cast("kit"), "held %s active %s" % [held, d.active])
	d.clear_cast()
	# "Continue" at The Cone's statue checkpoint: Kit is back by the car (the scene that put him there is behind)
	var m2: Dictionary = e.catalog.story_02
	var cp_i := _step_index(m2, "checkpoint")
	e.save.resume = {"id": "story_02", "step": cp_i, "x": -537.6, "z": 960.9}
	var resumed: bool = e.resume_saved()
	check("resume_puts_kit_back", resumed and d.has_cast("kit") and Vector2(d.figures.kit.position.x, d.figures.kit.position.z)
		.distance_to(Vector2(-557.0, 934.0)) < 0.5, "resumed %s kit %s" % [resumed, d.has_cast("kit")])
	e.abort(false)
	e.free()
	g.queue_free()


# ---------------- texts scheduled after a mission survive quitting ----------------

func _test_texts_survive_quit() -> void:
	var e := _engine()
	var m: Dictionary = e.catalog.story_01
	e.sim_pos = Vector3(float(m.start.x), 0, float(m.start.z))
	e.start("story_01", true)
	_drive_until(e, func(_x: Node) -> bool: return false)
	var n_phone: int = e.save.phone.size()
	e.tick(30.0)
	var saved: Array = Settings.load_slot(1).get("pending_texts", [])
	check("pending_texts_in_save", saved.size() == 1 and float(saved[0][0]) <= 60.5 and float(saved[0][0]) > 50.0, str(saved))
	e.free()
	# "quit" and load the slot again in a fresh engine
	var e2: Node = Missions.new()
	e2.setup(null)
	var back: bool = e2._pending_texts.size() == 1 and float(e2._pending_texts[0][0]) <= 60.5
	for k in 65:
		e2.tick(1.0)
	var last: Dictionary = e2.save.phone[-1] if not e2.save.phone.is_empty() else {}
	check("pending_texts_after_load", back and e2.save.phone.size() == n_phone + 1 and str(last.get("text", "")).contains("Waghorn")
		and e2._pending_texts.is_empty() and (Settings.load_slot(1).get("pending_texts", [1]) as Array).is_empty(), str(last))
	# a new story wipes texts still to come
	e2._pending_texts.append([10.0, "kit", "x"])
	e2.new_story(1)
	check("new_story_clears_pending", e2._pending_texts.is_empty() and (Settings.load_slot(1).get("pending_texts", [1]) as Array).is_empty())
	e2.abort(false)
	e2.free()
