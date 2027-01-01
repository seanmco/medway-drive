extends VehicleBody3D
## A hire kart (2.8.0). Its own vehicle beside scripts/car.gd, which it does not touch or use: one gear, no doors, boot, lamps,
## fuel, mods or weapons. Numbers: data/karts/hire_kart.tres (kart_spec.gd). Looks: kart_kit.gd.
##
## In the game a kart stands in main.gd's `boats`: the list of vehicles that are not `car`. car_entry.gd gets the player into
## and out of those without doors, and everything that belongs to cars alone (roof gun, tuning, speed cameras, time trials,
## damage, "back on the road") already stands aside for them. So the names car_entry and main use on a boat are here too:
## driver_present, auto_input, seat_local(), eye_local(), board_local(), exit_spot(), gap(), boardable(), unstick().
##
## Driving: raycast wheels as the cars', on very short, hard springs, so that kerbs are felt but do not throw it. The push of the
## tyres sideways is limited by their grip (front_slip, rear_slip), a little less behind on the brakes and on the pedal in a
## tight bend: it slides a little. It cannot lean (roll_influence 0, a low centre of mass) and is held down when a wheel is off.
## Nothing here assumes level ground. What the ground is (track, kerb, grass) is asked of `ground_of`, set by the circuit.

const Spec = preload("res://scripts/karts/kart_spec.gd")
const Kit = preload("res://scripts/karts/kart_kit.gd")
const Layers = preload("res://scripts/layers.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")
const SPEC := "res://data/karts/hire_kart.tres"
const IS_KART := true
enum { TRACK, KERB, GRASS }

## R was pressed, or it lies upside down: whoever runs the circuit puts it back.
signal put_back(kart: Node3D)

const BACK := 0.945           # m: the body behind and before the middle, and to each side
const NOSE := 0.996
const HALF := 0.69
const STEER_WHEEL := 3.0      # the steering wheel turns this much more than the front wheels (kart_kit.gd pose)

var spec: Spec = null
var style := "kart"
var paint := Color("#b3161a"):
	set(v):
		paint = v
		if _look != null: Kit.paint(self, v)
var driver_present := false:
	set(v):
		driver_present = v
		if v:
			handbrake = false
			brake_in = 0.0
var auto_input := false       # a computer driver or a test drives it: the player cannot get in
var throttle_in := 0.0
var brake_in := 0.0
var steer_in := 0.0           # +1 left
var handbrake := false
var brake_hold := false
var top_speed := 20.0
var rpm := 1600.0
var gear := 0
var damage := 0.0             # (a kart takes no damage)
var wrecked := false
var lights_on := false
var steer_angle := 0.0
var wheels: Array[VehicleWheel3D] = []
var ground_of := Callable()   # (position) -> TRACK, KERB or GRASS
var ground := TRACK
var airborne := 0.0           # s with no wheel down
var _look: Node3D = null
var _wheel_node: Node3D = null     # the steering wheel
var _rest_steer := Basis()
var _marks := {}              # name -> Vector3, from the model
var _flip_t := 0.0
var _good := Transform3D.IDENTITY


func _init() -> void:
	name = "Kart"


func _ready() -> void:
	spec = load(SPEC)
	top_speed = spec.top_speed
	rpm = spec.idle_rpm
	mass = spec.mass
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp = 0.3
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.16, -0.06)
	inertia = Vector3(0.30, 0.34, 0.24) * mass
	can_sleep = false
	collision_layer = Layers.CARS
	collision_mask = Layers.CAR_MASK
	var pm := PhysicsMaterial.new()      # rubber bumpers that slide along tyres and each other, and do not spring back
	pm.friction = 0.15
	pm.bounce = 0.05
	physics_material_override = pm
	_make_shape()
	_look = Kit.kart(paint)
	add_child(_look)
	for m in _look.get_children():
		if m is Marker3D: _marks[String(m.name)] = (m as Marker3D).position
	_wheel_node = _look.get_node("SteeringWheel")
	_rest_steer = _wheel_node.basis
	_make_wheels()


## The bumpers all round as one rounded slab, clear of kerbs below and as high as the seat's sides: corners cut, so that it
## slides off a tyre wall or another kart and does not hook in.
func _make_shape() -> void:
	var pts := PackedVector3Array()
	for lay in [[0.10, 0.14], [0.17, 0.0], [0.40, 0.02], [0.62, 0.34]]:
		var y: float = lay[0]
		var cut: float = lay[1]
		for p in [Vector2(HALF, 0.55), Vector2(0.42, NOSE), Vector2(HALF, -0.70), Vector2(0.50, -BACK)]:
			for sx in [-1.0, 1.0]:
				pts.append(Vector3((p.x - cut) * sx, y, p.y - signf(p.y) * cut))
	var c := ConvexPolygonShape3D.new()
	c.points = pts
	c.margin = 0.02
	var n := CollisionShape3D.new()
	n.shape = c
	add_child(n)


