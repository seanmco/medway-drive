extends Node3D
const Settings = preload("res://scripts/settings.gd")
const Controls = preload("res://scripts/controls.gd")
const Figure = preload("res://scripts/figure.gd")
# 1.5.0 - 2.0.0 modules (no class_names: preloaded here)
const Layers = preload("res://scripts/layers.gd")
const HouseKit = preload("res://scripts/house_kit.gd")
const Missions = preload("res://scripts/missions.gd")
const Director = preload("res://scripts/director.gd")
const Phone = preload("res://scripts/phone.gd")
const Player = preload("res://scripts/player.gd")
const CarEntry = preload("res://scripts/car_entry.gd")
const Interact = preload("res://scripts/interact.gd")
const Ragdoll = preload("res://scripts/ragdoll.gd")
const Pedestrians = preload("res://scripts/pedestrians.gd")
const WalkGraph = preload("res://scripts/walk_graph.gd")
const Melee = preload("res://scripts/melee.gd")
const Wanted = preload("res://scripts/wanted.gd")
const Police = preload("res://scripts/police.gd")
const Weapons = preload("res://scripts/weapons.gd")
const SaveGame = preload("res://scripts/savegame.gd")
const Boat = preload("res://scripts/boat.gd")
const Interiors = preload("res://scripts/interiors.gd")
const Stealth = preload("res://scripts/stealth.gd")
const Ghosts = preload("res://scripts/ghosts.gd")
const Crews = preload("res://scripts/crews.gd")
const CrewSwitch = preload("res://scripts/crew_switch.gd")
const Climb = preload("res://scripts/climb.gd")
const Garage = preload("res://scripts/garage.gd")
const DamageFx = preload("res://scripts/damage_fx.gd")
# 2.1: tuning, gauges, street events, the roof gun, tougher police
const TuningUi = preload("res://scripts/tuning_ui.gd")
const BoostHud = preload("res://scripts/boost_hud.gd")
const TimeTrials = preload("res://scripts/time_trials.gd")
const NightMeet = preload("res://scripts/night_meet.gd")
const SpeedCameras = preload("res://scripts/speed_cameras.gd")
const CarWeapons = preload("res://scripts/car_weapons.gd")
const CarAim = preload("res://scripts/car_weapon_aim.gd")
const GunHud = preload("res://scripts/car_weapon_hud.gd")
const PoliceArmed = preload("res://scripts/police_armed.gd")
const PoliceHeli = preload("res://scripts/police_heli.gd")
const PoliceRoadblocks = preload("res://scripts/police_roadblocks.gd")
const SpeedHumps = preload("res://scripts/speed_humps.gd")
const AudioManager = preload("res://scripts/audio/audio_manager.gd")
const VoicePlayer = preload("res://scripts/voice_player.gd")
const Inventory = preload("res://scripts/inventory.gd")
const Shop = preload("res://scripts/shop.gd")
const Warmup = preload("res://scripts/warmup.gd")
const Unstick = preload("res://scripts/unstick.gd")
## Medway Drive: streams 1 km map tiles around the car, builds them on worker threads,
## and runs the camera, HUD, menu and the automatic test (--autotest).

const TILE := 1000.0
## Lanes beside a higher road where the coarse solid ground of the bank stands in the lane although it is drawn clear: the car
## ignores that ground there and stands on the road's own solid. Per tile: x, z, x, z of a stretch and the reach to each side.
const LOW_LANES := {"-2_9": [-1253.9, 9226.0, -1254.3, 9210.4, 4.1, -1252.6, 9156.0, -1251.0, 9130.5, 4.1,
	-1251.0, 9130.5, -1248.8, 9110.6, 4.1, -1248.8, 9110.6, -1245.8, 9090.8, 4.1, -1245.8, 9090.8, -1242.5, 9071.1, 4.1,
	-1242.5, 9071.1, -1239.6, 9054.0, 4.1]}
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
var max_jobs := 4                 # tiles being made at once behind a loading screen, and
var play_jobs := 2                # while the game is being played
var high_quality := true          # true on High and Ultra
var quality := 2                  # 0 Low, 1 Medium, 2 High, 3 Ultra
const QUALITY_NAMES := ["Low", "Medium", "High", "Ultra"]

var meta := {}
var index := {}
var tiles := {}
var jobs := 0                     # tiles asked for and not ready yet (made, or waiting for their collision)
var building := 0                 # those of them that a worker has
var car: Car
var traffic: Traffic
var daynight: DayNight
var clock_lbl: Label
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
var works_mat: Material
var earth_mat: Material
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

# story, on foot, people, police (1.5.0 - 2.0.0)
var missions: Node = null
var director: Node = null
var phone: Node = null
var player: CharacterBody3D = null
var car_entry: Node = null
var interact: Node = null
var ragdolls: Node3D = null
var pedestrians: Node3D = null
var melee: Node = null
var wanted: Node = null
var police: Node = null
var weapons: Node = null
# story systems (2.0.0)
var boats: Array = []                 # drivable boats (scripts/boat.gd); car_entry.find_car looks through these
var interiors: Node = null
var stealth: Node = null
var ghosts: Node3D = null
var crews: Node = null
var crew_switch: Node = null
var climb: Node = null
var garage: Node = null
var damage_fx: Node = null
# 2.1 (the modules find each other by these names)
var tuning: Node = null               # scripts/tuning_ui.gd
var boost_hud: Control = null         # scripts/boost_hud.gd
var time_trials: Node = null          # scripts/time_trials.gd
var night_meet: Node = null           # scripts/night_meet.gd
var speed_cameras: Node = null        # scripts/speed_cameras.gd
var car_weapons: Node3D = null        # scripts/car_weapons.gd, on the player's car
var car_aim: RefCounted = null        # scripts/car_weapon_aim.gd
var gun_hud: Control = null           # scripts/car_weapon_hud.gd
## The tougher police of docs/PLAN_2_2_OPEN_WORLD.md (roadblocks, spike strips, armed police, the helicopter) come after
## 2.1: the owner's order. Everything is joined up; true turns it on (tools/main_wiring_test.gd -- --tough-police).
static var tougher_police := false
var police_armed: Node = null         # scripts/police_armed.gd: levels 4 and 5
var police_heli: Node3D = null        # scripts/police_heli.gd: levels 4 and 5
var roadblocks: Node = null           # scripts/police_roadblocks.gd: level 3 up
var _nos_fov := 0.0                   # degrees the view is widened by while the nitrous flows
# sound, voices, torch and inventory (2.0.0 owner requests 3 and 7)
var audio: Node = null                # scripts/audio/audio_manager.gd
var voice: Node = null                # scripts/voice_player.gd
var inventory: Node = null            # scripts/inventory.gd
var shop: Node = null                 # scripts/shop.gd (Lantern & Lever Hardware)
var warmup: Node3D = null             # scripts/warmup.gd: shaders, car shapes and sounds made behind the first loading screen
var unstick: Node = null              # scripts/unstick.gd: R on foot
var _scene_auto_input := false
var _spawn_yaw := NAN                # Continue: turn the car to this heading when the spawn ends
var _spawn_on_foot := false          # Continue: step out of the car when the spawn ends
var continue_btn: Button = null
var _story_btns: Array[Button] = []
## Places the story uses that are not mission data yet: name -> [Vector3 position, yaw].
var story_spots := {"old_fire_station_parking": [LmChatham.FIRE_STATION_PARKING, LmChatham.FIRE_STATION_PARKING_YAW]}


