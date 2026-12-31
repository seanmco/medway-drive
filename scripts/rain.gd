extends Node
## Rain, wet roads and what they mirror, in the running game (2.7.0). In play the weather changes by itself
## (weather_plan.gd says when, and holds every number). Tests, autotest, picture and timing runs stay dry. By hand:
## (F9 only with --test-keys after "--", or started with the editor's play button; players do not have it)
##   F9              dry -> light -> normal -> heavy -> by itself again; with Shift it comes slowly. F9 wins over the plan
##   --weather       by itself in any run; --weather=7 always the same weather
##   --rain=0.6      from the start (0.3 light, 0.6 normal, 1 heavy)
## Settings, Weather, "Always dry" (keep_dry): the plan goes on without rain, with clear and cloudy skies.
## While it is dry nothing of it exists: no pictures, no copies of houses, no work in any frame. When it is dry again and the
## last puddle has gone, everything is taken away.
##
## weather.gd gives rain, wet, puddles and cloud; rain_fall.gd the drops; rain_cover.gd where no rain falls; wet_mirror.gd
## what wet roads mirror. This node feeds them: the tiles near the camera, the cars with their lamps, the ground.
## main.gd makes it last in _setup_world(), so it runs after the camera, the sun and the lamps of the same frame.

const Layers := preload("res://scripts/layers.gd")
const Weather := preload("res://scripts/weather.gd")
const WetMirror := preload("res://scripts/wet_mirror.gd")
const RainFall := preload("res://scripts/rain_fall.gd")
const RainCover := preload("res://scripts/rain_cover.gd")
const Plan := preload("res://scripts/weather_plan.gd")
const PlaySettings := preload("res://scripts/play_settings.gd")
const SOUND := "res://scripts/rain_sound.gd"      # used if it is there: set_rain(strength, wetness, speed, inside_car, sheltered)

const STEPS := [0.0, 0.3, 0.6, 1.0]
const NAMES := ["dry", "light rain", "rain", "heavy rain"]
const TAKE := 380.0                 # tiles nearer than this are copied for the mirror and the cover ...
const LEAVE := 620.0                # ... and let go beyond this
const CARS := 10                    # nearest cars that mirror, spray and carry drops
const PUFFS := 12                   # of spray behind each car
const REHEARSAL := 12               # frames at least: the first rain would cost a jerk, so everything is drawn once while loading
const REHEARSAL_MS := 3000          # and never longer than this
const BEADS := 11.0                 # m: drops on cars nearer than this

# right tail lamp of each modelled car, seen in the body's own space with its front at +z (measured from the models: reading
# them back from the graphics card in the game costs a jerk). A new car without a row gets a place from its size
const TAILS := {
	"hatch": Vector3(0.619, 0.706, -1.856), "civic": Vector3(0.463, 0.676, -2.193), "fiesta": Vector3(0.622, 0.708, -1.862),
	"golf": Vector3(0.742, 0.766, -2.04), "wedge": Vector3(0.5, 0.72, -2.274), "gt": Vector3(0.521, 0.777, -2.239),
	"van": Vector3(0.867, 1.353, -2.569), "suv": Vector3(0.72, 1.283, -1.958), "estate": Vector3(0.672, 0.681, -2.265),
	"hothatch": Vector3(0.58, 0.822, -1.932), "coupe": Vector3(0.698, 0.816, -2.105), "saloon": Vector3(0.667, 0.71, -2.04),
	"pickup": Vector3(0.737, 0.807, -2.496), "city": Vector3(0.609, 0.686, -1.656), "tuner": Vector3(0.559, 0.811, -2.194),
	"mini": Vector3(0.438, 0.605, -1.451), "smallvan": Vector3(0.807, 1.118, -2.099), "executive": Vector3(0.703, 0.694, -2.389),
	"police": Vector3(0.645, 0.621, -2.27),
}

