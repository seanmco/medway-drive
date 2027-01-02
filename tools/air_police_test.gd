extends SceneTree
## Headless test of the police and the words on the screen while he flies (2.10.0). Set APPDATA to an empty folder first.
##   godot --headless --path . --fixed-fps 60 --script res://tools/air_police_test.gd -- words | ground | car | boat | fly [--level=N] [--tough]
## words: units of the dials, road plate, the long message beside the small map, saving in the air.
## fly: 60 s over his parked car at a level: no arrest, no car after him; then high up: they lose him.
## ground: in an aircraft standing still he is arrested; car: in his car as ever; boat: no arrest afloat, nobody drives after him.

const SaveGame = preload("res://scripts/savegame.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")
const Boat = preload("res://scripts/boat.gd")

var g: Node3D
var air: Node
var ce: Node
var a: RigidBody3D
var bad := 0
var caught := 0


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST air_police_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	SaveGame.path = "user://air_police_save.json"
	_run.call_deferred()


func secs(t: float) -> void:
	for i in int(t * Engine.physics_ticks_per_second): await physics_frame


func _run() -> void:
	var part := "words"
	var level := 1
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--level="): level = int(s.substr(8))
		elif s == "--tough": continue
		else: part = s
	var scene := load("res://scenes/main.tscn") as PackedScene
	if "--tough" in OS.get_cmdline_user_args(): load("res://scripts/main.gd").tougher_police = true      # armed police, helicopter, roadblocks
	g = scene.instantiate()
	root.add_child(g)
	await process_frame
	g.daynight.frozen = true
	g.daynight.set_hour(13.0)
	air = g.air
	ce = g.car_entry
	g.menus.start_flying()
	while g.waiting_spawn: await process_frame
	await g._await_models(120000)
	await secs(2.0)
	a = air.fleet.trainer_1.node
	g.police.busted.connect(func() -> void:
		caught += 1
		print("INFO arrest at ", Engine.get_physics_frames() / 120, " s, units ", g.police.units.map(func(u: Dictionary) -> Array: return [u.state, u.car.global_position]), " car ", g.car.global_position, " playing ", g.playing))
	match part:
		"words": await _words()
		"fly": await _fly(level)
		"ground":
			ce.start_in_boat(a)
			await _stand("in_a_standing_aircraft", level)
		"boat": await _boat(level)
		"car":
			ce.start_in_car()
			await _stand("in_his_car", level)
	print("TEST air_police %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	SaveGame.delete_save()
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)


## Round and round over p at h m: put back on the circle every two seconds.
func _over(p: Vector3, h: float, t: float, each: Callable) -> void:
	var n := int(t / 2.0)
	for i in n:
		var w := i * 0.5
		var at := p + Vector3(sin(w), 0.0, cos(w)) * 60.0
		at.y = Terrain.ground(at.x, at.z) + h
		a.place_flying(at, Vector3(cos(w), 0.0, -sin(w)), 34.0)
		for k in 8:
			await secs(0.25)
			each.call()


func _fly(level: int) -> void:
	# the police are at his car already when he gets in
	ce.start_in_car()
	g.police.can_bust = false
	g.wanted.set_level(level)
	var near := INF
	for i in 400:
		await secs(0.25)
		if g.wanted.level < level: g.wanted.set_level(level)
		for u in g.police.units: near = minf(near, u.car.global_position.distance_to(g.car.global_position))
		if near < 12.0: break
	check("police_came_to_his_car", near < 12.0, "%.0f m" % near)
	ce.start_in_boat(a)
	await secs(0.1)
	g.police.can_bust = true
	check("seated", air.me == a)
	var car: Vector3 = g.car.global_position
	var m := {"near": 0, "after": 0, "air": 0, "n": 0, "units": 0, "wet": 0, "heli": INF, "seen": 0}
	await _over(car, 60.0, 60.0, func() -> void:
		m.n += 1
		if air.airborne(): m.air += 1
		if g.police_heli != null and g.police_heli.sees_player(): m.seen += 1
		if g.police_heli != null and g.police_heli.visible: m.heli = minf(m.heli, g.police_heli.global_position.distance_to(a.global_position))
		if g.wanted.level == 0: g.wanted.set_level(level)
		m.units = maxi(m.units, g.police.units.size())
		for u in g.police.units:
			if u.car.chase_target == a or u.car.chase_target == g.car: m.after += 1
			if Vector2(u.car.global_position.x - car.x, u.car.global_position.z - car.z).length() < 12.0: m.near += 1
			if Boat.water_at(u.car.global_position.x, u.car.global_position.z): m.wet += 1)
	check("no_arrest_l%d" % level, caught == 0 and air.me == a, "%d arrests %s" % [caught, m])
	check("nobody_drives_after_him_l%d" % level, m.after <= 2 and m.wet == 0)
	check("he_was_in_the_air_l%d" % level, m.air > m.n * 0.9)
	if level >= 4 and g.police_heli != null: check("helicopter_follows", m.seen > 10 and m.heli < 200.0, "seen %d times, nearest %.0f m" % [m.seen, m.heli])
	if g.wanted.level == 0: g.wanted.set_level(level)
	var t := {"s": 0.0}
	await _over(car, 420.0, 130.0, func() -> void:
		if g.wanted.level > 0: t.s += 0.25)
	check("they_lose_him_high_up_l%d" % level, g.wanted.level == 0 and caught == 0, "after %.0f s" % t.s)


