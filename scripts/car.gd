class_name Car
extends VehicleBody3D
## A hatchback on raycast suspension. Keyboard: WASD / arrows, Space handbrake. Gamepad: triggers + left stick.
## 2.1: the handling numbers come from the style's VehicleSpec (scripts/vehicle_spec.gd, data/cars/<style>.tres)
## and nothing else; with no mods fitted the car drives exactly as 2.0.0 (tools/vehicle_spec_test.gd).
## Mods (scripts/vehicle_mods.gd): set_mods(state) fits an owned car's parts to this car, set_mods(null) or
## set_style() makes it standard again. Ride height changes the suspension and adds the sill-scrape check
## (signal scraped); turbo and nitrous run in scripts/boost.gd (signals turbo_whistle, turbo_blow_off,
## overheated, nos_flame, nos_purge, nos_empty). For a HUD: rpm, gear, boost_psi, heat, nos_fraction,
## nos_active, wheelspin. For the model and audio: camber, exhaust_loudness, exhaust_tone, scraping.
## Only this class (the player's car) carries any of it: traffic cars are TrafficCar and have no mod state.

const Spec = preload("res://scripts/vehicle_spec.gd")
const Mods = preload("res://scripts/vehicle_mods.gd")
const BoostModel = preload("res://scripts/boost.gd")
const TyreDamage = preload("res://scripts/tyre_damage.gd")
const PlaySettings = preload("res://scripts/play_settings.gd")

## A sill or valance is touching the road: where (world), how fast the car is going (m/s), how deep (m).
## Sent at most every SCRAPE_EVERY s while it scrapes, for sparks and the scrape sound.
signal scraped(pos: Vector3, speed: float, depth: float)
signal turbo_whistle(level: float)       ## 0..1, when it changes
signal turbo_blow_off(strength: float)   ## 0..1, on lifting off with boost up
signal overheated(on: bool)              ## stage 3 on a small engine: power cut until it cools
signal nos_flame(on: bool)               ## nitrous flowing / stopped
signal nos_purge()
signal nos_empty()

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
var _good_xf := Transform3D.IDENTITY    # where the car last was with finite numbers (_keep_finite)
var tyres := TyreDamage.new()       # burst tyres (2.2): burst(i), repair(), to_mask(); nothing bursts one in 2.1

## 2.1: the car's numbers, and what is fitted (null: standard).
var spec: Spec = null
var mods: Mods = null
var boost: BoostModel = null        # only with a turbo or a nitrous bottle fitted
var nos_in := false                 # the "nos" action (tests set it with auto_input)
var brake_mul := 1.0
## 2.9: the tank, 0..1, and what an empty one does to the engine. Only scripts/fuel.gd changes them while driving.
var fuel := 1.0
var engine_dead := false             # no drive at all; brakes and steering as ever
var engine_cut := false              # it misses a beat
var pump_hold := false               # the key for the fuel is held: the car stays where it is, on a slope too
## For the HUD.
var rpm := 850.0
var gear := 0                       # 0 = first
var boost_psi := 0.0
var heat := 0.0                     # 0..1; at 1 the engine cuts power
var nos_fraction := 0.0             # 0..1 of the bottle left
var nos_active := false
var wheelspin := 0.0                # 0..1: the driven tyres are being overpowered (nitrous at low speed)
## For the model and the audio.
var camber := 0.0                   # radians, negative: wheel tops lean in (lowered cars)
var ride_drop := 0.0                # m the body sits below standard (negative: raised)
var exhaust_loudness := 0.0         # 0 standard .. 1 straight-through
var exhaust_tone := 0.0
var scraping := false
var scrape_count := 0               # scraped signals sent (tests)
## Nitrous pushes through the driven wheels: at most NOS_LAUNCH_A m/s2 on top of the engine, and what the engine
## and the gas ask for beyond TRACTION times the car's launch grip spins the tyres (less drive, a loose tail).
const NOS_LAUNCH_A := 4.0
const NOS_V_MIN := 6.0
const TRACTION := 1.25
const SPIN_SLIP := 0.6              # share of the driven tyres' grip lost at full wheelspin
const SPIN_LOSS := 0.25             # share of the drive lost at full wheelspin
## Sill scrape (lowered cars only): rays down from the underside at the sills, the floor and both valances.
const SCRAPE_RAY := 0.3             # m: the rays start this far above the underside
const SCRAPE_EVERY := 0.08          # s between scraped signals
const SCRAPE_SPRING := 120.0        # m/s2 of lift per metre the body is pushed into the road
const SCRAPE_DRAG := 2.5            # m/s2 of drag at SCRAPE_FULL depth
const SCRAPE_FULL := 0.02           # m
const SCRAPE_DAMAGE := 0.35         # damage points per metre scraped at SCRAPE_FULL depth
const MIN_REST := 0.06              # m: the suspension's rest length is never set shorter (the mounts move up instead)
var _scrape_rays: Array[RayCast3D] = []
var _scrape_t := 0.0