func _ready() -> void:
	# Tile tasks are high priority: the engine runs only 3 in 10 of its threads on low priority ones (4 of 16, 2 of 8,
	# 1 of 4), however many are asked for. At least one thread always stays free for the engine's own work.
	var cores := OS.get_processor_count()
	var pool := int(ProjectSettings.get_setting("threading/worker_pool/max_threads", -1))
	if pool > 0: cores = mini(cores, pool)
	max_jobs = clampi(cores - 2, 1, 6)
	_closing = false
	play_jobs = clampi(cores / 3, 1, 4)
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
	# Blender houses and street furniture: models and shared materials loaded once, on this thread, before any
	# tile job runs (the workers only read them)
	HouseKit.warm()
	_warm_props()
	_setup_story()
	var tail := FrameTail.new()
	tail.name = "FrameTail"
	tail.game = self
	tail.process_priority = 1000
	add_child(tail)
	pace_workers = "--pace" in OS.get_cmdline_user_args()
	warmup = Warmup.new()
	warmup.name = "Warmup"
	add_child(warmup)
	warmup.setup(self)
	_perf_setup()
	tiles["global"] = {"state": "loading", "keep": true, "i": 0, "j": 0}
	jobs += 1
	building += 1
	_worker(_job.bind("global"), true)
	_menu_focus(menu)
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
	env.ambient_light_color = Color(0.11, 0.13, 0.2)
	Settings.setup_audio()
	Controls.setup()
	if not autotest:
		_apply_display()
	quality = int(Settings.get_value("graphics", "preset"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--quality="):
			quality = int(a.substr(10))   # tests and benchmarks pick a preset
	_apply_quality()
	daynight = DayNight.new()
	add_child(daynight)
	daynight.setup(self)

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
	# bridges, walls and cuttings: Gemini concrete and brick; embankments: Gemini grass (world-projected)
	works_mat = _works_material("conc_bridge_gemini", 0.25, true)
	earth_mat = _works_material("grass_bank_gemini", 0.18, false)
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
	# close-up grass detail (Gemini texture), as a brightness pattern only; fades out by 220 m
	if ResourceLoader.exists("res://assets/tex/grass_bank_gemini/col.jpg"):
		terrain_mat.set_shader_parameter("detail_tex", load("res://assets/tex/grass_bank_gemini/col.jpg"))
		terrain_mat.set_shader_parameter("has_detail", true)
		terrain_mat.set_shader_parameter("detail_luma", 0.131)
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
	_worker(nav.load_all)
	traffic = Traffic.new()
	traffic.game = self
	add_child(traffic)
	car.freeze = true
	# collision layers (scripts/layers.gd, step B: the player's car and traffic are on CARS)
	car.collision_mask = Layers.CAR_MASK
	car.collision_layer = Layers.CARS
	# on foot (1.6.0) and people (1.7.0 / 1.8.0); order matters: interact before car_entry, ragdolls first of the three
	player = Player.new(); player.name = "Player"; add_child(player); player.setup(self)
	interact = Interact.new(); interact.name = "Interact"; add_child(interact); interact.setup(self)
	car_entry = CarEntry.new(); car_entry.name = "CarEntry"; add_child(car_entry); car_entry.setup(self)
	ragdolls = Ragdoll.new(); ragdolls.name = "Ragdolls"; add_child(ragdolls); ragdolls.setup(self)
	pedestrians = Pedestrians.new(); pedestrians.name = "Pedestrians"; add_child(pedestrians); pedestrians.setup(self)
	traffic.set_people_provider(pedestrians.people_near)
	pedestrians.set_density(float(Settings.cfg().get_value("world", "pedestrians", 1.0)))
	if quality == 0:
		pedestrians.max_count = 80
	pedestrians.knocked.connect(_on_person_knocked)
	melee = Melee.new(); melee.name = "Melee"; add_child(melee); melee.setup(self)
	melee.hit.connect(_on_melee_hit)
	cam = Camera3D.new()
	cam.far = load_r + 200.0
	cam.near = 0.1
	add_child(cam)
	cam.current = true
	cam.position = Vector3(0, 300, 300)
	cam.look_at(Vector3.ZERO)
	_setup_story_systems()


## Story systems (2.0.0): interiors, climbing, crews and the Sam / Kit switch, stealth and ghosts. Made once the
## on-foot module, melee, traffic and the camera exist; boats are made by spawn_boat() when a mission wants one.
func _setup_story_systems() -> void:
	interiors = Interiors.new(); interiors.name = "Interiors"; add_child(interiors); interiors.setup(self)
	climb = Climb.new(); climb.name = "Climb"; add_child(climb); climb.setup(self)
	climb.add_story_spots()      # Waghorn's plinth (Chatham) and four Rochester Castle curtain-wall sections
	crews = Crews.new(); crews.name = "Crews"; add_child(crews); crews.setup(self)
	crew_switch = CrewSwitch.new(); crew_switch.name = "CrewSwitch"; add_child(crew_switch)
	crew_switch.game = self
	crew_switch.switched.connect(func(_i: int, _id: String) -> void: _snap_camera())
	stealth = Stealth.new(); stealth.name = "Stealth"; add_child(stealth); stealth.setup(self)
	ghosts = Ghosts.new(); ghosts.name = "Ghosts"; add_child(ghosts); ghosts.setup(self)
	interiors.keep_visible(ghosts)   # ghosts walk inside interiors too (the tunnels' soldier)


## A drivable boat of `style` ("launch" or "rib") on the water at pos (y is set to the surface), nose along
## (sin yaw, 0, cos yaw). Kept in `boats` (car_entry boards them like cars); freed boats drop out of the list.
func spawn_boat(style: String, pos: Vector3, yaw := 0.0) -> Node3D:
	for b in boats.duplicate():
		if not is_instance_valid(b):
			boats.erase(b)
	var nb: Node3D = Boat.spawn(self, style, pos, yaw)
	if nb != null:
		boats.append(nb)
		# navigation lights on after dark, so mission boats (Mags's launch, Brice's RIBs) can be seen; L toggles
		if daynight != null and daynight.night > 0.2 and nb.has_method("set_lights"):
			nb.set_lights(true)
	return nb


## What the player drives: a boat (car_entry.in_boat()) or the car. The camera, HUD, streaming and maps follow it.
func map_vehicle() -> Node3D:
	if car_entry != null and car_entry.in_boat():
		return car_entry.vehicle
	return car


func _vehicle_velocity() -> Vector3:
	var v := map_vehicle()
	return (v as RigidBody3D).linear_velocity if v is RigidBody3D else Vector3.ZERO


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
	if inventory: inventory.refresh_quality()     # the torch beam's shadows (High and up)


func _save_quality() -> void:
	Settings.set_value("graphics", "preset", quality)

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
	sky_hint.text="  3D   /   %d m    %03d°     ·     Drag to pan    Right-drag to tilt    Wheel to zoom    Click to route    N north    M map    B drive    %s  " % [altitude,wrapi(roundi(-rad_to_deg(heading)),0,360),"Loading…" if jobs>0 else ""]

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
	return spawn_point if waiting_spawn or not playing else car_entry.focus_position()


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
var col_queue := {}                # tile key -> its pieces [layer, mask, faces] waiting to become collision, last first
var build_lock := Mutex.new()      # the landmark models' shared materials and meshes
var park_lock := Mutex.new()       # CarModel's shared tables (parked cars); apart, so no tile waits for a landmark
var _dropped := {}                 # tiles left behind while a worker has them: it stops at its next step
var _drop_lock := Mutex.new()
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

## Closing. The workers run functions of this node and often wait for this thread to run their rendering commands, so
## the node must not go, and this thread must not simply wait, while they are at it: the process hung or crashed.
## Whatever closes the game (the window, quit(), a test's end) comes through _exit_tree().
static var _closing := false       # the workers stop at their next step (static: also read after the node has gone)
const CLOSE_WAIT := 3000           # ms
var _work: Array[int] = []         # the tasks given to the engine's threads

func _worker(what: Callable, high := false) -> void:
	for i in range(_work.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_work[i]):
			WorkerThreadPool.wait_for_task_completion(_work[i])      # done: this only gives its memory back
			_work.remove_at(i)
	_work.append(WorkerThreadPool.add_task(what, high))


func _working() -> bool:
	for id in _work:
		if not WorkerThreadPool.is_task_completed(id): return true
	for id in interiors._requested:       # the engine loads these on its own threads
		if ResourceLoader.load_threaded_get_status(String(Interiors.DEFS[id].model)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS: return true
	return false

func _stop_workers() -> void:
	_closing = true
	var t0 := Time.get_ticks_msec()
	while _working():
		_rs_flush("rs queue")
		OS.delay_usec(500)
		if Time.get_ticks_msec() - t0 > CLOSE_WAIT and not autotest and get_tree().get_script() == null:
			# A tile can take 10 s to work out and cannot be stopped half way. Everything is saved by now: end here.
			# (Not in a test: it would lose its exit code. It waits.)
			OS.kill(OS.get_process_id())
	for id in _work:
		WorkerThreadPool.wait_for_task_completion(id)
	_work.clear()


func _exit_tree() -> void:
	_shot_wait()
	_stop_workers()
	if _probe_rid.is_valid():
		RenderingServer.free_rid(_probe_rid)
		_probe_rid = RID()
	for root in retiring:
		if is_instance_valid(root): root.free()
	retiring.clear()
	for i in range(attach_head, attach_queue.size()):
		var a = attach_queue[i]
		if a != null and is_instance_valid(a[3]) and not (a[3] as Node).is_inside_tree() and (a[3] as Node).get_parent() == null:
			(a[3] as Node).free()
	attach_queue.clear()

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
			var ahead:=not aerial and not waiting_spawn and _rect_dist(i,j,p+_vehicle_velocity().limit_length(40)*10.0)<=load_r
			if d <= (minf(840,load_r) if waiting_spawn else load_r) or ahead:
				var priority:=d
				if not aerial and not waiting_spawn and d>260:
					priority=0.4*d+0.6*_rect_dist(i,j,p+_vehicle_velocity().limit_length(36)*10.0)
				want.append([priority, key, i, j])
	var elsewhere := 0                 # tiles still being made for the place a loading screen has left
	for key in tiles.keys():
		var t: Dictionary = tiles[key]
		if t.state == "loading" and not t.has("node") and not t.has("keep"):
			var far := _rect_dist(t.i, t.j, p)
			if waiting_spawn and far > 840.0: elsewhere += 1
			_drop(key, not aerial and far > unload_r)
		if aerial and _rect_dist(t.i,t.j,held_pos)<750.0: continue
		if not t.has("keep") and t.state == "ready" and _rect_dist(t.i, t.j, p) > unload_r:
			var old:Node=t.node
			remove_child(old)
			retiring.append(old)
			Terrain.forget(t.i, t.j)
			car_entry.forget_tile(key)
			pedestrians.remove_tile(key)
			tiles.erase(key)
	want.sort_custom(func(a, b): return a[0] < b[0])
	var most := play_jobs
	if waiting_spawn or aerial or streaming_hold:
		most = max_jobs + mini(elsewhere, maxi(0, mini(3, OS.get_processor_count() - 2 - max_jobs)))
	for w in want:
		# (a tile waiting for the main thread to add its collision has given its worker back; not too many of those)
		if building >= most or jobs >= most + 8:
			break
		# the loading screen waits for the tiles within 700 m: more than four at once would slow those down
		if waiting_spawn and w[0] >= 700.0 and building >= 4:
			break
		tiles[w[1]] = {"state": "loading", "i": w[2], "j": w[3]}
		jobs += 1
		building += 1
		_worker(_job.bind(w[1]), true)


func _drop(key: String, gone: bool) -> void:
	if _dropped.has(key) == gone:      # only this thread writes the table
		return
	_drop_lock.lock()
	if gone: _dropped[key] = true
	else: _dropped.erase(key)
	_drop_lock.unlock()


func _is_dropped(key: String) -> bool:
	_drop_lock.lock()
	var gone := _dropped.has(key)
	_drop_lock.unlock()
	return gone


## What each worker is doing right now (tile key -> phase), for the tracer: a slow "rs queue" is the main thread
## running the rendering commands those workers queued in the last frame.
var _phase := {}
var _phase_lock := Mutex.new()

func _ph(key: String, what: String) -> void:
	if perf_ms <= 0.0:
		return
	_phase_lock.lock()
	if what == "":
		_phase.erase(key)
	else:
		_phase[key] = what
	_phase_lock.unlock()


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
	if _closing: return
	if _is_dropped(key):
		_job_done.call_deferred(key, {})
		return
	var path := "res://data/tiles/global.json" if key == "global" else "res://data/tiles/t_%s.json" % key
	var t0 := Time.get_ticks_msec()
	_ph(key, "read")
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	var t_parse := Time.get_ticks_msec() - t0
	var t1 := Time.get_ticks_msec()
	_ph(key, "build")
	var res := TileBuilder.build(data if data is Array else [], key)
	if _closing: return
	if _is_dropped(key):
		_ph(key, "")
		_job_done.call_deferred(key, {})
		return
	SpeedHumps.apply(res, data if data is Array else [], key)      # before _prebuild() makes meshes and bodies of it
	LmSvHooFronts.tidy(key, res)
	if _closing: return
	# pavements, footways and crossings for the pedestrians (1.7.0)
	if key != "global":
		res["walk"] = WalkGraph.new().build(res, LmRochA.walk_feats(data, key) if data is Array else [], key)
	LmRochD.apply(res, data if data is Array else [], key)      # Rochester High Street's shared pieces: needs the walk graph, and comes before _prebuild()
	LmSvBlueBoar.apply(res, key)      # Blue Boar Lane car park: after it, for it lies on the finished ground
	if _closing: return
	var t2 := Time.get_ticks_msec()
	res["pre"] = _prebuild(key, res)
	res["stage_ms"] = {"read": t_parse, "build": t2 - t1, "meshes and models": Time.get_ticks_msec() - t2}
	if _closing:
		(res.pre.node as Node).free()
		return
	res["ms"] = Time.get_ticks_msec() - t0
	_ph(key, "")
	_job_done.call_deferred(key, res)


## Split collision triangles into compact pieces (by 200 m square, then by count) so that each piece's
## search tree is quick to build. 1,200 triangles a piece (2.0.1; it was 5,000): the physics server builds the
## tree on the main thread whatever thread makes the shape, about 1 ms per 1,200 triangles and up to 11 ms for a
## 5,000 piece while the tile workers are busy, and one piece cannot be spread over frames.
const COL_TRIS := 1200
static func _chunks(faces: PackedVector3Array, max_tris := COL_TRIS) -> Array:
	var out: Array = []
	if faces.is_empty():
		return out
	var cells := _runs(faces, 200.0)
	var most := max_tris * 3
	for k in cells:
		var runs: PackedInt32Array = cells[k]
		var piece := PackedVector3Array()
		for r in range(0, runs.size(), 2):
			var a := runs[r]
			var b := runs[r + 1]
			while b - a >= most - piece.size():
				var m := a + most - piece.size()
				piece.append_array(faces.slice(a, m))
				out.append(piece)
				piece = PackedVector3Array()
				a = m
			if a < b:
				piece.append_array(faces.slice(a, b))
		if not piece.is_empty():
			out.append(piece)
	return out


## Triangles sorted into squares by their middle: square -> [first vertex, last + 1] of each run of neighbours in the
## list that lie in it. Most of a tile's triangles are listed next to others of the same square.
static func _runs(v: PackedVector3Array, side: float) -> Dictionary:
	var cells := {}
	var x0 := INF
	var x1 := -INF
	var z0 := INF
	var z1 := -INF
	var from := 0
	var k := Vector2i.ZERO
	var size := v.size() / 3 * 3
	for i in range(0, size, 3):
		var c := (v[i] + v[i + 1] + v[i + 2]) / 3.0
		if c.x >= x0 and c.x < x1 and c.z >= z0 and c.z < z1:
			continue
		if i > from:
			if not cells.has(k):
				cells[k] = PackedInt32Array()
			cells[k].append(from)
			cells[k].append(i)
		from = i
		k = Vector2i(floori(c.x / side), floori(c.z / side))
		x0 = k.x * side
		x1 = x0 + side
		z0 = k.y * side
		z1 = z0 + side
	if size > from:
		if not cells.has(k):
			cells[k] = PackedInt32Array()
		cells[k].append(from)
		cells[k].append(size)
	return cells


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
		_pace()
	var paced := 0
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
			paced += (k[o] as PackedVector3Array).size()
			if paced > 30000:
				paced = 0
				_pace()


## Triangles (v, n, c, three entries each) sorted into 250 m blocks by their middle.
static func _split_blocks(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray) -> Dictionary:
	var cells := _runs(v, 250.0)
	var out := {}
	for k in cells:
		var runs: PackedInt32Array = cells[k]
		var bv := PackedVector3Array()
		var bn := PackedVector3Array()
		var bc := PackedColorArray()
		for r in range(0, runs.size(), 2):
			bv.append_array(v.slice(runs[r], runs[r + 1]))
			bn.append_array(n.slice(runs[r], runs[r + 1]))
			bc.append_array(c.slice(runs[r], runs[r + 1]))
		out[k] = [bv, bn, bc]
	return out


func _prebuild(key: String, res: Dictionary) -> Dictionary:
	var node := Node3D.new()
	var tmats := []
	var cols: Array = []   # [layer, mask, faces]: collision pieces, added by the main thread a few per frame
	var gd: Dictionary = res.ground
	_ph(key, "ground")
	if not gd.is_empty():
		var mat: ShaderMaterial = terrain_mat.duplicate()
		if gd.has("asphalt"):
			mat.set_shader_parameter("asphalt", ImageTexture.create_from_image(gd.asphalt))
			mat.set_shader_parameter("has_asphalt", true)
			_pace()
		if gd.land != null:
			mat.set_shader_parameter("land", ImageTexture.create_from_image(gd.land))
			mat.set_shader_parameter("has_land", true)
			_pace()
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
			_pace()
		for piece in _chunks(gd.faces):
			cols.append([Layers.TERRAIN, Layers.STATIC_MASK, piece])
	_ph(key, "layers")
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
		_pace()
	_ph(key, "walls")
	var w: Array = res.walls
	if not (w[0] as PackedVector3Array).is_empty():
		var r: Array = res.roofs
		_add_building_blocks(node, w, r, res.get("bspans", PackedInt32Array()))
		var solid: PackedVector3Array = w[0].duplicate()
		solid.append_array(r[0])   # roofs too, so the car can't land in a house and get stuck
		for piece in _chunks(solid):
			cols.append([Layers.WORLD, Layers.STATIC_MASK, piece])
	# Blender houses on generic house footprints (scripts/house_kit.gd; tile_builder left their boxes out)
	_ph(key, "houses")
	var hk: Dictionary = res.get("houses", {})
	if not hk.is_empty() and not (hk.get("inst", []) as Array).is_empty():
		_pace()
		node.add_child(HouseKit.build(hk))
		_pace()
		for piece in _chunks(hk["col"]):
			cols.append([Layers.WORLD, Layers.STATIC_MASK, piece])
	# street furniture by rule (bins, pillar boxes, bus shelters, roundabout chevrons)
	_ph(key, "furniture")
	if key != "global":
		var sf := _street_furniture(res)
		if sf != null:
			node.add_child(sf)
		_pace()
	_ph(key, "trees")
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
		var tree_n := 0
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
			# all the trees of a block in one buffer (one rendering command; setting each transform and colour was
			# two commands a tree for the main thread to run): 12 floats of transform, rows first, then the colour
			var tb := PackedFloat32Array()
			tb.resize(ids.size() * 16)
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
				var at := Vector3(tr[i * 5], tr[i * 5 + 3] - 0.2, tr[i * 5 + 1]) - mid
				var q := ii * 16
				tb[q] = b.x.x; tb[q + 1] = b.y.x; tb[q + 2] = b.z.x; tb[q + 3] = at.x
				tb[q + 4] = b.x.y; tb[q + 5] = b.y.y; tb[q + 6] = b.z.y; tb[q + 7] = at.y
				tb[q + 8] = b.x.z; tb[q + 9] = b.y.z; tb[q + 10] = b.z.z; tb[q + 11] = at.z
				tb[q + 12] = 0.75 + rnd * 0.4; tb[q + 13] = 0.8 + fmod(rnd * 7.0, 1.0) * 0.35; tb[q + 14] = 0.7 + rnd * 0.25; tb[q + 15] = 1.0
			mm.buffer = tb
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = mid
			mmi.visibility_range_begin = lod[1]
			mmi.visibility_range_end = lod[2]
			if lod[1] > 0.0:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(mmi)
			tree_n += ids.size()
			if tree_n > 1500:
				tree_n = 0
				_pace()
	_ph(key, "detail parts")
	for part in [["detail",roof_mat],["conc", works_mat], ["earth", earth_mat], ["tube", tube_mat], ["glow", glow_mat]]:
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
		_pace()
	for piece in _chunks(res.col):
		cols.append([Layers.WORLD, Layers.STATIC_MASK, piece])
	# parked cars: no merged trimesh any more; car_entry gives each parked car its own box (enterable cars)
	# parked cars share a mesh cache with the other workers
	_pace()
	_ph(key, "parked")
	park_lock.lock()
	_add_parked(node, res.get("parked", PackedFloat32Array()), PackedVector3Array())
	park_lock.unlock()
	return {"node": node, "mats": tmats, "cols": cols}


## Landmark models and bridge dressing for a tile, made after the tile itself so that driving can start
## as soon as the roads and ground are in; they arrive a moment later, nearest tile first.
var model_jobs := 0
var model_queue: Array = []        # [tile key, landmarks] of the tiles whose models are still to be made
var _models_on := false            # a worker is making some

## One worker makes the models, a tile at a time, the nearest first. (A task for every tile left all but one of them
## waiting for build_lock, each holding a thread that could have been making a tile.)
func _next_models() -> void:
	while not _models_on and not model_queue.is_empty():
		var p := _focus()
		var best := 0
		var bd := INF
		for k in model_queue.size():
			var t: Dictionary = tiles.get(model_queue[k][0], {})
			var d := -1.0 if t.is_empty() else _rect_dist(t.i, t.j, p)
			if d < bd:
				bd = d
				best = k
		var m: Array = model_queue.pop_at(best)
		if not tiles.has(m[0]):
			model_jobs -= 1            # the tile has gone
			continue
		_models_on = true
		_worker(_models_job.bind(m[0], m[1]))


func _models_job(key: String, landmarks: Array) -> void:
	var node := Node3D.new()
	node.name = "Models"
	var mt := {}
	var t0 := Time.get_ticks_msec()
	# hand-made models share material and mesh caches, so only one worker makes them at a time
	build_lock.lock()
	var waited := Time.get_ticks_msec() - t0
	var m0 := Time.get_ticks_msec()
	_ph("m" + key, "bridges")
	for extra in LmBridges.build(key, LmBridges.prepare(key)):
		node.add_child(extra)
	mt["bridges"] = Time.get_ticks_msec() - m0
	var makers := LandmarkSets.factories(key)
	if key=="-2_0": makers.append(Landmarks.eastgate)
	if key=="2_0": makers.append(Landmarks.priestfield)
	for lm in landmarks:
		makers.append(Landmarks.make.bind(lm[0],lm[1],lm[2],lm[3] if lm.size()>3 else 0.0,lm[4] if lm.size()>4 else 0.0))
	for maker in makers:
		if _closing: break
		m0 = Time.get_ticks_msec()
		_ph("m" + key, str(maker))
		# a factory entry is normally a Callable; a ready-made node is accepted too
		var built = (maker as Callable).call() if maker is Callable else maker
		var bn: String = String(built.name) if built is Node else ("%d parts" % (built as Array).size() if built is Array else "?")
		mt[bn] = mt.get(bn, 0) + Time.get_ticks_msec() - m0
		if built is Array:
			for part in built:
				if part is Node: node.add_child(part)
		elif built is Node: node.add_child(built)
		# between two models: let the main thread take this one's uploads
		if pace_workers and playing and not waiting_spawn and not aerial:
			build_lock.unlock()
			_pace()
			build_lock.lock()
	build_lock.unlock()
	if _closing:
		node.free()
		return
	_ph("m" + key, "")
	_models_done.call_deferred(key, node, waited, Time.get_ticks_msec() - t0 - waited, mt)


func _models_done(key: String, node: Node3D, waited: int, took: int, mt: Dictionary) -> void:
	model_jobs -= 1
	_models_on = false
	_next_models()
	if not tiles.has(key) or not tiles[key].has("node") or not is_instance_valid(tiles[key].node):
		node.free()
		return
	_lap_t = Time.get_ticks_usec()
	_landmark_rings(node)
	(tiles[key].node as Node3D).add_child(node)
	_lap("attach models")
	if autotest and "--verbose" in OS.get_cmdline_user_args():
		var top: Array = mt.keys()
		top.sort_custom(func(x, y): return mt[x] > mt[y])
		var slow := {}
		for k in top.slice(0, 5):
			slow[k] = mt[k]
		print("STARTUP models for %s in at %d ms: waited %d ms, built in %d ms, slowest %s" % [key, Time.get_ticks_msec(), waited, took, slow])


## Distance rings for landmark models (the RTX 3050 budget): a merged mesh is measured by its size, so
## statues, signs and trim stop at 350 m and mid-sized pieces at 900 m; whole buildings stay in view.
## Pieces that already set their own range keep it.
## Material for the generated bridges, walls and cuttings (or embankments): a photo texture projected in
## world space and tinted by the vertex colours. Falls back to plain vertex colour if the texture is missing.
func _works_material(id: String, per_m: float, with_brick: bool) -> Material:
	var base := "res://assets/tex/%s/col.jpg" % id
	if not ResourceLoader.exists(base):
		return roof_mat
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/works.gdshader")
	m.set_shader_parameter("main_tex", load(base))
	m.set_shader_parameter("main_mean", Color(Landmarks.TEX_MEAN.get(id, "#888888")).srgb_to_linear())
	m.set_shader_parameter("main_scale", per_m)
	m.set_shader_parameter("use_brick", with_brick)
	if with_brick:
		# weathered concrete reads darker than the clean Gemini sample: full tint, and a mean set 20% high so the
		# tinted result lands below it (it rendered near-white in sun before)
		m.set_shader_parameter("tint_mix", 1.0)
		m.set_shader_parameter("main_mean", Color(Landmarks.TEX_MEAN.get(id, "#888888")).srgb_to_linear() * 1.25)
		m.set_shader_parameter("brick_tex", load("res://assets/tex/brick_bridge_gemini/col.jpg"))
		m.set_shader_parameter("brick_mean", Color(Landmarks.TEX_MEAN["brick_bridge_gemini"]).srgb_to_linear())
		m.set_shader_parameter("brick_scale", 0.45)
	else:
		m.set_shader_parameter("tint_mix", 0.9)
		m.set_shader_parameter("rough", 1.0)
	return m


func _landmark_rings(node: Node) -> void:
	for ch in node.find_children("*", "GeometryInstance3D", true, false):
		var gi := ch as GeometryInstance3D
		if gi.visibility_range_end > 0.0:
			continue
		var big := gi.get_aabb().size.length()
		if big < 8.0:
			gi.visibility_range_end = 350.0
			gi.visibility_range_end_margin = 30.0
			gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if big < 2.0 else gi.cast_shadow
		elif big < 30.0:
			gi.visibility_range_end = 900.0
			gi.visibility_range_end_margin = 60.0

## Wait until the landmark models of the loaded tiles are in (for screenshots and tests).
func _await_models(limit_ms := 60000) -> void:
	var t0 := Time.get_ticks_msec()
	while (model_jobs > 0 or jobs > 0 or attach_head < attach_queue.size()) and Time.get_ticks_msec() - t0 < limit_ms:
		_pump_collision()
		await get_tree().process_frame


## Main thread: attach the finished tile, then queue its collision pieces.
func _job_done(key: String, res: Dictionary) -> void:
	building -= 1
	_drop(key, false)
	var pre: Dictionary = res.get("pre", {})      # empty: the worker stopped, the tile was left behind
	var node: Node3D = pre.get("node")
	if not tiles.has(key):
		jobs -= 1
		if node != null: node.free()
		return
	# a result for somewhere the player has already left (a teleport, a fast run) is dropped
	var stale: Dictionary = tiles[key]
	if node == null or (not stale.has("keep") and not aerial and _rect_dist(stale.i, stale.j, _focus()) > unload_r):
		car_entry.forget_tile(key)
		pedestrians.remove_tile(key)
		tiles.erase(key)
		Terrain.forget(stale.i, stale.j)
		jobs -= 1
		if node != null: node.free()
		return
	_lap_t = Time.get_ticks_usec()
	var later := _split_heavy(node)
	add_child(node)
	for e in later:
		attach_queue.append([key, node, e[0], e[1]])
	_lap("attach tile")
	for lp in (res.lamps as PackedVector3Array):
		var ol := OmniLight3D.new()
		ol.position = lp
		ol.light_color = Color(1.0, 0.9, 0.75)
		ol.light_energy = 2.2
		ol.omni_range = 24.0
		ol.omni_attenuation = 1.2
		node.add_child(ol)
	var lamp_glow := daynight.glow_for(res.get("heads", []))
	if lamp_glow:
		node.add_child(lamp_glow)
	for s in res.get("signs", []):
		# the invented Lantern & Lever Hardware (scripts/shop.gd) has its own fascia on this building: no real name
		var sp: Vector3 = s[0]
		if Vector2(sp.x, sp.z).distance_to(Shop.FACE_MID) < 30.0:
			continue
		attach_queue.append([key, node, node, _shop_sign.bind(s)])      # made a few a frame (_pump_attach)
		if s[2] == "KFC" and (s[0] as Vector3).distance_to(Vector3(1014, 4.6, 583)) < 80.0:
			_place_robson(node, s)
	_lap("lights and signs")
	var t: Dictionary = tiles[key]
	t.node = node
	t.pending = (pre.cols as Array).size()
	t.res = res
	(pre.cols as Array).reverse()
	# the models can be made from now on: they need the ground as drawn, not its collision
	model_jobs += 1
	model_queue.append([key, res.get("landmarks", [])])
	_next_models()
	if t.pending > 0:
		col_queue[key] = pre.cols
	else:
		_tile_ready(key)


## The drawing nodes of a finished tile that are many and small (house kit blocks, street furniture, tree
## batches): taken off the tile before it is attached and put back a few at a time (_pump_attach), so a tile
## with thousands of them never builds all its render instances in one frame. Parked-car batches stay (car_entry
## reads them when the tile is ready). Returns [parent, child] pairs.
func _split_heavy(node: Node3D) -> Array:
	var out := []
	var kids := node.get_children()
	for ci in range(kids.size() - 1, -1, -1):
		var ch: Node = kids[ci]
		if ch.name == &"Houses" or ch.name == &"StreetFurniture":
			var gk := ch.get_children()
			for gi in range(gk.size() - 1, -1, -1):
				ch.remove_child(gk[gi])
				out.append([ch, gk[gi]])
		elif ch is MultiMeshInstance3D and not ch.has_meta("parked_xfs"):
			node.remove_child(ch)
			out.append([node, ch])
	out.reverse()
	return out


var attach_queue: Array = []       # [tile key, tile node, parent, child or a Callable that makes it] waiting to go on (_split_heavy, shop signs)
var attach_head := 0
const SIGNS_A_FRAME := 20          # while playing: a label's text is shaped after this slice's time is measured

func _pump_attach(budget: int) -> void:
	if attach_head >= attach_queue.size():
		return
	var t0 := Time.get_ticks_usec()
	_lap_t = t0
	var signs := SIGNS_A_FRAME if playing and not waiting_spawn else 1 << 30
	while attach_head < attach_queue.size() and signs > 0 and Time.get_ticks_usec() - t0 < budget:
		var a: Array = attach_queue[attach_head]
		attach_queue[attach_head] = null
		attach_head += 1
		var tile = a[1]
		var parent = a[2]
		var child = a[3]
		if is_instance_valid(tile) and (tile as Node).is_inside_tree() and is_instance_valid(parent) and tiles.has(a[0]) and tiles[a[0]].get("node") == tile:
			if child is Callable:
				child = (child as Callable).call()
				signs -= 1
			(parent as Node).add_child(child as Node)
		elif child is Node:
			(child as Node).free()      # the tile went (unloaded or dropped) before its turn
	_lap("attach slice")
	if attach_head >= attach_queue.size():
		attach_queue.clear()
		attach_head = 0


var _col_us := 2000                # what _pump_collision() may take of a frame while playing

func _col_waiting() -> int:
	var k := 0
	for a: Array in col_queue.values():
		k += a.size()
	return k


## The tile whose collision comes next: the nearest one, and tiles with none waiting are left out.
func _col_next() -> String:
	var best := ""
	var bd := INF
	var p := _focus()
	for key: String in col_queue.keys():
		if not tiles.has(key) or not tiles[key].has("node"):
			col_queue.erase(key)
			continue
		var d := -1.0 if tiles[key].has("keep") else _rect_dist(tiles[key].i, tiles[key].j, p)
		if d < bd:
			bd = d
			best = key
	return best


## A few collision pieces per frame, nearest tile first, inside a small time budget.
func _pump_collision() -> void:
	_pump_attach(60000 if waiting_spawn or not playing else 2000)
	if col_queue.is_empty():
		return
	var t0 := Time.get_ticks_usec()
	# 2 ms a frame while playing (a piece is about 1 ms), up to 4 while frames are in time (_process); 8 ms while the car is held at the edge of a tile that
	# is still loading ("Loading road"), which is a pause already; a whole frame's worth behind the loading screen
	var budget := 60000 if waiting_spawn or not playing else (8000 if streaming_hold else _col_us)
	var key := _col_next()
	while key != "" and Time.get_ticks_usec() - t0 < budget:
		var c: Array = (col_queue[key] as Array).pop_back()
		_lap_t = Time.get_ticks_usec()
		var body := StaticBody3D.new()
		body.collision_layer = c[0]
		body.collision_mask = c[1]
		var cs := CollisionShape3D.new()
		var sh := ConcavePolygonShape3D.new()
		sh.backface_collision = true
		sh.set_faces(c[2])
		cs.shape = sh
		body.add_child(cs)
		(tiles[key].node as Node3D).add_child(body)
		_lap("collision piece")
		tiles[key].pending -= 1
		if tiles[key].pending <= 0:
			col_queue.erase(key)
			_tile_ready(key)
			key = _col_next()


func _tile_ready(key: String) -> void:
	_lap_t = Time.get_ticks_usec()
	var t: Dictionary = tiles[key]
	var res: Dictionary = t.res
	t.erase("res")
	t.cuts = res.cuts
	t.mats = res.pre.mats
	for m in t.mats:
		_apply_cuts(m)
	t.below = res.below + PackedFloat32Array(LOW_LANES.get(key, []))
	t.tubes = res.get("tubes", PackedFloat32Array())
	t.segs = res.segs
	t.roads = res.roads
	t.grid = res.grid
	t.heads = res.get("heads", []) + LmRochC.lamp_heads(key)
	t.state = "ready"
	_lap("tile ready cuts")
	if key != "global":
		car_entry.register_parked_tile(key, t.node)
		_parked_check[key] = true
		_check_parked_boxes()
		_lap("parked car boxes")
		if res.has("walk"):
			pedestrians.add_tile(key, res.walk)
		else:
			pedestrians.add_tile(key, t)
		_lap("people tile")
		_reground(key)
		_lap("reground")
	t.ms = res.ms
	jobs -= 1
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
	if inventory: inventory.set_story_mode(false)    # free roam: the torch is always there to take out
	_story_mode_2_1(false)
	if car.has_meta("lockup_parts"):
		car.remove_meta("lockup_parts")       # free roam's parts cost nothing: they are never saved to a lock-up's list
	traffic.clear()
	_reset_world_people()
	var s: Array = SPOTS[i]
	spawn_point = Vector3((s[3] - meta.lon0) * meta.lonm, 0.0, -(s[2] - meta.lat0) * meta.latm)
	spawn_point.y = Terrain.ground(spawn_point.x, spawn_point.z)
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
	# first: closing these puts the mouse back to captured, and the menu wants it visible
	if inventory: inventory.close_ui()
	if shop: shop.close_menu()
	if missions: missions.abort(false)
	if voice: voice.stop()      # a line cut off by leaving for the menu does not play on over it
	if wanted: wanted.clear()
	_clear_police()
	if weapons: weapons.clear_marks()
	_clear_story_systems()
	_refresh_menu_saves()
	_release_stream_hold()
	if big_map.visible: toggle_big_map()
	orbit_held = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	playing = false
	car.freeze = true
	menu.visible = true
	hud.visible = false
	_menu_focus(menu)


## Hold the right mouse button and drag to look around the car; let go and the view eases back.
var orbit_yaw := 0.0
var orbit_pitch := 0.0
var orbit_held := false


func _input(e: InputEvent) -> void:
	if aerial:
		_aerial_event(e)
		get_viewport().set_input_as_handled()
		return
	if car_entry and car_entry.camera_on_foot():
		return   # on foot the mouse turns the player's camera (player.gd) and the right button is melee "block"
	if car_aim != null and car_aim.handle_input(e, orbit_held):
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
	if e.is_echo() or not e.is_pressed():
		return
	if rebinding != "":
		return
	if e.is_action_pressed("pause"):
		if pause_menu.visible:
			_resume()
		elif credits_panel != null and credits_panel.visible:
			_close_credits()
		elif settings_panel.visible:
			_close_settings()
		elif playing and not load_screen.is_visible_in_tree():      # paused, loading would stand still behind its screen
			_pause()
	elif not playing:
		return
	elif director != null and director.active:
		return
	elif missions != null and missions.handle_input(e):
		pass
	elif ghosts != null and ghosts.handle_input(e):
		pass
	elif e.is_action_pressed("save_game"):
		_save_game()
	elif e.is_action_pressed("aerial"):
		aerial_open(big_map.centre if big_map.visible else Vector2(car.global_position.x,car.global_position.z))
	elif e.is_action_pressed("map"):
		toggle_big_map()
	elif e.is_action_pressed("camera"):
		cam_mode = (cam_mode + 1) % 3
		_snap_camera()
	elif e.is_action_pressed("reset_car") and car_entry.driving():
		if car_entry.in_boat():
			car_entry.vehicle.unstick()      # off the mud and back on the water
		elif not waiting_spawn:
			snap_car_to_road(Vector2(car.global_position.x, car.global_position.z), 6)
	elif e.is_action_pressed("reset_car"):
		unstick.press(e)
	elif e.is_action_pressed("graphics"):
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
		if car_entry.camera_on_foot():
			player.capture_mouse(true)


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
	var arrow := "↑"
	var a: float = st[2]
	if a > 35.0: arrow = "↱"
	elif a > 12.0: arrow = "↗"
	elif a < -35.0: arrow = "↰"
	elif a < -12.0: arrow = "↖"
	nav_lbl.text = "%s  %s  %s\n%s · %.1f miles to go" % [arrow, _dist_text(d), st[1], dest_name, route_left / 1609.0]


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
	at.y = Terrain.ground(at.x, at.z) if Terrain.available() else pos.y - 3.4
	robson = Landmarks.robson()
	robson.transform = Transform3D(Basis.looking_at(-nrm, Vector3.UP), at)
	node.add_child(robson)


func _animate_robson() -> void:
	# its tile may be retiring: off the tree but not yet freed
	if robson == null or not is_instance_valid(robson) or not robson.is_inside_tree():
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

var _parked_check := {}           # tile keys whose parked-car boxes (car_entry) still need _fix_parked_boxes

## car_entry.register_parked_tile() places each parked car's box from MultiMesh.get_instance_transform(). With
## the dummy renderer (--headless: every test run) that returns an identity transform, so every box of a batch
## stood at the batch's middle, which is usually the middle of the street: the drive tests hit invisible cars
## (seed 1500: Bryant Street, Deanwood Drive, Elmstone Road, Gorse Avenue). It can also read back stale data
## while the render thread has not caught up. The real placements are kept on each batch ("parked_xfs") and
## the boxes and car_entry's records are set from those. Runs again for a tile car_entry registers later (its
## retry when park_lock is busy), until each registered body carries the "boxes_ok" mark.
func _check_parked_boxes() -> void:
	for key in _parked_check.keys():
		if car_entry.parked_tiles.has(key):
			var pt: Dictionary = car_entry.parked_tiles[key]
			if is_instance_valid(pt.body) and not (pt.body as Node).has_meta("boxes_ok"):
				_fix_parked_boxes(pt)
			_parked_check.erase(key)
		elif not car_entry._retry_tiles.has(key):
			_parked_check.erase(key)


func _fix_parked_boxes(pt: Dictionary) -> void:
	var body: StaticBody3D = pt.body
	for e in pt.cars:
		var mmi := e[0] as MultiMeshInstance3D
		if not is_instance_valid(mmi) or not mmi.has_meta("parked_xfs"):
			continue
		var xfs: Array = mmi.get_meta("parked_xfs")
		var idx: int = e[1]
		if idx >= xfs.size():
			continue
		var lx: Transform3D = mmi.transform * (xfs[idx] as Transform3D)
		e[2] = lx
		body.shape_owner_set_transform(e[5], lx * Transform3D(Basis(), Vector3(0, CarEntry._box_mid(e[3]), 0)))
	body.set_meta("boxes_ok", true)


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
		var xfs: Array[Transform3D] = []
		for n in list.size():
			var o: int = list[n]
			var ang := pk[o + 3]
			var fwd := Vector3(sin(ang), pk[o + 4], cos(ang)).normalized()
			var right := Vector3.UP.cross(fwd).normalized()
			var b := Basis(right, fwd.cross(right), fwd)
			var ixf := Transform3D(b, Vector3(pk[o], pk[o + 1], pk[o + 2]) - mid)
			mm.set_instance_transform(n, ixf)
			xfs.append(ixf)
			var r := pk[o + 5] / 0.4
			mm.set_instance_color(n, Color(PARK_PAINT[int(fmod(r * 91.0, 1.0) * PARK_PAINT.size()) % PARK_PAINT.size()]))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		# the placements kept on the CPU: a MultiMesh cannot always give them back (see _fix_parked_boxes)
		mmi.set_meta("parked_xfs", xfs)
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


var _memorial: Node3D = null       # the naval memorial, and where it was made
var _memorial_at := Vector3.ZERO

func _point_landmarks() -> void:
	if _points_done or nav == null or not nav.ready or not Terrain.available():
		return
	_points_done = true
	for p in nav.places:
		if p[0] == "Chatham Naval Memorial":
			var q: Vector2 = p[2]
			_memorial_at = Vector3(q.x, Terrain.ground(q.x, q.y), q.y)
			_memorial = Landmarks.naval_memorial(q, _memorial_at.y)
			add_child(_memorial)
			break


## What is made at start-up, before any tile, stands on the survey: move it to the ground as drawn once that is in.
func _reground(key: String) -> void:
	for m in [climb, garage, shop]:
		if m != null:
			m.tile_ready(key)
	if _memorial != null and key == "%d_%d" % [floori(_memorial_at.x / Terrain.TILE), floori(_memorial_at.z / Terrain.TILE)]:
		_memorial.position.y = Terrain.ground(_memorial_at.x, _memorial_at.z) - _memorial_at.y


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

## Frame tracer (2.0.1, --perftrace[=ms]): splits every frame into physics, process (nodes and deferred calls) and
## the renderer's own main-thread time (frame_pre_draw .. frame_post_draw: shader pipelines, instance and mesh
## uploads), and prints a "PERF" line for each frame over the threshold with the main-thread stages that ran in it.
## A frame that took a screenshot (_shot) is marked, since reading the picture back waits on the graphics card.
var perf_ms := 0.0                  # threshold; 0 = off
var perf_worst := 0.0
var perf_over := 0
var perf_frames := 0
var perf_hist := PackedInt32Array([0, 0, 0, 0, 0])   # frames over 25, 33, 50, 100, 250 ms
var _pf_phys0 := 0
var _pf_proc0 := 0
var _pf_draw0 := 0
var _pf_last := 0
var _pf_nphys := 0
var _pf_stage := {}
var _pf_pipe := 0
var _pf_shot := false
var _pf_pipe0 := -1                 # pipelines compiled before the first counted frame
var perf_pipe_frames := 0           # frames while playing in which a pipeline was compiled
var _pf_from := 0                   # frames before this ticks value are not counted (start-up)

func _perf_setup() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--perftrace":
			perf_ms = 33.0
		elif a.begins_with("--perftrace="):
			perf_ms = float(a.substr(12))
	if DisplayServer.get_name() == "headless":
		perf_ms = 0.0
	if perf_ms <= 0.0:
		return
	_pf_from = Time.get_ticks_usec()
	get_tree().physics_frame.connect(func() -> void:
		var tn := Time.get_ticks_usec()
		if _pf_nphys == 0: _pf_phys0 = tn
		else: _pf_mark("(engine)", true)
		_pf_mark_t = tn
		_pf_nphys += 1)
	get_tree().process_frame.connect(func() -> void:
		_pf_proc0 = Time.get_ticks_usec()
		if _pf_nphys > 0: _pf_mark("(engine)", true)
		_pf_mark_t = _pf_proc0)
	RenderingServer.frame_pre_draw.connect(func() -> void:
		_pf_draw0 = Time.get_ticks_usec()
		_pf_mark("(deferred, timers, frees)", false))
	RenderingServer.frame_post_draw.connect(_perf_frame)


## A marker placed after each of the game's own child nodes (tree order is processing order), so the tracer can say
## which system's _process or _physics_process a slow frame was spent in.
class PerfMark extends Node:
	var game: Node
	var label := ""
	func _process(_dt: float) -> void:
		game._pf_mark(label, false)
	func _physics_process(_dt: float) -> void:
		game._pf_mark(label, true)

var _pf_marks := false
var _pf_loading := true            # the last frame was behind a loading screen (its big budgets are not stalls)
var _pf_tail: Node = null
var _pf_sys := {}                   # "name" / "p:name" -> us this frame
var _pf_mark_t := 0

func _pf_mark(label: String, phys: bool) -> void:
	var now := Time.get_ticks_usec()
	var k := ("p:" + label) if phys else label
	_pf_sys[k] = int(_pf_sys.get(k, 0)) + now - _pf_mark_t
	_pf_mark_t = now


func _perf_place_marks() -> void:
	_pf_marks = true
	var kids := get_children()
	for i in range(kids.size() - 1, -1, -1):
		var ch: Node = kids[i]
		if ch is PerfMark or not (ch.is_processing() or ch.is_physics_processing() or ch.get_child_count() > 0):
			continue
		if ch is GeometryInstance3D or ch is Light3D or ch is WorldEnvironment or tiles.values().any(func(t): return t.get("node") == ch):
			continue
		var m := PerfMark.new()
		m.game = self
		m.label = String(ch.name)
		add_child(m)
		move_child(m, ch.get_index() + 1)


func _perf_pipelines() -> int:
	return int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_MESH) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION)
		+ Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_CANVAS))


