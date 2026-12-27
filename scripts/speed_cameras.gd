extends Node
## Fixed speed cameras on the A2 and the A229 (plan 2.1). Nine yellow boxes on poles at the nearside kerb of
## real mapped stretches (the spots are invented: they are straight bits of those roads in data/nav.json, not
## where any real camera stands). Each watches one direction of travel. Drive the player's car past one over
## the limit for that class of road and it flashes twice (bright at night); in story mode that is a fine, and
## three flashes inside ten minutes bring a wanted star. No fine or strike during a time trial or a meet
## sprint (the Chatham loop runs straight past one), only the flash.
## Limits by road class (scripts/nav.gd e_cls): 70 mph motorway and trunk dual carriageway, 40 primary, 30
## the rest, 20 service roads; a camera triggers above the limit plus 10% plus 2 mph, as the real ones do.
##
## ======================================== INTEGRATION (main.gd) ========================================
## Exact lines are in docs/INTEGRATE_2_1.md ("Chain: tuning, HUD and street events"). In short:
##   const SpeedCameras = preload("res://scripts/speed_cameras.gd")     var speed_cameras: Node = null
##   in _setup_story(), after wanted and missions exist:
##       speed_cameras = SpeedCameras.new(); speed_cameras.name = "SpeedCameras"; add_child(speed_cameras); speed_cameras.setup(self)
##   wherever inventory.set_story_mode(x) is called:  speed_cameras.set_story_mode(x)
##   automated drive suites:  speed_cameras.enabled = false
## Reads (all optional): game.car, game.car_entry.driving(), game.wanted (level, enabled, frozen, set_level,
##   last_known), game.missions (money, _set_money), game.daynight.night, game.nearest_road() (road width and
##   height for the pole), game.time_trials.running(), game.night_meet.racing(), game._message(), game.playing.
## Signals: flashed(site, mph, limit) for a sound (a camera "clack"); fined(amount); star().
## Headless test: godot --headless --path . --script res://tools/street_test.gd
## Cost: a distance check to nine points twice a second; a line-crossing test each physics tick only for
##   cameras within 90 m; a box, a pole and a light only for cameras within 500 m.
## =========================================================================================================

const Layers = preload("res://scripts/layers.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")

signal flashed(site: String, mph: int, limit: int)
signal fined(amount: int)
signal star()

const MPH := 2.23694
const LIMIT_MPH := [70, 40, 30, 30, 20]     # by road class: trunk, primary, tertiary, local, service
const MARGIN_MUL := 1.1
const MARGIN_ADD := 2.0
const FINE := 60                  # £, story mode
const STRIKES := 3                # flashes inside STRIKE_WINDOW for a wanted star
const STRIKE_WINDOW := 600.0      # s
const SITE_GAP := 6.0             # s before the same camera can flash again
const HALF_WIDTH := 9.0           # m either side of the centre line the camera's line reaches
const MAX_DY := 8.0               # m above or below the camera's road: a bridge over it does not count
const NEAR := 90.0                # m: cameras this close are checked every tick
const SHOW := 500.0               # m: cameras this close have a model
const HIDE := 620.0
const FLASH_S := 0.09             # s each of the two flashes lasts
const FLASH_GAP := 0.16

