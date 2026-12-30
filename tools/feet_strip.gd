extends SceneTree
## Picture strips of the player's feet: sprint, stop, turn, crouch, kerb. Windowed.  -- out=<folder> [old]
const Layers = preload("res://scripts/layers.gd")
var pl: CharacterBody3D
var cam: Camera3D


class G extends Node3D:
	var player: CharacterBody3D


func _initialize() -> void:
	_go()


func box(size: Vector3, pos: Vector3, layer: int, a: Color) -> void:
	var s := StaticBody3D.new()
	s.collision_layer = layer
	s.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	s.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var sm := ShaderMaterial.new()
	var sd := Shader.new()
	sd.code = "shader_type spatial; varying vec3 w; uniform vec3 a; void vertex(){ w=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz; } void fragment(){ float k=mod(floor(w.x*4.0+0.001)+floor(w.z*4.0+0.001),2.0); ALBEDO=a*(0.75+0.25*k); ROUGHNESS=0.9; }"
	sm.shader = sd
	sm.set_shader_parameter("a", Vector3(a.r, a.g, a.b))
	mi.material_override = sm
	s.add_child(mi)
	s.position = pos
	get_root().add_child(s)


func strip(name: String, n: int, every: int, side: Vector3) -> void:
	var W := 300
	var H := 460
	var sheet := Image.create_empty(W * n, H, false, Image.FORMAT_RGB8)
	for i in n:
		for k in every:
			await process_frame
		var at := pl.global_position
		cam.look_at_from_position(at + side + Vector3(0, 0.9, 0), at + Vector3(0, 0.75, 0))
		await RenderingServer.frame_post_draw
		var im := get_root().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var s := im.get_size()
		sheet.blit_rect(im, Rect2i((s.x - W) / 2, (s.y - H) / 2, W, H), Vector2i(W * i, 0))
	sheet.save_png(name)
	print("saved ", name)


func put(p: Vector3) -> void:
	pl.auto_move = Vector3.ZERO
	pl.crouching = false
	Input.action_release("move_forward")
	pl.place(p, 0.0)
	cam.position = p + Vector3(3.4, 1, 0)
	for i in 40:
		await process_frame


func _go() -> void:
	var args := OS.get_cmdline_user_args()
	var old := "old" in args
	var dir := "user://"
	for a in args:
		if a.begins_with("out="):
			dir = a.substr(4)
	await process_frame
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.62, 0.7, 0.78)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.7, 0.72, 0.75)
	get_root().add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	sun.shadow_enabled = true
	get_root().add_child(sun)
	box(Vector3(60, 1, 200), Vector3(0, -0.5, -60), Layers.WORLD, Color(0.42, 0.42, 0.44))
	for k in 12:      # steps of 12 cm every 1.5 m
		box(Vector3(20, 0.12 * (k + 1), 1.5), Vector3(50, 0.06 * (k + 1), -3.0 - k * 1.5), Layers.WORLD, Color(0.6, 0.57, 0.5))
	box(Vector3(20, 1, 40), Vector3(50, -0.5, 18), Layers.WORLD, Color(0.42, 0.42, 0.44))
	cam = Camera3D.new()
	cam.fov = 38
	get_root().add_child(cam)
	cam.current = true
	var g := G.new()
	get_root().add_child(g)
	pl = load("res://old/player.gd" if old else "res://scripts/player.gd").new()
	g.player = pl
	g.add_child(pl)
	pl.setup(g)
	var tag := "old" if old else "new"
	var F := Vector3(0, 0, -1)
	var S := Vector3(3.4, 0, 0)
	cam.position = Vector3(3, 1, 5)
	await put(Vector3(0, 0.1, 30))
	pl.auto_sprint = true
	pl.auto_move = F
	for i in 60: await process_frame
	await strip(dir + "/sprint_%s.png" % tag, 9, 3, S)
	pl.auto_move = Vector3.ZERO
	await strip(dir + "/stop_%s.png" % tag, 9, 4, S)
	await put(Vector3(0, 0.1, 30))
	pl.auto_move = F
	for i in 60: await process_frame
	pl.auto_move = Vector3(-1, 0, 0)
	await strip(dir + "/turn_%s.png" % tag, 9, 3, Vector3(0.6, 1.2, 3.6))
	await put(Vector3(0, 0.1, 30))
	pl.auto_sprint = false
	pl.auto_move = F
	await strip(dir + "/start_run_%s.png" % tag, 9, 3, S)
	await put(Vector3(0, 0.1, 30))
	pl.control_enabled = true
	pl.crouching = true
	Input.action_press("move_forward")
	for i in 60: await process_frame
	await strip(dir + "/crouch_%s.png" % tag, 9, 6, S)
	Input.action_release("move_forward")
	for i in 40: await process_frame
	await strip(dir + "/crouch_still_%s.png" % tag, 2, 6, S)
	await put(Vector3(50, 0.1, 0))
	pl.auto_move = F * 0.5
	for i in 30: await process_frame
	await strip(dir + "/steps_%s.png" % tag, 9, 8, S)
	pl.auto_move = Vector3.ZERO
	for i in 30: await process_frame
	await strip(dir + "/steps_still_%s.png" % tag, 2, 6, S)
	quit()