func _perf_frame() -> void:
	var now := Time.get_ticks_usec()
	var total := (now - _pf_last) / 1000.0
	var pipes := _perf_pipelines()
	var loading := waiting_spawn or _pf_loading or not playing
	_pf_loading = false
	if _pf_last > 0 and _pf_from > 0 and now > _pf_from and not loading:
		perf_frames += 1
		if _pf_pipe0 < 0: _pf_pipe0 = _pf_pipe
		if pipes > _pf_pipe: perf_pipe_frames += 1
		perf_worst = maxf(perf_worst, total) if not _pf_shot else perf_worst
		var lim := [25.0, 33.0, 50.0, 100.0, 250.0]
		for k in lim.size():
			if total > lim[k] and not _pf_shot: perf_hist[k] += 1
		if total > perf_ms:
			perf_over += 1
			var st := {}
			for k in stage_us:
				var d: int = int(stage_us[k][0]) - int(_pf_stage.get(k, 0))
				if d > 1000: st[k] = snappedf(d / 1000.0, 0.1)
			var phys := (_pf_proc0 - _pf_phys0) / 1000.0 if _pf_nphys > 0 else 0.0
			var sy := {}
			for k in _pf_sys:
				if int(_pf_sys[k]) > 1500: sy[k] = snappedf(int(_pf_sys[k]) / 1000.0, 0.1)
			print("PERF %.0f ms%s: physics %.1f (%d steps) process %.1f draw %.1f other %.1f | pipelines %d | people %.1f traffic %.1f | jobs %d models %d coll %d attach %d | stages %s | systems %s" % [
				total, " (shot)" if _pf_shot else "", phys, _pf_nphys, (_pf_draw0 - _pf_proc0) / 1000.0, (now - _pf_draw0) / 1000.0,
				total - phys - (now - _pf_proc0) / 1000.0, pipes - _pf_pipe,
				pedestrians.last_us / 1000.0 if pedestrians else 0.0, traffic.last_us / 1000.0 if traffic else 0.0,
				jobs, model_jobs, _col_waiting(), attach_queue.size() - attach_head, st, sy])
	if playing and not waiting_spawn and not _pf_marks:
		_perf_place_marks()
	if _pf_marks:
		# children added since (boats, mission cars, test props) are counted together, before the timers and frees
		if _pf_tail == null:
			var tm := PerfMark.new()
			tm.game = self
			tm.label = "(late children)"
			add_child(tm)
			_pf_tail = tm
		if _pf_tail.get_index() != get_child_count() - 1:
			move_child(_pf_tail, -1)
	_pf_sys.clear()
	for k in stage_us: _pf_stage[k] = stage_us[k][0]
	_pf_pipe = pipes
	_pf_nphys = 0
	_pf_shot = false
	_pf_last = Time.get_ticks_usec()


