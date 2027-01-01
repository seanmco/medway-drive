extends SceneTree
## Fuel (2.9.0, scripts/fuel.gd) in the whole running game: the sums, running down, the warnings, running dry, filling with the
## real key and the real gamepad button, no money, the can and the help, all 44 stations, jobs, saves old and new, cars left
## and found, the lock-up, the setting, the sat nav, what it costs. Needs an APPDATA of its own.
##   godot --headless --path . --fixed-fps 60 --script res://tools/fuel_test.gd
##   ... -- --drive     only: real drives by the sat nav, and how many minutes a tank lasts at that rate
##   ... -- --break     fuel.gd is stopped first: to see that the checks can fail
## (That a car can be driven in to a pump and out again at each of the 44: tools/fuel_stations_test.gd, which asks fuel.gd too.)

const SaveGame = preload("res://scripts/savegame.gd")
const Settings = preload("res://scripts/settings.gd")
const Fuel = preload("res://scripts/fuel.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")
const Spec = preload("res://scripts/vehicle_spec.gd")
const PLACE := "chatham_centre"

var g
var f
var car
var bad := 0
var n := 0
var broken := false


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, good: bool, more := "") -> void:
	n += 1
	if not good: bad += 1
	print("  ", "PASS  " if good else "FAIL  ", what, ("" if more == "" else "   (%s)" % more))


func ticks(k: int) -> void:
	for i in k: await physics_frame


func key(down: bool, pad := false) -> void:
	var e: InputEvent
	if pad:
		e = InputEventJoypadButton.new()
		e.button_index = JOY_BUTTON_B
	else:
		e = InputEventKey.new()
		e.physical_keycode = KEY_E
		e.keycode = KEY_E
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()


func hold(secs: float, pad := false) -> void:
	key(true, pad)
	await ticks(int(secs * 120.0))
	key(false, pad)
	await ticks(6)


func money(v: int) -> void:
	g.missions._set_money(v)
	f._credit = 0.0


## The car at rest at the pump of station id (or where the list says it stands), the player at the wheel.
func at_pump(e: Dictionary) -> void:
	var st: Array = e.drive.stand
	car.place(Vector3(st[0], e.y + 0.7, st[1]), Vector3(st[2], 0, st[3]))
	g.car_entry.start_in_car()
	car.auto_input = true
	car.throttle_in = 0.0
	car.brake_in = 1.0
	car.brake_hold = true
	await ticks(150)


func away() -> void:
	g.snap_car_to_road(Vector2(car.global_position.x, car.global_position.z) + Vector2(70, 40), 4)
	g.car_entry.start_in_car()
	car.auto_input = true
	car.throttle_in = 0.0
	car.brake_in = 1.0
	car.brake_hold = true
	await ticks(150)


func go(push: float) -> void:
	car.brake_in = 0.0
	car.brake_hold = false
	car.handbrake = false
	car.throttle_in = push


func stand() -> void:
	car.throttle_in = 0.0
	car.brake_in = 1.0
	car.brake_hold = true
	for i in 1200:
		await physics_frame
		if car.linear_velocity.length() < 0.1: break
	await ticks(20)


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	SaveGame.path = "user://fuel_test_save.json"
	Settings.slot_prefix = "user://fuel_test_slot"
	broken = "--break" in OS.get_cmdline_user_args()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	g.autotest = true
	g.load_r = 1000.0
	g.unload_r = 1500.0
	g.traffic.max_cars = 0
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.menu.visible = false
	g.hud.visible = true
	g.playing = true
	f = g.fuel
	car = g.car
	if broken: f.set_physics_process(false)
	while not g.nav.ready: await process_frame
	if "--drive" in OS.get_cmdline_user_args():
		await _drives()
	else:
		_sums()
		var e: Dictionary = FuelStations.sites().filter(func(s): return s.id == PLACE)[0]
		await g._spawn_at(Vector2(e.drive["in"][0], e.drive["in"][1]))
		await g._await_models()
		await _fills(e)
		await _runs_down()
		await _dry()
		await _no_money(e)
		await _mended(e)
		await _found(e)
		_all_44()
		await _setting(e)
		await _jobs()
		await _saves()
		_way()
		await _cost()
	print("TEST fuel %s: %d checks, %d failed" % ["PASS" if bad == 0 else "FAIL", n, bad])
	SaveGame.delete_save()
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)


