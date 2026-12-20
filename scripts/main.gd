extends Node3D
## Medway Drive: streams 1 km map tiles around the car, builds them on worker threads,
## and runs the camera, HUD, menu and the automatic test (--autotest).

const TILE := 1000.0
const PAINTS := [["Factory colour", ""], ["White", "#ececec"], ["Black", "#111214"], ["Silver", "#a8adb3"], ["Grey", "#4a4e54"],
	["Blue", "#1d4fa8"], ["Red", "#a3121a"], ["Yellow", "#e6b800"], ["Orange", "#e0601a"], ["Green", "#1f5a3a"]]
const SPOTS := [
	["Rochester", "High Street", 51.3887, 0.5040],
	["Strood", "Town centre", 51.3945, 0.4930],
	["Chatham", "Town centre", 51.3825, 0.5260],
	["Gillingham", "High Street", 51.3880, 0.5480],
	["Rainham", "Town centre", 51.3620, 0.6090],
	["Walderslade", "Village", 51.3420, 0.5280],
	["Hoo St Werburgh", "Hoo Peninsula", 51.4180, 0.5640],
	["Isle of Grain", "Hoo Peninsula", 51.4570, 0.7140],
]

var load_r := 2600.0
var unload_r := 3400.0
var max_jobs := 4
var high_quality := true          # true on High and Ultra
var quality := 2                  # 0 Low, 1 Medium, 2 High, 3 Ultra
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]

var meta := {}
var index := {}
var tiles := {}
var jobs := 0
var car: Car
var traffic: Traffic
var cam: Camera3D
var cam_dir := Vector3.FORWARD
var cam_mode := 0
var env: Environment
var sun: DirectionalLight3D
var ground: MeshInstance3D
var water: MeshInstance3D
var terrain_mat: ShaderMaterial
var far_mat: ShaderMaterial
var water_level := 1.0
var layer_mats: Array[Material] = []
var wall_mat: ShaderMaterial
var roof_mat: StandardMaterial3D
var tiles_mat: ShaderMaterial
var tube_mat: ShaderMaterial
var glow_mat: StandardMaterial3D
var cut_mats: Array[ShaderMaterial] = []
var cut_t := 0.0
var car_below := false
var tree_mesh: ArrayMesh
var tree_far_mesh: ArrayMesh
var mask_img: Image
var water_map_tex: Texture2D
var spawn_point := Vector3.ZERO
var waiting_spawn := false
var playing := false
var trouble_t := 0.0
var flip_t := 0.0
var hud_t := 0.0
var msg_t := 0.0

var menu: Control
var hud: Control
var speed_lbl: Label
var name_lbl: Label
var ref_lbl: Label
var ref_box: PanelContainer
var name_box: PanelContainer
var place_lbl: Label
var msg_lbl: Label
var load_lbl: Label
var load_screen: Control
var load_aerial: TextureRect
var load_bar: ProgressBar
var load_tip: Label
var load_t := 0.0
const LOAD_TIPS := ["Press M for the big map. Click anywhere on it to set a sat nav destination.",
	"Hold the right mouse button and drag to look around the car.",
	"Press C to change camera, R to get back onto the road.",
	"Every street, hill and building comes from open map and LIDAR data of the real Medway towns.",
	"Pick a different car and colour from the start menu.",
	"Press F to switch between high and fast graphics."]
var fps_lbl: Label
var minimap: Control
var big_map: Control = null
var nav: Nav = null
var nav_box: PanelContainer
var nav_lbl: Label
var dest = null              # Vector2 or null
var dest_name := ""
var route_pts := PackedVector2Array()
var route_steps := []
var route_left := 0.0
var _off_route_t := 0.0
var sign_mat: StandardMaterial3D

var autotest := false


func _ready() -> void:
	max_jobs = clampi(OS.get_processor_count() - 2, 2, 6)
	Terrain.setup()
	water_level = Terrain.water_level
	meta = JSON.parse_string(FileAccess.get_file_as_string("res://data/meta.json"))
	for k in JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/index.json")):
		index[k] = true
	var mask_tex: Texture2D = load("res://data/water_mask.png")
	mask_img = mask_tex.get_image()
	if mask_img.is_compressed():
		mask_img.decompress()
	water_map_tex = load("res://data/water_map.png")
	autotest = "--autotest" in OS.get_cmdline_user_args()
	_setup_world(mask_tex)
	_setup_ui()
	tiles["global"] = {"state": "loading", "keep": true, "i": 0, "j": 0}
	jobs += 1
	WorkerThreadPool.add_task(_job.bind("global"))
	autotest = "--autotest" in OS.get_cmdline_user_args()
	if autotest:
		_run_autotest()


# ---------- world setup ----------

func _setup_world(mask_tex: Texture2D) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY
	var psm:=ShaderMaterial.new()
	psm.shader=load("res://shaders/estuary.gdshader")
	var sky := Sky.new()
	sky.sky_material = psm
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.94
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.22
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.66, 0.73, 0.8)
	env.fog_density = 0.00038
	env.fog_sun_scatter = 0.2
	env.fog_aerial_perspective = 0.6
	env.fog_sky_affect = 0.4
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.93
	env.adjustment_contrast = 1.025
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38.0, -128.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.5
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.shadow_blur = 1.2
	add_child(sun)
	var gcfg := ConfigFile.new()
	gcfg.load("user://settings.cfg")
	quality = int(gcfg.get_value("graphics", "preset", 2))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			quality = int(a.substr(10))   # tests and benchmarks pick a preset
	_apply_quality()

	var surface: Shader = load("res://shaders/surface.gdshader")
	var land := ShaderMaterial.new(); land.shader = surface
	land.set_shader_parameter("grain", 0.35); land.set_shader_parameter("rough", 0.92)
	var road := ShaderMaterial.new(); road.shader = surface
	road.set_shader_parameter("grain", 0.3); road.set_shader_parameter("rough", 0.78)
	var marks := ShaderMaterial.new(); marks.shader = surface
	marks.set_shader_parameter("grain", 0.12); marks.set_shader_parameter("rough", 0.6)
	var wmat := ShaderMaterial.new(); wmat.shader = load("res://shaders/water.gdshader")
	# land, water, rail, pavement, footpath, minor road, major road, markings
	layer_mats = [land, wmat, road, land, land, road, road, marks]
	wall_mat = ShaderMaterial.new()
	wall_mat.shader = load("res://shaders/walls.gdshader")
	tiles_mat = ShaderMaterial.new()
	tiles_mat.shader=load("res://shaders/tiles.gdshader")
	roof_mat = StandardMaterial3D.new()
	roof_mat.vertex_color_use_as_albedo = true
	roof_mat.roughness = 0.85
	tube_mat = ShaderMaterial.new()
	tube_mat.shader = load("res://shaders/tunnel.gdshader")
	glow_mat = StandardMaterial3D.new()
	glow_mat.albedo_color = Color(1.0, 0.95, 0.85)
	glow_mat.emission_enabled = true
	glow_mat.emission = Color(1.0, 0.93, 0.8)
	glow_mat.emission_energy_multiplier = 3.0

	# LIDAR ground: each tile gets its own copy of this material with its land cover map
	var rect := Vector4(meta.x0, meta.z0, meta.w, meta.h)
	terrain_mat = ShaderMaterial.new()
	terrain_mat.shader = load("res://shaders/terrain.gdshader")
	terrain_mat.set_shader_parameter("mask", mask_tex)
	terrain_mat.set_shader_parameter("rect", rect)
	terrain_mat.set_shader_parameter("water_level", water_level)
	far_mat = terrain_mat.duplicate()
	ground = MeshInstance3D.new()
	ground.mesh = _far_ground()
	ground.material_override = far_mat
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground)
	cut_mats = [wmat, land, road, marks]
	# the river and the sea at mid tide; the water map keeps it off low-lying land
	var plane := PlaneMesh.new()
	plane.size = Vector2(9000, 9000)
	wmat.set_shader_parameter("mask", mask_tex)
	wmat.set_shader_parameter("rect", rect)
	water = MeshInstance3D.new()
	water.mesh = plane
	water.material_override = wmat.duplicate()
	(water.material_override as ShaderMaterial).set_shader_parameter("use_mask", true)
	cut_mats.append(water.material_override)
	water.position.y = water_level
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)

	tree_mesh = _make_tree_mesh()
	tree_far_mesh = _make_far_tree_mesh()

	car = Car.new()
	add_child(car)
	nav = Nav.new()
	WorkerThreadPool.add_task(nav.load_all)
	traffic = Traffic.new()
	traffic.game = self
	add_child(traffic)
	car.freeze = true
	car.collision_mask = 3
	cam = Camera3D.new()
	cam.far = load_r + 200.0
	cam.near = 0.1
	add_child(cam)
	cam.current = true
	cam.position = Vector3(0, 300, 300)
	cam.look_at(Vector3.ZERO)


