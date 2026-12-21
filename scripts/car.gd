class_name Car
extends VehicleBody3D
## A hatchback on raycast suspension. Keyboard: WASD / arrows, Space handbrake. Gamepad: triggers + left stick.

## +1 when the nose points along local +Z.
const FRONT := 1.0
## +1 when positive wheel steering turns the car left.
const STEER_SIGN := 1.0

var wheels: Array[VehicleWheel3D] = []
var steer_angle := 0.0
var throttle_in := 0.0
var brake_in := 0.0
var steer_in := 0.0
var handbrake := false
var brake_hold := false
var reverse_ready := true
var auto_input := false   # set by the automatic test, which drives the car itself
## false while nobody sits in the car (the player is on foot, scripts/car_entry.gd): it holds itself braked.
var driver_present := true:
	set(v):
		driver_present = v
		if v:
			brake_hold = false
			handbrake = false
			brake_in = 0.0
var tail_mat: StandardMaterial3D
var lights_on := false              # head and tail lamps; L toggles them
var _parts := {}                    # what CarModel.body() returned, plus the headlight beams
var _box: BoxShape3D
var _box_node: CollisionShape3D
var style := "civic"
var paint := Color(-1, 0, 0)        # negative: the style's own colour
var _body_root: Node3D = null
var engine_n := 7000.0
var top_speed := 62.0
var power_w := 50000.0
var launch_a := 4.5
var drag_c := 0.4
var grip := 1.0
## Simple damage (2.0.0 mission hook main.player_car_destroyed()): 0..100. A crash is the car's speed falling
## by more than DENT_DV m/s within DENT_WINDOW s (25 m/s2 and up: full braking is about 8); it adds
## (fall - DENT_DV) * DENT_PER points, so about 20 m/s (45 mph) into a wall wrecks the car and two 30 mph
## knocks do too. Lying on its roof or side for 6 s wrecks it outright. place() (a new start, a reset, taking
## another car) gives a whole car again.
const DENT_DV := 5.0
const DENT_PER := 7.2
const DENT_WINDOW := 0.2
var damage := 0.0
var wrecked := false
var _speeds := PackedFloat32Array()   # speed along the ground over the last DENT_WINDOW s, newest last
var _upset_t := 0.0


func _ready() -> void:
	# no engine-default damping: it braked the car in proportion to speed and capped a hatchback near 40 mph.
	# Air drag and rolling resistance are applied explicitly instead.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	_apply_stats()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.3, 0.0)
	can_sleep = false
	_box_node = CollisionShape3D.new()
	_box = BoxShape3D.new()
	_box_node.shape = _box
	add_child(_box_node)
	_fit_box()
	_build_body()
	_make_wheels()


## Godot's vehicle can leave a wheel's spin as NaN after the frozen car is moved a long way
## (new start, reset); a NaN wheel never recovers, so it is replaced.
## Switch to another car from the menu.
func set_style(s: String, col := Color(-1, 0, 0)) -> void:
	if not CarModel.STYLES.has(s):
		return
	style = s
	paint = col
	_apply_stats()
	_fit_box()
	if _body_root:
		remove_child(_body_root)
		_body_root.queue_free()
		_body_root = null
	_build_body()
	_make_wheels()


func _apply_stats() -> void:
	var st: Dictionary = CarModel.STYLES[style]
	mass = st.mass
	engine_n = st.engine
	top_speed = st.top
	# real engines give roughly constant power once rolling: push = power / speed, capped at launch by
	# what the tyres can put down. Air drag is sized so the car tops out at its real top speed.
	power_w = float(st.get("kw", 80.0)) * 1000.0 * float(st.get("eff", 0.62))
	launch_a = st.get("launch", 4.5)
	drag_c = power_w / pow(top_speed, 3.0)
	grip = st.grip


## The collision box follows the car's width, length and roof. Its underside stays 0.475 m above the
## wheel line for every car, and the turning inertia is pinned to what the original fixed box
## (1.74 x 0.75 x 4.2 m, centred 0.85 m up) gave, so the box's size does not change the handling.
const BOX_BOTTOM := 0.475

func _fit_box() -> void:
	if _box == null:
		return
	var st: Dictionary = CarModel.STYLES[style]
	var top := maxf(CarModel.roof_top(style), BOX_BOTTOM + 0.4)
	_box.size = Vector3(float(st.hw) * 2.0, top - BOX_BOTTOM, float(st.get("len", 4.2)))
	_box_node.position = Vector3(0.0, (top + BOX_BOTTOM) * 0.5, 0.0)
	# box inertia m/12 * (b2 + c2), plus m * 0.55^2 on the two level axes for the box sitting 0.55 m above the centre of mass
	inertia = Vector3(1.8194, 1.7223, 0.6017) * mass