## N. Downforce is speed squared up to 120 m/s, faster than any car here drives; without the cap it outgrew the
## air's drag and a falling car went on gaining speed for ever.
const DOWNFORCE_MAX := 14400.0
## The ground under the empty car is not loaded: it is frozen where it stands (main.gd _hold_parked_car()).
const Layers = preload("res://scripts/layers.gd")
var ground_hold := false
var _hold_xf := Transform3D.IDENTITY
var _ground := PackedFloat32Array()  # heights of the ground under the empty car (note_ground), empty when not known
var _ground_at := Vector3.INF      # ... with the car here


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
	_make_scrape()
	_make_boost()
	# the looks of the mods (CarModel's last section): fitted parts, flame, sparks and purge. _parts is read
	# when the signal arrives, so a new body (set_style) is followed without reconnecting.
	CarModel.fit_mods(_parts, mods)
	nos_flame.connect(func(on: bool) -> void: CarModel.set_flame(_parts, on))
	turbo_blow_off.connect(func(strength: float) -> void:
		if mods != null and (mods.turbo_stage >= 2 or mods.exhaust >= 2):
			CarModel.pop_flame(_parts, strength))
	scraped.connect(func(pos: Vector3, speed: float, depth: float) -> void: CarModel.sparks(_parts, pos, speed, depth))
	nos_purge.connect(func() -> void: CarModel.purge(_parts))
	tyres.rim_sparks.connect(func(pos: Vector3, speed: float) -> void: CarModel.sparks(_parts, pos, speed, 0.02))


## Godot's vehicle can leave a wheel's spin as NaN after the frozen car is moved a long way
## (new start, reset); a NaN wheel never recovers, so it is replaced.
## Switch to another car from the menu. The new car is standard: mods belong to an owned car, so whoever
## knows which car this is (the lock-up, the save) calls set_mods() afterwards.
func set_style(s: String, col := Color(-1, 0, 0)) -> void:
	if not CarModel.STYLES.has(s):
		return
	style = s
	paint = col
	mods = null
	tyres.repair()
	if has_meta(&"lockup_parts"):
		remove_meta(&"lockup_parts")     # garage.gd: the parts on this car are no longer the lock-up's
	_fit_weapons()
	_apply_stats()
	_fit_box()
	if _body_root:
		remove_child(_body_root)
		_body_root.queue_free()
		_body_root = null
	_build_body()
	_make_wheels()
	_make_scrape()
	_make_boost()


## Fit an owned car's mods to this car (null: standard again). The state is used live, not copied: the
## nitrous left in the bottle is written back to it as it drains, so saving state.to_dict() saves the bottle.
## After changing a field of the fitted state (the tuning menu), call set_mods(state) again.
func set_mods(m: Mods) -> void:
	mods = m
	if mods != null:
		mods.sanitise()
	_fit_weapons()
	_apply_stats()
	if not is_inside_tree():
		return          # _ready() builds the rest
	_make_wheels()
	_make_scrape()
	_make_boost()
	CarModel.fit_mods(_parts, mods)


## The roof gun (scripts/car_weapons.gd): what the mod state says, or nothing. A car that has never been armed has no
## weapons node and is not given one here.
func _fit_weapons() -> void:
	var guns: GDScript = load("res://scripts/car_weapons.gd")
	var want: Dictionary = mods.weapons if mods != null else {}
	var w: Node = guns.of(self)
	if w == null and want.is_empty():
		return
	if w == null:
		w = guns.attach(self)
	w.call("fit_from", want)


