extends Node
## What the player's settings do in the game itself (docs/PLAN_2_2_OPEN_WORLD.md section 13): camera, speed units, driving
## help, gears, mouse and stick speed, vibration, subtitles, colours, text size, hold or press, and the graphics choices
## that go over a preset. The settings screen (menu_settings.gd) only calls put(); the game reads the static values here.
##
## With every value standard the game is as it was in 2.2.0: each factor is 1, each addition 0, and this node does nothing
## in any frame. The values are kept in user://settings.cfg beside the older ones; a file without them means standard, and
## an older release ignores them, so the file's version stays as it is.
##
## main.gd: PlaySettings.after_quality(self) at the end of _apply_quality(), and one node made at the end of _ready().

const Settings = preload("res://scripts/settings.gd")
const FrameLimit = preload("res://scripts/frame_limit.gd")

## name -> [section, key, standard value]
const ALL := {
	"cam_far": ["gameplay", "cam_distance", 1.0],
	"cam_high": ["gameplay", "cam_height", 1.0],
	"fov": ["gameplay", "fov", 0.0],
	"shake": ["gameplay", "cam_shake", 0.0],
	"kmh": ["gameplay", "kmh", false],
	"driving_help": ["gameplay", "driving_help", 1],
	"manual": ["gameplay", "manual_gears", false],
	"mouse_speed": ["controls", "mouse_speed", 1.0],
	"stick_speed": ["controls", "stick_speed", 1.0],
	"rumble": ["controls", "rumble", 0.0],
	"sprint_press": ["controls", "sprint_press", false],
	"aim_press": ["controls", "aim_press", false],
	"sub_back": ["story", "subtitle_back", 0],
	"colours": ["accessibility", "colours", 0],
	"big_text": ["accessibility", "big_text", 0],
	"trees": ["graphics", "trees", 1],
}

static var cam_far := 1.0           # times the distance behind the car or the walker
static var cam_high := 1.0          # times the height over the car
static var fov := 0.0               # degrees added to the view
static var shake := 0.0             # 0..1
static var kmh := false
static var driving_help := 1        # 0 less, 1 standard, 2 more
static var manual := false          # the player changes gear
static var mouse_speed := 1.0
static var stick_speed := 1.0
static var rumble := 0.0            # 0..1
static var sprint_press := false    # press once to sprint, not hold
static var aim_press := false
static var sub_back := 0            # 0 none, 1 light, 2 dark
static var colours := 0             # 0 as they are, 1 red-weak, 2 green-weak, 3 blue-weak
static var big_text := 0            # index into TEXT_K
static var trees := 1               # index into TREES

## What driving help multiplies in car.gd, by driving_help: how hard the car is held from sliding sideways, how much it
## resists being spun, and how far the wheels may turn at speed.
const HOLD := [0.45, 1.0, 1.7]
const STEADY := [0.35, 1.0, 2.2]
const LOCK := [1.25, 1.0, 0.85]
## m up to which a tree has all its leaves, and up to which it is drawn at all. The middle one is 2.2.0's.
const TREES := [[220.0, 1000.0], [420.0, 1700.0], [700.0, 2600.0]]
const TEXT_K := [1.0, 1.2, 1.45, 1.8]
const MENU_TEXT_K := [1.0, 1.1, 1.18, 1.25]
const AA := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X]

static var _ui_k := 1.0             # how much larger than drawn the words and gauges are now
static var _sprint_on := false
static var _aim_on := false

var game: Node = null
var limits: Node = null              # scripts/frame_limit.gd
var _filter: CanvasLayer = null
var _trauma := 0.0                  # 0..1: how hard the last knock was, dying away
var _was_v := Vector3.ZERO
var _was_at := Vector3.INF
var _pad_used := false              # the last input was a gamepad's: only then does it shake
var _trees_t := 0.0
var _buzz_t := 0.0


# ---------- values ----------

static func load_all() -> void:
	for k in ALL:
		_take(k, Settings.read(ALL[k][0], ALL[k][1], ALL[k][2]))


static func standard(k: String) -> Variant:
	return ALL[k][2]