func _sums() -> void:
	print("== the table ==")
	var missing := []
	var out := []
	var words := ""
	for s: String in CarModel.STYLES:
		if CarModel.STYLES[s].get("traffic_only", false): continue
		if not Fuel.cars.has(s): missing.append(s)
		# town driving: 12 m/s on average, the pedal half the time
		var m := Fuel.tank(s) / Fuel.use(s, 12.0, 0.5) / 60.0
		words += "%s %.0f  " % [s, m]
		if m < 20.0 or m > 30.0: out.append(s)
	check("every car the player can have is in the table", missing.is_empty(), str(missing))
	check("20 to 30 minutes of ordinary driving", out.is_empty(), words)
	check("ticking over for hours", Fuel.tank("golf") / Fuel.use("golf", 0.0, 0.0) > 3.0 * 3600.0)
	check("more speed, more foot and more engine all burn more", Fuel.use("golf", 20, 0.5) > Fuel.use("golf", 10, 0.5) and Fuel.use("golf", 10, 1.0) > Fuel.use("golf", 10, 0.2) and Fuel.use("wedge", 10, 0.5) > Fuel.use("city", 10, 0.5) * 1.8)
	var low := 1.0
	var high := 0.0
	for i in 2000:
		var v := Fuel.found(Vector3(i * 7.3, 0, i * -3.1))
		low = minf(low, v)
		high = maxf(high, v)
	check("found cars: from a third to nearly full", low >= 0.34 and low < 0.4 and high > 0.9 and high < 1.0, "%.2f to %.2f" % [low, high])


func _fills(e: Dictionary) -> void:
	print("== at a pump of %s ==" % e.name)
	car.set_style("golf")
	await at_pump(e)
	car.fuel = 0.5
	money(500)
	await ticks(30)
	check("the prompt says what it is and what the sign says", f.panel.visible and f.label.text.contains("%.1fp" % e.price.unleaded) and f.label.text.contains("Hold E"), f.label.text)
	key(true)
	await ticks(150)
	check("litres and pounds count up", f.filling and f.litres > 1.0 and f.label.text.contains("litres") and f.label.text.contains("£"), f.label.text)
	key(false)
	await ticks(10)
	var l1: float = f.litres
	var m1: int = g.missions.money()
	check("it stops when the key is let go", not f.filling and l1 > 3.0 and l1 < 5.0, "%.2f litres" % l1)
	check("still at the wheel", g.car_entry.state == g.car_entry.DRIVE)
	check("the tank has what was paid for", absf(car.fuel - 0.5 - l1 / 50.0) < 0.002, "%.3f" % car.fuel)
	check("at the sign's price, in whole pounds", absf(f.pence - l1 * float(e.price.unleaded)) < 1.0 and 500 - m1 == ceili(f.pence / 100.0 - 0.001), "%d pounds for %.0fp" % [500 - m1, f.pence])
	await hold(9.0)
	check("it stops when full", car.fuel > 0.998 and not f.filling, "%.3f" % car.fuel)
	var spent: int = 500 - g.missions.money()
	check("half a tank was paid for once", absf(spent - 25.0 * float(e.price.unleaded) / 100.0) < 1.6, "£%d for 25 litres" % spent)
	car.fuel = 0.3
	await ticks(20)
	await hold(1.5, true)
	check("the gamepad's button fills too", car.fuel > 0.35 and g.car_entry.state == g.car_entry.DRIVE, "%.3f" % car.fuel)
	car.fuel = 0.3
	money(4)
	await ticks(20)
	await hold(4.0)
	check("it stops when the money is gone", g.missions.money() == 0 and absf((car.fuel - 0.3) * 50.0 - 400.0 / float(e.price.unleaded)) < 0.05, "£%d left, %.2f litres for £4" % [g.missions.money(), (car.fuel - 0.3) * 50.0])
	car.fuel = 0.3
	money(500)
	await ticks(20)
	key(true)
	await ticks(90)
	var was: float = car.fuel
	go(1.0)
	await ticks(90)
	var then: float = car.fuel
	await ticks(60)
	check("it stops when the car moves", was > 0.31 and not f.filling and car.fuel <= then, "%.3f, %.3f, %.3f" % [was, then, car.fuel])
	key(false)
	await at_pump(e)
	await hold(0.08)
	await ticks(20)
	check("a tap still gets out", g.car_entry.state != g.car_entry.DRIVE)
	await ticks(700)
	check("... and the player stands beside the car", g.car_entry.state == g.car_entry.FOOT)
	car.fuel = 0.5
	await ticks(20)
	await hold(1.5)
	check("on foot beside the car the key fills as well", car.fuel > 0.55 and g.car_entry.state == g.car_entry.FOOT, "%.3f" % car.fuel)
	await hold(0.08)
	await ticks(900)
	check("and a tap gets in", g.car_entry.state == g.car_entry.DRIVE, str(g.car_entry.state))
	# another fuel
	car.set_style("van")
	await at_pump(e)
	car.fuel = 0.5
	await ticks(20)
	check("a diesel gets diesel at diesel's price", f.label.text.contains("diesel") and f.label.text.contains("%.1fp" % e.price.diesel), f.label.text)
	var had: Array = Fuel.cars["city"]
	Fuel.cars["city"] = ["electric", 36.0, 1.2]
	car.set_style("city")
	await at_pump(e)
	car.fuel = 0.5
	await ticks(20)
	check("an electric car charges", f.label.text.contains("Charge") and f.label.text.contains("kWh"), f.label.text)
	await hold(2.0)
	check("... and has more in it", car.fuel > 0.6, "%.3f" % car.fuel)
	check("... and a battery lasts as long as a tank", 36.0 / Fuel.use("city", 12.0, 0.5) / 60.0 > 20.0 and 36.0 / Fuel.use("city", 12.0, 0.5) / 60.0 < 30.0)
	Fuel.cars["city"] = had
	car.set_style("golf")
	f._style = ""


