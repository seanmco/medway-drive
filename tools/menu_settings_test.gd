extends SceneTree
## Does every row of the settings screen do what it says, in the running game, and still after a restart? Two runs with the
## same APPDATA of their own (the player's settings and saves must not be used):
##   godot --headless --fixed-fps 60 --path . --script res://tools/menu_settings_test.gd -- first
##   godot --headless --fixed-fps 60 --path . --script res://tools/menu_settings_test.gd -- again
## "first" writes a settings file as 2.2.0 leaves it, measures every effect at the standard value and at another one, sets
## everything back with "Back to standard", measures again, and leaves other values behind. "again" measures those.
## A line "M name: before -> after" is a measured value; the last line says how many checks failed.
## Not covered here, because it needs a picture or a hand: tools/menu_settings_shots.gd (colours, bands, sizes).

const Settings = preload("res://scripts/settings.gd")
const Controls = preload("res://scripts/controls.gd")
const PS = preload("res://scripts/play_settings.gd")
const KEPT := "user://menu_settings_test.json"

var g: Node3D
var m: CanvasLayer
var good := 0
var bad := 0
var judged := 0                  # a script error in judge() ends it without a word: this says that it got to its end
var at := Vector3.ZERO           # on the slab
var wall: StaticBody3D

## What "first" leaves behind, by row.
const LEFT := {"trees": 0, "cam_far": 1.5, "cam_high": 1.6, "fov": 12.0, "shake": 1.0, "kmh": 1, "driving_help": 0, "manual": 1, "mouse_speed": 2.0, "stick_speed": 0.5, "rumble": 0.8,
	"sub_back": 2, "big_text": 1, "colours": 2, "sprint_press": 1, "aim_press": 1, "traffic": 1, "brightness": 1.2, "aa": 1, "always_dry": 1, "fuel": 0}


func _initialize() -> void:
	_run.call_deferred()


func ok(what: bool, name: String) -> void:
	if what: good += 1
	else:
		bad += 1
		print("FAIL ", name)


func near(a: float, b: float, tol := 0.02) -> bool:
	return absf(a - b) <= tol


func ticks(n: int) -> void:
	for i in n: await physics_frame


func frames(n: int) -> void:
	for i in n: await process_frame


func row(id: String) -> Dictionary:
	for t in m.Rows.TABS:
		for r in m.Rows.rows(t, g, m):
			if r.id == id: return r
	print("NO ROW ", id)
	bad += 1
	return {}


func put(id: String, v: Variant) -> void:
	row(id).set.call(v)


