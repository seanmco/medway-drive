extends RefCounted
## Burst tyres (2.2): what a flat tyre does to the player's Car, wheel by wheel. The car owns one of these and
## calls apply() once at the end of its physics tick; with four good tyres that call is skipped, so a car with
## nothing burst drives exactly as before.
##
##   const TyreDamage = preload("res://scripts/tyre_damage.gd")
##   var tyres := TyreDamage.new()                        # in car.gd
##   if tyres.needs_apply(): tyres.apply(self, delta)     # the last line of car.gd _physics_process
##   tyres.repair()                                       # in car.gd repair() and set_style()
##
## Who bursts them: scripts/police_roadblocks.gd (spike strips) calls burst(i); shots at tyres can use
## burst_near(car, pos). Wheel order is car.gd's: 0 front right, 1 front left, 2 rear right, 3 rear left.
##
## Each flat: the tyre goes down over DEFLATE_T s, keeps FLAT_GRIP of its grip, drags at its own corner (so the car
## pulls to that side), and a front one takes STEER_LOSS of the steering. Together they also take some of the
## car's sideways hold and braking. The car can always still be driven, on four rims too, only slower.
## burst_tyre fires as one goes; rim_sparks while a flat one runs on its rim (connect it to CarModel.sparks()).
## Cost: nothing with good tyres; otherwise at most four forces a tick and no allocation.
## Steps for car.gd, garage.gd and the save: docs/INTEGRATE_2_2.md. Test: tools/police_roadblocks_test.gd

signal burst_tyre(wheel: int, pos: Vector3)
signal rim_sparks(pos: Vector3, speed: float)
signal repaired

const DEFLATE_T := 0.7        # s from burst to right down
const FLAT_GRIP := 0.5        # share of a tyre's grip left on the rim
const STEER_LOSS := 0.2       # share of the steering lost for each flat front tyre
const DRAG_A := 0.4           # m/s2 of drag for each flat, at that wheel
const SIDE_LOSS := 0.14       # share of car.gd's sideways hold lost for each flat
const BRAKE_LOSS := 0.1       # share of car.gd's brake assist lost for each flat
const RIM_DROP := 0.05        # m the wheel sits lower
const TYRE_SQUASH := 0.8      # drawn tyre radius when down
const SPARK_EVERY := 0.08     # s
const SPARK_V := 4.0          # m/s
## The two forces in car.gd _physics_process that do not go through the wheels (keep them the same as there).
const CAR_SIDE_K := 2.5
const CAR_BRAKE_A := 7.5

var _flat := PackedByteArray([0, 0, 0, 0])
var _down := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])   # 0 good .. 1 right down
var _restore := false         # repaired: one more apply() puts the wheels back
var _spark_t := 0.0
var _spark_i := 0


## Burst wheel i. False if it was already flat (or there is no such wheel).
func burst(i: int, pos := Vector3.ZERO) -> bool:
	if i < 0 or i > 3 or _flat[i] == 1:
		return false
	_flat[i] = 1
	burst_tyre.emit(i, pos)
	return true


## Burst the wheel of `car` nearest a world position (a shot), if one is within `reach` m. Returns it, or -1.
func burst_near(car: Node3D, pos: Vector3, reach := 0.55) -> int:
	var list: Array = car.get("wheels")
	var best := -1
	var bd := reach
	for i in mini(list.size(), 4):
		var d := (list[i] as Node3D).global_position.distance_to(pos)
		if d < bd:
			bd = d
			best = i
	return best if best >= 0 and burst(best, pos) else -1


func is_flat(i: int) -> bool:
	return _flat[i] == 1


func flat_count() -> int:
	return _flat[0] + _flat[1] + _flat[2] + _flat[3]


## New tyres all round. The wheels themselves are put back at the next apply().
func repair() -> void:
	if flat_count() == 0:
		return
	_flat.fill(0)
	_down.fill(0.0)
	_restore = true
	repaired.emit()


## One number for a save (bit i = wheel i flat), and back again.
func to_mask() -> int:
	return _flat[0] | _flat[1] << 1 | _flat[2] << 2 | _flat[3] << 3


func from_mask(mask: int) -> void:
	repair()
	for i in 4:
		if mask & (1 << i):
			_flat[i] = 1
			_down[i] = 1.0


func needs_apply() -> bool:
	return _restore or flat_count() > 0


## Once a physics tick, after the car has set its wheels for the tick.
func apply(car: Car, dt: float) -> void:
	if car.wheels.size() < 4:
		return
	var v := car.linear_velocity
	var spd := v.length()
	var fwd := car.fwd()
	var ground := false
	var total := 0.0
	var front := 0.0
	for i in 4:
		if _flat[i] == 1:
			_down[i] = minf(1.0, _down[i] + dt / DEFLATE_T)
		var d := _down[i]
		var w := car.wheels[i]
		# car.gd sets the grip of the rear and the driven wheels every tick, but not of an undriven front one
		var slip := w.wheel_friction_slip
		if w.use_as_steering and not w.use_as_traction:
			slip = car.spec.front_slip * car.grip
		w.wheel_friction_slip = slip * lerpf(1.0, FLAT_GRIP, d)
		w.wheel_radius = car.spec.wheel_radius - RIM_DROP * d
		_squash(w, d)
		if w.is_in_contact():
			ground = true
			if d > 0.0 and spd > 0.3:
				car.apply_force(-v / spd * car.mass * DRAG_A * d * minf(spd / 3.0, 1.0), w.global_position - car.global_position)
		total += d
		if w.use_as_steering:
			front += d
	_restore = false
	if total <= 0.0:
		return
	for i in 4:
		if car.wheels[i].use_as_steering:
			car.wheels[i].steering = car.steer_angle * Car.STEER_SIGN * (1.0 - STEER_LOSS * front)
	if ground:
		var side := car.global_transform.basis.x
		if not car.handbrake:
			car.apply_central_force(side * v.dot(side) * car.mass * CAR_SIDE_K * SIDE_LOSS * total)
		if car.brake_in > 0.01 and v.dot(fwd) > 0.8:
			car.apply_central_force(fwd * car.mass * CAR_BRAKE_A * car.brake_mul * car.brake_in * BRAKE_LOSS * total * minf(spd / 2.0, 1.0))
	_spark_t -= dt
	if _spark_t <= 0.0 and spd > SPARK_V:
		_spark_t = SPARK_EVERY
		for k in 4:                      # the next rim in turn
			_spark_i = (_spark_i + 1) % 4
			var w := car.wheels[_spark_i]
			if _down[_spark_i] > 0.9 and w.is_in_contact():
				rim_sparks.emit(w.get_contact_point(), spd)
				break


## The drawn tyre (first part of CarModel.wheel(), a cylinder along its own Y) shrinks towards the rim.
func _squash(w: VehicleWheel3D, d: float) -> void:
	if w.get_child_count() == 0 or w.get_child(0).get_child_count() == 0:
		return
	var hub := w.get_child(0).get_child(0) as Node3D
	if hub != null and hub.name == &"CamberHub" and hub.get_child_count() > 0:
		hub = hub.get_child(0) as Node3D      # a lowered car: CarModel.set_camber() puts the parts under a hub
	var tyre := hub
	if tyre == null:
		return
	var k := lerpf(1.0, TYRE_SQUASH, d)
	if absf(tyre.scale.x - k) > 0.001:
		tyre.scale = Vector3(k, 1.0, k)