var game: Node = null
var weather := Weather.new()
var on := false                     # wet things exist: drops, mirror, cover
var grey := false                   # the sky and the light are touched (also when only cloudy)
var plan := Plan.new()
var auto := false                   # the plan rules
var may_auto := false               # this is a real game, or --weather was given
var sound: Node = null
var sheltered := 0.0                # the listener: 0 open sky, 0.5 under a bridge, 1 in a tunnel or indoors
var _shelter_t := 0.0
var _keep: Array = []               # the shaders, or each new rain would compile them again
var _rehearsal := 0                 # frames of it so far; -1: done
var _rehearsal_from := 0            # ms
var _mine := false                  # the rehearsal made the wet things, so it takes them away again
var test_keys := false              # F9 works
var _seed := 0
var _was_playing := false
var _loaded := false                # a saved game has just brought its own weather
var _haze := 1.0                    # 1 outdoors, 0 deep in a tunnel: no grey haze there
var mirror: WetMirror = null
var cover: RainCover = null
var fall: RainFall = null
var last_us := 0
var worst_us := 0
var _spray: MultiMeshInstance3D = null
var _beads: ShaderMaterial = null
var _beaded := {}                   # MeshInstance3D -> true
var _tiles := {}                    # tile's node -> {models, copies: [nodes]}
var _todo: Array = []               # [what, mesh node, tile's node, ground] still to be copied
var _clock := 0.0
var _look := 0.0
var _fog := Vector2(-1, -1)         # what was last written, to see when the graphics settings write their own
var _dry_fog := Vector2.ZERO
var _moon_spec := 0.5
var _sun_spec := 0.5
var _plane := Vector3.ZERO          # ground round the camera: height at the camera, slope along x and z
var _under := {}                    # car -> under a roof (one looked at a frame)
var _ray_i := 0
static var _lamps_of := {}          # style and front -> [head lamps, tail lamps], places on the body


func setup(g: Node) -> void:
	game = g
	test_keys = keys_wanted(OS.get_cmdline_user_args(), EngineDebugger.is_active())
	var seed_ := 0
	may_auto = get_tree().get_script() == null and not game.autotest and DisplayServer.get_name() != "headless"
	for a in OS.get_cmdline_user_args():
		if not (a.begins_with("--quality=") or a.begins_with("--hour=") or a == "--test-keys"): may_auto = false      # a test, picture or timing run
	for a in OS.get_cmdline_user_args():
		if a == "--weather" or a.begins_with("--weather="):
			may_auto = true
			seed_ = int(a.substr(10))
	_seed = seed_
	auto = may_auto                 # the plan starts with the game (new_game), not behind the menu
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rain="):
			auto = false
			now(clampf(float(a.substr(7)), 0.0, 1.0))


## Weather by hand is for trying only. (Not OS.has_feature("editor"): that is also true wherever Godot itself runs the project.)
static func keys_wanted(args: PackedStringArray, from_editor: bool) -> bool:
	return from_editor or args.has("--test-keys")


## Let the plan rule. The first part is there at once if the game has not begun, else it comes slowly.
func by_itself(seed_ := 0) -> void:
	auto = true
	_loaded = false
	plan.start(seed_)
	print("WEATHER by itself, seed %d, first %s for %.0f s" % [plan.rng.seed, plan.kind, plan.left])
	_follow(not game.playing)


## A new game or story: dry and clear, whatever the last one was like. (Rain set by hand stays.)
func new_game() -> void:
	if not auto: return
	_end()
	plan.start(_seed)
	print("WEATHER by itself, seed %d, first %s for %.0f s" % [plan.rng.seed, plan.kind, plan.left])
	_was_playing = true


## The player's setting. Rain that is falling ends as rain does: the drops within a minute, the wet road after some minutes.
## The rehearsal behind the first loading screen runs all the same, so that rain costs no jerk when it is allowed again.
func keep_dry(yes: bool) -> void:
	plan.dry = yes
	if not yes or not game.playing: return
	if not auto:                    # rain by hand (a test)
		if weather.target > 0.0: slowly(0.0)
	elif plan.end_rain(): _follow()


func _follow(at_once := false) -> void:
	var r: float = Plan.RAIN[plan.kind]
	var g: float = Plan.GREY[plan.kind]
	if r > 0.0 or g > 0.0: _begin_grey()
	if at_once:
		if r > 0.0: _begin()
		weather.jump(r, g)
	else:
		weather.target = r
		weather.grey = g


## For the saved game (savegame.gd). A run without weather of its own saves none and takes none.
func to_save() -> Dictionary:
	if not may_auto: return {}
	var d := plan.to_save()
	d.merge({"rain": weather.rain, "wet": weather.wet, "pools": weather.pools, "cloud": weather.cloud})
	return d


