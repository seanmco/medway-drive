extends SceneTree
## Pictures and pixel measurements of the settings that can only be judged by eye, windowed and off the screen, with an
## APPDATA of its own:  godot --path . --position -4000,100 --resolution 1600x900 --max-fps 15
##   --script res://tools/menu_settings_shots.gd -- --out=<folder> [--only=tabs,big,play]
## It never puts the player on foot and never fits a gun: both would take hold of the real mouse.

const Settings = preload("res://scripts/settings.gd")
const PS = preload("res://scripts/play_settings.gd")
var out := ""
var only := PackedStringArray()
var g: Node3D
var m: CanvasLayer
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(what: bool, name: String) -> void:
	print("ok   " if what else "FAIL ", name)
	if not what: bad += 1


func picture(frames := 6) -> Image:
	for i in frames: await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func shot(name: String, frames := 6) -> Image:
	var im := await picture(frames)
	im.save_jpg(out + "/" + name + ".jpg", 0.92)
	return im


func want(n: String) -> bool:
	return only.is_empty() or n in only


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--only="): only = a.substr(7).split(",")
	root.position = Vector2i(-4000, 100)
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	AudioServer.set_bus_mute(0, true)
	Settings.cfg().clear()
	Settings._upgrade(false)
	Settings.set_value("display", "resolution", "as it is")      # main.gd then leaves the window where it is, off the screen
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	Settings.cfg().set_value("display", "resolution", "1600x900")
	m = g.menus
	root.position = Vector2i(-4000, 100)          # the engine moves a window it is told to open there back onto the screen
	await process_frame
	print("WINDOW at ", root.position, " size ", root.size)
	if want("tabs") or want("big"):
		var t0 := Time.get_ticks_msec()
		while not m.view.ready_now and Time.get_ticks_msec() - t0 < 110000: await process_frame
		for i in 30: await process_frame
		m.show_screen("settings")
	if want("tabs"): await _tabs("")
	if want("big"):
		PS.put("big_text", 3, g)
		m.Look.text_k = PS.MENU_TEXT_K[3]
		m.redraw()
		await _tabs("_big")
		m.open_start()
		await shot("start_big", 10)
		PS.put("big_text", 0, g)
		m.Look.text_k = 1.0
	if want("play"): await _play()
	print("SHOTS done, %d failed" % bad)
	quit(1 if bad > 0 else 0)


func _tabs(tag: String) -> void:
	for i in m.Rows.TABS.size():
		m._open_tab(i)
		m._enter_rows()
		await shot("tab_%d%s" % [i, tag])
		if m.Rows.TABS[i] == "Controls":
			m.rebinding = "horn"
			m._new_input(["b", JOY_BUTTON_X], "X")
			await shot("ask_button" + tag)
			m.back()
		m._parts["tab_%d" % i].grab_focus()