## The tracer's summary: worst frame and how many frames went over 25 / 33 / 50 / 100 / 250 ms (screenshot frames
## left out), from the moment playing started.
func perf_summary(label: String) -> void:
	if perf_ms <= 0.0:
		return
	print("PERF summary %s: frames %d worst %.1f ms, over 25/33/50/100/250 ms: %s, pipelines compiled while playing %d (in %d frames)" % [label, perf_frames, perf_worst, perf_hist, _perf_pipelines() - maxi(_pf_pipe0, 0), perf_pipe_frames])

## Runs the rendering commands that worker threads have queued (meshes, textures, materials made by the tile and
## model jobs: in the default thread model the main thread executes them at its next rendering call), here, where
## they are timed as their own stage, instead of inside whichever system happens to touch the renderer next.
var _probe_rid := RID()
var _rs_epoch := 0                  # counts the main thread's frames (workers pace themselves by it)
var pace_workers := false          # --pace: see _pace()

## Worker thread, while the game is being played: wait for the main thread's next frame before making the next
## mesh or texture. The main thread has to run every rendering command a worker issues (uploads to the graphics
## card), and it runs all that are waiting at once, so a worker that makes a tile's ground, roads and building
## blocks as fast as it can hands the main thread 20 to 45 ms of uploads in one frame. One piece per frame per
## worker keeps that to a few ms. Behind a loading screen (and in the aerial view) nothing waits.
## Off unless the game is started with --pace: two benchmark runs each way on this laptop (23 Dec 2026) showed no
## fewer slow frames with it (12 to 17 frames over 25 ms on the Rochester route either way), and tiles arrive later.
func _pace() -> void:
	if not pace_workers or not playing or waiting_spawn or aerial:
		return
	var e := _rs_epoch
	var t0 := Time.get_ticks_usec()
	while _rs_epoch == e and Time.get_ticks_usec() - t0 < 50000:
		OS.delay_usec(1000)


## Last in the frame, after every other node: run the workers' waiting rendering commands here, as their own
## stage, before the engine does it inside its transform updates or the draw.
class FrameTail extends Node:
	var game: Node
	func _process(_dt: float) -> void:
		game._rs_flush("rs queue")

func _rs_flush(stage: String) -> void:
	if not _probe_rid.is_valid():
		_probe_rid = RenderingServer.instance_create()
	_lap_t = Time.get_ticks_usec()
	RenderingServer.instance_set_visible(_probe_rid, false)
	if perf_ms > 0.0 and Time.get_ticks_usec() - _lap_t > 8000:
		_phase_lock.lock()             # the workers write this table (_ph)
		var doing := str(_phase)
		_phase_lock.unlock()
		print("PERF rs queue %.1f ms, workers: %s" % [(Time.get_ticks_usec() - _lap_t) / 1000.0, doing])
	_lap(stage)

func _process(dt: float) -> void:
	if perf_ms > 0.0: _pf_mark("(deferred)", false)
	if waiting_spawn or not playing: _pf_loading = true      # this frame is behind a loading screen (tracer)
	_rs_epoch += 1
	_rs_flush("rs queue")
	if not retiring.is_empty(): _retire_tick()
	if dt < 0.018: _col_us = mini(4000, _col_us + 50)
	else: _col_us = clampi(int(dt * 120000.0), 2000, 4000) if dt < 0.04 else 2000      # an eighth of a longer frame, and no more in a slow one
	_pump_collision()
	if not _parked_check.is_empty(): _check_parked_boxes()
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
				int(Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), jobs, model_jobs, _col_waiting()])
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
		if not all_ready and warmup != null and not warmup.done and load_screen.is_visible_in_tree():
			warmup.tick(false)      # what does not need the tiles is done while the workers make them
		if all_ready and have and warmup != null and not warmup.done and load_screen.is_visible_in_tree():
			# the first loading screen stays up a little longer while every kind of surface is drawn once (warmup.gd).
			# Only behind the screen: a spawn without one (_visit, a test, the HUD hidden) never shows the warm-up's copies.
			warmup.tick()
		elif all_ready and have:
			if warmup != null: warmup.hold()
			waiting_spawn = false
			load_screen.visible = false
			if not snap_car_to_road(Vector2(spawn_point.x, spawn_point.z), 15, spawn_point.y):
				car.place(spawn_point + Vector3.UP * 0.6, Vector3.FORWARD)
			if not is_nan(_spawn_yaw) and not _spawn_on_foot:
				# Continue from a save: face the saved heading (saved on foot it is the player's: the car stays along the road)
				car.place(car.global_position, Vector3(sin(_spawn_yaw), 0.0, cos(_spawn_yaw)))
				cam_dir = car.fwd()
				_snap_camera()
			car.freeze = false
			car_entry.start_in_car()
			if _spawn_on_foot:
				var side := car.global_transform.basis.x * -2.2
				car_entry.start_on_foot(car.global_position + side, _spawn_yaw if not is_nan(_spawn_yaw) else 0.0)
			_spawn_yaw = NAN
			_spawn_on_foot = false
	if playing and not waiting_spawn and not aerial:
		_lap_t = Time.get_ticks_usec()
		if car_entry.driving():
			if not streaming_hold and not car_entry.in_boat(): _check_trouble(dt)
		else:
			var pp := player.global_position
			if pp.y < Terrain.height(pp.x, pp.z) - 25.0:
				var n := nearest_road(Vector2(pp.x, pp.z), 2, false)
				if not n.is_empty():
					player.place(Vector3(n.point.x, n.h + 0.3, n.point.y), player.yaw)
		_glow_tick(dt)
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
	_rs_flush("rs queue")      # what the workers queued while this frame's tiles were attached
	if director == null or not director.active:
		_update_camera(dt)
	_lap("f: camera")
	_aim_guns(dt)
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
	if perf_ms > 0.0: _pf_mark("main", false)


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


## May the roof gun be used now? At the wheel, with nothing open over the game, and never on a job.
func guns_allowed() -> bool:
	if not playing or waiting_spawn or aerial or big_map.visible or not car_entry.driving() or car_entry.in_boat():
		return false
	if director != null and director.active:
		return false
	if missions != null and not (missions.active as Dictionary).is_empty():
		return false
	if inventory != null and inventory.is_open():
		return false
	for k in ["garage", "shop", "phone", "tuning"]:
		var m = get(k)
		if m != null and m.is_open:
			return false
	return true


## Aim the roof gun with this frame's camera; the pointer at the edge of the screen turns the view.
func _aim_guns(dt: float) -> void:
	if car_aim == null or not (car_aim.active or car_weapons.is_armed()):
		return
	var was: bool = car_aim.active
	car_aim.tick(dt, cam, car_weapons, guns_allowed())
	if was and not car_aim.active and playing and car_entry.state == car_entry.FOOT:
		player.capture_mouse(true)      # put on foot in the same frame (a scene): the gun has just let go of his mouse
	gun_hud.refresh(dt, cam, car_aim, car_weapons)
	if car_aim.active and not orbit_held:
		orbit_yaw = wrapf(orbit_yaw + car_aim.look_yaw, -PI, PI)
		# outside, looking up means bringing the camera down
		orbit_pitch = clampf(orbit_pitch + car_aim.look_pitch * (1.0 if cam_mode == 1 else -1.0), -0.25, 1.3)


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
	if car_entry and car_entry.camera_on_foot():
		cam.global_transform = player.camera_transform()
		_shoulder_view(dt, weapons != null and weapons.player_weapon != "" and car_entry.state == car_entry.FOOT)
		cam.fov = 70.0
		return
	var veh := map_vehicle()          # the car, or the boat being driven
	var cp := veh.global_position
	var f: Vector3 = veh.fwd()
	f.y = 0.0
	if f.length() < 0.1:
		f = cam_dir
	f = f.normalized()
	cam_dir = cam_dir.lerp(f, 1.0 - exp(-dt * 5.0)).normalized()
	var spd := _vehicle_velocity().length()
	if not orbit_held and not (car_aim != null and car_aim.holding):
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
			var over := 0.9 if car_aim != null and car_aim.active else 0.0      # see over the roof gun, not through it
			target = cp - odir * d0 * cos(orbit_pitch * 0.8) + Vector3.UP * (2.1 + over + spd * 0.005 + sin(orbit_pitch * 0.8) * d0)
			look = cp + odir * (3.0 if not orbiting else 3.0 * (1.0 - minf(absf(orbit_yaw), 1.0))) + Vector3.UP * 1.0
		1:
			target = veh.to_global(veh.eye_local()) if veh != car else car.to_global(Vector3(-0.35 * Car.FRONT, 1.52, 0.75 * Car.FRONT))
			var lf: Vector3 = (veh.fwd() as Vector3).rotated(Vector3.UP, orbit_yaw)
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
			var gy := maxf(Terrain.ground(cam.global_position.x, cam.global_position.z), water_level) + 0.5
			if cam.global_position.y < gy:
				cam.global_position.y = gy
	cam.look_at(look, Vector3.UP)
	# nitrous: the view eases wider while the gas flows, and back a little slower
	var gas := veh == car and car.nos_active
	_nos_fov = lerpf(_nos_fov, NOS_FOV if gas else 0.0, 1.0 - exp(-dt * (5.0 if gas else 2.5)))
	cam.fov = 68.0 + minf(spd, 50.0) * 0.22 + _nos_fov


const NOS_FOV := 11.0
const SHOULDER := 0.55        # m to the right with a gun out on foot


## With a gun out on foot the camera stands a little to the right, so what the crosshair is on is not behind his own
## head. Not through a wall: only as far as there is room (at once), and it eases out again.
var _shoulder := 0.0

func _shoulder_view(dt: float, armed: bool) -> void:
	if not armed:
		_shoulder = move_toward(_shoulder, 0.0, dt * 2.0)
		if _shoulder <= 0.0:
			return
	var from := cam.global_position
	var side := cam.global_transform.basis.x
	var q := PhysicsRayQueryParameters3D.create(from, from + side * (SHOULDER + 0.25), Layers.SHOT_MASK, [player.get_rid()])
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var room := SHOULDER if h.is_empty() else maxf(0.0, from.distance_to(h.position) - 0.25)
	if armed:
		_shoulder = move_toward(_shoulder, SHOULDER, dt * 2.0)
	_shoulder = minf(_shoulder, room)
	cam.global_position = from + side * _shoulder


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
	vb.add_theme_constant_override("separation", 10)      # the Story page has to fit a 720 line window
	panel.add_child(vb)
	vb.add_child(_label("Medway Drive", 48, paint))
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
	# Free Roam (the start points above) or Story ("Countless Stones", docs/STORY_MODE.md)
	var story := VBoxContainer.new()
	story.add_theme_constant_override("separation", 8)
	story.visible = false
	vb.add_child(story)
	story.add_child(_label("Countless Stones", 30, paint))
	var blurb := _label("Sam Ash is back in Strood after five years away, owing money to the wrong people. Fifteen missions across the Medway towns, from the Cooling marshes to Blue Bell Hill. Pick a slot to continue it, or start it again from the beginning.", 16, Color(0.85, 0.86, 0.88))
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(760, 0)
	story.add_child(blurb)
	_story_btns.clear()
	for slot in range(1, Settings.SLOTS + 1):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		story.add_child(row)
		var sb := Button.new()
		sb.text = Settings.slot_summary(slot)
		sb.custom_minimum_size = Vector2(600, 40)
		sb.add_theme_font_size_override("font_size", 16)
		sb.pressed.connect(func() -> void: _start_story(slot, false))
		row.add_child(sb)
		_story_btns.append(sb)
		var nb := Button.new()
		nb.text = "New story"
		nb.custom_minimum_size = Vector2(150, 40)
		nb.add_theme_font_size_override("font_size", 16)
		nb.pressed.connect(func() -> void: _start_story(slot, true))
		row.add_child(nb)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 10)
	vb.add_child(modes)
	vb.move_child(modes, grid.get_index())
	var mode_btns: Array[Button] = []
	for m in ["Free Roam", "Story"]:
		var mb := Button.new()
		mb.text = m
		mb.toggle_mode = true
		mb.custom_minimum_size = Vector2(150, 40)
		mb.add_theme_font_size_override("font_size", 18)
		mb.add_theme_stylebox_override("normal", _box(Color(0.2, 0.22, 0.25), Color.BLACK, 2, 8))
		mb.add_theme_stylebox_override("pressed", _box(paint, Color.BLACK, 2, 8))
		mb.add_theme_stylebox_override("hover", _box(Color(0.3, 0.32, 0.35), Color.BLACK, 2, 8))
		mb.add_theme_color_override("font_pressed_color", Color.BLACK)
		modes.add_child(mb)
		mode_btns.append(mb)
	var set_mode := func(story_on: bool) -> void:
		mode_btns[0].button_pressed = not story_on
		mode_btns[1].button_pressed = story_on
		grid.visible = not story_on
		story.visible = story_on
	# Continue the saved game (scripts/savegame.gd)
	continue_btn = Button.new()
	continue_btn.custom_minimum_size = Vector2(300, 40)
	continue_btn.add_theme_font_size_override("font_size", 16)
	continue_btn.pressed.connect(_continue_game)
	modes.add_child(continue_btn)
	_refresh_menu_saves()
	mode_btns[0].pressed.connect(func() -> void: set_mode.call(false))
	mode_btns[1].pressed.connect(func() -> void: set_mode.call(true))
	set_mode.call(false)
	# car choice, remembered between games
	var cars := HBoxContainer.new()
	cars.add_theme_constant_override("separation", 12)
	vb.add_child(cars)
	cars.add_child(_label("Your car:", 18, Color(0.9, 0.9, 0.9)))
	var pick := OptionButton.new()
	pick.add_theme_font_size_override("font_size", 17)
	var keys := []
	for k in CarModel.STYLES:
		if k != "hatch" and not CarModel.STYLES[k].get("unlisted", false):      # unlisted: the patrol car
			keys.append(k)
			pick.add_item(CarModel.STYLES[k].name)
	cars.add_child(pick)
	cars.add_child(_label("Colour:", 18, Color(0.9, 0.9, 0.9)))
	var cpick := OptionButton.new()
	cpick.add_theme_font_size_override("font_size", 17)
	for c in PAINTS:
		cpick.add_item(c[0])
	cars.add_child(cpick)
	var saved_style: String = Settings.get_value("car", "style")
	var saved_paint: int = Settings.get_value("car", "paint")
	pick.select(maxi(0, keys.find(saved_style)))
	cpick.select(clampi(saved_paint, 0, PAINTS.size() - 1))
	var apply := func() -> void:
		var k: String = keys[pick.selected]
		var pc: Array = PAINTS[cpick.selected]
		var keep = car.mods          # set_style() makes the car standard; free roam's parts go over to the new one
		car.set_style(k, Color(-1, 0, 0) if pc[1] == "" else Color.html(pc[1]).srgb_to_linear())
		if keep != null:
			car.set_mods(keep)
		Settings.set_value("car", "style", k)
		Settings.set_value("car", "paint", cpick.selected)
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
	# sound and subtitles, saved in the versioned settings file
	var opts := HBoxContainer.new()
	opts.add_theme_constant_override("separation", 12)
	vb.add_child(opts)
	opts.add_child(_label("Volume:", 18, Color(0.9, 0.9, 0.9)))
	var vol := HSlider.new()
	vol.min_value = 0.0
	vol.max_value = 1.0
	vol.step = 0.05
	vol.custom_minimum_size = Vector2(200, 24)
	vol.value = float(Settings.get_value("sound", "Master"))
	vol.value_changed.connect(func(v: float) -> void: Settings.set_volume("Master", v))
	opts.add_child(vol)
	var subs := CheckBox.new()
	subs.text = "Subtitles"
	subs.add_theme_font_size_override("font_size", 17)
	subs.button_pressed = bool(Settings.get_value("story", "subtitles"))
	subs.toggled.connect(func(on: bool) -> void: Settings.set_value("story", "subtitles", on))
	opts.add_child(subs)
	var more := Button.new()
	more.text = "All settings"
	more.add_theme_font_size_override("font_size", 17)
	more.pressed.connect(func() -> void: _open_settings())
	opts.add_child(more)
	var cred := Button.new()
	cred.text = "Credits"
	cred.add_theme_font_size_override("font_size", 17)
	cred.pressed.connect(func() -> void: _open_credits())
	opts.add_child(cred)
	var leave := Button.new()
	leave.text = "Exit game"
	leave.add_theme_font_size_override("font_size", 17)
	leave.pressed.connect(_exit_game)
	opts.add_child(leave)
	vb.add_child(_label("W / Up  accelerate     S / Down  brake, tap again to reverse     A D / Left Right  steer     Space  handbrake\nC  camera     R  back onto the road or path     F  graphics preset     Esc  menu     Gamepad: triggers and left stick\nE  get out / in     On foot: WASD walk, Shift run, Space jump, mouse punch / block     J  start a job     P  phone     Backspace  give up a job     F5  save\nI  inventory     L  torch (on foot)     H  horn     N  radio station     U  tuning (free roam)     Shift  nitrous     Left mouse  roof gun", 15, Color(0.8, 0.82, 0.85)))
	var credit := _label("Map data © OpenStreetMap contributors, ODbL. Contains Environment Agency information © Environment Agency and/or database right, and OS data © Crown copyright and database right 2026 (Open Government Licence).", 13, Color(0.6, 0.63, 0.66))
	credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART      # one long line made the whole panel wider than a 1280 window
	credit.custom_minimum_size = Vector2(760, 0)
	vb.add_child(credit)
	var ver_lbl := _label("Version " + str(ProjectSettings.get_setting("application/config/version", "")), 13, Color(0.6, 0.63, 0.66))
	vb.add_child(ver_lbl)
	if not autotest:
		var upd: Node = load("res://scripts/updater.gd").new()
		upd.status.connect(func(t: String) -> void: ver_lbl.text = t)
		add_child(upd)
	_build_overlays(layer)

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
	# boost gauge and nitrous bar (2.1): left of the speed, shown only on a car with a turbo or a bottle
	boost_hud = BoostHud.new()
	boost_hud.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	boost_hud.offset_left = -560; boost_hud.offset_top = -168; boost_hud.offset_right = -320; boost_hud.offset_bottom = -18
	hud.add_child(boost_hud)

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
	# the clock (day and night, 1.5.0)
	var clock_box := PanelContainer.new()
	clock_box.add_theme_stylebox_override("panel", _box(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 0, 8))
	clock_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	clock_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	clock_box.offset_top = 18
	hud.add_child(clock_box)
	clock_lbl = _label("13:00", 20, paint)
	clock_box.add_child(clock_lbl)

	minimap = Control.new()
	minimap.set_script(load("res://scripts/minimap.gd"))
	minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	minimap.offset_left = -270; minimap.offset_top = 18; minimap.offset_right = -20; minimap.offset_bottom = 268
	minimap.set("game", self)
	hud.add_child(minimap)

	msg_lbl = _label("", 30)
	msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	load_lbl = _label("Building the streets…", 24, Color(0.92, 0.92, 0.9))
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
	var on_foot: bool = car_entry.camera_on_foot()
	speed_lbl.text = str(roundi((player.velocity if on_foot else _vehicle_velocity()).length() * 2.237))
	# the boost gauge is the car's: not over the speed of a walker or a boat
	var gauge_car: Node = null if on_foot or car_entry.in_boat() else car
	if boost_hud.car != gauge_car:
		boost_hud.car = gauge_car
		if gauge_car == null: boost_hud.visible = false      # it shows itself again once it has a car
	var p: Vector3 = car_entry.focus_position()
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
	clock_lbl.text = daynight.clock()
	place_lbl.text = best if bd < 1200.0 else "%.1f miles from %s" % [bd / 1609.0, best]
	var loading := 0
	for t in tiles.values():
		if t.state == "loading":
			loading += 1
	_auto_quality()
	fps_lbl.text = "%d fps%s" % [Engine.get_frames_per_second(), ("  ·  building %d tiles" % loading) if loading > 0 else ""]
	minimap.queue_redraw()
	if _mm_overlay:
		_mm_overlay.queue_redraw()


