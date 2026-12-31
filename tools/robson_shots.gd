extends SceneTree
## Pictures of Robson at his usual place, in a real window (not headless), started off the screen:
##   godot --path GAME --gpu-index 0 --position -4000,100 --resolution 1600x900 --audio-driver Dummy --script res://tools/robson_shots.gd -- --out=C:/somewhere
## --hours=13,18.6,22.5   --fill=0.35 (his own light; 0 = without it; a list for a comparison)   --views=near,near_line,wide,...
## --probe   today's kit figure and a ball of his skin colour beside him, lit by the scene alone: says whether his material or the
##           place makes him dark, in numbers (PROBE lines)
const GAME := "extends \"res://scripts/main.gd\"\nvar fix = null\nfunc _apply_display() -> void:\n\tpass\nfunc _auto_quality() -> void:\n\tpass\nfunc _update_camera(dt: float) -> void:\n\tif fix == null:\n\t\tsuper(dt)\n\t\treturn\n\tcam.global_transform = fix\n"
const Robson = preload("res://scripts/robson.gd")
const Figure = preload("res://scripts/figure.gd")
const SKIN := Color(0.60, 0.34, 0.255)      # his forearm's colour (linear)
## view: [forward, to his left, up, looks at this height, lens, pose, line]
const VIEWS := {
	"near": [2.5, 0.35, 1.62, 1.62, 44.0, "think", ""],                      # the bubble ...
	"near_line": [2.5, 0.35, 1.62, 1.62, 44.0, "think", "Could go a bucket."],      # ... gives way to a spoken line
	"wide": [4.6, 1.0, 1.45, 1.72, 52.0, "think", ""],
	"wide_line": [4.6, 1.0, 1.45, 1.72, 52.0, "think", "Is it bucket o'clock yet?"],
	"street": [7.5, -2.5, 1.6, 2.0, 58.0, "think", ""],
	"arms": [3.0, 0.6, 1.55, 1.35, 46.0, "arms", "Mind the kerb!"],
	"peace": [2.8, 0.2, 1.6, 1.45, 46.0, "peace", "Peace, mate!"],
	"wave": [3.2, -0.6, 1.6, 1.45, 46.0, "wave", ""],
	"flex": [3.0, 0.3, 1.55, 1.5, 48.0, "flex", "Feel that. Solid."],
	"mid": [14.0, 3.0, 1.7, 1.5, 30.0, "arms", ""],
	"far": [34.0, 6.0, 2.2, 1.5, 20.0, "arms", ""],
}
var g: Node3D
var opt := {"out": "", "hours": "13,18.6,22.5", "fill": "0.35", "views": "near,near_line,wide,wide_line,street,arms,peace,wave,flex,mid,far"}


func _initialize() -> void:
	_run.call_deferred()


func settle(limit := 60.0) -> void:
	var t0 := Time.get_ticks_msec()
	var quiet := t0
	while Time.get_ticks_msec() - quiet < 1200 and Time.get_ticks_msec() - t0 < limit * 1000.0:
		if g.jobs > 0 or g.model_jobs > 0 or g.attach_head < g.attach_queue.size():
			quiet = Time.get_ticks_msec()
		await process_frame


func hide_rest() -> void:
	g.hud.visible = false
	g.msg_lbl.visible = false
	g.load_screen.visible = false
	g.car.visible = false
	if g.player != null:
		g.player.visible = false


