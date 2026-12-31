extends RigidBody3D
## A drivable boat (2.0.0: missions 3 and 5, Mags's marsh deliveries): Mags's open motor launch ("launch") or
## the RIB Brice's men chase in ("rib"). Looks and sizes in scripts/boat_model.gd (Blender models).
##
## Water. The river and the estuary are one flat surface at Terrain.water_level (1.0 m above Ordnance Datum,
## mid tide; main.gd draws its water plane there), present wherever data/water_mask.png is white (main.gd's
## _water_at uses the same mask). Under it the bed is the LIDAR ground, Terrain.height(): about -6 m in the
## dredged channel, rising to mudflats and banks, some of them above the water line inside the mask (mud at
## mid tide). Boat.tide (metres, default 0) raises or lowers the surface for every boat; main's water plane
## does not follow it yet.
##
## Physics (all forces, no engine damping tricks): buoyancy springs at eight hull points (each pushes up in
## proportion to how far it is under the surface, with vertical damping), so the boat floats level at its
## design waterline and pitches and rolls back upright; thrust from the outboard only while the propeller is
## wet, power limited (push = power / speed, capped at launch), with quadratic water drag sized so the boat
## tops out at its STYLES top speed; a keel force that kills sideways slip; helm as a commanded yaw rate whose
## authority grows with speed and throttle (reversed when going astern), with a lean into the turn.
## Mud: a hull point that reaches the bed is held up by it and dragged hard, so a boat run onto a mudflat slides
## to a stop and sits there (beached); with its propeller still wet it can back off astern. Dry land: the boat
## cannot leave the water mask; probes round the hull push it back off the mask edge like a soft wall, and if
## it is ever found off the water (a collision shove) it is put back where it last floated.
##
## Collision: layer CARS (people, ragdolls and the player's car already look for CARS), mask WORLD | CARS:
## quays, piers, bridge piers and other vehicles stop it; the ground is the mud model above, not the terrain
## mesh (which would snag the hull on every bank).
##
## AI (a pursuer): auto_input = true and ai_target = a Node3D (the player's boat); ai_mode "follow" (hold
## ai_gap metres behind it), "ram" (aim at where it will be) or "goto" (ai_goal). It steers round land by
## sampling the water mask ahead, and backs off when stuck on mud. If the target is freed or cleared it
## goes astern to a stop and then idles. A boat with auto_input set is not boardable().
##
## ======================================================================================================
## INTEGRATION (main.gd and car_entry.gd are not edited here; the exact lines are in the report and below)
## ======================================================================================================
## The vehicle interface car_entry needs (the same names car.gd uses, so code that reads the drivable car can
## read a boat): driver_present (setter), auto_input, throttle_in, steer_in, brake_in, handbrake, brake_hold,
## style, paint, damage, wrecked, lights_on, set_lights(), fwd(), place(pos, dir), repair(), eye_local(),
## linear_velocity. Boat-only: IS_BOAT, seat_local(), gap(p), board_local(side), exit_spot(exclude),
## unstick(), boardable() (false while the AI has the helm), beached, in_water, grounded.
##   Spawn:    var b = Boat.spawn(self, "launch", Vector3(x, 0, z), yaw)   (y is set to the water surface)
##             main keeps them in `var boats: Array = []` (car_entry.find_car reads game.boats).
##   Queries:  Boat.water_at(x, z), Boat.surface_y(), Boat.bed_y(x, z), Boat.depth_at(x, z),
##             Boat.navigable(x, z, draft), Boat.nearest_water(p, radius)  (static; usable by missions/spawns)
## car_entry.gd (summary; full lines in the integration report): a `vehicle` field (car, or the boat being
## driven) used wherever the seat, the door, the exit heading, focus_position(), EXIT_WAIT's speed and the
## entered/exited signals read `car`; find_car() also looks through game.boats (kind "boat", gap = b.gap(p));
## _try_enter() boards a boat straight away (no walk round it); _set_driver() sets the boat's driver_present;
## _begin_exit() asks vehicle.exit_spot([player RID]) and stays aboard if it returns []; in_boat() for main.
## main.gd: boats list and spawn_boat(); camera, HUD speed and streaming look-ahead read car_entry.vehicle;
## _check_trouble, _check_stream_edge and the below-ground mask skip while in_boat(); reset key -> unstick().
## Test: godot --headless --path . --fixed-fps 120 --script res://tools/boat_test.gd

