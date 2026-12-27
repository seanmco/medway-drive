extends SubViewport
## The car screen's showroom (look 1): a dark garage with strip lights and a polished floor, in a world of its own, and
## the real car (scripts/show_car.gd, the same body the game drives) turning slowly in it. show_car(style, colour, mods).
## pictures(styles) renders the row of small car pictures, one car at a time.

const ShowCar = preload("res://scripts/show_car.gd")
const TURN := 0.16              # radians a second
const CAR_LAYER := 2            # the car is left out of the room's reflection
const UNSEEN := 4               # only in the reflection

signal picture_made(style: String, tex: Texture2D)

static var small := {}          # style -> Texture2D, kept between openings

var game: Node = null
var turning := true
var spin: Node3D
var cam: Camera3D
var env: Environment
var _car: Node3D = null
var _parts := {}
var _style := ""
var _small_vp: SubViewport = null
var _leaving := false


func _init() -> void:
	own_world_3d = true
	msaa_3d = Viewport.MSAA_4X
	screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	handle_input_locally = false
	gui_disable_input = true


func _ready() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#040507")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8fa3c4")
	env.ambient_light_energy = 0.10
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.5
	env.ssr_enabled = true
	env.ssr_max_steps = 96
	env.ssr_fade_in = 0.05
	env.ssr_fade_out = 1.0
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.2
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_room()
	spin = Node3D.new()
	add_child(spin)
	cam = Camera3D.new()
	cam.fov = 30.0
	cam.near = 0.1
	cam.far = 60.0
	cam.cull_mask = 1 | CAR_LAYER
	add_child(cam)
	aim(1.0)


## The car stands right of the middle, so the words on the left have the dark wall to themselves.
func aim(_aspect: float) -> void:
	cam.look_at_from_position(Vector3(0.0, 1.45, 10.6), Vector3(0.0, 0.86, 0.0))
	cam.h_offset = -1.35
	cam.v_offset = -0.42