## Where the driver's eyes are, in the car's own space: right-hand seat, about 0.12 m under the roof.
func eye_local() -> Vector3:
	var st: Dictionary = CarModel.STYLES[style]
	var glass := CarModel._profile(style, "glass")
	return Vector3(-0.42 * float(st.hw) * FRONT, CarModel.roof_top(style) - 0.12, (glass[1].x - 0.35) * FRONT)


## Head lamps, their beams and the tail lamps' glow.
func set_lights(on: bool) -> void:
	lights_on = on
	CarModel.set_lights(_parts, on)


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY_L and not auto_input and driver_present:
		set_lights(not lights_on)


func _make_wheels() -> void:
	for w in wheels:
		remove_child(w)
		w.queue_free()
	wheels.clear()
	var st: Dictionary = CarModel.STYLES[style]
	var wz: float = st.wz
	var wx: float = st.hw - 0.14
	var wr: float = st.wr
	for spec in [[-wx, wz, true], [wx, wz, true], [-wx, -wz, false], [wx, -wz, false]]:
		var w := VehicleWheel3D.new()
		w.position = Vector3(spec[0], 0.52, spec[1] * FRONT)
		w.use_as_steering = spec[2]
		w.use_as_traction = not spec[2]
		w.wheel_radius = wr
		w.wheel_rest_length = 0.2
		w.suspension_travel = 0.2
		w.suspension_stiffness = 42.0
		w.suspension_max_force = 25000.0
		w.damping_compression = 2.2
		w.damping_relaxation = 2.8
		w.wheel_friction_slip = (4.6 if spec[2] else 4.2) * grip
		w.wheel_roll_influence = 0.12
		add_child(w)
		var wm := _wheel_mesh()
		wm.scale = Vector3.ONE * (wr / 0.34)
		w.add_child(wm)
		wheels.append(w)


func fwd() -> Vector3:
	return global_transform.basis.z * FRONT


func place(pos: Vector3, dir: Vector3) -> void:
	dir.y = 0.0
	dir = dir.normalized()
	global_transform = Transform3D(Basis.looking_at(-dir * FRONT, Vector3.UP), pos)
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	steer_angle = 0.0
	reverse_ready = true
	repair()
	_make_wheels()


func repair() -> void:
	damage = 0.0
	wrecked = false
	_speeds.clear()
	_upset_t = 0.0


func _track_damage(delta: float) -> void:
	var spd := Vector2(linear_velocity.x, linear_velocity.z).length()
	_speeds.append(spd)
	var keep := maxi(2, ceili(DENT_WINDOW / maxf(delta, 0.001)) + 1)
	if _speeds.size() > keep:
		_speeds = _speeds.slice(_speeds.size() - keep)
	var top := 0.0
	for s in _speeds:
		top = maxf(top, s)
	var fall := top - spd
	if fall > DENT_DV:
		damage = minf(100.0, damage + (fall - DENT_DV) * DENT_PER)
		_speeds.clear()          # one knock counts once
		_speeds.append(spd)
	_upset_t = _upset_t + delta if global_transform.basis.y.y < 0.3 else 0.0
	if damage >= 100.0 or _upset_t > 6.0:
		wrecked = true


