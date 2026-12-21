extends SceneTree
## Headless test of scripts/ghosts.gd: fade in and out through the shader, every part of the rig ghosted, the
## boy's lead-and-wait (waits while the player lags, goes on when he catches up, arrives, vanishes), the soldier
## vanishing at the end of his route, the Lady scaring a guard who sees her (through scripts/stealth.gd), the
## Hitchhiker in the passenger seat (line, then gone), and the ghost-hunt photo check (maths and a real ray).
##   godot --headless --path . --script res://tools/ghosts_test.gd
## Prints "TEST ghosts_test PASS (0 failed)" or "TEST ghosts_test FAIL (n failed)".

const Ghosts = preload("res://scripts/ghosts.gd")
const Stealth = preload("res://scripts/stealth.gd")
const Guards = preload("res://scripts/guards.gd")
const Layers = preload("res://scripts/layers.gd")

var fails := 0


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(120.0, true, true, true).timeout
	print("TEST ghosts_test FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func _stub(src: String) -> Node:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	return s.new()


func _run() -> void:
	await process_frame
	_fade_and_material()
	_lead()
	_soldier()
	_lady()
	_passenger()
	_photo_maths()
	await _photo_real()
	_mission_bound()
	print("TEST ghosts_test %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)


func _new_ghosts(game: Node = null) -> Node3D:
	var gh: Node3D = Ghosts.new()
	root.add_child(gh)
	gh.setup(game)
	gh.set_process(false)          # stepped by hand
	return gh


func _count_ghosted(n: Node, mat: Material, out: Array) -> void:
	for c in n.get_children():
		if c is GeometryInstance3D:
			out[0] += 1
			if (c as GeometryInstance3D).material_override == mat:
				out[1] += 1
		_count_ghosted(c, mat, out)


func _fade_and_material() -> void:
	var gh := _new_ghosts()
	var n: Node3D = gh.spawn("lady", "lady", Vector3(1, 2, 3), 0.5)
	check("spawn_place", n.position.is_equal_approx(Vector3(1, 2, 3)) and gh.exists("lady"))
	check("fade_starts_0", gh.fade_of("lady") == 0.0)
	var mat: ShaderMaterial = gh.ghosts.lady.mat
	var cnt := [0, 0]
	_count_ghosted(n, mat, cnt)
	check("all_parts_ghosted", cnt[0] >= 18 and cnt[0] == cnt[1], "%d of %d" % [cnt[1], cnt[0]])
	check("dress_added", n.find_child("hips", true, false).get_child_count() > 3)
	for i in 10:
		gh.step(0.1)
	check("fading_in", gh.fade_of("lady") > 0.5 and gh.fade_of("lady") < 1.0, "%.2f" % gh.fade_of("lady"))
	for i in 10:
		gh.step(0.1)
	check("faded_in", gh.fade_of("lady") == 1.0 and float(mat.get_shader_parameter("fade")) == 1.0)
	var gone := [false]
	gh.vanished.connect(func(id): gone[0] = id == "lady")
	gh.vanish("lady", 0.5)
	for i in 7:
		gh.step(0.1)
	check("vanished", gone[0] and not gh.exists("lady"))
	check("shader_compiles", Ghosts.ghost_shader().code.length() > 100)
	gh.queue_free()


func _lead() -> void:
	var gh := _new_ghosts()
	gh.spawn("boy", "boy", Vector3.ZERO)
	gh.lead("boy", [[0, 0, 0], [0, 0, -20], [0, 0, -40]], {"speed": 2.0, "wait_dist": 9.0, "resume_dist": 5.0,
		"vanish_at_end": true, "end_line": "This way, sir."})
	var ev := {"wait": [], "arrived": false, "said": "", "gone": false}
	gh.waiting_changed.connect(func(_id, w): ev.wait.append(w))
	gh.arrived.connect(func(_id): ev.arrived = true)
	gh.said.connect(func(_s, t, _d): ev.said = t)
	gh.vanished.connect(func(_id): ev.gone = true)
	gh.watcher_pos = Vector3(0, 0, 2)
	# the player stands still: the boy walks on until he is 9 m away, then waits
	for i in 60:
		gh.step(0.1)
	var p1: Vector3 = gh.node("boy").position
	check("lead_waits", gh.is_waiting("boy") and ev.wait == [true] and absf(p1.z + 7.0) < 0.3, "z %.2f" % p1.z)
	for i in 30:
		gh.step(0.1)
	check("lead_holds_position", gh.node("boy").position.is_equal_approx(p1))
	var y: float = gh.node("boy").rotation.y
	check("lead_faces_player", absf(wrapf(y - PI, -PI, PI)) < 0.2, "%.2f" % y)
	# the player catches up: he goes on
	gh.watcher_pos = p1 + Vector3(0, 0, 4)
	gh.step(0.1)
	check("lead_resumes", not gh.is_waiting("boy") and ev.wait == [true, false])
	# the player keeps up 3 m behind: no more waiting, the boy arrives, says his line and vanishes
	for i in 300:
		gh.watcher_pos = gh.node("boy").position + Vector3(0, 0, 3) if gh.exists("boy") else gh.watcher_pos
		gh.step(0.1)
	check("lead_arrived", ev.arrived and ev.said == "This way, sir.")
	check("lead_vanished", ev.gone and not gh.exists("boy"))
	check("lead_no_more_waits", ev.wait == [true, false], str(ev.wait))
	gh.queue_free()


func _soldier() -> void:
	var gh := _new_ghosts()
	gh.spawn("soldier", "soldier", Vector3.ZERO)
	gh.lead("soldier", [[0, 0, 0], [10, 0, 0]], {"speed": 3.0, "wait_dist": 50.0})
	gh.watcher_pos = Vector3(-2, 0, 0)
	var gone := [false]
	gh.vanished.connect(func(_id): gone[0] = true)
	for i in 60:
		gh.step(0.1)
	check("soldier_route_end", not gh.exists("soldier") and gone[0])
	gh.queue_free()


func _lady() -> void:
	var game := _stub("extends Node\nvar stealth = null\n")
	root.add_child(game)
	var st: Node = Stealth.new()
	game.add_child(st)
	st.setup(null)
	st.los_enabled = false
	st.response = "none"
	st.add_guard([Vector3(0, 0, 0)], {"mode": "stand", "yaw": 0.0})          # looks along -Z, towards the walk
	st.add_guard([Vector3(0, 0, -30)], {"mode": "stand", "yaw": 0.0})        # looks away from it
	game.stealth = st
	var gh := _new_ghosts(game)
	gh.watcher_pos = Vector3(100, 0, 100)
	gh.spawn("lady", "lady", Vector3(-5, 0, -10))
	gh.walk_route("lady", [[-5, 0, -10], [5, 0, -10], [5, 0, -20], [-5, 0, -20]], {"speed": 1.2})
	for i in 30:
		gh.step(0.1)
	var g1 = st.guard(st.guard_ids()[0])
	var g2 = st.guard(st.guard_ids()[1])
	check("lady_scares_watching_guard", g1.state == Guards.FLEE, g1.state)
	check("lady_not_seen_from_behind", g2.state == Guards.PATROL, g2.state)
	var p0: Vector3 = gh.node("lady").position
	for i in 200:
		gh.step(0.1)
	check("lady_keeps_walking", gh.exists("lady") and gh.node("lady").position.distance_to(p0) > 0.5)
	gh.queue_free()
	game.queue_free()


func _passenger() -> void:
	var car := Node3D.new()
	root.add_child(car)
	var gh := _new_ghosts()
	var said := [""]
	var gone := [false]
	gh.said.connect(func(sp, t, _d): said[0] = "%s: %s" % [sp, t])
	gh.vanished.connect(func(_id): gone[0] = true)
	var n: Node3D = gh.ride_passenger("hitchhiker", "Not the bridge.", {"car": car, "hold": 1.0})
	check("passenger_in_car", n.get_parent() == car and n.position.x > 0.0)
	check("passenger_sits", gh.ghosts.hitchhiker.fig.state == "sit_drive")
	for i in 10:
		gh.step(0.1)
	check("passenger_silent_while_appearing", said[0] == "")
	for i in 6:
		gh.step(0.1)
	check("passenger_says_line", said[0] == "Passenger: Not the bridge.", said[0])
	for i in 60:
		gh.step(0.1)
	check("passenger_gone", gone[0] and not gh.exists("hitchhiker"))
	gh.queue_free()
	car.queue_free()


func _photo_maths() -> void:
	var xf := Transform3D(Basis(), Vector3(0, 1.6, 0))      # looking along -Z
	check("photo_ok", Ghosts.photo_reason(xf, 70.0, 16.0 / 9.0, Vector3(0, 2, -20), 1.0) == "ok")
	check("photo_day", Ghosts.photo_reason(xf, 70.0, 16.0 / 9.0, Vector3(0, 2, -20), 0.2) == "day")
	check("photo_behind", Ghosts.photo_reason(xf, 70.0, 16.0 / 9.0, Vector3(0, 2, 20), 1.0) == "off_frame")
	check("photo_side", Ghosts.photo_reason(xf, 70.0, 16.0 / 9.0, Vector3(40, 2, -20), 1.0) == "off_frame")
	check("photo_far", Ghosts.photo_reason(xf, 70.0, 16.0 / 9.0, Vector3(0, 2, -100), 1.0, 60.0) == "too_far")
	var turned := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)    # looking along -X
	check("photo_turned", Ghosts.photo_reason(turned, 70.0, 1.6, Vector3(-30, 0, 0), 1.0) == "ok")


## Added in review: ghosts a mission brought fade out once the mission is over (abort emits no signal), ghosts
## made outside a mission or with "keep" stay; lines go to missions.queue_sub when it exists, else _queue_sub.
func _mission_bound() -> void:
	var ms := _stub("extends Node\nvar state := \"running\"\nvar subs := []\nvar old := []\n" +
		"func queue_sub(s, t, d):\n\tsubs.append(t)\nfunc _queue_sub(s, t, d):\n\told.append(t)\n")
	var game := _stub("extends Node\nvar missions = null\n")
	game.missions = ms
	root.add_child(game)
	var gh := _new_ghosts(game)
	gh.watcher_pos = Vector3.ZERO
	gh.spawn("boy", "boy", Vector3.ZERO)
	gh.spawn("kept", "lady", Vector3(5, 0, 0), 0.0, {"keep": true})
	gh.say("boy", "Over here.")
	check("say_public_queue_sub", ms.subs == ["Over here."] and ms.old.is_empty(), "%s %s" % [ms.subs, ms.old])
	for i in 20:
		gh.step(0.1)
	check("mission_ghost_stays_while_running", gh.exists("boy") and gh.fade_of("boy") == 1.0)
	ms.state = "idle"
	for i in 20:
		gh.step(0.1)
	check("mission_ghost_gone_after", not gh.exists("boy") and gh.exists("kept"))
	ms.state = "idle"
	gh.spawn("free", "soldier", Vector3.ZERO)
	for i in 20:
		gh.step(0.1)
	check("free_roam_ghost_stays", gh.exists("free"))
	var ms2 := _stub("extends Node\nvar state := \"running\"\nvar old := []\n" +
		"func _queue_sub(s, t, d):\n\told.append(t)\n")
	game.missions = ms2
	gh.say("free", "Halt.")
	check("say_private_fallback", ms2.old == ["Halt."])
	gh.queue_free()
	game.queue_free()


func _photo_real() -> void:
	var gh := _new_ghosts()
	gh.night_override = 1.0
	var cam := Camera3D.new()
	cam.fov = 70.0
	root.add_child(cam)
	cam.position = Vector3(0, 1.6, 0)
	gh.add_spot("castle_walls", Vector3(0, 0, -30), "the Lady on the Walls")
	gh.add_spot("upnor", Vector3(300, 0, 0), "the boy at Upnor")
	await physics_frame
	var r: Dictionary = gh.take_photo(cam)
	check("photo_take_ok", r.ok and r.spot == "castle_walls", str(r))
	check("photo_remembered", gh.photo_ids().size() == 1 and gh.photo_ids()[0] == "castle_walls")
	r = gh.take_photo(cam)
	check("photo_already", not r.ok and r.reason == "already", str(r))
	gh.add_spot("fort", Vector3(0, 0, -40), "Fort Amherst")
	gh.photographed.clear()
	gh.remove_spot("castle_walls")
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(10, 10, 1)
	cs.shape = bs
	sb.add_child(cs)
	sb.position = Vector3(0, 2, -15)
	root.add_child(sb)
	for i in 3:
		await physics_frame
	r = gh.take_photo(cam)
	check("photo_blocked", not r.ok and r.reason == "blocked", str(r))
	gh.night_override = 0.1
	sb.queue_free()
	for i in 2:
		await physics_frame
	r = gh.take_photo(cam)
	check("photo_daylight", not r.ok and r.reason == "day", str(r))
	gh.restore_photos(["upnor", "fort"])
	check("photo_restore", gh.photographed.has("upnor") and gh.photographed.has("fort"))
	cam.queue_free()
	gh.queue_free()
