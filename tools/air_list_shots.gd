extends SceneTree
## Pictures from a list: lines "start x,z" (loads there), "quality n", "hour h", "rain 0/1", "look name fx,fz,fup tx,tz,tup fov",
## "fly id fx,fz,fup dx,dz speed cam name" (in the aircraft), "top name x,z size".   -- <folder> <list file>
var g: Node3D
var dir := ""
func _initialize() -> void: _run.call_deferred()
func secs(t: float) -> void: await create_timer(t).timeout
func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("SHOT ", name)
func on(a: PackedStringArray) -> Vector3: return Vector3(float(a[0]), Terrain.ground(float(a[0]), float(a[1])) + float(a[2]), float(a[1]))
func look() -> void:
	g.hud.hide()
	g.set_process(false)
	g.car.visible = false
	g.player.visible = false
func _run() -> void:
	var u := OS.get_cmdline_user_args()
	dir = u[0]
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.daynight.frozen = true
	g.wanted.enabled = false
	g._auto_done = true
	for l in FileAccess.get_file_as_string(u[1]).split("\n", false):
		var w := l.strip_edges().split(" ", false)
		if w.is_empty(): continue
		match w[0]:
			"start":
				g.set_process(true)
				var p := w[1].split(",")
				g._start_at(Vector2(float(p[0]), float(p[1])), "Test")
				while g.waiting_spawn: await process_frame
				await g._await_models(120000)
				await secs(2.0)
			"quality": g._apply_quality(int(w[1])) if g.has_method("_apply_quality") else null
			"hour": g.daynight.set_hour(float(w[1]))
			"rain":
				g.set_process(true)
				g.rain.now(float(w[1]))
				await secs(4.0)
			"look":
				look()
				g.cam.projection = Camera3D.PROJECTION_PERSPECTIVE
				g.cam.global_position = on(w[2].split(","))
				g.cam.look_at(on(w[3].split(",")))
				g.cam.fov = float(w[4])
				await secs(0.8)
				await shot(w[1])
			"top":
				look()
				var p := w[2].split(",")
				g.cam.projection = Camera3D.PROJECTION_ORTHOGONAL
				g.cam.size = float(w[3])
				g.cam.global_position = on(p + PackedStringArray(["200"]))
				g.cam.rotation = Vector3(-PI / 2, 0, 0)
				await secs(0.8)
				await shot(w[1])
				g.cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			"fly":
				g.hud.show()
				g.set_process(true)
				g.player.visible = true
				var n: RigidBody3D = g.air.fleet[w[1]].node
				if n == null: continue
				g.car_entry.start_in_boat(n)
				await process_frame
				await physics_frame
				n.set_lights(g.daynight.night > 0.4)
				n.auto_input = true
				var d := w[3].split(",")
				n.place_flying(on(w[2].split(",")), Vector3(float(d[0]), 0, float(d[1])), float(w[4]))
				if n.is_heli(): n.stick.y = -0.6
				n.stick.x = 0.3
				g.cam_mode = int(w[5])
				await secs(3.0)
				if g.cam_mode == 1:
					n.stick.x = 0.0
					await secs(1.5)
				await shot(w[6])
				n.auto_input = false
				g.car_entry.start_in_car()
				await secs(1.0)
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit()