## The whole map at 50 m, for the distance beyond the detailed tiles.
func _far_ground() -> ArrayMesh:
	var c: Dictionary = Terrain.info.get("coarse", {})
	if c.is_empty():
		var pm := PlaneMesh.new()
		pm.size = Vector2(30000, 30000)
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, pm.get_mesh_arrays())
		return am
	var raw := FileAccess.get_file_as_bytes("res://data/terrain/coarse.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var w := int(c.w)
	var h := int(c.h)
	var r: float = c.res
	var v := PackedVector3Array()
	var nr := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	v.resize(w * h)
	nr.resize(w * h)
	uv.resize(w * h)
	for j in h:
		for i in w:
			# a little low, so it never shows through the detailed ground
			v[j * w + i] = Vector3(c.x0 + i * r, raw.decode_s16((j * w + i) * 2) * 0.1 - 2.0, c.z0 + j * r)
			uv[j * w + i] = Vector2(-1, -1)
	for j in h:
		for i in w:
			var hl := v[j * w + maxi(i - 1, 0)].y
			var hr := v[j * w + mini(i + 1, w - 1)].y
			var hu := v[maxi(j - 1, 0) * w + i].y
			var hd := v[mini(j + 1, h - 1) * w + i].y
			nr[j * w + i] = Vector3((hl - hr) / (2.0 * r), 1.0, (hu - hd) / (2.0 * r)).normalized()
	for j in h - 1:
		for i in w - 1:
			var k := j * w + i
			idx.append_array(PackedInt32Array([k, k + 1, k + w, k + 1, k + w + 1, k + w]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nr
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Graphics presets. Medium is the RTX 3050 target (1080p, 45 fps); Low is for weaker cards; High is the old
## "high"; Ultra adds longer shadows, indirect light and more traffic. Each row:
## traffic, shadow distance, shadow atlas, load radius, haze start, MSAA, render scale, SSR, SSAO, SSIL.
const QUALITY := [
	[15, 110.0, 2048, 900.0, 160.0, Viewport.MSAA_DISABLED, 0.67, false, false, false],
	[25, 170.0, 4096, 1050.0, 230.0, Viewport.MSAA_DISABLED, 0.8, false, true, false],
	[45, 300.0, 8192, 1350.0, 350.0, Viewport.MSAA_4X, 1.0, true, true, false],
	[60, 450.0, 8192, 1350.0, 420.0, Viewport.MSAA_4X, 1.0, true, true, true],
]

func _apply_quality() -> void:
	quality = clampi(quality, 0, QUALITY.size() - 1)
	var q: Array = QUALITY[quality]
	high_quality = quality >= 2
	if traffic:
		traffic.max_cars = q[0]
	env.ssao_enabled = q[8]
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	env.ssil_enabled = q[9]
	env.ssr_enabled = q[7]
	env.ssr_max_steps = 64
	env.sdfgi_enabled = false
	sun.directional_shadow_max_distance = q[1]
	# haze: everything fades out before the edge of what is loaded, so nothing beyond it is drawn
	load_r = q[3]
	unload_r = load_r + 525.0
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = q[4]
	env.fog_depth_end = load_r - 250.0
	env.fog_depth_curve = 1.6
	env.fog_density = 1.0
	if cam:
		cam.far = load_r + 200.0
	var vp := get_viewport()
	vp.msaa_3d = q[5]
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.scaling_3d_scale = q[6]
	# below full size, FSR 1 sharpens the upscaled picture (cheap, works on every card)
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if q[6] < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	vp.fsr_sharpness = 0.3
	RenderingServer.directional_shadow_atlas_set_size(q[2], true)


func _save_quality() -> void:
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	cfg.set_value("graphics", "preset", quality)
	cfg.save("user://settings.cfg")

## Distant trees: one low crown, no trunk.
func _make_far_tree_mesh() -> ArrayMesh:
	var leaf:=ShaderMaterial.new()
	leaf.shader=load("res://shaders/foliage.gdshader")
	var blob := SphereMesh.new()
	blob.radius = 2.8
	blob.height = 5.6
	blob.radial_segments = 6
	blob.rings = 3
	var arr: Array = blob.get_mesh_arrays()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in v.size():
		var q:=v[i]
		v[i]*=1.0+0.15*sin(q.dot(Vector3(4.3,11.2,2.7)))
		v[i] += Vector3(0, 5.2, 0)
	arr[Mesh.ARRAY_VERTEX] = v
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	am.surface_set_material(0, leaf)
	return am


func _make_tree_mesh() -> ArrayMesh:
	var am := ArrayMesh.new()
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.22, 0.16, 0.11)
	bark.roughness = 0.95
	var leaf:=ShaderMaterial.new()
	leaf.shader=load("res://shaders/foliage.gdshader")
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.27
	trunk.height = 3.4
	trunk.radial_segments = 6
	trunk.rings = 1
	var blob1 := SphereMesh.new()
	blob1.radius = 2.6
	blob1.height = 4.4
	blob1.radial_segments = 9
	blob1.rings = 5
	var blob2 := SphereMesh.new()
	blob2.radius = 1.9
	blob2.height = 3.2
	blob2.radial_segments = 8
	blob2.rings = 4
	var parts := [[trunk, Vector3(0, 1.7, 0), bark], [blob1, Vector3(0, 5.0, 0), leaf], [blob2, Vector3(0.9, 6.5, 0.5), leaf], [blob2, Vector3(-0.8, 6.0, -0.7), leaf]]
	for p in parts:
		var arr: Array = p[0].get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			if p[2] == leaf:
				var q := v[i]
				var jitter := 1.0+0.12*sin(q.dot(Vector3(13.1,7.4,4.3)))+0.07*cos(q.dot(Vector3(3.9,11.2,1.1)))
				v[i] *= jitter
			v[i] += p[1]
		arr[Mesh.ARRAY_VERTEX] = v
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(am.get_surface_count() - 1, p[2])
	return am


# ---------- tile streaming ----------

var aerial := false
var centre3 := Vector2.ZERO
var altitude := 315.0
var heading := 0.0
var tilt := 0.0
var pan := false
var rotate := false
var drag_length := 0.0
var sky_hint: Label
var held_pos := Vector3.ZERO
var held_velocity:=Vector3.ZERO
var held_spin:=Vector3.ZERO

func aerial_open(at:Vector2) -> void:
	if waiting_spawn or aerial or streaming_hold: return
	if big_map.visible: toggle_big_map()
	orbit_held=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	held_pos=car.global_position
	held_velocity=car.linear_velocity
	held_spin=car.angular_velocity
	car.freeze=true
	traffic.clear()
	traffic.set_physics_process(false)
	hud.hide()
	aerial=true
	centre3=at
	heading=0
	tilt=0
	pan=false
	rotate=false
	sky_hint.show()
	_aerial_camera()
	_update_tiles()

func aerial_close() -> void:
	aerial=false
	sky_hint.hide()
	hud.show()
	car.freeze=false
	car.linear_velocity=held_velocity
	car.angular_velocity=held_spin
	traffic.set_physics_process(true)
	_apply_quality()
	_snap_camera()
	_update_tiles()

func _aerial_camera() -> void:
	centre3.x=clampf(centre3.x,meta.x0,meta.x0+meta.w)
	centre3.y=clampf(centre3.y,meta.z0,meta.z0+meta.h)
	var target := Vector3(centre3.x,maxf(Terrain.height(centre3.x,centre3.y),water_level),centre3.y)
	var rot := Basis(Vector3.UP,heading)*Basis(Vector3.RIGHT,tilt-PI/2)
	cam.global_transform=Transform3D(rot,target+rot.z*altitude)
	cam.fov=44
	cam.far=altitude+load_r+700
	env.fog_depth_end=altitude+load_r*0.87
	env.fog_depth_begin=altitude+100
	sun.directional_shadow_max_distance=minf(altitude+400,1550)
	sky_hint.text="  3D   /   %d m    %03dÂ°     Â·     Drag to pan    Right-drag to tilt    Wheel to zoom    Click to route    N north    M map    B drive    %s  " % [altitude,wrapi(roundi(-rad_to_deg(heading)),0,360),"Loadingâ€¦" if jobs>0 else ""]

func _map_ray(pixel:Vector2) -> Vector2:
	var origin := cam.project_ray_origin(pixel)
	var ray := cam.project_ray_normal(pixel)
	var level := Terrain.height(centre3.x,centre3.y)
	var result := centre3
	for i in 4:
		var hit := origin+ray*((level-origin.y)/minf(-0.05,ray.y))
		result=Vector2(hit.x,hit.z)
		level=maxf(Terrain.height(hit.x,hit.z),water_level)
	return result

func _aerial_event(e:InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_B,KEY_ESCAPE: aerial_close()
			KEY_M:
				aerial_close()
				toggle_big_map()
				big_map.centre=centre3
				big_map.queue_redraw()
			KEY_N:
				tilt=0.0
				heading=0.0
	elif e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_RIGHT: rotate=e.pressed
			MOUSE_BUTTON_LEFT:
				if e.pressed: drag_length=0.0
				elif pan and drag_length<5.0:
					var dest3 := _map_ray(e.position)
					aerial_close()
					set_destination(dest3,big_map._nearest_name(dest3))
				pan=e.pressed and aerial
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				if e.pressed:
					var before := _map_ray(e.position)
					altitude=clampf(altitude*(0.81 if e.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/0.81),75,1150)
					_aerial_camera()
					centre3+=before-_map_ray(e.position)
	elif e is InputEventMouseMotion:
		if rotate:
			heading-=e.relative.x*0.007
			tilt=clampf(tilt-e.relative.y*0.006,0,0.99)
		elif pan:
			drag_length+=e.relative.length()
			centre3+=_map_ray(e.position-e.relative)-_map_ray(e.position)
	if aerial: _aerial_camera()

func _focus() -> Vector3:
	if aerial: return Vector3(centre3.x,0,centre3.y)
	return spawn_point if waiting_spawn or not playing else car.global_position


func _rect_dist(i: int, j: int, p: Vector3) -> float:
	var dx := maxf(maxf(i * TILE - p.x, 0.0), p.x - (i + 1) * TILE)
	var dz := maxf(maxf(j * TILE - p.z, 0.0), p.z - (j + 1) * TILE)
	return sqrt(dx * dx + dz * dz)


# Keep outdated colliders out of the world immediately. Release heavy
# resources over subsequent frames, not in one recursive queue_free.
var retiring:Array[Node]=[]
var stage_us := {}                  # main-thread time spent on each part of adding a tile
var _frame_stage := {}              # stage_us totals at the start of this frame (bench slow-frame trace)
var _lap_t := 0
var col_queue: Array = []          # [tile key, layer, mask, faces] waiting to become collision
var build_lock := Mutex.new()
var retire_peak:=0
var attach_peak:=0
func _retire_tick() -> void:
	var begin:=Time.get_ticks_usec()
	while not retiring.is_empty():
		var root:=retiring[0]
		if root.get_child_count()>0:
			root.get_child(-1).free()
		else:
			retiring.pop_front()
			root.free()
		if Time.get_ticks_usec()-begin>=1250: break
	retire_peak=maxi(retire_peak,Time.get_ticks_usec()-begin)

func _exit_tree() -> void:
	for root in retiring:
		if is_instance_valid(root): root.free()
	retiring.clear()

func _update_tiles() -> void:
	var p := _focus()
	var ci := floori(p.x / TILE)
	var cj := floori(p.z / TILE)
	var rr := ceili((load_r+400.0) / TILE)
	var want := []
	for i in range(ci - rr, ci + rr + 1):
		for j in range(cj - rr, cj + rr + 1):
			var key := "%d_%d" % [i, j]
			if tiles.has(key) or not index.has(key):
				continue
			var d := _rect_dist(i, j, p)
			var ahead:=not aerial and not waiting_spawn and _rect_dist(i,j,p+car.linear_velocity.limit_length(40)*10.0)<=load_r
			if d <= (minf(840,load_r) if waiting_spawn else load_r) or ahead:
				var priority:=d
				if not aerial and not waiting_spawn and d>260:
					priority=0.4*d+0.6*_rect_dist(i,j,p+car.linear_velocity.limit_length(36)*10.0)
				want.append([priority, key, i, j])
	for key in tiles.keys():
		var t: Dictionary = tiles[key]
		if aerial and _rect_dist(t.i,t.j,held_pos)<750.0: continue
		if not t.has("keep") and t.state == "ready" and _rect_dist(t.i, t.j, p) > unload_r:
			var old:Node=t.node
			remove_child(old)
			retiring.append(old)
			Terrain.forget(t.i, t.j)
			tiles.erase(key)
	want.sort_custom(func(a, b): return a[0] < b[0])
	for w in want:
		if jobs >= max_jobs:
			break
		tiles[w[1]] = {"state": "loading", "i": w[2], "j": w[3]}
		jobs += 1
		WorkerThreadPool.add_task(_job.bind(w[1]))


func _lap(stage: String) -> void:
	var now := Time.get_ticks_usec()
	var e: Array = stage_us.get(stage, [0, 0])
	e[0] += now - _lap_t
	e[1] = maxi(e[1], now - _lap_t)
	stage_us[stage] = e
	_lap_t = now


## Worker thread: read one tile, turn it into mesh arrays, then into finished meshes and nodes that are
## not in the scene yet. The main thread only has to attach the result and add collision a piece at a time,
## so a new tile never holds up a frame.
func _job(key: String) -> void:
	var path := "res://data/tiles/global.json" if key == "global" else "res://data/tiles/t_%s.json" % key
	var t0 := Time.get_ticks_msec()
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	var t_parse := Time.get_ticks_msec() - t0
	var t1 := Time.get_ticks_msec()
	var res := TileBuilder.build(data if data is Array else [], key)
	var t2 := Time.get_ticks_msec()
	res["pre"] = _prebuild(key, res)
	res["stage_ms"] = {"read": t_parse, "build": t2 - t1, "meshes and models": Time.get_ticks_msec() - t2}
	res["ms"] = Time.get_ticks_msec() - t0
	_job_done.call_deferred(key, res)


## Split collision triangles into compact pieces (by 200 m square, then by count) so that each piece's
## search tree is quick to build.
static func _chunks(faces: PackedVector3Array, max_tris := 5000) -> Array:
	var out: Array = []
	if faces.is_empty():
		return out
	var cells := {}
	for i in range(0, faces.size() - 2, 3):
		var c := (faces[i] + faces[i + 1] + faces[i + 2]) / 3.0
		var k := Vector2i(floori(c.x / 200.0), floori(c.z / 200.0))
		if not cells.has(k):
			cells[k] = PackedInt32Array()
		cells[k].append(i)
	for k in cells:
		var idx: PackedInt32Array = cells[k]
		var piece := PackedVector3Array()
		for n in idx.size():
			var i := idx[n]
			piece.append(faces[i]); piece.append(faces[i + 1]); piece.append(faces[i + 2])
			if piece.size() >= max_tris * 3:
				out.append(piece)
				piece = PackedVector3Array()
		if not piece.is_empty():
			out.append(piece)
	return out


## Distance rings for a tile's buildings: one wall mesh and one roof mesh per 250 m block, so the camera
## culls blocks behind it or off to the side instead of drawing the whole square kilometre. Sheds,
## garages and other small buildings are their own meshes and stop drawing beyond SMALL_FAR.
const SMALL_FAR := 480.0
## Distance from a tile's middle beyond which its buildings are drawn as one far mesh. A tile's corner is
## 707 m from its middle, so the tile the car is in always gets its near blocks.
const FAR_BEGIN := 1000.0

func _add_building_blocks(node: Node3D, w: Array, r: Array, spans: PackedInt32Array) -> void:
	var wv: PackedVector3Array = w[0]
	var rv: PackedVector3Array = r[0]
	if spans.is_empty():
		spans = PackedInt32Array([0, 0, wv.size(), 0, rv.size()])
	var buckets := {}
	for s in range(0, spans.size(), 5):
		var b := spans[s]
		if not buckets.has(b):
			buckets[b] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array(),
				PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
		var k: Array = buckets[b]
		var a0 := spans[s + 1]; var a1 := spans[s + 2]
		if a1 > a0:
			k[0].append_array(wv.slice(a0, a1))
			k[1].append_array((w[1] as PackedVector3Array).slice(a0, a1))
			k[2].append_array((w[2] as PackedColorArray).slice(a0, a1))
			k[3].append_array((w[3] as PackedVector2Array).slice(a0, a1))
		var c0 := spans[s + 3]; var c1 := spans[s + 4]
		if c1 > c0:
			k[4].append_array(rv.slice(c0, c1))
			k[5].append_array((r[1] as PackedVector3Array).slice(c0, c1))
			k[6].append_array((r[2] as PackedColorArray).slice(c0, c1))
	# far ring: the whole tile's buildings (not the small ones) as one mesh of two surfaces, drawn instead
	# of its blocks once the camera is FAR_BEGIN from the tile's middle (visibility_parent swaps them, so
	# there is never a gap or a double). Saves dozens of draw calls per outer tile.
	var far_node: MeshInstance3D = null
	var fw: Array = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedVector2Array()]
	var fr: Array = [PackedVector3Array(), PackedVector3Array(), PackedColorArray()]
	for b in buckets:
		if b >= 16:
			continue
		var k: Array = buckets[b]
		for j in 4:
			fw[j].append_array(k[j])
		for j in 3:
			fr[j].append_array(k[4 + j])
	if not (fw[0] as PackedVector3Array).is_empty():
		var fm := TileBuilder.array_mesh(fw[0], fw[1], fw[2], fw[3], wall_mat)
		if not (fr[0] as PackedVector3Array).is_empty():
			var ra := []
			ra.resize(Mesh.ARRAY_MAX)
			ra[Mesh.ARRAY_VERTEX] = fr[0]
			ra[Mesh.ARRAY_NORMAL] = fr[1]
			ra[Mesh.ARRAY_COLOR] = fr[2]
			fm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ra)
			fm.surface_set_material(1, tiles_mat)
		far_node = MeshInstance3D.new()
		far_node.name = "BuildingsFar"
		far_node.mesh = fm
		far_node.visibility_range_begin = FAR_BEGIN
		far_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(far_node)
	for b in buckets:
		var k: Array = buckets[b]
		var far := SMALL_FAR if b >= 16 else 0.0
		for part in [[0, wall_mat], [4, tiles_mat]]:
			var o: int = part[0]
			if (k[o] as PackedVector3Array).is_empty():
				continue
			var mi := MeshInstance3D.new()
			mi.mesh = TileBuilder.array_mesh(k[o], k[o + 1], k[o + 2], k[3] if o == 0 else PackedVector2Array(), part[1])
			mi.visibility_range_end = far
			mi.visibility_range_end_margin = 30.0 if far > 0.0 else 0.0
			if far > 0.0 and o == 0:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if far_node != null:
				mi.visibility_parent = NodePath("../BuildingsFar")
			node.add_child(mi)


## Triangles (v, n, c, three entries each) sorted into 250 m blocks by their middle.
static func _split_blocks(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray) -> Dictionary:
	var idx := {}
	for i in range(0, v.size() - 2, 3):
		var m := (v[i] + v[i + 1] + v[i + 2]) / 3.0
		var k := Vector2i(floori(m.x / 250.0), floori(m.z / 250.0))
		if not idx.has(k):
			idx[k] = PackedInt32Array()
		idx[k].append(i)
	var out := {}
	for k in idx:
		var tris: PackedInt32Array = idx[k]
		var bv := PackedVector3Array()
		var bn := PackedVector3Array()
		var bc := PackedColorArray()
		bv.resize(tris.size() * 3)
		bn.resize(tris.size() * 3)
		bc.resize(tris.size() * 3)
		for t in tris.size():
			var i := tris[t]
			for e in 3:
				bv[t * 3 + e] = v[i + e]
				bn[t * 3 + e] = n[i + e]
				bc[t * 3 + e] = c[i + e]
		out[k] = [bv, bn, bc]
	return out


func _prebuild(key: String, res: Dictionary) -> Dictionary:
	var node := Node3D.new()
	var tmats := []
	var cols: Array = []   # [layer, mask, faces]: collision pieces, added by the main thread a few per frame
	var gd: Dictionary = res.ground
	if not gd.is_empty():
		var mat: ShaderMaterial = terrain_mat.duplicate()
		if gd.has("asphalt"):
			mat.set_shader_parameter("asphalt", ImageTexture.create_from_image(gd.asphalt))
			mat.set_shader_parameter("has_asphalt", true)
		if gd.land != null:
			mat.set_shader_parameter("land", ImageTexture.create_from_image(gd.land))
			mat.set_shader_parameter("has_land", true)
		tmats.append(mat)
		for lod in [["near", 0.0, 900.0], ["mid", 900.0, 1700.0], ["far", 1700.0, 0.0]]:
			var a: Array = gd[lod[0]]
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = a[0]
			arr[Mesh.ARRAY_NORMAL] = a[1]
			arr[Mesh.ARRAY_TEX_UV] = a[2]
			arr[Mesh.ARRAY_INDEX] = a[3]
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			var gmi := MeshInstance3D.new()
			gmi.mesh = am
			gmi.material_override = mat
			gmi.visibility_range_begin = lod[1]
			gmi.visibility_range_end = lod[2]
			gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(gmi)
		for piece in _chunks(gd.faces):
			cols.append([2, 0, piece])
	var layers: Array = res.layers
	for li in layers.size():
		var v: PackedVector3Array = layers[li][0]
		if v.is_empty():
			continue
		var n := PackedVector3Array()
		n.resize(v.size())
		n.fill(Vector3.UP)
		var mi := MeshInstance3D.new()
		mi.mesh = TileBuilder.array_mesh(v, n, layers[li][1], PackedVector2Array(), layer_mats[li])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(mi)
	var w: Array = res.walls
	if not (w[0] as PackedVector3Array).is_empty():
		var r: Array = res.roofs
		_add_building_blocks(node, w, r, res.get("bspans", PackedInt32Array()))
		var solid: PackedVector3Array = w[0].duplicate()
		solid.append_array(r[0])   # roofs too, so the car can't land in a house and get stuck
		for piece in _chunks(solid):
			cols.append([1, 1, piece])
	var tr: PackedFloat32Array = res.trees
	if tr.size() >= 5:
		# x, z, random, ground, measured height (0 = unknown); full trees near, simple crowns far off
		# in 250 m blocks, each placed at its middle: a visibility range is measured to a mesh's middle
		var tblocks := {}
		for i in tr.size() / 5:
			var k := Vector2i(floori(tr[i * 5] / 250.0), floori(tr[i * 5 + 1] / 250.0))
			if not tblocks.has(k):
				tblocks[k] = PackedInt32Array()
			tblocks[k].append(i)
		var jobs_t: Array = []
		for lod in [[tree_mesh, 0.0, 420.0], [tree_far_mesh, 420.0, 1700.0]]:
			for tk in tblocks:
				jobs_t.append([lod, tk])
		for jt in jobs_t:
			var lod: Array = jt[0]
			var tk: Vector2i = jt[1]
			var ids: PackedInt32Array = tblocks[tk]
			var mid := Vector3((tk.x + 0.5) * 250.0, 0.0, (tk.y + 0.5) * 250.0)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.mesh = lod[0]
			mm.instance_count = ids.size()
			for ii in ids.size():
				var i := ids[ii]
				var rnd := tr[i * 5 + 2]
				var hgt := tr[i * 5 + 4]
				var s := 0.7 + rnd * 0.8
				var sy := s * (0.85 + rnd * 0.4)
				if hgt > 0.0:
					sy = clampf(hgt / 8.0, 0.4, 3.5)
					s = clampf(sy * (0.8 + rnd * 0.4), 0.45, 2.6)
				var b := Basis(Vector3.UP, rnd * 40.0).scaled(Vector3(s, sy, s))
				mm.set_instance_transform(ii, Transform3D(b, Vector3(tr[i * 5], tr[i * 5 + 3] - 0.2, tr[i * 5 + 1]) - mid))
				mm.set_instance_color(ii, Color(0.75 + rnd * 0.4, 0.8 + fmod(rnd * 7.0, 1.0) * 0.35, 0.7 + rnd * 0.25))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = mid
			mmi.visibility_range_begin = lod[1]
			mmi.visibility_range_end = lod[2]
			if lod[1] > 0.0:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mmi)
	for part in [["detail",roof_mat],["conc", roof_mat], ["earth", roof_mat], ["tube", tube_mat], ["glow", glow_mat]]:
		var arr: Array = res[part[0]]
		if (arr[0] as PackedVector3Array).is_empty():
			continue
		if part[0] == "detail":
			# doors, chimneys, lamp columns: near the player only. A visibility range is measured to the
			# middle of a mesh, so they go in 250 m blocks: one mesh for the whole tile would vanish at its corners.
			var blocks := _split_blocks(arr[0], arr[1], arr[2])
			for bk in blocks:
				var ba: Array = blocks[bk]
				var dmi := MeshInstance3D.new()
				dmi.mesh = TileBuilder.array_mesh(ba[0], ba[1], ba[2], PackedVector2Array(), part[1])
				dmi.visibility_range_end = 450
				dmi.visibility_range_end_margin = 40
				dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.add_child(dmi)
			continue
		var smi := MeshInstance3D.new()
		smi.mesh = TileBuilder.array_mesh(arr[0], arr[1], arr[2], PackedVector2Array(), part[1])
		if part[0] == "glow":
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(smi)
	for piece in _chunks(res.col):
		cols.append([1, 1, piece])
	for piece in _chunks(res.get("parkcol", PackedVector3Array())):
		cols.append([1, 1, piece])
	# parked cars share a mesh cache with the other workers
	build_lock.lock()
	_add_parked(node, res.get("parked", PackedFloat32Array()), PackedVector3Array())
	build_lock.unlock()
	return {"node": node, "mats": tmats, "cols": cols}


