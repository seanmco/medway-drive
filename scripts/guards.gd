extends CharacterBody3D
## One guard (or a followed target) for the stealth missions (roadmap 2.0.0, STORY_MODE missions 6, 7, 8, 9, 13):
## the shared figure rig (scripts/figure.gd) walking a patrol route, a vision cone, a detection meter and the
## states patrol / suspicious / search / alert (plus flee, out and done). Made and ticked by scripts/stealth.gd;
## missions never make one directly (use stealth.add_guard / stealth.begin).
##
## Split so it can be tested headless:
##   detect_rate(...)  static, pure maths: how fast a target fills the meter (0 = not seen).
##   think(dt, rate, target_pos, heard, noise_pos)  the state machine; no physics, no scene needed.
##   move(dt)          walks the route / to the last known place / away from a scare (stealth calls it every
##                     physics frame); it casts one short ground ray when inside a world (snap_ground).
##
## The body is on Layers.PEOPLE with an empty mask: the player bumps into a guard, the guard is moved by
## position (routes are hand-placed, so guards do not need to collide with anything).
## Cost: no per-frame allocation; one ground ray per moving guard per physics frame.

const Figure = preload("res://scripts/figure.gd")
const Layers = preload("res://scripts/layers.gd")

signal state_changed(guard: Node, state: String, old: String)
signal route_finished(guard: Node)

const PATROL := "patrol"
const SUSPICIOUS := "suspicious"
const SEARCH := "search"
const ALERT := "alert"
const FLEE := "flee"
const OUT := "out"
const DONE := "done"          # a one-way route ("once") reached its end

# ---- detection maths ----
## Meter per second at the edge of sight before distance, angle and motion are applied.
const BASE_RATE := 0.9
## A target this close is always noticed, whatever the cone or the light.
const TOUCH_R := 1.2
const TOUCH_RATE := 4.0
## Peripheral vision: outside the cone, up to this many degrees more and within PERIPH_R metres.
const PERIPH_EXTRA := 35.0
const PERIPH_R := 4.0
## Sight range scale in the dark (light 0) and crouched.
const DARK_SIGHT := 0.4
const CROUCH_SIGHT := 0.6
const CROUCH_RATE := 0.6

# ---- state machine ----
const SUSPICIOUS_AT := 0.3
const DECAY := 0.22           # meter per second while unseen (patrol / suspicious)
const SEARCH_DECAY := 0.1
const HEARD_METER := 0.45     # a heard noise lifts the meter to this
const SUSPICIOUS_LOOK := 2.0  # s a suspicious guard stares before searching (or shrugging it off)
const SEARCH_TIME := 9.0      # s looking round the last known place
const SEARCH_GIVE_UP := 25.0  # s in search at most
const ALERT_LOSE := 4.0       # s out of sight before an alerted guard starts searching
const ALERT_STOP := 2.5       # m: an alerted guard runs at the target and stops this far off

# ---- movement ----
const WALK := 1.4
const SEARCH_SPEED := 1.9
const RUN := 4.2
const FLEE_SPEED := 4.6
const TURN := 5.0             # rad/s
const EYE := 1.62

var id := -1
var role := "guard"           # "guard" or "target" (the person followed in mission 6: meter only, no states)
var state := PATROL
var meter := 0.0
var last_known := Vector3.ZERO
var route := PackedVector3Array()
var waits := PackedFloat32Array()
var mode := "loop"            # "loop" | "pingpong" | "once" | "stand"
var speed := WALK
var sight_range := 22.0
var sight_angle := 55.0       # half-angle of the cone, degrees
var hear_radius := 9.0
var torch := true             # carries a torch at night (a SpotLight3D, made on demand)
var snap_ground := true
var face_yaw := 0.0           # body heading (0 looks along -Z, like the player)
var home_yaw := NAN           # a standing guard turns back to this at its post (NAN: keep whatever heading)
var look_off := 0.0           # head turn on top of the body (searching, glancing back)
var figure: Figure = null
var torch_light: SpotLight3D = null
var alerted_once := false     # stealth.gd reads and sets this so each alert is reported once

var _idx := 0
var _dir := 1
var _wait := 0.0
var _state_t := 0.0
var _unseen := 0.0
var _arrived := false
var _look_t := 0.0             # seconds looking round after reaching the last known place
var _flee_from := Vector3.ZERO
var _flee_t := 0.0
var _glance_in := 8.0
var _glance_t := 0.0
var glance_every := Vector2(6.0, 11.0)
var glance_time := 1.8
var _rng := RandomNumberGenerator.new()
var _ray := PhysicsRayQueryParameters3D.new()
var _hspeed := 0.0