## What an eye without green cones sees of a colour (Machado and others 2009, linear light).
static func seen(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(0.367322 * l.r + 0.860646 * l.g - 0.227968 * l.b, 0.280085 * l.r + 0.672501 * l.g + 0.047413 * l.b, -0.01182 * l.r + 0.04294 * l.g + 0.968881 * l.b)


static func apart(a: Color, b: Color) -> float:
	var x := seen(a).clamp(Vector3.ZERO, Vector3.ONE)
	var y := seen(b).clamp(Vector3.ZERO, Vector3.ONE)
	var s := func(v: Vector3) -> Vector3: return Vector3(pow(v.x, 0.4545), pow(v.y, 0.4545), pow(v.z, 0.4545))
	return (s.call(x) as Vector3).distance_to(s.call(y))


func _play() -> void:
	m.set_play_hour(13.0)
	m.start_at(0)
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 140000: await process_frame
	for i in 40: await process_frame
	await shot("play_standard")
	# trees: what each choice draws, from over the car towards the tile with the most trees, with nothing else moving
	var most := 0
	var to := Vector3.ZERO
	for t in g.tiles.values():
		var n := 0
		var mid := Vector3.ZERO
		for c in (t.node.get_node("Plants").get_children() if t.get("node") != null and is_instance_valid(t.node) and t.node.has_node("Plants") else []):
			if (c.name as String).begins_with("Far_") and c.global_position.distance_to(g.car.global_position) < 900.0:
				n += c.multimesh.instance_count
				mid += c.global_position * c.multimesh.instance_count
		if n > most:
			most = n
			to = mid / n
	g.set_process(false)
	g.traffic.set_physics_process(false)
	g.pedestrians.set_density(0.0)
	var dir: Vector3 = (to - g.car.global_position) * Vector3(1, 0, 1)
	g.cam.look_at_from_position(to - dir.normalized() * 550.0 + Vector3(0, 90, 0), to)
	var tri := []
	for i in 3:
		PS.put("trees", i, g)
		await picture(25)
		tri.append(int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
		print("M trees %s: %d triangles a frame, %d trees in that tile" % [["nearer", "standard", "further"][i], tri[i], most])
		await shot("trees_%d" % i, 2)
	ok(tri[0] < tri[1] and tri[1] < tri[2], "more trees with their leaves are drawn the further it is set")
	PS.put("trees", 1, g)
	g.set_process(true)
	# subtitles: how dark it is behind the words
	g.missions._subs = [["Mags", "Mind the bridge, it's all roadworks from Strood to Frindsbury.", 600.0]]
	g.missions._next_sub()
	var dark := []
	for i in 3:
		PS.put("sub_back", i, g)
		g.missions.ui.refresh_sub()
		var im := await shot("subtitle_%d" % i)
		var r: Rect2 = g.missions.ui.sub_lbl.get_global_rect()
		var sum := 0.0
		var cnt := 0
		for x in range(int(r.get_center().x) - 200, int(r.get_center().x) + 200, 3):
			sum += im.get_pixel(x, int(r.position.y) + 3).get_luminance()
			cnt += 1
		dark.append(sum / cnt)
	print("M light just over the words: none %.3f, light %.3f, dark %.3f" % dark)
	ok(dark[1] < dark[0] * 0.75 and dark[2] < dark[1] * 0.5, "the band behind the subtitles gets darker")
	# larger text with everything that changes what the gauges say
	PS.put("kmh", true, g)
	PS.put("manual", true, g)
	PS.put("big_text", 1, g)
	g._update_hud()
	var big := await shot("play_big")
	ok(big.get_size() == Vector2i(1600, 900), "the picture keeps its size with larger text: %s" % big.get_size())
	ok(g.speed_lbl.get_global_rect().end.x <= root.get_visible_rect().size.x, "the speed stays on the screen")
	for k in ["kmh", "manual", "big_text", "sub_back"]: PS.put(k, PS.standard(k), g)
	g.missions._next_sub()
	# colours: pairs the maps and the gauges use, as they arrive on the screen, seen without green cones
	var layer := CanvasLayer.new()
	layer.layer = 50
	g.add_child(layer)
	var pairs := [["red and green", Color("#d03030"), Color("#3f8a3a")], ["boost gauge hot and warm", Color(1.0, 0.25, 0.15), Color(1.0, 0.7, 0.2)], ["money green and gold", Color(0.55, 0.95, 0.6), Color(1.0, 0.82, 0.25)]]
	for i in pairs.size() * 2:
		var c := ColorRect.new()
		c.color = pairs[i / 2][1 + i % 2]
		c.position = Vector2(500 + (i % 2) * 120, 200 + (i / 2) * 120)
		c.size = Vector2(100, 100)
		layer.add_child(c)
	var before := await shot("colours_off")
	PS.put("colours", 2, g)
	var after := await shot("colours_green_weak")
	for i in pairs.size():
		var at := Vector2i(550, 250 + i * 120)
		var x := apart(before.get_pixelv(at), before.get_pixelv(at + Vector2i(120, 0)))
		var y := apart(after.get_pixelv(at), after.get_pixelv(at + Vector2i(120, 0)))
		print("M %s, for a green-weak eye: %.3f apart -> %.3f" % [pairs[i][0], x, y])
		if i == 0: ok(y > x * 1.4, "red and green are further apart")
	PS.put("colours", 0, g)
	var back := await picture()
	ok(back.get_pixelv(Vector2i(550, 250)).is_equal_approx(before.get_pixelv(Vector2i(550, 250))), "colours as they were when it is off")
	layer.queue_free()