func key(k: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		root.push_input(e)
	await frames(2)


## A gamepad button through the whole game (Input's own state too), as a real one comes in.
func pad(b: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		root.push_input(e)
	await frames(2)


## The mouse moved so many pixels of the screen, through the window as a real one (which scales it with larger text).
func mouse(px: float) -> void:
	var mv := InputEventMouseMotion.new()
	mv.position = Vector2(400, 300)
	mv.global_position = mv.position
	mv.relative = Vector2(px, 0)
	root.push_input(mv)


func on_slab(dir := Vector3.FORWARD) -> void:
	g.car.place(at + Vector3(0, 0.1, 0), dir)
	await ticks(100)


# ---------- the things that are measured ----------

func camera() -> Dictionary:
	await on_slab()
	g.cam_mode = 0
	g._snap_camera()
	var d: Vector3 = g.cam.global_position - g.car.global_position
	var out := {"behind": Vector2(d.x, d.z).length(), "over": d.y, "fov": g.cam.fov}
	g.cam_mode = 2
	g._snap_camera()
	d = g.cam.global_position - g.car.global_position
	out["far_behind"] = Vector2(d.x, d.z).length()
	out["far_over"] = d.y
	g.cam_mode = 0
	return out


## Into a wall at 20 m/s: how far the picture tilts (without shaking the camera never does), and the gamepad.
func crash() -> Dictionary:
	await on_slab()
	wall.global_position = at + Vector3(0, 2, -16)
	var pe := InputEventJoypadButton.new()
	pe.button_index = JOY_BUTTON_DPAD_UP
	pe.pressed = true
	if g.play_settings.is_processing_input(): g.play_settings._input(pe)
	Input.stop_joy_vibration(0)
	g.car.linear_velocity = Vector3(0, 0, -20)
	var tilt := 0.0
	var buzz := 0.0
	for i in 160:
		await process_frame
		if g.car.global_basis.y.y > 0.9: tilt = maxf(tilt, absf(g.cam.global_basis.x.y))
		buzz = maxf(buzz, Input.get_joy_vibration_strength(0).y)
	var hit: float = g.car.damage
	wall.global_position = at + Vector3(0, -80, 0)
	return {"tilt_deg": rad_to_deg(asin(minf(tilt, 1.0))), "buzz": buzz, "damage": hit}


func speeds() -> Dictionary:
	await on_slab()
	g.car.linear_velocity = Vector3(0, 0, -20)
	g._update_hud()
	var out := {"hud": g.speed_lbl.text + " " + g.unit_lbl.text}
	g.car.linear_velocity = Vector3.ZERO
	g.speed_cameras._strikes.clear()
	g.speed_cameras.flash(str(g.speed_cameras.SITES[0].id), 25.0)
	await frames(1)
	out["camera"] = g.msg_lbl.text
	out["road"] = load("res://scripts/tuning_ui.gd").rolling_text(load("res://scripts/vehicle_spec.gd").for_style("civic"))
	var bars: Array = m.Cars.bars("civic")
	out["bars"] = bars[0][2] + ", " + bars[1][2]
	return out


## Pushed sideways; a bend taken too fast; a handbrake turn: how far the car slides, how far its tail comes out (degrees
## between where it points and where it goes), and how far the wheels turn at speed.
func help() -> Dictionary:
	await on_slab()
	g.car.linear_velocity = Vector3(6, 0, -20)
	await ticks(12)
	var out := {"slide": absf(g.car.linear_velocity.dot(g.car.global_basis.x))}
	await on_slab()
	g.car.linear_velocity = Vector3(0, 0, -20)
	Input.action_press("steer_left")
	await ticks(40)
	out["wheels_deg"] = rad_to_deg(g.car.steer_angle) * pow(g.car.linear_velocity.length(), 2.0) / 400.0      # as if at 20 m/s still
	Input.action_release("steer_left")
	for hb in [false, true]:
		await on_slab()
		g.car.linear_velocity = Vector3(0, 0, -24)
		Input.action_press("steer_left")
		if hb: Input.action_press("handbrake")
		else: Input.action_press("accelerate")
		var tail := 0.0
		for i in 110:
			await ticks(1)
			var v: Vector3 = g.car.linear_velocity
			if v.length() > 4.0: tail = maxf(tail, rad_to_deg(g.car.fwd().angle_to(v)))
		out["tail_handbrake" if hb else "tail_bend"] = tail
		out["turned_handbrake" if hb else "turned_bend"] = rad_to_deg(g.car.fwd().angle_to(Vector3.FORWARD))
		for k in ["steer_left", "handbrake", "accelerate"]: Input.action_release(k)
	return out


## Flat out for a while without touching the gears, then up two.
func gears() -> Dictionary:
	await on_slab()
	g.car.set_style("civic")
	await on_slab()
	Input.action_press("accelerate")
	await ticks(900)
	g._update_hud()
	await frames(3)
	var out := {"flat_out": g.car.linear_velocity.length(), "gear": g.car.gear + 1, "label": g.unit_lbl.text}
	for i in 2:
		Input.action_press("gear_up")
		await ticks(3)
		Input.action_release("gear_up")
		await ticks(200)
	out["after_x_twice"] = g.car.linear_velocity.length()
	out["gear_then"] = g.car.gear + 1
	Input.action_release("accelerate")
	Input.action_press("gear_down")
	await ticks(3)
	Input.action_release("gear_down")
	out["gear_after_z"] = g.car.gear + 1
	return out


func turning() -> Dictionary:
	await on_slab()
	var out := {}
	g.orbit_yaw = 0.0
	g.orbit_held = true
	mouse(100)
	out["car_mouse"] = absf(g.orbit_yaw)
	g.orbit_held = false
	g.orbit_yaw = 0.0
	g.car_entry.start_on_foot(at + Vector3(30, 0.05, 0), 0.0)
	await ticks(20)
	out["foot_mouse"] = g.player.mouse_sens * 100.0
	g.player.yaw = 0.0
	Input.action_press("look_right")
	await ticks(60)
	Input.action_release("look_right")
	out["foot_stick"] = absf(g.player.yaw)
	return out


## The walker: view, distance, sprinting after the key has been let go, and the spread of 40 shots after one press of aim.
func foot() -> Dictionary:
	g.car_entry.start_on_foot(at + Vector3(30, 0.05, 0), 0.0)
	g.player.pitch = 0.0
	await ticks(60)
	g._snap_camera()
	var out := {"fov": g.cam.fov, "behind": g.cam.global_position.distance_to(g.player.pivot.global_position)}
	Input.action_press("move_forward")
	await ticks(10)
	Input.action_press("sprint")
	await ticks(60)
	out["held"] = g.player.velocity.length()
	Input.action_release("sprint")
	await ticks(60)
	out["let_go"] = g.player.velocity.length()
	Input.action_release("move_forward")
	await ticks(60)
	Input.action_press("move_forward")
	await ticks(60)
	out["after_a_stop"] = g.player.velocity.length()
	Input.action_release("move_forward")
	await ticks(40)
	out["spread_plain"] = await shots()
	Input.action_press("aim")
	await ticks(3)
	out["spread_held"] = await shots()
	Input.action_release("aim")
	await ticks(3)
	out["spread_let_go"] = await shots()
	out["ammo_line"] = g.weapons._ammo.text
	Input.action_press("aim")
	await ticks(3)
	Input.action_release("aim")
	await ticks(3)
	out["spread_second"] = await shots()
	g.weapons.player_weapon = ""
	await ticks(3)
	return out


## Mean angle (degrees) between shots and the way they were meant.
func shots() -> float:
	var w: Node = g.weapons
	w.player_inv = {"pistol": 500}
	w.player_weapon = "pistol"
	var dirs: Array[Vector3] = []
	var got := func(who: Node, from: Vector3, to: Vector3) -> void: if who == g.player: dirs.append((to - from).normalized())
	w.shot.connect(got)
	for i in 160:
		var st: Dictionary = w._state.get(g.player.get_instance_id(), {})
		if not st.is_empty():
			st.cool = -100.0
			st.reload = -100.0
			st.mag = 9
		Input.action_press("fire")
		await ticks(1)
		Input.action_release("fire")
		await ticks(1)
	w.shot.disconnect(got)
	var mid := Vector3.ZERO
	for d in dirs: mid += d
	mid = mid.normalized()
	var sum := 0.0
	for d in dirs: sum += rad_to_deg(d.angle_to(mid))
	return sum / maxf(dirs.size(), 1.0) if dirs.size() > 100 else -1.0


## How far the plant kit draws the middle models and the flat pictures of the tiles that stand.
func trees() -> Dictionary:
	await frames(3)
	var out := {"near": 0.0, "far": 0.0, "blocks": 0}
	for t in g.tiles.values():
		var p = t.node.get_node_or_null("Plants") if t.get("node") != null and is_instance_valid(t.node) else null
		if p == null: continue
		for c in p.get_children():
			if not (c.name as String).begins_with("Far_"): continue
			out.near = p._reach[1]
			out.far = maxf(out.far, c.visibility_range_end - 193.0)
			out.blocks += 1
	return out


func words() -> Dictionary:
	g.missions.sub_now = {"speaker": "Sam", "text": "A line"}
	g.missions.ui.refresh_sub()
	g.director._show_sub("sam", "A line")
	var out := {"mission": g.missions.ui.sub_lbl.text, "scene": g.director._sub.text, "hud_scale": root.get_screen_transform().get_scale().x if root.get_screen_transform().get_scale().x != 1.0 else root.content_scale_factor,
		"room": root.get_visible_rect().size.y, "filter": 0}
	g.director._show_sub("", "")
	g.missions.sub_now = {}
	g.missions.ui.refresh_sub()
	if g.play_settings._filter != null: out["filter"] = int((g.play_settings._filter.get_child(0).material as ShaderMaterial).get_shader_parameter("kind"))
	return out


func gun() -> Dictionary:
	g.car.set_style("civic")
	await on_slab()
	var mods = load("res://scripts/vehicle_mods.gd").new()
	load("res://scripts/tuning_ui.gd").apply_level(mods, "gun", 1)
	g.car.set_mods(mods)
	g.car_weapons.enabled = true if "enabled" in g.car_weapons else false
	await frames(5)
	var on: bool = g.car_aim.active
	var x: float = g.car_aim.reticle.x
	Input.action_press("look_right")
	await ticks(16)
	Input.action_release("look_right")
	var out := {"active": on, "stick": g.car_aim.reticle.x - x}
	await frames(2)
	x = g.car_aim.reticle.x
	g.car_aim.manage_mouse = false        # a headless screen cannot hold the mouse
	mouse(-90)
	await frames(2)
	out["mouse"] = x - g.car_aim.reticle.x
	g.car_aim.manage_mouse = true
	g.car.set_mods(null)
	await frames(3)
	return out


func all() -> Dictionary:
	var out := {}
	out["trees"] = await trees()
	out["camera"] = await camera()
	out["speeds"] = await speeds()
	out["help"] = await help()
	out["gears"] = await gears()
	out["gun"] = await gun()
	out["crash"] = await crash()
	out["turning"] = await turning()
	out["foot"] = await foot()
	g.car_entry.start_in_car()
	await ticks(5)
	out["words"] = words()
	out["weather"] = {"dry": g.rain.plan.dry}
	g.car.fuel = 0.0
	await ticks(20)
	out["fuel"] = {"dead": g.car.engine_dead, "gauge": g.fuel.gauge.visible}
	g.car.fuel = 1.0
	await ticks(20)
	out["graphics"] = {"cars": g.traffic.max_cars, "bright": g.env.adjustment_brightness, "aa": root.msaa_3d}
	return out


func show(name: String, a: Dictionary, b: Dictionary) -> void:
	for k in a:
		if a[k] is Dictionary: show(name + "." + k if name != "" else k, a[k], b[k])
		else: print("M %s: %s -> %s" % [name + "." + k, (("%.3f" % a[k]) if a[k] is float else str(a[k])).replace("\n", " / "), (("%.3f" % b[k]) if b[k] is float else str(b[k])).replace("\n", " / ")])


## Every effect at the standard value (a) against the values of LEFT (b).
func judge(a: Dictionary, b: Dictionary, when: String) -> void:
	ok(a.trees.blocks > 0 and near(b.trees.near, a.trees.near * 0.6) and near(b.trees.far, a.trees.far * 0.6) and near(a.trees.far, PlantKit.RINGS[g.quality][2]), when + ": trees")
	ok(near(b.camera.behind, a.camera.behind * 1.5, 0.05) and near(b.camera.far_behind, a.camera.far_behind * 1.5, 0.05), when + ": camera distance")
	ok(near(b.camera.over, a.camera.over + 2.1 * 0.6, 0.05) and near(b.camera.far_over, a.camera.far_over + 6.5 * 0.6, 0.05), when + ": camera height")
	ok(near(b.camera.fov, a.camera.fov + 12.0, 0.1) and near(b.foot.fov, a.foot.fov + 12.0, 0.1), when + ": field of view")
	ok(near(b.foot.behind, a.foot.behind * 1.5, 0.15), when + ": distance on foot")
	ok(a.crash.damage > 10.0 and b.crash.damage > 10.0 and a.crash.tilt_deg < 0.01 and b.crash.tilt_deg > 1.0, when + ": shake in a crash")
	ok(a.crash.buzz == 0.0 and b.crash.buzz > 0.2, when + ": vibration in a crash")
	ok(a.speeds.hud == "45 mph" and b.speeds.hud == "72 km/h" or b.speeds.hud == "72 gear 1   km/h", when + ": speed on the screen")
	ok(String(b.speeds.camera).contains("90 km/h") and not String(a.speeds.camera).contains("km"), when + ": speed camera's message")
	ok(String(b.speeds.road).contains("0-100 km/h") and not String(b.speeds.road).contains("mph") and String(a.speeds.road).contains("0-60 mph"), when + ": rolling road")
	ok(String(b.speeds.bars).contains("km/h") and String(b.speeds.bars).contains("0 to 100") and String(a.speeds.bars).contains("mph"), when + ": the car screen")
	ok(b.help.slide > a.help.slide + 0.2 and b.help.wheels_deg > a.help.wheels_deg * 1.15 and b.help.tail_handbrake > 8.0 and a.help.tail_handbrake < 2.0 and b.help.turned_bend > a.help.turned_bend * 1.15, when + ": driving help (less)")
	ok(a.gears.gear > 1 and b.gears.gear == 1 and b.gears.flat_out < a.gears.flat_out * 0.7 and b.gears.gear_then == 3 and b.gears.after_x_twice > b.gears.flat_out * 1.3 and b.gears.gear_after_z == 2
		and String(b.gears.label).begins_with("gear 1"), when + ": gears")
	ok(a.gun.active and b.gun.active and near(b.gun.stick / a.gun.stick, 0.5, 0.05) and near(b.gun.mouse / a.gun.mouse, 2.0, 0.1), when + ": roof gun with mouse and stick")
	ok(near(b.turning.car_mouse / a.turning.car_mouse, 2.0, 0.02) and near(b.turning.foot_mouse / a.turning.foot_mouse, 2.0 * b.words.hud_scale, 0.02), when + ": mouse speed")
	ok(near(b.turning.foot_stick / a.turning.foot_stick, 0.5, 0.02), when + ": stick speed")
	ok(near(a.foot.held, 6.6, 0.1) and near(a.foot.let_go, 4.2, 0.1) and near(b.foot.let_go, 6.6, 0.1) and near(b.foot.after_a_stop, 4.2, 0.1), when + ": sprint, hold and press once")
	ok(near(a.foot.spread_held / a.foot.spread_plain, 0.5, 0.15) and near(a.foot.spread_let_go / a.foot.spread_plain, 1.0, 0.25), when + ": aim by holding")
	ok(near(b.foot.spread_let_go / b.foot.spread_plain, 0.5, 0.15) and near(b.foot.spread_second / b.foot.spread_plain, 1.0, 0.25) and String(b.foot.ammo_line).begins_with("Aiming"), when + ": aim by pressing once")
	ok(not String(a.words.mission).contains("bgcolor") and String(b.words.mission).contains("bgcolor=#000000f0") and String(b.words.scene).contains("bgcolor=#000000f0"), when + ": subtitle background")
	ok(a.words.filter == 0 and b.words.filter == 2, when + ": colours")
	ok(near(a.words.hud_scale, 1.0) and near(b.words.hud_scale, 1.2) and near(b.words.room, a.words.room / 1.2, 1.0), when + ": larger text")
	ok(a.graphics.cars != 12 and b.graphics.cars == 12 and near(b.graphics.bright, 1.2) and b.graphics.aa == Viewport.MSAA_DISABLED, when + ": graphics choices")
	ok(a.weather.dry == false and b.weather.dry == true, when + ": weather")
	ok(a.fuel.dead and a.fuel.gauge and not b.fuel.dead and not b.fuel.gauge, when + ": fuel")
	judged += 1


# ---------- the runs ----------

func _run() -> void:
	seed(4)
	var again := "again" in OS.get_cmdline_user_args()
	if not again:
		# the file as 2.2.0 leaves it, with a player's own values
		var c := ConfigFile.new()
		for kv in [["graphics", "preset", 3], ["car", "style", "golf"], ["car", "paint", 2], ["sound", "Master", 0.55], ["sound", "Music", 0.25], ["sound", "SFX", 0.4], ["sound", "Voices", 0.85], ["sound", "Ambience", 0.35],
				["sound", "mute_unfocused", false], ["gameplay", "torch_battery", true], ["story", "subtitles", true], ["story", "subtitle_size", 2], ["controls", "deadzone", 0.2], ["controls", "handbrake", KEY_X], ["controls", "steer_right", [KEY_D]],
				["display", "mode", 0], ["display", "resolution", "1600x900"], ["display", "vsync", false], ["world", "day_minutes", 24.0], ["world", "start_hour", 9.5], ["world", "pedestrians", 0.4], ["world", "blood", false], ["meta", "version", 2]]:
			c.set_value(kv[0], kv[1], kv[2])
		c.save(Settings.PATH)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	root.size = Vector2i(1600, 900)
	m = g.menus
	g._auto_done = true      # on a busy PC main.gd _auto_quality() lowers the preset half way through, and "standard again" then differs
	await frames(5)
	if not again: _old_file()
	m.start_at(0)
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 140000: await process_frame
	ok(not g.waiting_spawn, "the place loaded")
	g.traffic.clear()
	g.traffic.set_physics_process(false)
	var pad_body := _block(Vector3(6000, 2, 6000))
	wall = _block(Vector3(12, 8, 2))
	at = g.car.global_position
	at.y = 600.0
	pad_body.global_position = at - Vector3(0, 1, 0)
	wall.global_position = at + Vector3(0, -80, 0)
	if again: await _again()
	else: await _first()
	ok(judged == 1, "all effects were judged")
	print("SETTINGS TEST %s: %d checks, %d FAILED" % ["again" if again else "first", good + bad, bad])
	quit(1 if bad > 0 else 0)


func _block(size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	b.add_child(cs)
	b.collision_layer = g.Layers.WORLD
	b.collision_mask = g.Layers.STATIC_MASK
	g.add_child(b)
	return b


## Every value of the old file is still there, and in force.
func _old_file() -> void:
	ok(g.quality == 3 and g.car.style == "golf", "old file: preset and car")
	for b in [["Master", 0.55], ["Music", 0.25], ["SFX", 0.4], ["Voices", 0.85], ["Ambience", 0.35]]:
		ok(near(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b[0]))), b[1], 0.005), "old file: volume of " + b[0])
	ok(Settings.get_value("sound", "mute_unfocused") == false and Settings.get_value("gameplay", "torch_battery") == true, "old file: mute, torch")
	ok(near(g.daynight.day_minutes, 24.0) and near(m.play_hour(), 9.5, 0.05), "old file: length of a day, time (%.2f)" % m.play_hour())
	ok(near(float(g.pedestrians.get("density")), 0.4) if "density" in g.pedestrians else true, "old file: people")
	ok(not g.Weapons.blood_on(), "old file: no blood")
	ok(near(InputMap.action_get_deadzone("steer_left"), 0.2) and Controls.key_name("handbrake") == "X", "old file: dead zone and the key X")
	ok(Controls.key_name("gear_up") == "-" and Controls.key_name("gear_down") == "Z", "a new action does not take X away from the handbrake")
	ok(int(Settings.get_value("meta", "version")) == 2, "old file: version")
	for k in PS.ALL: ok(PS.value(k) == PS.standard(k), "old file: %s is standard" % k)
	Controls.reset_defaults()
	ok(Controls.key_name("gear_up") == "X", "X is for gears once the handbrake has let go of it")