## A long straight piece of main road, loaded, for driving on without a hand on the wheel.
var road := []

func open_road() -> void:
	if road.is_empty():
		var best := INF
		var here := Vector2(car.global_position.x, car.global_position.z)
		for i in g.nav.e_a.size():
			if g.nav.e_cls[i] > 1 or g.nav.e_dir[i] != 1 or g.nav.e_len[i] < 350.0: continue
			var a: Vector2 = g.nav.nodes[g.nav.e_a[i]]
			var b: Vector2 = g.nav.nodes[g.nav.e_b[i]]
			if a.distance_to(b) < g.nav.e_len[i] * 0.998 or a.distance_to(here) > best: continue
			best = a.distance_to(here)
			road = [a, b]
		await g._spawn_at(road[0].lerp(road[1], 0.1))
		await g._await_models()
	var p: Vector2 = road[0].lerp(road[1], 0.1)
	g.snap_car_to_road(p, 2)
	var d: Vector2 = (road[1] - road[0]).normalized()
	car.place(car.global_position, Vector3(d.x, 0, d.y))
	g.car_entry.start_in_car()
	car.auto_input = true
	car.freeze = false
	car.steer_in = 0.0
	car.throttle_in = 0.0
	car.brake_in = 1.0
	car.brake_hold = true
	await ticks(150)


func _runs_down() -> void:
	print("== running down ==")
	await open_road()
	car.fuel = 0.8
	await ticks(240)
	var idle: float = 0.8 - car.fuel
	go(1.0)
	await ticks(240)
	var drove: float = 0.8 - idle - car.fuel
	check("driving takes fuel", drove > 0.0005, "%.5f of the tank in 2 s" % drove)
	check("standing takes very little", idle > 0.0 and idle < drove * 0.2, "%.6f" % idle)
	await stand()
	check("the gauge shows on the screen", f.gauge.is_visible_in_tree())
	g.msg_lbl.text = ""
	car.fuel = 0.24
	await ticks(30)
	var low: String = g.msg_lbl.text
	g.msg_lbl.text = ""
	car.fuel = 0.07
	await ticks(30)
	check("a word at a quarter", low.contains("low"), low)
	check("a stronger one when nearly empty", g.msg_lbl.text.contains("Almost empty"), g.msg_lbl.text)
	g.msg_lbl.text = ""
	await ticks(60)
	check("each once", g.msg_lbl.text == "", g.msg_lbl.text)
	g.car_entry.start_on_foot(car.global_position + car.global_basis.x * -2.4)
	var was: float = car.fuel
	await ticks(240)
	check("nothing burns while the player is out of it", car.fuel == was)
	check("and the gauge is gone", not f.gauge.visible)
	g.car_entry.start_in_car()
	check("other vehicles have no tank", _no_tank())