const BoatModel = preload("res://scripts/boat_model.gd")
const Layers = preload("res://scripts/layers.gd")
const BOAT_SCRIPT := "res://scripts/boat.gd"

const IS_BOAT := true
const FRONT := 1.0                 # bow along +Z, like car.gd
const POINT_DEPTH := 0.8           # buoyancy points sit at this share of the keel depth
const DENT_DV := 5.0               # as car.gd: a crash is the speed falling more than this within DENT_WINDOW
const DENT_PER := 6.0
const DENT_WINDOW := 0.2
const OFF_WATER_RESET := 0.6       # s with the centre off the water before it is put back
const MUD_FRICTION := 0.2          # sliding friction of a hull on wet mud
const AI_DEPTH := 1.2              # the AI keeps to water at least this deep
const AI_STOP_DECEL := 0.8         # m/s2 the AI plans to slow down at when stopping (astern thrust and drag)

signal beached_changed(on: bool)

var style := "launch"
var paint := Color(-1, 0, 0)       # unused (the model has its own colours); kept for the car interface
## false while nobody is at the helm: no input, the engine idles and the boat drifts to a stop.
var driver_present := false:
	set(v):
		driver_present = v
		if v:
			brake_hold = false
			handbrake = false
var auto_input := false            # true: the AI (or a test) sets throttle_in / steer_in / brake_in
var throttle_in := 0.0
var brake_in := 0.0                # astern
var steer_in := 0.0                # +1 helm to port (turns left), as car.gd
var handbrake := false             # cuts the throttle (there are no brakes on water)
var brake_hold := false
var lights_on := false
var damage := 0.0
var wrecked := false

var ai_target: Node3D = null
var ai_mode := "follow"            # follow | ram | goto
var ai_goal := Vector3.ZERO
var ai_gap := 9.0
var ai_skill := 1.0                # share of top speed the AI will use

var in_water := true               # the centre is on the water mask
var grounded := 0.0                # 0..1: share of hull points resting on the bed
var beached := false               # grounded and (nearly) stopped
var speed := 0.0                   # ahead speed, m/s (negative astern)
var from_glb := false

var _st: Dictionary = {}
var _pts := PackedVector3Array()
var _py := 0.0                     # local height of the buoyancy points
var _k := 0.0                      # buoyancy spring per point (N/m)
var _c := 0.0                      # vertical damping per point (N s/m)
var _push := 0.0                   # static thrust (N)
var _power := 0.0                  # W at the propeller
var _drag := 0.0                   # quadratic ahead drag
var _model: Node3D = null
var _shape: CollisionShape3D = null
var _lamps: Array[OmniLight3D] = []
var _last_wet := Vector3.INF
var _wet_t := 0.0
var _off_t := 0.0
var _speeds := PackedFloat32Array()
var _ai_t := 0.0
var _ai_steer := 0.0
var _ai_throttle := 0.0
var _ai_brake := 0.0
var _ai_stuck := 0.0
var _ai_back := 0.0
var _ai_on := false

static var water_override := Callable()   # (x: float, z: float) -> bool, for tests
static var bed_override := Callable()     # (x: float, z: float) -> float, for tests
static var tide := 0.0
static var _mask: Image = null
static var _meta := {}
static var _mask_tried := false