## The weather as it was. A save without weather (older games) starts dry and clear, as before.
func from_save(d: Dictionary) -> void:
	if not may_auto: return
	auto = true
	_loaded = true
	_mine = false                   # what is wet now is the save's, no rehearsal may dry it
	if not plan.from_save(d): plan.start(_seed)
	if plan.dry: plan.end_rain()
	_follow(true)
	if plan.dry: return             # always dry: nor is the road still wet from the saved rain
	if d.get("kind", "") == "": return
	if maxf(float(d.wet), float(d.pools)) > 0.0: _begin()
	if float(d.cloud) > 0.0: _begin_grey()
	weather.rain = clampf(float(d.rain), 0.0, 1.0)
	weather.wet = clampf(float(d.wet), 0.0, 1.0)
	weather.pools = clampf(float(d.pools), 0.0, 1.0)
	weather.cloud = clampf(float(d.cloud), 0.0, 1.0)
	weather.send()


func _unhandled_key_input(e: InputEvent) -> void:
	if not test_keys: return
	var k := e as InputEventKey
	if k == null or not k.pressed or k.echo or k.physical_keycode != KEY_F9 or not game.playing: return
	var i := 0
	for j in STEPS.size():
		if weather.target >= STEPS[j] - 0.05: i = j
	if auto: i = 0
	elif i == STEPS.size() - 1 and may_auto:
		by_itself()
		game._message("Test: weather by itself (F9)")
		return
	auto = false
	i = (i + 1) % STEPS.size()
	if k.shift_pressed: slowly(STEPS[i])
	else: now(STEPS[i])
	game._message("Test: %s%s (F9)" % [NAMES[i], ", coming slowly" if k.shift_pressed else ""])


## This much rain at once, with roads and puddles to match.
func now(x: float) -> void:
	if x > 0.0: _begin()
	weather.jump(x)
	if x <= 0.0: _end()


## The weather turns by itself: clouds first, then the rain; roads dry for minutes afterwards.
func slowly(x: float) -> void:
	if x > 0.0: _begin()
	weather.target = x
	weather.grey = 0.0


## Behind the loading screen everything wet is made and drawn once and, if it is dry, taken away again.
func _rehearse() -> void:
	_rehearsal += 1
	if _rehearsal == 1:
		_rehearsal_from = Time.get_ticks_msec()
		game._snap_camera()         # to the car: it is what drops and spray are drawn on
		if not on:
			_mine = true
			_begin()
	if _mine:
		weather.wet = 0.3
		weather.rain = 0.1
	var late: bool = Time.get_ticks_msec() - _rehearsal_from > REHEARSAL_MS or not game.waiting_spawn
	if not late and (_rehearsal < REHEARSAL or not _todo.is_empty()): return
	_rehearsal = -1
	if not _mine: return
	_mine = false
	var g: float = weather.grey
	weather.jump(0.0, g)
	if g > 0.0: _end_wet()
	else: _end()


## main.gd asks when all else is loaded and holds the loading screen until this says true.
func rehearsed() -> bool:
	if not may_auto or _rehearsal < 0: return true
	if _rehearsal == 0: _rehearse()
	return _rehearsal < 0


func _begin_grey() -> void:
	if grey: return
	grey = true
	_fog = Vector2(-1, -1)
	_moon_spec = game.daynight.moon.light_specular
	_sun_spec = game.sun.light_specular


func _begin() -> void:
	_begin_grey()
	if on: return
	on = true
	if _keep.is_empty():
		for n in ["mirror_wall", "mirror_house", "mirror_card", "mirror_block", "mirror_soft", "cover_height", "rain_drop", "rain_splash", "wheel_spray", "rain_beads", "mirror_fuel"]:
			if ResourceLoader.exists("res://shaders/%s.gdshader" % n): _keep.append(load("res://shaders/%s.gdshader" % n))
	if sound == null and ResourceLoader.exists(SOUND):
		sound = load(SOUND).new()
		add_child(sound)
		if sound.has_method("setup"): sound.setup(game)
	mirror = WetMirror.new()
	cover = RainCover.new()
	fall = RainFall.new()
	add_child(cover)
	add_child(mirror)
	game.add_child(fall)
	_spray = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mm.mesh = q
	mm.instance_count = CARS * PUFFS
	mm.visible_instance_count = 0
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/wheel_spray.gdshader")
	_spray.multimesh = mm
	_spray.material_override = m
	_spray.custom_aabb = AABB(Vector3.ONE * -1e5, Vector3.ONE * 2e5)
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(_spray)
	_beads = ShaderMaterial.new()
	_beads.shader = load("res://shaders/rain_beads.gdshader")
	game.daynight.lamps.list_changed.connect(_lamps_changed)
	_lamps_changed()
	_look = 0.0