func _init() -> void:
	collision_layer = Layers.PEOPLE
	collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.3
	cap.height = 1.75
	cs.shape = cap
	cs.position = Vector3(0, 0.88, 0)
	add_child(cs)
	_ray.collision_mask = Layers.GROUND_MASK


## look: figure.gd look Dictionary ({} = a security guard's dark uniform). Call before add_child.
func build(look: Dictionary = {}) -> void:
	if figure:
		figure.queue_free()
	figure = Figure.new()
	var l := {"skin": "#c68a62", "hair": "#2a2018", "top": "#1d2533", "legs": "#16181d", "shoes": "#101010",
		"height": 1.8, "build": 1.08, "hair_style": "short", "sleeves": "long"}
	if look.is_empty():
		l["cast"] = "security"       # figure.gd CAST_OUTFITS: the guard's clothes on the skinned characters
	for k in look:
		l[k] = look[k]
	figure.configure(l)
	add_child(figure)
	_rng.seed = hash(id) + 77


## route: Vector3 points (or Marker3D / Node3D nodes); waits: seconds to stand at each point (optional).
func set_route(points: Array, wait_list: Array = [], route_mode := "loop") -> void:
	route = PackedVector3Array()
	for p in points:
		if p is Node3D:
			route.append((p as Node3D).global_position)
		elif p is Vector3:
			route.append(p)
		elif p is Array and p.size() >= 3:
			route.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
		elif p is Array and p.size() == 2:
			route.append(Vector3(float(p[0]), 0.0, float(p[1])))
	waits = PackedFloat32Array()
	for i in route.size():
		waits.append(float(wait_list[i]) if i < wait_list.size() else 0.0)
	mode = route_mode if route.size() > 1 else "stand"
	_idx = 0
	_dir = 1
	_wait = waits[0] if waits.size() > 0 else 0.0
	if route.size() > 0:
		position = route[0]
		if route.size() > 1:
			face_yaw = _yaw_to(route[1] - route[0], face_yaw)
	home_yaw = face_yaw if mode == "stand" else NAN


## Where the guard looks from, and which way (radians, same convention as face_yaw).
func eye_position() -> Vector3:
	return global_position + Vector3(0, EYE, 0) if is_inside_tree() else position + Vector3(0, EYE, 0)


func view_yaw() -> float:
	return face_yaw + look_off


func is_active() -> bool:
	return state != OUT and state != FLEE and state != DONE


func glancing() -> bool:
	return _glance_t > 0.0


## How fast (meter per second) a guard at `eye` looking along `yaw` notices a target at `tpos`.
## light: 0 darkest night .. 1 daylight or a lit spot at the target. crouch: the target is crouched.
## move_speed: the target's horizontal speed in m/s. Returns 0 when the target is outside sight.
## Line of sight (walls) is not checked here: stealth.gd casts the ray only when this is above 0.
static func detect_rate(eye: Vector3, yaw: float, tpos: Vector3, sight: float, half_angle_deg: float,
		light: float, crouch: bool, move_speed: float) -> float:
	var to := tpos - eye
	var flat := Vector2(to.x, to.z)
	var dist := to.length()
	if flat.length() < TOUCH_R and absf(to.y) < 2.2:
		return TOUCH_RATE
	var reach := sight * lerpf(DARK_SIGHT, 1.0, clampf(light, 0.0, 1.0)) * (CROUCH_SIGHT if crouch else 1.0)
	if dist >= reach or flat.length() < 0.001:
		return 0.0
	# a guard on the ground does not see straight up a wall, nor one on a wall straight down
	if absf(to.y) > flat.length() * 1.2 + 1.0:
		return 0.0
	var fwd := Vector2(-sin(yaw), -cos(yaw))
	var ang := rad_to_deg(acos(clampf(fwd.dot(flat.normalized()), -1.0, 1.0)))
	var periph := false
	if ang > half_angle_deg:
		if ang > half_angle_deg + PERIPH_EXTRA or dist > PERIPH_R * (CROUCH_SIGHT if crouch else 1.0):
			return 0.0
		periph = true
	var near := 1.0 - dist / reach
	var rate := BASE_RATE * (0.25 + 1.75 * near * near)
	rate *= 0.35 if periph else lerpf(1.0, 0.55, clampf(ang / maxf(half_angle_deg, 1.0), 0.0, 1.0))
	rate *= motion_factor(move_speed)
	if crouch:
		rate *= CROUCH_RATE
	return rate


## Standing still is hardest to spot, sprinting easiest.
static func motion_factor(spd: float) -> float:
	if spd < 0.3:
		return 0.55
	if spd < 2.2:
		return 0.8
	if spd < 4.8:
		return 1.15
	return 1.5


## How loud a target moving at spd is, as a fraction of a guard's hearing radius (0 = silent).
static func noise_level(spd: float, crouch: bool) -> float:
	if spd < 0.3:
		return 0.0
	if crouch:
		return 0.08
	if spd < 2.2:
		return 0.2     # a slow walk is heard only within about 2 m
	if spd < 4.8:
		return 0.55
	return 1.0