## Fill the nitrous bottle; returns the seconds of gas added (the lock-up charges by it). 0 with no bottle.
func nos_refill() -> float:
	if mods == null:
		return 0.0
	var added := mods.nos_refill()
	if boost != null:
		boost.nos_remaining = mods.nos_remaining
	nos_fraction = mods.nos_fraction()
	return added


func _apply_stats() -> void:
	spec = Spec.for_style(style) as Spec
	mass = spec.mass
	engine_n = spec.engine_n
	top_speed = spec.top_speed
	# real engines give roughly constant power once rolling: push = power / speed, capped at launch by
	# what the tyres can put down. Air drag is sized so the car tops out at its real top speed.
	power_w = spec.power_w()
	launch_a = spec.launch_a
	drag_c = spec.drag_c()
	grip = spec.grip
	brake_mul = 1.0
	camber = 0.0
	ride_drop = 0.0
	exhaust_loudness = 0.0
	exhaust_tone = 0.0
	if mods != null:
		# the drag stays the standard car's, so more power gives more top speed; top_speed is what the
		# gearing (rpm here and in the engine sound) and the police work to
		power_w *= mods.base_power_mul()
		top_speed = mods.top_speed(spec)
		grip *= mods.grip_mul()
		brake_mul = mods.brake_mul()
		ride_drop = mods.drop(spec)
		camber = deg_to_rad(mods.camber_deg(spec))
		exhaust_loudness = mods.exhaust_loudness()
		exhaust_tone = mods.exhaust_tone()
	rpm = spec.idle_rpm
	gear = 0


## The turbo and nitrous model, only when one is fitted.
func _make_boost() -> void:
	if boost != null:
		# the model being replaced says "flame off, whistle off, no longer overheated" before it goes, so
		# nothing that listens (the flame, the sounds, the HUD) is left on by a refit in mid-flow
		boost.reset()
	boost = null
	boost_psi = 0.0
	heat = 0.0
	nos_active = false
	wheelspin = 0.0
	nos_fraction = mods.nos_fraction() if mods != null else 0.0
	if mods == null or (mods.turbo_stage <= 0 and not mods.has_nos()):
		return
	boost = BoostModel.new()
	boost.setup(mods.turbo_stage, spec.is_small_engine(), mods.nos_capacity, mods.nos_remaining, mods.nos_shot_kw)
	boost.whistle.connect(turbo_whistle.emit)
	boost.blow_off.connect(turbo_blow_off.emit)
	boost.overheated.connect(overheated.emit)
	boost.nos_flame.connect(nos_flame.emit)
	boost.nos_purge.connect(nos_purge.emit)
	boost.nos_empty.connect(nos_empty.emit)


## Rays under a lowered car that find the road touching its sills, floor or valances. A standard or raised
## car has none (nothing to check, nothing to pay).
func _make_scrape() -> void:
	for r in _scrape_rays:
		remove_child(r)
		r.queue_free()
	_scrape_rays.clear()
	scraping = false
	if mods == null or ride_drop <= 0.005:
		return
	var sx := spec.wheel_x + 0.09           # the sills, just outboard of the tyres' middles
	var zf := spec.wheel_z_front + spec.wheel_radius + 0.25
	var zr := spec.wheel_z_rear + spec.wheel_radius + 0.25
	var lip := spec.underside_y + 0.05      # the valances sit a little higher than the sills
	for p in [Vector3(-sx, spec.underside_y, 0.0), Vector3(sx, spec.underside_y, 0.0), Vector3(0.0, spec.underside_y, 0.0),
			Vector3(0.0, lip, zf * FRONT), Vector3(0.0, lip, -zr * FRONT)]:
		var r := RayCast3D.new()
		r.position = (p as Vector3) + Vector3(0.0, SCRAPE_RAY, 0.0)
		r.target_position = Vector3(0.0, -SCRAPE_RAY, 0.0)
		r.collision_mask = collision_mask
		r.hit_from_inside = false
		add_child(r)
		_scrape_rays.append(r)