## Where they stand: on the centre line of the watched carriageway (the pole is put at its nearside kerb),
## and the direction of travel they watch. cls is the road's class in data/nav.json (it sets the limit).
const SITES := [
	{"id": "a2_new_road_rochester", "name": "A2 New Road, Rochester", "road": "A2 New Road", "x": -1054.0, "z": 845.4, "dx": -0.982, "dz": -0.190, "cls": 1},
	{"id": "a2_new_road_chatham", "name": "A2 New Road, Chatham", "road": "A2 New Road", "x": -111.7, "z": 1201.2, "dx": -0.988, "dz": -0.155, "cls": 1},
	{"id": "a2_chatham_hill", "name": "A2 Chatham Hill", "road": "A2 Chatham Hill", "x": 604.3, "z": 1377.4, "dx": 0.867, "dz": 0.498, "cls": 1},
	{"id": "a2_watling_street", "name": "A2 Watling Street, Gillingham", "road": "A2 Watling Street", "x": 2127.8, "z": 1973.1, "dx": -0.969, "dz": -0.249, "cls": 1},
	{"id": "a2_london_road_rainham", "name": "A2 London Road, Rainham", "road": "A2 London Road", "x": 4320.7, "z": 2557.7, "dx": -0.964, "dz": -0.264, "cls": 1},
	{"id": "a2_london_road_newington", "name": "A2 London Road, Newington", "road": "A2 London Road", "x": 8475.2, "z": 3877.6, "dx": -0.956, "dz": -0.293, "cls": 1},
	{"id": "a229_city_way", "name": "A229 City Way, Rochester", "road": "A229 City Way", "x": -1410.1, "z": 3091.4, "dx": 0.059, "dz": 0.998, "cls": 1},
	{"id": "a229_maidstone_road", "name": "A229 Maidstone Road", "road": "A229 Maidstone Road", "x": -1530.6, "z": 4578.9, "dx": 0.048, "dz": -0.999, "cls": 1},
	{"id": "a229_blue_bell_hill", "name": "A229 Blue Bell Hill", "road": "A229", "x": -1378.9, "z": 8143.4, "dx": 0.395, "dz": 0.918, "cls": 0},
]

var game: Node = null
var enabled := true
var story := false                # fines are charged (story mode)
var flashes := 0                  # this session
var fines_paid := 0               # £ this session
var last_flash := {}              # {"site", "mph", "limit"} of the newest flash

var _t := 0.0
var _strikes: Array[float] = []
var _last_at := {}                # site id -> time of its last flash
var _near: Array = []             # indices of SITES within NEAR
var _near_t := 0.0
var _prev := Vector3.INF
var _models := {}                 # site id -> {"root": Node3D, "light": OmniLight3D}
var _flash_q: Array = []          # [site id, seconds left of the sequence]
var _mats := {}


func setup(g: Node) -> void:
	game = g


func set_story_mode(on: bool) -> void:
	story = on


# ---------- the rules (static: the test calls them) ----------

static func limit_for(cls: int) -> int:
	return int(LIMIT_MPH[clampi(cls, 0, LIMIT_MPH.size() - 1)])


## The speed a camera triggers above, mph.
static func threshold_mph(limit: int) -> float:
	return float(limit) * MARGIN_MUL + MARGIN_ADD


static func over(speed_ms: float, limit: int) -> bool:
	return speed_ms * MPH > threshold_mph(limit)


## Did the move a -> b (x, z) cross the site's line in the direction it watches, within its width?
static func crossed(site: Dictionary, a: Vector2, b: Vector2) -> bool:
	var c := Vector2(float(site.x), float(site.z))
	var d := Vector2(float(site.dx), float(site.dz)).normalized()
	var da := (a - c).dot(d)
	var db := (b - c).dot(d)
	if da > 0.0 or db <= 0.0:
		return false
	var hit := a.lerp(b, -da / (db - da))
	return absf((hit - c).dot(Vector2(-d.y, d.x))) <= HALF_WIDTH


## Would this camera take a picture of a car that moved a -> b at this speed (m/s)? road_y: the height of the
## camera's road (NAN: unknown, height is not checked).
static func triggers(site: Dictionary, a: Vector3, b: Vector3, speed_ms: float, road_y := NAN) -> bool:
	if not over(speed_ms, limit_for(int(site.cls))):
		return false
	if not is_nan(road_y) and absf(b.y - road_y) > MAX_DY:
		return false
	return crossed(site, Vector2(a.x, a.z), Vector2(b.x, b.z))


static func site_of(id: String) -> Dictionary:
	for s in SITES:
		if str(s.id) == id:
			return s
	return {}