## The state machine, run by stealth.gd ten times a second. rate: detect_rate after the line-of-sight ray
## (0 = not seen); heard: a noise reached this guard this tick, from noise_pos.
func think(dt: float, rate: float, tpos: Vector3, heard := false, noise_pos := Vector3.ZERO) -> void:
	_state_t += dt
	if role == "target":
		if rate > 0.0:
			meter = minf(1.0, meter + rate * dt)
		else:
			meter = maxf(0.0, meter - 0.15 * dt)
		return
	if state == OUT or state == DONE:
		return
	if state == FLEE:
		_flee_t -= dt
		if _flee_t <= 0.0:
			meter = 0.0
			_back_to_patrol()
		return
	var seen := rate > 0.0
	if seen:
		meter = minf(1.0, meter + rate * dt)
		last_known = tpos
		_unseen = 0.0
	else:
		_unseen += dt
		if state != ALERT:
			meter = maxf(0.0, meter - (SEARCH_DECAY if state == SEARCH else DECAY) * dt)
	if heard and not seen and state != ALERT:
		meter = maxf(meter, HEARD_METER)
		last_known = noise_pos
		_unseen = 0.0
		if state == SEARCH:
			_arrived = false
			_look_t = 0.0
	match state:
		PATROL:
			if meter >= 1.0:
				_set_state(ALERT)
			elif meter >= SUSPICIOUS_AT:
				_set_state(SUSPICIOUS)
		SUSPICIOUS:
			if meter >= 1.0:
				_set_state(ALERT)
			elif _unseen >= SUSPICIOUS_LOOK:
				if meter > 0.0:
					_set_state(SEARCH)
				else:
					_back_to_patrol()
		SEARCH:
			if _arrived:
				_look_t += dt
			if meter >= 1.0:
				_set_state(ALERT)
			elif seen:
				_arrived = false                 # keep closing in on the fresh sighting
				_look_t = 0.0
			elif (_arrived and _look_t >= SEARCH_TIME) or _state_t >= SEARCH_GIVE_UP:
				meter = 0.0
				_back_to_patrol()
		ALERT:
			meter = 1.0
			if _unseen >= ALERT_LOSE:
				meter = 0.6
				_set_state(SEARCH)


## Told by another guard (a radio call) or a scripted moment: go and look at pos.
func investigate(pos: Vector3, level := 0.6) -> void:
	if state == OUT or state == DONE or state == FLEE or role == "target":
		return
	last_known = pos
	meter = maxf(meter, level)
	_unseen = 0.0
	if state != ALERT:
		_set_state(SEARCH)


## Run from something frightening (the Lady on the Walls) for secs, then go back to the round.
func flee(from: Vector3, secs := 6.0) -> void:
	if state == OUT or state == DONE or role == "target":
		return
	_flee_from = from
	_flee_t = secs
	_set_state(FLEE)


func knock_out() -> void:
	_set_state(OUT)
	meter = 0.0
	if figure:
		figure.play("knocked_down")
	if torch_light:
		torch_light.visible = false
	collision_layer = 0


## weapons.gd calls this on a hit; one hit downs a guard (missions keep guns away from the quiet jobs).
func take_hit(_damage: float, _pos: Vector3, _dir: Vector3, _shooter: Node) -> bool:
	if state == OUT:
		return false
	knock_out()
	return true


func _set_state(s: String) -> void:
	if s == state:
		return
	var old := state
	state = s
	_state_t = 0.0
	_arrived = false
	_look_t = 0.0
	if s != SEARCH:
		look_off = 0.0
	state_changed.emit(self, s, old)


func _back_to_patrol() -> void:
	# rejoin the round at the nearest point
	if route.size() > 0:
		var best := 0
		var bd := INF
		for i in route.size():
			var d := position.distance_squared_to(route[i])
			if d < bd:
				bd = d
				best = i
		_idx = best
		_wait = 0.0
	_set_state(PATROL)


# ---------------- movement ----------------

