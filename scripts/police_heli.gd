extends Node3D
## The police helicopter (2.2, docs/PLAN_2_2_OPEN_WORLD.md section 1): on station at wanted levels 4 and 5.
##
## - It comes CALL_T s after level 4 is reached, from START_R m away and out of the camera's view, so it is heard and
##   seen on its way in. Flight is kinematic with a real machine's limits: V_MAX, ACC, CLIMB and TURN. It circles the
##   player at ORBIT_R m, ALT m above the ground; it cannot stop or turn at once, so it swings wide when he does.
## - It keeps clear of anything tall: rays look down on the roofs where it will be in LOOK_A and LOOK_B s and straight
##   along its way; the height it needs is held for HOLD_T s, and it slows until it has climbed that far.
## - Sight is real: SIGHT m by day; one ray four times a second against buildings, bridge decks, roofs and the ground.
##   Two clear looks running are needed. At night he must also be in the searchlight's pool, which moves over the
##   ground at LIGHT_V m/s at most. So the Medway Tunnel, the underside of a bridge and covered parking all hide him,
##   and so does outrunning the light. In an open cutting, where the ground mesh lies above the road, that mesh is left
##   out of the ray (the same rule as the car's own mask).
## - Only while sees_player() is true does police.gd learn where he is. When it loses him it knows no more than
##   wanted.last_known (its own last look, or a unit's report) and searches round that in a widening circle.
## - Below level 4 it climbs, flies off and is gone once far away.
##
## API: setup(game); sees_player() -> bool; on_station() -> bool; clear(); state (St); light (SpotLight3D).
## Signals: rotor_changed(on) with this node as the place of the sound; rotor_load(level 0..1) when the blades work
##   harder or easier (climbing, turning), for the pitch; radio(line): "heli_inbound", "heli_visual", "heli_lost",
##   "heli_leaving".
## Model: assets/models/pol_heli.glb, nose along +Z, nodes Body, MainRotor (spins about its Y), TailRotor (about its X),
##   SearchPivot (its +Z is turned to the light's target); plain boxes if it is missing.
## Cost: nothing below level 4. Flying: some vector sums a frame, nine rays a second, one SpotLight3D with no shadow.
## Integration: docs/INTEGRATE_2_2.md "Armed police and helicopter". Test: tools/police_heli_test.gd

const Layers = preload("res://scripts/layers.gd")

signal rotor_changed(on: bool)
signal rotor_load(level: float)
signal radio(line: String)

const MODEL := "res://assets/models/pol_heli.glb"
const MODEL_LOD1 := "res://assets/models/pol_heli_lod1.glb"
const LOD_AT := 90.0          # m
const LEVEL := 4
const CALL_T := 12.0
const START_R := 480.0
const GONE_R := 520.0
const V_MAX := 42.0           # m/s (94 mph): a fast car on an open road gets away
const ACC := 6.0              # m/s2
const CLIMB := 11.0           # m/s
const CLIMB_ACC := 7.0
const TURN := 1.1             # rad/s
const ALT := 48.0             # m over the ground
const ORBIT_R := 52.0
const ORBIT_W := 0.21         # rad/s round him
const CLEAR := 18.0           # m kept above a roof
const LOOK_A := 1.5
const LOOK_B := 3.5
const HOLD_T := 5.0
const SIGHT := 230.0
const TICK := 0.25
const RAY_T := 0.2
const LIGHT_V := 27.0
const LIGHT_R := 9.0          # m: the pool of light he must be in at night
const NIGHT := 0.35           # daynight.night above this: the searchlight is on
const SEARCH_GROW := 2.2      # m/s the search circle widens
const SEARCH_MAX := 110.0
const SEARCH_W := 0.35

enum St { OFF, CALLED, FLYING, LEAVING }

var game: Node = null
var enabled := true
var state: int = St.OFF
var vel := Vector3.ZERO
var light: SpotLight3D
var sightings := 0
## Ground height at (x, z); tests put their own in.
var ground_fn := func(x: float, z: float) -> float: return Terrain.height(x, z)

