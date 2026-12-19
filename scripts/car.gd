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
var tail_mat: StandardMaterial3D
var style := "civic"
var paint := Color(-1, 0, 0)        # negative: the style's own colour
var _body_root: Node3D = null
var engine_n := 7000.0
var top_speed := 62.0
var power_w := 50000.0
var launch_a := 4.5
var drag_c := 0.4
var grip := 1.0


func _ready() -> void:
	# no engine-default damping: it braked the car in proportion to speed and capped a hatchback near 40 mph.
	# Air drag and rolling resistance are applied explicitly instead.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	_apply_stats()
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.3, 0.0)
	can_sleep = false
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.74, 0.75, 4.2)
	cs.shape = box
	cs.position = Vector3(0.0, 0.85, 0.0)
	add_child(cs)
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


func _make_wheels() -> void:
	for w in wheels:
		remove_child(w)
		w.queue_free()
	wheels.clear()
	var st: Dictionary = CarModel.STYLES[style]
	var wz: float = st.wz
	var wx: float = st.hw - 0.08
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
	_make_wheels()


func _read_input() -> void:
	var up := Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)
	var down := Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
	var left := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
	var right := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
	throttle_in = maxf(1.0 if up else 0.0, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT))
	brake_in = maxf(1.0 if down else 0.0, Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT))
	var jx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	if absf(jx) < 0.12:
		jx = 0.0
	steer_in = clampf((1.0 if left else 0.0) - (1.0 if right else 0.0) - jx, -1.0, 1.0)
	handbrake = Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)


func _physics_process(delta: float) -> void:
	if freeze:
		return
	for w in wheels:
		if is_nan(w.get_rpm()) or not w.transform.is_finite():
			_make_wheels()
			break
	if not auto_input:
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
		elif v > -11.0:
			eng = -3800.0 * brake_in
	if throttle_in <= 0.01 and brake_in <= 0.01:
		brk = 0.8   # engine braking when coasting
	# full lock at walking pace (about a 5 m turning circle radius), still sharp at town speeds
	var max_steer := 0.62 / (1.0 + spd * 0.045)
	var goal := steer_in * max_steer
	var rate := 4.0 if absf(goal) > absf(steer_angle) and signf(goal) == signf(steer_angle) else 6.0
	steer_angle = move_toward(steer_angle, goal, delta * rate)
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
	apply_central_force(Vector3.DOWN * spd * spd * 1.0)          # a little downforce
	if tail_mat:
		tail_mat.emission_energy_multiplier = 4.0 if (brk > 1.0 or handbrake) else 0.6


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


func _wheel_mesh() -> Node3D:
	return CarModel.wheel()
