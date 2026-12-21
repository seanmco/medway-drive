extends SceneTree
## Headless test of stealth (scripts/stealth.gd, scripts/guards.gd, scripts/stealth_ui.gd):
## detection maths (range, cone, light, crouch, motion, torch, lamps), the guard state machine (patrol ->
## suspicious -> search -> patrol, alert -> search, noise, flee, knock-out), the manager (alarm once, radio
## call, fail response through a stub missions node, police response through a stub wanted node), line of sight
## against a real wall, and mission 6's follow helper (lost, seen while the target glances back, finished).
##   godot --headless --path . --script res://tools/stealth_test.gd
## Prints "TEST stealth_test PASS (0 failed)" or "TEST stealth_test FAIL (n failed)".

const Stealth = preload("res://scripts/stealth.gd")
const Guards = preload("res://scripts/guards.gd")
const Layers = preload("res://scripts/layers.gd")

var fails := 0


func _initialize() -> void:
	_watchdog()
	_run()


func _watchdog() -> void:
	await create_timer(120.0, true, true, true).timeout
	print("TEST stealth_test FAIL (timed out)")
	quit(2)


func check(name: String, ok: bool, detail := "") -> void:
	print("TEST %s %s %s" % [name, "PASS" if ok else "FAIL", detail])
	if not ok:
		fails += 1


func _stub(src: String) -> Node:
	var s := GDScript.new()
	s.source_code = src
	s.reload()
	var n: Node = s.new()
	return n


