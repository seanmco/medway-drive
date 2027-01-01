extends SceneTree
## The loading screen waits for the buildings near the player (2.9.0: Rochester High Street stood empty for a second or more
## after it), and never longer than its limit when one of them does not come.
## Run: godot --headless --path . --script res://tools/load_wait_test.gd     (own APPDATA)
const FAR := Vector2(12945, -7190)
var g
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(what: String, ok: bool, more := "") -> void:
	if not ok: bad += 1
	print("TEST load_wait_%s %s %s" % [what, "PASS" if ok else "FAIL", more])


## Tiles within 150 m of the start that lack their models, or have pieces waiting to go on.
func missing() -> Array:
	var out := []
	for key in g.tiles:
		var t: Dictionary = g.tiles[key]
		if t.has("keep") or g._rect_dist(t.i, t.j, g.spawn_point) > 150.0: continue
		if not t.has("node") or not t.node.has_node("Models"): out.append(key + " models")
		for k in range(g.attach_head, g.attach_queue.size()):
			if g.attach_queue[k][0] == key:
				out.append(key + " pieces")
				break
	return out


func start(p: Vector2, name: String) -> int:
	var t0 := Time.get_ticks_msec()
	g._start_at(p, name)
	while g.waiting_spawn and Time.get_ticks_msec() - t0 < 180000: await process_frame
	return Time.get_ticks_msec() - t0


func _run() -> void:
	AudioServer.set_bus_mute(0, true)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	for i in 10: await process_frame
	g.autotest = true
	for e in [["grain", FAR], ["rochester_high_street", g.spot_at(0)], ["grain_again", FAR], ["strood_station", Vector2(-2044.2, -702.8)]]:
		var ms: int = await start(e[1], e[0])
		var m := missing()
		check(e[0], not g.waiting_spawn and m.is_empty(), "screen up %d ms, missing %s" % [ms, m])
	# a model that never comes: the worker is said to be busy for good
	await start(FAR, "far")
	await g._await_models()
	g._models_on = true
	var t0: int = await start(g.spot_at(0), "stuck")
	check("never_hangs", not g.waiting_spawn and not missing().is_empty() and t0 < 60000, "a model stuck: screen up %d ms, missing %s" % [t0, missing()])
	g._models_on = false
	print("TEST load_wait ", "ALL PASS" if bad == 0 else "%d FAILED" % bad)
	await g._await_models()
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit(1 if bad else 0)