func _make_wheels() -> void:
	for wd in [["FR", -1.0, true], ["FL", 1.0, true], ["RR", -1.0, false], ["RL", 1.0, false]]:
		var front: bool = wd[2]
		var w := VehicleWheel3D.new()
		var r := spec.wheel_radius if front else spec.wheel_radius_rear
		w.position = Vector3(wd[1] * (spec.wheel_x if front else spec.wheel_x_rear), spec.wheel_y + r - spec.wheel_radius,
			spec.wheel_z_front if front else -spec.wheel_z_rear)
		w.use_as_steering = front
		w.use_as_traction = not front
		w.wheel_radius = r
		w.wheel_rest_length = spec.susp_rest
		w.suspension_travel = spec.susp_travel
		w.suspension_stiffness = spec.susp_stiffness
		w.suspension_max_force = spec.susp_max_force
		w.damping_compression = spec.damp_compression
		w.damping_relaxation = spec.damp_relaxation
		w.wheel_roll_influence = spec.roll_influence
		w.wheel_friction_slip = spec.front_slip if front else spec.rear_slip
		add_child(w)
		wheels.append(w)
		# the drawn wheel hangs on the real one, which steers, rolls and springs it
		var n: Node3D = _look.get_node("Wheel_" + String(wd[0]))
		_look.remove_child(n)
		n.transform = Transform3D.IDENTITY
		for mi in n.get_children():
			(mi as MeshInstance3D).custom_aabb = AABB()     # (the kit's box is the whole kart's: turning with the wheel it would flicker)
		w.add_child(n)


# ---------- the vehicle interface (car_entry.gd, main.gd, vehicle_audio.gd) ----------

func fwd() -> Vector3:
	return global_transform.basis.z


## Stand it at pos on ground with the normal up, nose along dir.
func place(pos: Vector3, dir: Vector3, up := Vector3.UP) -> void:
	dir = (dir - up * dir.dot(up)).normalized()
	if not dir.is_finite() or dir.length() < 0.5: dir = Vector3.FORWARD
	var xf := Transform3D(Basis(up.cross(dir).normalized(), up, dir), pos)
	global_transform = xf
	_good = xf
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xf)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	steer_angle = 0.0
	throttle_in = 0.0
	brake_in = 0.0
	steer_in = 0.0
	rpm = spec.idle_rpm if spec != null else 1600.0
	_flip_t = 0.0
	airborne = 0.0
	reset_physics_interpolation()


func repair() -> void:
	pass


func set_lights(_on: bool) -> void:
	pass            # (a hire kart has no lamps)


func mark(n: String) -> Vector3:
	return _marks.get(n, Vector3.ZERO)


## Hips of the driver, in the kart's space.
func seat_local() -> Vector3:
	return mark("Seat_Driver") + Vector3(0.0, 0.085, -0.02)


func eye_local() -> Vector3:
	return Vector3(0.0, 0.80, 0.02)


func board_local(side: float) -> Vector3:
	return Vector3(signf(side) * (HALF + 0.35), 0.0, -0.1)


func boardable() -> bool:
	return not auto_input


func gap(p: Vector3) -> float:
	var l := global_transform.affine_inverse() * p
	if absf(l.y) > 2.0: return INF
	return Vector2(maxf(absf(l.x) - HALF, 0.0), maxf(maxf(l.z - NOSE, -BACK - l.z), 0.0)).length()


## Ground beside the kart with room to stand: [point], or [] if there is none.
func exit_spot(exclude: Array = []) -> Array:
	var space := get_world_3d().direct_space_state
	var ex: Array[RID] = [get_rid()]
	for r in exclude:
		if r is RID: ex.append(r)
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.5
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	q.collision_mask = Layers.PERSON_MASK
	q.exclude = ex
	for c in [Vector3(1.05, 0, -0.1), Vector3(-1.05, 0, -0.1), Vector3(1.5, 0, -0.1), Vector3(-1.5, 0, -0.1), Vector3(0, 0, -1.5), Vector3(0, 0, 1.6), Vector3(0, 0, -2.2)]:
		var w: Vector3 = global_transform * c
		var ray := PhysicsRayQueryParameters3D.create(w + Vector3.UP * 1.4, w + Vector3.DOWN * 1.6, Layers.SOLID, ex)
		var hit := space.intersect_ray(ray)
		if hit.is_empty() or (hit.normal as Vector3).y < 0.7: continue
		var g: Vector3 = hit.position
		q.transform = Transform3D(Basis(), g + Vector3.UP * 0.95)
		if space.intersect_shape(q, 1).is_empty():
			return [g]
	return []