## The pole's place: the nearside (left) of the watched direction, `half` metres from the centre line.
static func pole_xz(s: Dictionary, half: float) -> Vector2:
	var d := Vector2(float(s.dx), float(s.dz)).normalized()
	return Vector2(float(s.x), float(s.z)) + Vector2(d.y, -d.x) * (half + 1.3)


# ---------- passes, fines, the star ----------

## The player's car moved a -> b at speed (m/s): every near camera is asked. Returns the site id that flashed, or "".
func pass_check(a: Vector3, b: Vector3, speed_ms: float) -> String:
	for i in _near:
		var s: Dictionary = SITES[i]
		var id := str(s.id)
		var m: Dictionary = _models.get(id, {})
		if not triggers(s, a, b, speed_ms, float(m.get("road_y", NAN))):
			continue
		if _t - float(_last_at.get(id, -1000.0)) < SITE_GAP:
			continue
		flash(id, speed_ms)
		return id
	return ""


## A camera goes off for a car doing speed_ms.
func flash(id: String, speed_ms: float) -> void:
	var s := site_of(id)
	if s.is_empty():
		return
	var limit := limit_for(int(s.cls))
	var mph := roundi(speed_ms * MPH)
	_last_at[id] = _t
	flashes += 1
	last_flash = {"site": id, "mph": mph, "limit": limit}
	_flash_q.append([id, FLASH_S * 2.0 + FLASH_GAP])
	flashed.emit(id, mph, limit)
	if _event_running():
		return                # a trial or a sprint: the picture is taken, nothing comes of it
	var line := "Speed camera: %d in a %d" % [mph, limit]
	if PlaySettings.kmh:       # the signs say mph: the limit is worked over with the speed
		line = "Speed camera: %d km/h in a %d" % [roundi(speed_ms * 3.6), roundi(PlaySettings.from_mph(limit))]
	if story:
		var paid := _charge(FINE)
		if paid > 0:
			line += ". £%d fine" % paid
			fines_paid += paid
			fined.emit(paid)
	_strikes.append(_t)
	while not _strikes.is_empty() and _t - _strikes[0] > STRIKE_WINDOW:
		_strikes.pop_front()
	if _strikes.size() >= STRIKES:
		_strikes.clear()
		if _wanted_star(Vector3(float(s.x), 0.0, float(s.z))):
			line += ". The police have your number"
			star.emit()
	elif _strikes.size() == STRIKES - 1:
		line += ". One more and they come looking"
	_say(line)


func strikes() -> int:
	return _strikes.size()


func _charge(amount: int) -> int:
	var ms = game.get("missions") if game != null else null
	if not (ms is Node) or not ms.has_method("money") or not ms.has_method("_set_money"):
		return 0
	var paid := mini(amount, maxi(int(ms.money()), 0))
	if paid > 0:
		ms._set_money(int(ms.money()) - paid)
	return paid


## One wanted star, through the wanted level's own API, unless it is off, held, or already higher.
func _wanted_star(pos: Vector3) -> bool:
	var w = game.get("wanted") if game != null else null
	if w == null or not is_instance_valid(w) or not w.has_method("set_level"):
		return false
	if w.get("enabled") == false or w.get("frozen") == true or int(w.get("level")) >= 1 or int(w.get("max_level")) < 1:
		return false
	w.set_level(1)
	w.set("last_known", pos)
	return true


func _event_running() -> bool:
	if game == null:
		return false
	var tt = game.get("time_trials")
	if tt != null and is_instance_valid(tt) and tt.has_method("running") and tt.running():
		return true
	var nm = game.get("night_meet")
	return nm != null and is_instance_valid(nm) and nm.has_method("racing") and nm.racing()


func _say(t: String) -> void:
	if game != null and game.has_method("_message"):
		game.call("_message", t)


# ---------- each frame ----------

func _car() -> Node3D:
	if game == null:
		return null
	var c = game.get("car")
	return c if c is Node3D and is_instance_valid(c) else null