# ---------- automatic test: drives a short route and saves screenshots ----------

var _shot_tasks: Array = []

## Wait for the screenshots still being written (before the next one, and before the game closes).
func _shot_wait() -> void:
	for id in _shot_tasks:
		# keep running the workers' rendering commands meanwhile: tile workers wait for the main thread to do so, and if it
		# just waited for a picture queued behind them, both waited for ever (--onfoot in a window, 24 Dec 2026)
		while not WorkerThreadPool.is_task_completed(id):
			_rs_flush("rs queue")
			OS.delay_usec(500)
		WorkerThreadPool.wait_for_task_completion(id)
	_shot_tasks.clear()


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	_pf_shot = true
	var dir := ProjectSettings.globalize_path("res://shots")
	DirAccess.make_dir_recursive_absolute(dir)
	# the picture is read back here; packing it into a PNG (0.3 to 0.4 s at 1600 x 900) is done on a worker, so a
	# test's screenshot no longer shows up as a stalled frame in the test's own frame times
	var img := get_viewport().get_texture().get_image()
	var path := dir + "/" + name + ".png"
	_shot_wait()
	_shot_tasks.append(WorkerThreadPool.add_task(func() -> void: img.save_png(path)))


func _run_autotest() -> void:
	# the drive suites bump into traffic: no wanted level or police during them (wanted.gd step 5)
	wanted.enabled = false
	_police_on(false)
	_clear_police()
	await get_tree().create_timer(0.5).timeout
	_street_events_off()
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
	# --onfoot: step out of the car after the spawn, walk a few metres, take pictures of the player, then quit
	if "--onfoot" in OS.get_cmdline_user_args():
		await _onfoot_test()
		set_process(false)
		while jobs>0 or model_jobs>0:
			_pump_collision()
			await get_tree().process_frame
		get_tree().quit()
		return
	# --menushot: pictures of the start menu in Free Roam and Story, then quit
	if "--menushot" in OS.get_cmdline_user_args():
		await _menu_shots()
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
	# --hooks: the mission hooks (spawn_mission_vehicle, player_car_destroyed) on a real street
	if "--hooks" in OS.get_cmdline_user_args():
		await _spawn_at(Vector2(4435.9, 4140.5))
		var p0 := car.global_position
		var v1 := spawn_mission_vehicle("test_van", "van", Vector3(p0.x + 8.0, Terrain.ground(p0.x + 8.0, p0.z), p0.z), 0.5)
		# a later frame, as a mission retry would be: v1's box is in the physics world by then
		await get_tree().physics_frame
		await get_tree().physics_frame
		var v2 := spawn_mission_vehicle("test_van", "van", Vector3(p0.x + 9.0, Terrain.ground(p0.x + 9.0, p0.z), p0.z), 0.5)
		await get_tree().process_frame
		var found: Dictionary = car_entry.find_car(v2.global_position + v2.global_transform.basis.x * 2.0) if v2 else {}
		# v2 overlaps where v1 stood: it must stand on the street, not on v1's roof (v1 is freed only at frame end)
		var lift2: float = v2.global_position.y - Terrain.ground(v2.global_position.x, v2.global_position.z) if v2 else INF
		var ok_spawn: bool = v2 != null and not is_instance_valid(v1) and found.get("node") == v2 and absf(lift2) < 1.0
		print("TEST hooks spawn_mission_vehicle %s at %s, %.2f m above the ground (found %s)" % ["PASS" if ok_spawn else "FAIL", v2.global_position if v2 else Vector3.ZERO, lift2, found.get("kind", "nothing")])
		var ok_bad := spawn_mission_vehicle("x", "bus", p0, 0.0) == null
		car.wrecked = true
		var ok_d := player_car_destroyed()
		car.place(car.global_position, car.fwd())
		ok_d = ok_d and not player_car_destroyed()
		print("TEST hooks bad style %s, player_car_destroyed %s" % ["PASS" if ok_bad else "FAIL", "PASS" if ok_d else "FAIL"])
		return
	for arg in OS.get_cmdline_user_args():
		# --drive=ax,az,bx,bz drives one test from a to b (the coordinates a "TEST route" line prints)
		if arg.begins_with("--drive="):
			var v := arg.substr(8).split_floats(",")
			if v.size() >= 4:
				var a2 := Vector2(v[0], v[1])
				var b2 := Vector2(v[2], v[3])
				var ok1 := await _drive_test("single", a2, b2, a2.distance_to(b2) / 4.0 + 60.0)
				print("TEST drive-through summary: %d of 1 passed" % (1 if ok1 else 0))
			return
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
			# a street that loops back to where it starts (a close like Holmoaks) gives no route from end to end
			if a2.distance_to(nav.nodes[nav.e_b[e]]) < 40.0:
				continue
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
	_reset_world_people()
	spawn_point = Vector3(p.x, Terrain.ground(p.x, p.y), p.y)
	car.freeze = true
	car.global_position = spawn_point + Vector3.UP * 0.6
	waiting_spawn = true
	load_screen.visible = true
	_update_tiles()
	var t0 := Time.get_ticks_msec()
	var shot_done := not ("--loadshot" in OS.get_cmdline_user_args())
	# a test waits longer: the tiles round a town can take over a minute to build while the CPU is full
	var limit_ms := 180000 if autotest else 60000
	while waiting_spawn and Time.get_ticks_msec() - t0 < limit_ms:
		await get_tree().process_frame
		if not shot_done and Time.get_ticks_msec() - t0 > 2500:
			shot_done = true
			await _shot("loading_screen")


## Drives from a to b along the sat nav route with a simple autopilot; fails if the car stalls, flips or falls.
func _drive_test(label: String, a: Vector2, b: Vector2, max_t: float) -> bool:
	await _spawn_at(a)
	if waiting_spawn:
		# the car is still frozen: say so, not "stalled"
		print("TEST drive %s: FAIL tiles not loaded in time" % label)
		return false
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
					var rb2 = instance_from_id(rest.collider_id)
					if rb2 is CollisionObject3D and (rb2 as Node).name == "ParkedCars":
						var own: int = (rb2 as CollisionObject3D).shape_find_owner(rest.shape)
						for tk in car_entry.parked_tiles:
							for ce in car_entry.parked_tiles[tk].cars:
								if ce[5] == own and car_entry.parked_tiles[tk].body == rb2:
									var cx: Transform3D = (rb2 as Node3D).get_parent().global_transform * (ce[2] as Transform3D)
									var nr2 := nearest_road(Vector2(cx.origin.x, cx.origin.z), 1, false, cx.origin.y)
									var mmx := ce[0] as MultiMeshInstance3D
									print("DBG parked %s idx %d style %s at %s nose %s; road %s; mmi %s count %d at %s inst %s" % [tk, ce[1], ce[3], cx.origin, cx.basis.z, nr2, mmx.get_path(), mmx.multimesh.instance_count, mmx.position, mmx.multimesh.get_instance_transform(ce[1])])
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
		# once per route, after the stage list (it was inside that loop: repeated per stage, and missing with no stages)
		if bench_frames.size()>0:
			perf_summary(label)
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
			car.place(Vector3(c.x, Terrain.ground(c.x, c.y) + 1.6, c.y - 12.0), Vector3(0.9086, 0, 0.4175))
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


## --onfoot (with --autotest): calls car_entry.start_on_foot() beside the spawned car, walks forward for 2 s
## and saves shots/onfoot_*.png from the game's own camera. Prints TEST onfoot PASS when the player is on foot,
## standing on the ground and has moved.
func _onfoot_test() -> void:
	await get_tree().create_timer(1.0).timeout
	var side := car.global_transform.basis.x * -2.2
	var yaw := atan2(car.fwd().x, car.fwd().z)
	car_entry.start_on_foot(car.global_position + side, yaw)
	await get_tree().create_timer(1.5).timeout
	await _shot("onfoot_1_out")
	var p0 := player.global_position
	player.auto_move = Vector3(sin(yaw), 0.0, cos(yaw))
	await get_tree().create_timer(2.0).timeout
	await _shot("onfoot_2_walking")
	player.auto_move = Vector3.ZERO
	await get_tree().create_timer(1.0).timeout
	await _shot("onfoot_3_stopped")
	var p1 := player.global_position
	var ground := Terrain.ground(p1.x, p1.z)
	var moved := Vector2(p1.x - p0.x, p1.z - p0.z).length()
	var ok: bool = car_entry.camera_on_foot() and moved > 1.0 and p1.y > ground - 1.0 and p1.y < ground + 4.0
	print("TEST onfoot %s on_foot=%s moved=%.2f m height above terrain=%.2f m" % ["PASS" if ok else "FAIL", car_entry.camera_on_foot(), moved, p1.y - ground])


## --shotlist=file.json: screenshots from a list of [name, x, z, dx, dy, dz] (camera offset from the target),
## each with an optional 7th element, a Dictionary that sets the scene up first (story systems, 2.0.0):
##   "inside": interior id        on foot at its first door, go in, shoot with the game's own camera
##   "on_foot": true              stand the player at (x, z) (game camera unless "fixed": true)
##   "boat": style                a boat on the nearest water ("yaw" deg); the camera looks at it
##   "guards": n                  n torch-carrying guards walking short beats round (x, z) (stealth, no response)
##   "ghost": kind                lady | soldier | boy | hitchhiker standing at (x, z) ("gy": height above ground)
##   "fight": true                Lantern Boys and the Brook End Lot spawned either side of (x, z), fists only
##   "damage": 0..100             the player's car damaged that much and shown (car kept in the picture)
##   "police": level              wanted level set and police sent at the player's car (car kept in the picture)
##   "garage_menu": true          the lock-up menu open
##   "torch": true                the torch in the player's hand and lit (use with "on_foot")
##   "inventory": true            the inventory screen open
##   "shop_menu": true            the hardware shop's counter open ("story": true for story prices, "money": n)
##   "settings": tab title        the settings screen open on that tab ("Sound", "Controls", ...)
##   "wait": s                    seconds to let things move before the picture (default 1)
##   "ty": m                      camera target height above the ground (default 4)
func _shot_list(path: String) -> void:
	var list = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not list is Array:
		print("TEST shot list unreadable: ", path)
		return
	for s in list:
		var q := Vector2(float(s[1]), float(s[2]))
		var opt: Dictionary = s[6] if s.size() > 6 and s[6] is Dictionary else {}
		await _spawn_at(q)
		await _await_models()
		await get_tree().create_timer(1.0).timeout
		var gy := Terrain.ground(q.x, q.y)
		var target := Vector3(q.x, gy + float(opt.get("ty", 4.0)), q.y)
		var game_cam := false
		var extra: Array = []          # nodes made for this picture, freed after it
		if opt.has("inside") and interiors != null:
			var iid := str(opt.inside)
			var pr: Dictionary = (Interiors.DEFS[iid].portals as Dictionary)
			var door: Vector2 = pr[pr.keys()[0]].out
			car_entry.start_on_foot(Vector3(door.x, Terrain.ground(door.x, door.y), door.y), 0.0)
			var t0 := Time.get_ticks_msec()
			while not interiors.is_built(iid) and Time.get_ticks_msec() - t0 < 20000:
				await get_tree().process_frame
			var went: bool = interiors.enter(iid)
			print("TEST shot %s inside %s: entered %s" % [s[0], iid, went])
			game_cam = true
		elif bool(opt.get("on_foot", false)):
			car_entry.start_on_foot(Vector3(q.x, gy, q.y), deg_to_rad(float(opt.get("yaw", 0.0))))
			game_cam = not bool(opt.get("fixed", false))
		if opt.has("boat"):
			var wp: Vector3 = Boat.nearest_water(Vector3(q.x, 0.0, q.y), 200.0, 1.0)
			var b := spawn_boat(str(opt.boat), wp, deg_to_rad(float(opt.get("yaw", 0.0))))
			if b != null:
				extra.append(b)
				target = b.global_position + Vector3.UP * 1.0
		if opt.has("guards") and stealth != null:
			var gs: Array = []
			for k in int(opt.guards):
				var a := TAU * float(k) / maxf(float(opt.guards), 1.0)
				var c := Vector3(q.x + cos(a) * 6.0, gy, q.y + sin(a) * 6.0)
				gs.append({"route": [[c.x, c.y, c.z], [c.x + sin(a) * 8.0, c.y, c.z - cos(a) * 8.0]], "mode": "pingpong", "torch": true})
			stealth.begin({"guards": gs, "response": "none"})
		if opt.has("ghost") and ghosts != null:
			ghosts.spawn("shot_ghost", str(opt.ghost), Vector3(q.x, gy + float(opt.get("gy", 0.0)), q.y), deg_to_rad(float(opt.get("yaw", 0.0))))
		if bool(opt.get("fight", false)) and crews != null:
			crews.fists_only = true
			var fo: Array = opt.get("fight_offset", [2.5, 7.5])     # the two crews either side of (x, z)
			crews.spawn_crew("lantern_boys", 4, Vector3(q.x + float(fo[0]), gy, q.y + float(fo[1])), "melee")
			crews.spawn_crew("brook_end", 4, Vector3(q.x - float(fo[0]), gy, q.y - float(fo[1])), "melee")
		if opt.has("damage"):
			car.damage = float(opt.damage)
			if damage_fx != null: damage_fx.refresh(true)
			target = car.global_position + Vector3.UP * 0.8
		if opt.has("police") and wanted != null and police != null:
			# a police chase: the wanted level set, units sent at the player's car (kept in the picture)
			wanted.enabled = true
			_police_on(true)
			wanted.set_level(int(opt.police))
			target = car.global_position + Vector3.UP * 0.8
		if bool(opt.get("garage_menu", false)) and garage != null:
			garage.open_menu()
		if bool(opt.get("torch", false)) and inventory != null:
			print("TEST shot %s torch: %s" % [s[0], inventory.equip("torch") if inventory.equipped() == "" else inventory.set_lit(true)])
		if bool(opt.get("inventory", false)) and inventory != null:
			inventory.open_ui()
		if bool(opt.get("shop_menu", false)) and shop != null:
			if bool(opt.get("story", false)) and inventory != null:
				inventory.set_story_mode(true)       # prices and Buy buttons, as in story mode
			if opt.has("money") and missions != null:
				missions._set_money(int(opt.money))
			shop.open_menu()
		if opt.has("settings"):
			_open_settings()
			for t in settings_panel.find_children("", "TabContainer", true, false):
				for k in (t as TabContainer).get_tab_count():
					if (t as TabContainer).get_tab_title(k) == str(opt.settings):
						(t as TabContainer).current_tab = k
		await get_tree().create_timer(float(opt.get("wait", 1.0))).timeout
		hud.hide()
		if not game_cam:
			set_process(false)
			car.visible = opt.has("damage") or opt.has("police")
			# the seated driver (car_entry.SHOW_DRIVER) goes with the hidden car, not left sitting in the road
			if player != null and car_entry.driving():
				player.visible = car.visible
			if opt.has("police"):
				target = car.global_position + Vector3.UP * 0.8
			cam.global_position = target + Vector3(float(s[3]), float(s[4]), float(s[5]))
			cam.look_at(target)
		await get_tree().create_timer(0.4).timeout
		await _shot("lm_" + String(s[0]))
		hud.show()
		car.visible = true
		if player != null:
			player.visible = true
		set_process(true)
		# put everything back for the next picture
		if opt.has("damage"):
			car.damage = 0.0
			if damage_fx != null: damage_fx.refresh(true)
		if opt.has("police") and wanted != null and police != null:
			print("TEST shot %s police units %d, wanted %s" % [s[0], police.units.size(), str(wanted.get("level"))])
			wanted.clear()
			_clear_police()
			wanted.enabled = false
			_police_on(false)
			_street_events_off()
		if opt.has("inside") and interiors != null and interiors.is_inside() != "":
			interiors.exit()
		if opt.has("settings"):
			_close_settings()
		if inventory: inventory.close_ui()
		if shop: shop.close_menu()
		if bool(opt.get("story", false)) and inventory != null:
			inventory.set_story_mode(false)
		_clear_story_systems()
		if crews != null: crews.fists_only = false
		for n in extra:
			if is_instance_valid(n): n.queue_free()
		if not car_entry.driving():
			car_entry.start_in_car()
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
		if player != null: player.visible = false     # the seated driver goes with the car
		cam.global_position = target + s[2]
		cam.look_at(target)
		await get_tree().create_timer(0.4).timeout
		await _shot(s[0])
		car.visible = true
		if player != null: player.visible = true
		set_process(true)
	print("TEST landmark tour finished")