## Landmark models and bridge dressing for a tile, made after the tile itself so that driving can start
## as soon as the roads and ground are in; they arrive a moment later, nearest tile first.
var model_jobs := 0

func _models_job(key: String, landmarks: Array) -> void:
	var node := Node3D.new()
	node.name = "Models"
	var mt := {}
	var t0 := Time.get_ticks_msec()
	# hand-made models share material and mesh caches, so only one worker makes them at a time
	build_lock.lock()
	var waited := Time.get_ticks_msec() - t0
	var m0 := Time.get_ticks_msec()
	for extra in LmBridges.build(key, LmBridges.prepare(key)):
		node.add_child(extra)
	mt["bridges"] = Time.get_ticks_msec() - m0
	var makers := LandmarkSets.factories(key)
	if key=="-2_-1": makers.append(Landmarks.historic_fronts)
	if key=="-2_0": makers.append(Landmarks.eastgate)
	if key=="2_0": makers.append(Landmarks.priestfield)
	for lm in landmarks:
		makers.append(Landmarks.make.bind(lm[0],lm[1],lm[2],lm[3] if lm.size()>3 else 0.0,lm[4] if lm.size()>4 else 0.0))
	for maker in makers:
		m0 = Time.get_ticks_msec()
		# a factory entry is normally a Callable; a ready-made node is accepted too
		var built = (maker as Callable).call() if maker is Callable else maker
		var bn: String = String(built.name) if built is Node else ("%d parts" % (built as Array).size() if built is Array else "?")
		mt[bn] = mt.get(bn, 0) + Time.get_ticks_msec() - m0
		if built is Array:
			for part in built:
				if part is Node: node.add_child(part)
		elif built is Node: node.add_child(built)
	build_lock.unlock()
	_models_done.call_deferred(key, node, waited, Time.get_ticks_msec() - t0 - waited, mt)


func _models_done(key: String, node: Node3D, waited: int, took: int, mt: Dictionary) -> void:
	model_jobs -= 1
	if not tiles.has(key) or not tiles[key].has("node") or not is_instance_valid(tiles[key].node):
		node.free()
		return
	(tiles[key].node as Node3D).add_child(node)
	if autotest and "--verbose" in OS.get_cmdline_user_args():
		var top: Array = mt.keys()
		top.sort_custom(func(x, y): return mt[x] > mt[y])
		var slow := {}
		for k in top.slice(0, 5):
			slow[k] = mt[k]
		print("STARTUP models for %s in at %d ms: waited %d ms, built in %d ms, slowest %s" % [key, Time.get_ticks_msec(), waited, took, slow])


## Wait until the landmark models of the loaded tiles are in (for screenshots and tests).
func _await_models(limit_ms := 60000) -> void:
	var t0 := Time.get_ticks_msec()
	while (model_jobs > 0 or jobs > 0) and Time.get_ticks_msec() - t0 < limit_ms:
		_pump_collision()
		await get_tree().process_frame


## Main thread: attach the finished tile, then queue its collision pieces.
func _job_done(key: String, res: Dictionary) -> void:
	var pre: Dictionary = res.pre
	var node: Node3D = pre.node
	if not tiles.has(key):
		jobs -= 1
		node.free()
		return
	# a result for somewhere the player has already left (a teleport, a fast run) is dropped
	var stale: Dictionary = tiles[key]
	if not stale.has("keep") and not aerial and _rect_dist(stale.i, stale.j, _focus()) > unload_r:
		tiles.erase(key)
		Terrain.forget(stale.i, stale.j)
		jobs -= 1
		node.free()
		return
	_lap_t = Time.get_ticks_usec()
	add_child(node)
	_lap("attach tile")
	for lp in (res.lamps as PackedVector3Array):
		var ol := OmniLight3D.new()
		ol.position = lp
		ol.light_color = Color(1.0, 0.9, 0.75)
		ol.light_energy = 2.2
		ol.omni_range = 24.0
		ol.omni_attenuation = 1.2
		node.add_child(ol)
	for s in res.get("signs", []):
		node.add_child(_shop_sign(s))
		if s[2] == "KFC" and (s[0] as Vector3).distance_to(Vector3(1014, 4.6, 583)) < 80.0:
			_place_robson(node, s)
	_lap("lights and signs")
	var t: Dictionary = tiles[key]
	t.node = node
	t.pending = (pre.cols as Array).size()
	t.res = res
	for c in pre.cols:
		col_queue.append([key, c[0], c[1], c[2]])
	if t.pending == 0:
		_tile_ready(key)


## A few collision pieces per frame, nearest tile first, inside a small time budget.
func _pump_collision() -> void:
	if col_queue.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	var budget := 60000 if waiting_spawn or not playing else 2500
	while not col_queue.is_empty() and Time.get_ticks_usec() - t0 < budget:
		var c: Array = col_queue.pop_front()
		var key: String = c[0]
		if not tiles.has(key) or not tiles[key].has("node"):
			continue
		_lap_t = Time.get_ticks_usec()
		var body := StaticBody3D.new()
		body.collision_layer = c[1]
		body.collision_mask = c[2]
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(c[3])
		cs.shape = sh
		body.add_child(cs)
		(tiles[key].node as Node3D).add_child(body)
		_lap("collision piece")
		tiles[key].pending -= 1
		if tiles[key].pending <= 0:
			_tile_ready(key)


func _tile_ready(key: String) -> void:
	var t: Dictionary = tiles[key]
	var res: Dictionary = t.res
	t.erase("res")
	t.cuts = res.cuts
	t.mats = res.pre.mats
	for m in t.mats:
		_apply_cuts(m)
	t.below = res.below
	t.segs = res.segs
	t.roads = res.roads
	t.grid = res.grid
	t.state = "ready"
	t.ms = res.ms
	jobs -= 1
	model_jobs += 1
	WorkerThreadPool.add_task(_models_job.bind(key, res.get("landmarks", [])))
	if autotest and waiting_spawn and "--verbose" in OS.get_cmdline_user_args():
		print("STARTUP tile %s ready at %d ms: built in %d ms on a worker (%s) build %s" % [key, Time.get_ticks_msec(), res.ms, res.get("stage_ms", {}), res.get("build_ms", {})])


# ---------- roads ----------

## Nearest road segment to p within `cells` grid cells (40 m each).
func nearest_road(p: Vector2, cells: int, drivable_only := false, y := NAN) -> Dictionary:
	var best := {}
	var bd := INF
	var cx := floori(p.x / 40.0)
	var cz := floori(p.y / 40.0)
	var reach := cells * 40.0 + 400.0
	for t in tiles.values():
		if t.state != "ready":
			continue
		if not t.has("keep") and _rect_dist(t.i, t.j, Vector3(p.x, 0, p.y)) > reach:
			continue
		var grid: Dictionary = t.grid
		var segs: PackedFloat32Array = t.segs
		var roads: Array = t.roads
		for dx in range(-cells, cells + 1):
			for dz in range(-cells, cells + 1):
				var k := Vector2i(cx + dx, cz + dz)
				if not grid.has(k):
					continue
				for si in grid[k]:
					var o := int(si) * TileBuilder.SEG
					var road: Array = roads[int(segs[o + 4])]
					if drivable_only and road[2] in ["track", "pedestrian", "service"]:
						continue
					var a := Vector2(segs[o], segs[o + 1])
					var b := Vector2(segs[o + 2], segs[o + 3])
					var q := Geometry2D.get_closest_point_to_segment(p, a, b)
					var tt := 0.0 if a.distance_squared_to(b) < 0.0001 else a.distance_to(q) / a.distance_to(b)
					var h := lerpf(segs[o + 5], segs[o + 6], tt)
					var d := p.distance_to(q)
					var score := d if is_nan(y) else sqrt(d * d + (y - h) * (y - h) * 4.0)
					if score < bd:
						bd = score
						best = {"d": d, "point": q, "dir": (b - a).normalized(), "road": road, "h": h}
	return best


func snap_car_to_road(p: Vector2, cells: int, y := NAN) -> bool:
	var n := nearest_road(p, cells, true, y)
	if n.is_empty():
		n = nearest_road(p, cells, false, y)
	if n.is_empty():
		return false
	var dir := Vector3(n.dir.x, 0.0, n.dir.y)
	var road: Array = n.road
	var pos := Vector3(n.point.x, n.h + 0.7, n.point.y)
	var rt: String = road[2]
	if not (rt.begins_with("motorway") or rt.ends_with("_link")):
		pos += Vector3(dir.z, 0.0, -dir.x) * minf(road[3] * 0.25, 1.8)   # keep left
	car.place(pos, dir)
	cam_dir = dir
	_snap_camera()
	return true


func _water_at(x: float, z: float) -> bool:
	var u: float = (x - meta.x0) / meta.w
	var v: float = (z - meta.z0) / meta.h
	if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0:
		return false
	return mask_img.get_pixel(int(u * mask_img.get_width()), int(v * mask_img.get_height())).r > 0.5


# ---------- game flow ----------

func _start(i: int) -> void:
	traffic.clear()
	var s: Array = SPOTS[i]
	spawn_point = Vector3((s[3] - meta.lon0) * meta.lonm, 0.0, -(s[2] - meta.lat0) * meta.latm)
	spawn_point.y = Terrain.height(spawn_point.x, spawn_point.z)
	place_lbl.text = s[0]
	waiting_spawn = true
	playing = true
	car.freeze = true
	car.global_position = spawn_point + Vector3.UP * 0.6
	menu.visible = false
	hud.visible = true
	load_screen.visible = true
	load_t = 0.0
	load_bar.value = 0.0
	_update_tiles()


func _show_menu() -> void:
	_release_stream_hold()
	if big_map.visible: toggle_big_map()
	orbit_held = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	playing = false
	car.freeze = true
	menu.visible = true
	hud.visible = false


## Hold the right mouse button and drag to look around the car; let go and the view eases back.
var orbit_yaw := 0.0
var orbit_pitch := 0.0
var orbit_held := false


func _input(e: InputEvent) -> void:
	if aerial:
		_aerial_event(e)
		get_viewport().set_input_as_handled()
		return
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_RIGHT:
		if big_map != null and big_map.visible:
			return
		orbit_held = e.pressed and playing
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if orbit_held else Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseMotion and orbit_held:
		orbit_yaw = wrapf(orbit_yaw - e.relative.x * 0.006, -PI, PI)
		orbit_pitch = clampf(orbit_pitch - e.relative.y * 0.004, -0.25, 1.3)


