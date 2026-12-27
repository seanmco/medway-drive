extends SceneTree
## How long the start menu takes, for this game and for an older main.gd beside it (--old: scenes/main_220.tscn).
##   godot --path . --position -4000,100 --resolution 1600x900 --script res://tools/menu_speed.gd -- --quality=2 [--old] [--place=0] [--stay=6]
## No frame cap, own APPDATA, nothing else running. Prints one SPEED line:
##   menu    ms from the start of the program to the first frame drawn with the menu up and something chosen
##   fps     frames a second at the menu in the first `stay` seconds, and the longest frame
##   live    ms until the live town has replaced the still picture (new menu), and the frame rate from then (--live)
##   drive   ms from choosing the place to the frame in which the car can be driven

const TIMES := "var _tm := 0\nfunc _tick_ms(n: String) -> void:\n\tprint(\"STAGE %s %d\" % [n, Time.get_ticks_msec()])\nfunc _setup_world(m) -> void:\n\t_tick_ms(\"world from\")\n\tsuper(m)\nfunc _setup_ui() -> void:\n\t_tick_ms(\"ui from\")\n\tsuper()\n\t_tick_ms(\"ui to\")\nfunc _warm_props() -> void:\n\t_tick_ms(\"props from\")\n\tsuper()\nfunc _setup_story() -> void:\n\t_tick_ms(\"story from\")\n\tsuper()\n\t_tick_ms(\"story to\")\n"
const PATCH := "extends \"%s\"\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\n"


func _initialize() -> void:
	_run.call_deferred()


func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a == "--" + k: return "1"
		if a.begins_with("--%s=" % k): return a.substr(k.length() + 3)
	return d


func _frames(seconds: float) -> Array:
	var worst := 0
	var n := 0
	var t0 := Time.get_ticks_usec()
	var was := t0
	while Time.get_ticks_usec() - t0 < seconds * 1000000.0:
		await process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - was)
		was = now
		n += 1
	return [n * 1000000.0 / (was - t0), worst / 1000.0]


var beat := 0
var game: Node = null

## A run that stands still says where, instead of only never ending.
func _watch() -> void:
	var was := -1
	var still := 0
	while true:
		OS.delay_msec(1000)
		still = still + 1 if beat == was else 0
		was = beat
		if still == 25 and game != null:
			print("STUCK workers ", game._phase, " last stage ", game.stage_us.keys(), " warm-up step ", game.warmup._step, " models left ", game.warmup._model_paths, " styles ", game.warmup._styles, " tiles ", game.tiles.keys(), " playing ", game.playing, " waiting ", game.waiting_spawn, " note ", game.get_meta("at", ""))
			OS.delay_msec(500)
			OS.kill(OS.get_process_id())


func _run() -> void:
	var old := _arg("old") != ""
	AudioServer.set_bus_mute(0, true)
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.position = Vector2i(-4000, 100)          # the engine opens it on the screen, whatever --position says
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var t0 := Time.get_ticks_msec()
	var g: Node3D = (load("res://scenes/main_220.tscn" if old else "res://scenes/main.tscn") as PackedScene).instantiate()
	var s := GDScript.new()
	s.source_code = PATCH % ("res://scripts/main_220.gd" if old else "res://scripts/main.gd")
	if _arg("stages") != "": s.source_code += TIMES
	s.reload()
	g.set_script(s)
	game = g
	process_frame.connect(func() -> void: beat += 1)
	var th := Thread.new()
	th.start(_watch)
	set_meta("th", th)
	root.add_child(g)
	root.position = Vector2i(-4000, 100)
	while not g.menu.visible or root.gui_get_focus_owner() == null: await process_frame
	await RenderingServer.frame_post_draw
	var up := Time.get_ticks_msec()
	if _arg("workers") != "" and not old: g.menus.view.workers = int(_arg("workers"))
	var f: Array = await _frames(float(_arg("stay", "6")))
	if _arg("car") != "" and not old:        # as a player does it: the cars, then the places
		g.menus.show_screen("car")
		await _frames(float(_arg("car")) - 1.0)
		g.menus.show_screen("place")
		await _frames(1.0)
	elif _arg("car") != "": await _frames(float(_arg("car")))
	print("AT CHOICE tiles %d building %d models %d" % [g.tiles.size(), g.building, g.model_jobs])
	var live := ""
	if not old and _arg("live") != "":
		while (not g.menus.view.ready_now or g.menus.back_still.modulate.a > 0.0) and not g.menus._keep_still: await process_frame
		var lt := Time.get_ticks_msec()
		var lf: Array = await _frames(5.0)
		live = "live %d fps_live %.0f worst_live %.0f still_kept %s" % [lt - up, lf[0], lf[1], g.menus._keep_still]
	var mem0 := Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0
	var t1 := Time.get_ticks_msec()
	g._start(int(_arg("place", "0")))
	var ready_at := 0
	while g.waiting_spawn:
		await process_frame
		if ready_at == 0 and g.warmup._tiles_in: ready_at = Time.get_ticks_msec() - t1
	print("TILES IN ", ready_at)
	await RenderingServer.frame_post_draw
	var drive := Time.get_ticks_msec() - t1
	var t2 := Time.get_ticks_msec()
	while _arg("live") != "" and (g.jobs > 0 or g.model_jobs > 0 or Time.get_ticks_msec() - t2 < 3000) and Time.get_ticks_msec() - t2 < 40000: await process_frame
	var pf: Array = await _frames(3.0)
	print("SPEED old=%s quality=%d place=%s load %d menu %d fps %.0f worst %.0f %s drive %d video_menu %.0f video_play %.0f nodes %d fps_play %.0f" % [old, g.quality, _arg("place", "0"), up - t0, up, f[0], f[1], live, drive, mem0,
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), pf[0]])
	var t3 := Time.get_ticks_msec()
	g._exit_game()
	print("EXIT asked at ", t3)