var _rng := RandomNumberGenerator.new()
var _q := PhysicsRayQueryParameters3D.new()
var _model: Node3D
var _main: Node3D
var _tail: Node3D
var _pivot: Node3D
var _level := 0
var _t := 0.0
var _look_t := 0.0
var _ray_t := 0.0
var _ray_k := 0
var _sees := false
var _clear := 0
var _aim := Vector3.ZERO           # where it believes he is
var _aim_v := Vector3.ZERO
var _lost_t := 0.0
var _spot := Vector3.ZERO          # the middle of the light on the ground
var _ang := 0.0
var _yaw := 0.0
var _need_y := -INF                # the height the last roof seen asks for
var _need_t := 0.0
var _pprev := Vector3.INF
var _pv := Vector3.ZERO
var _load := -1.0
var _away := Vector3.FORWARD
var _said_lost := true


func setup(g: Node) -> void:
	game = g
	_rng.randomize()
	_q.hit_back_faces = true
	_build()
	visible = false
	set_physics_process(false)
	var w = game.get("wanted")
	if w != null:
		w.level_changed.connect(_on_level)


func sees_player() -> bool:
	return _sees


func on_station() -> bool:
	return state == St.FLYING


func clear() -> void:
	_stop()


func _on_level(level: int, _old: int) -> void:
	_level = level
	if level >= LEVEL and enabled:
		if state == St.OFF:
			state = St.CALLED
			_t = CALL_T
			set_physics_process(true)
		elif state == St.LEAVING:
			state = St.FLYING
			_lost_t = 0.0
	elif state == St.CALLED:
		_stop()
	elif state == St.FLYING:
		_leave()


func _stop() -> void:
	if visible:
		rotor_changed.emit(false)
	state = St.OFF
	visible = false
	light.visible = false
	_sees = false
	_clear = 0
	_pprev = Vector3.INF
	vel = Vector3.ZERO
	set_physics_process(false)


func _leave() -> void:
	state = St.LEAVING
	_sees = false
	_clear = 0
	light.visible = false
	var d := global_position - _aim
	d.y = 0.0
	_away = d.normalized() if d.length() > 1.0 else Vector3.FORWARD
	radio.emit("heli_leaving")


func _player() -> Node3D:
	var ce = game.get("car_entry")
	if ce != null and ce.has_method("driving") and not ce.driving() and game.get("player") != null:
		return game.player
	if ce != null and ce.has_method("in_boat") and ce.in_boat():
		return ce.vehicle            # an aircraft or a boat
	return game.get("car")


func _night() -> bool:
	var dn = game.get("daynight")
	return dn != null and float(dn.night) > NIGHT


func _physics_process(dt: float) -> void:
	if game.get("playing") == false:
		return
	var pn := _player()
	if pn == null:
		return
	var pp := pn.global_position
	if state == St.CALLED:
		_t -= dt
		if _t <= 0.0:
			_start(pp)
		return
	if _pprev != Vector3.INF and dt > 0.0:
		var v := (pp - _pprev) / dt
		_pv = _pv.lerp(Vector3.ZERO if v.length() > 90.0 else v, minf(1.0, dt * 6.0))
	_pprev = pp
	if state == St.FLYING:
		_look_t -= dt
		if _look_t <= 0.0:
			_look_t += TICK
			_look(pn, pp)
		_believe(pp, dt)
	_ray_t -= dt
	if _ray_t <= 0.0:
		_ray_t += RAY_T
		_feel_ahead()
	_fly(dt)
	_shine(dt)
	_main.rotate_object_local(Vector3.UP, 38.0 * dt)
	_tail.rotate_object_local(Vector3.RIGHT, 61.0 * dt)
	if state == St.LEAVING:
		var d := Vector2(global_position.x - pp.x, global_position.z - pp.z).length()
		if d > GONE_R and not _in_view(global_position) or d > GONE_R * 2.0:
			_stop()


func _in_view(p: Vector3) -> bool:
	var cam = game.get("cam")
	return cam is Camera3D and (cam as Camera3D).is_inside_tree() and (cam as Camera3D).is_position_in_frustum(p)