func _end() -> void:
	weather.jump(0.0)
	_end_wet()
	if not grey: return
	grey = false
	game.daynight.moon.light_specular = _moon_spec
	game.sun.light_specular = _sun_spec
	if _fog.x >= 0.0 and is_equal_approx(game.env.fog_depth_begin, _fog.x):
		game.env.fog_depth_begin = _dry_fog.x
		game.env.fog_depth_end = _dry_fog.y
	if game.playing: game.env.ssr_enabled = _reflections()


func _end_wet() -> void:
	if not on: return
	on = false
	if sound != null: sound.set_rain(0.0, 0.0, 0.0, false, 0.0)
	if game.daynight.lamps.list_changed.is_connected(_lamps_changed): game.daynight.lamps.list_changed.disconnect(_lamps_changed)
	for n in _tiles.keys(): _drop(n)
	_tiles.clear()
	_todo.clear()
	for mi in _beaded.keys():
		if is_instance_valid(mi): mi.material_overlay = null
	_beaded.clear()
	_under.clear()
	for p in ["wet_sharp", "wet_soft", "rain_cover_map"]: RenderingServer.global_shader_parameter_set(p, null)
	RenderingServer.global_shader_parameter_set("rain_cover_rect", Vector4.ZERO)
	for n: Node in [mirror, cover, fall, _spray]: n.queue_free()
	mirror = null
	cover = null
	fall = null
	_spray = null
	game.daynight.lamps.wet = 0.0


func _exit_tree() -> void:
	for p in ["wet_sharp", "wet_soft", "rain_cover_map"]: RenderingServer.global_shader_parameter_set(p, null)


func _process(dt: float) -> void:
	if game.playing != _was_playing:
		_was_playing = game.playing
		if auto and not game.playing: _end()                 # back in the menu: its picture stays dry
		elif auto and not _loaded: new_game()
	if game.playing: _loaded = false
	if auto and game.playing and not game.waiting_spawn and plan.tick(dt): _follow()
	if _rehearsal > 0: _rehearse()
	if not grey: return
	var u0 := Time.get_ticks_usec()
	_clock += dt
	weather.update(dt)
	var dried: bool = weather.target <= 0.0 and weather.rain <= 0.0 and weather.wet <= 0.0 and weather.pools <= 0.0
	if dried and weather.grey <= 0.0 and weather.cloud <= 0.0:
		_end()
		return
	_sky(dt)
	if dried:
		_end_wet()
		return
	if not on:
		if weather.cloud < 0.3: return      # the first clouds draw in; the wet things are made ready before the first drop
		_begin()
	var cam: Camera3D = game.get_viewport().get_camera_3d()
	var outside: bool = cam != null and (game.interiors == null or game.interiors.is_inside() == "")
	fall.amount = weather.rain if outside and not game.aerial else 0.0
	if sound != null and cam != null and _rehearsal <= 0: _sound(cam)      # silent behind the loading screen
	_spray.visible = outside and not game.aerial
	if outside and game.aerial:      # from high above: no drops, and only the sky in the mirror
		fall.visible = false
		mirror.update(cam, weather.wet, _clock)
		return
	if not outside:
		fall.visible = false
		mirror.update(cam, 0.0, _clock)
		return
	var at := cam.global_position
	game.daynight.lamps.wet = weather.wet
	_look -= dt
	if _look <= 0.0:
		_look = 0.25
		_find_tiles(at)
	_copy_some()
	var q := clampi(game.quality, 0, 3)
	if mirror.quality != q: mirror.quality = q
	fall.quality = q
	var night: float = game.daynight.night
	# by day the road gives back the sky (as estuary.gdshader draws it near the horizon) and paler walls; at night nothing but lights
	var dusk: float = game.daynight.dusk
	var sky := Color(0.50, 0.58, 0.65).lerp(Color(0.62, 0.48, 0.38), dusk * 0.6).lerp(Color(0.38, 0.41, 0.44), weather.cloud) * (1.0 - night)
	mirror.sky = Color(sky.r, sky.g, sky.b)
	mirror.day = Color(0.30, 0.315, 0.33).lerp(Color(0.006, 0.007, 0.010), night)
	_cars(cam)
	cover.update(at)
	mirror.update(cam, weather.wet, _clock)
	_ground(at)
	fall.update(at, _plane, _clock, dt)
	last_us = Time.get_ticks_usec() - u0
	worst_us = maxi(worst_us, last_us)