## The deepest ray that has the road inside the body: lift and drag there, damage by the metre, and the
## scraped signal for sparks and sound.
func _check_scrape(delta: float, spd: float) -> void:
	var deep := 0.0
	var at: RayCast3D = null
	for r in _scrape_rays:
		r.collision_mask = collision_mask     # main.gd changes the car's mask under bridges
		if r.is_colliding():
			var d := SCRAPE_RAY - r.global_position.distance_to(r.get_collision_point())
			if d > deep:
				deep = d
				at = r
	_scrape_t = maxf(0.0, _scrape_t - delta)
	if at == null:
		scraping = false
		return
	# scraping is sliding along the road: speed across the car's floor, so a body that only drops onto its
	# sills (a lowered ride fitted to a standing car) is pushed back up but not damaged
	var up := global_transform.basis.y
	spd = (linear_velocity - up * linear_velocity.dot(up)).length()
	scraping = spd > 0.5
	var hit := at.get_collision_point()
	var k := minf(1.0, deep / SCRAPE_FULL)
	apply_force(at.get_collision_normal() * mass * SCRAPE_SPRING * deep, hit - global_position)
	if spd > 0.5:
		apply_central_force(-(linear_velocity - up * linear_velocity.dot(up)) / spd * mass * SCRAPE_DRAG * k)
		damage = minf(100.0, damage + spd * delta * SCRAPE_DAMAGE * k)
		if _scrape_t <= 0.0:
			_scrape_t = SCRAPE_EVERY
			scrape_count += 1
			scraped.emit(hit, spd, deep)


## Does the player change gear (settings: Gears)? Not while a menu, a scene or a test has the car: then it does it itself.
func manual_box() -> bool:
	return PlaySettings.manual and driver_present and not auto_input


## Up and down a gear by the player's own hand. Down only as far as the engine can take at this speed.
func _change_gear() -> void:
	if not manual_box() or not InputMap.has_action(&"gear_up"):
		return
	if Input.is_action_just_pressed(&"gear_up"):
		gear = mini(gear + 1, spec.gear_tops.size() - 1)
	if Input.is_action_just_pressed(&"gear_down") and gear > 0:
		if absf(linear_velocity.dot(fwd())) < maxf(top_speed, 5.0) * spec.gear_tops[gear - 1] * 1.05:
			gear -= 1


## Share of the engine's push that is there in this gear: none past the red line (the top gear has no such end), little
## when the gear is too high for the speed. 1 when the car changes gear itself: it is never in the wrong one.
func gear_pull(v: float) -> float:
	if not manual_box():
		return 1.0
	var share := absf(v) / (maxf(top_speed, 5.0) * spec.gear_tops[gear])
	if share >= 1.0 and gear < spec.gear_tops.size() - 1:
		return 0.0
	return 1.0 if gear == 0 else lerpf(0.2, 1.0, clampf(share / 0.38, 0.0, 1.0))