func _unhandled_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	match e.physical_keycode:
		KEY_ESCAPE:
			if playing:
				_show_menu()
		KEY_B:
			if playing:
				aerial_open(big_map.centre if big_map.visible else Vector2(car.global_position.x,car.global_position.z))
		KEY_M:
			if playing:
				toggle_big_map()
		KEY_C:
			cam_mode = (cam_mode + 1) % 3
			_snap_camera()
		KEY_R:
			if playing and not waiting_spawn:
				snap_car_to_road(Vector2(car.global_position.x, car.global_position.z), 6)
		KEY_F:
			quality = (quality + 1) % QUALITY.size()
			_apply_quality()
			_save_quality()
			_message("Graphics: " + QUALITY_NAMES[quality])


## A shop's name board: light lettering on a dark fascia, readable from the street.
func _shop_sign(s: Array) -> Node3D:
	var root := Node3D.new()
	var pos: Vector3 = s[0]
	var nrm: Vector3 = s[1]
	root.transform = Transform3D(Basis.looking_at(-nrm, Vector3.UP), pos)
	var text: String = s[2]
	var wlen: float = s[3]
	var board_w := clampf(text.length() * 0.42 + 0.8, 2.0, minf(wlen * 0.9, 12.0))
	var board := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(board_w, 0.75, 0.12)
	board.mesh = bm
	board.material_override = _sign_mat(text)
	board.visibility_range_end = 260.0
	root.add_child(board)
	var lb := Label3D.new()
	lb.text = text
	lb.font_size = 72
	lb.pixel_size = 0.0075
	lb.outline_size = 0
	lb.modulate = Color(1.0, 0.97, 0.9)
	lb.position = Vector3(0, 0, 0.07)
	lb.width = board_w / lb.pixel_size
	lb.autowrap_mode = TextServer.AUTOWRAP_OFF
	var fit := minf(1.0, (board_w - 0.3) / maxf(0.01, text.length() * 72 * 0.55 * lb.pixel_size))
	lb.pixel_size *= fit
	lb.double_sided = false
	lb.visibility_range_end = 160.0
	root.add_child(lb)
	return root


var _sign_mats := {}
const SIGN_COLS := ["#1d2a44", "#2b2b2e", "#5a1420", "#173d2c", "#3d2a1a", "#0f3550", "#44204a"]
const BRAND_COLS := {"Medway Maritime": "#005eb8", "Gun Wharf": "#00645b", "Pav": "#292331", "KFC": "#b5121b", "Tesco": "#00539f", "Greggs": "#00558f", "Boots": "#05054b", "McDonald": "#c8102e",
	"Costa": "#6d1f37", "Iceland": "#d2212e", "Lidl": "#0050aa", "Aldi": "#00005f", "Superdrug": "#e5006d", "Specsavers": "#00703c",
	"Wetherspoon": "#1b3a5c", "Subway": "#008c15", "Domino": "#006491", "Sainsbury": "#f06c00", "Primark": "#0db4e9"}


func _sign_mat(text: String) -> StandardMaterial3D:
	var col: String = SIGN_COLS[hash(text) % SIGN_COLS.size()]
	for b in BRAND_COLS:
		if text.begins_with(b) or text.contains(b):
			col = BRAND_COLS[b]
	if not _sign_mats.has(col):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color.html(col)
		m.roughness = 0.5
		_sign_mats[col] = m
	return _sign_mats[col]




func toggle_big_map() -> void:
	big_map.visible = not big_map.visible
	if big_map.visible:
		orbit_held = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		big_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		big_map.open()
		if autotest: print("TEST map visible ",big_map.is_visible_in_tree()," size ",big_map.size)
		if not autotest:
			car.auto_input = true
			car.brake_hold = true
			car.handbrake = false
			car.throttle_in = 0.0
			car.steer_in = 0.0
			car.brake_in = 1.0
	elif not autotest:
		car.auto_input = false
		car.brake_hold = false
		big_map.search.release_focus()
		big_map.release_focus()


## Sets (or with null clears) the sat nav destination and plans the route.
func set_destination(p, label: String) -> void:
	dest = p
	dest_name = label if p != null else ""
	route_pts = PackedVector2Array()
	route_steps = []
	route_left = 0.0
	if p != null:
		_plan_route()
	nav_box.visible = p != null
	if big_map.visible:
		big_map.queue_redraw()


func _plan_route() -> void:
	if nav == null or not nav.ready or dest == null:
		return
	var cp := car.global_position
	var f := car.fwd()
	var r := nav.route(Vector2(cp.x, cp.z), Vector2(f.x, f.z).normalized(), dest)
	if r.is_empty():
		route_pts.clear()
		route_steps.clear()
		route_left = 0.0
		nav_lbl.text = "No route found to " + dest_name
		return
	route_pts = r.pts
	route_steps = r.steps
	route_left = r.length


## Turn-by-turn: where the car is along the route, the next instruction, and a new route when it goes off course.
func _update_route(dt: float) -> void:
	if dest == null or route_pts.size() < 2:
		return
	var cp := Vector2(car.global_position.x, car.global_position.z)
	var best := INF
	var bi := 0
	for i in mini(route_pts.size() - 1, 400):
		var q := Geometry2D.get_closest_point_to_segment(cp, route_pts[i], route_pts[i + 1])
		var d := q.distance_squared_to(cp)
		if d < best:
			best = d
			bi = i
	best = sqrt(best)
	if best > 35.0:
		_off_route_t += dt
		if _off_route_t > 2.0:
			_off_route_t = 0.0
			_plan_route()
			_message("Recalculating route")
			return
	else:
		_off_route_t = 0.0
	# drop the part already driven, so the line on the map starts at the car
	if bi > 0:
		route_pts = route_pts.slice(bi)
	var left := cp.distance_to(route_pts[mini(1, route_pts.size() - 1)])
	for i in range(1, route_pts.size() - 1):
		left += route_pts[i].distance_to(route_pts[i + 1])
	route_left = left
	if cp.distance_to(dest) < 30.0 or (left < 15.0 and cp.distance_to(route_pts[-1]) < 15.0):
		nav_lbl.text = "You have arrived at " + dest_name
		_message("You have arrived: " + dest_name)
		dest = null
		route_pts = PackedVector2Array()
		get_tree().create_timer(4.0).timeout.connect(func(): if dest == null: nav_box.visible = false)
		return
	# next instruction: the first step still ahead along the route
	while route_steps.size() > 1:
		var sp: Vector2 = route_steps[0][0]
		if cp.distance_to(sp) < 14.0 or _step_behind(sp):
			route_steps.pop_front()
		else:
			break
	if route_steps.is_empty():
		return
	var st: Array = route_steps[0]
	var d := _along_route_to(st[0])
	var arrow := "â†‘"
	var a: float = st[2]
	if a > 35.0: arrow = "â†±"
	elif a > 12.0: arrow = "â†—"
	elif a < -35.0: arrow = "â†°"
	elif a < -12.0: arrow = "â†–"
	nav_lbl.text = "%s  %s  %s\n%s Â· %.1f miles to go" % [arrow, _dist_text(d), st[1], dest_name, route_left / 1609.0]


func _dist_text(d: float) -> String:
	var yards := d * 1.094
	if yards < 300.0:
		return "In %d yards" % (roundi(yards / 10.0) * 10)
	return "In %.1f miles" % (d / 1609.0)


## Distance along the remaining route line to point p (the route line passes through each step).
func _along_route_to(p: Vector2) -> float:
	var cp := Vector2(car.global_position.x, car.global_position.z)
	var acc := 0.0
	var prev := cp
	for i in range(1, route_pts.size()):
		var q := route_pts[i]
		acc += prev.distance_to(q)
		if q.distance_to(p) < 1.0:
			return acc
		prev = q
	return acc


func _step_behind(p: Vector2) -> bool:
	for i in range(1, route_pts.size()):
		if route_pts[i].distance_to(p) < 1.0:
			return false
	return true


## Robson stands on the pavement in front of KFC in Gillingham, facing the street, and waves at passing drivers.
var robson: Node3D = null


func _place_robson(node: Node3D, s: Array) -> void:
	var pos: Vector3 = s[0]
	var nrm: Vector3 = s[1]
	var at := pos + nrm * 1.5 + (nrm.cross(Vector3.UP)).normalized() * 1.5
	at.y = Terrain.height(at.x, at.z) if Terrain.available() else pos.y - 3.4
	robson = Landmarks.robson()
	robson.transform = Transform3D(Basis.looking_at(-nrm, Vector3.UP), at)
	node.add_child(robson)


func _animate_robson() -> void:
	if robson == null or not is_instance_valid(robson):
		return
	var t := Time.get_ticks_msec() * 0.001
	var near := robson.global_position.distance_to(car.global_position) < 40.0
	var arm: Node3D = robson.get_node("ArmR")
	arm.rotation.z = lerpf(arm.rotation.z, (2.6 + sin(t * 8.0) * 0.35) if near else 0.05, 0.15)
	robson.get_node("ArmL").rotation.x = sin(t * 1.3) * 0.05


var _points_done := false


## Landmarks mapped as points: placed once the places list has loaded.
const PARK_STYLES := ["hatch", "fiesta", "golf", "civic"]
const PARK_PAINT := ["#3a3d42", "#101114", "#e8e8ea", "#9aa0a6", "#1f3f7a", "#8a1318", "#c8ccd0", "#2b2f36", "#5a6068", "#24452f"]

## Cars parked at the kerb: one batch per 250 m block and model, so far-off streets cost nothing.
func _add_parked(node: Node3D, pk: PackedFloat32Array, col: PackedVector3Array) -> void:
	if pk.size() < 6:
		return
	var groups := {}
	for i in pk.size() / 6:
		var o := i * 6
		var r := pk[o + 5] / 0.4
		var style: String = PARK_STYLES[int(fmod(r * 37.0, 1.0) * PARK_STYLES.size()) % PARK_STYLES.size()]
		var cell := Vector2i(floori(pk[o] / 250.0), floori(pk[o + 2] / 250.0))
		var gk := [cell, style]
		if not groups.has(gk):
			groups[gk] = []
		groups[gk].append(o)
	for gk in groups:
		var list: Array = groups[gk]
		var mid := Vector3.ZERO
		for o in list:
			mid += Vector3(pk[o], pk[o + 1], pk[o + 2])
		mid /= list.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = CarModel.parked_mesh(gk[1])
		mm.instance_count = list.size()
		for n in list.size():
			var o: int = list[n]
			var ang := pk[o + 3]
			var fwd := Vector3(sin(ang), pk[o + 4], cos(ang)).normalized()
			var right := Vector3.UP.cross(fwd).normalized()
			var b := Basis(right, fwd.cross(right), fwd)
			mm.set_instance_transform(n, Transform3D(b, Vector3(pk[o], pk[o + 1], pk[o + 2]) - mid))
			var r := pk[o + 5] / 0.4
			mm.set_instance_color(n, Color(PARK_PAINT[int(fmod(r * 91.0, 1.0) * PARK_PAINT.size()) % PARK_PAINT.size()]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = mid
		mmi.visibility_range_end = 330.0
		mmi.visibility_range_end_margin = 30.0
		node.add_child(mmi)
	if not col.is_empty():
		var body := StaticBody3D.new()
		body.name = "Parked"
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(col)
		cs.shape = sh
		body.add_child(cs)
		node.add_child(body)


func _point_landmarks() -> void:
	if _points_done or nav == null or not nav.ready or not Terrain.available():
		return
	_points_done = true
	for p in nav.places:
		if p[0] == "Chatham Naval Memorial":
			var q: Vector2 = p[2]
			add_child(Landmarks.naval_memorial(q, Terrain.height(q.x, q.y)))
			break


## If the frame rate stays low on high quality, switch to fast graphics once (F switches back).
var _slow_t := 0.0
var _auto_done := false


func _auto_quality() -> void:
	if aerial or autotest or _auto_done or quality == 0 or waiting_spawn:
		return
	_slow_t = _slow_t + 0.1 if Engine.get_frames_per_second() < 38 else maxf(0.0, _slow_t - 0.05)
	if _slow_t > 6.0:
		_auto_done = true
		quality -= 1
		_apply_quality()
		_save_quality()
		_message("Switched to %s graphics for a smoother frame rate (F to change)" % QUALITY_NAMES[quality])


func _message(t: String) -> void:
	msg_lbl.text = t
	msg_lbl.visible = true
	msg_t = 2.5


var upload_peak:=0
var bench_failed:=false
var bench_time:=0
var bench_frames:=PackedFloat32Array()
var bench_draws := 0
var bench_objects := 0
var bench_prims := 0

func _process(dt: float) -> void:
	if not retiring.is_empty(): _retire_tick()
	_pump_collision()
	if bench_time>0:
		var now:=Time.get_ticks_usec()
		bench_frames.append((now-bench_time)/1000.0)
		# a slow frame: say what ran in it (stages on the main thread, physics, the renderer's load, tiles in flight)
		if now - bench_time > 100000:
			var st := {}
			for k in stage_us:
				var d: int = int(stage_us[k][0]) - int(_frame_stage.get(k, 0))
				if d > 2000: st[k] = d / 1000
			print("SLOW %.0f ms: stages %s process %.1f physics %.1f nav %.1f objects %d draws %d jobs %d models %d coll %d" % [(now - bench_time) / 1000.0, st,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_NAVIGATION_PROCESS) * 1000.0,
				int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), jobs, model_jobs, col_queue.size()])
		for k in stage_us: _frame_stage[k] = stage_us[k][0]
		bench_time=now
		# what the renderer is being asked to draw, to see where the frame time goes
		bench_draws = maxi(bench_draws, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))
		bench_objects = maxi(bench_objects, int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)))
		bench_prims = maxi(bench_prims, int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)))
	_lap_t = Time.get_ticks_usec()
	if playing:
		_update_tiles()
	_lap("f: update tiles")
	if waiting_spawn:
		var all_ready := true
		var have := false
		# A previous camera position may still occupy every worker. Wait for
		# queued tiles as well as the tiles already assigned to a worker.
		var ci:=floori(spawn_point.x/TILE)
		var cj:=floori(spawn_point.z/TILE)
		for x in range(ci-1,ci+2):
			for z in range(cj-1,cj+2):
				var needed:="%d_%d"%[x,z]
				if _rect_dist(x,z,spawn_point)<700 and index.has(needed) and not tiles.has(needed):
					all_ready=false
		var n_all := 0
		var n_ready := 0
		for t in tiles.values():
			if t.has("keep"):
				if t.state != "ready":
					all_ready = false
				continue
			if _rect_dist(t.i, t.j, spawn_point) < 700.0:
				have = true
				n_all += 1
				if t.state != "ready":
					all_ready = false
				else:
					n_ready += 1
		if load_screen.visible:
			# the aerial view turns slowly about the middle of the screen, a little larger than the window
			load_t += dt
			var vs := get_viewport().get_visible_rect().size
			var side := maxf(vs.x, vs.y) * 1.75 * (1.0 + 0.04 * sin(load_t * 0.15))
			load_aerial.size = Vector2(side, side)
			load_aerial.pivot_offset = load_aerial.size * 0.5
			load_aerial.position = vs * 0.5 - load_aerial.size * 0.5
			load_aerial.rotation = load_t * 0.035
			var frac := float(n_ready) / float(maxi(n_all, 1)) if have else 0.0
			load_bar.value = maxf(load_bar.value, lerpf(load_bar.value, 0.08 + frac * 0.92, minf(1.0, dt * 3.0)))
			load_tip.text = LOAD_TIPS[int(load_t / 5.0) % LOAD_TIPS.size()]
		if all_ready and have:
			waiting_spawn = false
			load_screen.visible = false
			if not snap_car_to_road(Vector2(spawn_point.x, spawn_point.z), 15, spawn_point.y):
				car.place(spawn_point + Vector3.UP * 0.6, Vector3.FORWARD)
			car.freeze = false
	if playing and not waiting_spawn and not aerial:
		_lap_t = Time.get_ticks_usec()
		if not streaming_hold: _check_trouble(dt)
		_lap("f: trouble")
		_update_route(dt)
		_lap("f: route")
		_animate_robson()
		_point_landmarks()
		_lap("f: landmarks")
	_lap_t = Time.get_ticks_usec()
	cut_t -= dt
	if cut_t <= 0.0:
		cut_t = 0.5
		_update_cuts()
	_lap("f: cuts")
	_update_camera(dt)
	_lap("f: camera")
	var p := cam.global_position
	var fp := _focus()
	far_mat.set_shader_parameter("hole", Vector4(fp.x, fp.z, maxf(load_r - 700.0, 300.0), 0.0))
	water.position = Vector3(snappedf(p.x, 50.0), water_level, snappedf(p.z, 50.0))
	hud_t -= dt
	if hud.visible and hud_t <= 0.0:
		hud_t = 0.1
		_update_hud()
	if msg_t > 0.0:
		msg_t -= dt
		if msg_t <= 0.0:
			msg_lbl.visible = false