func _sound(cam: Camera3D) -> void:
	var driving: bool = game.car_entry != null and game.car_entry.driving() and is_instance_valid(game.car)
	sound.set_rain(weather.rain, weather.wet, game.car.linear_velocity.length() if driving else 0.0, driving and game.cam_mode == 1, sheltered)


## Rays up and slanting up all round: a street is open above; under a bridge the sky is still seen along the road, in a tunnel nowhere.
func _shelter(at: Vector3) -> float:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(at, at + Vector3.UP * 30.0, Layers.WORLD | Layers.TERRAIN)
	if space.intersect_ray(q).is_empty(): return 0.0
	var free := 0
	for i in 8:
		q.to = at + Vector3(sin(i * PI / 4.0), 0.35, cos(i * PI / 4.0)) * 45.0
		if space.intersect_ray(q).is_empty(): free += 1
	return 1.0 - 0.5 * clampf(free / 3.0, 0.0, 1.0)


# ---------- light, haze, reflections ----------

## Screen reflections as the preset and the player's own setting want them, on a dry road.
func _reflections() -> bool:
	var pick := PlaySettings._pick("reflections")
	return pick == 2 if pick > 0 else bool(game.QUALITY[clampi(game.quality, 0, 3)][7])


func _sky(dt: float) -> void:
	# (a look at what is above the camera, a few times a second)
	_shelter_t -= dt
	var cam: Camera3D = game.get_viewport().get_camera_3d()
	if _shelter_t <= 0.0 and cam != null:
		_shelter_t = 0.2
		sheltered = 1.0 if game.interiors != null and game.interiors.is_inside() != "" else 0.0 if game.aerial else _shelter(cam.global_position)
	_haze = move_toward(_haze, 1.0 - smoothstep(0.6, 1.0, sheltered), dt * 0.7)
	# (daynight.gd writes the sun and the moon anew each frame)
	game.sun.light_energy *= weather.sun_k()
	game.daynight.moon.light_energy *= weather.moon_k()
	game.daynight.moon.light_specular = _moon_spec * (1.0 - weather.cloud)      # behind the clouds it does not glint in puddles
	game.sun.light_specular = _sun_spec * (1.0 - weather.cloud)
	var env: Environment = game.env
	# haze and light by day: the blue and the evening's orange go out of it (at night it is dark enough as it is)
	var day: float = weather.cloud * (1.0 - game.daynight.night)
	env.fog_light_color = env.fog_light_color.lerp(Color(0.50, 0.53, 0.56).lerp(Color(0.36, 0.35, 0.36), game.daynight.dusk), day * 0.85 * _haze)
	game.sun.light_color = game.sun.light_color.lerp(Color(0.86, 0.90, 0.95), day * 0.8)
	if game.aerial:
		_fog = Vector2(-1, -1)       # the view from above sets its own haze for its height; leaving it sets the preset's again
	else:
		if not (is_equal_approx(env.fog_depth_begin, _fog.x) and is_equal_approx(env.fog_depth_end, _fog.y)):
			_dry_fog = Vector2(env.fog_depth_begin, env.fog_depth_end)      # the settings have written their own
		_fog = _dry_fog.lerp(Vector2(weather.fog_begin(_dry_fog.x), minf(weather.fog_end(_dry_fog.y), _dry_fog.y)), _haze)
		env.fog_depth_begin = _fog.x
		env.fog_depth_end = _fog.y
	# High: the mirror picture does what the screen reflections do on the wet road, for less. Ultra keeps both
	# (worked out anew, never read back: a step down to Medium would look like our own switching off). The menu keeps its own
	if game.playing:
		var ssr := _reflections() and not (int(game.quality) == 2 and weather.wet > 0.02)
		if env.ssr_enabled != ssr: env.ssr_enabled = ssr


func _lamps_changed() -> void:
	var lamps = game.daynight.lamps
	var list: Array = []
	var c: Vector2 = lamps._org + Vector2.ONE * 512.0
	if absf(c.x) < 1e8:
		for i in lamps.around(Vector3(c.x, 0, c.y), 300.0): list.append(lamps._near[i])
	mirror.set_lamps(list)


# ---------- tiles ----------