## Engine speed and gear for the HUD and the turbo: the same five-speed box as the engine sound
## (share of top speed at the top of each gear, up at 90% of the redline, down at 38%).
func _update_rpm(v: float, delta: float) -> void:
	var av := absf(v)
	var top := maxf(top_speed, 5.0)
	var red := spec.redline_rpm
	var last := spec.gear_tops.size() - 1
	gear = clampi(gear, 0, last)
	var wheel_rpm := av / (top * spec.gear_tops[gear]) * red
	if manual_box():
		if v < -0.5: gear = 0
	elif gear < last and wheel_rpm > red * 0.9 and throttle_in > 0.05:
		gear += 1
	elif gear > 0 and wheel_rpm < red * 0.38:
		gear -= 1
	wheel_rpm = av / (top * spec.gear_tops[gear]) * red
	var target := wheel_rpm
	if gear == 0 and av < 3.0:
		# the clutch slips below walking pace: the engine revs with the throttle
		target = lerpf(wheel_rpm, maxf(wheel_rpm, spec.idle_rpm + throttle_in * (red * 0.55 - spec.idle_rpm)), 1.0 - av / 3.0)
	target = clampf(target, spec.idle_rpm, red) if not engine_dead else 0.0
	rpm += (target - rpm) * minf(1.0, delta * (10.0 if target > rpm else 7.0))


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
	var wx := spec.wheel_x
	var wr := spec.wheel_radius
	var mount := spec.wheel_y
	var rest := spec.susp_rest
	var travel := spec.susp_travel
	var stiff := spec.susp_stiffness
	var damp := 1.0
	if mods != null and ride_drop != 0.0:
		# lowered: stiffer and shorter. The body comes down by ride_drop; stiffer springs sag less, so that is
		# taken out as well. The rest length carries what it can and the top mounts move up for the remainder
		# (a very short rest length makes the raycast suspension unstable).
		stiff *= mods.stiffness_mul(spec)
		damp = mods.damping_mul(spec)
		var cut := ride_drop + Spec.sag(spec.susp_stiffness) - Spec.sag(stiff)
		var new_rest := maxf(MIN_REST, rest - cut)
		mount += cut - (rest - new_rest)
		rest = new_rest
		travel = maxf(0.08, travel - 0.5 * maxf(ride_drop, 0.0))
	var front_drive := spec.drive != Spec.Drive.RWD
	var rear_drive := spec.drive != Spec.Drive.FWD
	for wd in [[-wx, spec.wheel_z_front, true], [wx, spec.wheel_z_front, true], [-wx, -spec.wheel_z_rear, false], [wx, -spec.wheel_z_rear, false]]:
		var w := VehicleWheel3D.new()
		w.position = Vector3(wd[0], mount, wd[1] * FRONT)
		w.use_as_steering = wd[2]
		w.use_as_traction = front_drive if wd[2] else rear_drive
		w.wheel_radius = wr
		w.wheel_rest_length = rest
		w.suspension_travel = travel
		w.suspension_stiffness = stiff
		w.suspension_max_force = spec.susp_max_force
		w.damping_compression = spec.damp_compression * damp
		w.damping_relaxation = spec.damp_relaxation * damp
		w.wheel_friction_slip = (spec.front_slip if wd[2] else spec.rear_slip) * grip
		w.wheel_roll_influence = spec.roll_influence
		add_child(w)
		var wm := _wheel_mesh(float(wd[0]))
		wm.scale = Vector3.ONE * (wr / 0.34)
		w.add_child(wm)
		CarModel.set_camber(wm, camber, signf(float(wd[0])))   # nothing added at zero camber
		wheels.append(w)


func fwd() -> Vector3:
	return global_transform.basis.z * FRONT


func place(pos: Vector3, dir: Vector3) -> void:
	dir.y = 0.0
	dir = dir.normalized()
	global_transform = Transform3D(Basis.looking_at(-dir * FRONT, Vector3.UP), pos)
	if ground_hold:
		ground_hold = false       # somewhere else now
		freeze = false
	_ground.clear()
	_ground_at = Vector3.INF
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	steer_angle = 0.0
	reverse_ready = true
	repair()
	_make_wheels()


## Height of the ground (not another car) from `up` m over p to `down` m under it, NAN when there is none.
func _ground_ray(p: Vector3, up: float, down: float) -> float:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * up, p + Vector3.DOWN * down, collision_mask & ~Layers.CARS, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return NAN if hit.is_empty() else (hit.position as Vector3).y


## Heights of the ground under a car at p: at its middle and at five points 0.6 m round it, NAN where there is none from
## 1.5 m over p to 4 m under it. Bridge decks have hairline cracks: one ray alone went through and found the river 17 m
## below. No straight crack takes more than two of these six.
func _ground_rays(p: Vector3) -> PackedFloat32Array:
	var out := PackedFloat32Array([_ground_ray(p, 1.5, 4.0)])
	for k in 5:
		out.append(_ground_ray(p + Vector3(0.6, 0.0, 0.0).rotated(Vector3.UP, 0.3 + k * TAU / 5.0), 1.5, 4.0))
	return out


## The middle one of the values that are not NAN; NAN when there is none.
static func _middle(a: PackedFloat32Array) -> float:
	var s := PackedFloat32Array()
	for v in a:
		if is_finite(v):
			s.append(v)
	s.sort()
	return NAN if s.is_empty() else s[s.size() / 2]