func _start(pp: Vector3) -> void:
	var w = game.get("wanted")
	_aim = w.last_known if w != null and w.last_known != Vector3.INF else pp
	var back := Vector3.BACK
	var cam = game.get("cam")
	if cam is Camera3D and (cam as Camera3D).is_inside_tree():
		back = (cam as Camera3D).global_transform.basis.z
	back.y = 0.0
	back = back.normalized() if back.length() > 0.01 else Vector3.BACK
	var at := Vector3.INF
	for k in 8:
		var dir := back.rotated(Vector3.UP, _rng.randf_range(-0.9, 0.9))
		at = pp + dir * START_R
		at.y = float(ground_fn.call(at.x, at.z)) + ALT * 1.6
		if not _in_view(at):
			break
	if _in_view(at):
		_t = 1.0                 # the camera is swinging round: try again in a second
		return
	global_position = at
	var to := (_aim - at)
	to.y = 0.0
	vel = to.normalized() * V_MAX * 0.7
	_yaw = atan2(vel.x, vel.z)
	_ang = atan2(at.x - _aim.x, at.z - _aim.z)
	_spot = _aim
	_aim_v = Vector3.ZERO
	_need_y = -INF
	_lost_t = 0.0
	_said_lost = true
	_clear = 0
	_look_t = 0.0
	_ray_t = 0.0
	state = St.FLYING
	visible = true
	rotor_changed.emit(true)
	radio.emit("heli_inbound")


# ---------- sight ----------

func _look(pn: Node3D, pp: Vector3) -> void:
	var ok := false
	var from := global_position + Vector3.DOWN * 1.2
	var to := pp + Vector3.UP * 1.1
	if from.distance_to(to) < SIGHT and _lit(pp):
		var below := false
		if pn is CharacterBody3D:
			below = pn.get("below") == true
		else:
			below = pn == game.get("car") and game.get("car_below") == true
		ok = _open(from, to, below)
	_clear = _clear + 1 if ok else 0
	var was := _sees
	_sees = _clear >= 2
	if _sees:
		var w = game.get("wanted")
		if w != null:
			w.note_seen(pp)
		if not was:
			sightings += 1
			_said_lost = false
			radio.emit("heli_visual")


## At night only what the searchlight falls on.
func _lit(pp: Vector3) -> bool:
	return not _night() or Vector2(pp.x - _spot.x, pp.z - _spot.z).length() < LIGHT_R


func _open(from: Vector3, to: Vector3, below: bool) -> bool:
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	_q.collision_mask = Layers.SIGHT_MASK & ~(Layers.TERRAIN if below else 0)
	_q.from = from
	_q.to = to
	return space.intersect_ray(_q).is_empty()


## Where it thinks he is: what it sees, else the last report, searched in a widening circle.
func _believe(pp: Vector3, dt: float) -> void:
	if _sees:
		_aim = pp
		_aim_v = _pv
		_lost_t = 0.0
		return
	_lost_t += dt
	if not _said_lost and _lost_t > 1.5:
		_said_lost = true
		radio.emit("heli_lost")
	var w = game.get("wanted")
	var last: Vector3 = w.last_known if w != null else Vector3.INF
	if last == Vector3.INF:
		return
	_aim_v = _aim_v.move_toward(Vector3.ZERO, 8.0 * dt)
	# carries on the way he was going for a moment, then round the last known place
	var r := minf(_lost_t * SEARCH_GROW, SEARCH_MAX)
	var a := _lost_t * SEARCH_W
	_aim = _aim.lerp(last + Vector3(sin(a), 0.0, cos(a)) * r, minf(1.0, dt * 0.8))


# ---------- flight ----------