## A boat of `style` floating at (pos.x, surface, pos.z) facing `yaw` (0 = bow along +Z), added to parent.
static func spawn(parent: Node, boat_style: String, pos: Vector3, yaw := 0.0) -> RigidBody3D:
	var b: RigidBody3D = load(BOAT_SCRIPT).new()
	b.set("style", boat_style)
	b.name = "Boat_" + boat_style
	parent.add_child(b)
	b.call("place", Vector3(pos.x, surface_y(), pos.z), Vector3(sin(yaw), 0.0, cos(yaw)))
	return b


func _ready() -> void:
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.8
	collision_layer = Layers.CARS
	collision_mask = Layers.WORLD | Layers.CARS
	set_style(style)


## Switch hull: stats, collision box, buoyancy points and model.
func set_style(s: String, _col := Color(-1, 0, 0)) -> void:
	if not BoatModel.STYLES.has(s):
		s = "launch"
	style = s
	_st = BoatModel.STYLES[s]
	var L: float = _st.len
	var hw: float = _st.hw
	var keel: float = _st.keel
	var sheer: float = _st.sheer
	mass = _st.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.05, 0.0)
	var h := sheer - keel
	inertia = Vector3(h * h + L * L, 4.0 * hw * hw + L * L, 4.0 * hw * hw + h * h) * mass / 12.0
	_py = keel * POINT_DEPTH
	_pts = PackedVector3Array()
	for z in [-0.38, -0.13, 0.12, 0.37]:
		for x in [-0.62, 0.62]:
			_pts.append(Vector3(x * hw, _py, z * L))
	var g := _gravity()
	_k = mass * g / (_pts.size() * -_py)
	_c = 2.0 * 0.55 * sqrt(_k * mass / _pts.size())
	_power = float(_st.kw) * 1000.0 * 0.55
	_push = mass * float(_st.push)
	_drag = _power / pow(float(_st.top), 3.0)
	if _shape == null:
		_shape = CollisionShape3D.new()
		_shape.shape = BoxShape3D.new()
		add_child(_shape)
	(_shape.shape as BoxShape3D).size = Vector3(hw * 2.0, h + 0.1, L)
	_shape.position = Vector3(0.0, (sheer + keel) * 0.5, 0.0)
	if _model:
		_model.queue_free()
	var m := BoatModel.build(s)
	_model = m.root
	from_glb = m.from_glb
	add_child(_model)
	_make_lamps()


func _gravity() -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * gravity_scale


# ---------- the car interface ----------

func fwd() -> Vector3:
	return global_transform.basis.z * FRONT


## Put the boat at pos (on the water surface if pos is on water) with its bow along dir, at rest.
func place(pos: Vector3, dir: Vector3) -> void:
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	if water_at(pos.x, pos.z):
		pos.y = surface_y()
		_last_wet = pos
	global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), pos)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_off_t = 0.0
	repair()


func repair() -> void:
	damage = 0.0
	wrecked = false
	_speeds.clear()


func set_lights(on: bool) -> void:
	lights_on = on
	for l in _lamps:
		l.visible = on


## Hips of the seated driver, in the boat's own space (car_entry: seat_local(style) for cars).
func seat_local() -> Vector3:
	return _st.seat


## Driver's eye, in the boat's own space (main's first-person camera).
func eye_local() -> Vector3:
	return _st.eye


## Where a person steps aboard from, beside the helm: side -1 starboard (-X, the helm side), +1 port.
func board_local(side: float) -> Vector3:
	return Vector3(side * (float(_st.hw) + 0.5), float(_st.sheer), float((_st.seat as Vector3).z))


## The player may board it: not while the AI (a pursuer's crew) has the helm (auto_input), or the AI would
## keep steering with the player at the wheel. car_entry.find_car() skips boats that are not boardable.
func boardable() -> bool:
	return not auto_input


## How far p is from the hull (0 inside), ignoring height within 3 m below and 4 m above the waterline (a
## person on a quay above the boat can still step down into it).
func gap(p: Vector3) -> float:
	var l := global_transform.affine_inverse() * p
	if l.y < -3.0 or l.y > 4.0:
		return INF
	var dx := maxf(absf(l.x) - float(_st.hw), 0.0)
	var dz := maxf(absf(l.z) - float(_st.len) * 0.5, 0.0)
	return Vector2(dx, dz).length()