## While the empty car stands on loaded ground: remember how high that is. A car on its roof or its side has its origin
## far higher over the ground than one on its wheels, so only the ground itself can say whether it has changed.
func note_ground() -> void:
	if global_position.distance_squared_to(_ground_at) < 0.0004:
		return
	_ground_at = global_position
	_ground = _ground_rays(_ground_at)

## Freeze the empty car where it stands: the ground under it has gone.
func hold_for_ground() -> void:
	if not ground_hold:
		ground_hold = true
		_hold_xf = global_transform
		if _hold_xf.origin.distance_squared_to(_ground_at) > 0.01:
			_ground.clear()      # it was moving and no ground was seen where it is now
	if not freeze:
		freeze = true
		linear_velocity = Vector3.ZERO
		angular_velocity = Vector3.ZERO


## How far the held car must go up (or down, below 0) to stand on ground at height y.
func _rise_to(y: float) -> float:
	var was := _middle(_ground)
	if is_finite(was):
		return y - was
	# not known what it stood on: by its shape. On its wheels the origin is at the ground, else the box touches it
	if _hold_xf.basis.y.y > 0.7:
		return y - _hold_xf.origin.y if absf(y - _hold_xf.origin.y) > 0.3 else 0.0
	var low := INF
	for x in [-0.5, 0.5]:
		for h in [-0.5, 0.5]:
			for z in [-0.5, 0.5]:
				low = minf(low, (_hold_xf * (_box_node.transform * (_box.size * Vector3(x, h, z)))).y)
	return y - low if y > low or y < low - 0.3 else 0.0


## The ground is back: let the car go, as it was left; higher or lower only by as much as the ground itself is now. False
## when what it stood on is not there (a deck that is still loading), unless `last` says that nothing more will come:
## then it goes down (or up) to what there is.
func wake_on_ground(last: bool) -> bool:
	var now := _ground_rays(_hold_xf.origin)
	var known := not is_nan(_middle(_ground))
	# known ground: the change at the same points, if at least half of them have ground again
	var change := PackedFloat32Array()
	var had := 0
	if known:
		for k in now.size():
			if is_finite(_ground[k]):
				had += 1
				if is_finite(now[k]):
					change.append(now[k] - _ground[k])
	var y := _middle(now)
	var rise := 0.0
	if known and change.size() * 2 >= had:
		rise = _middle(change)
	elif not known and is_finite(y):
		rise = _rise_to(y)
	elif not last:
		return false
	elif known or is_nan(_ground_ray(_hold_xf.origin, 1.5, 200.0)):
		y = _ground_ray(_hold_xf.origin, 60.0, 200.0)
		if is_nan(y):
			return false
		rise = _rise_to(y)
	# else: not known what it stood on and nothing near, but ground further down. It is let go where it is, not put there
	if absf(rise) > 0.3 and not last:
		return false
	if absf(rise) > 0.01:
		_hold_xf.origin.y += rise + 0.03
	global_transform = _hold_xf
	ground_hold = false
	freeze = false
	_ground_at = Vector3.INF
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	return true

func repair() -> void:
	damage = 0.0
	wrecked = false
	_speeds.clear()
	_upset_t = 0.0
	tyres.repair()
	if boost != null:
		boost.reset()       # cold and off boost; the nitrous left in the bottle is kept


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
	# nitrous (2.1): the action is in scripts/controls.gd once the integrator has added its row
	nos_in = boost != null and InputMap.has_action(&"nos") and Input.is_action_pressed(&"nos")
	_change_gear()


## Godot 4.8 leaves NaN velocities in this body when it is frozen between physics ticks (a key, a button, a timer): the
## vehicle's wheel step still runs once more, with the body's mass already 0. The frozen car does not move, but let go
## without its speeds being set again it is thrown to a NaN place, and every physics step then takes seconds. This runs
## before the physics step of the same tick, so the NaN never gets that far.
func _keep_finite() -> void:
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st == null:
		return
	var here := global_transform.is_finite() and st.transform.is_finite()
	if here:
		_good_xf = global_transform
		if st.linear_velocity.is_finite() and st.angular_velocity.is_finite():
			return
	else:
		global_transform = _good_xf
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


