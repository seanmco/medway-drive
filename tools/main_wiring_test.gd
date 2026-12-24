extends SceneTree
## Is 2.1 joined up in main.gd? Loads the game to its start menu (no spawn, no driving) and checks the hook-up.
## Run: godot --headless --path . --quit-after 6000 --script res://tools/main_wiring_test.gd
## With `-- --tough-police` it turns main.gd's tougher_police on first and checks that joined up too (docs/INTEGRATE_2_2.md).
## Set APPDATA to an empty folder first to leave the player's settings and saves alone.

var bad := 0


func check(n: String, ok: bool, d := "") -> void:
	if not ok:
		bad += 1
	print("TEST wiring_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var tough := "--tough-police" in OS.get_cmdline_user_args()
	load("res://scripts/main.gd").tougher_police = tough
	var g: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	var missing := []
	for k in ["tuning", "boost_hud", "time_trials", "night_meet", "speed_cameras", "car_weapons", "car_aim", "gun_hud",
			"audio"] + (["police_armed", "police_heli", "roadblocks"] if tough else []):
		if g.get(k) == null:
			missing.append(k)
	check("made", missing.is_empty(), str(missing))
	if not missing.is_empty():
		quit(1)
		return
	check("hook_traffic", g.traffic.get("blocks") == g.roadblocks)
	check("hook_police", g.police.get("armed") == g.police_armed and g.police.get("heli") == g.police_heli)
	check("police_as_planned", (g.roadblocks != null) == tough and (g.police_armed != null) == tough and (g.police_heli != null) == tough)
	check("hook_tyres", g.car.get("tyres") is Object)
	check("gauge_car", g.boost_hud.car == g.car)
	# the story's HUD fills the window, or its money is off the screen and its objective hangs over the left edge
	var ui: Control = null
	for n in g.find_children("*", "Control", true, false):
		if n.get_script() == load("res://scripts/mission_ui.gd"):
			ui = n
	check("story_hud_fills_window", ui != null and ui.size.x > 0.0 and ui.size.is_equal_approx(g.get_viewport().get_visible_rect().size), str(ui.size) if ui != null else "none")
	check("version", str(ProjectSettings.get_setting("application/config/version")) == "2.1.0")
	# the picker: every listed car but the patrol car and the 1.x hatch
	var names := {}
	for ob in g.menu.find_children("", "OptionButton", true, false):
		for i in ob.item_count:
			names[ob.get_item_text(i)] = true
	var short := []
	for k in CarModel.STYLES:
		var want: bool = k != "hatch" and not CarModel.STYLES[k].get("unlisted", false)
		if names.has(CarModel.STYLES[k].name) != want:
			short.append(k)
	check("picker", short.is_empty(), str(short))
	# menus and modes
	check("no_gun_in_menu", not g.guns_allowed())
	g._story_mode_2_1(true)
	check("story_mode", not g.tuning.free_enabled and g.night_meet.story and g.speed_cameras.story)
	g._story_mode_2_1(false)
	check("free_mode", g.tuning.free_enabled and not g.night_meet.story and not g.speed_cameras.story)
	# at the wheel, held still at a place with no tiles asked for
	g.set_process(false)
	g.playing = true
	g.car_entry.start_in_car()
	check("gun_at_the_wheel", g.guns_allowed())
	var md = Car.Mods.new()
	md.nos_capacity = 14.0
	md.nos_remaining = 14.0
	md.weapons = {"gun": 2}
	g.car.set_mods(md)
	check("armed", g.car_weapons.is_armed())
	g._aim_guns(0.016)
	check("gun_hud", g.car_aim.active and g.gun_hud.visible)
	g.tuning.is_open = true
	g._aim_guns(0.016)
	check("gun_off_in_menu", not g.guns_allowed() and not g.car_aim.active and not g.gun_hud.visible)
	g.tuning.is_open = false
	# the gauge goes with the car: away on foot, back at the wheel
	g.car_entry.start_on_foot(g.car.global_position + Vector3(3, 0, 0), 0.0)
	g._update_hud()
	var gone: bool = g.boost_hud.car == null and not g.boost_hud.visible
	g.car_entry.start_in_car()
	g._update_hud()
	check("gauge_on_foot", gone and g.boost_hud.car == g.car)
	# the view widens while the gas flows
	g._update_camera(10.0)
	var f0: float = g.cam.fov
	g.car.nos_active = true
	for i in 60:
		g._update_camera(1.0 / 60.0)
	var f1: float = g.cam.fov
	g.car.nos_active = false
	for i in 240:
		g._update_camera(1.0 / 60.0)
	check("fov", f1 > f0 + 9.0 and absf(g.cam.fov - f0) < 0.5, "%.1f, %.1f, %.1f" % [f0, f1, g.cam.fov])
	# warnings
	var seen := []
	if tough:
		g.roadblocks.block_warning.emit("strip", 150.0, Vector3.ZERO)
		seen.append(g.msg_lbl.text)
		var yelp: bool = g._yelp != null and g._yelp.playing
		g.roadblocks.block_warning.emit("block", 150.0, Vector3.ZERO)
		seen.append(g.msg_lbl.text)
		g.police_armed.officer_shout.emit(Vector3.ZERO, "armed_police")
		seen.append(g.msg_lbl.text)
		check("warnings", yelp and seen[0].contains("spikes") and seen[1].contains("Roadblock") and seen[2].contains("Armed police"), str(seen))
	g.weapons.player_hit.emit(20.0, 60.0)
	check("hit_warning", g.msg_lbl.text.contains("60"), g.msg_lbl.text)
	# going down ends the chase; the menu puts everything away
	g.wanted.set_level(4)
	g.weapons.player_hp = 5.0
	g._on_player_down()
	check("down_ends_chase", int(g.wanted.level) == 0 and float(g.weapons.player_hp) > 5.0)
	g._show_menu()
	check("menu", not g.playing and g.menu.visible)
	g.big_map.visible = true
	g.big_map.queue_redraw()
	for i in 3:
		await process_frame
	g.big_map.visible = false
	print("TEST main_wiring %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:      # quitting with a tile still on a worker crashes the engine
		g._pump_collision()
		await process_frame
	quit(1 if bad > 0 else 0)