func _stand(n: String, level: int) -> void:
	g.wanted.set_level(level)
	var t := 0.0
	while caught == 0 and t < 150.0:
		await secs(0.5)
		t += 0.5
		if g.wanted.level == 0: g.wanted.set_level(level)
	check("arrest_" + n, caught == 1, "after %.0f s, %d units" % [t, g.police.units.size()])


func _boat(level: int) -> void:
	g._start_at(Vector2(-2100.0, -500.0), "Rochester")
	while g.waiting_spawn: await process_frame
	await g._await_models(120000)
	await secs(2.0)
	var at := Boat.nearest_water(g.car.global_position, 900.0, 1.5)
	var b := Boat.spawn(g, "launch", at)
	g.boats.append(b)
	ce.start_in_boat(b)
	g.wanted.set_level(level)
	var m := {"after": 0, "wet": 0, "units": 0}
	for i in 240:
		await secs(0.25)
		if g.wanted.level == 0: g.wanted.set_level(level)
		m.units = maxi(m.units, g.police.units.size())
		for u in g.police.units:
			if u.car.chase_target == b or u.car.chase_target == g.car: m.after += 1
			if Boat.water_at(u.car.global_position.x, u.car.global_position.z) and u.car.global_position.y < Boat.surface_y() + 1.0: m.wet += 1
	check("no_arrest_afloat", caught == 0 and ce.in_boat(), "%d arrests %s" % [caught, m])
	check("nobody_drives_after_a_boat", m.after <= 2 and m.wet == 0)


func _words() -> void:
	ce.start_in_boat(a)
	await secs(0.4)
	var long: String = g.msg_lbl.text
	for s in [[Vector2i(1600, 900), 0], [Vector2i(1280, 720), 0], [Vector2i(1600, 900), 3], [Vector2i(1280, 720), 3], [Vector2i(1920, 1080), 3]]:
		root.size = s[0]
		PlaySettings.put("big_text", s[1], g)
		await process_frame
		g._message(long)
		for i in 3: await process_frame
		var r: Rect2 = g.msg_lbl.get_global_rect()
		var mm: Rect2 = g.minimap.get_global_rect()
		check("message_beside_the_map_%d_%d" % [s[0].x, s[1]], r.end.x < mm.position.x and r.position.x > 0.0 and g.msg_lbl.get_line_count() <= 3 and r.size.y < 50.0 * g.msg_lbl.get_line_count() and g.msg_lbl.get_visible_line_count() == g.msg_lbl.get_line_count(), "%s, map from %.0f, %d lines: %s" % [r, mm.position.x, g.msg_lbl.get_line_count(), long])
	g._message("Game saved")
	for i in 3: await process_frame
	check("short_message_one_line", g.msg_lbl.get_line_count() == 1 and g.msg_lbl.get_global_rect().size.y < 60.0, str(g.msg_lbl.get_global_rect()))
	PlaySettings.put("big_text", 0, g)
	# over a road with a name, in the air
	g.name_lbl.text = ""
	var named := false
	var shown := false
	await _over(g.car.global_position, 40.0, 16.0, func() -> void: pass)
	g.name_lbl.text = ""
	for i in 1200:
		if i % 120 == 0: a.place_flying(Vector3(g.car.global_position.x - 200.0 + i / 3.0, Terrain.ground(g.car.global_position.x, g.car.global_position.z) + 40.0, g.car.global_position.z + 60.0), Vector3(1.0, 0.0, 0.0), 40.0)
		await physics_frame
		if g.name_lbl.text != "": named = true
		if g.name_box.visible or g.ref_box.visible: shown = true
	check("no_road_plate_in_the_air", named and not shown, "a road was under him: %s" % named)
	check("airborne", air.airborne())
	# saving
	g._save_game()
	check("save_key_says_land_first", g.msg_lbl.text == "Land first, then you can save", g.msg_lbl.text)
	g.menus.open_pause()
	var ok: bool = g.menus.save_game()
	check("save_button_says_land_first", not ok and g.menus.toast_lbl.text == "Land first, then you can save", g.menus.toast_lbl.text)
	g.menus._played = true
	g.menus._ask_save("Exit game", func() -> void: pass)
	check("leaving_says_land_first", str(g.menus.dialog).contains("Land first"), str(g.menus.dialog.get("text", g.menus.dialog)))
	# the dials
	var h: Control = air.hud
	if not h.has_method("height_words"):
		check("units", false, "no units on the dials")
		return
	PlaySettings.put("kmh", false, g)
	check("feet", h.height_words(100.0) == ["330", "ft"] and h.climb_words(5.0) == ["+1000", "ft/min"] and h.climb_words(0.0)[0] == "0", str([h.height_words(100.0), h.climb_words(5.0), h.climb_words(0.0)]))
	PlaySettings.put("kmh", true, g)
	check("metres", h.height_words(100.4) == ["100", "m"] and h.climb_words(-5.0) == ["-5", "m/s"], str([h.height_words(100.4), h.climb_words(-5.0)]))
	PlaySettings.put("kmh", false, g)