func _mat(col: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func _slab(size_v: Vector3, at: Vector3, m: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size_v
	var mi := MeshInstance3D.new()
	mi.mesh = b
	mi.material_override = m
	mi.position = at
	add_child(mi)
	return mi


func _tex(folder: String, per_m: float, tint: Color, rough: float) -> StandardMaterial3D:
	var m := _mat(tint, rough)
	var p := "res://assets/tex/%s/col.jpg" % folder
	if ResourceLoader.exists(p):
		# not load(): a worker building the town may be loading the same file and waiting for this thread (scripts/warmup.gd)
		var got := []
		game._worker(func() -> void: got.append(load(p)), true)
		while got.is_empty():
			game._rs_flush("rs queue")
			OS.delay_usec(300)
		m.albedo_texture = got[0]
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * per_m
	return m


func _strip(size_v: Vector3, at: Vector3, col: Color, energy: float) -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(col.r * energy, col.g * energy, col.b * energy)
	_slab(size_v, at, m).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _lamp(at: Vector3, col: Color, energy: float, reach: float, shadow := false, aim_at := Vector3.ZERO, angle := 60.0) -> void:
	var l := SpotLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.spot_range = reach
	l.spot_angle = angle
	l.spot_attenuation = 0.8
	l.light_size = 0.6
	l.shadow_enabled = shadow
	l.shadow_blur = 2.0
	l.light_specular = 0.0       # paint, glass and floor show the strips themselves (the probe), not round lamps
	add_child(l)
	l.look_at_from_position(at, aim_at, Vector3.UP if absf((aim_at - at).normalized().y) < 0.98 else Vector3.RIGHT)


func _room() -> void:
	var white := Color("#e9f1ff")
	var warm := Color("#ffb066")
	var wall := _tex("stock_brick_gemini", 0.35, Color(0.34, 0.34, 0.36), 0.85)
	var conc := _tex("Concrete048", 0.3, Color(0.42, 0.43, 0.45), 0.8)
	var floor_m := _tex("Concrete048", 0.22, Color(0.16, 0.165, 0.175), 0.16)
	floor_m.metallic_specular = 0.7
	_slab(Vector3(30, 0.2, 24), Vector3(0, -0.1, 0), floor_m)
	_slab(Vector3(30, 6.0, 0.3), Vector3(0, 3.0, -7.0), wall)
	_slab(Vector3(30, 0.3, 24), Vector3(0, 5.2, 0), conc)
	for x in [-9.0, -3.0, 3.0, 9.0]:                       # piers against the back wall
		_slab(Vector3(0.55, 5.2, 0.5), Vector3(x, 2.6, -6.7), conc)
		_slab(Vector3(0.35, 0.4, 14.0), Vector3(x, 4.9, 0.0), conc)      # and the beams they carry
	# strip lights: two rows over the car, one long one low on the wall behind
	for z in [-2.1, 2.3]:
		for x in [-4.6, 0.0, 4.6]:
			_strip(Vector3(3.6, 0.05, 0.14), Vector3(x, 4.35, z), white, 6.0)
	for x in [0.0, 6.0]:           # and a row that shows, hung before the back wall
		_strip(Vector3(4.4, 0.05, 0.08), Vector3(x, 3.62, -5.6), white, 1.9)
		for end in [-1.9, 1.9]: _slab(Vector3(0.025, 1.5, 0.025), Vector3(x + end, 4.38, -5.6), conc)
	for x in [0.0, 6.0]:           # between the piers, and none behind the words
		_strip(Vector3(5.2, 0.035, 0.03), Vector3(x, 0.32, -6.62), warm, 1.9)
	# the light they give
	_lamp(Vector3(-2.2, 4.3, 2.8), white, 6.2, 12.0, true, Vector3(0, 0.3, 0))
	_lamp(Vector3(3.6, 4.3, 2.4), white, 5.0, 12.0, false, Vector3(0.3, 0.4, 0))
	_lamp(Vector3(0.0, 4.3, -2.6), white, 8.0, 12.0, false, Vector3(0, 0.5, 0))
	_lamp(Vector3(-6.0, 1.6, 5.5), Color("#cfe0ff"), 3.0, 14.0, false, Vector3(0, 0.6, 0), 40.0)      # a soft fill from the front
	for x in [-6.0, 0.0, 6.0]:                             # the wall, washed from above
		_lamp(Vector3(x, 4.7, -5.2), white, 1.6, 8.0, false, Vector3(x, 0.4, -7.0), 48.0)
	for x in [-1.4, 1.4, 4.6, 7.4]:
		var o := OmniLight3D.new()
		o.light_color = warm
		o.light_energy = 0.55
		o.omni_range = 4.0
		o.light_specular = 0.0
		o.position = Vector3(x, 0.3, -5.9)
		add_child(o)
	# large soft panels in front, at the sides and high at the back: the camera does not see them (layer 4), only the
	# reflection does, so that the edges of a black car show as well as a white one's
	for p in [[Vector3(9.0, 0.9, 0.05), Vector3(-1.0, 2.9, 7.6), 6.0], [Vector3(9.0, 0.16, 0.05), Vector3(0.0, 1.05, 7.6), 4.0],
			[Vector3(0.05, 1.1, 7.0), Vector3(-10.5, 2.4, 0.5), 5.0], [Vector3(0.05, 1.1, 7.0), Vector3(10.5, 2.4, 0.5), 5.0],
			[Vector3(15.0, 0.45, 0.05), Vector3(0.0, 2.9, -6.0), 3.4]]:
		var panel := StandardMaterial3D.new()
		panel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		panel.albedo_color = Color(white.r * p[2], white.g * p[2], white.b * p[2])
		panel.cull_mode = BaseMaterial3D.CULL_DISABLED
		var pi := _slab(p[0], p[1], panel)
		pi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pi.layers = UNSEEN
	# the turntable: a thin lit ring let into the floor
	var ring := TorusMesh.new()
	ring.inner_radius = 2.965
	ring.outer_radius = 3.0
	ring.rings = 128
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(warm.r * 1.6, warm.g * 1.6, warm.b * 1.6)
	var ri := MeshInstance3D.new()
	ri.mesh = ring
	ri.material_override = rm
	ri.scale = Vector3(1, 0.4, 1)
	ri.position.y = 0.004
	ri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ri)
	# what the room's floor reflects, and what the car does (with the soft panels)
	for who in [[1, 1], [1 | UNSEEN, CAR_LAYER]]:
		var rp := ReflectionProbe.new()
		rp.size = Vector3(29, 6.4, 15.6)
		rp.position = Vector3(0, 2.4, 0.4)
		rp.origin_offset = Vector3(0, -1.2, 0)
		rp.box_projection = true
		rp.interior = true
		rp.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		rp.enable_shadows = false
		rp.cull_mask = who[0]
		rp.reflection_mask = who[1]
		rp.update_mode = ReflectionProbe.UPDATE_ONCE
		add_child(rp)


func _process(dt: float) -> void:
	if turning and render_target_update_mode != SubViewport.UPDATE_DISABLED:
		spin.rotation.y += TURN * dt


func open(size_px: Vector2i) -> void:
	size = size_px
	# bright lines on dark paint step badly with MSAA alone: drawn larger and brought down, except in very large windows
	scaling_3d_scale = clampf(2400.0 / size_px.x, 1.0, 1.5)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS


func close() -> void:
	render_target_update_mode = SubViewport.UPDATE_DISABLED


## Gone for good; the row of small pictures, if it is being made, first finishes the one it is at.
func leave() -> void:
	close()
	_leaving = true
	if _small_vp == null: queue_free()


## The car as it would be driven: the style, its paint (negative red: the maker's colour, linear) and the fitted parts.
func show_car(style: String, col: Color, mods = null) -> void:
	if _car != null:
		spin.remove_child(_car)
		_car.queue_free()
	game.hold_cars()
	var c := ShowCar.make(style, col)
	game.free_cars()
	_car = c.root
	_parts = c.parts
	_style = style
	_car.position.y = float(c.origin_y)
	spin.add_child(_car)
	_layers(_car)
	_polish(_car, {})
	if mods != null: CarModel.fit_mods(_parts, mods)
	CarModel.set_lights(_parts, true)


## The lacquer coat of the game's paint only mirrors the sky, and there is none in here: the same colour with the shine
## in the paint itself, so that the room's lights run along it.
static func _polish(n: Node, done: Dictionary) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		var mi := n as MeshInstance3D
		mi.material_override = _shine(mi.material_override, done)
		for s in mi.mesh.get_surface_count():
			mi.set_surface_override_material(s, _shine(mi.get_surface_override_material(s) if mi.get_surface_override_material(s) != null else mi.mesh.surface_get_material(s), done))
	for k in n.get_children(): _polish(k, done)


static func _shine(m: Material, done: Dictionary) -> Material:
	if not m is StandardMaterial3D or not (m as StandardMaterial3D).clearcoat_enabled: return m
	if not done.has(m):
		var p: StandardMaterial3D = m.duplicate()
		p.clearcoat_enabled = false
		p.roughness = 0.13
		p.metallic_specular = 0.85
		done[m] = p
	return done[m]


static func _layers(n: Node) -> void:
	if n is VisualInstance3D and not n is Light3D: (n as VisualInstance3D).layers = CAR_LAYER
	for k in n.get_children(): _layers(k)


# ---------- the row of small pictures ----------

const SMALL := Vector2i(320, 180)

func pictures(styles: Array) -> void:
	var missing := styles.filter(func(k) -> bool: return not small.has(k))
	if missing.is_empty() or _small_vp != null or DisplayServer.get_name() == "headless": return
	_small_vp = SubViewport.new()
	_small_vp.own_world_3d = true
	_small_vp.size = SMALL
	_small_vp.transparent_bg = true
	_small_vp.msaa_3d = Viewport.MSAA_8X
	_small_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_small_vp)
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#cdd8ea")
	e.ambient_light_energy = 0.7
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = e
	_small_vp.add_child(we)
	for l in [[Vector3(-35, 35, 0), 1.5], [Vector3(-60, -120, 0), 1.3], [Vector3(-8, 80, 0), 0.6]]:
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = l[0]
		sun.light_energy = l[1]
		_small_vp.add_child(sun)
	var c := Camera3D.new()
	c.fov = 12.6
	_small_vp.add_child(c)
	c.look_at_from_position(Vector3(-9.6, 3.0, 13.2), Vector3(0, 0.72, 0))
	for k in missing:
		while not game.park_lock.try_lock(): await get_tree().process_frame
		var car := ShowCar.make(k, Color(-1, 0, 0))
		game.free_cars()
		(car.root as Node3D).position.y = float(car.origin_y)
		_small_vp.add_child(car.root)
		await get_tree().process_frame
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		if _leaving: break
		var t := ImageTexture.create_from_image(_small_vp.get_texture().get_image())
		small[k] = t
		picture_made.emit(k, t)
		car.root.queue_free()
		await get_tree().process_frame
	_small_vp.queue_free()
	_small_vp = null
	if _leaving: queue_free()