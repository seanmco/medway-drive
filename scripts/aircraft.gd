extends RigidBody3D
## An aircraft the player can fly: a light plane or a small helicopter (scripts/aircraft_model.gd STYLES). Easy and forgiving:
## the stick asks for a bank and a climb, not for rates, and let go it flies straight and level.
##
## It speaks the same language as scripts/boat.gd (driver_present, seat_local, eye_local, gap, board_local, exit_spot, boardable,
## fwd, place, repair, unstick ...), so car_entry.gd gets the player in and out through game.boats as with a boat, and main.gd
## streams, draws maps and shows the speed for it without knowing. scripts/air.gd adds camera, dials, sound and rules.
##
## Plane. The lever sets the power and stays where it is put. Lift grows with speed squared and with the angle to the air up
## to STALL_ANGLE, then breaks away; drag has a part that grows with speed and a part that comes with lift. Slow flight warns
## first (stall_warning, from 1.18 times the stalling speed for the load), and only a stick held back takes it past the
## stall: hands off the nose drops a little and it keeps its speed. A stall drops the nose and a wing a little and mends itself with speed.
## Near the ground with little power the sink is held down for the player (FLARE_H) unless he pushes.
## Helicopter. The lever is "up" and "down" while held; let go it keeps its height, and slows to a hover by itself.
##
## Ground: one spring at each wheel or skid end, on whatever solid is there; where the tile's solid ground has not come yet,
## on Terrain.ground(), so nobody falls through the map. Any place flat enough will do for landing.
## Damage is car.gd's: 0..100, the speed lost along the ground inside DENT_WINDOW beyond DENT_DV, times DENT_PER; and here
## also a hard touchdown (beyond SINK_OK) and any blow against the body. 100, or lying on its back, is a wreck.

const AircraftModel = preload("res://scripts/aircraft_model.gd")
const Layers = preload("res://scripts/layers.gd")
const Boat = preload("res://scripts/boat.gd")
const SELF := "res://scripts/aircraft.gd"

const IS_AIRCRAFT := true
const G := 9.8
const DENT_DV := 5.0                 # as car.gd
const DENT_PER := 7.2
const DENT_WINDOW := 0.2
const SINK_OK := 3.6                 # m/s down at the wheels: up to this nothing breaks
const SINK_PER := 14.0               # points for each m/s more
const STALL_ANGLE := 0.262           # rad, 15 degrees
const ZERO_LIFT := 0.035             # rad below the nose line
const MAX_BANK := 0.92               # rad
const CLIMB := 0.30                  # rad of path the stick asks for
const DIVE := 0.42
const FLARE_H := 9.0                 # m
const SPRING := 0.10                 # m a leg sinks under the aircraft's weight
const TRAVEL := 0.28                 # m a leg can give

signal touched_down(sink: float)
signal crashed(points: float)
signal wrecked_now()
signal stall_changed(on: bool)       # the warning
signal reset_wanted()                # R: air.gd takes it home

var style := "dunlin"
var scheme := "estuary"
var letters := ""
var paint := Color(-1, 0, 0)         # the car interface; unused
var driver_present := false:
	set(v):
		driver_present = v
		if v:
			brake_hold = false
			handbrake = false
			freeze = false
var auto_input := false              # tests set stick, lever and brake_in themselves
var throttle_in := 0.0               # what the engine sound reads: the power in use
var brake_in := 0.0
var steer_in := 0.0
var handbrake := false
var brake_hold := false
var lights_on := false
var damage := 0.0
var wrecked := false
var in_water := false                # also what tells vehicle_audio.gd that this is not a car

var stick := Vector2.ZERO            # x +1 left, y +1 nose up
var lever := 0.0                     # plane 0..1, stays; helicopter -1..1, while held
var mouse_stick := Vector2.ZERO      # air.gd's share of the stick from the mouse
var ground_ready := Callable()       # (Vector3) -> bool: is the solid ground loaded there (main's tiles)
var turn_back := 0.0                 # -1..1: air.gd turns it round at the edge of the map
var hands_off := false               # air.gd: a map or a list is open over the game: it flies straight on by itself
var may_board := Callable()          # () -> bool: air.gd says no while a job runs
var assist := true                   # the soft landing help

var rpm := 0.0                       # 0..1 of the propeller or rotor
var airspeed := 0.0
var speed := 0.0
var agl := 0.0                       # m over ground or water under it
var on_ground := false
var wheels_down := 0
var stalled := false
var stall_warning := false
var bank := 0.0                      # rad, left wing down is +
var pitch := 0.0
var flap := 0.0
var alpha := 0.0
var since_ground := 0.0              # s in the air