static func value(k: String) -> Variant:
	match k:
		"cam_far": return cam_far
		"cam_high": return cam_high
		"fov": return fov
		"shake": return shake
		"kmh": return kmh
		"driving_help": return driving_help
		"manual": return manual
		"mouse_speed": return mouse_speed
		"stick_speed": return stick_speed
		"rumble": return rumble
		"sprint_press": return sprint_press
		"aim_press": return aim_press
		"sub_back": return sub_back
		"colours": return colours
		"big_text": return big_text
		"trees": return trees
	return null


## Take a value from the file, within what it may be (the file can be edited by hand).
static func _take(k: String, v: Variant) -> void:
	if not (v is float or v is int or v is bool): v = ALL[k][2]
	match k:
		"cam_far": cam_far = clampf(float(v), 0.7, 1.8)
		"cam_high": cam_high = clampf(float(v), 0.5, 2.0)
		"fov": fov = clampf(float(v), -15.0, 25.0)
		"shake": shake = clampf(float(v), 0.0, 1.0)
		"kmh": kmh = bool(v)
		"driving_help": driving_help = clampi(int(v), 0, 2)
		"manual": manual = bool(v)
		"mouse_speed": mouse_speed = clampf(float(v), 0.2, 3.0)
		"stick_speed": stick_speed = clampf(float(v), 0.2, 3.0)
		"rumble": rumble = clampf(float(v), 0.0, 1.0)
		"sprint_press": sprint_press = bool(v)
		"aim_press": aim_press = bool(v)
		"sub_back": sub_back = clampi(int(v), 0, 2)
		"colours": colours = clampi(int(v), 0, 3)
		"big_text": big_text = clampi(int(v), 0, TEXT_K.size() - 1)
		"trees": trees = clampi(int(v), 0, TREES.size() - 1)


## The player's choice: kept, and in force at once.
static func put(k: String, v: Variant, g: Node = null) -> void:
	_take(k, v)
	Settings.set_value(ALL[k][0], ALL[k][1], value(k))
	_sprint_on = false
	_aim_on = false
	var me: Node = g.get("play_settings") if g != null else null
	if me != null: me.refresh(k)


# ---------- speed ----------

static func speed(ms: float) -> float:
	return ms * (3.6 if kmh else 2.237)


static func unit() -> String:
	return "km/h" if kmh else "mph"


static func from_mph(v: float) -> float:
	return v * 1.609344 if kmh else v


## Under the speed on the screen: the unit, with the gear before it when the player changes gear.
static func under_speed(car: Node) -> String:
	if car != null and car.has_method("manual_box") and car.manual_box():
		return "gear %s   %s" % ["R" if car.linear_velocity.dot(car.fwd()) < -0.5 else str(int(car.gear) + 1), unit()]
	return unit()


# ---------- mouse, stick, hold or press ----------

## Larger words make the window count as smaller, and mouse movement with it: put right here.
static func mouse_k() -> float:
	return mouse_speed * _ui_k


static func sprinting(moving: bool) -> bool:
	if not sprint_press: return Input.is_action_pressed("sprint")
	if Input.is_action_just_pressed("sprint"): _sprint_on = not _sprint_on
	elif not moving and not Input.is_action_pressed("sprint"): _sprint_on = false       # standing still ends it
	return _sprint_on


## Read once in every physics frame while a gun is out; not_now lets go of it.
static func aiming(not_now := false) -> bool:
	if not aim_press: return not not_now and Input.is_action_pressed("aim")
	if not_now: _aim_on = false
	elif Input.is_action_just_pressed("aim"): _aim_on = not _aim_on
	return _aim_on


# ---------- subtitles ----------

## A subtitle's words on their dark band (BBCode); as they are when it is off.
static func on_band(bb: String) -> String:
	if sub_back == 0 or bb == "": return bb
	return "[bgcolor=%s]%s[/bgcolor]" % ["#00000099" if sub_back == 1 else "#000000f0", bb]


# ---------- graphics over the preset ----------

static func _pick(k: String) -> int:
	return int(Settings.read("graphics", k, 0))