func _run() -> void:
	await process_frame
	_maths()
	_state_machine()
	_manager()
	await _line_of_sight()
	_follow()
	await _review_fixes()
	print("TEST stealth_test %s (%d failed)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(0 if fails == 0 else 1)


# guard at the origin looking along -Z (yaw 0), eye 1.62 m up; targets' chests at 1.1 m
func _r(x: float, z: float, light := 1.0, crouch := false, spd := 1.4, sight := 22.0, ang := 55.0) -> float:
	return Guards.detect_rate(Vector3(0, 1.62, 0), 0.0, Vector3(x, 1.1, z), sight, ang, light, crouch, spd)


func _maths() -> void:
	check("rate_in_front", _r(0, -10) > 0.0, "%.3f" % _r(0, -10))
	check("rate_falls_with_distance", _r(0, -5) > _r(0, -15) and _r(0, -15) > 0.0,
		"5 m %.3f, 15 m %.3f" % [_r(0, -5), _r(0, -15)])
	check("out_of_range_zero", _r(0, -23) == 0.0)
	check("behind_zero", _r(0, 10) == 0.0)
	check("cone_edge", _r(10 * sin(deg_to_rad(50)), -10 * cos(deg_to_rad(50))) > 0.0
		and _r(10 * sin(deg_to_rad(60)), -10 * cos(deg_to_rad(60))) == 0.0)
	check("centre_beats_edge", _r(0, -10) > _r(10 * sin(deg_to_rad(50)), -10 * cos(deg_to_rad(50))))
	check("peripheral_close_only", _r(3 * sin(deg_to_rad(80)), -3 * cos(deg_to_rad(80))) > 0.0
		and _r(6 * sin(deg_to_rad(80)), -6 * cos(deg_to_rad(80))) == 0.0)
	check("touch_always", _r(0, 0.8) == Guards.TOUCH_RATE)
	check("night_shortens_sight", _r(0, -15, 1.0) > 0.0 and _r(0, -15, 0.1) == 0.0 and _r(0, -6, 0.1) > 0.0,
		"night 6 m %.3f" % _r(0, -6, 0.1))
	check("crouch_shortens_sight", _r(0, -14, 1.0, false) > 0.0 and _r(0, -14, 1.0, true) == 0.0
		and _r(0, -8, 1.0, true) < _r(0, -8, 1.0, false))
	check("still_harder_than_sprint", _r(0, -10, 1.0, false, 0.0) < _r(0, -10, 1.0, false, 6.5))
	check("noise_levels", Guards.noise_level(6.5, false) == 1.0 and Guards.noise_level(1.2, true) < Guards.noise_level(1.2, false)
		and Guards.noise_level(0.0, false) == 0.0)
	check("up_a_wall_unseen", Guards.detect_rate(Vector3(0, 1.62, 0), 0.0, Vector3(0, 12.0, -2.0), 22, 55, 1, false, 1) == 0.0)
	# light: night, lamps, torch
	var st: Node = Stealth.new()
	root.add_child(st)
	st.setup(null)
	st.night_override = 1.0
	check("light_night_dark", is_equal_approx(st.light_at(Vector3(50, 0, 0)), 1.0 - Stealth.NIGHT_DARK))
	st.add_lamp(Vector3(0, 0, 0), 8.0)
	check("light_lamp", st.light_at(Vector3(2, 0, 0)) > 0.7 and st.light_at(Vector3(20, 0, 0)) < 0.2)
	st.lamps.clear()
	var g = st.add_guard([Vector3(0, 0, 0)], {"mode": "stand", "yaw": 0.0})
	check("torch_beam_lights", st.light_for(g, Vector3(0, 0, -10)) >= Stealth.TORCH_LIGHT
		and st.light_for(g, Vector3(8, 0, -6)) < 0.3)
	st.night_override = 0.0
	st.end()
	st.queue_free()


func _state_machine() -> void:
	var g = Guards.new()
	g.build()
	g.set_route([Vector3(0, 0, 0), Vector3(0, 0, -10)], [], "loop")
	var states: Array = []
	g.state_changed.connect(func(_g, s, _o): states.append(s))
	var tp := Vector3(0, 0, -8)
	# patrol -> suspicious at 0.3
	for i in 10:
		g.think(0.1, 0.5, tp)
	check("sm_suspicious", g.state == Guards.SUSPICIOUS and g.meter > 0.45, "%s %.2f" % [g.state, g.meter])
	# unseen for the look time -> search (meter still above 0)
	for i in 25:
		g.think(0.1, 0.0, tp)
	check("sm_search", g.state == Guards.SEARCH, g.state)
	check("sm_last_known", g.last_known.is_equal_approx(tp))
	# search walks there, looks round, gives up -> patrol
	for i in 300:
		g.move(0.1)
		g.think(0.1, 0.0, tp)
	check("sm_back_to_patrol", g.state == Guards.PATROL and g.meter == 0.0, "%s %.2f" % [g.state, g.meter])
	check("sm_reached_last_known", states.has(Guards.SEARCH))
	# quick full sighting -> alert
	for i in 4:
		g.think(0.1, 3.0, tp)
	check("sm_alert", g.state == Guards.ALERT, g.state)
	# alerted guard runs at the target
	var before: Vector3 = g.position
	g.position = Vector3(0, 0, 10)
	for i in 10:
		g.move(0.1)
	check("sm_alert_runs", g.position.z < 10.0 - 3.0, "%.2f" % g.position.z)
	g.position = before
	# lost for ALERT_LOSE -> search
	for i in 45:
		g.think(0.1, 0.0, tp)
	check("sm_alert_to_search", g.state == Guards.SEARCH, g.state)
	# reset and hear a noise
	g.meter = 0.0
	g._back_to_patrol()
	g.think(0.1, 0.0, Vector3.ZERO, true, Vector3(5, 0, 5))
	check("sm_heard", g.state == Guards.SUSPICIOUS and g.last_known.is_equal_approx(Vector3(5, 0, 5)))
	# a glimpse that fades away: suspicious, then patrol again with the meter empty
	g.meter = 0.0
	g._back_to_patrol()
	g.think(0.1, 3.2, tp)
	for i in 30:
		g.think(0.1, 0.0, tp)
	check("sm_glimpse_forgotten", g.state == Guards.PATROL, "%s %.2f" % [g.state, g.meter])
	# flee and come back
	g.flee(Vector3(0, 0, -3), 2.0)
	var p0: Vector3 = g.position
	for i in 10:
		g.move(0.1)
		g.think(0.1, 3.0, tp)                 # a fleeing guard does not notice anyone
	check("sm_flee", g.state == Guards.FLEE and g.position.distance_to(p0) > 3.0 and g.meter == 0.0)
	for i in 12:
		g.think(0.1, 0.0, tp)
	check("sm_flee_over", g.state == Guards.PATROL)
	# patrol walks the route
	g.position = Vector3.ZERO
	g._idx = 1
	for i in 50:
		g.move(0.1)
	check("sm_patrol_walks", absf(g.position.z + 7.0) < 0.3, "%.2f" % g.position.z)
	# knocked out: no more thinking
	g.knock_out()
	g.think(0.1, 4.0, tp)
	check("sm_out", g.state == Guards.OUT and g.meter == 0.0)
	g.free()


func _manager() -> void:
	var ms := _stub("extends Node\nvar failed := \"\"\nfunc fail(r):\n\tfailed = r\n")
	var wd := _stub("extends Node\nvar level := 0\nfunc set_level(n):\n\tlevel = n\n")
	var game := _stub("extends Node\nvar missions = null\nvar wanted = null\nvar player = null\n")
	game.missions = ms
	game.wanted = wd
	root.add_child(game)
	var st: Node = Stealth.new()
	game.add_child(st)
	st.setup(game)
	st.los_enabled = false
	var tgt := Node3D.new()
	root.add_child(tgt)
	st.target = tgt
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand", "yaw": 0.0},
		{"route": [[15, 0, 0], [15, 0, 10]], "mode": "pingpong"},
		{"route": [[200, 0, 0]], "mode": "stand"}],
		"response": "fail", "fail_text": "Seen by the guard."})
	var alarms := [0]
	var alerts := [0]
	st.alarm.connect(func(_p, _r): alarms[0] += 1)
	st.alerted.connect(func(_id, _p): alerts[0] += 1)
	check("mgr_guards", st.guard_ids().size() == 3 and st.ui != null)
	tgt.position = Vector3(0, 0, -30)
	for i in 10:
		st.tick(0.1)
	check("mgr_unseen_far", st.worst_state() == Guards.PATROL and st.max_meter() == 0.0)
	tgt.position = Vector3(0, 0, -6)
	for i in 30:
		st.tick(0.1)
	var g1 = st.guard(st.guard_ids()[0])
	var g2 = st.guard(st.guard_ids()[1])
	var g3 = st.guard(st.guard_ids()[2])
	check("mgr_alert", g1.state == Guards.ALERT and st.worst_state() == Guards.ALERT, g1.state)
	check("mgr_alarm_once", alarms[0] == 1 and alerts[0] >= 1, "alarms %d" % alarms[0])
	check("mgr_fail_response", ms.failed == "Seen by the guard.", ms.failed)
	check("mgr_radio", g2.state == Guards.SEARCH or g2.state == Guards.ALERT, g2.state)
	check("mgr_radio_range", g3.state == Guards.PATROL, g3.state)
	# police response
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand", "yaw": 0.0}], "response": "police",
		"police_level": 2})
	tgt.position = Vector3(0, 0, -4)
	for i in 20:
		st.tick(0.1)
	check("mgr_police_response", wd.level == 2, "level %d" % wd.level)
	# night, crouched, not moving, 9 m away: unseen; standing in a lamp's light: seen
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand", "yaw": 0.0, "torch": false}], "response": "none"})
	st.night_override = 1.0
	st.force_crouch = 1
	tgt.position = Vector3(3, 0, -9)
	for i in 40:
		st.tick(0.1)
	check("mgr_dark_crouched_unseen", st.max_meter() == 0.0, "%.2f" % st.max_meter())
	st.force_crouch = 0
	st.add_lamp(Vector3(3, 0, -9), 6.0)
	for i in 40:
		st.tick(0.1)
	check("mgr_lamp_seen", st.max_meter() > 0.3, "%.2f" % st.max_meter())
	# noise: sprinting past behind a guard is heard
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand", "yaw": 0.0}], "response": "none"})
	st.night_override = 0.0
	tgt.position = Vector3(-4, 0, 4)
	st.tick(0.1)
	tgt.position = Vector3(-3.3, 0, 4)          # 7 m/s
	st.tick(0.1)
	var gn = st.guard(st.guard_ids()[0])
	check("mgr_heard_sprint", gn.state == Guards.SUSPICIOUS, gn.state)
	# scare: guard facing the thing flees, one facing away does not
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand", "yaw": 0.0},
		{"route": [[2, 0, 0]], "mode": "stand", "yaw": 180.0}], "response": "none"})
	tgt.position = Vector3(100, 0, 100)
	var fled: int = st.scare(Vector3(1, 0, -8), 14.0)
	check("mgr_scare", fled == 1 and st.guard(st.guard_ids()[0]).state == Guards.FLEE
		and st.guard(st.guard_ids()[1]).state == Guards.PATROL, "fled %d" % fled)
	# a knocked-out guard is heard by the one next to it
	st.knock_out(st.guard_ids()[1])
	check("mgr_knockout", st.guard(st.guard_ids()[1]).state == Guards.OUT)
	# ui draws without error
	st.ui.queue_redraw()
	st.end()
	check("mgr_end", st.guards.is_empty() and not st.active)
	tgt.queue_free()
	game.queue_free()