var _st: Dictionary = {}
var _parts := {}                     # DamageFx looks for this name
var _model := {}
var _boxes: Array[CollisionShape3D] = []
var _legs := []
var _k := 0.0
var _c := 0.0
var _ray := PhysicsRayQueryParameters3D.new()
var _speeds := PackedFloat32Array()
var _vels: Array[Vector3] = []
var _upset_t := 0.0
var _spin := 0.0
var _roll_ang := 0.0
var _ail := 0.0
var _elev := 0.0
var _rud := 0.0
var _vsi := 0.0
var _beacon := 0.0
var _shown := -1.0
var _still_t := 0.0
var _agl_t := 0.0
var _under := 0.0
var _was_ground := true
var _beam: SpotLight3D = null
var _cabin: OmniLight3D = null       # the small lamp over the dials, at night in the cockpit view
var _stall_t := 0.0
var _want_home := false              # R was pressed: done in the next physics step
var _hit_t := 0.0                    # s a wreck still counts as touching something


static func spawn(parent: Node, st: String, pos: Vector3, yaw := 0.0, colours := "estuary", reg := "") -> RigidBody3D:
	var a: RigidBody3D = load(SELF).new()
	a.set("style", st)
	a.set("scheme", colours)
	a.set("letters", reg)
	a.name = "Aircraft_" + (reg if reg != "" else st)
	parent.add_child(a)
	a.call("place", pos, Vector3(sin(yaw), 0.0, cos(yaw)))
	return a


func _ready() -> void:
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.1
	continuous_cd = true                 # 60 m/s is half a metre a tick
	contact_monitor = true
	max_contacts_reported = 6
	collision_layer = Layers.CARS
	collision_mask = Layers.WORLD | Layers.TERRAIN | Layers.CARS | trunks()
	_ray.collision_mask = Layers.SOLID | Layers.CARS
	set_style(style)


## The layer of tree trunks came with 2.6.0; nothing without it.
static func trunks() -> int:
	return int((Layers as Script).get_script_constant_map().get("TRUNKS", 0))


func set_style(s: String, _col := Color(-1, 0, 0)) -> void:
	style = s if AircraftModel.STYLES.has(s) else "dunlin"
	_st = AircraftModel.STYLES[style]
	mass = _st.mass
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = _st.cg
	var L: float = _st.len
	inertia = Vector3(L * L * 0.055, L * L * 0.075, L * L * 0.045) * mass
	_legs = _st.legs
	_k = mass * G / (SPRING * _legs.size())
	_c = 2.0 * 0.65 * sqrt(_k * mass / _legs.size())
	for b in _boxes:
		b.queue_free()
	_boxes.clear()
	for b in _st.boxes:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = b[1]
		cs.shape = bs
		cs.position = b[0]
		add_child(cs)
		_boxes.append(cs)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.45
	physics_material_override = pm
	if _model.has("root"):
		(_model.root as Node).queue_free()
	_model = AircraftModel.build(style, scheme, letters)
	add_child(_model.root)
	_parts = {"root": _model.root, "front": 1.0}
	AircraftModel.set_lod(_model, 0.0)
	_shown = -1.0
	if _beam == null:
		_beam = SpotLight3D.new()
		_beam.light_color = Color(1.0, 0.95, 0.85)
		_beam.light_energy = 9.0
		_beam.spot_range = 90.0
		_beam.spot_angle = 24.0
		_beam.shadow_enabled = false
		_beam.visible = false
		add_child(_beam)
	_beam.transform = Transform3D(Basis.looking_at(Vector3(0, -0.12, 1), Vector3.UP), Vector3(0, 0.9, L * 0.32))
	set_lights(lights_on)


func is_heli() -> bool:
	return _st.kind == "heli"


func stats() -> Dictionary:
	return _st


# ---------- the vehicle interface (boat.gd, car_entry.gd) ----------

func fwd() -> Vector3:
	return global_transform.basis.z


## Standing at pos (the ground point under it), nose along dir, engine off, whole.
func place(pos: Vector3, dir: Vector3) -> void:
	dir.y = 0.0
	dir = dir.normalized() if dir.length() > 0.01 else Vector3.BACK
	global_transform = Transform3D(Basis.looking_at(-dir, Vector3.UP), pos + Vector3.UP * (0.02 - SPRING * 0.0))
	_reset_motion()
	repair()


## In the air at pos, level, at `v` m/s (tests, and an aircraft that was saved flying).
func place_flying(pos: Vector3, dir: Vector3, v: float) -> void:
	place(pos, dir)
	freeze = false
	linear_velocity = fwd() * v
	rpm = 1.0
	lever = 0.0 if is_heli() else 0.7
	on_ground = false
	_was_ground = false