## A place on dry land (a bank, a quay, a pontoon, mud above the water) where the driver can step off:
## [Vector3 ground point] or [] if there is none within reach. Tries the helm side first, then the other side,
## then the bow and the stern. `exclude` are RIDs to ignore (the player's body); the boat is always ignored.
func exit_spot(exclude: Array = []) -> Array:
	var xf := global_transform
	var sz: float = (_st.seat as Vector3).z
	var hw: float = _st.hw
	var half: float = float(_st.len) * 0.5
	var cands: Array[Vector3] = []
	for side in [-1.0, 1.0]:
		for d in [0.7, 1.4, 2.2, 3.0]:
			cands.append(Vector3(side * (hw + d), 0.0, sz))
	for d in [0.8, 1.6, 2.5]:
		cands.append(Vector3(0.0, 0.0, half + d))
		cands.append(Vector3(0.0, 0.0, -half - d))
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() else null
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Layers.SOLID
	var ex: Array[RID] = [get_rid()]
	for r in exclude:
		if r is RID:
			ex.append(r)
	ray.exclude = ex
	var probe := CapsuleShape3D.new()
	probe.radius = 0.28
	probe.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = probe
	q.collision_mask = Layers.WORLD | Layers.CARS | Layers.PEOPLE | Layers.TRUNKS
	q.exclude = ex
	var sy := surface_y()
	var deck := global_position.y + float(_st.sheer)
	for c in cands:
		var w := xf * c
		var g := NAN
		if space:
			ray.from = Vector3(w.x, deck + 3.0, w.z)
			ray.to = Vector3(w.x, sy - 3.0, w.z)
			var hit := space.intersect_ray(ray)
			if not hit.is_empty() and (hit.normal as Vector3).y > 0.6:
				g = (hit.position as Vector3).y
		if is_nan(g):
			# no collision there (terrain not streamed, or a test): the LIDAR ground, if it is dry
			var b := bed_y(w.x, w.z)
			if not water_at(w.x, w.z) or b > sy + 0.05:
				g = b
		if is_nan(g) or g < sy + 0.05 or g > deck + 2.2:
			continue
		if space:
			q.transform = Transform3D(Basis(), Vector3(w.x, g + 0.18 + probe.height * 0.5, w.z))
			if not space.intersect_shape(q, 1).is_empty():
				continue
		return [Vector3(w.x, g, w.z)]
	return []


## Off a mudflat or a bank: moved to the nearest water at least 1.5 m deep, bow away from the land.
func unstick() -> void:
	var p := nearest_water(global_position, 120.0, 1.5)
	if p.is_finite():
		var away := p - global_position
		away.y = 0.0
		place(p, away if away.length() > 1.0 else fwd())


# ---------- water queries (static) ----------

static func surface_y(_x := 0.0, _z := 0.0) -> float:
	Terrain.setup()
	return Terrain.water_level + tide


## True where the river or the sea is (data/water_mask.png, as main.gd's _water_at).
static func water_at(x: float, z: float) -> bool:
	if water_override.is_valid():
		return bool(water_override.call(x, z))
	if _mask == null:
		if _mask_tried:
			return false
		_mask_tried = true      # a missing mask is not re-read from disk on every query
		_load_mask()
		if _mask == null:
			return false
	var u: float = (x - float(_meta.x0)) / float(_meta.w)
	var v: float = (z - float(_meta.z0)) / float(_meta.h)
	if u < 0.0 or v < 0.0 or u >= 1.0 or v >= 1.0:
		return false
	return _mask.get_pixel(int(u * _mask.get_width()), int(v * _mask.get_height())).r > 0.5


static func _load_mask() -> void:
	var txt := FileAccess.get_file_as_string("res://data/meta.json")
	if txt == "" or not ResourceLoader.exists("res://data/water_mask.png"):
		return
	var m = JSON.parse_string(txt)
	if not m is Dictionary:
		return
	_meta = m
	var tex := load("res://data/water_mask.png") as Texture2D
	if tex == null:
		return
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	_mask = img


