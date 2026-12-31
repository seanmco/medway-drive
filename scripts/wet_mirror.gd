extends Node
## The mirror picture for wet roads: only what gives light, drawn once more at a quarter of the size, each thing as far below its
## own ground as it stands above it. No second camera on the world: it has a small world of its own.
##   add_wall(mesh, transform)     the wall mesh of a tile (returns a node: free it with the tile)
##   set_lamps(lamps)              StreetLamps._near, when that list changes
##   set_lights([[place, height above ground, colour x strength, size Vector2], ...])   cars and signs, every frame
##   set_blocks([...])             bodies of near cars, every frame
##   update(camera)                every frame, after the camera has moved
var quality := 2:
	set(q): quality = q; _size()
var sky := Color.BLACK:               # what is seen where nothing stands: black at night, the grey sky by day
	set(c):
		if c.is_equal_approx(sky): return
		sky = c
		cam.environment.background_color = c.linear_to_srgb()
var soft := SubViewport.new()
var sharp := SubViewport.new()
var half := SubViewport.new()
var _blur0 := ColorRect.new()
var cam := Camera3D.new()
var _lamps := MultiMeshInstance3D.new()
var _lights := MultiMeshInstance3D.new()
var _wall := ShaderMaterial.new()
var _house := ShaderMaterial.new()
var _fuel := {}                     # material of the fuel stations -> what the mirror draws it with
var _blocks := MultiMeshInstance3D.new()
var day := Color(0.006, 0.007, 0.010):       # what unlit walls give back: near black at night, about (0.2, 0.21, 0.22) by day
	set(c):
		if c.is_equal_approx(day): return
		day = c
		for m: ShaderMaterial in [_wall, _house] + _fuel.values(): m.set_shader_parameter("ambient", Vector3(c.r, c.g, c.b))
		cam.environment.ambient_light_color = Color(maxf(c.r, 0.03), maxf(c.g, 0.024), maxf(c.b, 0.018)).linear_to_srgb()      # (landmarks: a little lamp light at night)
var _blur := ColorRect.new()

func _init() -> void:
	_wall.shader = load("res://shaders/mirror_wall.gdshader")
	_house.shader = load("res://shaders/mirror_house.gdshader")
	for v in [soft, half, sharp]: v.use_hdr_2d = true; v.msaa_3d = Viewport.MSAA_DISABLED; v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	sharp.own_world_3d = true; sharp.world_3d = World3D.new(); soft.disable_3d = true; half.disable_3d = true
	half.add_child(sharp); soft.add_child(half); add_child(soft)            # the innermost is drawn first
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_sky_contribution = 0.0; e.ambient_light_energy = 1.0; e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	cam.environment = e; sharp.add_child(cam); cam.current = true
	for k in 2:
		var mi: MultiMeshInstance3D = [_lamps, _lights][k]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.use_colors = true
		var q := QuadMesh.new(); q.size = Vector2(1, 1); mm.mesh = q; mi.multimesh = mm; var m := ShaderMaterial.new(); m.shader = load("res://shaders/mirror_card.gdshader"); m.set_shader_parameter("lamps", k == 0); mi.material_override = m
		mi.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5); sharp.add_child(mi)
	var bk := MultiMesh.new(); bk.transform_format = MultiMesh.TRANSFORM_3D; bk.use_custom_data = true; var bx := BoxMesh.new(); bx.size = Vector3.ONE; bk.mesh = bx; _blocks.multimesh = bk
	var bs := ShaderMaterial.new(); bs.shader = load("res://shaders/mirror_block.gdshader"); _blocks.material_override = bs; _blocks.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5); sharp.add_child(_blocks)
	var bm := ShaderMaterial.new(); bm.shader = load("res://shaders/mirror_soft.gdshader"); bm.set_shader_parameter("wide", true); _blur.material = bm; soft.add_child(_blur)
	var b0 := ShaderMaterial.new(); b0.shader = bm.shader; _blur0.material = b0; half.add_child(_blur0)

func _ready() -> void:
	(_blur0.material as ShaderMaterial).set_shader_parameter("src", sharp.get_texture()); (_blur.material as ShaderMaterial).set_shader_parameter("src", half.get_texture())
	RenderingServer.global_shader_parameter_set("wet_sharp", sharp.get_texture()); RenderingServer.global_shader_parameter_set("wet_soft", soft.get_texture())
	_size(); get_tree().root.size_changed.connect(_size)

func _size() -> void:
	if not is_inside_tree(): return
	var r := Vector2(get_tree().root.size); var h: int = [270, 360, 450, 540][quality]; var w := int(round(h * r.x / maxf(r.y, 1.0)))
	sharp.size = Vector2i(w, h); soft.size = Vector2i(w / 2, h / 4); _blur.size = Vector2(soft.size); half.size = soft.size; _blur0.size = _blur.size

