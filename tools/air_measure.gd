extends SceneTree
## What the world does under an aircraft: flies the trainer at 50 m/s from south of Chatham over Chatham and Gillingham and back
## over Rochester at a set height, and says for each leg: frame times, draw calls, how long the tile under the aircraft and
## the ground 5 s ahead were not there, and how far finished tiles reached. Needs a window to say anything about frames.
##   godot --path . --resolution 1600x900 --position -4000,100 --audio-driver Dummy --script res://tools/air_measure.gd -- --quality=2 --height=150 [--shots=<folder>] [--far=<m>]
## --vsync leaves the picture tied to the screen as a player has it; --legs=1 flies only the first leg; --still stands on the ground for 40 s
## instead (a control: what is slow there is not the flying); --perftrace=100 names what was slow in each long frame.
## --far=0 leaves the haze where the graphics setting has it.

const ROUTE := [Vector2(-1000, 2550), Vector2(-300, 1200), Vector2(1500, 600), Vector2(-1900, -200)]
const SPEED := 50.0

var g: Node3D
var H := 150.0
var shots := ""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--height="): H = float(a.substr(9))
		elif a.begins_with("--shots="): shots = a.substr(8)
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.daynight.frozen = true
	g.daynight.set_hour(13.0)
	g.wanted.enabled = false
	g._auto_done = true             # keep to the graphics setting asked for
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--far="):
			for i in 4: g.air.set("far_view", [float(a.substr(6)), float(a.substr(6)), float(a.substr(6)), float(a.substr(6))])
	var f0: Dictionary = g.air.fleet.trainer_1       # it stands ready where the route begins
	f0.pos = Vector3(ROUTE[0].x, Terrain.height(ROUTE[0].x, ROUTE[0].y) + 0.5, ROUTE[0].y)
	f0.away = true
	g._start_at(ROUTE[0], "Measure")
	while g.waiting_spawn: await process_frame
	await g._await_models(120000)
	await create_timer(3.0).timeout
	if not "--vsync" in OS.get_cmdline_user_args(): DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if "--still" in OS.get_cmdline_user_args():
		await _still()
		quit()
		return
	while f0.node == null: await process_frame
	var n: RigidBody3D = f0.node
	g.car_entry.start_in_boat(n)
	await process_frame
	await physics_frame
	n.auto_input = true
	var d0: Vector2 = (ROUTE[1] - ROUTE[0]).normalized()
	n.place_flying(Vector3(ROUTE[0].x, Terrain.ground(ROUTE[0].x, ROUTE[0].y) + H, ROUTE[0].y), Vector3(d0.x, 0, d0.y), SPEED)
	print("AIR measure quality %d height %.0f load radius %.0f haze to %.0f, processors %d, tile workers in play %d" % [g.quality, H, g.load_r, g.env.fog_depth_end, OS.get_processor_count(), g.play_jobs])
	await create_timer(1.0).timeout
	var all := PackedFloat32Array()
	for leg in range(1, 2 if "--legs=1" in OS.get_cmdline_user_args() else ROUTE.size()):
		var ft := PackedFloat32Array()
		var gpu := PackedFloat32Array()      # the graphics card's own time: it does not mind a busy processor
		var under := 0.0
		var ahead := 0.0
		var reach := 0.0
		var least := INF
		var draws := 0
		var prims := 0
		var last := Time.get_ticks_usec()
		var t := 0.0
		var pic := false
		while Vector2(n.global_position.x, n.global_position.z).distance_to(ROUTE[leg]) > 260.0 and t < 90.0:
			await process_frame
			var now := Time.get_ticks_usec()
			var dt := (now - last) / 1e6
			last = now
			ft.append(dt * 1000.0)
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
			t += dt
			var p := n.global_position
			var to := Vector3(ROUTE[leg].x - p.x, 0, ROUTE[leg].y - p.z).normalized()
			var f: Vector3 = n.fwd()
			f.y = 0.0
			n.stick.x = clampf(f.normalized().signed_angle_to(to, Vector3.UP) * 1.3, -0.8, 0.8)
			var ground := maxf(maxf(Terrain.height(p.x, p.z), Terrain.height(p.x + f.x * 400.0, p.z + f.z * 400.0)), g.water_level)
			n.stick.y = clampf((ground + H - p.y) * 0.02, -0.5, 0.6)
			n.lever = clampf(0.75 + (SPEED - n.airspeed) * 0.1, 0.0, 1.0)
			if not g.air.ground_ready(p): under += dt
			var q := p + n.linear_velocity * 5.0
			if g.index.has(g.air._key(q)) and not g.air.ground_ready(q): ahead += dt
			# how far forward everything is there
			var far := 0.0
			while far < 3000.0:
				var r: Vector3 = p + f.normalized() * (far + 100.0)
				if g.index.has(g.air._key(r)) and not g.air.ground_ready(r): break
				far += 100.0
			reach += far * dt
			least = minf(least, far)
			draws = maxi(draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
			prims = maxi(prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
			if shots != "" and not pic and t > 14.0:
				pic = true
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("%s/high_q%d_h%d_leg%d.png" % [shots, g.quality, int(H), leg])
				last = Time.get_ticks_usec()
		all.append_array(ft)
		gpu.sort()
		print("AIR leg %d: graphics card %.1f ms in the middle, p95 %.1f" % [leg, gpu[gpu.size() / 2], gpu[int(gpu.size() * 0.95)]])
		var s := ft.duplicate()
		s.sort()
		var sum := 0.0
		for x in ft: sum += x
		print("AIR leg %d: %.0f s, frame avg %.1f p95 %.1f worst %.0f ms, no solid tile under it %.1f s, none 5 s ahead %.1f s, finished tiles ahead avg %.0f least %.0f m, draws %d, triangles %.1f M, speed %.0f" % [leg, t, sum / ft.size(), s[int(s.size() * 0.95)],
			s[-1], under, ahead, reach / maxf(t, 0.01), least, draws, prims / 1e6, n.airspeed])
	var s2 := all.duplicate()
	s2.sort()
	var tot := 0.0
	var over := 0
	for x in all:
		tot += x
		if x > 33.4: over += 1
	print("AIR all quality %d height %.0f: frames %d avg %.1f ms (%.0f FPS) p95 %.1f p99 %.1f worst %.0f ms, over 33 ms: %d" % [g.quality, H, all.size(), tot / all.size(), 1000.0 * all.size() / tot, s2[int(s2.size() * 0.95)], s2[int(s2.size() * 0.99)], s2[-1], over])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit()


func _still() -> void:
	var last := Time.get_ticks_usec()
	var end := last + 40000000
	var n := 0
	var over := 0
	var stalls := 0
	var worst := 0.0
	while last < end:
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		n += 1
		if ms > 33.4: over += 1
		if ms > 250.0: stalls += 1
		worst = maxf(worst, ms)
	print("AIR still quality %d: frames %d avg %.1f ms, over 33 ms: %d, over 250 ms: %d, worst %.0f" % [g.quality, n, 40000.0 / n, over, stalls, worst])