## Mean light (linear, 0..1) of the picture in a small square round a place in the world.
func light_at(im: Image, at: Vector3) -> Vector3:
	var p: Vector2 = g.cam.unproject_position(at) * Vector2(im.get_size()) / g.cam.get_viewport().get_visible_rect().size
	var s := Vector3.ZERO
	var n := 0
	for y in range(int(p.y) - 4, int(p.y) + 5):
		for x in range(int(p.x) - 4, int(p.x) + 5):
			if x >= 0 and y >= 0 and x < im.get_width() and y < im.get_height():
				var c := im.get_pixel(x, y).srgb_to_linear()
				s += Vector3(c.r, c.g, c.b)
				n += 1
	return s / maxf(n, 1.0)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		opt[p[0]] = p[1] if p.size() > 1 else "1"
	if opt.out == "" or DisplayServer.get_name() == "headless":
		print("robson_shots: needs --out=FOLDER and a real window")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(opt.out)
	seed(5)
	AudioServer.set_bus_mute(0, true)
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	root.position = Vector2i(-4000, 100)
	var s := GDScript.new()
	s.source_code = GAME
	s.reload()
	g = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	g.set_script(s)
	root.add_child(g)
	root.position = Vector2i(-4000, 100)
	for i in 5:
		await process_frame
	g.autotest = true
	g.quality = int(opt.get("q", "2"))
	g._apply_quality()
	g.traffic.max_cars = 0
	g.wanted.enabled = false
	g._police_on(false)
	g._street_events_off()
	g.pedestrians.set_density(0.0)
	g.daynight.frozen = true
	g.menu.visible = false
	g.playing = true
	await g._spawn_at(Vector2(1009.3, 582.0))
	await g._await_models()
	await settle()
	var r: Node3D = g.robson
	if r == null:
		print("robson_shots: he is not there")
		quit(1)
		return
	g.robson = null                      # from here on only this script moves him
	var f := r.global_basis.z
	var side := r.global_basis.x
	for i in 2000:
		if r._built:
			break
		r.tick(0.03, r.global_position + f * 5.0, true, g.car, [], 13.0)
		await process_frame
	print("ROBSON ", r.global_position, " his own model ", r.own_model)
	r.frozen = true
	var kit: Node3D = null
	var ball: MeshInstance3D = null
	if opt.has("probe"):
		kit = Figure.new()
		kit.configure({"model": "base", "sex": "M", "height": 1.83, "skin": "#eec0a2", "top": "#efe6cf", "legs": "#66758a", "shoes": "#f4f4f1",
			"hair": "#4a3120", "hair_style": "short", "outfit": ["tracksuit_top", "jeans", "trainers", "short"], "far": "Far_teen"})
		r.add_child(kit)
		kit.position = Vector3(0.95, 0, 0)
		kit.rotation.y = PI
		ball = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.09
		sm.height = 0.18
		var m := StandardMaterial3D.new()
		m.albedo_color = SKIN.linear_to_srgb()
		m.roughness = 0.6
		ball.mesh = sm
		ball.material_override = m
		r.add_child(ball)
		ball.position = Vector3(-0.62, 1.25, 0.12)
	for hs in str(opt.hours).split(","):
		var h := float(hs)
		g.daynight.set_hour(h)
		for fs in str(opt.fill).split(","):
			Robson.fill = float(fs)
			for k in str(opt.views).split(","):
				var v: Array = VIEWS[k]
				var eye: Vector3 = r.global_position + f * v[0] + side * v[1] + Vector3.UP * v[2]
				g.fix = Transform3D(Basis(), eye).looking_at(r.global_position + Vector3.UP * v[3])
				r.take(v[5], 9999.0)
				for i in 110:
					r.tick(0.03, eye, true, g.car, [], h)
					r._says.text = v[6]
					r._says_t = 1.0 if v[6] != "" else 0.0
					hide_rest()
					g.cam.fov = v[4]
					await process_frame
				await RenderingServer.frame_post_draw
				var im := root.get_texture().get_image()
				var name := "%s_%s_fill%s%s" % [k, hs, fs, "_probe" if opt.has("probe") else ""]
				im.save_png(str(opt.out).path_join(name + ".png"))
				print("SHOT ", name)
				if opt.has("probe") and k in ["near", "wide", "arms"]:
					var sk: Skeleton3D = r.fig.skeleton()
					var arm := sk.global_transform * sk.get_bone_global_pose(sk.find_bone("RightLowerArm")).origin
					print("PROBE %s  his brow %s  his right elbow %s  ball %s  kit brow %s" % [name, light_at(im, r.to_global(Vector3(0, 1.74, 0.13))), light_at(im, arm),
						light_at(im, ball.global_position), light_at(im, r.to_global(Vector3(0.95, 1.70, 0.1)))])
	g.set_process(false)
	while g.jobs > 0 or g.model_jobs > 0:
		g._pump_collision()
		await process_frame
	quit()
