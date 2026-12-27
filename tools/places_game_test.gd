extends SceneTree
## Are the sounds of places joined up in the real game? Loads main.tscn to its start menu, puts the camera in places
## and listens to what the mixer plays. Run with APPDATA set to an empty folder:
##   Godot --headless --path . --script res://tools/places_game_test.gd

var bad := 0


func check(n: String, ok: bool, d := "") -> void:
	if not ok:
		bad += 1
	print("TEST places_game_%s %s %s" % [n, "PASS" if ok else "FAIL", d])


func _initialize() -> void:
	_run.call_deferred()


func _wait(sec: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		await process_frame


func _run() -> void:
	var g: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 5:
		await process_frame
	var pl: Node = g.audio.place_sounds if g.audio != null else null
	check("made", pl != null and pl.map != null)
	if pl == null:
		quit(1)
		return
	var sl := {}          # the row of the sound page (scripts/menu_settings.gd)
	for r in g.menus.Rows.rows("Sound", g, g.menus):
		if r.id == "Places" and r.type == "slider":
			sl = r
	check("slider_there", not sl.is_empty())
	if not sl.is_empty():
		var b := AudioServer.get_bus_index("Places")
		var was: float = sl.get.call()
		sl.set.call(0.0)
		var off := AudioServer.is_bus_mute(b)
		sl.set.call(0.5)
		check("slider_works", off and not AudioServer.is_bus_mute(b) and absf(AudioServer.get_bus_volume_db(b) - linear_to_db(0.5)) < 0.1)
		sl.set.call(was)
	g.set_process(false)          # no streaming, no camera moves: this is only about sound
	g.set_physics_process(false)
	check("clock", absf(pl.hour() - g.daynight.hour) < 0.01, "%.2f" % pl.hour())
	for stop in [["old_town", -1770.0, 170.0, 14.0, "crowd"], ["centre", -380.0, 680.0, 11.0, "bus_idle"], ["marsh", 2248.0, -1496.0, 1.0, "reeds"]]:
		g.daynight.set_hour(stop[3])
		g.cam.global_position = Vector3(stop[1], 20.0, stop[2])
		await _wait(6.0)
		check(stop[0], pl.place == stop[0] and str(pl.loops()).contains(stop[4]), "%s %s, single sounds so far %d, voices %d" % [pl.place, str(pl.loops()), pl.played, pl.voices()])
	print("TEST places_game %s (%d failed)" % ["PASS" if bad == 0 else "FAIL", bad])
	quit(1 if bad > 0 else 0)