## Dry, or on Low, the pictures are not drawn, and one that was never drawn holds whatever the card's memory held before: road
## lines, which read it on every preset, then glowed white and pink. So without a mirror the road reads plain black.
var _shown := true
var _black: ImageTexture
func _show(on: bool) -> void:
	if on == _shown: return
	_shown = on
	if _black == null:
		var i := Image.create(4, 4, false, Image.FORMAT_RGBH); i.fill(Color.BLACK); _black = ImageTexture.create_from_image(i)
	RenderingServer.global_shader_parameter_set("wet_sharp", sharp.get_texture() if on else _black)
	RenderingServer.global_shader_parameter_set("wet_soft", soft.get_texture() if on else _black)

func add_wall(mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var m := MeshInstance3D.new(); m.mesh = mesh; m.transform = at; m.material_override = _wall; m.extra_cull_margin = 40.0
	sharp.add_child(m); return m

## A mesh of a hand-made street or a landmark, with its own materials: turned upside down about its ground.
func add_model(src: MeshInstance3D, ground: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = src.mesh
	m.material_override = src.material_override
	for s in src.get_surface_override_material_count(): m.set_surface_override_material(s, src.get_surface_override_material(s))
	m.visibility_range_begin = src.visibility_range_begin
	m.visibility_range_end = src.visibility_range_end
	m.transform = Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3(0, 2.0 * ground, 0)) * src.global_transform
	sharp.add_child(m)
	return m

## A fuel station (its model for the middle distance, at every distance): its lit signs and pumps, without the glass.
func add_station(src: MeshInstance3D, ground: float) -> MeshInstance3D:
	var m := add_model(src, ground)
	m.visibility_range_begin = 0.0
	for s in src.mesh.get_surface_count():
		var had := src.mesh.surface_get_material(s)
		if not _fuel.has(had):
			var n := ShaderMaterial.new()
			n.shader = load("res://shaders/mirror_fuel.gdshader")
			n.set_shader_parameter("ambient", Vector3(day.r, day.g, day.b))
			if had is ShaderMaterial:
				for p in ["color_tex", "glow_tex"]: n.set_shader_parameter(p, (had as ShaderMaterial).get_shader_parameter(p))
			else: n.set_shader_parameter("clear", true)
			_fuel[had] = n
		m.set_surface_override_material(s, _fuel[had])
	return m

## Houses of the house kit (their plain far shape), each about its own foot.
func add_houses(src: MultiMeshInstance3D) -> MultiMeshInstance3D:
	var m := MultiMeshInstance3D.new()
	m.multimesh = src.multimesh
	m.transform = src.global_transform
	m.custom_aabb = src.custom_aabb
	m.material_override = _house
	m.extra_cull_margin = 40.0
	sharp.add_child(m)
	return m

func set_lamps(list: Array) -> void:
	var mm := _lamps.multimesh; mm.instance_count = 0; mm.instance_count = list.size()
	for i in list.size():
		var l: Array = list[i]; var c: Vector3 = l[1]; c = c / maxf(c.x, maxf(c.y, c.z)); var s := clampf(float(l[3]) / 8.0, 0.35, 1.8); var b := 42.0 * clampf(float(l[3]) / 5.0, 0.12, 1.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.34 * s, 0.26 * s, 1)), l[0])); mm.set_instance_custom_data(i, Color(c.x * b, c.y * b, c.z * b, l[3])); mm.set_instance_color(i, Color(l[2], 0, 0, 1))

func set_lights(list: Array) -> void:
	var mm := _lights.multimesh
	if mm.instance_count < list.size(): mm.instance_count = list.size() + 16
	mm.visible_instance_count = list.size()
	for i in list.size():
		var l: Array = list[i]; var s: Vector2 = l[3]; mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(s.x, s.y, 1)), l[0])); mm.set_instance_custom_data(i, Color(l[2].x, l[2].y, l[2].z, l[1]))

## Bodies of near cars, so no lamp shines through them: [[Transform3D of a box 1 x 1 x 1, its ground height], ...]
func set_blocks(list: Array) -> void:
	var mm := _blocks.multimesh
	if mm.instance_count < list.size(): mm.instance_count = list.size() + 16
	mm.visible_instance_count = list.size()
	for i in list.size(): mm.set_instance_transform(i, list[i][0]); mm.set_instance_custom_data(i, Color(list[i][1], 0, 0, 0))

func update(c: Camera3D, wet: float, now: float) -> void:
	var on := wet > 0.02 and quality > 0
	for v in [sharp, half, soft]: v.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	_show(on)
	if not on: return
	cam.global_transform = c.global_transform; cam.fov = c.fov; cam.near = c.near; cam.far = 300.0; cam.keep_aspect = c.keep_aspect
	(_lamps.material_override as ShaderMaterial).set_shader_parameter("now", now)