func _driving() -> bool:
	var ce = game.get("car_entry") if game != null else null
	if ce != null and ce.has_method("driving"):
		return ce.driving() and not (ce.has_method("in_boat") and ce.in_boat())
	return true


func _physics_process(dt: float) -> void:
	_t += dt
	if _near.is_empty() or not enabled or game == null or game.get("playing") == false:
		_prev = Vector3.INF
		return
	var c := _car()
	if c == null or not _driving():
		_prev = Vector3.INF
		return
	var pos := c.global_position
	if _prev.is_finite() and pos.distance_squared_to(_prev) < 400.0:      # not a teleport
		var speed := (c as RigidBody3D).linear_velocity.length() if c is RigidBody3D else pos.distance_to(_prev) / maxf(dt, 0.0001)
		pass_check(_prev, pos, speed)
	_prev = pos


func _process(dt: float) -> void:
	if not _flash_q.is_empty():
		_run_flashes(dt)
	_near_t -= dt
	if _near_t > 0.0:
		return
	_near_t = 0.5
	var c := _car()
	if c == null or not enabled or game.get("playing") == false:
		_near.clear()
		return
	refresh(c.global_position)


## Which cameras are close enough to check and to show (twice a second; tests call it).
func refresh(pos: Vector3) -> void:
	_near.clear()
	var p := Vector2(pos.x, pos.z)
	for i in SITES.size():
		var s: Dictionary = SITES[i]
		var id := str(s.id)
		var d := p.distance_to(Vector2(float(s.x), float(s.z)))
		if d < NEAR:
			_near.append(i)
			# stood up from 500 m off, perhaps before its road had loaded (it is then on the bare ground and
			# cannot tell a bridge from the road under it): make it again now the road is there
			if _models.has(id) and is_nan(float(_models[id].road_y)) and _road_loaded(s, pos.y):
				(_models[id].root as Node).queue_free()
				_models[id] = _make_model(s, pos.y)
		if d < SHOW and not _models.has(id):
			_models[id] = _make_model(s, pos.y)
		elif d > HIDE and _models.has(id):
			(_models[id].root as Node).queue_free()
			_models.erase(id)


func _road_loaded(s: Dictionary, hint_y: float) -> bool:
	if game == null or not game.has_method("nearest_road"):
		return false
	var n: Dictionary = game.nearest_road(Vector2(float(s.x), float(s.z)), 1, true, hint_y)
	return not n.is_empty() and float(n.d) < 8.0


func _night() -> float:
	var dn = game.get("daynight") if game != null else null
	return clampf(float(dn.get("night")), 0.0, 1.0) if dn != null and dn.get("night") != null else 0.0


func _run_flashes(dt: float) -> void:
	for i in range(_flash_q.size() - 1, -1, -1):
		var f: Array = _flash_q[i]
		f[1] = float(f[1]) - dt
		var m: Dictionary = _models.get(str(f[0]), {})
		var light: OmniLight3D = m.get("light")
		var left := float(f[1])
		# two flashes with a gap between
		var on := left > FLASH_S + FLASH_GAP or (left > 0.0 and left <= FLASH_S)
		if light != null and is_instance_valid(light):
			light.visible = on
			light.light_energy = 4.0 + 28.0 * _night()
			(m.flare as Node3D).visible = on
		if left <= 0.0:
			_flash_q.remove_at(i)


# ---------- the box on the pole ----------

func _mat(col: Color, glow := 0.0) -> StandardMaterial3D:
	var key := "%s%s" % [col, glow]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.55
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	_mats[key] = m
	return m


