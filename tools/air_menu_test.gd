extends SceneTree
## The way to the airfields through the menu: "Flying, three airfields", its page, a card, and back.
func _initialize() -> void: _run.call_deferred()
func _run() -> void:
	var g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 30: await process_frame
	var m = g.menus
	var bad := 0
	m.show_screen("place")
	await process_frame
	m._parts.flying.pressed.emit()
	await process_frame
	var ok: bool = m.screen == "flying" and m.focused() != null and m.focused().name == "field_0" and m.picture(m.place_picture("Farthing Corner Airfield")) != null
	m.back()
	await process_frame
	ok = ok and m.screen == "place"
	print("TEST air_menu_page ", "PASS" if ok else "FAIL")
	if not ok: bad += 1
	m._parts.flying.pressed.emit()
	await process_frame
	m._parts.field_2.pressed.emit()
	await process_frame
	ok = g.waiting_spawn and g.air._field == "farthing" and Vector2(g.spawn_point.x, g.spawn_point.z).distance_to(Vector2(4752, 6258)) < 1.0
	print("TEST air_menu_card ", "PASS" if ok else "FAIL")
	if not ok: bad += 1
	var t0 := Time.get_ticks_msec()
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 240000: await process_frame
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(bad)