func _no_tank() -> bool:
	for p in ["res://scripts/traffic_car.gd", "res://scripts/boat.gd", "res://scripts/police.gd", "res://scripts/karts/kart.gd"]:
		for v: Dictionary in (load(p) as GDScript).get_script_property_list():
			if String(v.name) in ["fuel", "engine_dead"]: return false
	return true


func _dry() -> void:
	print("== running dry ==")
	await open_road()
	car.fuel = 0.015
	go(1.0)
	var cuts := 0
	var cut := false
	for i in 600:
		await physics_frame
		if car.engine_cut and not cut: cuts += 1
		cut = car.engine_cut
	check("it coughs first", cuts >= 1, "%d times in 5 s" % cuts)
	await open_road()
	car.fuel = 0.03
	go(1.0)
	for i in 900:
		await physics_frame
		if car.linear_velocity.length() > 11.0: break
	car.fuel = 0.00001
	await ticks(20)
	var v: float = car.linear_velocity.length()
	var from: Vector3 = car.global_position
	check("then the engine is dead", car.engine_dead and car.fuel == 0.0)
	check("and says so", g.msg_lbl.text.contains("Out of fuel"), g.msg_lbl.text)
	car.steer_in = 0.25
	var dir: Vector3 = car.fwd()
	await ticks(120)
	var v2: float = car.linear_velocity.length()
	var turned: float = rad_to_deg(dir.angle_to(car.fwd()))
	check("it rolls on, slower, with the foot down", v2 < v and v2 > v * 0.5 and car.global_position.distance_to(from) > 5.0, "%.1f to %.1f m/s in %.0f m" % [v, v2, car.global_position.distance_to(from)])
	check("the steering works", turned > 3.0, "%.0f degrees" % turned)
	car.steer_in = 0.0
	car.throttle_in = 0.0
	car.brake_in = 1.0
	await ticks(120)
	check("the brakes work", car.linear_velocity.length() < v2 - 4.0 or car.linear_velocity.length() < 0.5, "%.1f m/s a second later" % car.linear_velocity.length())
	await stand()
	go(1.0)
	await ticks(120)
	check("no driving off", car.linear_velocity.length() < 1.0)
	go(0.0)
	car.brake_in = 1.0
	await ticks(200)
	check("no backing off either", car.linear_velocity.length() < 1.0)
	await stand()
	await hold(0.08)
	await ticks(700)
	check("a tap gets out of the dead car", g.car_entry.state == g.car_entry.FOOT, str(g.car_entry.state))
	g.car_entry.start_in_car()
	car.auto_input = true
	await stand()


func _no_money(e: Dictionary) -> void:
	print("== the ways on ==")
	# far from a station, with money
	await away()
	money(100)
	car.fuel = 0.0
	f.has_can = false
	await ticks(30)
	check("help is offered at a price", f.offer == "help" and f.label.text.contains("£15"), f.label.text)
	await hold(1.0)
	check("half a hold brings nothing", car.fuel == 0.0 and g.missions.money() == 100)
	await hold(2.6)
	check("help brings fuel for £15", car.fuel > 0.08 and g.missions.money() == 85 and not car.engine_dead, "%.3f, £%d" % [car.fuel, g.missions.money()])
	go(1.0)
	await ticks(120)
	check("and the car drives again", car.linear_velocity.length() > 2.0)
	await stand()
	money(3)
	car.fuel = 0.0
	await ticks(30)
	check("without the money it is free", f.offer == "help" and f.label.text.contains("free"), f.label.text)
	await hold(2.6)
	check("... really", car.fuel > 0.08 and g.missions.money() == 3)
	# enough from everywhere on the roads
	var was: Vector3 = car.global_position
	var far := 0.0
	var worst := INF
	car.freeze = true
	for i in range(0, g.nav.nodes.size(), 40):
		if g.nav.adj[i].is_empty(): continue
		car.global_position = Vector3(g.nav.nodes[i].x, 0.0, g.nav.nodes[i].y)
		var d: float = f.nearest(false).d
		far = maxf(far, d)
		worst = minf(worst, f.help_litres() / (Fuel.use(car.style, 12.0, 0.5) / 12.0) / maxf(d, 1.0))
	car.global_position = was
	car.freeze = false
	check("the help reaches the nearest station from any road", worst > 1.5, "at worst %.1f times the straight line; the farthest road is %.1f km from a station" % [worst, far / 1000.0])
	# no money at a pump
	await at_pump(e)
	money(0)
	car.fuel = 0.1
	await ticks(30)
	check("no money at a pump: a quarter for nothing", f.offer == "free", f.label.text)
	await hold(4.0)
	check("... and no more than that", car.fuel > 0.25 and car.fuel < 0.26 and g.missions.money() == 0, "%.3f" % car.fuel)
	car.fuel = 0.0
	await ticks(30)
	await hold(4.0)
	check("an empty car at a pump starts again too", car.fuel > 0.24 and not car.engine_dead)
	# the can
	money(100)
	car.fuel = 1.0
	await ticks(30)
	var cost: int = f.can_price()
	check("with a full tank the pump sells a can", f.offer == "can" and f.label.text.contains("£%d" % cost), f.label.text)
	await hold(1.6)
	check("... once", f.has_can and g.missions.money() == 100 - cost, "£%d" % g.missions.money())
	await ticks(30)
	check("and not a second one", f.offer == "")
	await away()
	car.fuel = 0.0
	await ticks(30)
	check("dry: the can comes before the help", f.offer == "pour", f.label.text)
	await hold(2.6)
	check("five litres go in and the can is used", absf(car.fuel - 5.0 / 50.0) < 0.002 and not f.has_can and g.missions.money() == 100 - cost, "%.3f" % car.fuel)