func _line_of_sight() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var st: Node = Stealth.new()
	world.add_child(st)
	st.setup(null)
	var tgt := Node3D.new()
	world.add_child(tgt)
	st.target = tgt
	var sb := StaticBody3D.new()
	sb.collision_layer = Layers.WORLD
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(6, 4, 0.4)
	cs.shape = bs
	sb.add_child(cs)
	sb.position = Vector3(0, 2, -5)
	world.add_child(sb)
	for i in 3:
		await physics_frame
	var eye := Vector3(0, 1.62, 0)
	check("los_blocked", not st.line_of_sight(eye, Vector3(0, 1.1, -10)))
	check("los_clear", st.line_of_sight(eye, Vector3(8, 1.1, -10)))
	st.add_guard([Vector3(0, 0, 0)], {"mode": "stand", "yaw": 0.0, "snap_ground": false})
	st.response = "none"
	tgt.position = Vector3(0, 0, -10)
	for i in 20:
		st.tick(0.1)
	check("los_hidden_behind_wall", st.max_meter() == 0.0, "%.2f" % st.max_meter())
	tgt.position = Vector3(7, 0, -9)
	for i in 20:
		st.tick(0.1)
	check("los_seen_past_wall", st.max_meter() > 0.3, "%.2f" % st.max_meter())
	st.end()
	world.queue_free()


