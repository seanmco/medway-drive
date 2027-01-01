extends Node3D
## The kart circuit by itself (2.8.0): the provisional flat track in the game's own light, to drive on and to photograph.
##   godot --path . res://tools/kart_scene.tscn [-- --kart-level=0..2 --kart-laps=5 --kart-track=<file> --karts=8]
##   -- --shots=<folder>     takes the pictures and ends      -- --cost    frame times with 1 and 8 karts, and ends
const Session = preload("res://scripts/karts/kart_session.gd")
const Track = preload("res://scripts/karts/kart_track.gd")
const Controls = preload("res://scripts/controls.gd")
const ShaderGlobals = preload("res://scripts/shader_globals.gd")
const Figure = preload("res://scripts/figure.gd")
var env := Environment.new()
var sun := DirectionalLight3D.new()
var cam := Camera3D.new()
var s: Session
var mode := 0
var free_cam := false
var yaw := 0.0
var opt := {}


static func _static_init() -> void:
	ShaderGlobals.ensure()


## Daylight as daynight.gd has it at 11 in the morning.
func light() -> void:
	var sky := Sky.new()
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/estuary.gdshader")
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY; env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES; env.tonemap_white = 6.0; env.tonemap_exposure = 0.94
	env.glow_enabled = true; env.glow_bloom = 0.04; env.glow_hdr_threshold = 1.1; env.glow_intensity = 0.22
	env.adjustment_enabled = true; env.adjustment_saturation = 0.93; env.adjustment_contrast = 1.025
	env.ssao_enabled = true; env.ssao_radius = 1.4; env.ssao_intensity = 1.6
	env.ambient_light_energy = 0.9
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_DEPTH; env.fog_depth_begin = 350.0; env.fog_depth_end = 1100.0; env.fog_density = 1.0
	env.fog_light_color = Color(0.66, 0.73, 0.8); env.fog_aerial_perspective = 0.6; env.fog_sky_affect = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var e := deg_to_rad(37.0)
	var az := deg_to_rad(150.0)
	var d := Vector3(sin(az) * cos(e), sin(e), -cos(az) * cos(e)).normalized()
	RenderingServer.global_shader_parameter_set("sun_dir", d)
	sun.basis = Basis.looking_at(-d, Vector3.UP)
	sun.light_energy = 1.5; sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS; sun.directional_shadow_max_distance = 120.0
	add_child(sun)
	cam.near = 0.05
	cam.far = 2000.0
	add_child(cam)
	cam.current = true


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="): opt[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
		else: opt[a] = "1"
	Controls.setup()
	light()
	Figure.load_new()
	var t: Track = Track.open(opt.get("--kart-track", "duckmore_provisional"))
	s = Session.new()
	add_child(s)
	s.setup(t, {"karts": int(opt.get("--karts", "8")), "level": int(opt.get("--kart-level", "1")), "laps": int(opt.get("--kart-laps", str(t.laps)))})
	if opt.has("--shots"): shots(opt["--shots"])
	elif opt.has("--cost"): cost()


func _process(dt: float) -> void:
	if not free_cam and s != null: s.karts[s.me].move_camera(cam, dt, mode, yaw)


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed(&"camera"): mode = (mode + 1) % 3
	elif e.is_action_pressed(&"pause"): get_tree().quit()


func wait(sec: float) -> void:
	for i in int(sec * 120.0): await get_tree().physics_frame


func snap(n: String) -> void:
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(String(opt["--shots"]) + "/" + n + ".jpg", 0.92)


func view(from: Vector3, to: Vector3, fov := 45.0) -> void:
	free_cam = true
	cam.fov = fov
	cam.look_at_from_position(from, to)


## Stops the world for a picture from beside kart k: `off` in the kart's own space.
func beside(k: int, off: Vector3, at: Vector3, fov := 40.0) -> void:
	var xf := s.karts[k].global_transform
	view(xf * off, xf * at, fov)


func shots(_dir: String) -> void:
	await wait(1.0)
	beside(0, Vector3(1.7, 1.25, 2.3), Vector3(0, 0.45, 0)); await snap("driver_front")
	beside(0, Vector3(2.6, 0.8, 0.1), Vector3(0, 0.45, 0)); await snap("driver_side")
	beside(0, Vector3(-0.7, 1.35, -0.9), Vector3(0, 0.45, 0.35), 55); await snap("driver_hands")
	s.autopilot = true
	s.race.rng.seed = 5
	s.race_now()
	await wait(3.4)
	free_cam = false
	await snap("grid_chase")
	var g := s.track.stand(s.track.ring(9.0), -2.0)
	view(g * Vector3(0, 1.6, 0), g * Vector3(-1.0, 0.8, -20), 50); await snap("grid_front")
	free_cam = false
	await wait(8.0)
	await snap("race_chase")
	mode = 1; await wait(1.5); await snap("race_seat")
	mode = 0
	for i in 3:
		await wait(5.0)
		await snap("race_chase%d" % (i + 2))
	var b := s.track.stand(62.0, 12.0)
	view(b * Vector3(0, 3.0, 0), s.track.at(80.0), 50)
	await wait(16.0)
	for i in 5000:
		await get_tree().physics_frame
		if s.track.ahead(66.0, s.race.karts[s.race.order[2]].s) > 0.0 and s.track.ahead(66.0, s.race.karts[s.race.order[2]].s) < 2.0:
			view(b * Vector3(0, 1.8, 0), s.track.at(74.0), 50)
			await snap("bend")
			break
	var c := s.track.to_world * Vector3(0, 0, 60)
	view(c + Vector3(-60, 95, 150), c + Vector3(-5, 0, 5), 60); await snap("circuit_above")
	free_cam = false
	mode = 2
	while s.race.state != "over": await get_tree().physics_frame
	await wait(0.5)
	await snap("result")
	get_tree().quit()


## Frame times with every kart in view, with none of the other seven, and the script's own share.
func cost() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	s.autopilot = true
	for round_no in 2:
		for many in [8, 1]:
			for i in range(1, s.karts.size()):
				s.karts[i].visible = many == 8
				s.karts[i].process_mode = Node.PROCESS_MODE_INHERIT if many == 8 else Node.PROCESS_MODE_DISABLED
			s.race_now()
			for part in [["grid", 4.0], ["driving", 12.0]]:
				var fr := []
				var gpu := []
				var ph := []
				if part[0] == "driving":
					while s.race.state == "lights": await get_tree().process_frame
				var end := Time.get_ticks_usec() + int(float(part[1]) * 1e6)
				var last := Time.get_ticks_usec()
				while Time.get_ticks_usec() < end:
					await get_tree().process_frame
					var now := Time.get_ticks_usec()
					fr.append((now - last) / 1000.0)
					last = now
					gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
					ph.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
				fr.sort(); gpu.sort(); ph.sort()
				print("COST %s karts %d %s: mean %.2f ms, median %.2f, slowest 1%% %.2f, card %.2f, physics tick %.2f, draws %d, triangles %dk" % [RenderingServer.get_video_adapter_name(), many, part[0],
					float(part[1]) * 1000.0 / fr.size(), fr[fr.size() / 2], fr[int(fr.size() * 0.99)], gpu[gpu.size() / 2], ph[ph.size() / 2],
					Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)) / 1000])
	get_tree().quit()