## What the check of 1 January found.
func _mended(e: Dictionary) -> void:
	print("== small things ==")
	var badge: Control = g.phone._badge
	badge.text = "1 new (P)"
	badge.visible = true
	await process_frame
	await process_frame
	check("the phone's badge does not cover the gauge", not f.gauge.get_global_rect().intersects(badge.get_global_rect()), "%s, %s" % [f.gauge.get_global_rect(), badge.get_global_rect()])
	badge.visible = false
	g.phone._refresh()
	await at_pump(e)
	money(500)
	car.fuel = 0.3
	await ticks(20)
	await hold(1.0)
	var had: float = car.fuel
	await hold(1.0)
	check("a quick second press goes on filling", car.fuel > had + 0.02 and g.car_entry.state == g.car_entry.DRIVE, "%.3f, %.3f" % [had, car.fuel])
	await hold(0.3)
	await ticks(20)
	check("a slowish tap still gets out", g.car_entry.state != g.car_entry.DRIVE)
	await ticks(700)
	car.fuel = 0.3
	await ticks(20)
	key(true)
	await ticks(90)
	g.player.global_position += Vector3(12, 0, 0)
	await ticks(10)
	had = car.fuel
	await ticks(90)
	check("walking away stops it", had > 0.31 and car.fuel == had and not f.filling, "%.3f, %.3f" % [had, car.fuel])
	g.player.global_position += Vector3(2500, 0, 0)
	g.player.set_physics_process(false)
	var n1: Dictionary = f.nearest()
	var pp: Vector3 = g.player.global_position
	check("on foot the map looks from the player", not n1.is_empty() and n1.site.id != e.id and Vector2(pp.x - n1.site.x, pp.z - n1.site.z).length() < 4000.0, str(n1.get("d")))
	g.player.set_physics_process(true)
	key(false)
	await at_pump(e)
	car.fuel = 0.3
	await ticks(20)
	key(true)
	await ticks(90)
	car.wrecked = true
	await ticks(10)
	had = car.fuel
	await ticks(60)
	check("a wreck takes no more", had > 0.31 and car.fuel == had, "%.3f, %.3f" % [had, car.fuel])
	car.wrecked = false
	key(false)
	await ticks(20)
	# a trial begun with next to nothing in the tank
	await away()
	car.fuel = 0.012
	g.time_trials.state = "running"
	f._burn(1.0 / 120.0)
	g.time_trials.state = "idle"
	check("a trial runs on the reserve, without coughing", is_equal_approx(car.fuel, Fuel.FLOOR), "%.3f" % car.fuel)
	# dry on a slope, no foot on anything
	car.fuel = 0.0
	await ticks(20)
	var up: Vector3 = PhysicsServer3D.area_get_param(g.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR)
	PhysicsServer3D.area_set_param(g.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, up.rotated(Vector3.UP.cross(car.fwd()).normalized(), deg_to_rad(6.0)))
	go(0.0)
	await ticks(240)
	check("dry on a hill it stands, and the help is offered", car.linear_velocity.length() < 0.3 and f.offer in ["help", "pour"], "%.2f m/s, '%s'" % [car.linear_velocity.length(), f.offer])
	await hold(2.6)
	check("... and comes", car.fuel > 0.05, "%.3f" % car.fuel)
	PhysicsServer3D.area_set_param(g.get_world_3d().space, PhysicsServer3D.AREA_PARAM_GRAVITY_VECTOR, up)
	await stand()