## Rays down onto the roofs where it will be, and one along its way; in turn, one every RAY_T.
func _feel_ahead() -> void:
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	_q.collision_mask = Layers.WORLD
	var here := global_position
	_ray_k = (_ray_k + 1) % 3
	var flat := Vector3(vel.x, 0.0, vel.z)
	if _ray_k < 2:
		var at := here + flat * (LOOK_A if _ray_k == 0 else LOOK_B)
		var g: float = ground_fn.call(at.x, at.z)
		_q.from = Vector3(at.x, g + 260.0, at.z)
		_q.to = Vector3(at.x, g + 2.0, at.z)
	else:
		_q.from = here
		_q.to = here + flat * LOOK_B + Vector3.DOWN * 4.0
		if flat.length() < 1.0:
			return
	var r := space.intersect_ray(_q)
	if r.is_empty():
		return
	var need: float = r.position.y + CLEAR if _ray_k < 2 else here.y + CLEAR
	if need > _need_y or _need_t <= 0.0:
		_need_y = need
	if need >= _need_y - 6.0:
		_need_t = HOLD_T


func _fly(dt: float) -> void:
	var here := global_position
	var wish := Vector3.ZERO
	if state == St.LEAVING:
		wish = _away * V_MAX
	else:
		_ang += ORBIT_W * dt
		# a fast car: it follows behind on a tighter circle rather than looping round him
		var v := Vector2(_aim_v.x, _aim_v.z).length()
		var r := lerpf(ORBIT_R, ORBIT_R * 0.6, clampf(v / 25.0, 0.0, 1.0))
		var off := Vector3(sin(_ang), 0.0, cos(_ang)) * r
		var to := _aim + off - here
		to.y = 0.0
		wish = Vector3(_aim_v.x, 0.0, _aim_v.z) + to * 0.45 \
			+ Vector3(cos(_ang), 0.0, -sin(_ang)) * r * ORBIT_W
		wish = wish.limit_length(V_MAX)
	# height: over the ground, and over any roof it is coming to
	_need_t -= dt
	var ahead := here + Vector3(vel.x, 0.0, vel.z) * 2.0
	var floor_y := maxf(float(ground_fn.call(here.x, here.z)), float(ground_fn.call(ahead.x, ahead.z))) + ALT
	if state == St.LEAVING:
		floor_y += 40.0
	if _need_t > 0.0:
		floor_y = maxf(floor_y, _need_y)
		if here.y < _need_y - CLEAR * 0.6:
			wish *= 0.15           # not high enough yet: hold back until it is
	var flat := Vector3(vel.x, 0.0, vel.z)
	var was := flat
	flat = flat.move_toward(wish, ACC * (1.6 if wish.length() < flat.length() * 0.5 else 1.0) * dt)
	var vy := clampf((floor_y - here.y) * 0.8, -CLIMB * 0.6, CLIMB)
	vel = Vector3(flat.x, move_toward(vel.y, vy, CLIMB_ACC * dt), flat.z)
	here += vel * dt
	# nose: along the way when moving fast, else towards him
	var nose := flat if flat.length() > 12.0 else _aim - here
	if Vector2(nose.x, nose.z).length() > 1.0:
		_yaw += clampf(wrapf(atan2(nose.x, nose.z) - _yaw, -PI, PI), -TURN * dt, TURN * dt)
	var a := (flat - was) / maxf(dt, 0.0001)
	var f := Vector3(sin(_yaw), 0.0, cos(_yaw))
	var s := Vector3(f.z, 0.0, -f.x)
	var pitch := clampf(flat.dot(f) * 0.006 + a.dot(f) * 0.02, -0.25, 0.3)
	var roll := clampf(-a.dot(s) * 0.045, -0.4, 0.4)
	var want := Basis(Vector3.UP, _yaw) * Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, roll)
	global_transform = Transform3D(global_basis.orthonormalized().slerp(want.orthonormalized(), minf(1.0, dt * 3.0)), here)
	var ld := snappedf(clampf(0.35 + absf(vel.y) / CLIMB * 0.3 + a.length() / ACC * 0.25, 0.0, 1.0), 0.1)
	if absf(ld - _load) > 0.15:
		_load = ld
		rotor_load.emit(ld)