func _follow() -> void:
	var st: Node = Stealth.new()
	root.add_child(st)
	st.setup(null)
	st.los_enabled = false
	var tgt := Node3D.new()
	root.add_child(tgt)
	st.target = tgt
	var route := [[0, 0, 0], [0, 0, -80]]
	var res := {"failed": "", "done": false, "warn": []}
	st.follow_failed.connect(func(r): res.failed = r)
	st.follow_finished.connect(func(): res.done = true)
	st.follow_warning.connect(func(k): res.warn.append(k))
	# 1. stay put: the target walks away; warning, then lost after the grace time
	st.follow_begin({"route": route, "speed": 2.0, "max_dist": 30, "warn_dist": 20, "lost_grace": 3, "fail": false,
		"glance_every": [100, 100], "snap_ground": false})
	tgt.position = Vector3(0, 0, 6)
	_sim(st, 30.0, func(_f): pass)
	check("follow_lost", res.failed == "lost" and res.warn.has("far"), str(res))
	# 2. close behind in daylight, standing: the glance back sees you
	res.failed = ""
	res.warn.clear()
	st.follow_begin({"route": route, "speed": 1.3, "max_dist": 35, "warn_dist": 25, "glance_every": [4, 4],
		"glance_time": 2.5, "fail": false, "snap_ground": false})
	_sim(st, 30.0, func(f): tgt.position = f.position + Vector3(0, 0, 9))
	check("follow_seen", res.failed == "seen" and res.warn.has("glance"), str(res))
	# 3. at night, crouched, 14 m back: never seen, never lost, the walk ends
	res.failed = ""
	res.warn.clear()
	st.night_override = 1.0
	st.force_crouch = 1
	st.follow_begin({"route": route, "speed": 2.0, "max_dist": 35, "warn_dist": 25, "glance_every": [4, 4],
		"glance_time": 2.0, "fail": false, "snap_ground": false})
	_sim(st, 70.0, func(f): tgt.position = f.position + Vector3(0, 0, 14))
	check("follow_finished", res.done and res.failed == "", str(res))
	check("follow_glanced", res.warn.has("glance"))
	st.end()
	st.queue_free()
	tgt.queue_free()