## Called whenever a preset has been set (main.gd _apply_quality) and when a graphics row changes.
static func after_quality(g: Node) -> void:
	var vp: Viewport = g.get_viewport()
	if _pick("shadows") > 0: g.sun.directional_shadow_max_distance = [0.0, 110.0, 200.0, 300.0, 450.0][clampi(_pick("shadows"), 0, 4)]
	if _pick("view") > 0:
		# from the figures of the preset, never from the last result: this runs again for every step of a slider
		var q: Array = g.QUALITY[g.quality]
		g.load_r = q[3] * [1.0, 0.75, 1.25][clampi(_pick("view"), 0, 2)]
		g.unload_r = g.load_r + 525.0
		g.env.fog_depth_end = g.load_r - 250.0
		g.env.fog_depth_begin = minf(q[4], g.env.fog_depth_end * 0.5)
		if g.cam: g.cam.far = g.load_r + 200.0
	if _pick("reflections") > 0: g.env.ssr_enabled = _pick("reflections") == 2
	if _pick("aa") > 0: vp.msaa_3d = AA[clampi(_pick("aa") - 1, 0, 3)]
	if _pick("scale") > 0:
		var k: float = [1.0, 0.5, 0.67, 0.8, 1.0][clampi(_pick("scale"), 0, 4)]
		vp.scaling_3d_scale = k
		vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if k < 1.0 else Viewport.SCALING_3D_MODE_BILINEAR
	if _pick("traffic") > 0 and g.traffic: g.traffic.max_cars = [0, 12, 45, 70][clampi(_pick("traffic"), 0, 3)]
	var me: Node = g.get("play_settings")
	if me != null and me.limits != null: me.limits.reload()
	g.env.adjustment_brightness = clampf(float(Settings.read("graphics", "brightness", 1.0)), 0.5, 2.0)


## [mesh, from, to] for the full trees and the simple crowns, as main.gd builds a tile.
static func tree_rings(g: Node) -> Array:
	var r: Array = TREES[trees]
	return [[g.tree_mesh, 0.0, r[0]], [g.tree_far_mesh, r[0], r[1]]]


## The same for the trees that stand already. Returns how many blocks of trees there are.
static func set_trees(g: Node) -> int:
	var n := 0
	for t in g.tiles.values():
		var node = t.get("node")
		if node == null or not is_instance_valid(node): continue
		for c in node.get_children():
			var mm := c as MultiMeshInstance3D
			if mm == null or mm.multimesh == null: continue
			for r in tree_rings(g):
				if mm.multimesh.mesh == r[0]:
					mm.visibility_range_begin = r[1]
					mm.visibility_range_end = r[2]
					n += 1
	return n


# ---------- the node: knocks, vibration, colours, text size ----------

func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_all()
	limits = FrameLimit.new()
	limits.name = "FrameLimit"
	add_child(limits)
	limits.setup(g)
	get_window().size_changed.connect(_fit_text)
	if game.weapons:
		game.weapons.shot.connect(func(who: Node, _a: Vector3, _b: Vector3) -> void: if who == game.player: buzz(0.25, 0.45, 0.12))
		game.weapons.player_hit.connect(func(_d: float, _hp: float) -> void: buzz(0.4, 0.8, 0.3))
	if game.car_weapons: game.car_weapons.fired.connect(func(_k: String, _a: Vector3, _b: Vector3) -> void: buzz(0.3, 0.35, 0.09))
	if game.melee: game.melee.hit.connect(func(_a: int, to: int, _d: float, _k: String) -> void: if to == game.melee.player_id: buzz(0.3, 0.7, 0.25))
	set_process(false)
	refresh("")


## Put one value (or with "" all) in force.
func refresh(k: String) -> void:
	if k in ["", "shake", "rumble"]:
		set_physics_process(shake > 0.0 or rumble > 0.0)
		set_process_input(rumble > 0.0)
		_was_at = Vector3.INF
		_trauma = 0.0
	if k in ["", "mouse_speed", "stick_speed", "big_text"]:
		_fit_text()
		game.player.stick_sens = 2.6 * stick_speed
		if game.car_aim: game.car_aim.stick_speed = stick_speed
	if k in ["", "cam_far"]: game.player.arm.spring_length = game.player.ARM_LEN * cam_far
	if k in ["", "colours"]: _set_filter()
	if k == "sub_back":
		if game.missions and game.missions.ui: game.missions.ui.refresh_sub()
	if k == "trees":
		set_trees(game)
		_trees_t = 20.0             # tiles that are being built now have read the old figures
		set_process(true)
	if k == "": after_quality(game)