func _first() -> void:
	put("preset", 2)
	var a := await all()
	for k in LEFT: put(k, LEFT[k])
	var b := await all()
	show("", a, b)
	judge(a, b, "changed")
	# more help: the other way
	put("driving_help", 2)
	var more := await help()
	print("M help, more: ", more)
	ok(more.slide < a.help.slide - 0.1 and more.wheels_deg < a.help.wheels_deg * 0.95 and more.turned_handbrake < a.help.turned_handbrake * 0.9, "driving help (more)")
	# the player's graphics stay after another preset and after the aerial view, which sets the preset again
	g.aerial_open(Vector2(g.car.global_position.x, g.car.global_position.z))
	await frames(3)
	g.aerial_close()
	ok(g.traffic.max_cars == 12 and near(g.env.adjustment_brightness, 1.2), "graphics choices stay after the aerial view")
	await _older_rows()
	await _screen()
	# back to standard, tab by tab, as the player does it
	g._pause()
	await frames(3)
	m.show_screen("settings")
	for t in m.Rows.TABS.size():
		m._open_tab(t)
		m._reset_tab()
		await key(KEY_LEFT)
		await key(KEY_ENTER)
		ok(m.dialog.is_empty(), "back to standard answered")
		for r in m.Rows.rows(m.Rows.TABS[t], g, m):
			if r.has("def"):
				var v = r.get.call()
				ok(near(float(v), float(r.def), 0.06), "%s is back to standard (%s, not %s)" % [r.text, r.def, v])
	for k in PS.ALL: ok(PS.value(k) == PS.standard(k), "%s is standard again" % k)
	for k in Controls.ACTIONS: ok(Controls._saved_keys(k[0]) == null and Controls._saved_pad(k[0]) == null, "%s has its own inputs again" % k[0])
	await frames(3)
	m.resume()
	root.size = Vector2i(1600, 900)      # a headless screen has no size: "Back to standard" has left a tiny window
	await frames(3)
	var c := await all()
	show("standard again", a, c)
	for part in ["trees", "camera", "speeds", "gears", "turning", "words", "graphics", "weather"]:
		for k in a[part]:
			if k == "blocks": continue      # more tiles are loaded by now
			ok(near(a[part][k], c[part][k], 0.02) if a[part][k] is float else a[part][k] == c[part][k], "standard again: %s %s" % [part, k])
	ok(near(a.help.slide, c.help.slide, 0.05) and c.crash.tilt_deg < 0.01 and c.crash.buzz == 0.0, "standard again: help, shake, vibration")
	# what the next run must find
	for k in LEFT: put(k, LEFT[k])
	Controls.rebind_pad("horn", ["b", JOY_BUTTON_Y])
	Controls.rebind_pad("nos", ["a", JOY_AXIS_RIGHT_Y, -1.0])
	Controls.rebind("horn", KEY_O)
	FileAccess.open(KEPT, FileAccess.WRITE).store_string(JSON.stringify({"a": a, "b": b}))