## Cases added in review: a "once" guard keeps watching at its post, a standing guard faces its post again after
## a search, the follow-a-node meter does not write into the mission's step, a teleport is not heard as a sprint,
## an alarm that fails the mission ends stealth cleanly mid-tick, and an abandoned mission ends stealth.
func _review_fixes() -> void:
	var ms := _stub("extends Node\nsignal mission_failed(id, reason)\nsignal mission_passed(id, earned)\n" +
		"var state := \"running\"\nvar failed := \"\"\nfunc fail(r):\n\tfailed = r\n\tstate = \"failed\"\n" +
		"\tmission_failed.emit(\"m\", r)\n")
	var game := _stub("extends Node\nvar missions = null\nvar wanted = null\nvar player = null\n")
	game.missions = ms
	root.add_child(game)
	var st: Node = Stealth.new()
	game.add_child(st)
	st.setup(game)
	st.los_enabled = false
	var tgt := Node3D.new()
	root.add_child(tgt)
	st.target = tgt
	tgt.position = Vector3(0, 0, 500)
	# 1. a guard on a "once" route reaches its post and still sees
	st.begin({"guards": [{"route": [[0, 0, 0], [0, 0, -4]], "mode": "once", "snap_ground": false}], "response": "none"})
	var g = st.guard(st.guard_ids()[0])
	for i in 60:
		g.move(0.1)
	check("fix_once_post_stands", g.state == Guards.PATROL and g.mode == "stand" and g.is_active()
		and absf(g.position.z + 4.0) < 0.3, "%s %s %.2f" % [g.state, g.mode, g.position.z])
	tgt.position = Vector3(0, 0, -10)
	st.tick(0.1)
	for i in 20:
		st.tick(0.1)
	check("fix_once_post_watches", g.meter > 0.3, "%.2f" % g.meter)
	# 2. a standing guard with a yaw searches, then turns back to its post's heading
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand", "yaw": 90.0, "snap_ground": false}], "response": "none"})
	g = st.guard(st.guard_ids()[0])
	g.investigate(Vector3(0, 0, 6), 0.4)
	for i in 400:
		g.move(0.1)
		g.think(0.1, 0.0, Vector3.ZERO)
	check("fix_stand_back_at_post", g.state == Guards.PATROL and g.position.length() < 0.35, "%s %s" % [g.state, g.position])
	check("fix_stand_faces_post", absf(wrapf(g.face_yaw - deg_to_rad(90.0), -PI, PI)) < 0.05, "%.2f" % g.face_yaw)
	# 3. a teleport between operations is not heard as a sprint
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand", "yaw": 180.0}], "response": "none"})
	tgt.position = Vector3(0, 0, 3)
	st.tick(0.1)
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand", "yaw": 180.0, "hear": 9.0}], "response": "none"})
	tgt.position = Vector3(0, 0, -3)             # 6 m from where the last operation saw the target, behind the guard
	st.tick(0.1)
	g = st.guard(st.guard_ids()[0])
	check("fix_no_teleport_noise", g.state == Guards.PATROL and g.meter == 0.0, "%s %.2f" % [g.state, g.meter])
	# 4. the follow-a-node meter lives in stealth, not in the step Dictionary
	var walker := Node3D.new()
	root.add_child(walker)
	walker.position = Vector3(0, 0, -6)
	var step := {"node": walker, "watch": true, "fail": false, "max_dist": 35}
	tgt.position = Vector3(0, 0, -12)            # the walker faces -Z (yaw 0), towards the player 6 m off
	st.end()
	st.follow_begin(step)
	for i in 30:
		st.tick(0.1)
	check("fix_follow_node_meter", st.follow_meter() > 0.3 and not step.has("_meter") and step.size() == 4,
		"%.2f %s" % [st.follow_meter(), str(step.keys())])
	st.follow_begin(step)
	check("fix_follow_node_restart_clean", st.follow_meter() == 0.0)
	st.end()
	walker.queue_free()
	# 5. the alarm fails the mission inside the tick: stealth ends and stays ended
	ms.state = "running"
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand", "yaw": 0.0},
		{"route": [[3, 0, 0]], "mode": "stand", "yaw": 0.0}], "response": "fail", "fail_text": "Seen."})
	tgt.position = Vector3(0, 0, -3)
	for i in 20:
		st.tick(0.1)
		if ms.failed != "":
			break                                    # check the state right after the tick that failed it
	check("fix_fail_ends_cleanly", ms.failed == "Seen." and not st.active and st.guards.is_empty()
		and st.worst_state() == Guards.PATROL, "%s %s %s" % [ms.failed, st.active, st.worst_state()])
	# 6. abandoned mission (missions.abort emits nothing): stealth ends on the next physics frame
	ms.state = "running"
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand"}], "response": "none"})
	tgt.position = Vector3(0, 0, 500)
	await physics_frame
	check("fix_still_running", st.active)
	ms.state = "idle"
	await physics_frame
	await physics_frame
	check("fix_abort_ends", not st.active and st.guards.is_empty())
	# 7. begun with no mission running: never ended by that check
	st.begin({"guards": [{"route": [[0, 0, 0]], "mode": "stand"}], "response": "none"})
	await physics_frame
	await physics_frame
	check("fix_free_roam_kept", st.active)
	st.end()
	tgt.queue_free()
	game.queue_free()


## Steps the stealth node like the game would: move every 1/60 s, AI every 0.1 s; place() moves the player.
func _sim(st: Node, secs: float, place: Callable) -> void:
	var t := 0.0
	var acc := 0.0
	var dt := 1.0 / 60.0
	while t < secs:
		var f = st.follow
		if f == null or not is_instance_valid(f):
			return
		f.move(dt)
		place.call(f)
		acc += dt
		if acc >= 0.1:
			st.tick(acc)
			acc = 0.0
		t += dt
