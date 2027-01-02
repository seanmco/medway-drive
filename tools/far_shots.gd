extends SceneTree
## Pictures of the simple map (scripts/far_map.gd). Needs a window:
##   godot --path . --resolution 1600x900 --position -4000,100 --audio-driver Dummy --script res://tools/far_shots.gd -- <folder> pair|fly [--quality=N] [--hour=13] [--only=name]
## pair: the same view with the full tiles round the place, and with the simple map alone. fly: from an aircraft at 100, 300 and
## 600 m after a minute's flight, as the player has it.
const PAIRS := {"rochester": [Vector2(-1650, -250), Vector3(-1100, 260, 900), Vector3(-1750, 0, -500)],
	"gillingham": [Vector2(1500, 600), Vector3(1500, 200, 1500), Vector3(1500, 0, 400)]}
const FLY := {"h100": [100.0, Vector2(-1000, 2550), Vector2(-1900, -200)], "h300": [300.0, Vector2(-900, 2900), Vector2(-1900, -200)],
	"h600": [600.0, Vector2(600, 3200), Vector2(-1700, -900)], "edge300": [300.0, Vector2(4000, 4500), Vector2(4300, 9500)], "h150": [150.0, Vector2(-1000, 2550), Vector2(-1900, -200)], "sea600": [600.0, Vector2(4000, -3000), Vector2(8000, -6000)]}
var g: Node3D
var dir := ""
var only := ""
var hour := 13.0


func _initialize() -> void:
	_run.call_deferred()


func shot(name: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(dir.path_join(name + ".jpg"), 0.9)
	print("SHOT ", name, " draws ", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ", int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)), " video MB ", int(Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0))


func _run() -> void:
	var what := "pair"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.substr(7)
		if a.begins_with("--hour="): hour = float(a.substr(7))
		if a.begins_with("--"): continue
		if dir == "": dir = a
		else: what = a
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.daynight.frozen = true
	g.daynight.set_hour(hour)
	g.wanted.enabled = false
	g._auto_done = true
	var tag := "" if hour > 7.0 and hour < 19.0 else "_night"
	if what == "pair":
		for k: String in PAIRS:
			if only != "" and not k in only: continue
			var p: Array = PAIRS[k]
			g._start_at(p[0], k)
			while g.waiting_spawn: await process_frame
			await g._await_models(120000)
			await create_timer(1.5).timeout
			g.hud.visible = false
			g.set_process(false)
			g.air.set_process(false)
			g.cam.global_position = p[1]
			g.cam.look_at(p[2])
			g.cam.fov = 60.0
			g.cam.far = 9000.0
			g.env.fog_depth_end = 8000.0
			g.env.fog_depth_begin = 1700.0
			g.water.scale = Vector3(3, 1, 3)
			await shot(k + tag + "_full")
			for key in g.tiles:
				var t: Dictionary = g.tiles[key]
				if t.has("node") and not t.has("keep"):
					t.node.visible = false
					g.far_map.full(key, false)
			await shot(k + tag + "_simple")
			for key in g.tiles:
				var t: Dictionary = g.tiles[key]
				if t.has("node") and not t.has("keep"):
					t.node.visible = true
					g.far_map.full(key, true)
			g.set_process(true)
			g.air.set_process(true)
	else:
		for k: String in FLY:
			if only != "" and not k in only: continue
			await _fly(k, FLY[k], tag)
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit()


func _fly(k: String, p: Array, tag: String) -> void:
	var f0: Dictionary = g.air.fleet.trainer_1
	f0.pos = Vector3(p[1].x, Terrain.height(p[1].x, p[1].y) + 0.5, p[1].y)
	f0.away = true
	g._start_at(p[1], k)
	while g.waiting_spawn or f0.node == null: await process_frame
	var n: RigidBody3D = f0.node
	g.car_entry.start_in_boat(n)
	await process_frame
	await physics_frame
	n.auto_input = true
	var d: Vector2 = (p[2] - p[1]).normalized()
	n.place_flying(Vector3(p[1].x, maxf(Terrain.height(p[1].x, p[1].y), 1.0) + p[0], p[1].y), Vector3(d.x, 0, d.y), 50.0)
	var t := 0.0
	while t < 26.0:
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
		var q := n.global_position
		var to := Vector3(p[2].x - q.x, 0, p[2].y - q.z).normalized()
		var fw: Vector3 = n.fwd()
		fw.y = 0.0
		n.stick.x = clampf(fw.normalized().signed_angle_to(to, Vector3.UP) * 1.3, -0.8, 0.8)
		n.stick.y = clampf((maxf(Terrain.height(q.x, q.z), 1.0) + p[0] - q.y) * 0.02, -0.5, 0.6)
		n.lever = clampf(0.75 + (50.0 - n.airspeed) * 0.1, 0.0, 1.0)
	await shot(k + tag)
	g.car_entry.start_in_car()
	g.air.send_home("trainer_1")
	await process_frame