func _found(_e: Dictionary) -> void:
	print("== cars left and found, the lock-up ==")
	await away()
	car.fuel = 0.42
	var at: Transform3D = car.global_transform
	var sb: StaticBody3D = g.car_entry._make_shell("suv", Color.WHITE, at.translated(at.basis.x * 5.0))
	g.car_entry._take_over({"kind": "shell", "node": sb, "style": "suv", "paint": Color.WHITE})
	check("a car nobody has driven has a third at least", car.style == "suv" and car.fuel >= 0.35 and car.fuel <= 0.95 and car.fuel != 0.42, "%.2f" % car.fuel)
	car.fuel = 0.9
	var old: StaticBody3D = g.car_entry.shells[-1]
	check("the car left behind keeps its own", absf(float(old.get_meta("fuel", -1.0)) - 0.42) < 0.001)
	g.car_entry._take_over({"kind": "shell", "node": old, "style": "golf", "paint": car.paint})
	check("... and has it when he comes back", car.style == "golf" and absf(car.fuel - 0.42) < 0.001, "%.2f" % car.fuel)
	var mv: Node = g.spawn_mission_vehicle("fuel_test", "van", at.origin + at.basis.x * -5.0, 0.0)
	check("a job's own car has plenty", float(mv.get_meta("fuel", 0.0)) >= 0.75)
	g.garage.owned()
	car.set_meta("lockup_i", 0)
	g.garage.data().owned[0].style = "golf"
	g.garage.data().current = 0
	car.fuel = 0.33
	g.garage.sync_current()
	g.garage.owned().append({"style": "gt", "paint": [], "damage": 0.0, "mods": {}})
	var said: String = g.garage.take_out(1)
	check("a car from an older lock-up is full", said == "" and car.style == "gt" and car.fuel == 1.0, said)
	said = g.garage.take_out(0)
	check("and the one put away has what it had", said == "" and absf(car.fuel - 0.33) < 0.002, "%.2f %s" % [car.fuel, said])


func _all_44() -> void:
	print("== all stations ==")
	var wrong := []
	var c := 0
	var was: Transform3D = car.global_transform
	car.freeze = true
	car.fuel = 0.5
	f._fit()
	for e: Dictionary in FuelStations.sites():
		var st: Array = e.drive.stand
		var d := Vector3(st[2], 0, st[3]).normalized()
		car.global_transform = Transform3D(Basis.looking_at(-d, Vector3.UP), Vector3(st[0], e.y, st[1]))
		f._find_pump()
		if f.site.is_empty() or f.site.id != e.id or f.price != float(e.price.unleaded) or f._what() != "fill": wrong.append(e.id)
		# the same twelve metres off its forecourt: nothing
		car.global_position = Vector3(e.x, e.y, e.z) + Vector3(60, 0, 0)
		f._find_pump()
		if not f.site.is_empty() and f.site.id == e.id: wrong.append(e.id + " too far")
		c += 1
	car.global_transform = was
	car.freeze = false
	check("at the pumps of all 44 the key fills, at that station's price", c == 44 and wrong.is_empty(), str(wrong))


func _setting(e: Dictionary) -> void:
	print("== switched off ==")
	await at_pump(e)
	money(100)
	car.fuel = 0.0
	await ticks(20)
	check("(dead before)", car.engine_dead)
	PlaySettings.put("fuel", false, g)
	await ticks(20)
	check("off: the engine lives, no gauge, no prompt", not car.engine_dead and not f.gauge.visible and not f.panel.visible)
	await away()
	go(1.0)
	await ticks(200)
	check("... it drives, and nothing burns", car.linear_velocity.length() > 4.0 and car.fuel == 0.0)
	PlaySettings.load_all()
	check("... and that is remembered", not PlaySettings.fuel)
	PlaySettings.put("fuel", true, g)
	check("standard is on", PlaySettings.standard("fuel") == true)
	await stand()
	car.fuel = 1.0


