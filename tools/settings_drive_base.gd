extends SceneTree
## Does the game with standard settings drive and look as it did before the settings were added? This drives the car, the
## camera and the walker through the same moves on a flat slab high over the map and prints every figure in full. Run it
## with the scripts of 2.2.0 and with the new ones and compare the two outputs (they must be the same text):
##   godot --headless --fixed-fps 60 --path . --script res://tools/settings_drive_base.gd -- --out=<file>

var g: Node3D
var pad: StaticBody3D
var out := PackedStringArray()


func _initialize() -> void:
	_run.call_deferred()


func say(name: String, vals: Array) -> void:
	var t := PackedStringArray()
	for v in vals: t.append("%.6f" % float(v))
	out.append(name + " " + " ".join(t))


func ticks(n: int) -> void:
	for i in n: await physics_frame


func _run() -> void:
	seed(1)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 3: await process_frame
	g._start(0)
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 140000: await process_frame
	print("LOADED ", not g.waiting_spawn, " in ", Time.get_ticks_msec() - t0, " ms")
	g.traffic.clear()
	g.traffic.set_physics_process(false)
	pad = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(3000, 2, 3000)
	cs.shape = b
	pad.add_child(cs)
	pad.collision_layer = g.Layers.WORLD
	pad.collision_mask = g.Layers.STATIC_MASK
	g.add_child(pad)
	var at: Vector3 = g.car.global_position
	at.y = 600.0
	pad.global_position = at - Vector3(0, 1.0, 0)
	for style in ["civic", "wedge"]:
		g.car.set_style(style)
		g.car.place(at + Vector3(0, 0.1, 0), Vector3.FORWARD)
		await ticks(120)
		for part in [["accelerate", 420], ["steer_left", 90], ["handbrake", 60], ["steer_right", 120], ["brake", 200]]:
			Input.action_press(part[0])
			if part[0] in ["steer_left", "steer_right"]: Input.action_press("accelerate")
			await ticks(part[1])
			Input.action_release(part[0])
			Input.action_release("accelerate")
			var c: Car = g.car
			say(style + " " + part[0], [c.global_position.x - at.x, c.global_position.z - at.z, c.linear_velocity.x, c.linear_velocity.z, c.angular_velocity.y, c.steer_angle, c.gear, c.rpm])
			g._snap_camera()
			say(style + " camera", [g.cam.fov, g.cam.global_position.x - at.x, g.cam.global_position.y - at.y, g.cam.global_position.z - at.z])
	for mode in 3:
		g.car.place(at + Vector3(0, 0.1, 0), Vector3.FORWARD)
		await ticks(120)
		g.cam_mode = mode
		g._snap_camera()
		g._update_hud()
		say("view %d" % mode, [g.cam.fov, g.cam.global_position.x - at.x, g.cam.global_position.y - at.y, g.cam.global_position.z - at.z, g.cam.far])
	g.cam_mode = 0
	g.car.linear_velocity = Vector3(0, 0, -20)
	g._update_hud()
	out.append("speed %s" % g.speed_lbl.text)
	var tu = load("res://scripts/tuning_ui.gd")
	out.append(tu.rolling_text(g.car.spec, null))
	say("graphics", [g.load_r, g.unload_r, g.env.fog_depth_begin, g.env.fog_depth_end, g.sun.directional_shadow_max_distance, g.env.adjustment_brightness, g.traffic.max_cars, root.msaa_3d, root.scaling_3d_scale,
		root.scaling_3d_mode, int(g.env.ssr_enabled), Engine.max_fps, root.content_scale_factor])
	for t in g.tiles.values():
		for c in (t.node.get_node("Plants").get_children() if t.get("node") != null and t.node.has_node("Plants") else []):
			if (c.name as String).begins_with("Far_"):
				say("trees", [c.visibility_range_begin, c.visibility_range_end])
				break
		if out[-1].begins_with("trees"): break
	# on foot
	g.car_entry.start_on_foot(at + Vector3(20, 0.05, 0), 0.0)
	await ticks(60)
	for part in [["", 60], ["sprint", 90]]:
		Input.action_press("move_forward")
		if part[0] != "": Input.action_press(part[0])
		await ticks(part[1])
		var p: CharacterBody3D = g.player
		say("walk " + part[0], [p.global_position.x - at.x, p.global_position.z - at.z, p.velocity.length(), g.player.arm.spring_length, p.mouse_sens, p.stick_sens])
		Input.action_release("move_forward")
		Input.action_release("sprint")
	Input.action_press("look_right")
	await ticks(60)
	Input.action_release("look_right")
	g._snap_camera()
	say("look", [g.player.yaw, g.cam.fov])
	for k in g.Controls.ACTIONS:
		if not k[0] in ["gear_up", "gear_down"]: out.append("%s %s" % [k[0], InputMap.action_get_events(k[0]).map(func(e) -> String: return e.as_text())])
	var text := "\n".join(out) + "\n"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): FileAccess.open(a.substr(6), FileAccess.WRITE).store_string(text)
	print(text)
	quit()