func _visit(label: String, at: Vector3, shot: String) -> void:
	traffic.clear()
	_reset_world_people()
	at.y += Terrain.ground(at.x, at.z)   # heights given above the ground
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
		cam.global_position.y = maxf(Terrain.ground(cam.global_position.x, cam.global_position.z), water_level) + 3.0
		cam.look_at(cp + Vector3(0, -4, 0))
		await get_tree().create_timer(0.3).timeout
		await _shot(shot + "_side")
		cam.global_transform = keep
		set_process(true)


# ---------- cuttings and tunnels ----------

## Send the nearest open cuttings to the shaders that cut the ground away above them.
func _update_cuts() -> void:
	var p := car.global_position if playing else spawn_point
	# measured from the camera (shot lists and the photo mode move it far from the car)
	var vc := get_viewport().get_camera_3d()
	if vc != null:
		p = vc.global_position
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
		_message("Loading road…")

## The car left behind (the player on foot or in a boat) must not fall through the map when the tiles under it unload:
## it is frozen while any of them is away and let go on the ground once they are back.
func _hold_parked_car() -> void:
	if car == null or not playing or waiting_spawn or aerial or streaming_hold:
		return
	if not car.ground_hold and car_entry.driving() and not car_entry.in_boat():
		return
	var p := car.global_position
	for x in [-3.0, 3.0]:
		for z in [-3.0, 3.0]:
			var key := "%d_%d" % [floori((p.x + x) / TILE), floori((p.z + z) / TILE)]
			if index.has(key) and tiles.get(key, {}).get("state", "") != "ready":
				car.hold_for_ground()
				return
	if car.ground_hold:
		car.wake_on_ground(jobs == 0 and model_jobs == 0)
	else:
		car.note_ground()


## Is height y up on the ground over a tunnel, not down in it? u, v: the ends of the cutting or tunnel piece asked about, c: the
## nearest point of its middle line. False for an open cutting, where no ground is drawn over the road; but the round end of its
## band reaches over the tunnel that begins there.
func _over_tunnel(tubes: PackedFloat32Array, u: Vector2, v: Vector2, c: Vector2, y: float) -> bool:
	var at_end := c.distance_squared_to(u) < 1e-4 or c.distance_squared_to(v) < 1e-4
	for o in range(0, tubes.size(), 7):      # (ax az bx bz half ha hb)
		var a := Vector2(tubes[o], tubes[o + 1])
		var b := Vector2(tubes[o + 2], tubes[o + 3])
		if (a == u and b == v) or (at_end and (c.distance_squared_to(a) < 0.0025 or c.distance_squared_to(b) < 0.0025)):
			return y > lerpf(tubes[o + 5], tubes[o + 6], clampf(a.distance_to(c) / maxf(a.distance_to(b), 0.001), 0.0, 1.0)) + OVER_TUNNEL
	return false
const OVER_TUNNEL := 3.0      # m over the lane: Works.structure() makes a tunnel only where the ground lies more than that over it


func _physics_process(_dt: float) -> void:
	if perf_ms > 0.0: _pf_mark("(before)", true)
	_rs_flush("rs queue")
	_hold_parked_car()
	_lap_t = Time.get_ticks_usec()
	if car!=null and playing and not waiting_spawn and not aerial and (not car.freeze or streaming_hold) and car_entry.driving() and not car_entry.in_boat():
		_check_stream_edge()
	_lap("p: stream edge")
	if car == null or (car.freeze and car_entry.driving()):
		if perf_ms > 0.0: _pf_mark("main", true)
		return
	var p: Vector3 = car_entry.focus_position()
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
				if q.distance_to(c) < b[i + 4] and not _over_tunnel(t.tubes, Vector2(b[i], b[i + 1]), Vector2(b[i + 2], b[i + 3]), c, p.y):
					inside = true
					break
			if inside:
				break
	_lap("p: below")
	if car_entry.in_boat():
		pass                              # a boat has its own mask (water, quays, piers)
	elif not car_entry.driving():
		player.set_below(inside)          # on foot: the car keeps the mask it had when left
	elif inside != car_below:
		car_below = inside
		car.collision_mask = Layers.CAR_MASK_BELOW if inside else Layers.CAR_MASK
	if perf_ms > 0.0: _pf_mark("main", true)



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
	print("TEST traffic rules: signals %d, signal stops %d, give-way stops %d, people brakes %d, pooled %d" % [traffic.signal_count(), traffic.signal_stops, traffic.gave_way, traffic.people_brakes, traffic.pooled()])
	perf_summary(label)
	print("TEST people: walkers %d, ragdolls %d, crowd tick avg %.3f ms worst %.3f ms (own work %.3f ms); police units %d, foot %d, busts %d" % [pedestrians.walker_count(), ragdolls.active_count(), pedestrians.avg_us() / 1000.0, pedestrians.worst_us / 1000.0, pedestrians.worst_own_us / 1000.0, police.units.size(), police.foot_count(), police.busts])

## --menushot: the start menu as the player first sees it, then with Story picked.
func _menu_shots() -> void:
	var dir := ProjectSettings.globalize_path("res://shots")
	_show_menu()
	for i in 10:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(dir + "/menu_free.png")
	for b in menu.find_children("", "Button", true, false):
		if (b as Button).text == "Story":
			(b as Button).pressed.emit()
	for i in 5:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(dir + "/menu_story.png")
	_open_settings()
	for t in settings_panel.find_children("", "TabContainer", true, false):
		(t as TabContainer).current_tab = 2
	for i in 5:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(dir + "/menu_settings.png")
	_close_settings()
	menu.visible = false
	_pause()
	for i in 5:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(dir + "/menu_pause.png")
	_resume()
	print("TEST keys: accelerate %s, pause %s" % [Controls.key_name("accelerate"), Controls.key_name("pause")])
	print("TEST menu shots saved; settings version %d" % int(Settings.get_value("meta", "version")))

# ---------- pause menu and settings screen (1.4.0) ----------

var pause_menu: Control
var settings_panel: Control
var rebinding := ""            # the action waiting for a new key, or ""
var _settings_from_pause := false
var _key_buttons := {}


## Runs while the game is paused: Esc to resume or close, and catching the key for a rebind.
class KeyCatcher extends Node:
	var main: Node
	func _input(e: InputEvent) -> void:
		main._catch_input(e)


const EXIT_ASK := "Exit without saving?"
var exit_btn: Button


func _build_overlays(layer: CanvasLayer) -> void:
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	var kc := KeyCatcher.new()
	kc.main = self
	kc.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(kc)
	var paint := Color("#f2c230")
	# pause menu
	pause_menu = _overlay(layer)
	var pv := _overlay_box(pause_menu, 420)
	pv.add_child(_label("Paused", 40, paint))
	for item in [["Resume", _resume], ["Save game", _save_game], ["Settings", _open_settings.bind(true)], ["Back to the start menu", _quit_to_menu], ["Exit game", _exit_pressed]]:
		var b := _menu_button(item[0], paint)
		b.pressed.connect(item[1])
		pv.add_child(b)
		if item[0] == "Exit game":
			exit_btn = b
	# settings screen
	settings_panel = _overlay(layer)
	var sv := _overlay_box(settings_panel, 820)
	sv.add_child(_label("Settings", 40, paint))
	var tabs := TabContainer.new()
	tabs.custom_minimum_size = Vector2(800, 430)
	tabs.add_theme_font_size_override("font_size", 17)
	sv.add_child(tabs)
	# display
	var disp := _settings_grid(tabs, "Display")
	var wmode := OptionButton.new()
	for m in ["Windowed", "Fullscreen", "Exclusive fullscreen"]:
		wmode.add_item(m)
	wmode.select(int(Settings.get_value("display", "mode")))
	wmode.item_selected.connect(func(i: int) -> void:
		Settings.set_value("display", "mode", i)
		_apply_display())
	_settings_row(disp, "Window", wmode)
	var res := OptionButton.new()
	var sizes := ["1280x720", "1600x900", "1920x1080", "2560x1440"]
	for r in sizes:
		res.add_item(r)
	res.select(maxi(0, sizes.find(str(Settings.get_value("display", "resolution")))))
	res.item_selected.connect(func(i: int) -> void:
		Settings.set_value("display", "resolution", sizes[i])
		_apply_display())
	_settings_row(disp, "Window size", res)
	var vs := CheckBox.new()
	vs.button_pressed = bool(Settings.get_value("display", "vsync"))
	vs.toggled.connect(func(on: bool) -> void:
		Settings.set_value("display", "vsync", on)
		_apply_display())
	_settings_row(disp, "V-sync", vs)
	var gp := OptionButton.new()
	for n in QUALITY_NAMES:
		gp.add_item(n)
	gp.select(quality)
	gp.item_selected.connect(func(i: int) -> void:
		quality = i
		_apply_quality()
		_save_quality())
	_settings_row(disp, "Graphics preset", gp)
	# sound
	var snd := _settings_grid(tabs, "Sound")
	var bus_names := {"Master": "All sound", "Music": "Music and radio", "SFX": "Effects", "Voices": "Voices", "Ambience": "Town"}
	for bus in ["Master", "Music", "SFX", "Voices", "Ambience"]:
		var sl := HSlider.new()
		sl.name = "Volume" + bus
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.custom_minimum_size = Vector2(300, 24)
		sl.value = float(Settings.get_value("sound", bus))
		sl.value_changed.connect(func(v: float) -> void: Settings.set_volume(bus, v))
		_settings_row(snd, bus_names[bus], sl)
	var mu := CheckBox.new()
	mu.button_pressed = bool(Settings.get_value("sound", "mute_unfocused"))
	mu.toggled.connect(func(on: bool) -> void: Settings.set_value("sound", "mute_unfocused", on))
	_settings_row(snd, "Mute when the game is in the background", mu)
	var sub := CheckBox.new()
	sub.button_pressed = bool(Settings.get_value("story", "subtitles"))
	sub.toggled.connect(func(on: bool) -> void: Settings.set_value("story", "subtitles", on))
	_settings_row(snd, "Subtitles", sub)
	# world: the length of a day and the time now
	var wld := _settings_grid(tabs, "World")
	var dl := OptionButton.new()
	var lengths := [12.0, 24.0, 48.0, 96.0, 0.0]
	for v in lengths:
		dl.add_item("Time stands still" if v == 0.0 else "%d minutes" % int(v))
	dl.select(maxi(lengths.find(float(Settings.get_value("world", "day_minutes"))), 0))
	dl.item_selected.connect(func(i: int) -> void:
		Settings.set_value("world", "day_minutes", lengths[i])
		daynight.day_minutes = lengths[i])
	_settings_row(wld, "Length of a day", dl)
	var tn := HSlider.new()
	tn.min_value = 0.0
	tn.max_value = 23.75
	tn.step = 0.25
	tn.custom_minimum_size = Vector2(300, 24)
	tn.value = daynight.hour
	tn.value_changed.connect(func(v: float) -> void:
		daynight.set_hour(v)
		Settings.set_value("world", "start_hour", v))
	_settings_row(wld, "Time of day", tn)
	# people in the streets (1.7.0): live, saved as world/pedestrians (0 none .. 2 twice the default)
	var pd := HSlider.new()
	pd.min_value = 0.0
	pd.max_value = 2.0
	pd.step = 0.1
	pd.custom_minimum_size = Vector2(300, 24)
	pd.value = float(Settings.cfg().get_value("world", "pedestrians", 1.0))
	pd.value_changed.connect(func(v: float) -> void:
		Settings.set_value("world", "pedestrians", v)
		if pedestrians: pedestrians.set_density(v))
	_settings_row(wld, "People on the streets", pd)
	var bl := CheckBox.new()
	bl.button_pressed = Weapons.blood_on()
	bl.toggled.connect(func(on: bool) -> void:
		if weapons: weapons.set_blood(on)
		else: Settings.set_value("world", "blood", on))
	_settings_row(wld, "Blood", bl)
	# torch batteries (scripts/inventory.gd): off by default, the torch never runs down
	var tb := CheckBox.new()
	tb.button_pressed = bool(Settings.get_value("gameplay", "torch_battery"))
	tb.toggled.connect(func(on: bool) -> void:
		Settings.set_value("gameplay", "torch_battery", on)
		if inventory: inventory.refresh_settings())
	_settings_row(wld, "Torch batteries run down", tb)
	# controls
	var ctl := _settings_grid(tabs, "Controls")
	for a in Controls.ACTIONS:
		var kb := Button.new()
		kb.custom_minimum_size = Vector2(200, 32)
		kb.add_theme_stylebox_override("normal", _box(Color(0.18, 0.19, 0.22), Color(0.45, 0.47, 0.5), 1, 6))
		kb.add_theme_stylebox_override("hover", _box(Color(0.26, 0.27, 0.3), Color(0.95, 0.76, 0.19), 1, 6))
		kb.text = Controls.key_name(a[0])
		kb.pressed.connect(func() -> void:
			rebinding = a[0]
			kb.text = "Press a key...")
		_key_buttons[a[0]] = kb
		_settings_row(ctl, a[1], kb)
	var dz := HSlider.new()
	dz.min_value = 0.02
	dz.max_value = 0.4
	dz.step = 0.01
	dz.custom_minimum_size = Vector2(200, 24)
	dz.value = float(Settings.get_value("controls", "deadzone"))
	dz.value_changed.connect(func(v: float) -> void: Controls.set_deadzone(v))
	_settings_row(ctl, "Gamepad stick dead zone", dz)
	var rs := Button.new()
	rs.text = "Reset keys to default"
	rs.pressed.connect(func() -> void:
		Controls.reset_defaults()
		_refresh_keys())
	_settings_row(ctl, "", rs)
	var close := _menu_button("Done", paint)
	close.pressed.connect(_close_settings)
	sv.add_child(close)
	# credits (docs/CREDITS.md, shipped as data/credits.md): sound packs, voices, map data
	credits_panel = _overlay(layer)
	var cv := _overlay_box(credits_panel, 900)
	cv.add_child(_label("Credits", 40, paint))
	var ct := RichTextLabel.new()
	ct.name = "CreditsText"
	ct.bbcode_enabled = true
	ct.custom_minimum_size = Vector2(880, 520)
	ct.scroll_active = true
	ct.add_theme_font_size_override("normal_font_size", 16)
	ct.add_theme_font_size_override("bold_font_size", 16)
	ct.add_theme_color_override("default_color", Color(0.88, 0.89, 0.91))
	ct.text = credits_bbcode(_credits_text())
	cv.add_child(ct)
	var cdone := _menu_button("Done", paint)
	cdone.pressed.connect(_close_credits)
	cv.add_child(cdone)


var credits_panel: Control = null
const CREDITS_PATHS := ["res://data/credits.md", "res://docs/CREDITS.md"]


func _credits_text() -> String:
	for p in CREDITS_PATHS:
		if FileAccess.file_exists(p):
			return FileAccess.get_file_as_string(p)
	return "# Medway Drive credits\n\nSound effects by Kenney (www.kenney.nl), CC0.\n\nMap data © OpenStreetMap contributors, ODbL."


## The credits file's Markdown as RichTextLabel BBCode: headings, **bold**, `code` as plain text, list bullets,
## and wrapped source lines joined back into paragraphs. HTML comments (notes for whoever edits it) are left out.
static func credits_bbcode(md: String) -> String:
	var out := PackedStringArray()
	var para := ""
	var bold := RegEx.create_from_string("\\*\\*(.+?)\\*\\*")
	var in_note := false
	for raw in (md.replace("\r", "") + "\n").split("\n"):
		var t := raw.strip_edges()
		if in_note or t.begins_with("<!--"):
			in_note = not t.ends_with("-->")
			continue
		t = t.replace("[", "[lb]").replace("`", "")
		var heading := t.begins_with("#")
		var item := t.begins_with("- ")
		if t != "" and para != "" and not heading and not item:
			para += " " + t
			continue
		if para != "":
			out.append(bold.sub(para, "[b]$1[/b]", true))
			para = ""
		if t.begins_with("## "):
			out.append("\n[font_size=21][b][color=#f2c230]%s[/color][/b][/font_size]" % t.substr(3))
		elif heading:
			out.append("[font_size=26][b]%s[/b][/font_size]" % t.lstrip("# "))
		elif item:
			para = "    •  " + t.substr(2)
		elif t != "":
			para = t
		elif not out.is_empty() and out[out.size() - 1] != "":
			out.append("")
	return "\n".join(out)


var _focus_back: Control = null      # what had the focus when settings or credits opened
var _focus_quiet := false


## A menu that opens gives its first button the focus (back: the button the player left it by), without the tick, so
## that arrows, Tab and gamepad work at once. A key held from play presses nothing: buttons want a new press.
func _menu_focus(root: Control, back := false) -> void:
	var to: Control = null
	if back and is_instance_valid(_focus_back) and root.is_ancestor_of(_focus_back) and _focus_back.is_visible_in_tree():
		to = _focus_back
	else:
		for b in root.find_children("", "BaseButton", true, false):
			if (b as Control).is_visible_in_tree():
				to = b
				break
	if to != null:
		_focus_quiet = true
		to.grab_focus()
		_focus_quiet = false


func _open_credits() -> void:
	_focus_back = get_viewport().gui_get_focus_owner()
	menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED      # the arrows stay off the menu underneath
	credits_panel.visible = true
	_menu_focus(credits_panel)


func _close_credits() -> void:
	credits_panel.visible = false
	_ui_sound("back")
	menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	_menu_focus(menu, true)


func _overlay(layer: CanvasLayer) -> Control:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	root.process_mode = Node.PROCESS_MODE_ALWAYS
	layer.add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.06, 0.08, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(shade)
	return root


func _overlay_box(root: Control, width: float) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(Color(0.08, 0.09, 0.11, 0.96), Color(0.25, 0.27, 0.3), 1, 14))
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.custom_minimum_size = Vector2(width, 0)
	panel.add_child(v)
	return v