func _reset_motion() -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	lever = 0.0
	stick = Vector2.ZERO
	mouse_stick = Vector2.ZERO
	turn_back = 0.0
	rpm = 0.0
	stalled = false
	_set_warning(false)
	_speeds.clear()
	_vels.clear()
	_upset_t = 0.0
	_still_t = 0.0
	_agl_t = 0.0
	_hit_t = 0.0
	on_ground = true
	_was_ground = true
	in_water = false


func repair() -> void:
	damage = 0.0
	wrecked = false
	_speeds.clear()
	_vels.clear()
	_upset_t = 0.0


## Only noted here: a place set while a key is being handled is overwritten by the physics engine's own.
func unstick() -> void:
	_want_home = is_physics_processing()


func set_lights(on: bool) -> void:
	lights_on = on
	if _model.has("lamps"):
		for k in ["lamp_red", "lamp_green", "lamp_white"]:
			(_model.lamps[k] as StandardMaterial3D).emission_energy_multiplier = 5.0 if on else 0.0
	if _beam:
		_beam.visible = on


func cabin(on: bool) -> void:
	if _cabin == null:
		if not on: return
		_cabin = OmniLight3D.new()
		_cabin.light_color = Color(1.0, 0.84, 0.7)
		_cabin.light_energy = 0.1
		_cabin.light_specular = 0.1
		_cabin.omni_range = 1.1
		_cabin.shadow_enabled = false
		add_child(_cabin)
	_cabin.position = eye_local() + Vector3(0.28, -0.14, 0.4)
	if _cabin.visible != on: _cabin.visible = on


func seat_local() -> Vector3:
	return _st.seat


func eye_local() -> Vector3:
	return _st.eye


## Where he steps from and to: beside the cabin, behind the wing of a low-winged one.
func board_local(side: float) -> Vector3:
	return Vector3(side * (float(_st.hw) + 0.55), 0.0, float((_st.seat as Vector3).z) - (0.9 if style == "dunlin" else 0.0))


func boardable() -> bool:
	return not auto_input and not wrecked and on_ground and linear_velocity.length() < 1.5 and (not may_board.is_valid() or bool(may_board.call()))


func gap(p: Vector3) -> float:
	var l := global_transform.affine_inverse() * p
	if absf(l.y) > 2.5:
		return INF
	var dx := maxf(absf(l.x) - float(_st.hw), 0.0)
	var dz := maxf(absf(l.z + 0.6) - 2.0, 0.0)          # at the cabin, not at the tail
	return Vector2(dx, dz).length()


## A free place on the ground beside it, [Vector3] or [] (as boat.gd): the pilot's side first.
func exit_spot(exclude: Array = []) -> Array:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid()]
	for r in exclude:
		if r is RID: ex.append(r)
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Layers.SOLID
	ray.exclude = ex
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = Layers.WORLD | Layers.CARS | Layers.PEOPLE | trunks()
	q.exclude = ex
	var z0 := board_local(-1.0).z
	for c in [Vector2(-1, 0), Vector2(1, 0), Vector2(-1, -1.2), Vector2(1, -1.2), Vector2(-1.8, 0.8), Vector2(1.8, 0.8), Vector2(-2.6, -2.0), Vector2(2.6, -2.0), Vector2(0, 4.2), Vector2(0, -6.0)]:
		var w := global_position + Basis(Vector3.UP, atan2(fwd().x, fwd().z)) * Vector3(c.x * (float(_st.hw) + 0.55), 0.0, z0 + c.y)
		ray.from = w + Vector3.UP * 2.2
		ray.to = w + Vector3.DOWN * 3.0
		var hit := space.intersect_ray(ray)
		var g := NAN
		if not hit.is_empty():
			if (hit.normal as Vector3).y > 0.6: g = (hit.position as Vector3).y
		elif not _solid_here(w):
			g = Terrain.ground(w.x, w.z)
		if is_nan(g) or (Boat.water_at(w.x, w.z) and g < Terrain.water_level + 0.05):
			continue
		q.transform = Transform3D(Basis(), Vector3(w.x, g + 0.18 + cap.height * 0.5, w.z))
		if space.intersect_shape(q, 1).is_empty():
			return [Vector3(w.x, g, w.z)]
	return []


# ---------- flying ----------

func _read_input(dt: float) -> void:
	if hands_off:
		stick = Vector2.ZERO
		mouse_stick = Vector2.ZERO
		if is_heli(): lever = 0.0
		handbrake = false
		brake_in = 1.0 if on_ground and lever <= 0.01 else 0.0
		return
	var s := func(a: StringName) -> float: return Input.get_action_strength(a) if InputMap.has_action(a) else 0.0
	stick.x = clampf(s.call(&"air_left") - s.call(&"air_right") + mouse_stick.x, -1.0, 1.0)
	stick.y = clampf(s.call(&"air_up") - s.call(&"air_down") + mouse_stick.y, -1.0, 1.0)
	var up: float = s.call(&"air_power")
	var dn: float = s.call(&"air_less")
	if is_heli():
		lever = up - dn
		brake_in = 0.0
	else:
		lever = clampf(lever + (up - dn) * dt * 0.75, 0.0, 1.0)
		brake_in = dn if lever <= 0.01 else 0.0
	handbrake = InputMap.has_action(&"air_brake") and Input.is_action_pressed(&"air_brake")
	if handbrake: brake_in = 1.0


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_L and driver_present and not auto_input:
		set_lights(not lights_on)


