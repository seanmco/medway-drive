extends SceneTree
## Headless test of flying in the real game (scripts/air.gd, airfield.gd): the airport's buildings and aircraft stand on their
## places, he walks up and gets in with the key, starts from the grass with the game's own actions, is not let out in the air,
## cannot save there, lands, saves in the seat, loads and sits there again, gets out; ditching; the edge of the map; a wreck
## goes home; steps of a mission that ask for a car or a boat do not take an aircraft.
## Set APPDATA to an empty folder first, so the player's saves are left alone.
##   godot --headless --path . --fixed-fps 60 --script res://tools/air_game_test.gd

const Airfield = preload("res://scripts/airfield.gd")
const SaveGame = preload("res://scripts/savegame.gd")
const AT := Vector2(-1795.0, 4628.0)

var g: Node3D
var bad := 0


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST air_game_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	SaveGame.path = "user://air_test_save.json"
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n: await physics_frame


func secs(t: float) -> void:
	await frames(int(t * Engine.physics_ticks_per_second))


func press(a: String, t := 0.05) -> void:
	Input.action_press(a)
	await secs(t)
	Input.action_release(a)
	await frames(4)


func spawn(p: Vector2) -> void:
	g._start_at(p, "Test")
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 240000: await process_frame
	await g._await_models(120000)


func end() -> void:
	print("TEST air_game %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	SaveGame.delete_save()
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)