func _check_trouble(dt: float) -> void:
	var p := car.global_position
	# in the river with no bridge underneath
	var wet := false
	if _water_at(p.x, p.z) and p.y < water_level + 0.6:
		var n := nearest_road(Vector2(p.x, p.z), 1, false, p.y)
		wet = n.is_empty() or n.d > n.road[3] * 0.5 + 3.0
	trouble_t = trouble_t + dt if wet else 0.0
	flip_t = flip_t + dt if car.global_transform.basis.y.y < 0.4 else 0.0
	var outside: bool = p.x < meta.x0 or p.z < meta.z0 or p.x > meta.x0 + meta.w or p.z > meta.z0 + meta.h
	if outside:
		var edge := nearest_road(Vector2(p.x,p.z),1,true,p.y)
		if not edge.is_empty() and edge.d < edge.road[3]*0.5+10.0 and absf(edge.h-p.y)<6.0:
			outside = false
	if trouble_t > 1.0 or flip_t > 2.0 or outside or p.y < Terrain.height(p.x, p.z) - 25.0:
		_message("Splash! Back to the road." if trouble_t > 1.0 else ("Edge of the map." if outside else "Back on your wheels."))
		var back := Vector2(clampf(p.x, meta.x0 + 100.0, meta.x0 + meta.w - 100.0), clampf(p.z, meta.z0 + 100.0, meta.z0 + meta.h - 100.0))
		snap_car_to_road(back, 12)
		trouble_t = 0.0
		flip_t = 0.0


func _snap_camera() -> void:
	_update_camera(10.0)


func _update_camera(dt: float) -> void:
	if aerial:
		_aerial_camera()
		return
	if not playing and not autotest:
		var t := Time.get_ticks_msec() * 0.00005
		cam.global_position = spawn_point + Vector3(cos(t) * 500.0, 260.0, sin(t) * 500.0)
		cam.look_at(spawn_point)
		return
	var cp := car.global_position
	var f := car.fwd()
	f.y = 0.0
	if f.length() < 0.1:
		f = cam_dir
	f = f.normalized()
	cam_dir = cam_dir.lerp(f, 1.0 - exp(-dt * 5.0)).normalized()
	var spd := car.linear_velocity.length()
	if not orbit_held:
		var k := 1.0 - exp(-dt * 2.5)
		orbit_yaw = lerpf(orbit_yaw, 0.0, k)
		orbit_pitch = lerpf(orbit_pitch, 0.0, k)
	var odir := cam_dir.rotated(Vector3.UP, orbit_yaw)
	var orbiting := absf(orbit_yaw) > 0.01 or absf(orbit_pitch) > 0.01
	var target: Vector3
	var look: Vector3
	match cam_mode:
		0:
			var d0 := 6.2 + spd * 0.04
			target = cp - odir * d0 * cos(orbit_pitch * 0.8) + Vector3.UP * (2.1 + spd * 0.005 + sin(orbit_pitch * 0.8) * d0)
			look = cp + odir * (3.0 if not orbiting else 3.0 * (1.0 - minf(absf(orbit_yaw), 1.0))) + Vector3.UP * 1.0
		1:
			target = car.to_global(Vector3(-0.35 * Car.FRONT, 1.52, 0.75 * Car.FRONT))
			var lf := car.fwd().rotated(Vector3.UP, orbit_yaw)
			look = target + (lf + Vector3.UP * orbit_pitch * 0.6) * 20.0
		_:
			target = cp - odir * 16.0 * cos(orbit_pitch * 0.7) + Vector3.UP * (6.5 + sin(orbit_pitch * 0.7) * 16.0)
			look = cp + odir * 6.0 * (1.0 - minf(absf(orbit_yaw), 1.0))
	if cam_mode == 1 or dt >= 1.0 or orbit_held:
		cam.global_position = target
	else:
		cam.global_position = cam.global_position.lerp(target, 1.0 - exp(-dt * 8.0))
	if cam_mode != 1:
		if cam.global_position.y < cp.y + 0.6:
			cam.global_position.y = cp.y + 0.6
		if car_below and cam.global_position.y > cp.y + 4.0:
			cam.global_position.y = cp.y + 4.0
		elif not car_below:
			var gy := Terrain.height(cam.global_position.x, cam.global_position.z) + 0.5
			if cam.global_position.y < gy:
				cam.global_position.y = gy
	cam.look_at(look, Vector3.UP)
	cam.fov = 68.0 + minf(spd, 50.0) * 0.22


# ---------- UI ----------

