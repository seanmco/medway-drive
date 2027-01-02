extends SceneTree
## A player's go-kart race at Duckmore Park (2.8.0, scripts/karts/kart_event.gd, kart_desk.gd) in the whole running game: the way
## there (menu line, big map, sat nav), the box and the desk with keys and with the pad's buttons, refused with a job on or the
## police after him, a whole race by the computer driver, leaving in every way, cars left on the circuit, the save, the menu in
## mid-race, the car and the phone as they were.
##   godot --headless --path . --fixed-fps 60 --script res://tools/kart_visit_test.gd      (own APPDATA)
const Times = preload("res://scripts/karts/kart_times.gd")
const SaveGame = preload("res://scripts/savegame.gd")
const Layers = preload("res://scripts/layers.gd")
var bad := 0
var g
var ks
var ce


func _initialize() -> void: _run.call_deferred()


## No kart is left to get into. (The aircraft of Rochester Airport, near by, are in game.boats too.)
func no_karts() -> bool:
	return g.boats.all(func(b: Variant) -> bool: return is_instance_valid(b) and b.get("IS_AIRCRAFT") != null)


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST kartvisit_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func ticks(n: int) -> void:
	for i in n: await physics_frame


func send(e: InputEvent) -> void:
	Input.parse_input_event(e)
	Input.flush_buffered_events()


## An action, inside this program only.
func tap(a: StringName, n := 3) -> void:
	for on in [true, false]:
		var e := InputEventAction.new()
		e.action = a
		e.pressed = on
		send(e)
		await ticks(n if on else 2)


func pad(b: JoyButton) -> void:
	for on in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = on
		send(e)
		await ticks(3)


func key(k: Key) -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = on
		send(e)
		await ticks(3)


func spawned() -> bool:
	var t0 := Time.get_ticks_msec()
	while (not g.playing or g.waiting_spawn) and Time.get_ticks_msec() - t0 < 300000: await process_frame
	return g.playing and not g.waiting_spawn


## The car in the box, turned as given, standing.
func to_box(dir: Vector2, at := Vector2.INF) -> void:
	var q: Vector2 = ks.BOX if not at.is_finite() else at
	g.car.place(Vector3(q.x, ks._ground(q, 0.0) + 0.35, q.y), Vector3(dir.x, 0.0, dir.y))


## Away and back again, so that the box offers it anew.
func again() -> void:
	to_box(ks.BOX_DIR, ks.BOX - ks.BOX_DIR * -22.0)
	await ticks(40)
	to_box(ks.BOX_DIR)


func opened(n: int) -> bool:
	for i in n:
		await physics_frame
		if ks.is_open:
			await ticks(5)
			return true
	return false