func _solid_here(p: Vector3) -> bool:
	return not ground_ready.is_valid() or bool(ground_ready.call(p))


func _physics_process(dt: float) -> void:
	if freeze:
		if driver_present: freeze = false
		else: return
	if _want_home:
		_want_home = false
		reset_wanted.emit()
	if auto_input:
		pass
	elif driver_present:
		_read_input(dt)
	else:
		stick = Vector2.ZERO
		lever = 0.0
		brake_in = 1.0
	if wrecked:
		stick = Vector2.ZERO
		lever = 0.0
		brake_in = 1.0
	steer_in = stick.x
	var xf := global_transform
	var b := xf.basis.orthonormalized()
	var v := linear_velocity
	speed = v.dot(b.z)
	airspeed = v.length()
	pitch = asin(clampf(b.z.y, -1.0, 1.0))
	bank = atan2(-b.x.y, b.y.y)
	_ground_under(dt)
	_wheels(b, v, dt)
	_water(v, dt)
	# engine
	var alive := not wrecked and not in_water and (driver_present or auto_input)
	var want := 0.0
	if alive:
		want = 1.0 if is_heli() else 0.28 + 0.72 * lever
	rpm = move_toward(rpm, want, dt * ((0.3 if is_heli() else 1.1) if want > rpm else 0.45))
	throttle_in = 0.0 if not alive else ((0.55 + 0.35 * absf(lever)) if is_heli() else lever)
	if wrecked and not in_water: _fall(b, v, dt)
	elif is_heli(): _fly_heli(b, v, dt, alive)
	else: _fly_plane(b, v, dt, alive)
	_track_damage(dt)
	# empty and standing still: it costs nothing more
	if not driver_present and not auto_input and v.length() < 0.15 and angular_velocity.length() < 0.1 and (on_ground or get_contact_count() > 0):
		_still_t += dt
		if _still_t > 1.5 and rpm <= 0.01:
			freeze = true
			_still_t = 0.0
	else:
		_still_t = 0.0