func _read_input() -> void:
	# through the input map (scripts/controls.gd), so keys can be rebound and the gamepad dead zone set
	throttle_in = Input.get_action_strength("accelerate")
	brake_in = Input.get_action_strength("brake")
	steer_in = clampf(Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right"), -1.0, 1.0)
	handbrake = Input.is_action_pressed("handbrake")


func _physics_process(delta: float) -> void:
	if freeze:
		_speeds.clear()
		return
	_track_damage(delta)
	for w in wheels:
		if is_nan(w.get_rpm()) or not w.transform.is_finite():
			_make_wheels()
			break
	if not driver_present:
		throttle_in = 0.0
		steer_in = 0.0
		brake_in = 1.0
		brake_hold = true
		handbrake = true
	elif not auto_input:
		_read_input()
	var v := linear_velocity.dot(fwd())
	var spd := linear_velocity.length()
	var eng := 0.0
	var brk := 0.0
	var braking := 0.0   # 0..1, how hard the driver is braking (for the brake assist below)
	if throttle_in > 0.01:
		if v < -0.5:
			brk = 30.0 * throttle_in
			braking = throttle_in
		else:
			eng = minf(mass * launch_a, power_w / maxf(v, 1.0)) * throttle_in
	# Keep the brake applied through a stop. Release and press again to reverse.
	if brake_in <= 0.01: reverse_ready = true
	if brake_in > 0.01:
		eng = 0.0
		if v > 0.8 or brake_hold: reverse_ready = false
		if not reverse_ready:
			brk = maxf(brk, 30.0 * brake_in)
			braking = maxf(braking, brake_in)
		elif v > -8.0:
			eng = -3800.0 * brake_in
	if throttle_in <= 0.01 and brake_in <= 0.01:
		brk = 0.8   # engine braking when coasting
	# Full lock gives a real kerb-to-kerb turning circle (about 10.5 m across; a little more for the long,
	# wide sports cars). Above walking pace the wheels turn only as far as the tyres can hold: the angle
	# that would pull more sideways g than the grip allows is never asked for, so the car stays planted
	# on a motorway and does not snap round. Backwards it is held to a gentler turn still.
	var st: Dictionary = CarModel.STYLES[style]
	var base: float = 2.0 * float(st.wz)
	var lock := atan(base / (5.9 if style in ["wedge", "gt"] else 5.25))
	var hold := (4.0 if v < -0.3 else 8.5 * grip)
	var max_steer := minf(lock, atan(base * hold / maxf(spd * spd, 1.0)) * 1.15)
	var goal := steer_in * max_steer
	var rate := 4.0 if absf(goal) > absf(steer_angle) and signf(goal) == signf(steer_angle) else 6.0
	rate /= 1.0 + spd * 0.035                      # slower hands at speed
	if v < -0.3:
		rate *= 0.6
	steer_angle = move_toward(steer_angle, goal, delta * rate)
	steer_angle = clampf(steer_angle, -max_steer - 0.02, max_steer + 0.02)
	for w in wheels:
		if w.use_as_steering:
			w.steering = steer_angle * STEER_SIGN
			w.brake = brk
		else:
			w.engine_force = eng * 0.5
			w.brake = 9.0 if handbrake else brk
			w.wheel_friction_slip = 1.3 if handbrake else 4.2 * grip
	apply_central_force(-linear_velocity * spd * drag_c)         # air resistance
	if spd > 0.3 and _on_ground():
		apply_central_force(-linear_velocity / spd * mass * 0.13)   # tyre rolling resistance, about 1.3% of weight
	# brake assist: real cars stop at about 8 m/s2; the raycast wheels alone lock up and slide
	if braking > 0.01 and _on_ground() and spd > 0.3:
		var flat := linear_velocity - global_transform.basis.y * linear_velocity.dot(global_transform.basis.y)
		apply_central_force(-flat.normalized() * mass * 7.5 * braking * clampf(spd / 2.0, 0.0, 1.0))
	elif throttle_in <= 0.01 and brake_in <= 0.01 and spd > 0.3 and spd < 1.5:
		apply_central_force(-linear_velocity * mass * 1.5)          # roll to a stop instead of creeping
	# keep the car from sliding sideways too freely (tyre grip the raycast model lacks)
	var side := global_transform.basis.x
	var lat := linear_velocity.dot(side)
	if not handbrake and _on_ground():
		apply_central_force(-side * lat * mass * 2.5)
		# straight-line stability: the faster the car, the more it resists being spun about its upright axis
		var up := global_transform.basis.y
		apply_torque(-up * angular_velocity.dot(up) * inertia.y * 2.2 * clampf((spd - 12.0) / 25.0, 0.0, 1.0))
	apply_central_force(Vector3.DOWN * spd * spd * 1.0)          # a little downforce
	CarModel.set_brake(_parts, brk > 1.0 or handbrake, 4.0)


func _on_ground() -> bool:
	for w in wheels:
		if w.is_in_contact():
			return true
	return false


# ---------- looks ----------

func _build_body() -> void:
	var st: Dictionary = CarModel.STYLES[style]
	var col := Color.html(st.colour).srgb_to_linear() if paint.r < 0.0 else paint
	var m := CarModel.body(col, FRONT, true, style)
	_body_root = m.root
	add_child(m.root)
	tail_mat = m.tail
	_parts = m
	# two headlight beams, on the body so they go when the body is swapped
	var beams: Array = []
	for lp in (m.lamps as PackedVector3Array):
		var sl := SpotLight3D.new()
		sl.light_color = Color(1.0, 0.95, 0.85)
		sl.light_energy = 6.0
		sl.spot_range = 45.0
		sl.spot_angle = 32.0
		sl.spot_attenuation = 0.8
		sl.shadow_enabled = false
		sl.visible = false
		# a spot shines along its own -Z: aim it ahead and slightly down, from just in front of the lamp
		sl.transform = Transform3D(Basis.looking_at(Vector3(0.0, -0.07, FRONT).normalized(), Vector3.UP), lp + Vector3(0.0, 0.02, 0.12 * FRONT))
		m.root.add_child(sl)
		beams.append(sl)
	_parts["beams"] = beams
	CarModel.set_lights(_parts, lights_on)


func _wheel_mesh() -> Node3D:
	return CarModel.wheel()