func _menu_button(text: String, paint: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 48)
	b.add_theme_font_size_override("font_size", 19)
	b.add_theme_stylebox_override("normal", _box(Color.WHITE, Color.BLACK, 3, 8))
	b.add_theme_stylebox_override("hover", _box(paint, Color.BLACK, 3, 8))
	b.add_theme_stylebox_override("pressed", _box(paint.darkened(0.2), Color.BLACK, 3, 8))
	b.add_theme_stylebox_override("focus", _box(Color(0, 0, 0, 0), paint, 3, 8))
	for st in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, Color.BLACK)
	return b


func _settings_grid(tabs: TabContainer, title: String) -> GridContainer:
	var m := MarginContainer.new()
	m.name = title
	for side in ["left", "right", "top", "bottom"]:
		m.add_theme_constant_override("margin_" + side, 16)
	tabs.add_child(m)
	# scrolls when a tab is taller than the window (Controls has 36 rows since 2.0.0)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	m.add_child(sc)
	var g := GridContainer.new()
	g.columns = 2
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 10)
	sc.add_child(g)
	return g


func _settings_row(g: GridContainer, text: String, ctrl: Control) -> void:
	var l := _label(text, 17, Color(0.9, 0.9, 0.9))
	l.custom_minimum_size = Vector2(260, 0)
	g.add_child(l)
	ctrl.add_theme_font_size_override("font_size", 17)
	# a bare tick box: the default theme's empty box is all but invisible on the dark panel, so say On / Off
	if ctrl is CheckBox and (ctrl as CheckBox).text == "":
		var cb := ctrl as CheckBox
		cb.text = "On" if cb.button_pressed else "Off"
		cb.toggled.connect(func(on: bool) -> void: cb.text = "On" if on else "Off")
	g.add_child(ctrl)


func _refresh_keys() -> void:
	for a in _key_buttons:
		_key_buttons[a].text = Controls.key_name(a)


## Keys while paused or in settings: the new key for a rebind, or Esc to step back.
func _catch_input(e: InputEvent) -> void:
	if not (e is InputEventKey and e.pressed and not e.echo):
		return
	if rebinding != "":
		if (e as InputEventKey).physical_keycode != KEY_ESCAPE:
			Controls.rebind(rebinding, (e as InputEventKey).physical_keycode)
		rebinding = ""
		_refresh_keys()
		get_viewport().set_input_as_handled()
		return
	if not get_tree().paused:
		return
	if e.is_action_pressed("pause"):
		if settings_panel.visible:
			_close_settings()
		else:
			_resume()
		get_viewport().set_input_as_handled()


func _pause() -> void:
	if big_map.visible: toggle_big_map()
	orbit_held = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().paused = true
	exit_btn.text = "Exit game"
	pause_menu.visible = true
	_menu_focus(pause_menu)


func _resume() -> void:
	if pause_menu.visible or settings_panel.visible:
		_ui_sound("back")
	pause_menu.visible = false
	settings_panel.visible = false
	get_tree().paused = false
	if playing and car_entry and car_entry.camera_on_foot():
		player.capture_mouse(true)


## Pause menu: the first press asks, the second one leaves, so that a slip does not lose unsaved progress.
func _exit_pressed() -> void:
	if exit_btn.text == EXIT_ASK:
		_exit_game()
	else:
		exit_btn.text = EXIT_ASK


## Leave as the close button of the window does: everything that listens for it saves first (scripts/missions.gd).
func _exit_game() -> void:
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	get_tree().quit()


func _quit_to_menu() -> void:
	_resume()
	_show_menu()


func _open_settings(from_pause := false) -> void:
	_settings_from_pause = from_pause
	_refresh_keys()
	_focus_back = get_viewport().gui_get_focus_owner()
	menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	pause_menu.visible = false
	settings_panel.visible = true
	_menu_focus(settings_panel)


func _close_settings() -> void:
	_ui_sound("back")
	rebinding = ""
	settings_panel.visible = false
	menu.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	if _settings_from_pause:
		pause_menu.visible = true
	_menu_focus(pause_menu if _settings_from_pause else menu, true)


## Window mode, size and v-sync from the settings file.
func _apply_display() -> void:
	var mode := int(Settings.get_value("display", "mode"))
	var w := get_window()
	match mode:
		1: w.mode = Window.MODE_FULLSCREEN
		2: w.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		_:
			w.mode = Window.MODE_WINDOWED
			var p := str(Settings.get_value("display", "resolution")).split("x")
			if p.size() == 2:
				var size := Vector2i(int(p[0]), int(p[1]))
				var screen := DisplayServer.screen_get_usable_rect(w.current_screen).size
				w.size = Vector2i(mini(size.x, screen.x), mini(size.y, screen.y))
				w.move_to_center()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(Settings.get_value("display", "vsync")) else DisplayServer.VSYNC_DISABLED)

# ---------- story, on foot, people, police and saves (1.5.0 - 2.0.0 integration, 1.9.0) ----------

## Director, phone, wanted level, police, weapons and the mission engine, made once the HUD exists (_ready).
func _setup_story() -> void:
	# save key (rebindable through the input map; not hard-coded in logic)
	if not InputMap.has_action("save_game"):
		InputMap.add_action("save_game")
		var k := InputEventKey.new()
		k.physical_keycode = KEY_F5
		InputMap.action_add_event("save_game", k)
	director = Director.new(); director.name = "Director"; add_child(director); director.setup(self)
	director.scene_started.connect(_on_scene_started)
	director.scene_finished.connect(_on_scene_finished)
	phone = Phone.new(); phone.name = "Phone"; add_child(phone); phone.setup(self)
	wanted = Wanted.new(); wanted.name = "Wanted"; add_child(wanted); wanted.setup(self)
	police = Police.new(); police.name = "Police"; add_child(police); police.setup(self)
	if tougher_police:
		roadblocks = PoliceRoadblocks.new(); roadblocks.name = "PoliceRoadblocks"; add_child(roadblocks); roadblocks.setup(self)
		traffic.blocks = roadblocks        # traffic.gd _target_speed() queues behind them
	weapons = Weapons.new(); weapons.name = "Weapons"; add_child(weapons); weapons.setup(self)
	if tougher_police:
		police_armed = PoliceArmed.new(); police_armed.name = "PoliceArmed"; add_child(police_armed); police_armed.setup(self)
		police_heli = PoliceHeli.new(); police_heli.name = "PoliceHeli"; add_child(police_heli); police_heli.setup(self)
		police.armed = police_armed
		police.heli = police_heli
		_hook_police_warnings()
	police.busted.connect(_on_busted)
	weapons.player_down.connect(_on_player_down)
	weapons.player_hit.connect(func(_d: float, hp: float) -> void: _message("You're hit! Health %d" % ceili(hp)))
	wanted.cleared.connect(func() -> void: weapons.heal_player())
	missions = Missions.new(); missions.name = "Missions"; add_child(missions); missions.setup(self)
	unstick = Unstick.new(); unstick.name = "Unstick"; add_child(unstick); unstick.setup(self)
	garage = Garage.new(); garage.name = "Garage"; add_child(garage); garage.setup(self)
	if police_armed: police_armed.hook_garage(garage)
	# after the lock-up, so that Esc reaches the tuning bay before the lock-up's menu under it
	tuning = TuningUi.new(); tuning.name = "Tuning"; add_child(tuning); tuning.setup(self)
	# torch and inventory (scripts/inventory.gd INTEGRATION): the hardware shop sells the story's kit
	inventory = Inventory.new(); inventory.name = "Inventory"; add_child(inventory); inventory.setup(self)
	shop = Shop.new(); shop.name = "Shop"; add_child(shop); shop.setup(self)
	damage_fx = DamageFx.new(); damage_fx.name = "DamageFx"; add_child(damage_fx); damage_fx.setup(self)
	time_trials = TimeTrials.new(); time_trials.name = "TimeTrials"; add_child(time_trials); time_trials.setup(self)
	night_meet = NightMeet.new(); night_meet.name = "NightMeet"; add_child(night_meet); night_meet.setup(self)
	speed_cameras = SpeedCameras.new(); speed_cameras.name = "SpeedCameras"; add_child(speed_cameras); speed_cameras.setup(self)
	if boost_hud: boost_hud.car = car
	# roof gun (2.1): nothing runs until one is fitted
	car_weapons = CarWeapons.attach(car)
	car_weapons.game = self
	car_weapons.fire_allowed = guns_allowed
	car_weapons.target_provider = func() -> Array: return traffic.cars
	car_weapons.fired_in_public.connect(func(kind: String, pos: Vector3) -> void: wanted.report(kind, pos))
	car_weapons.fired.connect(func(_kind: String, from: Vector3, _to: Vector3) -> void:
		if audio: audio.gunshot(from, "carbine"))
	car_aim = CarAim.new()
	gun_hud = GunHud.new()
	hud.add_child(gun_hud)
	gun_hud.watch(car_weapons)
	missions.mission_passed.connect(func(_id: String, _earned: int) -> void:
		if not autotest and SaveGame.can_save(self):
			SaveGame.save(self))
	# police: the PIT's on-screen telegraph (scripts/police.gd pit_warning), with a siren yelp from that unit
	police.pit_warning.connect(_on_pit_warning)
	_setup_sound()
	# mission markers, the scripted patrol and story places on the minimap (drawn over it by a child control)
	_mm_overlay = Control.new()
	_mm_overlay.name = "MissionMarks"
	_mm_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_mm_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mm_overlay.draw.connect(_draw_minimap_extras)
	minimap.add_child(_mm_overlay)


var _mm_overlay: Control = null
var _yelp: AudioStreamPlayer3D = null
var _yelp_tw: Tween = null
var _npc_step_ms := 0


## Sound (scripts/audio/audio_manager.gd) and voiced dialogue (scripts/voice_player.gd), made once everything they
## listen to exists: traffic, daynight, car_entry, player and melee (_setup_world), and director, phone, wanted,
## police, weapons and missions (_setup_story). Settings.setup_audio() made the buses first.
func _setup_sound() -> void:
	audio = AudioManager.new()
	add_child(audio)
	audio.setup(self)     # engine, tyres, wind, traffic, sirens, ambience, radio, footsteps, doors, punches, shots
	audio.radio.station_changed.connect(func(_i: int, t: String) -> void: _message(t))
	missions.mission_passed.connect(func(_id: String, _earned: int) -> void: audio.mission_passed())
	missions.mission_failed.connect(func(_id: String, reason: String) -> void:
		if reason != "Busted":      # police.busted has already played the busted sting
			audio.mission_failed())
	voice = VoicePlayer.new()
	voice.name = "Voice"
	add_child(voice)
	voice.setup(self)
	voice.attach(missions, director, phone)   # "say" lines, scene lines, phone calls (Phone bus), in-car reverb
	# the town quietens under a voiced line (voice_player.gd ducks the Music bus itself)
	voice.line_started.connect(func(_id: String, _sp: String, _s: float) -> void: audio.duck(true))
	voice.line_finished.connect(func(_id: String) -> void: audio.duck(false))
	for root in [menu, pause_menu, settings_panel, credits_panel]:
		_hook_ui_sounds(root)
	# every other figure (pedestrians, guards, crews, Kit, director actors) gets footstep sounds as it appears
	get_tree().node_added.connect(_on_node_added_steps)
	for f in find_children("", "Node3D", true, false):
		if f is Figure:
			hook_footsteps(f)


func _on_node_added_steps(n: Node) -> void:
	if n is Figure:
		hook_footsteps.call_deferred(n)


## Menu sounds on every button under root: a click when pressed, a tick when keyboard or pad focus moves to it.
## The buttons that step back (Done, Resume, Back to the start menu) sound "back" from their handlers instead.
func _hook_ui_sounds(root: Node) -> void:
	if root == null:
		return
	for b in root.find_children("", "BaseButton", true, false):
		if b.has_meta(&"ui_sound"):
			continue
		b.set_meta(&"ui_sound", true)
		if not (b is Button and (b as Button).text in ["Done", "Resume", "Back to the start menu"]):
			(b as BaseButton).pressed.connect(_ui_sound.bind("click"))
		(b as BaseButton).focus_entered.connect(_ui_focus_sound)


func _ui_sound(kind: String) -> void:
	if audio != null:
		audio.ui(kind)


func _ui_focus_sound() -> void:
	if not _focus_quiet and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_ui_sound("select")


## Police lining up a PIT (scripts/police.gd pit_warning): the on-screen hint and a siren yelp from that unit.
func _on_pit_warning(c: Node3D, _side: int) -> void:
	_message("Police lining up to spin you: brake or swerve!")
	if audio == null or c == null or not is_instance_valid(c) or not c.is_inside_tree():
		return
	_play_yelp(c, Vector3(0, 1.6, 0), 160.0)


## Two quick rising whoops of the wail: the "yelp" a police car gives, from a place in parent's space.
func _play_yelp(parent: Node3D, at: Vector3, reach: float) -> void:
	if audio == null:
		return
	if _yelp == null or not is_instance_valid(_yelp):
		_yelp = AudioStreamPlayer3D.new()
		_yelp.name = "PitYelp"
		_yelp.bus = AudioManager.BUS_SFX
		_yelp.volume_db = 2.0
		_yelp.stream = audio.stream("siren_wail")
		parent.add_child(_yelp)
	elif _yelp.get_parent() != parent:
		_yelp.reparent(parent, false)
	_yelp.position = at
	_yelp.max_distance = reach
	_yelp.unit_size = reach / 16.0
	_yelp.pitch_scale = 0.9
	_yelp.play(0.0)
	if _yelp_tw != null: _yelp_tw.kill()      # one yelp over another (a warning, then the spikes)
	_yelp_tw = _yelp.create_tween()
	for i in 2:
		_yelp_tw.tween_property(_yelp, "pitch_scale", 1.7, 0.28).from(0.9)
	_yelp_tw.tween_callback(_yelp.stop)


## What the player is told about the tougher police (levels 3 to 5). The warnings are part of the time to react.
func _hook_police_warnings() -> void:
	roadblocks.block_warning.connect(func(kind: String, _m: float, at: Vector3) -> void:
		_message("Police spikes ahead: keep to the clear lane" if kind == "strip" else "Roadblock ahead: look for the gap")
		_play_yelp(self, at + Vector3.UP * 1.6, 480.0))
	roadblocks.strip_thrown.connect(func(at: Vector3) -> void: _play_yelp(self, at + Vector3.UP * 1.6, 480.0))
	police_armed.officer_shout.connect(func(_p: Vector3, line: String) -> void:
		if line == "armed_police": _message("Armed police! Stand still, hands empty, to give up"))
	police_armed.cooled_down.connect(func(_how: String, _l: int) -> void: _message("They have lost track of your car"))


## Every police unit away: patrols, armed officers, the helicopter and the roadblocks (those before police.clear()).
func _clear_police() -> void:
	if roadblocks: roadblocks.clear()
	if police_armed: police_armed.clear()
	if police_heli: police_heli.clear()
	if police: police.clear()


## Police on or off for the automatic tests. Set it before wanted.set_level(): the modules look when the level changes.
func _police_on(on: bool) -> void:
	police.enabled = on
	if police_armed: police_armed.enabled = on
	if police_heli: police_heli.enabled = on
	if roadblocks: roadblocks.enabled = on


## The drive suites and staged pictures: no camera flashes, no meet, no trial started by a stop on its line.
func _street_events_off() -> void:
	if speed_cameras: speed_cameras.enabled = false
	if night_meet: night_meet.enabled = false
	if time_trials: time_trials.enabled = false


## Footsteps of anyone but the player (pedestrians, guards, crews, Kit, ghosts): the characters' code calls this
## on a figure's footfall, or hooks a figure once with hook_footsteps(). Only within 25 m of the camera and at
## most one every 0.12 s overall, so a crowd never floods the sound pool. surface "" asks audio.foot_surface_probe.
func npc_footstep(pos: Vector3, running := false, surface := "") -> void:
	if audio == null or cam == null or not playing:
		return
	if pos.distance_squared_to(cam.global_position) > 625.0:
		return
	var now := Time.get_ticks_msec()
	if now - _npc_step_ms < 120:
		return
	_npc_step_ms = now
	var s := surface
	if s == "" and audio.foot_surface_probe.is_valid():
		s = str(audio.foot_surface_probe.call(pos))
	audio.footstep(pos, s if s != "" else "pavement", running)


## Play npc_footstep() on every footfall of a figure (scripts/figure.gd signal footstep). Safe to call more than
## once; the player's own figure is skipped (audio_manager.gd hooks it itself, with breathing when sprinting).
func hook_footsteps(fig: Node3D, running := false) -> void:
	if fig == null or not fig.has_signal("footstep") or fig.has_meta(&"step_sound"):
		return
	if player != null and fig == player.get("figure"):
		return
	fig.set_meta(&"step_sound", true)
	fig.connect("footstep", func(_side: int) -> void:
		if is_instance_valid(fig) and fig.is_inside_tree():
			npc_footstep(fig.global_position, running or str(fig.get("state")) == "run"))


func _draw_minimap_extras() -> void:
	if car == null or _mm_overlay == null:
		return
	var ov := _mm_overlay
	var mv := map_vehicle()
	var cp := mv.global_position
	var f: Vector3 = mv.fwd()
	var ang := atan2(f.x, -f.z)
	ov.draw_set_transform(ov.size * 0.5, -ang, Vector2(0.3, 0.3))
	var c2 := Vector2(cp.x, cp.z)
	if missions != null:
		for mk in missions.get_map_markers():
			ov.draw_circle(mk.pos - c2, 26.0 if mk.goal else 18.0, mk.color)
		for pq in missions.patrol_positions():
			ov.draw_circle(pq - c2, 14.0, Color(0.2, 0.4, 1.0))
	for k in story_spots:
		var sp: Vector3 = story_spots[k][0]
		var q := Vector2(sp.x, sp.z) - c2
		if q.length() < 900.0:
			ov.draw_rect(Rect2(q - Vector2(14, 14), Vector2(28, 28)), Color(0.95, 0.3, 0.3))
	if garage != null:
		var gq: Vector2 = garage.map_pos() - c2
		if gq.length() < 900.0:
			ov.draw_rect(Rect2(gq - Vector2(12, 12), Vector2(24, 24)), Garage.MAP_COLOUR)
	if shop != null:
		var hq: Vector2 = shop.map_pos() - c2
		if hq.length() < 900.0:
			ov.draw_rect(Rect2(hq - Vector2(12, 12), Vector2(24, 24)), Shop.MAP_COLOUR)
	if time_trials != null:
		for mk in time_trials.get_map_markers():
			var tq: Vector2 = mk.pos - c2
			if tq.length() < 900.0:
				ov.draw_circle(tq, 14.0, mk.color)
	if night_meet != null:
		var nmk: Dictionary = night_meet.get_map_marker()      # {} unless a meet is on tonight
		if not nmk.is_empty() and ((nmk.pos as Vector2) - c2).length() < 900.0:
			ov.draw_circle((nmk.pos as Vector2) - c2, 16.0, nmk.color)
	if car_entry != null and car_entry.camera_on_foot():
		var pp := player.global_position
		ov.draw_circle(Vector2(pp.x, pp.z) - c2, 12.0, Color.WHITE)
	ov.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Mission hook (scripts/missions.gd step 6): the player's car is wrecked (car.gd damage reached 100, or it lay