## Height over what is below: looked at eight times a second, buildings and trees' trunks count within 40 m.
func _ground_under(dt: float) -> void:
	_agl_t -= dt
	var p := global_position
	if _agl_t <= 0.0:
		_agl_t = 0.125
		var g := maxf(Terrain.ground(p.x, p.z), Terrain.water_level if Boat.water_at(p.x, p.z) else -INF)
		_ray.from = p + Vector3.UP * 0.5
		_ray.to = p + Vector3.DOWN * 40.0
		_ray.exclude = [get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(_ray)
		if not hit.is_empty():
			g = (hit.position as Vector3).y if _solid_here(p) else maxf(g, (hit.position as Vector3).y)
		_under = g
	agl = p.y - _under


func _wheels(b: Basis, v: Vector3, dt: float) -> void:
	var space := get_world_3d().direct_space_state
	var n := _legs.size()
	wheels_down = 0
	if agl > 6.0 and since_ground > 1.0:
		_was_ground = false
		on_ground = false
		since_ground += dt
		return
	var solid := _solid_here(global_position)
	var load_n := 0.0
	var nrm := Vector3.UP
	var com := global_transform * center_of_mass
	_ray.exclude = [get_rid()]
	for i in n:
		var foot: Vector3 = global_transform * (_legs[i] as Vector3)
		var top := foot + b.y * 0.7
		_ray.from = top
		_ray.to = foot - b.y * SPRING
		var hit := space.intersect_ray(_ray)
		var give := 0.0
		var hn := Vector3.UP
		if not hit.is_empty():
			give = SPRING + 0.7 - top.distance_to(hit.position)
			hn = hit.normal
		elif not solid:
			give = Terrain.ground(foot.x, foot.z) - (foot.y - SPRING)
		if give <= 0.0:
			continue
		wheels_down += 1
		nrm = hn
		var r := foot - com
		var vp := v + angular_velocity.cross(r)
		var push := _k * minf(give, TRAVEL) + (_k * 3.0 * (give - TRAVEL) if give > TRAVEL else 0.0) - _c * vp.dot(hn)
		push = clampf(push, 0.0, mass * G * 4.0)
		load_n += push
		apply_force(hn * push, foot - global_position)
	on_ground = wheels_down >= 2
	if on_ground:
		if not _was_ground:
			var sink := -v.dot(nrm)
			touched_down.emit(sink)
			if sink > SINK_OK: _hurt((sink - SINK_OK) * SINK_PER)
		_was_ground = true
		since_ground = 0.0
	else:
		since_ground += dt
		if since_ground > 0.35: _was_ground = false
	if wheels_down == 0:
		return
	# rolling: free ahead, held sideways; grass drags a little; brakes; and it stands still on a slope
	var share := clampf(load_n / (mass * G), 0.0, 1.5)
	var f := (b.z - nrm * b.z.dot(nrm)).normalized()
	var side := nrm.cross(f)
	var vf := v.dot(f)
	var vs := v.dot(side)
	var fr := Vector3.ZERO
	if is_heli():
		fr = -(f * vf + side * vs) * mass * 5.0 * clampf(1.0 - rpm * maxf(lever, 0.0), 0.0, 1.0) * share
		if lever <= 0.05: fr += (Vector3.UP * G - nrm * G * nrm.y) * mass * share
	else:
		fr = -side * vs * mass * 7.0 * share
		var stop := 0.22 + 4.8 * brake_in
		if absf(vf) > 0.05: fr -= f * signf(vf) * mass * minf(stop, absf(vf) / dt) * share
		if (brake_in > 0.3 or lever < 0.02) and absf(vf) < 0.6:
			fr += (Vector3.UP * G - nrm * G * nrm.y) * mass * share - f * vf * mass * 4.0
	apply_central_force(fr)


## A wreck: no lift, nothing levels it. In the air it drops with its speed going; once it has touched something it
## scrapes along, is thrown up no more than the ground rises, and lies still within seconds.
func _fall(b: Basis, v: Vector3, dt: float) -> void:
	_hit_t = 1.0 if on_ground or wheels_down > 0 or get_contact_count() > 0 else maxf(_hit_t - dt, 0.0)
	var flat := Vector3(v.x, 0.0, v.z)
	apply_central_force(-flat * mass * (1.6 if _hit_t > 0.0 else 0.5))
	if v.y < 0.0:
		# a rotor still brakes the fall while it turns
		var brake := -v.y * 1.15 * clampf(rpm / 0.5, 0.5, 1.0) if is_heli() else v.y * v.y * 0.011
		apply_central_force(Vector3.UP * mass * brake)
	elif _hit_t > 0.0:
		var p := global_position
		var rise := maxf((Terrain.ground(p.x + v.x * 0.1, p.z + v.z * 0.1) - Terrain.ground(p.x, p.z)) * 10.0, 0.0) + 0.3
		if v.y > rise: apply_central_force(Vector3.DOWN * mass * (v.y - rise) * 20.0)
	_angular(b, Vector3.ZERO, 2.5 if _hit_t > 0.0 else 0.3)


func _angular(b: Basis, w: Vector3, k: float) -> void:
	# towards the turning speed w, about each axis by its own inertia
	var e := b.inverse() * (w - angular_velocity)
	apply_torque(b * (Vector3(e.x * inertia.x, e.y * inertia.y, e.z * inertia.z) * k))


func _set_warning(on: bool) -> void:
	if on != stall_warning:
		stall_warning = on
		stall_changed.emit(on)


func _fly_plane(b: Basis, v: Vector3, dt: float, alive: bool) -> void:
	var V := maxf(airspeed, 0.1)
	var vs: float = _st.stall
	var sx := clampf(stick.x + turn_back, -1.0, 1.0)
	var sy := stick.y
	alpha = atan2(-v.dot(b.y), maxf(v.dot(b.z), 0.5)) if V > 3.0 else 0.0
	# flaps by themselves: slow, or slowing down to land
	var fl := clampf((34.0 - V) / 9.0, 0.0, 1.0) * (0.45 if lever > 0.6 else 1.0) if V > 8.0 or on_ground and lever > 0.3 else 0.0
	flap = move_toward(flap, fl, dt * 0.5)
	var lifting := 1.0 + 0.14 * flap
	# lift and drag as accelerations; 1 g at the stalling angle and the stalling speed
	var a := (alpha + ZERO_LIFT) / (STALL_ANGLE + ZERO_LIFT)
	var over := alpha - STALL_ANGLE
	if over > 0.0: a = lerpf(1.0, 0.55, clampf(over / 0.14, 0.0, 1.0))
	a = clampf(a, -0.8, 1.0)
	var q := (V / vs) * (V / vs)
	var lift := minf(G * q * a * lifting, G * 4.0)
	if V > 2.0:
		var vh := v / V
		var up := (b.y - vh * b.y.dot(vh))
		if up.length() > 0.05: apply_central_force(up.normalized() * lift * mass)
		var top: float = _st.top
		var cd: float = float(_st.power) / (top * top * top)
		var drag := cd * V * V * (1.0 + 0.5 * flap) + 5.6 * lift * lift / maxf(V * V, 150.0) + (1.6 if over > 0.0 else 0.0)
		apply_central_force(-vh * minf(drag, V / dt * 0.5) * mass)
		apply_central_force(-b.x * v.dot(b.x) * mass * clampf(V / vs, 0.0, 1.5) * 1.4)
	if alive:
		var weak := 1.0 - 0.45 * clampf((damage - 40.0) / 60.0, 0.0, 1.0)
		apply_central_force(b.z * lever * weak * minf(float(_st.push), float(_st.power) / maxf(V, 8.0)) * mass * clampf(rpm * 1.2, 0.0, 1.0))
	# slow flight: warn, then stall
	var n := clampf(1.0 / maxf(cos(bank), 0.35), 1.0, 2.6)
	var vmin := vs * sqrt(n / lifting)
	var flying := not on_ground and since_ground > 0.6 and agl > 1.5
	_set_warning(flying and not wrecked and (V < vmin * 1.18 or alpha > STALL_ANGLE - 0.045))
	if flying and alpha > STALL_ANGLE and V < vmin * 1.12:
		if not stalled: _stall_t = 0.0
		stalled = true
	if stalled:
		_stall_t += dt
		if (V > vmin * 1.12 and alpha < STALL_ANGLE - 0.03) or on_ground: stalled = false
	# what the stick asks for
	var gamma := sy * (CLIMB if sy > 0.0 else DIVE)
	if flying and sy < 0.45 and agl > FLARE_H and V < vmin * 1.38: gamma = minf(gamma, (V - vmin * 1.38) * 0.03)   # hands off it keeps its speed
	if assist and absf(sy) < 0.05 and lever > 0.8 and agl < 45.0: gamma = 0.07        # full power near the ground: he wants to go up
	if assist and flying and not stalled and agl < FLARE_H and lever < 0.55 and sy > -0.5:
		var soft := -atan((0.7 + agl * 0.42) / V)
		gamma = maxf(gamma, soft)                                   # round out
		if lever < 0.25 and sy < 0.1: gamma = maxf(soft, -atan(2.4 / V))   # and with the power off, down it goes
	var most := STALL_ANGLE + (0.10 if sy > 0.45 else -0.05)
	var need := clampf(cos(gamma) * n / maxf(q * lifting, 0.05), -0.5, 1.6) * (STALL_ANGLE + ZERO_LIFT) - ZERO_LIFT
	var pt := gamma + minf(need, most) * cos(bank)
	var bt := sx * MAX_BANK
	if agl < 14.0: bt = clampf(bt, -0.5, 0.5) if agl > 4.0 else clampf(bt, -0.16, 0.16)
	if stalled:
		pt = -0.16 if agl > 14.0 else 0.03                          # low down it only mushes: no time to dive
		bt = sx * 0.3 + 0.22 * sin(_stall_t * 2.3)
	var hold := clampf((V - 7.0) / (vs * 0.75), 0.0, 1.0)
	var w := Vector3.ZERO
	var level := Vector3(b.x.x, 0.0, b.x.z)
	level = level.normalized() if level.length() > 0.05 else b.x
	if on_ground:
		# steering wheel; the nose comes up only when he pulls or it wants to fly anyway
		var turn := sx * clampf(absf(speed) / 6.0, 0.0, 0.85) / (1.0 + maxf(speed - 8.0, 0.0) * 0.09) * signf(speed + 0.01)
		w = Vector3.UP * turn
		if V > vs * 0.85 and (sy > 0.1 or V > vs * 1.22):
			var up_t := minf(maxf(sy, 0.45) * 0.24, STALL_ANGLE - 0.03)
			w -= level * clampf((up_t - pitch) * 2.5, -0.4, 0.35)
			_angular(b, w, 5.0 * hold)
		else:
			apply_torque(Vector3.UP * (turn - angular_velocity.y) * inertia.y * 7.0)
	else:
		w = Vector3.UP * (G * tan(clampf(bank, -1.1, 1.1)) / maxf(V, 14.0)) * hold
		w -= level * clampf((pt - pitch) * 2.4, -0.7, 0.6)
		w -= b.z * clampf((bt - bank) * 2.6, -float(_st.roll), float(_st.roll))
		_angular(b, w, 5.5 * hold)
		# hardly any air over the tail: the nose falls
		if hold < 0.6: apply_torque(b.x * inertia.x * (0.6 - hold) * 1.2)
	_ail = lerpf(_ail, clampf((bt - bank) * 1.6, -1.0, 1.0) if not on_ground else sx * 0.8, minf(1.0, dt * 9.0))
	_elev = lerpf(_elev, clampf((pt - pitch) * 2.0 + sy * 0.6, -1.0, 1.0) if not on_ground else sy, minf(1.0, dt * 9.0))
	_rud = lerpf(_rud, clampf(sx * (0.35 if not on_ground else 0.9), -1.0, 1.0), minf(1.0, dt * 9.0))


func _fly_heli(b: Basis, v: Vector3, dt: float, alive: bool) -> void:
	var sx := clampf(stick.x + turn_back, -1.0, 1.0)
	var r := clampf((rpm - 0.55) / 0.35, 0.0, 1.0)
	stalled = false
	var flat := Vector3(b.z.x, 0.0, b.z.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.BACK
	var left := Vector3.UP.cross(flat)
	var vf := v.dot(flat)
	var vl := v.dot(left)
	if not alive or r <= 0.0:
		# no engine: the rotor still brakes the fall, but it turns under it
		if not on_ground:
			var turning := clampf(rpm / 0.5, 0.5, 1.0)
			apply_central_force(Vector3.UP * mass * maxf(-v.y, 0.0) * 1.15 * turning)
			apply_central_force(-v * mass * 0.05)
			_angular(b, Vector3.UP * (1.5 if wrecked else 0.0), 0.7 * turning)
		return
	var climb := lever * (6.0 if lever > 0.0 else 5.5)
	if on_ground and lever <= 0.05:
		apply_central_force(Vector3.UP * mass * G * 0.35 * r)         # resting light on its skids
		_angular(b, Vector3.ZERO, 1.0)
		return
	if climb < 0.0 and assist: climb = maxf(climb, -(0.9 + maxf(agl, 0.0) * 0.55))
	var az := clampf((climb - v.y) * 2.4, -6.5, 6.5)
	var up := maxf(b.y.y, 0.55)
	apply_central_force(b.y * mass * minf((G + az) / up, G * 1.9) * r)
	# nose down to go, nose up to stop; let go: level, and below a run it stops over the spot
	var pt := 0.0
	if stick.y > 0.02: pt = stick.y * 0.30
	elif stick.y < -0.02: pt = stick.y * 0.385
	else: pt = clampf(vf * 0.028, -0.16, 0.16)
	var top: float = _st.top
	var V := v.length()
	if V > 0.5:
		var flatv := Vector3(v.x, 0.0, v.z)
		apply_central_force(-flatv * flatv.length() * mass * G * 0.404 / (top * top))
	apply_central_force(-left * vl * mass * 0.9 * r)
	var bt := sx * lerpf(0.10, 0.62, clampf(vf / 25.0, 0.0, 1.0))
	if agl < 5.0:
		bt = clampf(bt, -0.12, 0.12)
		pt = clampf(pt, -0.24, 0.16)
	var yaw := sx * lerpf(1.25, 0.25, clampf(absf(vf) / 25.0, 0.0, 1.0)) + G * tan(clampf(bank, -0.9, 0.9)) / maxf(absf(vf), 18.0) * clampf(vf / 12.0, 0.0, 1.0)
	var level := left
	var w := Vector3.UP * yaw
	w -= level * clampf((pt - pitch) * 2.4, -0.8, 0.8)
	w -= b.z * clampf((bt - bank) * 2.6, -1.4, 1.4)
	_angular(b, w, 5.0 * r)
	_ail = lerpf(_ail, sx, minf(1.0, dt * 9.0))
	_elev = lerpf(_elev, stick.y, minf(1.0, dt * 9.0))


func _water(v: Vector3, _dt: float) -> void:
	var p := global_position
	if p.y > Terrain.water_level + 0.35 or not Boat.water_at(p.x, p.z) or Boat.bed_y(p.x, p.z) > Terrain.water_level - 0.2:
		return
	# on a deck over the water it stands on that
	if on_ground: return
	if not in_water:
		in_water = true
		_hurt(100.0)
	var deep := clampf(Terrain.water_level + 0.35 - p.y, 0.0, 1.2)
	apply_central_force(Vector3.UP * mass * G * deep * 1.25 - v * mass * 2.2)
	_angular(global_transform.basis.orthonormalized(), Vector3.ZERO, 1.5)


# ---------- damage (car.gd's rules) ----------

func _hurt(points: float) -> void:
	if points <= 0.0 or wrecked: return
	damage = minf(100.0, damage + points)
	crashed.emit(points)
	if damage >= 100.0: _wreck()


func _wreck() -> void:
	if wrecked: return
	wrecked = true
	damage = 100.0
	stalled = false
	_set_warning(false)
	wrecked_now.emit()


func _track_damage(dt: float) -> void:
	var v := linear_velocity
	var keep := maxi(2, ceili(DENT_WINDOW / maxf(dt, 0.001)) + 1)
	_vels.append(v)
	if _vels.size() > keep: _vels = _vels.slice(_vels.size() - keep)
	if get_contact_count() > 0 and not in_water:
		# the body has touched something: all of the change of speed counts, up and down too
		var fall := 0.0
		for u in _vels: fall = maxf(fall, (u - v).length())
		if fall > DENT_DV:
			_hurt((fall - DENT_DV) * DENT_PER)
			_vels.clear()
			_vels.append(v)
		if is_heli() and rpm > 0.5 and not on_ground and v.length() > 1.0: _hurt(18.0 * dt)       # blades
	_upset_t = _upset_t + dt if global_transform.basis.y.y < 0.2 and airspeed < 6.0 else 0.0
	if _upset_t > 3.0: _wreck()


# ---------- looks ----------

func set_lod(dist: float) -> void:
	AircraftModel.set_lod(_model, dist)


func _process(dt: float) -> void:
	if absf(damage - _shown) > 0.5 or (wrecked and _shown < 200.0) or (not wrecked and _shown >= 200.0):
		_shown = 200.0 if wrecked else damage
		AircraftModel.set_damage(_model, scheme, damage, wrecked)
	if freeze and rpm <= 0.0 and _spin == 0.0: return
	var fast := rpm > 0.32
	var heli := is_heli()
	_spin = wrapf(_spin + dt * TAU * rpm * (6.6 if heli else 17.0), 0.0, TAU) if rpm > 0.0 else _spin
	var disc := "rotor_disc" if heli else "prop_disc"
	AircraftModel.show_part(_model, disc, fast)
	if heli:
		AircraftModel.show_part(_model, "trotor_disc", fast)
		AircraftModel.show_part(_model, "trotor", not fast)
		AircraftModel.turn(_model, "rotor", Vector3.UP, _spin)
		AircraftModel.turn(_model, "trotor", Vector3.RIGHT, _spin * 4.0)
	else:
		AircraftModel.show_part(_model, "prop", rpm < 0.6)
		AircraftModel.turn(_model, "prop", Vector3.BACK, _spin)
	if int(_model.lod) < 2:
		AircraftModel.turn(_model, "ail_l", Vector3.RIGHT, _ail * 0.38)
		AircraftModel.turn(_model, "ail_r", Vector3.RIGHT, -_ail * 0.38)
		AircraftModel.turn(_model, "elev", Vector3.RIGHT, _elev * 0.42)
		AircraftModel.turn(_model, "rudder", Vector3.UP, -_rud * 0.42)
		AircraftModel.turn(_model, "flap_l", Vector3.RIGHT, -flap * 0.6)
		AircraftModel.turn(_model, "flap_r", Vector3.RIGHT, -flap * 0.6)
		if on_ground and not heli:
			_roll_ang = wrapf(_roll_ang + speed * dt / 0.2, 0.0, TAU)
			for w in ["wheel_l", "wheel_r", "wheel_n"]: AircraftModel.turn(_model, w, Vector3.RIGHT, _roll_ang)
			AircraftModel.turn(_model, "leg_n", Vector3.UP, stick.x * 0.4)
	if int(_model.lod) == 0:
		_vsi = lerpf(_vsi, linear_velocity.y, minf(1.0, dt * 3.0))
		for s in ["stick_l", "stick_r"]:
			AircraftModel.turn(_model, s, Vector3(-_elev, 0.0, -_ail).normalized() if absf(_elev) + absf(_ail) > 0.01 else Vector3.RIGHT, 0.26 * Vector2(_elev, _ail).length())
		# the needles: clockwise for the pilot is + about the way he looks
		AircraftModel.turn(_model, "nd_speed", Vector3.BACK, deg_to_rad(-135.0 + 270.0 * clampf(airspeed / 80.0, 0.0, 1.0)))
		AircraftModel.turn(_model, "nd_alt", Vector3.BACK, deg_to_rad(-135.0 + 270.0 * clampf(agl / 600.0, 0.0, 1.0)))
		AircraftModel.turn(_model, "nd_vsi", Vector3.BACK, deg_to_rad(-90.0 + 135.0 * clampf(_vsi / 10.0, -1.0, 1.0)))
		AircraftModel.turn(_model, "nd_rpm", Vector3.BACK, deg_to_rad(-135.0 + 270.0 * clampf(rpm, 0.0, 1.0)))
		AircraftModel.turn(_model, "nd_att", Vector3.BACK, bank)
	_beacon = fposmod(_beacon + dt, 1.1)
	(_model.lamps.lamp_beacon as StandardMaterial3D).emission_energy_multiplier = 7.0 if rpm > 0.05 and _beacon < 0.12 else 0.0