func no_exit_words() -> String:
	return "No room to get out here."


## The reset key.
func unstick() -> void:
	put_back.emit(self)


## For vehicle_audio.gd: [engine speed for the petrol loops, load]. A single-cylinder engine at 3900 fires as often as a four-
## cylinder one at 975; an octave over that is what the ear takes for its note.
const NOTE := 0.62
func engine_note() -> Array:
	return [rpm * NOTE, clampf(throttle_in, 0.0, 1.0)]


func on_ground() -> bool:
	for w in wheels:
		if w.is_in_contact(): return true
	return false


# ---------- driving ----------

func _read_input() -> void:
	throttle_in = Input.get_action_strength(&"accelerate")
	brake_in = maxf(Input.get_action_strength(&"brake"), 0.7 if Input.is_action_pressed(&"handbrake") else 0.0)
	steer_in = clampf(Input.get_action_strength(&"steer_left") - Input.get_action_strength(&"steer_right"), -1.0, 1.0)


## As car.gd's: a body that was frozen between ticks can come back with NaN speeds.
func _keep_finite() -> void:
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st == null: return
	if global_transform.is_finite() and st.transform.is_finite():
		_good = global_transform
		if st.linear_velocity.is_finite() and st.angular_velocity.is_finite(): return
	else:
		global_transform = _good
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


func _physics_process(dt: float) -> void:
	_keep_finite()
	if freeze: return
	if not driver_present:
		throttle_in = 0.0
		steer_in = 0.0
		brake_in = 1.0
	elif not auto_input:
		_read_input()
	if brake_hold: throttle_in = 0.0       # (just put back on the track)
	var up := global_transform.basis.y
	var side := global_transform.basis.x
	var v := linear_velocity.dot(fwd())
	var spd := linear_velocity.length()
	var down := 0
	var normal := Vector3.ZERO
	for w in wheels:
		if w.is_in_contact():
			down += 1
			normal += w.get_contact_normal()
	normal = normal.normalized() if down > 0 else Vector3.UP
	ground = ground_of.call(global_position) if ground_of.is_valid() else TRACK
	var grass := ground == GRASS
	var grip := spec.grip * (spec.grass_grip if grass else (0.92 if ground == KERB else 1.0))

	# engine: one gear, a clutch that takes up by itself
	var pull := throttle_in if brake_in < 0.05 else 0.0
	var eng := spec.push_at(maxf(v, 0.0)) * pull if v > -0.5 else spec.mass * 3.0 * pull
	var wheel_rpm := absf(v) / spec.top_speed * spec.redline_rpm
	var free := lerpf(spec.idle_rpm, spec.clutch_rpm, throttle_in)
	rpm += (clampf(maxf(wheel_rpm, free), spec.idle_rpm, spec.redline_rpm * 1.03) - rpm) * minf(1.0, dt * 9.0)

	# brakes: on the back axle, as a kart's; what the tyres can do on this ground
	var stop := 0.0
	if brake_in > 0.01 or brake_hold:
		if brake_hold: stop = spec.brake_a
		elif v > 0.6 or not driver_present or handbrake:
			stop = spec.brake_a * brake_in * (0.6 if grass else 1.0)
		elif driver_present and v > -spec.push_back:
			eng = -spec.mass * 1.6 * brake_in
	if v < -spec.push_back - 0.3 and brake_in > 0.01: stop = 2.0

	# steering: quick, and never more lock than the tyres can use at this speed (a little more, so that it can slide)
	var base := spec.wheelbase()
	var lim := minf(deg_to_rad(spec.lock_deg), atan(base * spec.hold_a * grip / maxf(spd * spd, 1.0)) * 1.12 * PlaySettings.LOCK[PlaySettings.driving_help])
	var goal := steer_in * lim
	var rate := 3.6 / (1.0 + spd * 0.045)
	if absf(goal) < absf(steer_angle) or signf(goal) != signf(steer_angle): rate *= 1.6
	steer_angle = clampf(move_toward(steer_angle, goal, dt * rate), -lim - 0.03, lim + 0.03)

	# the back slides a little when it is braked or driven hard while turning
	var lat_ask := clampf(absf(steer_angle) / maxf(lim, 0.01), 0.0, 1.0)
	var loose := 1.0 - lat_ask * (0.16 * clampf(stop / spec.brake_a, 0.0, 1.0) + 0.05 * pull)
	for w in wheels:
		if w.use_as_steering:
			w.steering = steer_angle
			w.wheel_friction_slip = spec.front_slip * grip
		else:
			w.engine_force = eng * 0.5
			w.wheel_friction_slip = spec.rear_slip * grip * loose
		w.brake = 0.0
	if down > 0:
		var flat := linear_velocity - normal * linear_velocity.dot(normal)
		var fs := flat.length()
		if fs > 0.02:
			var slow := stop + spec.roll_a
			if pull < 0.02 and stop < 0.1: slow += 0.55 * clampf(fs / 4.0, 0.0, 1.0)      # off the pedal the engine holds it back
			if grass: slow += spec.grass_drag * clampf(fs / 8.0, 0.0, 1.0)
			apply_central_force(-flat / fs * mass * minf(slow, fs / dt * 0.5))
		if stop > 0.1 and fs < 0.5 or (not driver_present and fs < 0.5):
			# standing on its brakes, on a slope too
			var g := Vector3.DOWN * 9.8
			apply_central_force((-(g - normal * g.dot(normal)) - flat * 8.0) * mass)
		# it does not spin round by itself; more help by the player's setting
		var yaw := angular_velocity.dot(up)
		var want := v * tan(steer_angle) / base
		var over := yaw - want
		if absf(yaw) > absf(want) or signf(yaw) != signf(want):
			apply_torque(-up * over * inertia.y * 5.0 * PlaySettings.STEADY[PlaySettings.driving_help] * clampf(spd / 6.0, 0.0, 1.0))
		airborne = 0.0
	else:
		airborne += dt
	apply_central_force(-linear_velocity * spd * spec.drag_c())
	# a wheel or more off the ground: it is drawn back to it and kept level with it, so a kerb or a tyre wall cannot throw it over
	if down < 4 and spd > 0.5:
		apply_central_force(Vector3.DOWN * mass * 1.4 * (4 - down))
		var tip := up.cross(normal)
		var spin := angular_velocity - up * angular_velocity.dot(up)
		apply_torque((tip * 60.0 - spin * 9.0) * inertia.y)
	_flip_t = _flip_t + dt if up.y < 0.35 else 0.0
	if _flip_t > 1.5:
		_flip_t = 0.0
		put_back.emit(self)
	_wheel_node.basis = _rest_steer * Basis(Vector3.UP, steer_angle * STEER_WHEEL)