## Set by main.gd when a start or a teleport puts the car down: it keeps still, on a hill too, until the player drives.
var rest := false


func _physics_process(delta: float) -> void:
	_keep_finite()
	if freeze:
		_speeds.clear()
		if boost != null and (boost.nos_active or boost.psi > 0.0):
			# held still (a menu, a cutscene, a new start): the gas stops and the boost falls away
			_step_boost(0.0, false, delta)
			wheelspin = 0.0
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
		nos_in = false
	elif not auto_input:
		_read_input()
	var v := linear_velocity.dot(fwd())
	var spd := linear_velocity.length()
	if rest and (auto_input or throttle_in > 0.01 or brake_in > 0.01 or spd > 3.0):
		rest = false         # the player drives off, or something has run into it
	var eng := 0.0
	var brk := 0.0
	var braking := 0.0   # 0..1, how hard the driver is braking (for the brake assist below)
	_update_rpm(v, delta)
	var push := 0.0      # extra drive from the nitrous, N
	var pmul := 1.0      # power multiplier from the turbo
	wheelspin = 0.0
	if boost != null:
		_step_boost(throttle_in if (v >= -0.5 and brake_in <= 0.01 and not engine_dead) else 0.0, nos_in and not engine_dead, delta)
		pmul = boost.mul
		if boost.nos_w > 0.0:
			push = minf(boost.nos_w / maxf(v, NOS_V_MIN), mass * NOS_LAUNCH_A) * gear_pull(v)
	if throttle_in > 0.01:
		if v < -0.5:
			brk = 30.0 * throttle_in
			braking = throttle_in
		else:
			eng = minf(mass * launch_a, power_w * pmul / maxf(v, 1.0)) * throttle_in * gear_pull(v)
			if push > 0.0:
				# the gas goes through the driven tyres: past what they can put down they spin
				var grip_n := mass * launch_a * TRACTION
				wheelspin = clampf((eng + push - grip_n) / grip_n, 0.0, 1.0)
				eng = (eng + push) * (1.0 - SPIN_LOSS * wheelspin)
	# Keep the brake applied through a stop. Release and press again to reverse.
	if brake_in <= 0.01: reverse_ready = true
	if brake_in > 0.01:
		eng = 0.0
		if v > 0.8 or brake_hold: reverse_ready = false
		# a menu or a scene holds the car with the brake and the handbrake: that must not back it away. Only from a
		# standstill, and only while the handbrake is on: a dab of it while backing up does not take reverse out
		# (with a dead engine there is no reverse: the pedal is only a brake)
		if engine_dead or not reverse_ready or (handbrake and v > -1.0):
			brk = maxf(brk, 30.0 * brake_in)
			braking = maxf(braking, brake_in)
		elif v > -8.0:
			eng = -3800.0 * brake_in
	if throttle_in <= 0.01 and brake_in <= 0.01:
		brk = 0.8 if not rest and not pump_hold else 30.0   # engine braking when coasting; put down somewhere, it waits on its brakes
	if engine_dead and absf(v) < 0.6: brk = maxf(brk, 30.0)      # rolled out: it stays there, or nobody could help it on a hill
	if engine_dead or engine_cut:
		eng = 0.0
		wheelspin = 0.0
	# Full lock gives a real kerb-to-kerb turning circle (about 10.5 m across; a little more for the long,
	# wide sports cars). Above walking pace the wheels turn only as far as the tyres can hold: the angle
	# that would pull more sideways g than the grip allows is never asked for, so the car stays planted
	# on a motorway and does not snap round. Backwards it is held to a gentler turn still.
	var base := spec.wheelbase()
	var lock := atan(base / spec.turn_radius)
	var hold := (4.0 if v < -0.3 else 8.5 * grip)
	var max_steer := minf(lock, atan(base * hold / maxf(spd * spd, 1.0)) * 1.15 * PlaySettings.LOCK[PlaySettings.driving_help])
	var goal := steer_in * max_steer
	var rate := 4.0 if absf(goal) > absf(steer_angle) and signf(goal) == signf(steer_angle) else 6.0
	rate /= 1.0 + spd * 0.035                      # slower hands at speed
	if v < -0.3:
		rate *= 0.6
	steer_angle = move_toward(steer_angle, goal, delta * rate)
	steer_angle = clampf(steer_angle, -max_steer - 0.02, max_steer + 0.02)
	# the drive goes to the driven wheels in equal shares (every 2.0.0 car: the rear pair)
	var share := 0.25 if spec.drive == Spec.Drive.AWD else 0.5
	var spin_grip := 1.0 - SPIN_SLIP * wheelspin
	for w in wheels:
		if w.use_as_steering:
			w.steering = steer_angle * STEER_SIGN
			w.brake = brk
			if w.use_as_traction:
				w.engine_force = eng * share
				w.wheel_friction_slip = spec.front_slip * grip * spin_grip
		else:
			w.engine_force = eng * share if w.use_as_traction else 0.0
			w.brake = 9.0 if handbrake else brk
			w.wheel_friction_slip = 1.3 if handbrake else spec.rear_slip * grip * (spin_grip if w.use_as_traction else 1.0)
	if not _scrape_rays.is_empty():
		_check_scrape(delta, spd)
	apply_central_force(-linear_velocity * spd * drag_c)         # air resistance
	if spd > 0.3 and _on_ground():
		apply_central_force(-linear_velocity / spd * mass * 0.13)   # tyre rolling resistance, about 1.3% of weight
	# brake assist: real cars stop at about 8 m/s2; the raycast wheels alone lock up and slide
	if braking > 0.01 and _on_ground() and spd > 0.3:
		var flat := linear_velocity - global_transform.basis.y * linear_velocity.dot(global_transform.basis.y)
		apply_central_force(-flat.normalized() * mass * 7.5 * brake_mul * braking * clampf(spd / 2.0, 0.0, 1.0))
	elif throttle_in <= 0.01 and brake_in <= 0.01 and spd > 0.3 and spd < 1.5:
		apply_central_force(-linear_velocity * mass * 1.5)          # roll to a stop instead of creeping
	if rest and _on_ground():
		# braked wheels still creep down a hill (about 1.5 cm a second): take the pull of the slope away
		var up_axis := global_transform.basis.y
		var pull := Vector3.DOWN * 9.8
		var slide := linear_velocity - up_axis * linear_velocity.dot(up_axis)
		apply_central_force(-(pull - up_axis * pull.dot(up_axis)) * mass - slide * mass * 6.0)
	# keep the car from sliding sideways too freely (tyre grip the raycast model lacks)
	var side := global_transform.basis.x
	var lat := linear_velocity.dot(side)
	if not handbrake and _on_ground():
		apply_central_force(-side * lat * mass * 2.5 * PlaySettings.HOLD[PlaySettings.driving_help])
		# straight-line stability: the faster the car, the more it resists being spun about its upright axis
		var up := global_transform.basis.y
		apply_torque(-up * angular_velocity.dot(up) * inertia.y * 2.2 * PlaySettings.STEADY[PlaySettings.driving_help] * clampf((spd - 12.0) / 25.0, 0.0, 1.0))
	apply_central_force(Vector3.DOWN * minf(spd * spd, DOWNFORCE_MAX))   # a little downforce
	CarModel.set_brake(_parts, (brk > 1.0 and not rest) or handbrake, 4.0)
	if tyres.needs_apply():
		tyres.apply(self, delta)      # after the wheels are set for the tick


## One tick of the turbo and nitrous model, and its read-outs for the HUD; the bottle level goes back into
## the mod state so a save has it.
func _step_boost(on: float, nos: bool, delta: float) -> void:
	boost.step(rpm / spec.redline_rpm, on, nos, delta)
	boost_psi = boost.psi
	heat = boost.heat
	nos_active = boost.nos_active
	if mods != null and mods.nos_remaining != boost.nos_remaining:
		mods.nos_remaining = boost.nos_remaining
		nos_fraction = boost.nos_fraction()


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


## The style's own wheel; side: the sign of its x (which way its outer face looks).
func _wheel_mesh(side: float) -> Node3D:
	return CarModel.wheel(style, side)