func _jobs() -> void:
	print("== jobs ==")
	var m = g.missions
	var story := ""
	var side := ""
	for id in m.order:
		if str(m.catalog[id].get("kind", "")) == "side":
			if side == "" and m.needs_car(m.catalog[id]): side = id
		elif story == "": story = id
	m.autosave = false
	car.fuel = 0.04
	m.start(story, true)
	while g.waiting_spawn: await process_frame
	await ticks(60)
	check("a story mission starts with half a tank at least (%s)" % story, m.state == "running" and car.fuel >= 0.499, "%.3f" % car.fuel)
	g.car_entry.start_in_car()
	car.auto_input = true
	car.freeze = false
	car.fuel = 0.0304
	for i in 3000:
		if g.director.active: g.director.skip()
		await physics_frame
		if i > 60 and not g.director.active and not car.freeze: break
	g.car_entry.start_in_car()
	car.auto_input = true
	car.fuel = 0.0304
	go(1.0)
	var least := 1.0
	var died := false
	for i in 1200:
		await physics_frame
		least = minf(least, car.fuel)
		died = died or car.engine_dead
	check("the tank stops falling on a job and the engine lives", least <= 0.0301 and least >= 0.0299 and not died and m.state == "running", "%.4f, %s %s, driving %s, frozen %s" % [least, m.state, m.fail_reason, g.car_entry.driving(), car.freeze])
	await stand()
	m.fail("test")
	car.fuel = 0.0
	m.retry()
	while g.waiting_spawn: await process_frame
	await ticks(60)
	check("trying again starts with enough too", m.state == "running" and car.fuel >= 0.499, "%.3f" % car.fuel)
	m.abort(false)
	g.car_entry.start_in_car()
	car.auto_input = true
	car.fuel = 0.0
	await ticks(20)
	check("(dead again)", car.engine_dead)
	m.start(side, true)
	while g.waiting_spawn: await process_frame
	await ticks(60)
	check("a side job started with a dead car can be driven (%s)" % side, m.state == "running" and not car.engine_dead, "%.3f" % car.fuel)
	m.abort(false)
	await ticks(10)
	g.time_trials.state = "running"
	check("a time trial counts as a job", f.on_job())
	g.time_trials.state = "idle"
	check("and free driving does not", not f.on_job())


func _saves() -> void:
	print("== saves ==")
	while g.waiting_spawn: await process_frame
	car.fuel = 0.37
	f.has_can = true
	var d: Dictionary = JSON.parse_string(JSON.stringify(SaveGame.capture(g)))
	check("the save has the level and the can", absf(float(d.car.get("fuel", -1.0)) - 0.37) < 0.001 and d.get("fuel_can") == true)
	car.fuel = 1.0
	f.has_can = false
	SaveGame.apply(g, d, false)
	check("and gives them back", absf(car.fuel - 0.37) < 0.001 and f.has_can, "%.3f" % car.fuel)
	# as 2.8.0 wrote it
	var old := {"version": 1, "saved_at": "2026-12-30T10:00:00", "place": {"x": 700.0, "y": 0.0, "z": -80.0, "yaw": 1.0, "name": "Brompton"}, "on_foot": false,
		"car": {"style": "golf", "paint": [0.1, 0.4, 0.2], "damage": 12.0, "mods": {}, "lockup_parts": false}, "hour": 13.0, "money": 321,
		"free_roam": true, "story": {"slot": 2, "mission": 0, "checkpoint": 0, "done": []}, "weapons": {"inv": {}, "current": ""},
		"inventory": {"free": {}, "story": {}}, "trials": {}, "job": {}, "karts": {}, "play_seconds": 5}
	var fh := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	fh.store_string(JSON.stringify(old))
	fh.close()
	g._continue_game()
	while g.waiting_spawn: await process_frame
	for i in 20: await process_frame
	check("a save of 2.8.0 loads with a full tank and no can", car.fuel > 0.99 and not f.has_can and absf(car.damage - 12.0) < 0.5 and g.missions.money() == 321, "%.3f, £%d" % [car.fuel, g.missions.money()])
	var junk := old.duplicate(true)
	junk.car["fuel"] = "x"
	junk["fuel_can"] = 7
	check("rubbish in the file means full", SaveGame.upgrade(junk).car.fuel == 1.0 and SaveGame.upgrade(junk).fuel_can == false)
	junk.car["fuel"] = -4.0
	check("and never below empty", SaveGame.upgrade(junk).car.fuel == 0.0)
	old.car["fuel"] = 0.21
	fh = FileAccess.open(SaveGame.path, FileAccess.WRITE)
	fh.store_string(JSON.stringify(old))
	fh.close()
	g._continue_game()
	while g.waiting_spawn: await process_frame
	for i in 20: await process_frame
	check("Continue keeps the level through the loading", absf(car.fuel - 0.21) < 0.005, "%.3f" % car.fuel)
	await g._start_at(Vector2(700, -80), "x")
	check("a new start has a full tank", car.fuel == 1.0)
	while g.waiting_spawn: await process_frame