func gate_shut() -> bool:
	var q := PhysicsRayQueryParameters3D.create(Vector3(-1941.0, 0, 5094.0), Vector3(-1946.0, 0, 5112.0), Layers.WORLD)
	q.from.y = ks._ground(Vector2(-1941.0, 5094.0), 0.0) + 0.5
	q.to.y = ks._ground(Vector2(-1946.0, 5112.0), 0.0) + 0.5
	return not g.get_world_3d().direct_space_state.intersect_ray(q).is_empty()


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	SaveGame.path = "user://kart_visit_save.json"
	Times.use("user://kart_times_visit.json")
	root.size = Vector2i(1600, 900)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	g.autotest = true
	ks = g.karts
	ce = g.car_entry
	check("made", ks != null and ks.track != null and not ks.on())
	check("not_in_the_menu", ks.start(1, 3) != "" and not ks.on())
	# the menu's line
	while not g.nav.ready: await process_frame
	g.menus.open_start()
	g.menus.show_screen("car")
	g.menus._car_done()
	await process_frame
	check("menu_line", g.menus._parts.has("karts"))
	g.menus._parts["done"].grab_focus()
	await key(KEY_UP)
	check("menu_reached_by_arrows", String(g.menus.focused().name) == "karts", String(g.menus.focused().name))
	await key(KEY_ENTER)
	check("menu_starts", g.playing and g.menus.screen == "")
	check("spawned", await spawned())
	await ticks(30)
	var there: Vector3 = g.car.global_position
	check("beside_the_circuit", Vector2(there.x, there.z).distance_to(ks.ROAD) < 6.0, str(there))
	# the sat nav and the maps
	await ticks(20)
	var place := []
	for p in g.nav.places:
		if p[0] == ks.NAV_NAME: place = p
	check("sat_nav_place", not place.is_empty() and place[2] == ks.BOX)
	var r: Dictionary = g.nav.route(Vector2(-1000, 5000), Vector2(1, 0), ks.BOX)
	check("sat_nav_route", not r.is_empty() and (r.pts[-1] as Vector2).distance_to(ks.BOX) < 12.0, "ends %.1f m away" % (r.pts[-1].distance_to(ks.BOX) if not r.is_empty() else -1.0))
	check("map_marker", ks.get_map_marker().pos == ks.BOX)
	g.toggle_big_map()
	await process_frame
	g.toggle_big_map()
	# the box opens the desk; arriving from the menu too
	var o: bool = await opened(400)
	check("desk_opens_on_arrival", o, ks._words.text)
	check("stand", ks._stand != null and absf((ks._stand.get_node("Box") as Node3D).position.y - (g.car.global_position.y)) < 0.8)
	check("car_held", g.car.auto_input and g.phone.hold)
	await key(KEY_ESCAPE)
	check("esc_shuts_it", not ks.is_open and not g.car.auto_input and not g.phone.hold and not paused and ce.driving())
	await ticks(150)
	check("not_again_at_once", not ks.is_open)
	await again()
	var oo: bool = await opened(400)
	check("opens_again", oo, "words '%s' why '%s' at %s v %.2f armed %s hold %.1f fwd %s" % [ks._words.text, ks.why_not(), g.car.global_position, g.car.linear_velocity.length(), ks._armed, ks._hold, g.car.fwd()])
	await pad(JOY_BUTTON_B)
	await ticks(10)
	check("pad_b_shuts_it", not ks.is_open and ce.state == ce.DRIVE, "state %d" % ce.state)
	to_box(Vector2(0.707, 0.707))
	await ticks(200)
	check("not_across_the_road", not ks.is_open)
	# the pad alone: to Start and off
	await again()
	await opened(400)
	if not ks.is_open:
		_end()
		return
	ks.desk._start.grab_focus()
	await pad(JOY_BUTTON_DPAD_UP)
	var f1 := root.gui_get_focus_owner()
	check("pad_moves", f1 != null and f1 != ks.desk._start and f1 is Button, (f1 as Button).text if f1 is Button else "-")
	ks.desk.button("Hard").grab_focus()
	await pad(JOY_BUTTON_A)
	ks.desk.button("3").grab_focus()
	await pad(JOY_BUTTON_A)
	check("pad_chooses", ks.desk.level == 2 and ks.desk.laps == 3 and ks.desk.button("Hard").marked and not ks.desk.button("Medium").marked)
	check("radio_and_phone_quiet", not g.phone.is_open)
	# with a job on, with the police after him
	var was_active: Dictionary = g.missions.active
	g.missions.active = {"id": "test", "steps": []}
	g.missions.set_process(false)
	ks.desk._show()
	check("job_shuts_start", ks.desk._start.disabled and ks.desk._msg.text != "", ks.desk._msg.text)
	check("job_refused", ks.start(1, 3) != "" and not ks.on() and no_karts())
	g.missions.active = was_active
	g.missions.set_process(true)
	g._police_on(false)
	g.wanted.set_level(1)
	check("police_refused", ks.start(1, 3) != "" and not ks.on())
	g.wanted.clear()
	ks.desk._show()
	check("free_again", not ks.desk._start.disabled)
	# a car of his left on the circuit, another one in the street behind the tyres
	var on_lap: Vector3 = ks.track.at(400.0)
	var shell: StaticBody3D = ce._make_shell("golf", Color.RED, Transform3D(Basis(), on_lap))
	var other: StaticBody3D = ce._make_shell("golf", Color.BLUE, Transform3D(Basis(), Vector3(-1890.0, 118.0, 5050.0)))
	check("way_in_open_before", not gate_shut())
	var before: Transform3D = g.car.global_transform
	var mode: int = g.cam_mode
	var money: int = g.missions.money()
	var save0 := JSON.stringify(g.missions.save)
	ks.desk._start.grab_focus()
	var us := Time.get_ticks_usec()
	await pad(JOY_BUTTON_A)
	check("pad_starts", ks.on() and not ks.is_open, "%d ms" % ((Time.get_ticks_usec() - us) / 1000))
	if not ks.on():
		_end()
		return
	var s = ks.session
	var k = s.karts[0]
	check("race_as_chosen", s.level == 2 and s.race.laps == 3 and s.karts.size() == 8 and s.race.state == "lights", s.race.state)
	check("seated", ce.driving() and ce.vehicle == k and s.driving())
	await ticks(5)
	check("way_in_shut", gate_shut())
	check("circuit_clear", not shell.visible and shell.collision_layer == 0 and other.visible and other.collision_layer != 0)
	check("car_waits_empty", not g.car.driver_present and before.origin.distance_to(g.car.global_position) < 0.3)
	var d: Dictionary = SaveGame.capture(g)
	check("save_in_mid_race", Vector2(d.place.x, d.place.z).distance_to(Vector2(before.origin.x, before.origin.z)) < 0.5 and not d.on_foot and d.car.style == g.car.style)
	# the whole race, driven by the computer
	s.autopilot = true
	var low := 1e9
	var off := 0
	var n := 0
	while s.race.state != "over" and n < 120 * 420:
		await physics_frame
		n += 1
		if n % 30 == 0:
			for q in s.karts:
				low = minf(low, q.global_position.y - s.circuit.on_ground(q.global_position).y)
	check("race_run", s.race.state == "over", "%.0f s, put back %d times" % [n / float(Engine.physics_ticks_per_second), s.resets])
	for q in s.rows(): print("   ", q)
	check("all_home", s.rows().all(func(q: Array) -> bool: return q[2] != "not home"))
	check("none_through_the_ground", low > -0.1, "%.2f m" % low)
	check("result_shown", s.hud._table.visible)
	s.autopilot = false
	await pad(JOY_BUTTON_LEFT_SHOULDER)
	check("again_by_pad", s.race.state == "lights" and ks.on())
	await ticks(60)
	g.cam_mode = 1
	await pad(JOY_BUTTON_DPAD_DOWN)
	await ticks(10)
	check("left_by_pad", not ks.on() and no_karts())
	check("back_in_the_car", ce.driving() and ce.vehicle == g.car and g.car.driver_present and not g.car.auto_input)
	await ticks(60)
	check("car_as_it_was", before.origin.distance_to(g.car.global_position) < 0.3 and before.basis.z.dot(g.car.global_transform.basis.z) > 0.999, "%.2f m" % before.origin.distance_to(g.car.global_position))
	check("camera_and_phone_back", g.cam_mode == mode and not g.phone.hold)
	check("cars_back", shell.visible and shell.collision_layer != 0)
	check("way_in_open", not gate_shut())
	check("money_and_story_untouched", g.missions.money() == money and JSON.stringify(g.missions.save) == save0)
	check("no_wanted_level", g.wanted.level == 0)
	Input.action_press(&"accelerate")
	await ticks(90)
	Input.action_release(&"accelerate")
	check("car_drives", g.car.linear_velocity.length() > 2.0, "%.1f m/s" % g.car.linear_velocity.length())
	# the get-out key in mid-race; his own car on the circuit
	g.car.place(ks.track.at(200.0) + Vector3.UP * 0.4, ks.track.along(200.0))
	await ticks(60)
	check("starts_from_the_track", ks.start(0, 3) == "" and not ks.on_circuit(ks.track, g.car.global_position), str(g.car.global_position))
	await ticks(120 * 12)
	check("racing", ks.session.race.state == "race")
	await tap(&"enter_car")
	await ticks(5)
	check("get_out_key_leaves", not ks.on() and ce.driving() and ce.vehicle == g.car)
	# a job that comes up in mid-race calls it off
	await ticks(30)
	ks.start(1, 5)
	await ticks(30)
	g.missions.set_process(false)
	g.missions.active = {"id": "test", "steps": []}
	await ticks(30)
	check("job_calls_it_off", not ks.on() and ce.vehicle == g.car)
	g.missions.active = {}
	g.missions.set_process(true)
	# on foot at the sign
	await again()
	await ticks(20)
	ks.desk.close()
	await tap(&"enter_car")
	for i in 600:
		await physics_frame
		if ce.state == ce.FOOT: break
	await ticks(30)
	check("beside_the_car_no_prompt", ce.state == ce.FOOT and g.interact.focus_id != ks._prompt, "%.1f m from the sign" % Vector2(g.player.global_position.x, g.player.global_position.z).distance_to(ks.SIGN))
	var use: Vector3 = (ks._stand.get_node("Sign/Use") as Node3D).global_position
	var spot := Vector3(use.x, 0, use.z) + Vector3(-0.5, 0, -0.5)
	spot.y = ks._ground(Vector2(spot.x, spot.z), 0.0) + 0.1
	g.player.place(spot, 1.0)
	await ticks(60)
	check("sign_prompt", g.interact.focus_id == ks._prompt and g.interact.panel.visible, g.interact.label.text)
	var stood: Vector3 = g.player.global_position
	await pad(JOY_BUTTON_X)
	check("sign_opens_desk", ks.is_open and not g.player.control_enabled)
	ks.desk.button("Start race").grab_focus()
	await key(KEY_ENTER)
	check("starts_on_foot", ks.on() and ce.driving())
	await ticks(120)
	await key(KEY_BACKSPACE)
	await ticks(30)
	check("back_on_foot", not ks.on() and ce.state == ce.FOOT and g.player.global_position.distance_to(stood) < 0.6 and g.player.control_enabled and g.player.figure.visible, "%.2f m" % g.player.global_position.distance_to(stood))
	check("his_car_is_the_vehicle", ce.vehicle == g.car)
	# the menu in mid-race, then a new game elsewhere and a save as ever
	ks.start(1, 5)
	await ticks(120 * 9)
	g._pause()
	await process_frame
	g._quit_to_menu()
	await ticks(20)
	check("menu_in_mid_race", not ks.on() and no_karts() and ce.vehicle == g.car and not g.playing and not g.phone.hold and g.get_node_or_null("KartSession") == null)
	check("can_save", SaveGame.can_save(g) and SaveGame.save_data(d))
	g._continue_game()
	check("continue_after", await spawned())
	await ticks(60)
	check("continued_at_the_car", Vector2(g.car.global_position.x, g.car.global_position.z).distance_to(Vector2(before.origin.x, before.origin.z)) < 15.0 and ce.driving() and ce.vehicle == g.car, str(g.car.global_position))
	# a game begun elsewhere in mid-race (a teleport)
	ks.desk.close()
	ks.start(1, 5)
	await ticks(30)
	check("on_before_teleport", ks.on())
	g._start_at(ks.ROAD + Vector2(0, -300), "Elsewhere")
	check("teleport_ends_it", not ks.on() and no_karts())
	await spawned()
	check("car_after_teleport", ce.driving() and ce.vehicle == g.car)
	_end()


func _end() -> void:
	print("TEST kart_visit %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)