func _again() -> void:
	for k in LEFT: ok(near(float(row(k).get.call()), float(LEFT[k]), 0.001), "kept: " + k)
	var was: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KEPT))
	var b := await all()
	show("", was.a, b)
	judge(was.a, b, "after a restart")
	ok(Controls.pad_name("horn") == "Y" and Controls.pad_name("camera") == "-" and Controls.key_name("horn") == "O" and Controls.pad_name("nos") == "R stick up", "kept: keys and buttons")
	await _button_works()


## The horn sounds with its new button and not with the old one: through Input, as a real gamepad.
func _button_works() -> void:
	for t in [[JOY_BUTTON_Y, true], [JOY_BUTTON_LEFT_STICK, false]]:
		var e := InputEventJoypadButton.new()
		e.button_index = t[0]
		e.pressed = true
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frames(2)
		ok(Input.is_action_pressed("horn") == t[1], "gamepad button %d and the horn: %s" % [t[0], t[1]])
		e = e.duplicate()
		e.pressed = false
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		await frames(2)


## The rows the game had before: each sets what it is for.
func _older_rows() -> void:
	for b in ["Master", "Music", "SFX", "Voices", "Ambience"]:
		put(b, 0.3)
		ok(near(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(b))), 0.3, 0.005), "volume of " + b)
	put("mute_unfocused", 0)
	ok(Settings.get_value("sound", "mute_unfocused") == false, "mute in the background")
	put("day_minutes", 0)
	ok(near(g.daynight.day_minutes, 12.0), "length of a day")
	put("hour", 18.5)
	ok(near(g.daynight.hour, 18.5, 0.05), "time of day")
	put("pedestrians", 0.0)
	await ticks(200)
	var none: int = g.pedestrians.walker_count()
	ok(none == 0, "nobody on the streets (%d)" % none)
	put("blood", 0)
	ok(not g.Weapons.blood_on(), "blood off")
	put("torch_battery", 1)
	ok(Settings.get_value("gameplay", "torch_battery") == true, "torch batteries")
	put("deadzone", 0.33)
	ok(near(InputMap.action_get_deadzone("steer_left"), 0.33), "dead zone")
	put("fps_limit", 3)
	ok(Engine.max_fps == 90, "frame limit")
	put("fps_limit", 0)
	ok(Engine.max_fps == 0, "no frame limit")
	put("stat_fps", 0)
	ok(not g.stats.visible, "frame rate hidden")
	for t in [["shadows", 1, func() -> bool: return near(g.sun.directional_shadow_max_distance, 110.0)], ["view", 1, func() -> bool: return near(g.load_r, 1350.0 * 0.75) and near(g.cam.far, 1350.0 * 0.75 + 200.0)],
			["reflections", 1, func() -> bool: return not g.env.ssr_enabled], ["scale", 1, func() -> bool: return near(root.scaling_3d_scale, 0.5)], ["preset", 0, func() -> bool: return g.quality == 0 and near(root.scaling_3d_scale, 0.5) and not g.env.ssr_enabled]]:
		put(t[0], t[1])
		ok(t[2].call(), "graphics row " + t[0])
	put("subtitles", 0)
	ok(not g.director.subtitles_on(), "subtitles off")
	g.missions.sub_now = {"speaker": "Sam", "text": "A line"}
	g.missions.ui.refresh_sub()
	ok(g.missions.ui.sub_lbl.text == "", "no words on the screen")
	put("subtitles", 1)
	put("subtitle_size", 2)
	ok(g.missions.ui.sub_lbl.get_theme_font_size("normal_font_size") == 30, "large subtitles at once")
	g.missions.sub_now = {}
	g.missions.ui.refresh_sub()
	put("still_menu", 1)
	ok(m.view.still, "still menu picture")
	put("random_start", 1)
	ok(Settings.cfg().get_value("gameplay", "random_start") == true, "always somewhere random")