## The river or sea bed (or the ground) height at x, z.
static func bed_y(x: float, z: float) -> float:
	if bed_override.is_valid():
		return float(bed_override.call(x, z))
	if not Terrain.available():
		return surface_y() - 20.0
	return Terrain.height(x, z)


## Depth of water at x, z (negative: dry mud or land; -INF off the water mask).
static func depth_at(x: float, z: float) -> float:
	if not water_at(x, z):
		return -INF
	return surface_y() - bed_y(x, z)


static func navigable(x: float, z: float, draft := 0.6) -> bool:
	return depth_at(x, z) >= draft


## The nearest point on water at least `draft` deep within radius of p (rings every 5 m), or Vector3.INF.
static func nearest_water(p: Vector3, radius := 120.0, draft := 1.0) -> Vector3:
	if navigable(p.x, p.z, draft):
		return Vector3(p.x, surface_y(), p.z)
	var r := 5.0
	while r <= radius:
		var n := maxi(8, int(TAU * r / 5.0))
		for i in n:
			var a := TAU * i / n
			var q := Vector3(p.x + cos(a) * r, 0.0, p.z + sin(a) * r)
			if navigable(q.x, q.z, draft):
				return Vector3(q.x, surface_y(), q.z)
		r += 5.0
	return Vector3.INF


# ---------- physics ----------

