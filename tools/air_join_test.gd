extends SceneTree
## Headless test of how flying fits the rest of the game (2.10.0): the start from the menu, the whole strip free and lit, the
## radio, the map, the view from above, fuel, jobs, rain, and coming down in water near and far from a bank.
## Set APPDATA to an empty folder first.  part: "air", "land", "water" or nothing for all.
##   godot --headless --path . --fixed-fps 60 --script res://tools/air_join_test.gd -- [part]

const Airfield = preload("res://scripts/airfield.gd")
const SaveGame = preload("res://scripts/savegame.gd")
const Boat = preload("res://scripts/boat.gd")

var g: Node3D
var air: Node
var ce: Node
var bad := 0


func check(n: String, ok: bool, d := "") -> void:
	if not ok: bad += 1
	print("TEST air_join_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	SaveGame.path = "user://air_join_save.json"
	_run.call_deferred()


func secs(t: float) -> void:
	for i in int(t * Engine.physics_ticks_per_second): await physics_frame


func press(a: String, t := 0.05) -> void:
	Input.action_press(a)
	await secs(t)
	Input.action_release(a)
	await secs(0.1)


func loaded() -> void:
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 240000: await process_frame
	await g._await_models(120000)


func _run() -> void:
	var part := "" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.daynight.frozen = true
	g.wanted.enabled = false
	air = g.air
	ce = g.car_entry
	g.menus.start_flying()
	await loaded()
	await secs(2.0)
	if part in ["", "land"]: await _land()
	if part in ["", "air"]: await _air()
	if part in ["", "water"]: await _water()
	print("TEST air_join %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	SaveGame.delete_save()
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)


func _air() -> void:
	var pl: Vector3 = g.player.global_position
	check("menu_start", ce.state == ce.FOOT and Vector2(pl.x, pl.z).distance_to(air.ARRIVE) < 1.0 and absf(pl.y - Terrain.ground(pl.x, pl.z)) < 0.4,
		"he at %s, his car at %s, %.0f m away" % [pl, g.car.global_position, pl.distance_to(g.car.global_position)])
	check("on_the_map", g.nav.places.any(func(p: Array) -> bool: return p[0] == "Rochester Airport") and g.big_map.NOTES.has("Rochester Airport"))
	_strip()
	# what he is told beside an aircraft, and on a job
	var a: RigidBody3D = air.fleet.trainer_2.node
	var side: Vector3 = a.global_transform * Vector3(-1.9, 0.0, -1.2)
	g.player.place(Vector3(side.x, Terrain.ground(side.x, side.z) + 0.1, side.z), 0.0)
	await secs(1.0)
	check("says_how_to_get_in", String(g.msg_lbl.text).contains("fly the Dunlin KT-23"), g.msg_lbl.text)
	g.missions.active = {"id": "test"}
	await press("enter_car")
	await secs(1.5)
	check("not_on_a_job", ce.state == ce.FOOT and not a.boardable())
	g.missions.active = {}
	# the car's tank is empty and it stands at his side: no business of the aircraft's
	g.car.fuel = 0.0
	await press("enter_car")
	await secs(2.5)
	check("gets_in", air.me == a)
	if air.me != a: return
	await secs(0.5)
	check("fuel_leaves_it_alone", g.fuel.offer == "" and not g.fuel.gauge.visible and a.rpm > 0.0, g.fuel.offer)
	g.car.fuel = 1.0
	check("no_job_starts_from_it", g.missions.blocked_reason({"kind": "side"}) != "" and g.missions.blocked_reason({"kind": "side"}, false) == "", g.missions.blocked_reason({"kind": "side"}))
	# radio
	var ra = g.audio.radio
	var was: int = ra.station
	var lever: float = a.lever
	await press("radio")
	await secs(0.3)
	check("radio_key", ra.in_vehicle and ra.station != was and a.lever == lever, "%d to %d" % [was, ra.station])
	Input.action_press("radio")
	await secs(0.8)
	var open: bool = ra.wheel_open
	a.mouse_stick = Vector2.ZERO
	var e := InputEventMouseMotion.new()
	e.relative = Vector2(60, 40)
	air._input(e)
	check("wheel_has_the_mouse", open and a.mouse_stick == Vector2.ZERO)
	Input.action_release("radio")
	await secs(0.3)
	check("wheel_shuts", not ra.wheel_open)
	Input.action_press("horn")
	await secs(0.4)
	check("no_horn", not g.audio.vehicle_audio.horn.playing)
	Input.action_release("horn")
	check("engine", g.audio.vehicle_audio.engine.pname == "bus" and not g.audio.vehicle_audio.on_live)
	# the keys one at a time: none of the flying keys does something else too
	var clash := []
	for k in g.Controls.ACTIONS if "Controls" in g else []:
		if str(k[6]) == "air":
			for o in g.Controls.ACTIONS:
				if g.Controls.clash(k[0], o[0]):
					for key in k[2]:
						if key in o[2]: clash.append([k[0], o[0]])
	check("keys_apart", clash.is_empty(), str(clash))
	# in the air: the map, the view from above, rain
	a.place_flying(Vector3(-1700, 400, 4200), Vector3(0.3, 0, -1), 45.0)
	await secs(2.0)
	g.toggle_big_map()
	var y: float = a.global_position.y
	Input.action_press("air_down")
	Input.action_press("air_left")
	await secs(5.0)
	check("map_open_flies_level", absf(a.global_position.y - y) < 12.0 and absf(a.bank) < 0.05 and a.airspeed > 30.0, "%.1f m, bank %.2f" % [a.global_position.y - y, a.bank])
	Input.action_release("air_down")
	Input.action_release("air_left")
	g.toggle_big_map()
	await secs(1.0)
	check("map_shut_his_again", not a.hands_off)
	var at: Vector3 = a.global_position
	var v: Vector3 = a.linear_velocity
	g.aerial_open(Vector2(at.x, at.z))
	await secs(3.0)
	var held: float = at.distance_to(a.global_position)
	g.aerial_close()
	await secs(0.1)
	check("waits_in_the_view_from_above", held < 1.5 and a.linear_velocity.distance_to(v) < 4.0 and air.me == a, "%.2f m, %.1f m/s off" % [held, a.linear_velocity.distance_to(v)])
	await secs(1.0)
	check("flies_on", a.global_position.distance_to(at) > 30.0)
	a.place_flying(Vector3(-1700, 420, 4200), Vector3(0.3, 0, -1), 45.0)
	await secs(1.5)
	var dry: float = g.env.fog_depth_end
	g.rain.now(1.0)
	await secs(1.5)
	var wet: float = g.env.fog_depth_end
	check("rain_haze_up_here", wet < dry - 100.0, "%.0f m dry, %.0f m in rain" % [dry, wet])
	g.rain.now(0.0)
	# both directions off the whole strip, from its north end
	var s0 := Airfield.on_runway(0.97, 0.0)
	var d: Vector2 = ((Airfield.RUNWAY[0] as Vector2) - (Airfield.RUNWAY[1] as Vector2)).normalized()
	for st in ["dunlin", "whimbrel"]:
		if st == "whimbrel":
			ce.start_on_foot(Vector3(-1793, Terrain.ground(-1793, 4630.5) + 0.1, 4630.5), 0.0)
			await secs(3.0)
			a = air.fleet.tourer_1.node
			ce.start_in_boat(a)
			await secs(0.2)
		a.place(Vector3(s0.x, Terrain.ground(s0.x, s0.y) + 0.05, s0.y), Vector3(d.x, 0, d.y))
		await secs(1.0)
		var from: Vector3 = a.global_position
		Input.action_press("air_power")
		var t := 0.0
		var off := -1.0
		while t < 45.0 and a.agl < 60.0:
			await physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			if a.airspeed > 25.0: Input.action_press("air_up", 0.45)
			if off < 0.0 and a.agl > 2.0: off = from.distance_to(a.global_position)
		Input.action_release("air_up")
		Input.action_release("air_power")
		check("up_from_the_north_end_%s" % st, a.agl >= 60.0 and a.damage == 0.0, "up after %.0f m" % off)
	_story()
	await secs(1.0)
	await loaded()
	await secs(2.0)
	check("story_start_takes_him_out", air.me == null and not ce.in_boat() and not g.missions.active.is_empty(), "state %d" % ce.state)
	check("none_to_take_on_a_story_job", not air.allowed())


## A story mission begun from the menu while he is in the air.
func _story() -> void:
	g.missions.start(g.missions.next_story_id(), true)


func pad(axis: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis as JoyAxis
	e.axis_value = v
	Input.parse_input_event(e)


## The gamepad, a save from before there were aircraft, and down on the strip from both ends in both aeroplanes.
func _land() -> void:
	var old := SaveGame.fresh()
	old.erase("aircraft")
	air.from_save(old.get("aircraft", {}))
	await secs(1.5)
	check("older_save", air.fleet.values().all(func(f: Dictionary) -> bool: return not f.away) and air._board == "")
	var R: Array = Airfield.RUNWAY
	for c in [["trainer_1", 0], ["trainer_1", 1], ["tourer_1", 0], ["tourer_1", 1]]:
		await secs(1.0)
		var a: RigidBody3D = air.fleet[c[0]].node
		ce.start_in_boat(a)
		await secs(0.3)
		if c[0] == "trainer_1" and c[1] == 0:
			pad(JOY_AXIS_TRIGGER_RIGHT, 1.0)
			pad(JOY_AXIS_LEFT_X, -1.0)
			pad(JOY_AXIS_LEFT_Y, 1.0)
			await secs(0.5)
			check("gamepad", a.lever > 0.2 and a.stick.x > 0.9 and a.stick.y > 0.9, "power %.2f, stick %s" % [a.lever, a.stick])
			for x in [JOY_AXIS_TRIGGER_RIGHT, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]: pad(x, 0.0)
			await secs(0.2)
		var A: Vector2 = R[c[1]]
		var B: Vector2 = R[1 - c[1]]
		var d := (B - A).normalized()
		var e0 := A - d * 480.0
		var base := Terrain.ground(A.x, A.y)
		a.place_flying(Vector3(e0.x, base + 42.0, e0.y), Vector3(d.x, 0, d.y), 36.0)
		a.auto_input = true
		var sink := [-1.0]
		var felt := func(x: float) -> void: if sink[0] < 0.0: sink[0] = x
		a.touched_down.connect(felt)
		var t := 0.0
		while t < 90.0 and not (a.on_ground and a.airspeed < 1.0):
			await physics_frame
			t += 1.0 / Engine.physics_ticks_per_second
			var along: float = Vector2(a.global_position.x - A.x, a.global_position.z - A.y).dot(d)
			var to := A + d * (along + 200.0)
			var f: Vector3 = a.fwd()
			f.y = 0.0
			a.stick.x = clampf(f.normalized().signed_angle_to(Vector3(to.x - a.global_position.x, 0, to.y - a.global_position.z).normalized(), Vector3.UP) * 1.6, -0.6, 0.6)
			a.stick.y = clampf((base + maxf(0.0, (60.0 - along) * 0.09) - a.global_position.y) * 0.05, -0.49, 0.4) if a.agl > 8.0 else 0.0
			a.lever = clampf((33.0 - a.airspeed) * 0.1 + 0.15, 0.0, 0.8) if a.agl > 8.0 else 0.0
			a.brake_in = 1.0 if a.on_ground else 0.0
		a.auto_input = false
		a.touched_down.disconnect(felt)
		var p2 := Vector2(a.global_position.x, a.global_position.z) - A
		check("lands_%s_from_%s" % [a.style, "south" if c[1] == 0 else "north"], a.on_ground and a.damage == 0.0 and sink[0] < 3.0 and p2.dot(d) < R[0].distance_to(R[1]) and absf(p2.cross(d)) < 15.0,
			"%.1f m/s down, stopped %.0f m along, %.1f m beside the middle, damage %.0f" % [sink[0], p2.dot(d), p2.cross(d), a.damage])
		await secs(0.5)
		await press("enter_car")
		await secs(2.5)
		check("gets_out_there", ce.state == ce.FOOT and air.me == null)
		ce.start_on_foot(Vector3(-1793, Terrain.ground(-1793, 4630.5) + 0.1, 4630.5), 0.0)
		air.send_home(c[0])

## Is the strip free along its whole length and lit to both ends?
func _strip() -> void:
	var sp := g.get_world_3d().direct_space_state
	var L: float = (Airfield.RUNWAY[0] as Vector2).distance_to(Airfield.RUNWAY[1])
	var hit := []
	var s := 0.0
	while s <= L:
		for off in [-14.0, -9.0, -4.5, 0.0, 4.5, 9.0, 14.0]:
			var p := Airfield.on_runway(s / L, off)
			var gy := Terrain.ground(p.x, p.y)
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, gy + 30.0, p.y), Vector3(p.x, gy - 1.0, p.y), 0xFFFFFFFF)
			var h := sp.intersect_ray(q)
			if h.is_empty() or absf(h.position.y - gy) > 0.15: hit.append("%.0f m, %.0f: %s" % [s, off, "nothing" if h.is_empty() else "%.2f %s" % [h.position.y - gy, h.collider.name]])
		s += 4.0
	check("strip_free", hit.is_empty(), "%.0f m; %d %s" % [L, hit.size(), hit.slice(0, 6)])
	var n := 0
	for m: MultiMeshInstance3D in g.find_children("light_edge*", "MultiMeshInstance3D", true, false): n += m.multimesh.instance_count
	# (headless, a MultiMesh does not keep its places: the boards say where the ends are)
	var ends := 0
	for k in 2:
		var q := Airfield.on_runway(float(k), float(Airfield.RUNWAY[2]) * 0.5 + 5.0)
		for b: StaticBody3D in g.find_children("*", "StaticBody3D", true, false):
			if Vector2(b.global_position.x, b.global_position.z).distance_to(q) < 1.0:
				ends += 1
				break
	check("lit_to_both_ends", n == 2 * (int(L / 60.0) + 1) and ends == 2, "%d lights, boards at %d ends" % [n, ends])