## The screen itself: every row moves with the arrow keys, says something else then, and nothing is marked as not working;
## new keys and buttons; the 15 seconds.
func _screen() -> void:
	for k in LEFT: put(k, PS.standard(k) if PS.ALL.has(k) else 0)
	put("brightness", 1.0)
	g._pause()
	await frames(3)
	m.show_screen("settings")
	var n := 0
	for t in m.Rows.TABS.size():
		m._open_tab(t)
		for i in m._rows.size():
			var r: Dictionary = m._rows[i]
			ok(not r.has("planned") and not String(r.help).contains("lanned"), "%s is not a promise" % r.text)
			if not r.type in ["choice", "slider"] or r.id in ["mode", "resolution"]: continue
			n += 1
			m._parts["row_%d" % i].grab_focus()
			var was := String(m._parts["row_%d" % i].d.value)
			var v = r.get.call()
			var way := KEY_LEFT if r.type == "slider" and float(v) >= r.hi - 0.001 else KEY_RIGHT
			await key(way)
			ok(String(m._parts["row_%d" % i].d.value) != was, "%s moves with the arrows (%s)" % [r.text, was])
			await key(KEY_LEFT if way == KEY_RIGHT else KEY_RIGHT)
			ok(String(m._parts["row_%d" % i].d.value) == was, "%s comes back to %s (%s)" % [r.text, was, m._parts["row_%d" % i].d.value])
	print("ROWS moved with the keys: ", n)
	# keys and buttons
	m._open_tab(m.Rows.TABS.find("Controls"))
	await _ask_for("horn")
	await pad(JOY_BUTTON_X)
	ok(m.dialog.has("text") and String(m.dialog.text).contains("Nitrous") and Controls.pad_name("horn") == "L stick press", "a button in use is asked about first: " + String(m.dialog.get("text", "")))
	ok(String(m.focused().name) == "say_1", "and the harmless answer has the focus")
	await key(KEY_ENTER)
	ok(Controls.pad_name("horn") == "L stick press" and Controls.pad_name("nos") == "X", "left as it was")
	await _ask_for("horn")
	await pad(JOY_BUTTON_X)
	await pad(JOY_BUTTON_DPAD_LEFT)
	await pad(JOY_BUTTON_A)
	ok(Controls.pad_name("horn") == "X" and Controls.pad_name("nos") == "-" and Controls.pad_name("interact") == "X", "taken from the nitrous, not from what is only on foot")
	await _ask_for("gear_up")
	await _axis(JOY_AXIS_RIGHT_Y, -1.0)
	ok(Controls.pad_name("gear_up") == "R stick up" and m.dialog.is_empty(), "a stick as a button, nothing asked: " + Controls.pad_name("gear_up"))
	await _axis(JOY_AXIS_RIGHT_Y, 0.0)
	await _ask_for("gear_down")
	await pad(JOY_BUTTON_START)
	ok(m.rebinding == "" and Controls.pad_name("gear_down") == "-" and m.screen == "settings", "Menu on the gamepad keeps the old one")
	await _ask_for("gear_down")
	await key(KEY_H)
	ok(m.dialog.has("text") and String(m.dialog.text).contains("Horn"), "a key in use is asked about first")
	await key(KEY_ESCAPE)
	ok(m.dialog.is_empty() and Controls.key_name("horn") == "H" and Controls.key_name("gear_down") == "Z", "Esc leaves it")
	await _ask_for("pause")
	await pad(JOY_BUTTON_A)
	ok(Controls.pad_name("pause") == "Menu", "Pause cannot take the button the menus need")
	await _ask_for("pause")
	await key(KEY_ENTER)
	ok(Controls.key_name("pause") == "Escape" and m.rebinding == "", "nor the key")
	# the 15 seconds: not in the file until it is kept, back by itself, kept when told
	m._open_tab(0)
	var file := func() -> String:
		var c := ConfigFile.new()
		c.load(Settings.PATH)
		return String(c.get_value("display", "resolution"))
	m._step_row(1, 1)
	await frames(2)
	ok(m.dialog.has("until") and Settings.get_value("display", "resolution") == "1920x1080" and file.call() == "1600x900", "a new window size: asked, and not in the file yet (%s)" % file.call())
	var secs := int(m.dialog.get("until", 0)) - Time.get_ticks_msec()
	ok(secs > 14000 and secs <= 15000, "with 15 seconds (%d ms)" % secs)
	ok(String(m.focused().name) == "say_0", "Keep it has the focus")
	m.dialog.until = Time.get_ticks_msec() - 1
	await frames(3)
	ok(m.dialog.is_empty() and Settings.get_value("display", "resolution") == "1600x900" and file.call() == "1600x900", "back by itself")
	m._step_row(1, 1)
	await frames(2)
	await key(KEY_ENTER)
	ok(m.dialog.is_empty() and file.call() == "1920x1080", "Keep it keeps it")
	root.size = Vector2i(1600, 900)
	await frames(3)
	m._step_row(0, 1)
	await frames(2)
	ok(m.dialog.has("until") and int(Settings.get_value("display", "mode")) == 1, "full screen asks too")
	await key(KEY_ESCAPE)
	ok(m.dialog.is_empty() and int(Settings.get_value("display", "mode")) == 0, "Esc goes back")
	root.size = Vector2i(1600, 900)
	await frames(3)
	m.resume()
	await frames(3)
	for k in LEFT: put(k, LEFT[k])


func _ask_for(id: String) -> void:
	for i in m._rows.size():
		if m._rows[i].id == id:
			m._parts["row_%d" % i].grab_focus()
			await key(KEY_ENTER)
			ok(m.rebinding == id, "waiting for a key for " + id)


func _axis(ax: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = ax
	e.axis_value = v
	root.push_input(e)
	await frames(2)