func _box(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _label(t: String, sz: int, col := Color.WHITE) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var paint := Color("#f2c230")

	menu = Control.new()
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(menu)
	var shade := ColorRect.new()
	shade.color = Color(0.07, 0.08, 0.1, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color(0.08, 0.09, 0.11, 0.94), Color(0.25, 0.27, 0.3), 1, 14))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	panel.add_child(vb)
	vb.add_child(_label("Medway Drive", 64, paint))
	var sub := _label("The real streets of Rochester, Strood, Chatham, Gillingham, Rainham and the Hoo Peninsula. Pick where to start.", 18, Color(0.85, 0.86, 0.88))
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(760, 0)
	vb.add_child(sub)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	vb.add_child(grid)
	for i in SPOTS.size():
		var b := Button.new()
		b.text = SPOTS[i][0] + "\n" + SPOTS[i][1]
		b.custom_minimum_size = Vector2(180, 64)
		b.add_theme_font_size_override("font_size", 17)
		b.add_theme_stylebox_override("normal", _box(Color.WHITE, Color.BLACK, 3, 8))
		b.add_theme_stylebox_override("hover", _box(paint, Color.BLACK, 3, 8))
		b.add_theme_stylebox_override("pressed", _box(paint.darkened(0.2), Color.BLACK, 3, 8))
		b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), paint, 3, 8))
		for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(st, Color.BLACK)
		b.pressed.connect(_start.bind(i))
		grid.add_child(b)
	# car choice, remembered between games
	var cars := HBoxContainer.new()
	cars.add_theme_constant_override("separation", 12)
	vb.add_child(cars)
	cars.add_child(_label("Your car:", 18, Color(0.9, 0.9, 0.9)))
	var pick := OptionButton.new()
	pick.add_theme_font_size_override("font_size", 17)
	var keys := []
	for k in CarModel.STYLES:
		if k != "hatch":
			keys.append(k)
			pick.add_item(CarModel.STYLES[k].name)
	cars.add_child(pick)
	cars.add_child(_label("Colour:", 18, Color(0.9, 0.9, 0.9)))
	var cpick := OptionButton.new()
	cpick.add_theme_font_size_override("font_size", 17)
	for c in PAINTS:
		cpick.add_item(c[0])
	cars.add_child(cpick)
	var cfg := ConfigFile.new()
	cfg.load("user://settings.cfg")
	var saved_style: String = cfg.get_value("car", "style", "civic")
	var saved_paint: int = cfg.get_value("car", "paint", 0)
	pick.select(maxi(0, keys.find(saved_style)))
	cpick.select(clampi(saved_paint, 0, PAINTS.size() - 1))
	var apply := func() -> void:
		var k: String = keys[pick.selected]
		var pc: Array = PAINTS[cpick.selected]
		car.set_style(k, Color(-1, 0, 0) if pc[1] == "" else Color.html(pc[1]).srgb_to_linear())
		cfg.set_value("car", "style", k)
		cfg.set_value("car", "paint", cpick.selected)
		cfg.save("user://settings.cfg")
	pick.item_selected.connect(func(_i): apply.call())
	cpick.item_selected.connect(func(_i): apply.call())
	apply.call()
	cars.add_child(_label("Graphics:", 18, Color(0.9, 0.9, 0.9)))
	var gpick := OptionButton.new()
	gpick.add_theme_font_size_override("font_size", 17)
	for n in QUALITY_NAMES:
		gpick.add_item(n)
	gpick.select(quality)
	gpick.item_selected.connect(func(i: int) -> void:
		quality = i
		_apply_quality()
		_save_quality())
	cars.add_child(gpick)
	vb.add_child(_label("W / Up  accelerate     S / Down  brake, tap again to reverse     A D / Left Right  steer     Space  handbrake\nC  camera     R  back onto the road     F  graphics preset     Esc  menu     Gamepad: triggers and left stick", 15, Color(0.8, 0.82, 0.85)))
	vb.add_child(_label("Map data Â© OpenStreetMap contributors, ODbL. Contains Environment Agency information Â© Environment Agency and/or database right, and OS data Â© Crown copyright and database right 2026 (Open Government Licence).", 13, Color(0.6, 0.63, 0.66)))
	var ver_lbl := _label("Version " + str(ProjectSettings.get_setting("application/config/version", "")), 13, Color(0.6, 0.63, 0.66))
	vb.add_child(ver_lbl)
	if not autotest:
		var upd: Node = load("res://scripts/updater.gd").new()
		upd.status.connect(func(t: String) -> void: ver_lbl.text = t)
		add_child(upd)

	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.visible = false
	layer.add_child(hud)
	speed_lbl = _label("0", 72)
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	speed_lbl.offset_left = -300; speed_lbl.offset_top = -130; speed_lbl.offset_right = -30; speed_lbl.offset_bottom = -40
	hud.add_child(speed_lbl)
	var mph := _label("mph", 20, Color(0.9, 0.9, 0.9))
	mph.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mph.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	mph.offset_left = -200; mph.offset_top = -46; mph.offset_right = -30; mph.offset_bottom = -16
	hud.add_child(mph)

	var plate := HBoxContainer.new()
	plate.add_theme_constant_override("separation", 6)
	plate.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	plate.offset_top = -80; plate.offset_bottom = -26
	hud.add_child(plate)
	ref_box = PanelContainer.new()
	ref_box.add_theme_stylebox_override("panel", _box(Color("#00703c"), Color.WHITE, 3, 6))
	ref_lbl = _label("", 26, paint)
	ref_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	ref_box.add_child(ref_lbl)
	plate.add_child(ref_box)
	name_box = PanelContainer.new()
	name_box.add_theme_stylebox_override("panel", _box(Color.WHITE, Color.BLACK, 3, 6))
	name_lbl = _label("", 26, Color.BLACK)
	name_lbl.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	name_box.add_child(name_lbl)
	plate.add_child(name_box)

	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 0, 8))
	info.position = Vector2(20, 18)
	hud.add_child(info)
	place_lbl = _label("Medway", 20, paint)
	info.add_child(place_lbl)

	minimap = Control.new()
	minimap.set_script(load("res://scripts/minimap.gd"))
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -270; minimap.offset_top = 18; minimap.offset_right = -20; minimap.offset_bottom = 268
	minimap.set("game", self)
	hud.add_child(minimap)

	msg_lbl = _label("", 30)
	msg_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	msg_lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	msg_lbl.offset_top = 90
	msg_lbl.visible = false
	hud.add_child(msg_lbl)
	# loading screen: the towns from the air at night, turning slowly, with the logo and a progress bar
	load_screen = Control.new()
	load_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	load_screen.mouse_filter = Control.MOUSE_FILTER_STOP
	load_screen.clip_contents = true
	load_screen.visible = false
	load_screen.z_index = 20      # over the rest of the HUD, key hints included
	hud.add_child(load_screen)
	var lbg := ColorRect.new()
	lbg.color = Color(0.04, 0.07, 0.06)
	lbg.set_anchors_preset(Control.PRESET_FULL_RECT)
	load_screen.add_child(lbg)
	load_aerial = TextureRect.new()
	load_aerial.texture = load("res://icon/aerial.jpg")
	load_aerial.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	load_aerial.stretch_mode = TextureRect.STRETCH_SCALE
	load_screen.add_child(load_aerial)
	var lshade := ColorRect.new()
	lshade.color = Color(0, 0, 0, 0.35)
	lshade.set_anchors_preset(Control.PRESET_FULL_RECT)
	load_screen.add_child(lshade)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 22)
	lrow.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	lrow.position = Vector2(56, -210)
	load_screen.add_child(lrow)
	var logo := TextureRect.new()
	logo.texture = load("res://icon/icon.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.custom_minimum_size = Vector2(120, 120)
	lrow.add_child(logo)
	var lcol := VBoxContainer.new()
	lcol.alignment = BoxContainer.ALIGNMENT_CENTER
	lrow.add_child(lcol)
	var ltitle := _label("MEDWAY DRIVE", 62, Color(1.0, 0.84, 0.5))
	lcol.add_child(ltitle)
	load_lbl = _label("Building the streetsâ€¦", 24, Color(0.92, 0.92, 0.9))
	lcol.add_child(load_lbl)
	load_bar = ProgressBar.new()
	load_bar.show_percentage = false
	load_bar.max_value = 1.0
	load_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	load_bar.offset_left = 56
	load_bar.offset_right = -56
	load_bar.offset_top = -64
	load_bar.offset_bottom = -54
	load_bar.add_theme_stylebox_override("background", _box(Color(1, 1, 1, 0.15), Color(0, 0, 0, 0), 0, 5))
	load_bar.add_theme_stylebox_override("fill", _box(Color(1.0, 0.78, 0.4), Color(0, 0, 0, 0), 0, 5))
	load_screen.add_child(load_bar)
	load_tip = _label("", 18, Color(0.85, 0.86, 0.88))
	load_tip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	load_tip.position = Vector2(56, -46)
	load_screen.add_child(load_tip)
	fps_lbl = _label("", 14, Color(1, 1, 1, 0.7))
	fps_lbl.position = Vector2(22, 58)
	hud.add_child(fps_lbl)

	nav_box = PanelContainer.new()
	nav_box.add_theme_stylebox_override("panel", _box(Color(0.08, 0.3, 0.6, 0.92), Color.WHITE, 2, 10))
	nav_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	nav_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	nav_box.offset_top = 18
	nav_box.visible = false
	hud.add_child(nav_box)
	nav_lbl = _label("", 24)
	nav_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav_box.add_child(nav_lbl)

	big_map = Control.new()
	big_map.set_script(load("res://scripts/bigmap.gd"))
	big_map.set("game", self)
	big_map.visible = false
	layer.add_child(big_map)
	sky_hint = _label("",15)
	sky_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	sky_hint.offset_top=-44
	sky_hint.offset_bottom=-10
	sky_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	sky_hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	sky_hint.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var strip:=StyleBoxFlat.new()
	strip.bg_color=Color(0.04,0.08,0.11,0.9)
	sky_hint.add_theme_stylebox_override("normal",strip)
	layer.add_child(sky_hint)
	sky_hint.hide()
	var hint := _label("M map    B aerial    Hold right mouse to look    C camera", 14, Color(1, 1, 1, 0.6))
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.offset_left = 22; hint.offset_top = -34; hint.offset_right = 600; hint.offset_bottom = -12
	hud.add_child(hint)


func _update_hud() -> void:
	speed_lbl.text = str(roundi(car.linear_velocity.length() * 2.237))
	var p := car.global_position
	var n := nearest_road(Vector2(p.x, p.z), 1, false, p.y)
	var road: Array = n.road if not n.is_empty() and n.d < n.road[3] * 0.5 + 6.0 else ["", "", "", 0.0]
	var nm: String = road[0]
	var rf: String = String(road[1]).split(";")[0]
	name_lbl.text = nm
	name_box.visible = nm != ""
	ref_lbl.text = rf
	ref_box.visible = rf != ""
	var best := ""
	var bd := INF
	for s in SPOTS:
		var q := Vector3((s[3] - meta.lon0) * meta.lonm, 0.0, -(s[2] - meta.lat0) * meta.latm)
		var d := Vector2(p.x - q.x, p.z - q.z).length()
		if d < bd:
			bd = d
			best = s[0]
	place_lbl.text = best if bd < 1200.0 else "%.1f miles from %s" % [bd / 1609.0, best]
	var loading := 0
	for t in tiles.values():
		if t.state == "loading":
			loading += 1
	_auto_quality()
	fps_lbl.text = "%d fps%s" % [Engine.get_frames_per_second(), ("  Â·  building %d tiles" % loading) if loading > 0 else ""]
	minimap.queue_redraw()


# ---------- automatic test: drives a short route and saves screenshots ----------

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(dir)
	get_viewport().get_texture().get_image().save_png(dir + "/" + name + ".png")


func _run_autotest() -> void:
	await get_tree().create_timer(0.5).timeout
	var t0 := Time.get_ticks_msec()
	_start(0)
	while waiting_spawn:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t0 > 90000:
			print("TEST spawn timed out")
			get_tree().quit()
			return
	print("TEST spawned after %d ms at %s" % [Time.get_ticks_msec() - t0, car.global_position])
	if "--bench" in OS.get_cmdline_user_args():
		for route in [["M2",Vector2(-3724.9,1615.8),650.0],["Rochester",Vector2(-2029.8,-273),260.0]]:
			if not await _cross(route[0],route[1],route[2]): bench_failed=true
		set_process(false)
		while jobs>0 or model_jobs>0:
			_pump_collision()
			await get_tree().process_frame
		print("BENCH gate ","FAIL" if bench_failed else "PASS")
		get_tree().quit(1 if bench_failed else 0)
		return
	if "--tour" in OS.get_cmdline_user_args():
		await _tour()
		set_process(false)
		while jobs>0 or model_jobs>0:
			_pump_collision()
			await get_tree().process_frame
		get_tree().quit()
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shotlist="):
			await _shot_list(arg.substr(11))
			set_process(false)
			while jobs>0 or model_jobs>0:
				_pump_collision()
				await get_tree().process_frame
			get_tree().quit()
			return
	if "--landmarks" in OS.get_cmdline_user_args():
		await _landmark_shots()
		set_process(false)
		while jobs>0 or model_jobs>0:
			_pump_collision()
			await get_tree().process_frame
		get_tree().quit()
		return
	if "--smoke" in OS.get_cmdline_user_args():
		load_r = 1200
		unload_r = 1750
		await _sat_nav_test()
		await _landmark_shots()
		print("TEST roundabouts completed ",traffic.rb_done)
		set_process(false)
		while jobs>0 or model_jobs>0:
			_pump_collision()
			await get_tree().process_frame
		get_tree().quit()
		return
	if "--drives" in OS.get_cmdline_user_args():
		if DisplayServer.get_name()=="headless":
			load_r = 1200.0
			unload_r = 1450.0
		await _drive_suite()
		set_process(false)
		while jobs>0 or model_jobs>0:
			_pump_collision()
			await get_tree().process_frame
		get_tree().quit()
		return
	var times := []
	for t in tiles.values():
		if t.has("ms"):
			times.append(t.ms)
	print("TEST tile build ms: ", times)
	for k in 3:
		await get_tree().create_timer(4.0).timeout
		_traffic_stats("after %ds" % (4 * (k + 1)))
	cam_mode = 2
	await get_tree().create_timer(0.5).timeout
	await _shot("0_traffic_high")
	cam_mode = 0
	car.auto_input = true
	await get_tree().create_timer(1.5).timeout
	await _shot("1_start")
	var p0 := car.global_position
	car.throttle_in = 1.0
	await get_tree().create_timer(3.0).timeout
	var v := car.linear_velocity
	print("TEST after 3s throttle: speed %.1f m/s, along +Z %.2f, moved %s, up %.2f" % [v.length(), v.normalized().dot(car.global_transform.basis.z), car.global_position - p0, car.global_transform.basis.y.y])
	await _shot("2_driving")
	car.throttle_in = 0.4
	car.steer_in = 1.0
	await get_tree().create_timer(0.3).timeout
	print("TEST steer left: yaw rate %.2f (positive = turning left)" % car.angular_velocity.y)
	car.steer_in = 0.0
	car.throttle_in = 0.0
	var s0 := car.linear_velocity.length()
	car.brake_in = 1.0
	await get_tree().create_timer(1.0).timeout
	print("TEST braking 1s: %.1f -> %.1f m/s" % [s0, car.linear_velocity.length()])
	_traffic_stats("after braking")
	car.brake_in = 0.0
	cam_mode = 2
	await get_tree().create_timer(0.6).timeout
	await _shot("3_high")
	cam_mode = 1
	await get_tree().create_timer(0.3).timeout
	await _shot("4_cockpit")
	cam_mode = 0
	car.freeze = true
	cam.global_position = car.global_position + Vector3(60, 45, 60)
	cam.look_at(car.global_position)
	set_process(false)
	await get_tree().create_timer(0.3).timeout
	await _shot("5_overview")
	print("TEST fps %d" % Engine.get_frames_per_second())
	_traffic_stats("overview")
	set_process(true)
	# structures: start on each one and drive along it
	await _visit("rochester_bridge", Vector3(-2029.8, 8.0, -273.0), "6_rochester_bridge")
	await _visit("m2_viaduct", Vector3(-3724.9, 15.9, 1615.8), "7_m2_viaduct")
	await _visit("medway_tunnel_approach", Vector3(-632.0, -5.0, -1232.0), "8_tunnel_approach")
	await _visit("medway_tunnel", Vector3(-300.0, -11.0, -1199.0), "9_tunnel_inside")
	await _drive_suite()
	await _sat_nav_test()
	await _landmark_shots()
	print("TEST roundabouts: traffic cars that went round and left by an exit: %d" % traffic.rb_done)
	get_tree().quit()


func _drive_suite() -> void:
	# drive right across each structure, steering by the sat nav route
	var results := []
	if "--turning" in OS.get_cmdline_user_args():
		await _turning_test()
		return
	if "--accel" in OS.get_cmdline_user_args():
		await _accel_test()
		return
	if "--carshots" in OS.get_cmdline_user_args():
		await _car_shots()
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--road="):
			# drive the longest stretches of one named road, e.g. --road=New_Road
			var want := arg.substr(7).replace("_", " ").to_lower()
			var picks := []
			for e in nav.e_a.size():
				if nav.e_name[e] >= 0 and nav.names[nav.e_name[e]].to_lower().ends_with(want) and nav.e_len[e] > 80.0:
					picks.append(e)
			picks.sort_custom(func(x, y): return nav.e_len[x] > nav.e_len[y])
			for k in mini(4, picks.size()):
				var e: int = picks[k]
				var a2: Vector2 = nav.nodes[nav.e_a[e]]
				var b2: Vector2 = nav.nodes[nav.e_b[e]]
				if nav.e_dir[e] == -1:
					var sw := a2
					a2 = b2
					b2 = sw
				await _drive_test("%s %d" % [nav.names[nav.e_name[e]], k], a2, b2, nav.e_len[e] / 4.0 + 40.0)
			return
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="): only = arg.substr(7)
	for s in [["medway_tunnel", Vector2(-300,-1199),600.0], ["west_tunnel",Vector2(-300,-1188),600.0],
			["m2_viaduct",Vector2(-3724.9,1615.8),650.0], ["rochester_bridge", Vector2(-2029.8,-273),260.0],
			["strood_rail_road_bridge",Vector2(-2105,-330),250.0]]:
		if only == "" or only.contains(s[0]):
			results.append(await _cross(s[0],s[1],s[2]))
	for lane in [["Pier approach",Vector2(724.9,-999.1),Vector2(235.8,-1133.2)],["New Road east",Vector2(-1432,750),Vector2(248,1229)],["New Road west",Vector2(255,1244),Vector2(-1432,750)],["Bicknor Lane",Vector2(10070.6,9598.5),Vector2(10140.4,8594.5)],["Bimbury Lane",Vector2(5386.8,9180.4),Vector2(5807.4,7841.1)],["Luton High Street",Vector2(1142.5,2329),Vector2(1148,2100.2)]]:
		if only == "" or only.contains(lane[0]):
			results.append(await _drive_test(lane[0],lane[1],lane[2],175.0))
	for h in _steep_streets(6):
		if only != "" and not only.contains(h[0]): continue
		results.append(await _drive_test("hill " + h[0], h[1], h[2], 120.0))
	# a fixed random sample of ordinary roads around every town
	var per := 6 if only == "" else 0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sample="):
			per = int(a.substr(9))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1101
	# --seed=N picks a different set of roads: each release tests streets no earlier one drove
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			rng.seed = int(a.substr(7))
	var fails := []
	for s in SPOTS:
		var c := Vector2((s[3] - meta.lon0) * meta.lonm, -(s[2] - meta.lat0) * meta.latm)
		var pool := []
		for e in nav.e_a.size():
			if nav.e_cls[e] < 1 or nav.e_cls[e] > 3 or nav.e_len[e] < 150.0 or nav.e_len[e] > 600.0:
				continue
			var a2: Vector2 = nav.nodes[nav.e_a[e]]
			if a2.distance_to(c) < 1800.0:
				pool.append(e)
		for k in mini(per, pool.size()):
			var e: int = pool[rng.randi() % pool.size()]
			var nm: String = nav.names[nav.e_name[e]] if nav.e_name[e] >= 0 else "road"
			var a2: Vector2 = nav.nodes[nav.e_a[e]]
			var b2: Vector2 = nav.nodes[nav.e_b[e]]
			if nav.e_dir[e] == -1:
				var sw := a2
				a2 = b2
				b2 = sw
			var lbl := "%s %s %d" % [s[0], nm, k]
			var ok2 := await _drive_test(lbl, a2, b2, nav.e_len[e] / 4.0 + 40.0)
			results.append(ok2)
			if not ok2:
				fails.append(lbl)
	print("TEST sample failures: " + ", ".join(fails))
	var ok := 0
	for r in results:
		if r:
			ok += 1
	print("TEST drive-through summary: %d of %d passed" % [ok, results.size()])


## Times each car from rest to 60 mph (and 100 where there is room) on the longest straight, flat road.
## Screenshots of every car style from the front and rear quarters and the side: shots/car_<style>_<view>.png
func _car_shots() -> void:
	traffic.max_cars = 0
	# its own camera, so the chase camera's per-frame update cannot move the view between frames
	var shot_cam := Camera3D.new()
	shot_cam.fov = 38.0
	add_child(shot_cam)
	var headless := DisplayServer.get_name() == "headless"
	var dir := ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(dir)
	var views := {"front": Vector3(2.9, 1.25, 4.6), "rear": Vector3(-2.9, 1.35, -4.8), "side": Vector3(5.2, 2.6, 0.6)}
	for style in CarModel.STYLES:
		car.set_style(style)
		# the old body is freed at the end of this frame and the car resettles on its new wheels
		for i in 90:
			await get_tree().physics_frame
		for v in views:
			var o: Vector3 = views[v]
			o.z *= car.FRONT
			# a few frames with the camera re-aimed at where the car is now, then two complete draws,
			# and only then the picture: everything is awaited, so nothing changes before the grab
			for i in 6:
				shot_cam.look_at_from_position(car.global_transform * o, car.global_position + Vector3(0, 0.55, 0), Vector3.UP)
				shot_cam.make_current()
				await get_tree().process_frame
			shot_cam.look_at_from_position(car.global_transform * o, car.global_position + Vector3(0, 0.55, 0), Vector3.UP)
			shot_cam.make_current()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			if not headless:
				get_viewport().get_texture().get_image().save_png("%s/car_%s_%s.png" % [dir, style, v])
		print("TEST carshot ", style)
	shot_cam.queue_free()
	cam.make_current()


func _accel_test() -> void:
	var best := -1
	for e in nav.e_a.size():
		if nav.e_name[e] >= 0 and nav.names[nav.e_name[e]].to_lower().ends_with("grain road") and (best < 0 or nav.e_len[e] > nav.e_len[best]):
			best = e
	if best < 0:
		print("TEST accel: no road")
		return
	var a: Vector2 = nav.nodes[nav.e_a[best]]
	var b: Vector2 = nav.nodes[nav.e_b[best]]
	var keep_max := traffic.max_cars
	traffic.max_cars = 0
	for style in CarModel.STYLES:
		car.set_style(style)
		await _spawn_at(a)
		set_destination(b, "accel")
		if route_pts.size() < 2:
			continue
		var dir0 := (route_pts[mini(3, route_pts.size() - 1)] - route_pts[0]).normalized()
		car.place(car.global_position, Vector3(dir0.x, 0, dir0.y))
		car.auto_input = true
		for i in 60:
			await get_tree().physics_frame
		var t := 0.0
		var t60 := -1.0
		var t100 := -1.0
		var top := 0.0
		while t < 40.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			var p := car.global_position
			var spd := car.linear_velocity.length()
			top = maxf(top, spd)
			if t60 < 0.0 and spd >= 26.82:
				t60 = t
			if t100 < 0.0 and spd >= 44.7:
				t100 = t
			var left := Vector2(p.x, p.z).distance_to(b)
			if left < 40.0 + spd * spd / 12.0 or route_pts.size() < 2:
				break
			var tp := route_pts[route_pts.size() - 1]
			var acc := 0.0
			var pv := Vector2(p.x, p.z)
			for i in range(1, route_pts.size()):
				acc += pv.distance_to(route_pts[i])
				pv = route_pts[i]
				if acc >= 12.0 + spd:
					tp = route_pts[i]
					break
			var f := car.fwd()
			var dv := Vector3(tp.x - p.x, 0, tp.y - p.z).normalized()
			car.steer_in = clampf(atan2(f.z * dv.x - f.x * dv.z, f.x * dv.x + f.z * dv.z) * 2.0, -1.0, 1.0)
			car.throttle_in = 1.0
			car.brake_in = 0.0
			if fmod(t, 4.0) < get_physics_process_delta_time() and "--verbose" in OS.get_cmdline_user_args():
				var side := car.global_transform.basis.x
				var eng_sum := 0.0
				var contacts := 0
				for w in car.wheels:
					eng_sum += w.engine_force
					contacts += 1 if w.is_in_contact() else 0
				print("DBG accel %s t%.0f spd %.1f mph, sideways %.2f m/s, steer %.2f, engine %.0f N, wheels down %d, slope %.3f" % [style, t, spd * 2.237, car.linear_velocity.dot(side), car.steer_in, eng_sum, contacts, f.y])
		car.throttle_in = 0.0
		car.brake_in = 1.0
		for i in 120:
			await get_tree().physics_frame
		car.brake_in = 0.0
		car.auto_input = false
		set_destination(null, "")
		print("TEST accel %s: 0-60 mph %.1f s, 0-100 mph %.1f s, reached %.0f mph in %.0f m of road" % [style, t60, t100, top * 2.237, nav.e_len[best]])
	traffic.max_cars = keep_max
	car.set_style("civic")


## Approach a bridge or tunnel from `half` metres away on one side and drive to the same distance past it.
func _cross(label: String, mid: Vector2, half: float) -> bool:
	await _spawn_at(mid)
	var n := nearest_road(mid, 2, true)
	if n.is_empty():
		print("TEST %s: FAIL no road found" % label)
		return false
	var hit := nav.snap(mid)
	if hit.is_empty(): return false
	var ends := []
	for side in [-1,1]:
		var edge: int = hit.e
		var forward: bool = side * nav.e_dir[edge] >= 0
		var path := nav.pts.slice(hit.k+1,nav.e_p0[edge]+nav.e_pn[edge]) if forward else nav.pts.slice(nav.e_p0[edge],hit.k+1)
		if not forward: path.reverse()
		var at: Vector2 = hit.point
		var left := half
		for iteration in 60:
			for q in path:
				var length := at.distance_to(q)
				if length >= left:
					at = at.move_toward(q,left)
					left = 0
					break
				left -= length
				at = q
			if left <= 0: break
			var u := nav.e_b[edge] if forward else nav.e_a[edge]
			var next := -1
			var score := -INF
			for e in nav.adj[u]:
				if e == edge: continue
				var sign_dir := 1 if nav.e_a[e] == u else -1
				if sign_dir * side * nav.e_dir[e] < 0: continue
				var ep := nav.edge_points(e,u)
				var rank := (ep[1]-ep[0]).normalized().dot((at-mid).normalized()) + (2.0 if nav.e_cls[e]==nav.e_cls[edge] else 0.0)
				if rank > score:
					next = e
					score = rank
			if next < 0: break
			edge = next
			forward = nav.e_a[edge] == u
			path = nav.edge_points(edge,u)
		ends.append(at)
	return await _drive_test(label,ends[0],ends[1],half*0.5+40.0)


func _spawn_at(p: Vector2) -> void:
	_release_stream_hold()
	traffic.clear()
	spawn_point = Vector3(p.x, Terrain.height(p.x, p.y), p.y)
	car.freeze = true
	car.global_position = spawn_point + Vector3.UP * 0.6
	waiting_spawn = true
	load_screen.visible = true
	_update_tiles()
	var t0 := Time.get_ticks_msec()
	var shot_done := not ("--loadshot" in OS.get_cmdline_user_args())
	while waiting_spawn and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
		if not shot_done and Time.get_ticks_msec() - t0 > 2500:
			shot_done = true
			await _shot("loading_screen")


## Drives from a to b along the sat nav route with a simple autopilot; fails if the car stalls, flips or falls.
func _drive_test(label: String, a: Vector2, b: Vector2, max_t: float) -> bool:
	await _spawn_at(a)
	var start := nearest_road(a,2,true)
	if not start.is_empty():
		car.place(Vector3(start.point.x,start.h+0.65,start.point.y),Vector3(start.dir.x,0,start.dir.y))
	set_destination(b, label)
	print("TEST route ",label," ",a," -> ",b," length ",route_left)
	if route_pts.size() < 2:
		print("TEST %s: FAIL no route" % label)
		return false
	var dir0 := (route_pts[1]-route_pts[0]).normalized()
	car.place(car.global_position, Vector3(dir0.x, 0, dir0.y))
	car.auto_input = true
	var keep_max := traffic.max_cars
	traffic.max_cars = 0          # the test is of the roads themselves, not of dodging traffic
	traffic.clear()
	var t := 0.0
	var vmax := 15.5
	var top_seen := 0.0
	var next_shot := 2.0
	var shot_n := 0
	var stuck := 0.0
	var lo := 1e9
	var hi := -1e9
	var worst_drop := 0.0
	var prev_y := car.global_position.y
	var steepest := 0.0
	var verdict := ""
	if "--bench" in OS.get_cmdline_user_args():
		bench_frames.clear()
		upload_peak=0
		retire_peak=0
		attach_peak=0
		bench_time=Time.get_ticks_usec()
	while t < max_t:
		await get_tree().physics_frame
		if streaming_hold:
			if Time.get_ticks_msec()-hold_start>45000:
				verdict="FAIL road streaming timeout"
				break
			continue
		var dt := get_physics_process_delta_time()
		t += dt
		var p := car.global_position
		lo = minf(lo, p.y)
		hi = maxf(hi, p.y)
		worst_drop = maxf(worst_drop, prev_y - p.y)
		prev_y = p.y
		steepest = maxf(steepest, absf(car.fwd().y))
		var spd := car.linear_velocity.length()
		if Vector2(p.x, p.z).distance_to(b) < 25.0 or (dest == null and route_pts.is_empty()):
			verdict = "PASS"
			break
		# pure pursuit along the remaining route
		var look := 7.0 + spd * 0.8
		if route_pts.size()<2:
			verdict = "FAIL route lost"
			break
		var tp := route_pts[-1]
		var acc := 0.0
		var prevp := Vector2(p.x, p.z)
		for i in range(1, route_pts.size()):
			acc += prevp.distance_to(route_pts[i])
			prevp = route_pts[i]
			if acc >= look:
				tp = route_pts[i].move_toward(route_pts[i-1] if i>1 else Vector2(p.x,p.z),acc-look)
				break
		var f := car.fwd()
		var dv := Vector3(tp.x - p.x, 0, tp.y - p.z).normalized()
		var ang := atan2(f.z * dv.x - f.x * dv.z, f.x * dv.x + f.z * dv.z)
		car.steer_in = clampf(ang * 2.5, -1.0, 1.0)
		# drive at the speed the road allows, not a fixed 30 mph: check the road type twice a second
		if fmod(t, 0.5) < dt:
			var nr := nearest_road(Vector2(p.x, p.z), 1, false, p.y)
			if not nr.is_empty():
				var rt: String = nr.road[2]
				vmax = 31.0 if rt in ["motorway", "trunk", "motorway_link", "trunk_link"] else (24.0 if rt in ["primary", "primary_link"] else (20.0 if rt in ["secondary", "tertiary", "secondary_link", "tertiary_link"] else (9.0 if rt in ["service", "track", "pedestrian"] else 15.5)))
		top_seen = maxf(top_seen, spd)
		# slow for the sharpest bend within braking distance
		var bend := 0.0
		var reach := 18.0 + spd * spd / 9.0
		var run := 0.0
		var pv := Vector2(p.x, p.z)
		var d0 := Vector2(f.x, f.z).normalized()
		for i in range(1, route_pts.size()):
			var seg: Vector2 = route_pts[i] - pv
			var sl := seg.length()
			if sl > 0.5:
				bend = maxf(bend, absf(d0.angle_to(seg / sl)))
			run += sl
			pv = route_pts[i]
			if run > reach:
				break
		var tgt := clampf(vmax * (1.0 - bend / 1.1), 5.0, vmax)
		tgt = minf(tgt, maxf(5.0, vmax - absf(ang) * 22.0))
		car.throttle_in = 1.0 if spd < tgt - 0.5 else 0.0
		car.brake_in = 0.8 if spd > tgt + 2.0 else 0.0
		stuck = stuck + dt if spd < 1.0 and t > 3.0 else 0.0
		if "--verbose" in OS.get_cmdline_user_args() and fmod(t, 0.5) < dt:
			var wl := []
			for w in car.wheels:
				var cb = w.get_contact_body()
				wl.append("%s rpm%.0f eng%.0f brk%.1f skid%.2f %s" % ["C" if w.is_in_contact() else "-", w.get_rpm(), w.engine_force, w.brake, w.get_skidinfo(), (cb.get_class() + ":" + str(cb.collision_layer)) if cb else ""])
			if spd < 0.5 and t > 3.0:
				var q := PhysicsShapeQueryParameters3D.new()
				var bx := BoxShape3D.new()
				bx.size = Vector3(1.9, 0.9, 4.6)
				q.shape = bx
				q.transform = car.global_transform.translated_local(Vector3(0, 0.85, 0))
				q.collision_mask = 0xFFFF
				q.exclude = [car.get_rid()]
				for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
					var co: Object = hit.collider
					print("DBG touching %s %s layer %d" % [co.get_class(), co.name, co.collision_layer])
				var rest := get_world_3d().direct_space_state.get_rest_info(q)
				if not rest.is_empty():
					print("DBG contact point %s normal %s (car at %s)" % [rest.point, rest.normal, p])
			print("DBG t%.1f spd%.2f thr%.1f brk%.1f steer%.2f slope%.2f frozen%s pos%s | %s" % [t, spd, car.throttle_in, car.brake_in, car.steer_in, car.fwd().y, car.freeze, p, " ; ".join(wl)])
		if t >= next_shot and shot_n < 4 and "--record" in OS.get_cmdline_user_args():
			next_shot += maxf(4.0, max_t / 5.0)
			shot_n += 1
			await _shot("drive_" + label.replace(" ", "_").replace("'", "") + "_" + str(shot_n))
		if stuck > 4.0:
			verdict = "FAIL stalled at %s" % p
			break
		if car.global_transform.basis.y.y < 0.3:
			verdict = "FAIL flipped at %s" % p
			break
		if car.linear_velocity.y < -14.0:
			print("TEST fall tile ",tiles.get("%d_%d"%[floori(p.x/TILE),floori(p.z/TILE)],{}).get("state","absent"))
			verdict = "FAIL fell at %s" % p
			break
	if verdict == "PASS" and (worst_drop > 0.08 or steepest > 0.62):
		verdict = "FAIL abrupt grade or drop"
	if verdict != "" and verdict != "PASS":
		await _shot("fail_" + label.replace(" ", "_"))
	if verdict == "":
		verdict = "FAIL too slow (%.0f m short)" % Vector2(car.global_position.x, car.global_position.z).distance_to(b)
	car.throttle_in = 0.0
	car.steer_in = 0.0
	car.brake_in = 0.0
	car.auto_input = false
	traffic.max_cars = keep_max
	set_destination(null, "")
	if bench_time>0:
		bench_time=0
		var total:=0.0
		var stalls:=0
		for ms in bench_frames:
			total+=ms
			if ms>100: stalls+=1
		bench_frames.sort()
		if stalls>0 or bench_frames.is_empty(): bench_failed=true
		if bench_frames.size()>0:
			print("BENCH peak retirement %.2fms road attach %.2fms"%[retire_peak/1000.0,attach_peak/1000.0])
			print("BENCH peak upload slice %.2fms"%(upload_peak/1000.0))
		print("BENCH render peak: %d draw calls, %d objects, %.1f million triangles, video memory %.0f MB, load radius %d m" % [bench_draws, bench_objects, bench_prims / 1000000.0, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0, int(load_r)])
		bench_draws = 0
		bench_objects = 0
		bench_prims = 0
		for k in stage_us:
			print("BENCH stage %s: total %d ms, worst single %.2f ms" % [k, stage_us[k][0] / 1000, stage_us[k][1] / 1000.0])
			print("BENCH %s frames=%d avg=%.2fms p95=%.2fms worst=%.2fms over100=%d"%[label,bench_frames.size(),total/bench_frames.size(),bench_frames[int(bench_frames.size()*0.95)],bench_frames[-1],stalls])
	print("TEST drive %s: %s top speed %.0f mph in %.1f s, height %.1f..%.1f m, steepest %.0f%%, biggest drop in one step %.2f m" % [label, verdict, top_seen * 2.237, t, lo, hi, tan(asin(clampf(steepest, 0.0, 0.99))) * 100.0, worst_drop])
	return verdict == "PASS"


## The named streets with the steepest climb (by the terrain at their two ends), as [name, low end, high end].
func _steep_streets(count: int) -> Array:
	var by_name := {}
	for e in nav.e_a.size():
		var nm := nav.names[nav.e_name[e]]
		if nm == "" or nav.e_cls[e] > 3:
			continue
		if not by_name.has(nm):
			by_name[nm] = []
		by_name[nm].append(e)
	var cands := []
	for nm in by_name:
		# the two ends of the longest edge chain is overkill here: use the edge pair farthest apart
		var pts_list := PackedVector2Array()
		for e in by_name[nm]:
			pts_list.append(nav.nodes[nav.e_a[e]])
			pts_list.append(nav.nodes[nav.e_b[e]])
		var a := pts_list[0]
		var b := a
		for q in pts_list:
			if q.distance_to(a) > b.distance_to(a):
				b = q
		for q in pts_list:
			if q.distance_to(b) > a.distance_to(b):
				a = q
		var L := a.distance_to(b)
		if L < 250.0 or L > 1500.0:
			continue
		var ha := Terrain.height(a.x, a.y)
		var hb := Terrain.height(b.x, b.y)
		var grade := absf(hb - ha) / L
		cands.append([nm, a if ha < hb else b, b if ha < hb else a, grade])
	cands.sort_custom(func(x, y): return x[3] > y[3])
	var out := []
	for c in cands.slice(0, count):
		print("TEST hill candidate %s: average %.0f%% over %.0f m" % [c[0], c[3] * 100.0, (c[1] as Vector2).distance_to(c[2])])
		out.append(c)
	return out


func _tour() -> void:
	load_r=1200
	unload_r=1700
	var spot:=Vector2(-1880,55)
	aerial_open(spot)
	for row in [["rochester_top",spot,630,0],["rochester_air",spot,465,0.68],["luton_air",Vector2(1194,2220),325,0.52]]:
		centre3=row[1]
		altitude=row[2]
		tilt=row[3]
		_update_tiles()
		for j in 5: await get_tree().process_frame
		while jobs>0 or model_jobs>0:
			_pump_collision()
			await get_tree().process_frame
		print("TOUR ",row[0]," centre error ",_map_ray(get_viewport().get_visible_rect().size/2).distance_to(centre3))
		await _shot(row[0])
	aerial_close()
	for row in [["luton_street",Vector2(1179,2180),Vector2(1203,2218)],["luton_shelter",Vector2(1165,2159),Vector2(1179,2180)],["rochester_street",Vector2(-1773,124),Vector2(-1746,172)],["clock",Vector2(-1838,0),Vector2(-1844,-23)],["eastgate",Vector2(-1675,285),Vector2(-1657,311)]]:
		await _spawn_at(row[1])
		var n:=nearest_road(row[1],2,true)
		if n.is_empty():
			push_error("Tour road unavailable at "+str(row[1]))
			continue
		car.visible=false
		hud.hide()
		set_process(false)
		cam.fov=65
		var target:Vector2=row[2]
		cam.global_position=Vector3(n.point.x,n.h+2,n.point.y)
		cam.look_at(Vector3(target.x,Terrain.height(target.x,target.y)+(7.2 if row[0] in ["clock","eastgate"] else 4.0),target.y))
		for j in 5: await get_tree().process_frame
		print("TOUR ",row[0]," ",cam.global_position)
		await _shot(row[0])
		set_process(true)
		car.visible=true
		hud.show()
	print("TOUR complete")

func _sat_nav_test() -> void:
	await _spawn_at(Vector2(-1773.0, 124.0))
	var t0 := Time.get_ticks_usec()
	var target: Vector2
	for p in nav.places:
		if p[0] == "KFC" and (p[2] as Vector2).distance_to(Vector2(1014, 583)) < 100.0:
			target = p[2]
	set_destination(target, "KFC Gillingham")
	print("TEST sat nav: route Rochester -> KFC Gillingham %.1f miles, %d instructions, planned in %d ms; first: %s" % [route_left / 1609.0, route_steps.size(), (Time.get_ticks_usec() - t0) / 1000, route_steps[0][1] if not route_steps.is_empty() else "-"])
	await get_tree().create_timer(0.5).timeout
	toggle_big_map()
	big_map.zoom = 0.09
	big_map.centre = (Vector2(car.global_position.x, car.global_position.z) + target) * 0.5
	big_map.queue_redraw()
	await get_tree().create_timer(0.5).timeout
	await _shot("10_big_map_route")
	toggle_big_map()
	await _shot("11_satnav_hud")
	set_destination(null, "")


## --turning: full-lock circles forwards and backwards on the Priestfield pitch (flat and empty).
## Prints the diameter of the circle the car's centre traces and the speed it settles at.
func _turning_test() -> void:
	var c := Vector2(2136.05, 639.35)
	await _spawn_at(c)
	await get_tree().create_timer(1.0).timeout
	for style in ["civic", "wedge", "gt"]:
		car.set_style(style)
		for mode in ["forward", "reverse"]:
			car.freeze = false
			car.auto_input = true
			car.place(Vector3(c.x, Terrain.height(c.x, c.y) + 1.6, c.y - 12.0), Vector3(0.9086, 0, 0.4175))
			car.steer_in = 0.0
			car.throttle_in = 0.0
			car.brake_in = 0.0
			await get_tree().create_timer(2.0).timeout
			var lo := Vector2(INF, INF)
			var hi := Vector2(-INF, -INF)
			var t := 0.0
			var sp := 0.0
			while t < 16.0:
				await get_tree().physics_frame
				t += get_physics_process_delta_time()
				car.steer_in = 1.0
				# hold about 11 mph, as when turning in a car park, whatever the engine (30% throttle keeps a supercar accelerating)
				car.throttle_in = clampf((5.0 - car.linear_velocity.length()) * 0.3, 0.0, 0.3) if mode == "forward" else 0.0
				car.brake_in = 0.0 if mode == "forward" else 0.45
				if OS.get_cmdline_user_args().has("--verbose") and int(t * 20.0) % 20 == 0:
					var sk := []
					for w in car.wheels:
						sk.append("%.2f" % w.get_skidinfo())
					print("TURN %s %s t=%.1f v=%.1f steer=%.2f yaw=%.2f lat=%.2f skid=%s pos=%s" % [style, mode, t,
						car.linear_velocity.length(), car.steer_angle, car.angular_velocity.y,
						car.linear_velocity.dot(car.global_transform.basis.x), sk, car.global_position])
				if t > 6.0:
					var q := Vector2(car.global_position.x, car.global_position.z)
					lo = lo.min(q)
					hi = hi.max(q)
					sp = car.linear_velocity.length()
			print("TEST turning %s %s: circle %.1f m across at %.1f mph" % [style, mode, maxf(hi.x - lo.x, hi.y - lo.y), sp * 2.237])
	car.throttle_in = 0.0
	car.brake_in = 0.0
	car.steer_in = 0.0


## --shotlist=file.json: screenshots from a list of [name, x, z, dx, dy, dz] (camera offset from the target).
func _shot_list(path: String) -> void:
	var list = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not list is Array:
		print("TEST shot list unreadable: ", path)
		return
	for s in list:
		var q := Vector2(float(s[1]), float(s[2]))
		await _spawn_at(q)
		await _await_models()
		await get_tree().create_timer(1.0).timeout
		var target := Vector3(q.x, Terrain.height(q.x, q.y) + 4.0, q.y)
		set_process(false)
		car.visible = false
		hud.hide()
		cam.global_position = target + Vector3(float(s[3]), float(s[4]), float(s[5]))
		cam.look_at(target)
		await get_tree().create_timer(0.4).timeout
		await _shot("lm_" + String(s[0]))
		hud.show()
		car.visible = true
		set_process(true)
		print("TEST shot ", s[0])
	print("TEST shot list finished")


func _landmark_shots() -> void:
	for s in [["12_castle", Vector2(-1986, 70), Vector3(-60, 25, 55)], ["13_cathedral", Vector2(-1834.7, 121.0), Vector3(-90, 30, -20)],
			["14_kfc_robson", Vector2(1014.3, 583.3), Vector3(-14, 5, 10)], ["15_naval_memorial", Vector2(165.5, 696.5), Vector3(-45, 12, 35)],
			["16_pavs_phones", Vector2(-1752.4, 197.5), Vector3(-18, 6, 14)],
			["17_dockyard",Vector2(-160,-775),Vector3(-175,110,100)],
			["18_luton",Vector2(1148,2100.2),Vector3(0,12,42)],
			["19_upnor",Vector2(-208,-1871),Vector3(80,36,48)],
			["20_priestfield",Vector2(2136,639),Vector3(-95,60,120)],
			["21_priestfield_low",Vector2(2136,639),Vector3(-30,9,20)]]:
		await _spawn_at(s[1])
		await _await_models()
		await get_tree().create_timer(1.0).timeout
		var q: Vector2 = s[1]
		var target := Vector3(q.x, Terrain.height(q.x, q.y) + 3.0, q.y)
		if s[0] == "14_kfc_robson": print("TEST Robson outside KFC ",is_instance_valid(robson))
		if s[0] == "14_kfc_robson" and robson != null and is_instance_valid(robson):
			target = robson.global_position + Vector3(0, 1.5, 0)
			s[2] = robson.global_basis.z*4.3 + Vector3.UP*1.1
		set_process(false)
		car.visible = false
		cam.global_position = target + s[2]
		cam.look_at(target)
		await get_tree().create_timer(0.4).timeout
		await _shot(s[0])
		car.visible = true
		set_process(true)
	print("TEST landmark tour finished")


func _visit(label: String, at: Vector3, shot: String) -> void:
	traffic.clear()
	at.y += Terrain.height(at.x, at.z)   # heights given above the ground
	spawn_point = at
	cam_mode = 0
	car.freeze = true
	car.global_position = at + Vector3.UP * 0.6
	waiting_spawn = true
	_update_tiles()
	var t0 := Time.get_ticks_msec()
	while waiting_spawn and Time.get_ticks_msec() - t0 < 60000:
		await get_tree().process_frame
	var p0 := car.global_position
	print("TEST %s: placed at %s" % [label, p0])
	car.throttle_in = 0.8
	var lo := 1e9
	var hi := -1e9
	for k in 40:
		await get_tree().create_timer(0.1).timeout
		lo = minf(lo, car.global_position.y)
		hi = maxf(hi, car.global_position.y)
	print("TEST %s: after 4s speed %.1f m/s, y range %.1f..%.1f, moved %.0f m, up %.2f, below-ground mode %s" % [label, car.linear_velocity.length(), lo, hi, (car.global_position - p0).length(), car.global_transform.basis.y.y, car_below])
	car.throttle_in = 0.0
	await get_tree().create_timer(0.4).timeout
	await _shot(shot)
	if label.ends_with("bridge") or label.ends_with("viaduct"):
		var keep := cam.global_transform
		var cp := car.global_position
		set_process(false)
		cam.global_position = cp + Vector3(-70, 0.0, 50)
		cam.global_position.y = maxf(Terrain.height(cam.global_position.x, cam.global_position.z), water_level) + 3.0
		cam.look_at(cp + Vector3(0, -4, 0))
		await get_tree().create_timer(0.3).timeout
		await _shot(shot + "_side")
		cam.global_transform = keep
		set_process(true)


# ---------- cuttings and tunnels ----------

## Send the nearest open cuttings to the shaders that cut the ground away above them.
func _update_cuts() -> void:
	var p := car.global_position if playing else spawn_point
	var items := []
	for t in tiles.values():
		if t.state != "ready" or not t.has("cuts"):
			continue
		var c: PackedFloat32Array = t.cuts
		for i in range(0, c.size(), 5):
			var d := Vector2(c[i] - p.x, c[i + 1] - p.z).length()
			if d < 2500.0:
				items.append([d, Vector4(c[i], c[i + 1], c[i + 2], c[i + 3]), c[i + 4]])
	items.sort_custom(func(a, b): return a[0] < b[0])
	var segs := PackedVector4Array()
	var radii := PackedFloat32Array()
	for it in items.slice(0, 96):
		segs.append(it[1])
		radii.append(it[2])
	segs.resize(96)
	radii.resize(96)
	cut_segs = segs
	cut_radii = radii
	cut_n = mini(items.size(), 96)
	for m in cut_mats:
		_apply_cuts(m)
	_apply_cuts(far_mat)
	for t in tiles.values():
		for m in t.get("mats", []):
			_apply_cuts(m)


var cut_segs := PackedVector4Array()
var cut_radii := PackedFloat32Array()
var cut_n := 0

func _apply_cuts(m: ShaderMaterial) -> void:
	m.set_shader_parameter("cuts", cut_segs)
	m.set_shader_parameter("cut_r", cut_radii)
	m.set_shader_parameter("cut_count", cut_n)


## In a cutting or the tunnel the car must not touch the ground plane above it.
var streaming_hold:=false
var saved_speed:=Vector3.ZERO
var saved_spin:=Vector3.ZERO
var hold_start:=0

func _release_stream_hold() -> void:
	if not streaming_hold: return
	streaming_hold=false
	car.freeze=false
	car.linear_velocity=saved_speed
	car.angular_velocity=saved_spin
	traffic.set_physics_process(true)
	if autotest: print("STREAM waited ",Time.get_ticks_msec()-hold_start," ms at ",car.global_position)

# Prevent a moving vehicle from entering an unfinished physics tile.
# Do not block the render loop or the worker pool while it loads.
func _check_stream_edge() -> void:
	var vel:=saved_speed if streaming_hold else car.linear_velocity
	var predicted:=car.global_position+vel*0.33
	var key:="%d_%d"%[floori(predicted.x/TILE),floori(predicted.z/TILE)]
	if not index.has(key) or tiles.get(key,{}).get("state","")=="ready":
		_release_stream_hold()
	elif not streaming_hold:
		saved_speed=vel
		saved_spin=car.angular_velocity
		hold_start=Time.get_ticks_msec()
		streaming_hold=true
		car.freeze=true
		traffic.set_physics_process(false)
		_message("Loading roadâ€¦")

func _physics_process(_dt: float) -> void:
	_lap_t = Time.get_ticks_usec()
	if car!=null and playing and not waiting_spawn and not aerial and (not car.freeze or streaming_hold):
		_check_stream_edge()
	_lap("p: stream edge")
	if car == null or car.freeze:
		return
	var p := car.global_position
	var q := Vector2(p.x, p.z)
	var inside := false
	# Check the complete vehicle length before its nose reaches the cut.
	if p.y < Terrain.height(p.x,p.z)+4.0 or (p.x>220 and p.x<530 and p.z< -1000 and p.z> -1200):
		for t in tiles.values():
			if t.state != "ready" or not t.has("below"):
				continue
			var b: PackedFloat32Array = t.below
			for i in range(0, b.size(), 5):
				var c := Geometry2D.get_closest_point_to_segment(q, Vector2(b[i], b[i + 1]), Vector2(b[i + 2], b[i + 3]))
				if q.distance_to(c) < b[i + 4]:
					inside = true
					break
			if inside:
				break
	_lap("p: below")
	if inside != car_below:
		car_below = inside
		car.collision_mask = 1 if inside else 3



func _traffic_stats(label: String) -> void:
	var n := traffic.cars.size()
	var moving := 0
	var sum := 0.0
	var close := 0
	var near := 0
	for c in traffic.cars:
		sum += c.speed
		if c.speed > 1.0:
			moving += 1
		if c.position.distance_to(car.global_position) < 150.0:
			near += 1
		for o in traffic.cars:
			if o != c and o.position.distance_to(c.position) < 3.0:
				close += 1
	print("TEST traffic %s: %d cars (%d within 150 m), %d moving, mean speed %.1f m/s, overlapping pairs %d, fps %d, traffic step %d us, draw calls %d" % [label, n, near, moving, sum / maxf(n, 1), close / 2, Engine.get_frames_per_second(), traffic.last_us, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("TEST perf: process %.1f ms, physics %.1f ms, primitives %d, objects %d, physics pairs %d, active bodies %d" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME), Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
