extends Node
## Where rain cannot fall: tops of roofs, bridges, canopies and tunnels seen from above, in a small world of their own.
##   add(mesh, transform)   anything that keeps rain off (returns a node: free it with its tile, then call refresh())
##   update(camera place)   every frame; it draws only after 16 m of driving or when something was added
const SIZE := 128.0
var vp := SubViewport.new()
var _cam := Camera3D.new()
var _m := ShaderMaterial.new()
var _at := Vector2(1e9, 1e9)
func _init() -> void:
	vp.size = Vector2i(512, 512); vp.own_world_3d = true; vp.world_3d = World3D.new(); vp.use_hdr_2d = true; vp.msaa_3d = Viewport.MSAA_DISABLED; vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color.BLACK; e.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED; e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_cam.environment = e; _cam.projection = Camera3D.PROJECTION_ORTHOGONAL; _cam.size = SIZE; _cam.near = 1.0; _cam.far = 700.0; _cam.basis = Basis(Vector3.RIGHT, -PI / 2)
	vp.add_child(_cam); _cam.current = true; add_child(vp); _m.shader = load("res://shaders/cover_height.gdshader")
func _ready() -> void: RenderingServer.global_shader_parameter_set("rain_cover_map", vp.get_texture())
func add_houses(src: MultiMeshInstance3D) -> MultiMeshInstance3D:
	var i := MultiMeshInstance3D.new()
	i.multimesh = src.multimesh
	i.transform = src.global_transform
	i.custom_aabb = src.custom_aabb
	i.material_override = _m
	vp.add_child(i)
	refresh()
	return i
func add(mesh: Mesh, at: Transform3D) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = mesh; i.transform = at; i.material_override = _m; vp.add_child(i); refresh(); return i
func refresh() -> void: _at = Vector2(1e9, 1e9)
func update(p: Vector3) -> void:
	var c := (Vector2(p.x, p.z) / 16.0).round() * 16.0
	if c == _at: return
	_at = c; var y0 := p.y - 100.0; _cam.position = Vector3(c.x, p.y + 350.0, c.y)
	RenderingServer.global_shader_parameter_set("rain_cover_rect", Vector4(c.x - SIZE * 0.5, c.y - SIZE * 0.5, 1.0 / SIZE, y0)); vp.render_target_update_mode = SubViewport.UPDATE_ONCE