## A round white glow that always faces the viewer.
func _flare_mat() -> StandardMaterial3D:
	if _mats.has("flare"):
		return _mats["flare"]
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.18, 1.0])
	gr.colors = PackedColorArray([Color.WHITE, Color(1.0, 0.98, 0.9, 0.75), Color(1.0, 0.95, 0.8, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = gr
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = tex
	m.albedo_color = Color(3.0, 3.0, 2.8)
	_mats["flare"] = m
	return m


func _make_model(s: Dictionary, hint_y: float) -> Dictionary:
	var centre := Vector2(float(s.x), float(s.z))
	var d := Vector2(float(s.dx), float(s.dz)).normalized()
	var half := 5.5 if int(s.cls) == 0 else 4.0
	var road_y := NAN
	if game != null and game.has_method("nearest_road"):
		var n: Dictionary = game.nearest_road(centre, 1, true, hint_y)
		if not n.is_empty() and float(n.d) < 8.0:
			road_y = float(n.h)
			var road: Array = n.road
			if road.size() > 3 and float(road[3]) > 2.0:
				half = float(road[3]) * 0.5
	var at := pole_xz(s, half)
	var y := road_y if not is_nan(road_y) else Terrain.ground(at.x, at.y)
	var root := Node3D.new()
	root.name = "SpeedCamera_" + str(s.id)
	root.position = Vector3(at.x, y, at.y)
	# the box looks along the road the way the traffic goes (it photographs the backs of cars)
	root.rotation.y = atan2(d.x, d.y)
	var grey := _mat(Color(0.42, 0.44, 0.46))
	var yellow := _mat(Color(0.98, 0.78, 0.05))
	var black := _mat(Color(0.03, 0.03, 0.035))
	var pole := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.075
	pm.bottom_radius = 0.075
	pm.height = 2.9
	pm.radial_segments = 10
	pole.mesh = pm
	pole.material_override = grey
	pole.position.y = 1.45
	root.add_child(pole)
	var box := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.52, 0.72, 0.62)
	box.mesh = bm
	box.material_override = yellow
	box.position.y = 3.2
	root.add_child(box)
	# the dark face with the lens and the flash window, on the side the traffic drives away from
	var face := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.42, 0.5, 0.02)
	face.mesh = fm
	face.material_override = black
	face.position = Vector3(0.0, 3.22, 0.315)
	root.add_child(face)
	var lens := MeshInstance3D.new()
	var lm := CylinderMesh.new()
	lm.top_radius = 0.07
	lm.bottom_radius = 0.07
	lm.height = 0.05
	lm.radial_segments = 12
	lens.mesh = lm
	lens.material_override = _mat(Color(0.12, 0.14, 0.2))
	lens.rotation.x = PI * 0.5
	lens.position = Vector3(-0.09, 3.32, 0.33)
	root.add_child(lens)
	var window := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(0.14, 0.1, 0.03)
	window.mesh = wm
	window.material_override = _mat(Color(0.95, 0.95, 0.85), 0.4)
	window.position = Vector3(0.1, 3.32, 0.33)
	root.add_child(window)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.97, 0.88)
	light.omni_range = 38.0
	light.shadow_enabled = false
	light.visible = false
	light.position = Vector3(0.1, 3.32, 0.6)
	root.add_child(light)
	# the burst itself: a light alone cannot be seen, only what it falls on
	var flare := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.6, 2.6)
	flare.mesh = qm
	flare.material_override = _flare_mat()
	flare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flare.position = Vector3(0.1, 3.32, 0.4)
	flare.visible = false
	root.add_child(flare)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.WORLD
	body.collision_mask = Layers.STATIC_MASK
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.12
	shape.height = 3.5
	cs.shape = shape
	cs.position.y = 1.75
	body.add_child(cs)
	root.add_child(body)
	if game is Node3D:
		game.add_child(root)
	else:
		add_child(root)
	return {"root": root, "light": light, "flare": flare, "road_y": road_y, "half": half}


## Markers for the map: [{"pos": Vector2, "label", "color", "goal": false}].
func get_map_markers() -> Array:
	var out: Array = []
	for s in SITES:
		out.append({"pos": Vector2(float(s.x), float(s.z)), "label": "Speed camera", "color": Color(0.98, 0.78, 0.05), "goal": false})
	return out