func _shine(dt: float) -> void:
	_spot = _spot.move_toward(_aim, LIGHT_V * dt) if _spot.distance_to(_aim) < 400.0 else _aim
	var on := state == St.FLYING and _night() and global_position.distance_to(_spot) < light.spot_range
	if light.visible != on:
		light.visible = on
	var to := _spot - _pivot.global_position
	if to.length() < 1.0 or absf(to.normalized().y) > 0.995:
		return
	_pivot.global_basis = Basis.looking_at(to, Vector3.UP, true)     # +Z to the ground
	if on:
		light.global_transform = Transform3D(Basis.looking_at(to, Vector3.UP), _pivot.global_position)


# ---------- the machine ----------

func _build() -> void:
	if ResourceLoader.exists(MODEL):
		_model = (load(MODEL) as PackedScene).instantiate()
		add_child(_model)
		_main = _model.find_child("MainRotor", true, false)
		_tail = _model.find_child("TailRotor", true, false)
		_pivot = _model.find_child("SearchPivot", true, false)
		if ResourceLoader.exists(MODEL_LOD1):
			_add_far()
	else:
		_model = Node3D.new()
		add_child(_model)
		_box(_model, Vector3(1.7, 1.7, 4.2), Vector3(0, 0.0, 0.6), Color(0.05, 0.08, 0.2))
		_box(_model, Vector3(0.4, 0.45, 5.0), Vector3(0, 0.35, -3.9), Color(0.95, 0.8, 0.05))
		_box(_model, Vector3(0.12, 1.3, 0.7), Vector3(0, 0.9, -6.2), Color(0.05, 0.08, 0.2))
	if _main == null:
		_main = Node3D.new()
		_main.position = Vector3(0, 1.35, 0.4)
		_model.add_child(_main)
		_box(_main, Vector3(10.4, 0.05, 0.3), Vector3.ZERO, Color(0.06, 0.06, 0.07))
		_box(_main, Vector3(0.3, 0.05, 10.4), Vector3.ZERO, Color(0.06, 0.06, 0.07))
	if _tail == null:
		_tail = Node3D.new()
		_tail.position = Vector3(0.25, 1.0, -6.2)
		_model.add_child(_tail)
		_box(_tail, Vector3(0.04, 1.7, 0.16), Vector3.ZERO, Color(0.06, 0.06, 0.07))
	if _pivot == null:
		_pivot = Node3D.new()
		_pivot.position = Vector3(0, -1.0, 1.9)
		_model.add_child(_pivot)
		_box(_pivot, Vector3(0.4, 0.4, 0.5), Vector3.ZERO, Color(0.1, 0.1, 0.1))
	light = SpotLight3D.new()
	light.name = "Searchlight"
	light.light_color = Color(0.93, 0.97, 1.0)
	light.light_energy = 24.0
	light.spot_range = 170.0
	light.spot_angle = 7.0
	light.spot_attenuation = 0.4
	light.spot_angle_attenuation = 0.6
	light.shadow_enabled = false
	light.visible = false
	add_child(light)


## The simpler machine beyond LOD_AT m: its parts hang under the near one's, so they turn together.
func _add_far() -> void:
	var near := _model.find_children("*", "GeometryInstance3D", true, false)
	for v in near:
		v.visibility_range_end = LOD_AT
	var far: Node3D = (load(MODEL_LOD1) as PackedScene).instantiate()
	for pair in [["MainRotor", _main], ["TailRotor", _tail], ["SearchPivot", _pivot]]:
		var n := far.find_child(pair[0], true, false) as Node3D
		if n != null and pair[1] != null:
			n.owner = null
			n.get_parent().remove_child(n)
			(pair[1] as Node3D).add_child(n)
			n.transform = Transform3D.IDENTITY
			_far_from(n)
	_model.add_child(far)
	_far_from(far)


static func _far_from(n: Node) -> void:
	if n is GeometryInstance3D:
		n.visibility_range_begin = LOD_AT
	for v in n.find_children("*", "GeometryInstance3D", true, false):
		v.visibility_range_begin = LOD_AT


static func _box(parent: Node3D, size: Vector3, at: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = at
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.5
	mi.material_override = m
	parent.add_child(mi)
