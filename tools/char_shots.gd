extends SceneTree
## Pictures of the old and the new Sam, Kit and Robson in the game's own street, in a real window started off the screen:
##   godot --path GAME --gpu-index 0 --position -4000,100 --resolution 1600x900 --audio-driver Dummy --script res://tools/char_shots.gd -- --out=C:/somewhere
## --only=noon,far,gold,lamp,rain,car,walk,speak   --gold=19.4 (the hour)
const GAME := "extends \"res://scripts/main.gd\"\nvar fix = null\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\nfunc _update_camera(dt: float) -> void:\n\tif fix == null:\n\t\tsuper(dt)\n\t\treturn\n\tcam.global_transform = fix\n"
const Figure = preload("res://scripts/figure.gd")
const WHO := ["sam", "sam_a", "kit_new", "robson"]
var g: Node3D
var opt := {"out": "", "only": "noon,far,gold,lamp,rain,walk,speak,car", "gold": "19.4", "q": "2", "x": "2057.6", "z": "1904.1"}
var figs := {}
var o := Vector3.ZERO
var way := Vector3.FORWARD      # the way they look


func _initialize() -> void:
	_run.call_deferred()


func frames(n: int) -> void:
	for i in n:
		g.hud.visible = false
		g.msg_lbl.visible = false
		g.load_screen.visible = false
		await process_frame


func stand(names: Array, apart: float, turn := 0.0) -> void:
	var side := way.cross(Vector3.UP)
	for k in figs:
		figs[k].visible = names.has(k)
	for i in names.size():
		var f: Node3D = figs[names[i]]
		f.global_position = o - side * (i - (names.size() - 1) * 0.5) * apart
		f.rotation = Vector3(0, atan2(-way.x, -way.z) + turn, 0)
		f.set_motion(0.0, true, 0.0)


func look(from: Vector3, at: Vector3, fov: float) -> void:      # x to the side, y up, z before them
	var side := way.cross(Vector3.UP)
	g.fix = Transform3D(Basis(), o + side * from.x + Vector3.UP * from.y + way * from.z).looking_at(o + side * at.x + Vector3.UP * at.y + way * at.z)
	g.cam.fov = fov


func shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(str(opt.out).path_join(n + ".png"))
	print("SHOT ", n)


func set_(names: Array, tag: String) -> void:
	stand(names, 0.85)
	look(Vector3(0, 1.35, 4.4), Vector3(0, 0.92, 0), 38.0)
	await frames(40); await shot(tag + "_full")
	for p in [["sams", ["sam", "sam_a"], 0.5], ["kit", ["kit_new", "robson"], 0.55]]:
		stand(p[1], p[2])
		look(Vector3(0.25, 1.66, 1.5), Vector3(0, 1.56, 0), 32.0)
		await frames(20); await shot("%s_head_%s" % [tag, p[0]])


func sun() -> Vector3:
	var best: DirectionalLight3D = null
	for l in g.find_children("*", "DirectionalLight3D", true, false):
		if best == null or l.light_energy > best.light_energy: best = l
	return best.global_basis.z