func _way() -> void:
	print("== sat nav ==")
	f.guide()
	var near: Dictionary = f.nearest(false)
	check("the way to a station", g.dest != null and g.route_pts.size() > 1 and String(g.dest_name).begins_with("Fuel's Gold"), "%s, %.0f m by road; %.0f m to the nearest in a straight line" % [g.dest_name, g.route_left, near.d])
	var least := INF
	var p := Vector2(car.global_position.x, car.global_position.z)
	var fw: Vector3 = car.fwd()
	for s: Dictionary in FuelStations.sites():
		if p.distance_to(Vector2(s.x, s.z)) > 9000.0: continue
		var r: Dictionary = g.nav.route(p, Vector2(fw.x, fw.z).normalized(), Vector2(s.x, s.z))
		if not r.is_empty(): least = minf(least, r.length)
	check("no other is nearer by road", absf(least - g.route_left) < 30.0, "%.0f m" % least)
	g.set_destination(null, "")
	var b: Array = g.big_map.find_children("*", "Button", true, false).filter(func(x): return String(x.text) == "Nearest fuel station")
	if not b.is_empty(): b[0].pressed.emit()
	check("the map has a button for it", b.size() == 1 and g.dest != null)
	g.set_destination(null, "")


func _cost() -> void:
	print("== what it costs ==")
	while g.jobs > 0 or g.model_jobs > 0: await process_frame      # (the workers' memory is not ours)
	await ticks(60)
	car.fuel = 0.8
	var o0 := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var m0 := OS.get_static_memory_usage()
	var t0 := Time.get_ticks_usec()
	for i in 12000: f._physics_process(1.0 / 120.0)
	var us := (Time.get_ticks_usec() - t0) / 12000.0
	var grew := OS.get_static_memory_usage() - m0
	check("a tick takes a few millionths of a second", us < 15.0, "%.2f us a tick, %.3f ms a second of play" % [us, us * 0.12])
	check("and leaves nothing behind", int(Performance.get_monitor(Performance.OBJECT_COUNT)) == o0 and grew < 20000, "%d bytes" % grew)
	print("M fuel tick %.2f us" % us)


## Sat nav drives of the game's own test driver: what share of the tank they take.
func _drives() -> void:
	for st: String in ["golf", "van", "wedge"]:
		car.set_style(st)
		car.fuel = 1.0
		f._fit()
		var t0 := Engine.get_physics_frames()
		var metres := 0.0
		for w: Array in [[Vector2(-1700, 300), Vector2(-280, 600)], [Vector2(700, -80), Vector2(2138, 693)]]:
			var done := [false]
			var run := func() -> void:
				await g._drive_test("fuel " + st, w[0], w[1], 400.0)
				done[0] = true
			run.call()
			while not done[0]:
				await physics_frame
				if g.waiting_spawn: t0 += 1
				elif not car.freeze: metres += car.linear_velocity.length() / 120.0
		var secs := (Engine.get_physics_frames() - t0) / 120.0
		var mins := secs / 60.0 / maxf(1.0 - car.fuel, 0.0001)
		check("%s: a tank lasts 15 to 35 minutes of that" % st, mins > 15.0 and mins < 35.0, "%.0f s, %.1f km, %.1f%% of the tank: %.0f minutes, %.0f km" % [secs, metres / 1000.0, (1.0 - car.fuel) * 100.0, mins, metres / 1000.0 / (1.0 - car.fuel)])