# ---------- camera (main.gd _update_camera, tools/kart_scene.gd) ----------

var _cam_dir := Vector3.ZERO
var _cam_up := 0.0

## mode 0: low behind the kart, 1: from the seat, 2: higher and further back. yaw, pitch: the player looking round.
func move_camera(cam: Camera3D, dt: float, mode: int, yaw := 0.0, pitch := 0.0) -> void:
	var at := global_position if not is_physics_interpolated_and_enabled() else get_global_transform_interpolated().origin
	var xf := Transform3D(global_transform.basis, at)
	var spd := linear_velocity.length()
	cam.fov = 66.0 + minf(spd, 25.0) * 0.36 + PlaySettings.fov
	if mode == 1:
		var eye := xf * eye_local()
		cam.global_position = eye
		var look := xf.basis.z.rotated(xf.basis.y, yaw + steer_angle * 0.35) + xf.basis.y * (pitch * 0.6 - 0.13)
		cam.look_at(eye + look * 10.0, xf.basis.y.lerp(Vector3.UP, 0.3))
		return
	var f := xf.basis.z
	if _cam_dir == Vector3.ZERO or dt >= 1.0: _cam_dir = f
	_cam_dir = _cam_dir.lerp(f, 1.0 - exp(-dt * 6.0)).normalized()      # (with its slope: up and down hill it stays behind the kart)
	var flat := Vector3(_cam_dir.x, 0.0, _cam_dir.z).normalized().rotated(Vector3.UP, yaw)
	var dist := (3.5 + spd * 0.035 if mode == 0 else 7.5) * PlaySettings.cam_far
	var high := (1.32 if mode == 0 else 3.3) * PlaySettings.cam_high + sin(pitch * 0.8) * dist
	var to := at - flat * dist * cos(pitch * 0.8) + Vector3.UP * (high - _cam_dir.y * dist)
	var from := at + Vector3.UP * 0.9
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to + (to - from).normalized() * 0.3, Layers.SOLID, [get_rid()]))
	if not hit.is_empty():
		to = from.lerp(to, clampf((from.distance_to(hit.position) - 0.3) / maxf(from.distance_to(to), 0.1), 0.15, 1.0))
	cam.global_position = to
	cam.look_at(at + flat * (2.6 if absf(yaw) < 0.3 else 0.0) + Vector3.UP * (0.55 + _cam_dir.y * 2.0), Vector3.UP)
