extends SceneTree
## Pictures of the menu, windowed: godot --path . --position -4000,100 --resolution 1600x900 --max-fps 15
##   --script res://tools/menu_shots.gd -- --out=<folder> [--size=1600x900] [--only=start,car,place,settings,load,random,pause] [--still]
## --still also takes the picture behind the menu that is shown while the town is built (assets/menu/night.jpg).
## Uses its own save (give it its own APPDATA).

const SaveGame = preload("res://scripts/savegame.gd")
const Settings = preload("res://scripts/settings.gd")
## The game as it is, but it leaves the window where it was put.
const GAME := "extends \"res://scripts/main.gd\"\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\n"
var out := ""
var m: CanvasLayer
var g: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String, frames := 8) -> void:
	for i in frames: await process_frame
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	im.save_jpg(out + "/" + name + ".jpg", 0.93)
	print("SHOT ", name, " ", im.get_size())
	for id in m._parts:
		var c = m._parts[id]
		if c is BaseButton and not c.cut.is_empty(): print("CUT ", name, " ", id, " ", c.cut)


func _run() -> void:
	var size := Vector2i(1600, 900)
	var only := PackedStringArray()
	var still := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		if a.begins_with("--size="): size = Vector2i(int(a.substr(7).get_slice("x", 0)), int(a.substr(7).get_slice("x", 1)))
		if a.begins_with("--only="): only = a.substr(7).split(",")
		if a == "--still": still = true
	AudioServer.set_bus_mute(0, true)
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.position = Vector2i(-4000, 100)          # the engine opens it on the screen, whatever --position says
	Settings.set_value("display", "resolution", "%dx%d" % [size.x, size.y])
	var d := SaveGame.fresh()
	d.place = {"x": -1806.1, "y": 6.0, "z": 143.7, "yaw": 0.0, "name": "Rochester"}
	d.hour = 21.25
	d.money = 1250
	d.saved_at = Time.get_datetime_string_from_system()
	SaveGame.save_data(d)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g.set_script(s)
	root.add_child(g)
	root.size = size
	root.position = Vector2i(-4000, 100)
	m = g.menus
	var want := func(n: String) -> bool: return only.is_empty() or n in only
	var tag := "" if size.x == 1600 else "_%d" % size.x
	if want.call("start") or want.call("place") or want.call("settings") or still:
		var t0 := Time.get_ticks_msec()
		while not m.view.ready_now and Time.get_ticks_msec() - t0 < 110000: await process_frame
		print("VIEW ready ", m.view.ready_now, " ", Time.get_ticks_msec() - t0)
		for i in 40: await process_frame
	if still:             # from where the camera sets off, with the bridge empty
		m.root.visible = false
		m.view.still = true
		m.view._t = 0.0
		for c in m.view._cars:
			c[3] = 280.0
			c[4] = 0.0
		await _shot("night")
		for i in m.view._cars.size():
			m.view._cars[i][3] = i * 71.0
			m.view._cars[i][4] = 11.0
		m.view.still = false
		m.root.visible = true
	if want.call("start"): await _shot("1_start" + tag, 12)
	if want.call("place") or want.call("car"):
		m.show_screen("car")
		var t1 := Time.get_ticks_msec()
		while m.Showroom.small.size() < m.Cars.styles().size() and Time.get_ticks_msec() - t1 < 40000: await process_frame
		m.showroom.turning = false
		m.showroom.spin.rotation.y = -0.62
		if want.call("car"):
			await _shot("2_car" + tag, 20)
			if tag == "":
				for v in [["wedge", 0], ["van", 0], ["mini", 5], ["executive", 2]]:
					m._choose_car(v[0]); m._choose_paint(v[1]); m._parts["thumb_" + v[0]].grab_focus()
					await _shot("2_car_" + v[0], 12)
				m._choose_car("civic"); m._choose_paint(0)
		if want.call("place"):
			m.show_screen("place")
			await _shot("3_place" + tag, 14)
	if want.call("settings"):
		m.open_start()
		m.show_screen("settings")
		for i in m.Rows.TABS.size():
			m._open_tab(i)
			if i == 0: m._parts["row_5"].grab_focus()
			else: m._enter_rows()
			await _shot("4_settings_%d" % i + tag if i > 0 else "4_settings" + tag)
			m._parts["tab_%d" % i].grab_focus()
		m.open_start()
		m.show_screen("story")
		await _shot("6_story" + tag)
		m.open_start()
		m.show_screen("credits")
		await _shot("7_credits" + tag)
	if want.call("random"):
		m.view.kept_hour = 16.0
		m.start_random()
		await _shot("9_random_loading" + tag, 20)
		var t4 := Time.get_ticks_msec()
		while g.waiting_spawn and Time.get_ticks_msec() - t4 < 110000: await process_frame
		await _shot("9_random_arrival" + tag, 10)
		g._show_menu()
	if want.call("load"):
		for i in [1, 3]:
			m.view.kept_hour = 13.0
			m.start_at(i)
			await _shot("8_loading_%d" % i + tag, 25)
			var t3 := Time.get_ticks_msec()
			while g.waiting_spawn and Time.get_ticks_msec() - t3 < 110000: await process_frame
			await _shot("8_arrival_%d" % i + tag, 10)
			g._show_menu()
	if want.call("pause"):
		m.view.kept_hour = 20.7
		m.view._kept_frozen = true
		m.start_at(0)
		var t2 := Time.get_ticks_msec()
		while g.waiting_spawn and Time.get_ticks_msec() - t2 < 110000: await process_frame
		for i in 60: await process_frame
		g._pause()
		await _shot("5_pause" + tag, 14)
		m._parts["exit"].pressed.emit()
		await _shot("5_pause_ask" + tag, 10)
	print("DONE")
	m.exit_game()