func _read_input() -> void:
	throttle_in = Input.get_action_strength("accelerate") if InputMap.has_action("accelerate") else 0.0
	brake_in = Input.get_action_strength("brake") if InputMap.has_action("brake") else 0.0
	steer_in = 0.0
	if InputMap.has_action("steer_left") and InputMap.has_action("steer_right"):
		steer_in = clampf(Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right"), -1.0, 1.0)
	handbrake = InputMap.has_action("handbrake") and Input.is_action_pressed("handbrake")


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_L and driver_present and not auto_input:
		set_lights(not lights_on)


func _physics_process(dt: float) -> void:
	if freeze:
		_speeds.clear()
		return
	if auto_input:
		if ai_mode == "goto" or (ai_target != null and is_instance_valid(ai_target)):
			_ai_on = true
			_ai(dt)
		elif _ai_on:
			# the AI's target is gone (freed or cleared): throttle off, astern until it has stopped, then idle
			throttle_in = 0.0
			steer_in = 0.0
			handbrake = false
			brake_in = clampf(speed * 0.3, 0.2, 1.0) if speed > 0.5 else 0.0
			if speed <= 0.5:
				_ai_on = false
	elif driver_present:
		_read_input()
	else:
		throttle_in = 0.0
		brake_in = 0.0
		steer_in = 0.0
	_track_damage(dt)
	var xf := global_transform
	var sy := surface_y()
	var up := xf.basis.y
	var keel_off: float = float(_st.keel) - _py     # from a buoyancy point down to the keel
	var max_sub: float = float(_st.sheer) - _py
	var wet := 0
	var ground := 0
	var n := _pts.size()
	var m_pt := mass / n
	for lp in _pts:
		var w := xf * lp
		var r := w - global_position
		var vp := linear_velocity + angular_velocity.cross(r)
		if water_at(w.x, w.z):
			var sub := clampf(sy - w.y, 0.0, max_sub)
			if sub > 0.0:
				wet += 1
				apply_force(Vector3.UP * (_k * sub - _c * vp.y), r)
		# the bed: a hull point on the mud is held up and dragged to a stop
		var b := bed_y(w.x, w.z)
		var pen := b - (w.y + keel_off)
		if pen > 0.0:
			ground += 1
			var bear := maxf(_k * 6.0 * minf(pen, 0.5) - _c * 2.0 * minf(vp.y, 0.0), 0.0)
			var fm := Vector3.UP * bear
			var vh := Vector3(vp.x, 0.0, vp.z)
			fm -= vh * m_pt * 1.2                                # the mud's suction
			if vh.length() > 0.05:
				fm -= vh.normalized() * bear * MUD_FRICTION      # sliding friction, by how hard it bears
			apply_force(fm, r)
	grounded = float(ground) / n
	var f := fwd()
	f.y = 0.0
	f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var side := Vector3.UP.cross(f)                    # +X when the bow is +Z: port
	var v := linear_velocity
	var vf := v.dot(f)
	var vs := v.dot(side)
	speed = vf
	var afloat := float(wet) / n
	var wet_k := clampf(afloat * 2.0, 0.0, 1.0)     # half the hull points under water is fully afloat
	# thrust: only with the propeller in the water (and weaker with it dragging in the mud)
	var prop := xf * (_st.prop as Vector3)
	var prop_wet := water_at(prop.x, prop.z) and prop.y < sy
	var thrust := 0.0
	if prop_wet and not wrecked:
		var thr := 0.0 if handbrake else throttle_in
		if thr > 0.01:
			thrust = minf(_push, _power / maxf(vf, 1.0)) * thr
		if brake_in > 0.01:
			thrust -= _push * 0.6 * brake_in * (1.0 if vf < 6.0 else 0.5)
		var buried := bed_y(prop.x, prop.z) - prop.y
		if buried > 0.0:
			thrust *= clampf(1.0 - buried, 0.4, 1.0)    # the propeller is churning mud
	if thrust != 0.0:
		apply_force(f * thrust, Vector3(prop.x, global_position.y - 0.25, prop.z) - global_position)
	# water drag (only for the part of the hull that is in the water), keel grip against side-slip
	if wet_k > 0.0:
		apply_central_force(-f * (vf * absf(vf) * _drag + vf * mass * 0.04) * wet_k)
		apply_central_force(-side * (vs * mass * 1.6 + vs * absf(vs) * mass * 0.08) * wet_k)
	if not driver_present and not auto_input and afloat > 0.0:
		apply_central_force(-Vector3(v.x, 0.0, v.z) * mass * 0.25)   # an empty boat drifts to a stop
	# helm: a commanded rate of turn, more authority with way on or the engine pushing
	var wy := angular_velocity.dot(Vector3.UP)
	var authority := clampf((absf(vf) + 3.0 * absf(thrust) / maxf(_push, 1.0)) / 5.0, 0.0, 1.0) * wet_k
	if not prop_wet:
		authority *= 0.3
	var astern := -1.0 if vf < -0.5 else 1.0
	var want: float = steer_in * float(_st.turn) * authority * astern / (1.0 + absf(vf) * 0.015)
	if grounded > 0.5:
		want *= 0.2
	apply_torque(Vector3.UP * (want - wy) * inertia.y * 6.0 * maxf(wet_k, grounded))
	# lean into the turn (bow along +Z: a left turn dips the port, +X, side)
	apply_torque(f * (-want * clampf(absf(vf) / 12.0, 0.0, 1.0) * inertia.z * 1.6))
	# the boat cannot leave the water: probes round the hull push it back off the mask edge
	_keep_on_water(xf, dt)
	_update_beached()


func _keep_on_water(xf: Transform3D, dt: float) -> void:
	var c := global_position
	in_water = water_at(c.x, c.z)
	if in_water:
		_off_t = 0.0
		_wet_t -= dt
		if _wet_t <= 0.0 and depth_at(c.x, c.z) > 0.3:
			_wet_t = 0.5
			_last_wet = Vector3(c.x, surface_y(), c.z)
	else:
		_off_t += dt
		if _off_t > OFF_WATER_RESET and _last_wet.is_finite():
			# put back afloat, keeping its damage (place() repairs, which is only for a fresh spawn or a reset)
			var dmg := damage
			var wr := wrecked
			place(_last_wet, fwd())
			damage = dmg
			wrecked = wr
			return
	var hw: float = _st.hw
	var half: float = float(_st.len) * 0.5
	for lp in [Vector3(0, 0, half + 0.6), Vector3(0, 0, -half - 0.6), Vector3(hw + 0.5, 0, 0), Vector3(-hw - 0.5, 0, 0),
			Vector3(hw + 0.4, 0, half * 0.6), Vector3(-hw - 0.4, 0, half * 0.6)]:
		var w: Vector3 = xf * lp
		if water_at(w.x, w.z):
			continue
		var nrm := c - w
		nrm.y = 0.0
		if nrm.length() < 0.01:
			continue
		nrm = nrm.normalized()
		var out := -linear_velocity.dot(nrm)
		if out > 0.0:
			apply_central_impulse(nrm * out * mass * 0.5)
		apply_central_force(nrm * mass * 6.0)


func _update_beached() -> void:
	var b := grounded > 0.24 and Vector2(linear_velocity.x, linear_velocity.z).length() < 0.6
	if b != beached:
		beached = b
		beached_changed.emit(b)


func _track_damage(dt: float) -> void:
	var spd := Vector2(linear_velocity.x, linear_velocity.z).length()
	_speeds.append(spd)
	var keep := maxi(2, ceili(DENT_WINDOW / maxf(dt, 0.001)) + 1)
	if _speeds.size() > keep:
		_speeds = _speeds.slice(_speeds.size() - keep)
	var top := 0.0
	for s in _speeds:
		top = maxf(top, s)
	var fall := top - spd
	if fall > DENT_DV and grounded < 0.2:       # running onto soft mud is not a crash
		damage = minf(100.0, damage + (fall - DENT_DV) * DENT_PER)
		_speeds.clear()
		_speeds.append(spd)
	if damage >= 100.0 or global_transform.basis.y.y < 0.0:
		wrecked = true


# ---------- AI ----------

func _ai(dt: float) -> void:
	_ai_t -= dt
	if _ai_t <= 0.0:
		_ai_t = 0.1
		_ai_plan()
	throttle_in = _ai_throttle if _ai_back <= 0.0 else 0.0
	brake_in = 1.0 if _ai_back > 0.0 else _ai_brake
	steer_in = _ai_steer if _ai_back <= 0.0 else -_ai_steer
	handbrake = false
	# stuck on the mud or nose against a wall: back off for a moment
	if _ai_back > 0.0:
		_ai_back -= dt
	elif _ai_throttle > 0.3 and absf(speed) < 0.8:
		_ai_stuck += dt
		if _ai_stuck > 1.5:
			_ai_stuck = 0.0
			_ai_back = 2.0
	else:
		_ai_stuck = 0.0


func _ai_plan() -> void:
	var p := global_position
	var top: float = float(_st.top) * ai_skill
	var goal := ai_goal
	var want_speed := top
	if ai_target != null and is_instance_valid(ai_target) and ai_mode != "goto":
		var tp := ai_target.global_position
		var tv := Vector3.ZERO
		if ai_target is RigidBody3D:
			tv = (ai_target as RigidBody3D).linear_velocity
		elif ai_target is CharacterBody3D:
			tv = (ai_target as CharacterBody3D).velocity
		tv.y = 0.0
		var tspd := tv.length()
		var tdir := tv / tspd if tspd > 0.5 else (ai_target.global_transform.basis.z * Vector3(1, 0, 1)).normalized()
		var d := Vector2(tp.x - p.x, tp.z - p.z).length()
		if ai_mode == "ram":
			goal = tp + tv * clampf(d / maxf(absf(speed), 4.0), 0.0, 3.0)
		else:
			# aim at a point ai_gap behind it; close the gap fast, then hold the target's speed. Near that point
			# the aim slides onto the target itself (a point a few metres off the bow swings the helm hard over)
			goal = tp - tdir * ai_gap
			var dg := Vector2(goal.x - p.x, goal.z - p.z).length()
			goal = goal.lerp(tp, clampf(1.0 - dg / (ai_gap * 2.0), 0.0, 1.0))
			want_speed = clampf(tspd + (d - ai_gap) * 0.6, 0.0, top)
			if d < ai_gap * 0.6:
				want_speed = minf(want_speed, tspd * 0.7)
	var wanted := goal
	goal = _water_goal(p, goal)
	var to := goal - p
	to.y = 0.0
	var dist := to.length()
	# a goto, or a goal pulled back to the water's edge: ease in and stop there
	if ai_mode == "goto" or Vector2(wanted.x - goal.x, wanted.z - goal.z).length() > 1.0:
		want_speed = minf(want_speed, sqrt(2.0 * AI_STOP_DECEL * maxf(dist - 5.0, 0.0)))
	var f := fwd()
	f.y = 0.0
	f = f.normalized()
	var ang := f.signed_angle_to(to, Vector3.UP) if dist > 0.5 else 0.0
	# steer round land: look ahead along the wanted heading and fan out until a clear line is found
	var look := minf(10.0 + absf(speed) * 1.6, maxf(dist, 4.0))    # no further than the (water) goal
	var best := ang
	if not _clear(p, f.rotated(Vector3.UP, ang), look):
		var found := false
		for k in [0.35, 0.7, 1.05, 1.4, 1.9, 2.4]:
			for sgn in ([1.0, -1.0] if ang >= 0.0 else [-1.0, 1.0]):
				var a: float = ang + sgn * k
				if _clear(p, f.rotated(Vector3.UP, a), look):
					best = a
					found = true
					break
			if found:
				break
		if not found:
			want_speed = minf(want_speed, 2.0)
	best = wrapf(best, -PI, PI)
	_ai_steer = clampf(best * 2.2, -1.0, 1.0)
	# slow for a hard turn
	if absf(best) > 1.0:
		want_speed = minf(want_speed, top * 0.45)
	_ai_throttle = clampf((want_speed - speed) * 0.35 + want_speed / maxf(top, 1.0) * 0.6, 0.0, 1.0)
	_ai_brake = clampf((speed - want_speed - 0.5) * 0.5, 0.0, 1.0)


## The goal pulled back along the line from p to the last point with water at least AI_DEPTH deep, so a
## pursuer stops at the edge of the mud instead of running up it after a beached target.
func _water_goal(p: Vector3, goal: Vector3) -> Vector3:
	if navigable(goal.x, goal.z, AI_DEPTH):
		return goal
	var to := goal - p
	to.y = 0.0
	var dist := to.length()
	if dist < 0.5:
		return p
	var dir := to / dist
	var last := p
	var s := 0.0
	while s < dist:
		s = minf(s + 4.0, dist)
		var q := p + dir * s
		if not navigable(q.x, q.z, AI_DEPTH):
			break
		last = q
	return last


func _clear(p: Vector3, dir: Vector3, dist: float) -> bool:
	for s in [0.35, 0.7, 1.0]:
		var q: Vector3 = p + dir * dist * s
		if not navigable(q.x, q.z, 0.5):
			return false
	return true


# ---------- looks ----------

func _make_lamps() -> void:
	for l in _lamps:
		l.queue_free()
	_lamps.clear()
	var hw: float = _st.hw
	var half: float = float(_st.len) * 0.5
	var sh: float = _st.sheer
	# navigation lights: red to port (+X), green to starboard (-X), white astern
	for spec in [[Vector3(hw * 0.6, sh + 0.25, half * 0.55), Color(1.0, 0.15, 0.1)],
			[Vector3(-hw * 0.6, sh + 0.25, half * 0.55), Color(0.1, 1.0, 0.3)],
			[Vector3(0.0, sh + 0.9, -half + 0.3), Color(1.0, 0.97, 0.9)]]:
		var l := OmniLight3D.new()
		l.position = spec[0]
		l.light_color = spec[1]
		l.light_energy = 1.2
		l.omni_range = 6.0
		l.shadow_enabled = false
		l.visible = lights_on
		add_child(l)
		_lamps.append(l)
