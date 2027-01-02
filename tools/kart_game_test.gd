extends SceneTree
## Duckmore Park inside the running game (2.8.0): the developer start, seated, driving with the game's own keys, camera, HUD,
## engine sound, getting out and in, back on the track, a race start, a save, leaving for the menu; and that no kart is
## there without the argument. Starts the whole game and really spawns.
##   godot --headless --path . --fixed-fps 60 --script res://tools/kart_game_test.gd      (own APPDATA)
const Times = preload("res://scripts/karts/kart_times.gd")
const SaveGame = preload("res://scripts/savegame.gd")
var bad := 0
var g


func _initialize() -> void: _run.call_deferred()


## No kart is left to get into. (The aircraft of Rochester Airport, near by, are in game.boats too.)
func no_karts() -> bool:
	return g.boats.all(func(b: Variant) -> bool: return is_instance_valid(b) and b.get("IS_AIRCRAFT") != null)


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST kartgame_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func ticks(n: int) -> void:
	for i in n: await physics_frame


## One press of an action as an event and as a state, inside this program only.
func tap(a: StringName, n := 3) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = true
	Input.parse_input_event(e)
	await ticks(n)
	e = InputEventAction.new()
	e.action = a
	e.pressed = false
	Input.parse_input_event(e)
	await ticks(2)


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	SaveGame.path = "user://kart_game_test_save.json"
	Times.use("user://kart_times_game.json")
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	check("not_without_the_argument", g.karts != null and not g.karts.on() and g.boats.is_empty())
	g.autotest = true
	var ev = g.karts
	ev._dev = 1
	var t0 := Time.get_ticks_msec()
	while not ev.on() and Time.get_ticks_msec() - t0 < 300000: await process_frame
	await ticks(60)
	check("there", ev.session != null, "%d s" % ((Time.get_ticks_msec() - t0) / 1000))
	if ev.session == null:
		quit(1)
		return
	var s = ev.session
	var k = s.karts[0]
	var ce = g.car_entry
	check("seated", ce.driving() and ce.vehicle == k and k.driver_present and s.driving())
	var far := 0.0
	for i in range(0, s.track.count(), 10): far = maxf(far, absf(s.circuit.on_ground(s.track.pos[i]).y - s.track.pos[i].y))
	check("on_the_real_tarmac", far < 0.05, "at most %.3f m off" % far)
	check("hud", s.hud.visible)
	check("driver_pose", g.player.figure.pose_over.is_valid())
	check("camera", g.cam.global_position.distance_to(k.global_position) < 6.0, "%.1f m" % g.cam.global_position.distance_to(k.global_position))
	var va = g.audio.vehicle_audio if g.audio != null else null
	check("sound", va != null and va.vehicle == k and not va.is_boat, "engine profile %s" % (str(va.engine.profile.get("name", "?")) if va != null else "-"))
	# the game's own keys
	var from: Vector3 = k.global_position
	Input.action_press(&"accelerate")
	await ticks(240)
	var v: float = k.linear_velocity.length()
	check("keys_drive", v > 6.0, "%.0f km/h after 2 s" % (v * 3.6))
	check("rpm", k.rpm > 1700.0, "%.0f" % k.rpm)
	Input.action_release(&"accelerate")
	Input.action_press(&"brake")
	while k.linear_velocity.length() > 0.5 and k.linear_velocity.dot(k.fwd()) > 0.0: await physics_frame
	Input.action_release(&"brake")
	check("keys_brake", from.distance_to(k.global_position) < 40.0)
	# out and in
	await tap(&"enter_car")
	for i in 600:
		await physics_frame
		if ce.state == ce.FOOT: break
	await ticks(30)
	var y: float = g.player.global_position.y
	check("gets_out", ce.state == ce.FOOT and y > g.water_level + 1.0, "stands at %.2f m, %.1f m from the kart" % [y, g.player.global_position.distance_to(k.global_position)])
	check("hud_gone", not s.hud.visible and not g.player.figure.pose_over.is_valid())
	await ticks(120)
	check("kart_waits", k.linear_velocity.length() < 0.05)
	await tap(&"enter_car")
	for i in 600:
		await physics_frame
		if ce.state == ce.DRIVE: break
	await ticks(30)
	check("gets_in", ce.driving() and ce.vehicle == k and s.hud.visible)
	# back on the track
	s.karts[0].place(s.track.at(120.0, 9.0) + Vector3.UP * 0.3, Vector3.RIGHT)
	await ticks(30)
	await tap(&"reset_car")
	await ticks(20)
	var w: Dictionary = s.track.find(k.global_position)
	check("put_back", absf(w.off) < 1.0 and k.fwd().dot(s.track.along(w.s)) > 0.99)
	# a race
	await tap(&"mission_start")
	check("race_key", s.race.state == "lights" and s.race.karts.size() == 8, s.race.state)
	check("no_job_started", g.missions == null or (g.missions.active as Dictionary).is_empty())
	Input.action_press(&"accelerate")
	await ticks(180)
	Input.action_release(&"accelerate")
	check("false_start", s.race.karts[0].jumped)
	for i in 120 * 12:
		await physics_frame
	var away := 0
	for i in range(1, 8): away += int(s.karts[i].linear_velocity.length() > 4.0)
	check("others_drive", s.race.state == "race" and away >= 6, "%d of 7" % away)
	await tap(&"mission_abandon")
	check("practice_key", s.race.state == "practice")
	# saves
	Times.put(s.track.id, 0, 59.0)
	var d: Dictionary = SaveGame.capture(g)
	check("save", d.karts.has(s.track.id))
	check("save_place_is_the_car", Vector2(d.place.x, d.place.z).distance_to(Vector2(g.car.global_position.x, g.car.global_position.z)) < 1.0 and not d.on_foot, str(d.place))
	# out to the menu
	g._show_menu()
	await ticks(30)
	check("gone_with_the_menu", not ev.on() and no_karts() and ce.vehicle == g.car)
	print("TEST kart_game %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)
