extends Node3D
## The moving picture behind the menu (look 1, "Night drive"): the game's own Rochester after dark, with the bridge, the
## castle and the cathedral, seen by a camera that drifts slowly. The place is the ordinary map; only the time of day,
## the floodlights and a few passing cars are arranged here, and all of it goes away when a game starts.
## setup(game) once, open() when the start menu comes up, close() before play. Without a screen (headless) and in the
## automatic test nothing is loaded or changed: the menu keeps its still. `ready_now` is true once the map is built, and
## menu.gd shows a still taken here (assets/menu/night.jpg) until then.

const ShowCar = preload("res://scripts/show_car.gd")

const HOUR := 20.62
const CENTRE := Vector3(-1985.0, 5.0, -120.0)     # what the map tiles are loaded round
## The camera's drift: from, looking at; to, looking at; field of view (up and down).
const PATH := [Vector3(-2012.0, 43.0, -384.0), Vector3(-1942.0, 21.0, -60.0), Vector3(-1984.0, 37.0, -372.0), Vector3(-1930.0, 20.0, -60.0), 34.0]
const DRIFT := 70.0            # seconds from one end to the other
const NEAR := 760.0            # m round the camera that must be built before the live picture is shown

var game: Node = null
var cam: Camera3D
var active := false
var ready_now := false
## The town behind the menu must not make a start slower: few workers build it, only once the menu has been up for a moment,
## and none while the player chooses a car or a place (menu.gd: wanted), so that they are free when he starts.
var wanted := true
var workers := 2
const WAIT := 3.0
var _open_t := 0.0
var still := false              # settings: no movement
var kept_hour := 13.0          # the player's own time of day, put back by close()
var _kept_frozen := false
var _t := 0.0
var _tick := 0.0
var _lights: Array[Light3D] = []
var _cars: Array = []          # [root, line of points, length, distance along, speed]
var _was_cam: Camera3D = null


func setup(g: Node) -> void:
	game = g
	kept_hour = float(g.daynight.hour)
	_kept_frozen = bool(g.daynight.frozen)
	cam = Camera3D.new()
	cam.near = 0.5
	cam.far = 3000.0
	add_child(cam)
	pose(0.0)


## Where the camera is at k (0..1) of its drift.
func pose(k: float, path: Array = PATH) -> void:
	var s := smoothstep(0.0, 1.0, k)
	cam.fov = float(path[4])
	cam.look_at_from_position((path[0] as Vector3).lerp(path[2], s), (path[1] as Vector3).lerp(path[3], s))


func open() -> void:
	if active or game.autotest or DisplayServer.get_name() == "headless": return
	active = true
	_open_t = 0.0
	visible = true
	kept_hour = float(game.daynight.hour)
	_kept_frozen = bool(game.daynight.frozen)
	game.daynight.frozen = true
	game.daynight.set_hour(HOUR)
	game.spawn_point = CENTRE
	_was_cam = game.cam
	cam.make_current()


func close() -> void:
	if not active: return
	active = false
	visible = false
	ready_now = false
	_t = 0.0
	for l in _lights: l.queue_free()
	_lights.clear()
	for c in _cars: c[0].queue_free()
	_cars.clear()
	if absf(float(game.daynight.hour) - HOUR) < 0.001:      # nobody has set another time meanwhile
		game.daynight.frozen = _kept_frozen
		game.daynight.set_hour(kept_hour)
	if is_instance_valid(game.cam): game.cam.make_current()


func _process(dt: float) -> void:
	if not active: return
	if ready_now and not still: _t += dt        # it sets off from where the still picture was taken
	pose(0.5 - 0.5 * cos(PI * _t / DRIFT))
	_open_t += dt
	_tick -= dt
	if _tick <= 0.0:
		_tick = 0.25
		if wanted and _open_t > WAIT and not game.playing: game._update_tiles()
		ready_now = _built()
		if ready_now and _cars.is_empty() and game.park_lock.try_lock():
			_light_up()            # here and not in open(): it reads the ground from the disk, and the menu is not to wait for that
			_make_cars()
			game.free_cars()
			_street_lamps()
	# these two cannot be told apart in this picture and cost a fifth of its time (menu.gd puts them back for play)
	game.env.ssao_enabled = false
	game.env.ssr_enabled = false
	game.env.ssil_enabled = false
	game.env.tonemap_exposure = 1.62       # after daynight.gd has set its own: this view is far from its lamps
	game._glow_tick(dt)
	for c in _cars: _drive(c, dt)