func face_sun(turn: float) -> void:
	var s := sun(); s.y = 0.0
	way = s.normalized().rotated(Vector3.UP, turn)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		opt[p[0]] = p[1] if p.size() > 1 else "1"
	DirAccess.make_dir_recursive_absolute(opt.out)
	seed(5)
	AudioServer.set_bus_mute(0, true)
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	for k in Figure.NEW_SAM: Figure.NEW_MODELS["sam_" + k] = Figure.NEW_SAM[k]
	for k in Figure.NEW_KIT: Figure.NEW_MODELS["kit_" + k] = Figure.NEW_KIT[k]
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	g.set_script(s)
	root.add_child(g)
	root.position = Vector2i(-4000, 100)
	for i in 5: await process_frame
	g.autotest = true
	g.quality = int(opt.q)
	g._apply_quality()
	g.traffic.max_cars = 0
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.pedestrians.set_density(0.0)
	g.daynight.frozen = true
	g.menu.visible = false
	g.playing = true
	g.daynight.set_hour(13.0)
	await g._spawn_at(Vector2(float(opt.x), float(opt.z)))
	await g._await_models()
	g.car.visible = false
	if g.player != null: g.player.visible = false
	await frames(120)
	o = g.car.global_position
	var hit := (g.get_world_3d() as World3D).direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3.UP * 3.0, o + Vector3.DOWN * 5.0, 1, [g.car.get_rid()]))
	if not hit.is_empty(): o = hit.position
	for k in WHO:
		var f: Node3D = Figure.new()
		f.configure({"model": k})
		g.add_child(f)
		figs[k] = f
	var only: PackedStringArray = str(opt.only).split(",")
	if only.has("noon"):
		face_sun(0.6); await set_(WHO, "noon")
	if only.has("far"):      # either side of the two changes of the level of detail (9 and 28 m), drawn equally large
		way = Vector3(2088.2 - 2057.6, 0, 1878.4 - 1904.1).normalized(); g.daynight.set_hour(13.0)      # along the street
		for m in [8.5, 9.5, 27.0, 29.0]:
			stand(["sam_a", "kit_new"], 0.8); look(Vector3(0, 1.2, m), Vector3(0, 0.92, 0), rad_to_deg(2.0 * atan(1.15 / m)))
			await frames(40); await shot("far_%04.1f" % m)
	if only.has("walk"):
		face_sun(1.2); g.daynight.set_hour(13.0)
		for m in [["walk", 1.4], ["run", 5.0]]:
			stand(["sam_a", "kit_new"], 1.3)
			for k in figs: figs[k].set_motion(m[1], true, 0.0)
			look(Vector3(2.6, 1.3, 3.2), Vector3(0, 0.9, 0), 42.0)
			await frames(50); await shot("noon_" + m[0])
			look(Vector3(-2.6, 1.5, -3.4), Vector3(0, 0.95, 0), 42.0)
			await frames(12); await shot("noon_%s_back" % m[0])
	if only.has("speak"):
		face_sun(0.6); stand(["sam_a", "kit_new"], 0.55); look(Vector3(0.1, 1.62, 1.25), Vector3(0, 1.56, 0), 32.0); await frames(20)
		figs.sam_a.talk(20.0); figs.kit_new.talk(20.0)
		for i in 240:
			await frames(1)
			if figs.sam_a._jaw > 0.38: break
		await shot("speaking")
		figs.sam_a.talk(0.0); figs.kit_new.talk(0.0); await frames(30)
		figs.sam_a._blink = 0.0; figs.kit_new._blink = 0.0
		for i in 60:
			await frames(1)
			if figs.sam_a._blink < -0.07: break
		await shot("blinking")
	if only.has("gold"):
		g.daynight.set_hour(float(opt.gold)); await frames(60)
		face_sun(0.5); await set_(WHO, "gold")
	if only.has("lamp"):
		g.daynight.set_hour(22.5); await frames(60)
		var keep := o; var best := INF
		for i in g.daynight.lamps.around(o, 60.0):
			var l: Vector3 = g.daynight.lamps._near[i][0]
			if l.distance_to(keep) < best:
				best = l.distance_to(keep); o = Vector3(l.x, keep.y, l.z)
		var d := keep - o; d.y = 0.0; way = d.normalized(); o += way * 1.6
		var h := (g.get_world_3d() as World3D).direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3.UP * 3.0, o + Vector3.DOWN * 5.0, 1))
		if not h.is_empty(): o = h.position
		print("LAMP ", best, " m away")
		await set_(WHO, "lamp"); o = keep
	if only.has("rain"):
		g.daynight.set_hour(14.0); g.rain.now(1.0); await frames(150)
		face_sun(0.6); await set_(WHO, "rain"); g.rain.now(0.0)
	if only.has("car"):
		g.daynight.set_hour(13.0); await frames(60)
		for k in figs: figs[k].visible = false
		g.car.visible = true; g.player.visible = true; g.car.freeze = true
		g.car_entry.start_in_car()
		var kit: Node3D = figs.kit_new
		for k in ["sam", "sam_a"]:
			g.player.figure.configure({"model": k}); g.player.figure.play("sit_drive")
			if k == "sam_a": kit.visible = true; g.car_entry.board_passenger(kit, "", true)
			await frames(40)
			var c: Transform3D = g.car.global_transform
			var hd: Vector3 = g.player.figure.attach("head").global_position
			print("CAR %s head %s hands %s %s" % [k, c.affine_inverse() * hd, c.affine_inverse() * g.player.figure.attach("hand_l").global_position, c.affine_inverse() * g.player.figure.attach("hand_r").global_position])
			var fr: Vector3 = (hd - g.car.global_position); var sgn: float = signf(c.basis.x.dot(fr)); var ahead: Vector3 = c.basis.z if c.basis.z.dot(g.player.figure.attach("hand_l").global_position - hd) > 0.0 else -c.basis.z
			for v in [["front", ahead * 2.6 + Vector3.UP * 0.35 + c.basis.x * sgn * 0.5, 34.0], ["side", c.basis.x * sgn * 1.9 + ahead * 0.6 + Vector3.UP * 0.15, 40.0], ["close", ahead * 0.55 - c.basis.x * sgn * 0.45 + Vector3.UP * 0.1, 75.0]]:
				g.fix = Transform3D(Basis(), hd + v[1]).looking_at(hd + Vector3.DOWN * 0.2); g.cam.fov = v[2]
				await frames(8); await shot("car_%s_%s" % [k, v[0]])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit()