## on its roof or side for 6 s). Placing the car again (restart, reset, another car taken) repairs it.
func player_car_destroyed() -> bool:
	return car != null and bool(car.get("wrecked"))


var mission_vehicles := {}        # mission vehicle id -> the car_entry shell standing for it

## Mission hook (scripts/missions.gd step 8, "spawn_vehicle" steps): a car of `style` parked at pos facing yaw
## (CarModel bodies face +Z, so the nose points along (sin yaw, 0, cos yaw)), standing on whatever is under pos
## (road deck, kerb or ground). It is a car_entry shell, so the player gets in it like any parked car. The same
## id again replaces the earlier one if it is still standing there unused. Returns the shell (StaticBody3D), or
## null if the style is not a drivable one.
func spawn_mission_vehicle(id: String, style: String, pos: Vector3, yaw: float) -> Node3D:
	if car_entry == null or not CarModel.STYLES.has(style):
		push_warning("spawn_mission_vehicle: %s is not a drivable style" % style)
		return null
	var old = mission_vehicles.get(id)
	if old != null and is_instance_valid(old):
		car_entry.shells.erase(old)
		(old as StaticBody3D).collision_layer = 0     # queue_free leaves its box in the world until the frame ends
		(old as Node).queue_free()
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 6.0, pos + Vector3.DOWN * 6.0, Layers.SOLID)
	# stand on the ground, not on a car: shells and parked-car boxes are on the WORLD layer too
	var ex: Array[RID] = [car.get_rid()]
	if player != null:
		ex.append(player.get_rid())
	for s in car_entry.shells:
		if is_instance_valid(s):
			ex.append(s.get_rid())
	if old != null and is_instance_valid(old):
		ex.append((old as StaticBody3D).get_rid())
	var hit := {}
	for _try in 6:
		q.exclude = ex
		hit = get_world_3d().direct_space_state.intersect_ray(q)
		var co = hit.get("collider")
		# a repeated sibling name comes back as "@CarShell@123", so match by containing
		var nm := String((co as Node).name) if co is Node else ""
		if hit.is_empty() or not (co is StaticBody3D and (nm.contains("ParkedCars") or nm == "Parked" or nm.contains("CarShell"))):
			break
		ex.append((co as StaticBody3D).get_rid())
		hit = {}
	var at := pos
	if not hit.is_empty():
		at = hit.position     # else keep pos (missions passes the terrain height)
	var st: Dictionary = CarModel.STYLES[style]
	var paint := Color.html(String(st.get("colour", "#e8e8e8"))).srgb_to_linear()
	var sb: StaticBody3D = car_entry._make_shell(style, paint, Transform3D(Basis(Vector3.UP, yaw), at))
	sb.set_meta("mission_id", id)
	mission_vehicles[id] = sb
	return sb


## A new start, a teleport or a restart: nobody left lying in the road, no wanted level carried over.
func _reset_world_people() -> void:
	if pedestrians: pedestrians.clear()
	if ragdolls: ragdolls.clear_all()
	if melee: melee.clear_all()
	if wanted: wanted.clear()
	_clear_police()
	if weapons: weapons.clear_marks()
	if inventory: inventory.close_ui()
	if shop: shop.close_menu()
	_clear_story_systems()


## 2.1: story mode charges for tuning (and fines for speeding, pays for a sprint); free roam does neither.
func _story_mode_2_1(on: bool) -> void:
	if tuning: tuning.set_story_mode(on)
	if night_meet: night_meet.set_story_mode(on)
	if speed_cameras: speed_cameras.set_story_mode(on)


## Menu return and every teleport: back outside, nobody climbing, guards, ghosts, crews and the switch gone.
## (A running mission re-makes what its checkpoint needs once the spawn has finished: missions.gd "sys".)
func _clear_story_systems() -> void:
	if interiors: interiors.abort()
	if climb: climb.cancel()
	if stealth: stealth.end()
	if ghosts: ghosts.clear()
	if crew_switch: crew_switch.clear()
	if crews: crews.clear()
	if garage: garage.close_menu()
	if tuning: tuning.close()
	if time_trials: time_trials.cancel()
	if night_meet: night_meet.clear()
	CarWeapons.clear_world()


## A walker knocked down by a car: if it was the player's car, that is a crime.
func _on_person_knocked(_index: int, by_car: bool, speed: float) -> void:
	if wanted == null or not by_car or not car_entry.driving():
		return
	if car.linear_velocity.length() > 2.5 and speed > 2.5:
		wanted.report("hit_person", car.global_position)


func _on_melee_hit(attacker: int, _target: int, _damage: float, _kind: String) -> void:
	if wanted != null and attacker == melee.player_id and melee.player_id >= 0:
		wanted.report("assault", player.global_position)


func _on_busted() -> void:
	if missions != null and not (missions.active as Dictionary).is_empty():
		missions.fail("Busted")
	elif missions != null:
		missions._set_money(maxi(0, missions.money() - 50))
		_message("Busted! Fined £50")


func _on_player_down() -> void:
	# he gets up on the spot, so nobody may still be shooting at him (this may be inside an officer's own shot)
	if wanted: wanted.clear()
	_clear_police()
	_message("You went down.")
	if missions != null and not (missions.active as Dictionary).is_empty():
		missions.fail("You went down")
	weapons.heal_player()
	var pp := player.global_position
	var n := nearest_road(Vector2(pp.x, pp.z), 2, false)
	if not n.is_empty():
		player.place(Vector3(n.point.x, n.h + 0.3, n.point.y), player.yaw)


## Scenes (director.gd): the car holds still and the HUD hides; at the end the game camera cuts back.
func _on_scene_started(_id: String) -> void:
	_scene_auto_input = car.auto_input
	car.auto_input = true
	car.throttle_in = 0.0
	car.steer_in = 0.0
	car.brake_in = 1.0
	car.handbrake = true
	hud.visible = false


func _on_scene_finished(_id: String, _skipped: bool) -> void:
	car.auto_input = _scene_auto_input
	car.brake_in = 0.0
	car.handbrake = false
	hud.visible = playing
	_snap_camera()


## The menu's story slots: continue (or start the next chapter), or a new story in that slot.
func _start_story(slot_n: int, fresh: bool) -> void:
	_release_stream_hold()
	traffic.clear()
	_reset_world_people()
	menu.visible = false
	hud.visible = true
	playing = true
	load_t = 0.0
	load_bar.value = 0.0
	place_lbl.text = "Story"
	if car.has_meta("lockup_i"): car.remove_meta("lockup_i")      # the slot's own lock-up says which car is out
	var ok: bool = missions.new_story(slot_n) if fresh else missions.continue_story(slot_n)
	if inventory: inventory.set_story_mode(ok)     # story kit is bought at the hardware shop and kept in the slot
	_story_mode_2_1(ok)
	if ok and tuning: tuning.refit_owned()
	if not ok:    # the story is finished: free roam, keeping that slot's money
		_start(0)


## Continue the saved game (scripts/savegame.gd): place, car, hour, story slot, money and weapons.
func _continue_game() -> void:
	var d := SaveGame.load_data()
	if d.is_empty():
		return
	var sp := SaveGame.spawn_of(d)
	_release_stream_hold()
	traffic.clear()
	menu.visible = false
	hud.visible = true
	playing = true
	load_t = 0.0
	load_bar.value = 0.0
	place_lbl.text = String(sp.name)
	_spawn_yaw = float(sp.yaw)
	_spawn_on_foot = bool(sp.on_foot)
	var story := SaveGame.is_story(d)       # a free-roam save names a story slot too
	if inventory: inventory.set_story_mode(story)
	_story_mode_2_1(story)
	SaveGame.apply(self, d, true)      # sets the car, hour, slot, money, weapons, then _spawn_at(place)
	if story and tuning: tuning.refit_owned()


func _save_game() -> void:
	if SaveGame.can_save(self) and SaveGame.save(self):
		_message("Game saved")
	else:
		_message("Can't save now (wanted, or in the middle of a job)")
	_refresh_menu_saves()


func _refresh_menu_saves() -> void:
	if continue_btn != null:
		continue_btn.visible = SaveGame.has_save()
		continue_btn.text = SaveGame.summary()
	for i in _story_btns.size():
		_story_btns[i].text = Settings.slot_summary(i + 1)


# ---------- street furniture (Blender props, tools/blender/props.py) and glowing materials ----------

const PROP_FILES := ["litter_bin", "pillar_box", "bus_shelter", "chevron_board", "keep_left_bollard"]
const PROP_RANGE := {"litter_bin": 180.0, "pillar_box": 180.0, "bus_shelter": 300.0, "chevron_board": 350.0, "keep_left_bollard": 300.0}
const BIN_ROADS := ["residential", "unclassified", "living_street", "tertiary", "secondary", "primary"]
const SHELTER_ROADS := ["secondary", "primary", "tertiary"]
static var prop_mesh := {}          # model -> Mesh with the game's materials (filled on the main thread)
var glow_mats := {}                 # glow_* / sig_* key -> shared StandardMaterial3D
var _glow_t := 0.0
var _glass_mat: StandardMaterial3D = null


func _glow(key: String, albedo: String, emission: String, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.resource_name = key
	m.albedo_color = Color(albedo)
	m.roughness = 0.4
	m.emission_enabled = emission != ""
	if emission != "":
		m.emission = Color(emission)
		m.emission_energy_multiplier = energy
	glow_mats[key] = m
	return m


## Load the prop models once and give every surface its game material (one shared material per key).
func _warm_props() -> void:
	_glow("glow_amber", "#f0a020", "#ffa418", 2.0)
	_glow("glow_lamp", "#f6e7c0", "#ffd890", 0.0)
	_glow("glow_bollard", "#f4f4f0", "#ffffff", 0.0)
	_glow("glow_sign_blue", "#1f55b0", "#2a64d0", 0.0)
	_glow("glow_advert", "#dfe6ea", "#f2f6ff", 0.0)
	# signal lenses are lit day and night (each signal group would need its own set to change aspect)
	_glow("sig_red", "#5a0a0c", "#ff2010", 3.0)
	_glow("sig_amber", "#5a3a08", "#ffa000", 0.0)
	_glow("sig_green", "#0a4028", "#20ffa0", 3.0)
	_glass_mat = StandardMaterial3D.new()
	_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass_mat.albedo_color = Color(0.75, 0.82, 0.86, 0.25)
	_glass_mat.roughness = 0.1
	for nm in PROP_FILES:
		var path := "res://assets/models/%s.glb" % nm
		if not ResourceLoader.exists(path):
			continue
		var ps: PackedScene = load(path)
		if ps == null:
			continue
		var inst := ps.instantiate()
		var found: Array = inst.find_children("*", "MeshInstance3D", true, false)
		if not found.is_empty():
			var mesh: Mesh = (found[0] as MeshInstance3D).mesh.duplicate()
			for s in mesh.get_surface_count():
				var src := mesh.surface_get_material(s)
				var key: String = src.resource_name if src else ""
				var m: Material = null
				if glow_mats.has(key):
					m = glow_mats[key]
				elif key == "glass":
					m = _glass_mat
				elif key != "":
					m = LmChatham._m(String(LmChatham.BLENDER_MATS.get(key, key)))
				if m != null:
					mesh.surface_set_material(s, m)
			prop_mesh[nm] = mesh
		inst.free()


## Night lighting of the shared glowing materials (DayNight.night), the Belisha flash; a few times a second.
func _glow_tick(dt: float) -> void:
	_glow_t += dt
	if glow_mats.is_empty() or fmod(_glow_t, 0.1) > dt:
		return
	var night: float = daynight.night if daynight else 0.0
	(glow_mats["glow_amber"] as StandardMaterial3D).emission_energy_multiplier = 2.0 if fmod(_glow_t, 1.0) < 0.5 else 0.0
	(glow_mats["glow_lamp"] as StandardMaterial3D).emission_energy_multiplier = 1.5 * night
	(glow_mats["glow_bollard"] as StandardMaterial3D).emission_energy_multiplier = 0.4 * night
	(glow_mats["glow_sign_blue"] as StandardMaterial3D).emission_energy_multiplier = 0.6 * night
	(glow_mats["glow_advert"] as StandardMaterial3D).emission_energy_multiplier = 0.6 * night


## Street furniture by rule for one tile (worker thread; reads only res and the prop meshes): litter bins and
## pillar boxes along pavements, bus shelters along A and B roads, chevron boards round roundabout islands.
## The map data has no bus stop, post box or signal points, so the spacing is the rule. One MultiMesh per model
## per 250 m block, no collision.
func _street_furniture(res: Dictionary) -> Node3D:
	if prop_mesh.is_empty():
		return null
	var segs: PackedFloat32Array = res.segs
	var roads: Array = res.roads
	var grid: Dictionary = res.grid
	var S := TileBuilder.SEG
	var acc := {}                 # road index -> metres walked along it so far
	var marks := {}               # road index -> next placement at
	var out := {}                 # [model, block] -> Array of Transform3D
	var rings := {}               # roundabout road index -> [sum Vector2, count, PackedVector2Array of points, width]
	for si in segs.size() / S:
		var o := si * S
		var ri := int(segs[o + 4])
		var road: Array = roads[ri]
		var ty: String = road[2]
		var a := Vector2(segs[o], segs[o + 1])
		var b := Vector2(segs[o + 2], segs[o + 3])
		var L := a.distance_to(b)
		if L < 0.5:
			continue
		if Traffic.is_rb(road):
			if not rings.has(ri):
				rings[ri] = [Vector2.ZERO, 0, PackedVector2Array(), float(road[3])]
			var rg: Array = rings[ri]
			rg[0] += a
			rg[1] += 1
			(rg[2] as PackedVector2Array).append(a)
			continue
		if ty not in BIN_ROADS:
			continue
		var w: float = float(road[3])
		var spacing := 110.0 if ty in ["primary", "secondary", "tertiary"] else 150.0
		var s0: float = acc.get(ri, 0.0)
		var nxt: float = marks.get(ri, 40.0 + fmod(float(ri) * 37.0, 60.0))
		while nxt < s0 + L:
			var t := (nxt - s0) / L
			var count := int(nxt / spacing)
			var model := "litter_bin"
			var off := w * 0.5 + 1.0
			if ty in SHELTER_ROADS and count % 4 == 2:
				model = "bus_shelter"
				off = w * 0.5 + 2.2
			elif ty not in ["primary", "secondary"] and count % 3 == 1:
				model = "pillar_box"
			var d := (b - a) / L
			var left := Vector2(d.y, -d.x)
			var sgn := 1.0 if (count % 2 == 0 or model == "bus_shelter") else -1.0
			var q := a.lerp(b, t) + left * sgn * off
			var y := lerpf(segs[o + 5], segs[o + 6], t) + 0.12
			if LmSvHooFronts.prop_ok(q) and _prop_clear(q, ri, segs, roads, grid) and absf(y - Terrain.height(q.x, q.y)) < 2.5:
				var face := -left * sgn            # the working face (+Z) looks at the road
				var xf := Transform3D(Basis(Vector3.UP, atan2(face.x, face.y)), Vector3(q.x, y, q.y))
				_prop_add(out, model, xf)
			nxt += spacing
		acc[ri] = s0 + L
		marks[ri] = nxt
	# chevron boards facing the approaches round each roundabout island
	for ri in rings:
		var rg: Array = rings[ri]
		if int(rg[1]) < 5:
			continue
		var c: Vector2 = rg[0] / float(rg[1])
		var pts: PackedVector2Array = rg[2]
		var r := 0.0
		for p in pts:
			r += p.distance_to(c)
		r /= pts.size()
		var spread := 0.0
		for p in pts:
			spread = maxf(spread, absf(p.distance_to(c) - r))
		var island := r - float(rg[3]) * 0.5 - 1.0
		if r < 9.0 or r > 45.0 or spread > r * 0.3 or island < 2.5:
			continue
		var y := Terrain.ground(c.x, c.y)
		for k in 4:
			var dir := Vector2.from_angle(k * PI * 0.5 + 0.4)
			var q := c + dir * island
			_prop_add(out, "chevron_board", Transform3D(Basis(Vector3.UP, atan2(dir.x, dir.y)), Vector3(q.x, y, q.y)))
	if out.is_empty():
		return null
	var root := Node3D.new()
	root.name = "StreetFurniture"
	for gk in out:
		var list: Array = out[gk]
		var mid := Vector3((gk[1].x + 0.5) * 250.0, 0.0, (gk[1].y + 0.5) * 250.0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = prop_mesh[gk[0]]
		mm.instance_count = list.size()
		for n in list.size():
			var xf: Transform3D = list[n]
			xf.origin -= mid
			mm.set_instance_transform(n, xf)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = mid
		mmi.visibility_range_end = PROP_RANGE.get(gk[0], 200.0)
		mmi.visibility_range_end_margin = 20.0
		if gk[0] != "bus_shelter":
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mmi)
	return root


static func _prop_add(out: Dictionary, model: String, xf: Transform3D) -> void:
	if not prop_mesh.has(model):
		return
	var gk := [model, Vector2i(floori(xf.origin.x / 250.0), floori(xf.origin.z / 250.0))]
	if not out.has(gk):
		out[gk] = []
	out[gk].append(xf)


## Not on another road's carriageway (junction mouths, slip roads).
static func _prop_clear(q: Vector2, own: int, segs: PackedFloat32Array, roads: Array, grid: Dictionary) -> bool:
	var S := TileBuilder.SEG
	var cx := floori(q.x / 40.0)
	var cz := floori(q.y / 40.0)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var k := Vector2i(cx + dx, cz + dz)
			if not grid.has(k):
				continue
			for si in grid[k]:
				var o := int(si) * S
				var ri := int(segs[o + 4])
				var w: float = float(roads[ri][3])
				var c := Geometry2D.get_closest_point_to_segment(q, Vector2(segs[o], segs[o + 1]), Vector2(segs[o + 2], segs[o + 3]))
				var lim := w * 0.5 + (0.4 if ri == own else 2.0)
				if q.distance_to(c) < lim:
					return false
	return true