func _built() -> bool:
	if game.tiles.is_empty() or game.model_jobs > 0: return false
	for i in range(-4, 1):
		for j in range(-3, 3):
			var key := "%d_%d" % [i, j]
			if game.index.has(key) and game._rect_dist(i, j, CENTRE) < NEAR and game.tiles.get(key, {}).get("state", "") != "ready":
				return false
	return game.tiles.get("global", {}).get("state", "") == "ready"


# ---------- dressing: floodlights and passing cars ----------

const WARM := Color(1.0, 0.68, 0.38)

func _light_up() -> void:
	# the castle keep from below, on the two sides the camera sees, and the cathedral's tower
	var keep := Vector3(-1986.0, 0.0, 69.0)
	for off in [Vector2(-9, -30), Vector2(9, -30), Vector2(29, -8), Vector2(29, 8)]:
		_spot(Vector3(keep.x + off.x, 0, keep.z + off.y), Vector3(keep.x, 40.0, keep.z), 6.5, 62.0, 40.0)
	var cath := Vector3(-1868.0, 0.0, 105.0)
	for off in [Vector2(-16, -34), Vector2(12, -36)]:
		_spot(Vector3(cath.x + off.x, 0, cath.z + off.y), Vector3(cath.x, 34.0, cath.z), 7.0, 70.0, 42.0)
	# the bridge's deck and arches
	for p in [Vector3(-1994, 16.5, -211), Vector3(-2017, 17.5, -234), Vector3(-2041, 17.0, -257), Vector3(-2066, 15.5, -282), Vector3(-2090, 14.0, -306)]:
		var o := OmniLight3D.new()
		o.light_color = WARM
		o.light_energy = 3.2
		o.omni_range = 24.0
		o.omni_attenuation = 1.2
		o.shadow_enabled = false
		add_child(o)
		o.global_position = p
		_lights.append(o)
	# the river gets no light of its own: the owner chose it dark


func _spot(at: Vector3, to: Vector3, energy: float, reach: float, angle: float) -> void:
	var s := SpotLight3D.new()
	s.light_color = WARM
	s.light_energy = energy
	s.spot_range = reach
	s.spot_angle = angle
	s.spot_attenuation = 0.7
	s.spot_angle_attenuation = 0.8
	s.shadow_enabled = false
	add_child(s)
	at.y = Terrain.ground(at.x, at.z) + 0.8
	s.look_at_from_position(at, to)
	_lights.append(s)


## daynight.gd lights the street lamps near the camera; from up here that is none, so the real lamp heads nearest to the
## middle of the picture get a light each.
const LAMPS := 72

func _street_lamps() -> void:
	var mid := Vector3(-1890.0, 5.0, -90.0)
	var best := []
	for t in game.tiles.values():
		for h in t.get("heads", []):
			var d: float = (h[0] as Vector3).distance_to(mid)
			if d < 420.0: best.append([d, h[0]])
	best.sort_custom(func(a, b) -> bool: return a[0] < b[0])
	for i in mini(LAMPS, best.size()):
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.72, 0.42)
		o.light_energy = 4.5
		o.omni_range = 24.0
		o.omni_attenuation = 1.2
		o.light_specular = 0.2
		add_child(o)
		o.global_position = (best[i][1] as Vector3) + Vector3(0, -0.4, 0)
		_lights.append(o)


func _make_cars() -> void:
	var line := PackedVector3Array(LmRochester.OLD_BRIDGE)
	var n := 0
	for st in ["civic", "van", "golf", "executive"]:
		var c := ShowCar.make(st, Color(-1, 0, 0))
		add_child(c.root)
		CarModel.set_lights(c.parts, true)
		_cars.append([c.root, line, 197.0, n * 71.0, 11.0, float(c.origin_y)])
		n += 1


func _drive(c: Array, dt: float) -> void:
	var line: PackedVector3Array = c[1]
	var total := 0.0
	for i in line.size() - 1: total += line[i].distance_to(line[i + 1])
	c[3] = fposmod(float(c[3]) + float(c[4]) * dt, 290.0)
	var d: float = c[3]
	var root: Node3D = c[0]
	root.visible = d < total - 0.5
	if not root.visible: return
	for i in line.size() - 1:
		var seg := line[i].distance_to(line[i + 1])
		if d <= seg:
			var f := (line[i + 1] - line[i]).normalized()
			var side := f.cross(Vector3.UP).normalized() * -1.7
			root.global_transform = Transform3D(Basis.looking_at(-f, Vector3.UP), line[i].lerp(line[i + 1], d / seg) + side + Vector3.UP * (float(c[5]) + 0.03))
			return
		d -= seg