func _run() -> void:
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.daynight.frozen = true
	g.wanted.enabled = false
	var air: Node = g.air
	check("joined_up", air != null and g.air.fleet.size() == Airfield.STANDS.size())
	await spawn(AT)
	check("spawned", not g.waiting_spawn, "%d tiles" % g.tiles.size())
	await secs(2.0)
	# buildings: solid walls and roofs, no plain block left inside them, hangar 3 open
	var sp := g.get_world_3d().direct_space_state
	var miss := []
	for b in Airfield.BUILDINGS:
		var r: Array = Airfield.BUILDINGS[b]
		var q := PhysicsRayQueryParameters3D.create(Vector3(r[0], 200, r[1]), Vector3(r[0], 100, r[1]), 1)
		var h := sp.intersect_ray(q)
		var over: float = (h.position.y - Terrain.ground(r[0], r[1])) if not h.is_empty() else 0.0
		var want: float = {"hangar_a": 12.2, "hangar_b": 11.4, "hangar_c": 7.2, "tower": 6.5, "club": 2.8, "school": 2.9, "cafe": 3.3}[b]
		if absf(over - want) > 1.7: miss.append("%s %.1f" % [b, over])
	check("buildings_solid", miss.is_empty(), str(miss))
	var t3: Array = Airfield.STANDS[4]
	var inside := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-1634, Airfield.floor_of("hangar_c") + 1.6, 4611.3), Vector3(t3[4] - 7.0, Airfield.floor_of("hangar_c") + 1.6, 4612.6), 1))
	check("hangar_3_open", inside.is_empty(), str(inside.get("position", "")))
	var wrong := []
	for id in air.fleet:
		if air.fleet[id].home.distance_to(AT) > 1400.0: continue           # the two grass strips: air_fields_test.gd
		var n = air.fleet[id].node
		if n == null or not is_instance_valid(n): wrong.append(id + " not there")
		elif n.global_transform.basis.y.y < 0.98 or n.damage > 0.0 or not n.on_ground or absf(n.global_position.y - Terrain.ground(n.global_position.x, n.global_position.z)) > 0.35: wrong.append("%s up %.3f dmg %.0f y %.2f" % [id, n.global_transform.basis.y.y, n.damage, n.global_position.y - Terrain.ground(n.global_position.x, n.global_position.z)])
	check("fleet_stands", wrong.is_empty(), str(wrong))
	# walk up and get in
	var a: RigidBody3D = air.fleet.trainer_1.node
	var ce: Node = g.car_entry
	var side: Vector3 = a.global_transform * Vector3(-1.9, 0.0, -1.2)
	ce.start_on_foot(Vector3(side.x, Terrain.ground(side.x, side.z) + 0.1, side.z), 0.0)
	await secs(1.0)
	var got := []
	air.taken.connect(func(x: Node3D) -> void: got.append(x))
	await press("enter_car")
	await secs(2.5)
	check("gets_in", ce.driving() and ce.in_boat() and air.me == a and got == [a] and a.driver_present, "state %d" % ce.state)
	check("not_a_car_or_boat_step", g.missions.sys.in_aircraft())
	check("dials", air.hud.visible and air.hud.size.is_equal_approx(g.get_viewport().get_visible_rect().size) and not g.damage_fx.hud_box.visible, str(air.hud.size))
	# taxi out on to the grass runway: put at its south end, as a taxi all the way is only time
	var s0 := Airfield.on_runway(0.04, 0.0)
	var d: Vector2 = ((Airfield.RUNWAY[1] as Vector2) - (Airfield.RUNWAY[0] as Vector2)).normalized()
	a.place(Vector3(s0.x, Terrain.ground(s0.x, s0.y) + 0.05, s0.y), Vector3(d.x, 0, d.y))
	await secs(1.0)
	var from: Vector3 = a.global_position
	Input.action_press("air_power")
	var t := 0.0
	var off := -1.0
	var rough := 0.0
	while t < 40.0 and a.agl < 70.0:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		if a.on_ground: rough = maxf(rough, absf(a.pitch) if a.airspeed < 18.0 else 0.0)
		if a.airspeed > 25.0: Input.action_press("air_up", 0.45)
		if off < 0.0 and a.agl > 2.0: off = from.distance_to(a.global_position)
	Input.action_release("air_up")
	Input.action_release("air_power")
	check("takes_off_from_grass", a.agl >= 70.0 and off > 0.0 and off < 500.0 and a.damage == 0.0, "up after %.0f m, %.0f m high after %.0f s, damage %.0f" % [off, a.agl, t, a.damage])
	await press("enter_car")
	await secs(1.0)
	check("not_out_in_the_air", ce.state == ce.DRIVE and a.driver_present)
	check("no_save_in_the_air", not SaveGame.can_save(g))
	for m in 3:
		g.cam_mode = m
		await secs(0.3)
		await process_frame
		var dist: float = g.cam.global_position.distance_to(a.global_position)
		check("camera_%d" % m, (dist < 3.0) if m == 1 else (dist > 8.0 and dist < 32.0), "%.1f m" % dist)
	g.cam_mode = 0
	check("sees_further_up_high", g.env.fog_depth_end > g.load_r - 249.0, "haze to %.0f m" % g.env.fog_depth_end)
	# the sound belongs to it
	var va = g.audio.vehicle_audio
	check("engine_sound", va.vehicle == a and va.engine.pname == "bus")
	# over the edge: it turns itself back
	var ex := float(g.meta.x0) + 420.0
	a.place_flying(Vector3(ex, 250.0, a.global_position.z), Vector3.LEFT, 45.0)
	t = 0.0
	while t < 30.0 and a.fwd().x < 0.3:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	check("turns_back_at_the_edge", a.fwd().x >= 0.3 and a.global_position.x > float(g.meta.x0) - 100.0, "after %.0f s, %.0f m inside" % [t, a.global_position.x - float(g.meta.x0)])
	# land on the runway again
	await spawn(AT)      # (a new start: he sits in his car; the aircraft he left in the air is home again)
	await secs(3.0)
	check("new_start_leaves_it", air.me == null and not ce.in_boat())
	var b: RigidBody3D = air.fleet.trainer_1.node
	check("left_in_the_air_goes_home", b != null and is_instance_valid(b) and b.on_ground, "")
	ce.start_in_boat(b)
	await frames(5)
	check("seated", air.me == b)
	var e0 := Airfield.on_runway(-0.55, 0.0)
	b.place_flying(Vector3(e0.x, 165.0, e0.y), Vector3(d.x, 0, d.y), 36.0)
	b.auto_input = true
	t = 0.0
	var log := [-1.0]
	b.touched_down.connect(func(x: float) -> void: if log[0] < 0.0: log[0] = x)
	while t < 90.0 and not (b.on_ground and b.airspeed < 1.0):
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		var along: float = Vector2(b.global_position.x - Airfield.RUNWAY[0].x, b.global_position.z - Airfield.RUNWAY[0].y).dot(d)
		var to: Vector2 = Airfield.RUNWAY[0] + d * (along + 200.0)
		var w := Vector3(to.x - b.global_position.x, 0, to.y - b.global_position.z).normalized()
		var f: Vector3 = b.fwd()
		f.y = 0.0
		b.stick.x = clampf(f.normalized().signed_angle_to(w, Vector3.UP) * 1.6, -0.6, 0.6)
		var want: float = Terrain.ground(Airfield.RUNWAY[0].x, Airfield.RUNWAY[0].y) + maxf(0.0, (60.0 - along) * 0.09)
		b.stick.y = clampf((want - b.global_position.y) * 0.05, -0.49, 0.4) if b.agl > 8.0 else 0.0
		b.lever = clampf((33.0 - b.airspeed) * 0.1 + 0.15, 0.0, 0.8) if b.agl > 8.0 else 0.0
		b.brake_in = 1.0 if b.on_ground else 0.0
	b.auto_input = false
	check("lands_on_grass", b.on_ground and b.damage == 0.0 and log[0] < 3.0, "%.1f m/s down, stopped after %.0f s at %s, damage %.0f" % [log[0], t, Vector2(b.global_position.x, b.global_position.z), b.damage])
	await secs(1.0)
	# save in the seat, load, sit there again
	b.damage = 21.0
	var p: Vector3 = b.global_position
	check("saves_on_the_ground", SaveGame.can_save(g) and SaveGame.save(g))
	await spawn(Vector2(-1650.0, 4900.0))
	g._continue_game()
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 240000: await process_frame
	await secs(4.0)
	var c = air.me
	check("load_seats_him", c != null and c.global_position.distance_to(p) < 1.5 and absf(c.damage - 21.0) < 0.5 and ce.in_boat(), "%s" % ("none" if c == null else "%.2f m off, damage %.0f" % [c.global_position.distance_to(p), c.damage]))
	if c == null:
		await end()
		return
	# out again on the grass
	await press("enter_car")
	await secs(3.0)
	check("gets_out", ce.state == ce.FOOT and air.me == null and g.player.global_position.distance_to(c.global_position) < 5.0 and not air.hud.visible)
	await secs(3.0)
	check("empty_it_rests", c.freeze)
	# wrecked and left: home and whole when he is away
	c._wreck()
	await secs(0.5)
	check("wreck_not_boardable", not c.boardable())
	ce.start_on_foot(c.global_position + Vector3(0, 0.5, 300.0), 0.0)
	g.player.place(Vector3(c.global_position.x, Terrain.ground(c.global_position.x, c.global_position.z + 270.0) + 0.3, c.global_position.z + 270.0), 0.0)
	await secs(3.0)
	var h = air.fleet.trainer_1.node
	check("wreck_goes_home", h != null and is_instance_valid(h) and not h.wrecked and Vector2(h.global_position.x, h.global_position.z).distance_to(air.fleet.trainer_1.home) < 2.0)
	# the helicopter with the keys: up, forward, down on the roof of hangar 1
	var he: RigidBody3D = air.fleet.heli_1.node
	ce.start_in_boat(he)
	await frames(5)
	Input.action_press("air_power")
	await secs(9.0)
	Input.action_release("air_power")
	check("heli_up_with_the_keys", he.agl > 12.0 and he.damage == 0.0, "%.0f m" % he.agl)
	he.place_flying(Vector3(-1813.0, 165.0, 4734.0), Vector3.FORWARD, 0.0)
	Input.action_press("air_less")
	await secs(14.0)
	Input.action_release("air_less")
	check("heli_on_the_roof", he.on_ground and he.damage < 5.0 and he.global_position.y > 137.0, "y %.1f, damage %.0f" % [he.global_position.y, he.damage])
	# into the river
	var wp: Vector3 = load("res://scripts/boat.gd").nearest_water(Vector3(-2400.0, 0.0, -600.0), 1500.0, 2.0)
	# he was carried there in an instant: wait until the land round it is in, or he is rightly put back in his car (WET_FAR)
	he.place_flying(Vector3(wp.x, 25.0, wp.z), Vector3.BACK, 0.0)
	var w0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - w0 < 120000:
		await secs(0.5)
		if g.jobs == 0 and air.ground_ready(wp) and Time.get_ticks_msec() - w0 > 3000: break
	he.place_flying(Vector3(wp.x, 25.0, wp.z), Vector3.BACK, 0.0)
	var wet := false
	Input.action_press("air_less")
	for i in 90:
		await secs(0.25)
		if i % 6 == 0 and air.me != null: print("TEST info ", i, " ", air.me.global_position, " wet ", air.me.in_water, " ground ", air.me.on_ground, " t ", air._wet_t, " ready ", air.ground_ready(air.me.global_position))
		wet = wet or (air.me != null and air.me.in_water)
		if air.me == null:
			print("TEST info ashore at once ", g.player.global_position, " state ", ce.state, " from ", wp)
			break
	Input.action_release("air_less")
	check("ditching_puts_him_ashore", wet and air.me == null and ce.state == ce.FOOT and not g._water_at(g.player.global_position.x, g.player.global_position.z), str(g.player.global_position))
	await end()