func _find_tiles(at: Vector3) -> void:
	for n in _tiles.keys():
		var r: Dictionary = _tiles[n]
		if game._rect_dist(r.i, r.j, at) > LEAVE: _drop(n)
	if game.attach_head < game.attach_queue.size(): return      # a tile is still being put together
	for key: String in game.tiles:
		var t: Dictionary = game.tiles[key]
		if t.get("state", "") != "ready" or not t.has("node"): continue
		var node: Node3D = t.node
		var i: int = t.get("i", 0)
		var j: int = t.get("j", 0)
		if not is_instance_valid(node) or not node.is_inside_tree() or t.has("keep") or game._rect_dist(i, j, at) > TAKE: continue
		if not _tiles.has(node):
			_tiles[node] = {"i": i, "j": j, "models": false, "copies": []}
			node.tree_exiting.connect(_drop.bind(node), CONNECT_ONE_SHOT)
			_scan_tile(node)
		if not _tiles[node].models:
			var m := node.get_node_or_null(^"Models")
			if m != null:
				_tiles[node].models = true
				_todo.push_front(["look", m, node, 0.0])


func _drop(node: Node) -> void:
	if not _tiles.has(node): return
	for c in _tiles[node].copies:
		if is_instance_valid(c): (c as Node).queue_free()
	_tiles.erase(node)
	if is_instance_valid(node) and node.tree_exiting.is_connected(_drop.bind(node)): node.tree_exiting.disconnect(_drop.bind(node))
	if cover != null: cover.refresh()


func _scan_tile(node: Node3D) -> void:
	for ch in node.get_children():
		if ch.name == &"Houses":
			for h in ch.get_children():
				var mm := h as MultiMeshInstance3D
				if mm != null and mm.visibility_range_begin > 0.0: _todo.append(["houses", mm, node, 0.0])
			continue
		var mi := ch as MeshInstance3D
		if mi == null or mi.mesh == null or mi.name == &"BuildingsFar" or mi.mesh.get_surface_count() == 0: continue
		var m := mi.mesh.surface_get_material(0)
		if m == game.wall_mat: _todo.append(["wall", mi, node, 0.0])
		elif m == game.tiles_mat or m == game.works_mat or m == game.tube_mat: _todo.append(["roof", mi, node, 0.0])


## The hand-made streets, landmarks and bridges of a tile.
func _scan_models(models: Node, node: Node3D) -> void:
	for ch in models.find_children("*", "MeshInstance3D", true, false):
		if String(ch.get_parent().name).begins_with("Fuel_"):      # a fuel station: its middle model in the mirror, its far one keeps rain off
			if ch.name == &"Mid": _todo.append(["station", ch, node, (ch.get_parent() as Node3D).global_position.y])
			elif ch.name == &"Far": _todo.append(["roof", ch, node, 0.0])
			continue
		_todo.append(["mesh", ch, node, 0.0])


func _scan_mesh(mi: MeshInstance3D, node: Node3D) -> void:
	if mi.mesh == null or mi.mesh.get_surface_count() == 0 or not mi.is_visible_in_tree() or mi.skin != null: return
	var box: AABB = mi.global_transform * mi.get_aabb()
	if box.size.y < 1.5 or maxf(box.size.x, box.size.z) < 2.0 or _see_through(mi): return
	var c := box.get_center()
	var g := Terrain.ground(c.x, c.z)
	var road: Dictionary = game.nearest_road(Vector2(c.x, c.z), 1, false, g)
	if not road.is_empty() and road.d < float(road.road[3]) * 0.5 + 3.0 and road.h > g and road.h < box.end.y: g = road.h
	_todo.append(["model", mi, node, g])
	if mi.visibility_range_begin <= 0.0 and minf(box.size.x, box.size.z) > 1.5: _todo.append(["roof", mi, node, 0.0])


static func _see_through(mi: MeshInstance3D) -> bool:
	for s in mi.mesh.get_surface_count():
		var m := mi.get_active_material(s)
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return true
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.ends_with("foliage.gdshader"): return true
		if m is ShaderMaterial and (m as ShaderMaterial).shader != null and (m as ShaderMaterial).shader.resource_path.begins_with("res://kit/"): return true
	return false


