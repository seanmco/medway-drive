extends SceneTree
## Two faults of the go-karts in the running game (2.9.0): the sat nav's banner stayed on the screen during a race, and the
## player's parked car wrote engine errors about numbers that are not finite.
##   godot --headless --path . --fixed-fps 60 --script res://tools/kart_screen_test.gd      (own APPDATA)
const Times = preload("res://scripts/karts/kart_times.gd")
const SaveGame = preload("res://scripts/savegame.gd")
var bad := 0
var g
var ks
var seen := Count.new()


class Count extends Logger:
	var n := 0
	func _log_error(_f: String, _file: String, _line: int, code: String, why: String, _ed: bool, _type: int, _bt: Array[ScriptBacktrace]) -> void:
		if (code + why).contains("finite"): n += 1


func _initialize() -> void: _run.call_deferred()


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST kartscreen_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func ticks(n: int) -> void:
	for i in n: await physics_frame


## One press of an action, inside this program only.
func tap(a: StringName) -> void:
	for on in [true, false]:
		var e := InputEventAction.new()
		e.action = a
		e.pressed = on
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await ticks(3)


func banner() -> bool:
	return g.nav_box.is_visible_in_tree() and g.nav_box.modulate.a > 0.01


## Counts what was written since the last call.
func clean(what: String) -> void:
	check("no_errors_" + what, seen.n == 0, "%d" % seen.n)
	seen.n = 0


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	OS.add_logger(seen)
	SaveGame.path = "user://kart_screen_save.json"
	Times.use("user://kart_times_screen.json")
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	g.autotest = true
	ks = g.karts
	while not g.nav.ready: await process_frame
	g.menus.open_start()
	g.menus.show_screen("car")
	g.menus._car_done()
	g.menus._parts["done"].grab_focus()
	await process_frame
	ks.begin_here()
	var t0 := Time.get_ticks_msec()
	while (not g.playing or g.waiting_spawn) and Time.get_ticks_msec() - t0 < 300000: await process_frame
	await ticks(200)
	ks.desk.close()
	await ticks(120)
	g.set_destination(Vector2(-1000, 5000), "Somewhere")
	await ticks(20)
	check("banner_before", banner())
	clean("before")
	for round_ in 2:
		var why: String = ks.start(0, 3)
		check("started", why == "", why)
		await ticks(20)
		check("no_banner_in_the_race", not banner())
		clean("at_the_start")
		await ticks(400)
		check("car_held", ks._car_held and g.car.freeze)
		clean("with_the_car_held")
		var at: Vector3 = g.car.global_position
		await ticks(1200)
		check("car_stays", at.distance_to(g.car.global_position) < 0.02, "%.3f m" % at.distance_to(g.car.global_position))
		# as a player ends it: with the give-up key, then with the get-out key
		await tap(&"mission_abandon" if round_ == 0 else &"enter_car")
		await ticks(120)
		check("left", not ks.on())
		check("banner_back", banner())
		clean("after_leaving")
		check("car_is_free", not g.car.freeze and g.car.global_transform.is_finite())
	print("TEST kart_screen %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)