## Moves the guard one frame. Called by stealth.gd from _physics_process (also usable headless).
func move(dt: float) -> void:
	var goal := Vector3.INF
	var spd := 0.0
	var want_yaw := face_yaw
	match state:
		PATROL, DONE:
			if role == "target":
				_glance(dt)
			if state == DONE or mode == "stand" or route.size() == 0:
				if route.size() > 0 and position.distance_to(route[0]) > 0.3 and mode == "stand":
					goal = route[0]
					spd = speed
				elif mode == "stand" and not is_nan(home_yaw):
					want_yaw = home_yaw          # back at the post: face the way the post faces again
			elif _wait > 0.0:
				_wait -= dt
			else:
				goal = route[_idx]
				spd = speed * (0.35 if glancing() else 1.0)
				if _flat_dist(position, goal) < 0.25:
					_next_point()
					goal = Vector3.INF
					spd = 0.0
		SUSPICIOUS:
			want_yaw = _yaw_to(last_known - position, face_yaw)
		SEARCH:
			if not _arrived:
				goal = last_known
				spd = SEARCH_SPEED
				if _flat_dist(position, goal) < 1.0:
					_arrived = true
					goal = Vector3.INF
					spd = 0.0
			else:
				look_off = sin(_state_t * 1.3) * 1.1
		ALERT:
			want_yaw = _yaw_to(last_known - position, face_yaw)
			if _flat_dist(position, last_known) > ALERT_STOP:
				goal = last_known
				spd = RUN
		FLEE:
			var away := position - _flee_from
			away.y = 0.0
			if away.length() < 0.01:
				away = Vector3(sin(face_yaw), 0, cos(face_yaw))
			goal = position + away.normalized() * 3.0
			spd = FLEE_SPEED
	if goal != Vector3.INF and spd > 0.0:
		var d := goal - position
		var flat := Vector3(d.x, 0.0, d.z)
		var fl := flat.length()
		if fl > 0.001:
			var step := minf(spd * dt, fl)
			position += flat / fl * step
			want_yaw = _yaw_to(flat, face_yaw)
			# heights: follow the route's own height, then the ground under the feet if it is close by
			if state != FLEE and fl > 0.001:
				position.y = lerpf(position.y, goal.y, clampf(step / fl, 0.0, 1.0))
			_hspeed = step / maxf(dt, 0.0001)
		else:
			_hspeed = 0.0
	else:
		_hspeed = 0.0
	face_yaw = _turn(face_yaw, want_yaw, TURN * dt)
	if snap_ground and _hspeed > 0.0 and is_inside_tree():
		_snap()
	if figure:
		figure.rotation.y = face_yaw
		if state != OUT:
			figure.set_motion(_hspeed, true, 0.0)
	if torch_light:
		torch_light.rotation = Vector3(-0.12, view_yaw() - face_yaw, 0.0)


func current_speed() -> float:
	return _hspeed


func _glance(dt: float) -> void:
	if _glance_t > 0.0:
		_glance_t -= dt
		look_off = PI if _glance_t > 0.0 else 0.0
		if _glance_t <= 0.0:
			_glance_in = _rng.randf_range(glance_every.x, glance_every.y)
		return
	_glance_in -= dt
	if _glance_in <= 0.0:
		_glance_t = glance_time
		look_off = PI


func _next_point() -> void:
	_wait = waits[_idx] if _idx < waits.size() else 0.0
	match mode:
		"loop":
			_idx = (_idx + 1) % route.size()
		"pingpong":
			if _idx + _dir >= route.size() or _idx + _dir < 0:
				_dir = -_dir
			_idx += _dir
		"once":
			if _idx + 1 >= route.size():
				if role == "target":
					_set_state(DONE)
				else:
					# a guard walked to its post: it stands and keeps watching there (DONE would make it blind)
					var post := route[route.size() - 1]
					route = PackedVector3Array([post])
					waits = PackedFloat32Array([0.0])
					mode = "stand"
					_idx = 0
					home_yaw = face_yaw
				route_finished.emit(self)
			else:
				_idx += 1


func _snap() -> void:
	var space := get_world_3d().direct_space_state if get_world_3d() else null
	if space == null:
		return
	_ray.from = global_position + Vector3(0, 1.2, 0)
	_ray.to = global_position - Vector3(0, 1.5, 0)
	var hit := space.intersect_ray(_ray)
	if not hit.is_empty():
		global_position.y = (hit.position as Vector3).y


func set_torch(on: bool) -> void:
	if on and torch_light == null:
		torch_light = SpotLight3D.new()
		torch_light.light_color = Color(1.0, 0.94, 0.8)
		torch_light.light_energy = 2.2
		torch_light.spot_range = sight_range * 0.75
		torch_light.spot_angle = sight_angle * 0.55
		torch_light.shadow_enabled = false
		torch_light.light_specular = 0.2
		torch_light.position = Vector3(0.18, 1.35, -0.25)
		if figure:
			figure.add_child(torch_light)
		else:
			add_child(torch_light)
	if torch_light:
		torch_light.visible = on and state != OUT


static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _yaw_to(v: Vector3, fallback: float) -> float:
	if Vector2(v.x, v.z).length() < 0.001:
		return fallback
	return atan2(-v.x, -v.z)


static func _turn(from: float, to: float, max_step: float) -> float:
	var d := wrapf(to - from, -PI, PI)
	return from + clampf(d, -max_step, max_step)