## A few copies a frame. They share their meshes with the tile: no memory but the nodes.
func _copy_some() -> void:
	var t0 := Time.get_ticks_usec()
	var most := 60000 if game.waiting_spawn else 700
	while not _todo.is_empty() and Time.get_ticks_usec() - t0 < most:
		var e: Array = _todo.pop_back()
		if not _tiles.has(e[2]) or not is_instance_valid(e[1]) or not (e[1] as Node).is_inside_tree(): continue
		var c: Array = _tiles[e[2]].copies
		match e[0]:
			"look": _scan_models(e[1], e[2])
			"mesh": _scan_mesh(e[1], e[2])
			"wall": c.append(mirror.add_wall(e[1].mesh, e[1].global_transform))
			"model": c.append(mirror.add_model(e[1], e[3]))
			"station": c.append(mirror.add_station(e[1], e[3]))
			"roof": c.append(cover.add(e[1].mesh, e[1].global_transform))
			"houses":
				c.append(mirror.add_houses(e[1]))
				c.append(cover.add_houses(e[1]))


# ---------- the ground round the camera, for the splashes ----------

func _down(space: PhysicsDirectSpaceState3D, p: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(p, p + Vector3.DOWN * 30.0, Layers.WORLD | Layers.TERRAIN)
	var hit := space.intersect_ray(q)
	return hit.position.y if not hit.is_empty() else NAN


func _ground(at: Vector3) -> void:
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var y := _down(space, at)
	if is_nan(y): y = Terrain.ground(at.x, at.z)
	var gx := _down(space, at + Vector3(5, 0.5, 0)) - y
	var gz := _down(space, at + Vector3(0, 0.5, 5)) - y
	if is_nan(gx) or absf(gx) > 1.2: gx = 0.0
	if is_nan(gz) or absf(gz) > 1.2: gz = 0.0
	_plane = Vector3(y, gx / 5.0, gz / 5.0)


# ---------- cars ----------

## [head lamps, tail lamps] of a car body, in the body's own space.
static func lamp_places(parts: Dictionary) -> Array:
	var key := "%s %s" % [parts.get("style", ""), parts.get("front", 1.0)]
	if _lamps_of.has(key): return _lamps_of[key]
	var tails := PackedVector3Array()
	if parts.get("glb", false):
		var st: Dictionary = CarModel.spec(String(parts.style))
		var p: Vector3 = TAILS.get(String(parts.style), Vector3(float(st.get("hw", 0.87)) * 0.75, 0.75, 0.05 - float(st.get("len", 4.2)) * 0.5))
		p.z *= float(parts.front)
		tails = PackedVector3Array([Vector3(-p.x, p.y, p.z), p])
	else:
		for t in parts.get("tail_mis", []): tails.append((t as Node3D).position)
	var out := [parts.get("lamps", PackedVector3Array()), tails]
	_lamps_of[key] = out
	return out


func _cars(cam: Camera3D) -> void:
	var at := cam.global_position
	var near: Array = []             # [distance, node, parts, velocity, wheels' foot]
	for c in game.traffic.cars:
		if not is_instance_valid(c) or not c.visible: continue
		var d: float = c.global_position.distance_to(at)
		if d < 120.0: near.append([d, c.get_instance_id(), c, c.parts])
	if is_instance_valid(game.car) and game.car.visible: near.append([game.car.global_position.distance_to(at), 0, game.car, game.car._parts])
	near.sort()
	if near.size() > CARS: near.resize(CARS)
	var lights: Array = []
	var blocks: Array = []
	var mm := _spray.multimesh
	var puffs := 0
	var beaded := {}
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	_ray_i += 1
	for n in near.size():
		var c: Node3D = near[n][2]
		var parts: Dictionary = near[n][3]
		if parts.is_empty() or not is_instance_valid(parts.get("root")): continue
		var body: Node3D = parts.root
		var xf := body.global_transform
		var st: Dictionary = CarModel.spec(String(parts.style))
		var foot := c.global_position.y
		if not (c.wheels as Array).is_empty():
			var w: Node3D = c.wheels[0]
			foot = w.global_position.y - (float(c.wheel_r) if c is TrafficCar else float((w as VehicleWheel3D).wheel_radius))
		var fwd := (xf.basis.z * float(parts.front)).normalized()
		# lamps: as bright as the car shows them now
		var pl := lamp_places(parts)
		var to := (at - xf.origin).normalized()
		var tail: float = parts.tail.emission_energy_multiplier * 4.0 * smoothstep(-0.1, 0.4, -to.dot(fwd))
		var head: float = parts.head.emission_energy_multiplier * 10.4 * smoothstep(-0.1, 0.4, to.dot(fwd))
		if head > 0.05:
			for p: Vector3 in pl[0]:
				var w := xf * p + fwd * 0.05
				lights.append([w, w.y - foot, Vector3(1.0, 0.86, 0.66) * head, Vector2(0.24, 0.16)])
		if tail > 0.05:
			for p: Vector3 in pl[1]:
				var w := xf * p - fwd * 0.05
				lights.append([w, w.y - foot, Vector3(1.0, 0.03, 0.015) * tail, Vector2(0.26, 0.15)])
		var size := Vector3(float(st.get("hw", 0.87)) * 2.0, 1.35, float(st.get("len", 4.2)) - 0.1)
		blocks.append([Transform3D(xf.basis.orthonormalized() * Basis.from_scale(size), Vector3(xf.origin.x, foot + 0.15 + size.y * 0.5, xf.origin.z)), foot])
		# under a bridge or in a tunnel there is no spray (one car is looked at each frame)
		if n == _ray_i % near.size() or not _under.has(near[n][1]):
			var q := PhysicsRayQueryParameters3D.create(xf.origin + Vector3.UP * 2.5, xf.origin + Vector3.UP * 25.0, Layers.WORLD | Layers.TERRAIN)
			_under[near[n][1]] = not space.intersect_ray(q).is_empty()
		var v: Vector3 = (fwd * float(c.speed)) if c is TrafficCar else c.linear_velocity
		var spd := v.length()
		var k := weather.wet * smoothstep(5.0, 22.0, spd) * (0.45 + 0.55 * weather.rain)
		if k > 0.02 and near[n][0] < 90.0 and not _under[near[n][1]]:
			var back := -v / spd
			var side := fwd.cross(Vector3.UP)
			var axle := Vector3(xf.origin.x, foot, xf.origin.z) - fwd * (size.z * 0.5 - 0.45)
			for i in PUFFS:
				var id := fposmod(i * 0.618 + n * 0.37, 1.0)
				var a := fposmod(_clock / 0.5 + float(i) / PUFFS, 1.0)
				var p := axle + side * (size.x * 0.42 * (1.0 if i % 2 == 0 else -1.0) + (id - 0.5) * 0.3) + back * (0.35 + spd * 0.32 * a) + Vector3.UP * (0.18 + a * (0.25 + 0.022 * spd) * (0.6 + 0.8 * id))
				mm.set_instance_transform(puffs, Transform3D(Basis.from_scale(Vector3.ONE * (0.22 + a * (0.35 + 0.014 * spd))), p))
				mm.set_instance_custom_data(puffs, Color(k * 0.6 * (1.0 - a) * smoothstep(0.0, 0.12, a), clampf(parts.tail.emission_energy_multiplier * 0.5, 0.0, 1.0) * (1.0 - a), id, p.y - foot))
				puffs += 1
		if near[n][0] < BEADS and weather.wet > 0.05 and c is not TrafficCar or near[n][0] < BEADS and body.visible and weather.wet > 0.05:
			for mi in [parts.get("shell_mi"), parts.get("glass_mi"), parts.get("roof_mi")] + (parts.get("door_mis", []) as Array):
				if mi != null and is_instance_valid(mi): beaded[mi] = true
	if _rehearsal > 0:      # one of each, hardly to be seen, so that it has been drawn
		var p := cam.global_position - cam.global_basis.z * 6.0
		if puffs == 0:
			mm.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * 0.3), p))
			mm.set_instance_custom_data(0, Color(0.02, 0.0, 0.5, 0.5))
			puffs = 1
		if lights.is_empty(): lights.append([p, 0.5, Vector3.ONE * 0.05, Vector2(0.2, 0.2)])
	mm.visible_instance_count = puffs
	mirror.set_lights(lights)
	mirror.set_blocks(blocks)
	if _under.size() > 60: _under.clear()
	for mi in _beaded.keys():
		if not beaded.has(mi) and is_instance_valid(mi): mi.material_overlay = null
	for mi in beaded:
		if not _beaded.has(mi) and mi.material_overlay == null: mi.material_overlay = _beads
	_beaded = beaded
	# no rain inside the player's car
	if is_instance_valid(game.car) and game.car.visible and not (game.car._parts as Dictionary).is_empty():
		var st: Dictionary = CarModel.spec(String(game.car._parts.style))
		var b: Transform3D = (game.car._parts.root as Node3D).global_transform.orthonormalized()
		fall.keep_out(b, Vector3(float(st.get("hw", 0.87)), 1.75, float(st.get("len", 4.2)) * 0.5))
	else:
		fall.keep_out(Transform3D.IDENTITY, Vector3.ZERO)
