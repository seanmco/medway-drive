extends SceneTree
## Pictures of the airport and the aircraft in the real game, by day, at golden hour and at night. Needs a window:
##   godot --path . --resolution 1600x900 --position -4000,100 --audio-driver Dummy --script res://tools/air_shots.gd -- <folder> [set] [--quality=N] [--only=apron,tower]
## set: ground (default), air, menu (the page with the places)

const Airfield = preload("res://scripts/airfield.gd")

var g: Node3D
var dir := ""
var what_only := ""


func _initialize() -> void:
	_run.call_deferred()


func secs(t: float) -> void:
	await create_timer(t).timeout


func shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(dir.path_join(name + ".png"))
	print("SHOT ", name)


func look(from: Vector3, to: Vector3, fov := 60.0) -> void:
	g.cam.global_position = from
	g.cam.look_at(to)
	g.cam.fov = fov


func on(x: float, z: float, up: float) -> Vector3:
	return Vector3(x, Terrain.ground(x, z) + up, z)


func _run() -> void:
	var what := "ground"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): what_only = a.substr(7)
		if a.begins_with("--"): continue
		if dir == "": dir = a
		else: what = a
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(g)
	await process_frame
	g.daynight.frozen = true
	g.wanted.enabled = false
	g._auto_done = true             # keep to the graphics setting asked for
	if what == "menu":
		g.menus.by_pad = false
		await secs(3.0)
		g.menus.open_start()
		await secs(1.0)
		g.menus.show_screen("place")
		await secs(2.0)
		await shot("menu_places")
		g.menus.show_screen("flying")
		await secs(1.0)
		await shot("menu_flying")
		quit()
		return
	g._start_at(Vector2(-1795.0, 4628.0), "Rochester Airport")
	while g.waiting_spawn: await process_frame
	await g._await_models(120000)
	await secs(2.0)
	print("SHOTS ready, quality ", g.quality)
	if what == "ground": await ground()
	else: await air()
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit()


func ground() -> void:
	g.hud.hide()
	g.set_process(false)
	g.car.visible = false
	g.player.visible = false
	for h in [["day", 13.0], ["golden", 18.9], ["night", 22.5]]:
		g.daynight.set_hour(h[1])
		var L := [
			["apron", on(-1826, 4596, 5.0), on(-1782, 4640, 1.5), 60.0],
			["trainer", on(-1794.5, 4608.5, 1.7), on(-1800.5, 4618.5, 1.1), 48.0],
			["tourer", on(-1763.5, 4609.0, 1.9), on(-1771.0, 4619.5, 1.3), 50.0],
			["heli", on(-1741.0, 4607.5, 1.8), on(-1748.0, 4616.5, 1.4), 50.0],
			["hangar3", on(-1642, 4604, 2.4), on(-1614, 4613, 2.0), 55.0],
			["tower", on(-1776, 4651, 3.0), on(-1795, 4674, 3.2), 55.0],
			["cafe", on(-1752, 4629, 2.2), on(-1725, 4650, 1.6), 60.0],
			["over", on(-1900, 4540, 60.0), on(-1770, 4680, 0.0), 62.0],
			["runway", on(-1898, 4585, 7.0), on(-1800, 4310, 0.0), 58.0],
		]
		for s in L:
			if what_only != "" and not s[0] in what_only.split(","): continue
			look(s[1], s[2], s[3])
			await secs(0.7)
			await shot("%s_%s" % [s[0], h[0]])


func air() -> void:
	var fl: Dictionary = g.air.fleet
	for h in [["day", 13.0], ["golden", 18.9], ["night", 22.5]]:
		g.daynight.set_hour(h[1])
		for k in [["trainer_1", Vector3(-1700, 240, 3900), Vector3(0.4, 0, -1), 46.0], ["tourer_1", Vector3(-1900, 330, 3300), Vector3(0.1, 0, -1), 50.0], ["heli_1", Vector3(-1800, 190, 4300), Vector3(0.3, 0, -1), 30.0]]:
			var n: RigidBody3D = fl[k[0]].node
			if n == null: continue
			g.car_entry.start_in_boat(n)
			await process_frame
			await physics_frame
			n.set_lights(h[0] != "day")
			n.auto_input = true
			n.place_flying(k[1], k[2], k[3])
			if n.is_heli(): n.stick.y = -0.6
			n.stick.x = 0.35
			g.cam_mode = 0
			await secs(3.5)
			await shot("fly_%s_%s" % [k[0], h[0]])
			n.stick.x = 0.0
			await secs(1.5)
			g.cam_mode = 1
			await secs(1.0)
			await shot("cockpit_%s_%s" % [k[0], h[0]])
			n.auto_input = false
			g.car_entry.start_in_car()
			await secs(0.6)
			while fl[k[0]].node == null: await process_frame
