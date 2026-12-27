extends SceneTree
## Leaving the game from the menu, as the player does it. In a window (the town behind the menu only loads in one), own APPDATA:
##   godot --path . --position -4000,100 --script res://tools/menu_exit_test.gd -- --when=menu|loading|play
## menu: Exit game while Rochester is being built. loading: the window's close button while a place loads. play: Esc, Exit game,
## "Save and leave". The program must end by itself with code 0; for play the save must hold the place.

const Shots = preload("res://tools/menu_shots.gd")
const SaveGame = preload("res://scripts/savegame.gd")


func _initialize() -> void:
	_run.call_deferred()


func _press(k: int) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = down
		root.push_input(e)
	await process_frame
	await process_frame


func _run() -> void:
	var when := "menu"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--when="): when = a.substr(7)
	AudioServer.set_bus_mute(0, true)
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.position = Vector2i(-4000, 100)          # the engine opens it on the screen, whatever --position says
	var g: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	var s := GDScript.new()
	s.source_code = Shots.GAME
	s.reload()
	g.set_script(s)
	root.add_child(g)
	root.position = Vector2i(-4000, 100)
	var m = g.menus
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 6000: await process_frame      # the town is begun after 3 s
	match when:
		"menu":
			print("tiles being made: ", g.building)
			await _press(KEY_UP)
			print("focus on ", m.focused().name)
			_leaving()
			await _press(KEY_ENTER)
		"loading":
			m.start_at(4)
			t0 = Time.get_ticks_msec()
			while Time.get_ticks_msec() - t0 < 1500: await process_frame
			print("tiles being made: ", g.building, " loading ", g.waiting_spawn)
			_leaving()
			g._exit_game()
		"play":
			m.start_at(4)
			while g.waiting_spawn: await process_frame
			for i in 60: await process_frame
			await _press(KEY_ESCAPE)
			await _press(KEY_UP)
			await _press(KEY_ENTER)
			print("asked: ", m.dialog.get("title"), "  focus on ", m.dialog.buttons[int(String(m.focused().name).trim_prefix("say_"))][0])
			_leaving()
			await _press(KEY_ENTER)
			print("saved at ", SaveGame.load_data().place)


func _leaving() -> void:
	print("LEAVING ", Time.get_unix_time_from_system())
