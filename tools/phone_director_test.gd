extends SceneTree
## Headless logic test for the phone, the scene director, the cast file and the collision layers (1.5.0).
## Run: Godot --headless --path . --script res://tools/phone_director_test.gd
## Prints one "TEST name PASS/FAIL" line per check and "TEST SUMMARY ..." at the end; exit code 1 on any failure.

const Phone = preload("res://scripts/phone.gd")
const Director = preload("res://scripts/director.gd")
const Layers = preload("res://scripts/layers.gd")

var fails := 0
var passes := 0


func check(name: String, ok: bool, detail := "") -> void:
	if ok:
		passes += 1
		print("TEST %s PASS" % name)
	else:
		fails += 1
		print("TEST %s FAIL %s" % [name, detail])


func _initialize() -> void:
	_test_cast()
	_test_layers()
	_test_phone()
	_test_director()
	_test_cast_figures()
	print("TEST SUMMARY %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 else 0)


# ---------------- cast ----------------

func _test_cast() -> void:
	var cast := Phone.load_cast()
	check("cast_loads", cast.size() >= 15, "size %d" % cast.size())
	for id in ["sam", "kit", "mags", "havisham", "brice", "lantern_boys", "brook_end", "hitchhiker", "boz", "tay",
			"dex", "pete", "len", "col", "spanner", "doreen", "ravi"]:
		check("cast_has_" + id, cast.has(id))
	var bad := []
	var numbers := {}
	for id in cast:
		var c: Dictionary = cast[id]
		if str(c.get("name", "")) == "" or str(c.get("short", "")) == "" or str(c.get("initials", "")) == "":
			bad.append(id + ":names")
		if not Color.html_is_valid(str(c.get("colour", ""))):
			bad.append(id + ":colour")
		var n := str(c.get("number", ""))
		if n != "":
			# Ofcom's drama range only: 07700 900000 to 900999
			if not n.begins_with("07700 900") or n.length() != 12 or not n.right(6).is_valid_int():
				bad.append(id + ":number " + n)
			if numbers.has(n):
				bad.append(id + ":duplicate number")
			numbers[n] = true
	check("cast_fields_valid", bad.is_empty(), str(bad))
	# every person in the cast is dressed, with valid colours, and no two wear the same top
	var tops := {}
	var lbad := []
	for id in cast:
		if id == "unknown":
			continue
		var look = cast[id].get("look")
		if not (look is Dictionary):
			lbad.append(id + ":no look")
			continue
		for k in ["skin", "hair", "top", "legs", "shoes"]:
			if not Color.html_is_valid(str(look.get(k, ""))):
				lbad.append("%s:%s" % [id, k])
		if tops.has(str(look.top).to_lower()):
			lbad.append("%s:same top as %s" % [id, tops[str(look.top).to_lower()]])
		tops[str(look.top).to_lower()] = id
		if not (float(look.get("height", 0)) >= 1.4 and float(look.get("height", 0)) <= 2.0):
			lbad.append(id + ":height")
	check("cast_looks_distinct", lbad.is_empty(), str(lbad))


# ---------------- layers ----------------

func _test_layers() -> void:
	check("layers_values", Layers.WORLD == 1 and Layers.TERRAIN == 2 and Layers.CARS == 4 and Layers.TRIGGERS == 512)
	check("layers_bit", Layers.bit(3) == Layers.CARS and Layers.mask_of([1, 2]) == Layers.SOLID)
	var all := [Layers.WORLD, Layers.TERRAIN, Layers.CARS, Layers.PEOPLE, Layers.RAGDOLLS, Layers.CLIMBABLE,
		Layers.WATER, Layers.SIGHTLINES, Layers.SHOTS, Layers.TRIGGERS]
	var seen := 0
	var distinct := true
	for v in all:
		if seen & v:
			distinct = false
		seen |= v
	check("layers_distinct", distinct and seen == (1 << 10) - 1)
	check("layers_describe", Layers.describe(3) == "world|terrain" and Layers.describe(0) == "none", Layers.describe(3))
	# today's values: player car layer 1 mask 3 (or 1 below ground), tile solids [1,1], ground [2,0], traffic [1,0]
	# proposed: player car CARS / CAR_MASK (CAR_MASK_BELOW), solids WORLD / STATIC_MASK, ground TERRAIN, traffic CARS / 0
	var old_bodies := {"solid": [1, 1], "ground": [2, 0], "traffic": [1, 0], "landmark": [1, 1]}
	var new_bodies := {"solid": [Layers.WORLD, Layers.STATIC_MASK], "ground": [Layers.TERRAIN, Layers.STATIC_MASK],
		"traffic": [Layers.CARS, Layers.TRAFFIC_MASK], "landmark": [Layers.WORLD, Layers.STATIC_MASK]}
	var same := true
	var diff := []
	for below in [false, true]:
		var old_car := [1, 1 if below else 3]
		var new_car := [Layers.CARS, Layers.CAR_MASK_BELOW if below else Layers.CAR_MASK]
		for k in old_bodies:
			var a := Layers.collides(old_car[0], old_car[1], old_bodies[k][0], old_bodies[k][1])
			var b := Layers.collides(new_car[0], new_car[1], new_bodies[k][0], new_bodies[k][1])
			if a != b:
				same = false
				diff.append("%s below=%s" % [k, below])
	check("layers_same_behaviour_as_before", same, str(diff))
	# the phase A substitution keeps the raw numbers exactly
	check("layers_phase_a_identical", Layers.SOLID == 3 and Layers.WORLD == 1 and Layers.TERRAIN == 2)


# ---------------- phone ----------------

func _fake_game() -> Node:
	var s := GDScript.new()
	s.source_code = "extends Node\nvar director = null\nvar cam = null\nvar playing := true\n"
	s.reload()
	var g := Node.new()
	g.set_script(s)
	root.add_child(g)
	return g


func _test_phone() -> void:
	var g := _fake_game()
	var p: Node = Phone.new()
	g.add_child(p)
	p.set_process(false)
	p.setup(g, true)   # UI built too, to be sure it builds headless
	check("phone_input_action", InputMap.has_action("phone") and not InputMap.action_get_events("phone").is_empty())
	# defaults must match missions.gd ("phone" P / D-pad right) and never use D-pad down (mission_abandon)
	var pk := -1
	var pj := -1
	for ev in InputMap.action_get_events("phone"):
		if ev is InputEventKey: pk = (ev as InputEventKey).physical_keycode
		if ev is InputEventJoypadButton: pj = (ev as InputEventJoypadButton).button_index
	check("phone_default_binds", pk == KEY_P and pj == JOY_BUTTON_DPAD_RIGHT, "%d %d" % [pk, pj])
	check("phone_names", p.display_name("kit") == "Kit" and p.initials("mags") == "MM" and p.display_name("nobody") == "Nobody")
	check("phone_initials_fallback", p.initials("big_dave") == "BD" and p.colour("nobody") == Phone.GREY)
	check("phone_parse_line", p.parse_line("hi", "kit") == ["kit", "hi"] and p.parse_line({"who": "sam", "text": "yo"}, "kit") == ["sam", "yo"]
		and p.parse_line(["mags", "ahoy"], "kit") == ["mags", "ahoy"])
	check("phone_line_time", is_equal_approx(Phone.line_time(""), Phone.LINE_MIN) and Phone.line_time("x".repeat(500)) == Phone.LINE_MAX)

	# a text: history, unread, a ping and a notification
	p.text("kit", "Meet me at the Esplanade.")
	check("phone_text_history", p.history.size() == 1 and p.unread == 1 and p.history[0].from == "kit")
	p.tick(0.1)
	check("phone_text_ping", p.pings == 1 and p.toast_left > 0.0, "pings %d" % p.pings)
	p.tick(Phone.TOAST_TIME + 0.1)
	check("phone_toast_clears", p.toast_left <= 0.0)
	p.set_open(true)
	check("phone_open_reads", p.unread == 0 and p.is_open)
	p.set_open(false)

	# a call held, then rung, auto-answered, lines advanced, on_end called once
	var ended := [0]
	p.hold = true
	p.phone_call("mags", ["Evening, lad.", {"who": "sam", "text": "Who is this?"}, "Egypt Bay. Before the tide."],
		func(): ended[0] += 1)
	p.phone_call("kit", ["Second call."], func(): ended[0] += 10)
	p.tick(2.0)
	check("phone_call_held", p.state == Phone.IDLE and p.pending_calls() == 2)
	p.hold = false
	p.tick(0.05)
	check("phone_call_rings", p.state == Phone.RINGING and p.call_from == "mags" and p.is_open)
	var pings_before: int = p.pings
	for i in 70:
		p.tick(0.1)
	check("phone_call_auto_answer", p.state == Phone.TALKING and p.line_i == 0, "state %d line %d" % [p.state, p.line_i])
	check("phone_ring_pings", p.pings - pings_before >= 5, "%d" % (p.pings - pings_before))
	check("phone_current_line", p.current_line() == ["mags", "Evening, lad."])
	p.press()
	check("phone_press_next_line", p.current_line() == ["sam", "Who is this?"])
	p.tick(Phone.LINE_MAX + 0.1)
	check("phone_line_times_out", p.line_i == 2)
	p.press()
	check("phone_on_end_once", ended[0] == 1 and p.state == Phone.IDLE, "ended %d" % ended[0])
	check("phone_call_in_history", p.history[-1]["call"] and p.history[-1].from == "mags")
	p.tick(0.05)
	check("phone_second_call_queued", p.state == Phone.RINGING and p.call_from == "kit")
	p.press()   # answer
	p.press()   # past the only line
	check("phone_second_on_end", ended[0] == 11)
	p.tick(1.2)
	check("phone_closes_after_call", not p.is_open)

	# a call that is ringing pauses while held (no auto-answer behind a scene or the menu)
	p.phone_call("kit", ["Held mid-ring."])
	p.tick(0.05)
	p.hold = true
	for i in 100:
		p.tick(0.1)
	check("phone_ring_paused_while_held", p.state == Phone.RINGING, "state %d" % p.state)
	p.hold = false
	for i in 120:
		p.tick(0.1)
	check("phone_ring_resumes", p.state == Phone.IDLE and p.pending_calls() == 0, "state %d" % p.state)
	p.tick(1.2)
	# toggle_with_action false: the action does not open the phone when idle
	p.toggle_with_action = false
	p.press()
	check("phone_no_toggle_when_owned_elsewhere", not p.is_open)
	p.toggle_with_action = true
	# not playing (start menu) holds the phone like a scene
	g.set("playing", false)
	p.phone_call("kit", ["On the menu."])
	p.tick(0.2)
	check("phone_held_on_menu", p.state == Phone.IDLE and p.pending_calls() == 1)
	g.set("playing", true)
	p.tick(0.05)
	check("phone_released_when_playing", p.state == Phone.RINGING)
	p.press()
	p.press()
	p.tick(1.2)

	# a playing director holds the phone too
	var d: Node = Director.new()
	g.add_child(d)
	d.set_process(false)
	d.setup(g, false)
	g.set("director", d)
	d.play({"id": "hold", "letterbox": false, "cues": [{"at": 0.0, "do": "say", "who": "kit", "text": "Shh.", "dur": 1.0}]})
	p.phone_call("kit", ["During a scene."])
	p.tick(0.2)
	check("phone_held_by_director", p.state == Phone.IDLE and d.active)
	d.tick(1.5)
	p.tick(0.1)
	check("phone_released_after_scene", not d.active and p.state == Phone.RINGING)
	g.queue_free()


# ---------------- director ----------------

func _test_director() -> void:
	var g := _fake_game()
	var cam := Camera3D.new()
	g.add_child(cam)
	cam.fov = 70.0
	g.set("cam", cam)
	var d: Node = Director.new()
	g.add_child(d)
	d.set_process(false)
	d.setup(g, true)   # UI too
	check("director_cam_found", d.cam == cam)
	check("director_input_action", InputMap.has_action("skip_scene"))
	var sj := -1
	for ev in InputMap.action_get_events("skip_scene"):
		if ev is InputEventJoypadButton: sj = (ev as InputEventJoypadButton).button_index
	check("director_skip_pad_free", sj == JOY_BUTTON_B, str(sj))

	# marks
	var xf: Transform3D = d.mark({"pos": [0, 0, 0], "look": [10, 0, 0]})
	check("director_mark_look", (-xf.basis.z).distance_to(Vector3(1, 0, 0)) < 1e-4, str(-xf.basis.z))
	xf = d.mark({"pos": [1, 2, 3], "yaw": 90})
	check("director_mark_yaw", xf.origin == Vector3(1, 2, 3) and (-xf.basis.z).distance_to(Vector3(-1, 0, 0)) < 1e-4, str(-xf.basis.z))
	check("director_mark_array", d.mark([4, 5, 6]).origin == Vector3(4, 5, 6))

	# prepare: sorted cues and the length
	var r = d.prepare({"id": "p", "cues": [{"at": 2.0, "do": "call", "name": "b"}, {"at": 0.5, "do": "say", "who": "kit", "text": "hi"},
		{"at": 1.0, "do": "cam", "to": [0, 0, 0], "dur": 4.0}]})
	check("director_prepare_sorted", r.cues[0].at == 0.5 and r.cues[2].at == 2.0)
	check("director_prepare_length", is_equal_approx(r.length, 5.0), str(r.length))

	# a full scene: cut, blend, say, walk + wait, call, fade
	var arrivals := []      # [target, speed, done]
	d.register_actor("kit", func(target: Transform3D, speed: float, done: Callable): arrivals.append([target, speed, done]))
	var lines := []
	d.line_shown.connect(func(who, text): lines.append([who, text]))
	var cues_seen := []
	d.cue.connect(func(n, _c, skipped): cues_seen.append([n, skipped]))
	var result := [null]
	var scene := {"id": "m1_test", "letterbox": true,
		"marks": {"a": {"pos": [0, 10, 0], "look": [0, 10, -10]}, "b": {"pos": [100, 10, 0], "look": [100, 10, -10]},
			"kit_stop": {"pos": [5, 0, 5]}},
		"cues": [
			{"at": 0.0, "do": "cam", "to": "a"},
			{"at": 0.0, "do": "cam", "from": "a", "to": "b", "dur": 2.0, "ease": "linear", "fov": 50.0},
			{"at": 0.1, "do": "say", "who": "kit", "text": "Five years.", "dur": 1.0},
			{"at": 0.2, "do": "walk", "actor": "kit", "to": "kit_stop", "speed": 2.0},
			{"at": 0.3, "do": "wait", "actor": "kit", "max": 10.0},
			{"at": 0.4, "do": "call", "name": "spawn_van"},
			{"at": 0.5, "do": "fade", "to": 1.0, "dur": 0.5}]}
	var sig: Signal = d.play(scene)
	sig.connect(func(skipped): result[0] = skipped)
	check("director_active", d.active and d.letter_goal == 1.0)
	d.tick(0.05)
	# cut to a, then a 2 s linear blend to b that has run 0.05 s: x = 100 * 0.05 / 2
	check("director_cut_then_blend_start", cam.position.distance_to(Vector3(2.5, 10, 0)) < 0.01, str(cam.position))
	d.tick(0.95)   # t = 1.0 of a 2 s linear blend: halfway, but the wait cue holds the clock at 0.3
	check("director_blend_mid", absf(cam.position.x - 50.0) < 0.6, str(cam.position))
	check("director_fov_blend", absf(cam.fov - 60.0) < 0.6, str(cam.fov))
	check("director_say", lines.size() == 1 and lines[0] == ["kit", "Five years."] and d.sub_text == "Five years.")
	check("director_walk_callback", arrivals.size() == 1 and arrivals[0][1] == 2.0 and (arrivals[0][0] as Transform3D).origin == Vector3(5, 0, 5))
	check("director_wait_holds", d.wait_actor == "kit" and cues_seen.is_empty() and absf(d.t - 0.3) < 0.06, "t %.2f" % d.t)
	(arrivals[0][2] as Callable).call()
	d.tick(0.2)
	check("director_wait_released", d.wait_actor == "" and cues_seen == [["spawn_van", false]])
	d.tick(0.6)
	check("director_sub_cleared", d.sub_text == "")
	check("director_fade", d.fade > 0.9 or not d.active)
	for i in 40:
		d.tick(0.1)
	check("director_ends", not d.active and result[0] == false and cam.fov == 70.0)
	check("director_cam_at_end", cam.position.distance_to(Vector3(100, 10, 0)) < 0.01, str(cam.position))
	check("director_letterbox_retracts", d.letter_goal == 0.0)
	for i in 10:
		d.tick(0.1)
	check("director_letterbox_gone", d.letter == 0.0)

	# skip: the rest applied at once, custom cues still emitted, actor put on its mark with speed 0
	arrivals.clear()
	cues_seen.clear()
	result[0] = null
	var s2 := {"id": "skip", "marks": {"end": {"pos": [7, 7, 7]}},
		"cues": [{"at": 0.0, "do": "walk", "actor": "kit", "to": [1, 0, 1]},
			{"at": 5.0, "do": "cam", "to": "end", "dur": 2.0},
			{"at": 6.0, "do": "call", "name": "open_gate"},
			{"at": 6.5, "do": "place", "actor": "kit", "to": [9, 0, 9]}]}
	d.play(s2).connect(func(skipped): result[0] = skipped)
	d.tick(0.5)
	d.skip()
	check("director_skip_done", not d.active and result[0] == true)
	check("director_skip_cam", cam.position.distance_to(Vector3(7, 7, 7)) < 0.01, str(cam.position))
	check("director_skip_calls", cues_seen == [["open_gate", true]], str(cues_seen))
	check("director_skip_places", arrivals.size() >= 2 and arrivals[-1][1] == 0.0 and (arrivals[-1][0] as Transform3D).origin == Vector3(9, 0, 9))
	check("director_place_done_valid", (arrivals[-1][2] as Callable).is_valid())

	# a late arrival from an old walk must not release a newer walk's wait
	arrivals.clear()
	d.play({"id": "late", "cues": [{"at": 0.0, "do": "walk", "actor": "kit", "to": [1, 0, 0]},
		{"at": 0.1, "do": "walk", "actor": "kit", "to": [2, 0, 0]},
		{"at": 0.2, "do": "wait", "actor": "kit", "max": 10.0}], "length": 0.5})
	d.tick(0.25)
	(arrivals[0][2] as Callable).call()   # the first, superseded walk reports in
	d.tick(0.1)
	check("director_stale_arrival_ignored", d.active and d.wait_actor == "kit")
	(arrivals[1][2] as Callable).call()
	for i in 10:
		d.tick(0.1)
	check("director_current_arrival_releases", not d.active)

	# queue: a second play waits for the first
	var order := []
	d.play({"id": "one", "length": 1.0, "cues": []}).connect(func(_s): order.append("one"))
	d.play({"id": "two", "length": 1.0, "cues": []}).connect(func(_s): order.append("two"))
	check("director_queue_first", d.cur.id == "one")
	d.tick(1.1)
	check("director_queue_second", d.active and d.cur.id == "two" and order == ["one"])
	d.tick(1.1)
	check("director_queue_done", not d.active and order == ["one", "two"])

	# an actor with no callback counts as arrived (wait does not hang)
	d.play({"id": "ghost", "cues": [{"at": 0.0, "do": "walk", "actor": "nobody", "to": [0, 0, 0]},
		{"at": 0.1, "do": "wait", "actor": "nobody"}], "length": 0.5})
	for i in 10:
		d.tick(0.1)
	check("director_missing_actor_no_hang", not d.active)
	g.queue_free()


# ---------------- cast figures spawned by the director ----------------

const FAKE_PLAYER := """extends Node3D
var auto_move := Vector3.ZERO
var control_enabled := true
var face_yaw := 0.0
var placed: Array = []
func place(p: Vector3, h: float) -> void:
	position = p
	face_yaw = h
	placed.append([p, h])
"""


func _test_cast_figures() -> void:
	var g := _fake_game()
	var d: Node = Director.new()
	g.add_child(d)
	d.set_process(false)
	d.setup(g, false)
	var cast := Phone.load_cast()
	var done := [null]
	d.play({"id": "cast", "letterbox": false, "cues": [
		{"at": 0.0, "do": "place", "actor": "kit", "to": {"pos": [10, 0, 0], "yaw": 90}},
		{"at": 0.0, "do": "walk", "actor": "mags", "to": {"pos": [0, 0, -10], "yaw": 180}, "speed": 2.0},
		{"at": 0.1, "do": "wait", "actor": "mags", "max": 20.0},
		{"at": 0.2, "do": "place", "actor": "sam", "to": [3, 0, 3]}], "length": 0.5}).connect(func(s): done[0] = s)
	d.tick(0.05)
	var kit: Node3D = d.figures.get("kit")
	var mags: Node3D = d.figures.get("mags")
	check("cast_figures_spawned", kit != null and mags != null and kit.get_parent() == g and d.actors.has("kit") and d.actors.has("mags"))
	check("cast_figure_dressed", kit != null and str(kit.look.get("top", "")) == str(cast.kit.look.top)
		and str(mags.look.get("top", "")) == str(cast.mags.look.top) and kit.look.top != mags.look.top)
	check("cast_place_on_mark", kit != null and kit.position.distance_to(Vector3(10, 0, 0)) < 0.01
		and absf(wrapf(kit.rotation.y - PI * 0.5, -PI, PI)) < 0.01, "%s %.2f" % [kit.position if kit else Vector3.INF, kit.rotation.y if kit else 0.0])
	# mags starts 3 m behind her mark and walks to it at 2 m/s while the wait holds the scene
	var p0: Vector3 = mags.position
	d.tick(0.5)
	var p1: Vector3 = mags.position
	check("cast_walks", p0.distance_to(Vector3(0, 0, -10)) > 2.5 and absf(p0.distance_to(p1) - 1.0) < 0.05 and d.wait_actor == "mags"
		and mags.state == "walk", "from %s to %s state %s" % [p0, p1, mags.state])
	for k in 30:
		d.tick(0.1)
	check("cast_arrives_and_scene_ends", mags.position.distance_to(Vector3(0, 0, -10)) < 0.01 and absf(absf(mags.rotation.y) - PI) < 0.01
		and mags.state == "idle" and done[0] == false and not d.active, "pos %s" % mags.position)
	check("cast_stays_after_scene", d.has_cast("kit") and d.has_cast("mags") and not d.has_cast("sam"), str(d.figures.keys()))
	d.clear_cast()
	check("cast_cleared", d.figures.is_empty() and not d.actors.has("kit") and not d.actors.has("mags"))
	# narrator and unknown ids are not people with figures: they count as arrived
	d.play({"id": "boz", "cues": [{"at": 0.0, "do": "place", "actor": "boz_ghost", "to": [0, 0, 0]}], "length": 0.2})
	d.tick(0.5)
	check("cast_unknown_id_no_figure", d.figures.is_empty() and not d.active)

	# "sam" is the player's own body: placed, walked with auto_move, no control during the scene
	var ps := GDScript.new()
	ps.source_code = FAKE_PLAYER
	ps.reload()
	var pl := Node3D.new()
	pl.set_script(ps)
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar director = null\nvar cam = null\nvar playing := true\nvar player = null\n"
	gs.reload()
	var g2 := Node.new()
	g2.set_script(gs)
	root.add_child(g2)
	g2.add_child(pl)
	g2.set("player", pl)
	var d2: Node = Director.new()
	g2.add_child(d2)
	d2.set_process(false)
	d2.setup(g2, false)
	d2.play({"id": "sam", "letterbox": false, "cues": [
		{"at": 0.0, "do": "place", "actor": "sam", "to": {"pos": [0, 0, 0], "yaw": 0}},
		{"at": 0.1, "do": "walk", "actor": "sam", "to": {"pos": [0, 0, -5], "yaw": 0}, "speed": 1.4},
		{"at": 0.2, "do": "wait", "actor": "sam", "max": 20.0}], "length": 0.5})
	d2.tick(0.15)
	d2.tick(0.05)
	check("sam_is_player", pl.placed.size() == 1 and d2.figures.is_empty() and pl.control_enabled == false
		and pl.auto_move.distance_to(Vector3(0, 0, -0.5)) < 0.01, "placed %s auto %s ctl %s" % [pl.placed, pl.auto_move, pl.control_enabled])
	pl.position = Vector3(0, 0, -4.9)      # the body walked there under its own physics
	d2.tick(0.1)
	for k in 10:
		d2.tick(0.1)
	check("sam_walk_ends_control_back", not d2.active and pl.auto_move == Vector3.ZERO and pl.control_enabled == true)
	g.queue_free()
	g2.queue_free()