func _water() -> void:
	# the river by Strood, the wide water off Hoo, in an aeroplane and a helicopter; then the open water at the east edge of the map
	var k := 0
	for c in [["trainer_1", Vector3(-2400, 0, -600)], ["heli_1", Vector3(-2400, 0, -600)], ["trainer_1", Vector3(5200, 0, -2200)], ["heli_1", Vector3(13800, 0, -6500)]]:
		k += 1
		var at := Vector2(c[1].x, c[1].z)
		var wp: Vector3 = Boat.nearest_water(c[1], 2500.0, 2.0)
		g._start_at(Vector2(-1795.0, 4628.0), "Test")
		await loaded()
		await secs(1.5)
		var a: RigidBody3D = air.fleet[c[0]].node
		ce.start_in_boat(a)
		await secs(0.2)
		for w in 200:                       # over it until the land round there is in, as it would be on a real flight
			a.place_flying(Vector3(wp.x, 150.0, wp.z), Vector3.BACK, 0.0)
			await secs(0.25)
			if w > 12 and g.jobs == 0 and air.ground_ready(wp): break
		a.place_flying(Vector3(wp.x, 12.0 if a.is_heli() else 4.0, wp.z), Vector3.BACK, 0.0 if a.is_heli() else 15.0)
		a.lever = 0.0
		var wet := false
		var said := ""
		var t := 0.0
		while t < 60.0 and air.me != null:
			Input.action_press("air_less")
			await secs(0.25)
			t += 0.25
			if air.me != null and a.in_water and not wet:
				wet = true
				t = 0.0
		Input.action_release("air_less")
		said = g.msg_lbl.text
		await secs(2.0)
		var p: Vector3 = ce.focus_position()
		check("out_of_the_water_%d" % k, wet and air.me == null and (ce.state == ce.FOOT or ce.vehicle == g.car) and not g._water_at(p.x, p.z) and g.player_health.health > 0.0 if g.get("player_health") != null and "health" in g.player_health else wet and air.me == null and not g._water_at(p.x, p.z),
			"%s at %s, %s after %.1f s afloat, from %s: %s" % [c[0], wp, p, t, at, said])
		await secs(1.0)
		var f: Dictionary = air.fleet[c[0]]
		check("aircraft_home_%d" % k, not f.away and f.damage == 0.0)