func _process(dt: float) -> void:
	var was := ceili(_trees_t)
	_trees_t -= dt
	if ceili(_trees_t) != was: set_trees(game)
	if _trees_t <= 0.0: set_process(false)


func _input(e: InputEvent) -> void:
	if e is InputEventJoypadButton or (e is InputEventJoypadMotion and absf((e as InputEventJoypadMotion).axis_value) > 0.3): _pad_used = true
	elif e is InputEventKey or e is InputEventMouseButton: _pad_used = false


## Larger words: everything flat on the screen grows together, but never past the room that a 1280 x 720 window has.
func _fit_text() -> void:
	var w := get_window()
	var room := maxf(1.0, minf(w.size.x / 1280.0, w.size.y / 720.0))
	_ui_k = minf(TEXT_K[big_text], room)
	if not is_equal_approx(w.content_scale_factor, _ui_k): w.content_scale_factor = _ui_k
	game.player.mouse_sens = 0.0035 * mouse_k()
	if game.car_aim: game.car_aim.sensitivity = mouse_speed      # measured in screen heights: the size of the words is in it


func _set_filter() -> void:
	if colours == 0:
		if _filter != null: _filter.queue_free()
		_filter = null
		return
	if _filter == null:
		_filter = CanvasLayer.new()
		_filter.layer = 120              # over the gauges, the maps and the menus
		var r := ColorRect.new()
		r.set_anchors_preset(Control.PRESET_FULL_RECT)
		r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/colour_help.gdshader")
		r.material = m
		_filter.add_child(r)
		add_child(_filter)
	((_filter.get_child(0) as ColorRect).material as ShaderMaterial).set_shader_parameter("kind", colours)


## A knock is a change of speed that the wheels and the brakes cannot make: the car is thrown about by it.
func _physics_process(dt: float) -> void:
	_trauma = maxf(0.0, _trauma - dt * 1.6)
	_buzz_t -= dt
	if get_tree().paused or not game.playing or game.waiting_spawn or not game.car_entry.driving():
		_was_at = Vector3.INF
		return
	var v: Vector3 = game._vehicle_velocity()
	var at: Vector3 = game.map_vehicle().global_position
	if _was_at.is_finite() and at.distance_to(_was_at) < _was_v.length() * dt + 1.0:       # not put somewhere else
		var dv := (v - _was_v).length() - 9.81 * dt
		if dv > 45.0 * dt:
			_trauma = minf(1.0, _trauma + dv * 0.09)
			if dv > 1.0: buzz(clampf(dv * 0.08, 0.2, 1.0), clampf(dv * 0.12, 0.3, 1.0), clampf(dv * 0.05, 0.15, 0.5))
	_was_v = v
	_was_at = at
	if _buzz_t <= 0.0 and game.car.scraping:
		_buzz_t = 0.15
		buzz(0.35, 0.1, 0.2)


## Turn the camera a little for a knock, and tremble it at speed. After the camera has been placed for this frame.
func shake_camera(cam: Camera3D, ms: float) -> void:
	var k := shake * (_trauma * _trauma * 0.09 + clampf((ms - 22.0) / 40.0, 0.0, 1.0) * 0.006)
	if k <= 0.0: return
	var t := Time.get_ticks_msec() * 0.001
	cam.rotate_object_local(Vector3.RIGHT, k * (sin(t * 47.0) + 0.6 * sin(t * 83.0 + 1.0)))
	cam.rotate_object_local(Vector3.UP, k * 0.7 * (sin(t * 41.0 + 2.0) + 0.6 * sin(t * 71.0)))
	cam.rotate_object_local(Vector3.BACK, k * 0.6 * sin(t * 37.0 + 4.0))


## Shake the gamepad: the light and the heavy motor (0..1), for so many seconds.
func buzz(weak: float, strong: float, secs: float) -> void:
	if rumble <= 0.0 or not _pad_used: return
	var pads := Input.get_connected_joypads()
	Input.start_joy_vibration(pads[0] if not pads.is_empty() else 0, weak * rumble, strong * rumble, secs)
