class_name TrafficCar
extends AnimatableBody3D
## One traffic vehicle, moved along a short route of road segments (centrelines).
## Its rear axle rolls along a path laid ahead of it (_grow): the lane line, followed as a driver
## steers, never tighter than the car's own lock. So a car turns only while it rolls, slows down for
## a corner before it comes to it, and turns round at a dead end by shunting to and fro.
##
## Vehicles are pooled by Traffic (see traffic.gd): a car leaving the area is hidden and reused
## (reuse()) instead of being freed and built again.
##
## Modes (`mode`):
##   "road"  - normal traffic: follows the road network (default)
##   "chase" - drives toward `chase_target` (a Node3D): along a sat-nav route over data/nav.json when
##             the target is far, steering straight at it when close or when there is no route
##   "stop"  - brakes to a stand and stays put
## Special vehicles (Traffic.spawn_special) are never removed for distance; release them with
## Traffic.release(car).

const Layers = preload("res://scripts/layers.gd")
const SpeedHumps = preload("res://scripts/speed_humps.gd")

static var made := 0     # bodies ever built (the pool test checks reuse)

var sys: Traffic
var style := "hatch"
var route := []          # directed segments; route[0] may already be behind the car
var s := 0.0             # distance travelled along route[0] onwards
var _rlen := 0.0         # length of the whole route (kept by start(), _extend() and drive())
var speed := 0.0
var target_speed := 0.0
var limit := 12.0
var lane_pick := 0
var alive := true
var rb_exit := -1        # exits still to pass on the current roundabout
var rb_len := 0.0
var tail: StandardMaterial3D
var parts := {}          # what CarModel.body() returned (lamp materials); lights follow the time of day (DayNight)
var wheel_r := 0.34      # this car's wheel radius
## The drawn road surface and the bridge decks' collision surface lie about this far above the
## centreline heights in the route, so this is where the tyres' undersides belong.
const ROAD_LIFT := 0.04
const JUMP := 0.1        # m in one tick beyond the car's own speed: put there, not driven (_place)
var wheels: Array[Node3D] = []

# the vehicle type's size and driving numbers (CarModel style keys t_acc, t_dec, t_top)
var half_len := 2.1
var half_w := 0.87
var acc_up := 2.6
var acc_dn := 6.5
var vmax := 40.0

# kept up to date by _place() so Traffic need not ask the engine for transforms every step
var f2 := Vector2(0.0, 1.0)   # heading on the ground
var cur_rb := false           # on a roundabout now
var urgent := false           # set by Traffic for an emergency stop (someone in the road)

# junctions: give way and signals (see Traffic._target_speed)
const NO_KEY := Vector2i(-2147483647, 0)
var jwait := 0.0              # seconds spent waiting at the current give-way line
var jwait_key := NO_KEY
var jgo := NO_KEY             # signal junction the car is committed to (went on amber)
var jstopped := NO_KEY        # counted once per junction for the test counters

## Points ahead (or just passed) where cars come together, kept by find_merges(); Traffic.merge_order() says who goes
## first. Each: [junction key, metres to it, where the road in comes from, where the road out goes to, lane offset
## before, lane offset after, how far to the left the way out points, waiting behind a give-way line or a red or amber light, stuck short of it (stuck_t)].
var merges: Array = []
const M_DIST := 1
const M_FROM := 2
const M_TO := 3
const M_LAT_IN := 4
const M_LAT_OUT := 5
const M_LEFT := 6
const M_HELD := 7
const M_STUCK := 8
## Seconds it has stood for something that is not a merge (someone in the road, the player's car, a road block).
var stuck_t := 0.0
var squeeze := 0.0      # until then it edges past people (Traffic._clock)
## The traffic car it stands for (instance id, 0 when it moves or stands for something else), the room to it and for how
## long; and the one it may leave out of account until then (Traffic._open_ring).
var waits_for := 0
var waits_room := INF
var waits_t := 0.0
var pass_id := 0
var pass_until := 0.0
## The road ahead, kept by find_merges(): seg_key -> [metres to where that piece starts, lane offset on it].
var way := {}
const NO_SEG := Vector4i(-2147483647, 0, 0, 0)
var on_seg := NO_SEG          # the piece the car is on now, how far along it and at what lane offset (_place)
var on_d := 0.0
var on_off := 0.0

# the path its rear axle rolls along, laid ahead by _grow(). S = metres along the route since start(): _s0 + s.
const LAT := 2.8              # m/s2 sideways it takes a bend with
const EASE := 2.8             # m/s2 it slows down with for one
var axle := 1.3               # the rear axle's distance behind the middle
var wb := 2.6                 # wheelbase
var rmin := 4.0               # radius of the rear axle's middle on full lock
var r_out := 5.4              # ... and of the outer front wheel
var gear := 1                 # -1 while it backs
var turning := false          # it is turning round in the road
var _s0 := 0.0
var _off := 0.0               # lane offset at the end of what is laid
var _laid := 0                # pieces of the route whose lane line is laid
var _ln := PackedVector2Array()       # the lane line, and S at each of its points
var _ln_s := PackedFloat32Array()
var _ln_i := 0
var _sharp := PackedFloat32Array()    # S of the corners ahead that need a tight turn
var _sharp_t := PackedFloat32Array()  # ... and how much more than a right angle's worth of room each needs
var _ends := []                       # where the route doubles back: [S, point, direction in, road width]
var _pt := PackedVector2Array()       # the path: rear axle, heading, S, metres driven, curvature, top speed, kind
var _pyaw := PackedFloat32Array()
var _ps := PackedFloat32Array()
var _pd := PackedFloat32Array()
var _pk := PackedFloat32Array()
var _pv := PackedFloat32Array()
var _pg := PackedInt32Array()         # 1 along the lane, 2 forward and -1 back while turning round
var _look := 4.0
var _k := 0
var _d := 0.0
var _pause := 0.0
var _steer := 0.0
var _hill := 0.0
var cross_t := 0.0             # seconds it has waited to turn across the others' way (Traffic._crossing)
var cross_free := 0.0          # until then it does not wait for them

# special vehicles and the chase mode
var special := false
var mode := "road"
var chase_target: Node3D = null
var chase_top := 36.0         # m/s
var _path := PackedVector2Array()
var _pi := 0
var _repath := 0.0
var _yaw := 0.0
var _bent := 0.0             # radians turned this tick
var _gy := 0.0
var _gy_goal := 0.0
var _gy_t := 0
var _tprev := Vector3.INF
var _tvel := 0.0

# chase-mode obstacle avoidance and keeping off the player (set by police.gd; 0 / null = off, as for traffic)
## Layers the look-ahead rays stop at (police: Layers.WORLD | Layers.CARS). 0 = no rays.
var avoid_mask := 0
## Bodies the look-ahead rays ignore (the car being chased, so a unit does not swerve round its own target).
var avoid_exclude: Array[RID] = []
## A body this car never closes in on nearer than keep_gap metres (centre to centre, on the ground).
var keep_off: Node3D = null
var keep_gap := 0.0
const AVOID_EVERY := 3        # physics frames between look-ahead checks (2 rays each)
const AVOID_LOOK := 6.0       # metres of look-ahead at rest, plus AVOID_LOOK_V seconds of speed
const AVOID_LOOK_V := 0.7
const AVOID_TURN := 0.9       # radians of extra steer at full avoidance
var _avoid := 0.0             # -1..1: steer bias away from the nearer obstacle (+ turns towards +side)
var _avoid_slow := 99.0       # speed cap from an obstacle dead ahead
var _av_t := 0
var _aq: PhysicsRayQueryParameters3D = null

# what _brake() last set: [braking, lights on, broken, burnt, the tail material's glow afterwards]
var _brk := []

# distance level of detail: one low-poly mesh far off instead of ~40 parts
static var _far_meshes := {}      # style -> ArrayMesh (main thread only)
## far_mesh()'s materials (CarModel._shared names), one per surface
const FAR_MATS := ["parked_paint", "glass", "tyre", "rim", "head_off", "tail_off", "plate_f", "plate_r"]
var _lod: MeshInstance3D = null
var _far := false


func _init(owner_sys: Traffic, col: Color, lane: int, st_name := "") -> void:
	sys = owner_sys
	lane_pick = lane
	sync_to_physics = false
	# collision-layer step B (docs/COLLISION_LAYERS.md): traffic sits on CARS, so sight rays (SIGHT_MASK) pass
	# it. Mask 0: a kinematic body moved by transform gets no contact response whatever its mask, and Godot
	# pairs two bodies when EITHER mask sees the other's layer, so the player's car (CAR_MASK has CARS) and
	# people (PERSON_MASK) still hit traffic. Traffic-traffic spacing is Traffic's queueing, and chase-mode
	# units steer round obstacles with avoid_mask rays (below).
	collision_layer = Layers.CARS
	collision_mask = Layers.TRAFFIC_MASK
	if st_name == "" or not CarModel.has_style(st_name):
		st_name = ["hatch", "civic", "fiesta", "golf", "golf", "fiesta", "civic"][lane * 2 % 7 if randf() < 0.5 else randi() % 7]
		if randf() < 0.03:
			st_name = "wedge" if randf() < 0.5 else "gt"
	style = st_name
	var st: Dictionary = CarModel.spec(style)
	half_len = float(st.get("len", 4.2)) * 0.5
	half_w = float(st.hw)
	acc_up = float(st.get("t_acc", 2.6))
	acc_dn = float(st.get("t_dec", 6.5))
	vmax = float(st.get("t_top", 40.0))
	chase_top = minf(float(st.get("top", 40.0)) * 0.8, 40.0)
	var top := CarModel.roof_top(style)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(half_w * 2.0, maxf(top - 0.3, 1.1), half_len * 2.0 + 0.1)
	cs.shape = box
	cs.position = Vector3(0, 0.3 + box.size.y * 0.5, 0)
	add_child(cs)
	var m := CarModel.body(col, 1.0, false, style)
	add_child(m.root)
	tail = m.tail
	parts = m
	wheel_r = st.wr
	var wx: float = st.hw - 0.14
	var wz: float = st.wz
	var wzr := CarModel.rear_axle(st)
	axle = wzr
	wb = wz + wzr
	r_out = 1.2 + 1.65 * wb       # 11 m from kerb to kerb for a hatchback, 13 for a van, 22 for a bus
	rmin = sqrt(r_out * r_out - wb * wb) - half_w
	for w_spec in [[-wx, wz], [wx, wz], [-wx, -wzr], [wx, -wzr]]:
		var w := CarModel.wheel(style, w_spec[0])
		w.scale = Vector3.ONE * ((st.wr as float) / 0.34)
		w.position = Vector3(w_spec[0], st.wr, w_spec[1])
		add_child(w)
		wheels.append(w)
	made += 1


## Make a pooled car ready to drive again with a new colour and lane.
func reuse(col: Color, lane: int) -> void:
	CarModel.repaint(parts, col)
	var cd := CarDoors.of(self)
	if cd != null:
		cd.close_all(true)      # car doors chain step 7: a reused car never keeps a door open
	if _lod:
		_lod.set_surface_override_material(0, parts.paint)
	lane_pick = lane
	route = []
	s = 0.0
	speed = 0.0
	target_speed = 0.0
	alive = true
	rb_exit = -1
	rb_len = 0.0
	urgent = false
	jwait = 0.0
	jwait_key = NO_KEY
	jgo = NO_KEY
	jstopped = NO_KEY
	merges = []
	stuck_t = 0.0
	waits_for = 0
	waits_t = 0.0
	pass_id = 0
	cross_t = 0.0
	cross_free = 0.0
	squeeze = 0.0
	way = {}
	on_seg = NO_SEG
	special = false
	mode = "road"
	chase_target = null
	_path = PackedVector2Array()
	_tprev = Vector3.INF
	visible = true
	collision_layer = Layers.CARS
	avoid_mask = 0
	avoid_exclude = []      # a new array: police hands one list to all its units
	keep_off = null
	keep_gap = 0.0
	_avoid = 0.0
	_avoid_slow = 99.0
	set_far(false)


## Taken out of the world into the pool.
func park_in_pool() -> void:
	visible = false
	collision_layer = 0
	alive = false
	chase_target = null
	keep_off = null
	avoid_mask = 0
	route = []
	mode = "road"
	if has_meta("police"):
		remove_meta("police")


static func _len(seg: Dictionary) -> float:
	return (seg.a as Vector2).distance_to(seg.b)


## (from_here: it drives to its lane from where it stands, else it is put there.)
func start(seg: Dictionary, frac: float, from_here := false) -> bool:
	route = [seg]
	_rlen = _len(seg)
	s = _rlen * frac
	var on := _extend()
	_new_path(from_here)
	if not on:
		return false
	limit = minf(sys.SPEED.get(seg.road[2], 11.0), vmax)
	speed = minf(limit * 0.7, bend_speed())
	_place(0.0)
	return true


## Stand still at pos facing dir (a special vehicle with no road under it).
func start_free(pos: Vector3, dir: Vector2) -> void:
	route = []
	s = 0.0
	speed = 0.0
	mode = "stop"
	f2 = dir.normalized() if dir.length() > 0.01 else Vector2(0.0, 1.0)
	_yaw = atan2(f2.x, f2.y)
	_gy = pos.y
	_gy_goal = pos.y
	global_transform = Transform3D(Basis(Vector3.UP, _yaw), pos)


## Keep at least ~120 m of road ahead.
func _extend() -> bool:
	var ahead := _rlen - s
	var guard := 0
	while ahead < 120.0 and guard < 40:
		guard += 1
		var n: Dictionary = sys.next_seg(route[route.size() - 1], self)
		if n.is_empty():
			return ahead > 8.0
		route.append(n)
		var L := _len(n)
		_rlen += L
		ahead += L
	return true


## Centreline point, height and direction at distance d along the route.
func _at(d: float) -> Array:
	var rest := d
	for i in route.size():
		var seg: Dictionary = route[i]
		var L := _len(seg)
		if rest <= L or i == route.size() - 1:
			var t := clampf(rest / maxf(L, 0.001), 0.0, 1.0)
			var a: Vector2 = seg.a
			var b: Vector2 = seg.b
			return [a.lerp(b, t), lerpf(seg.ha, seg.hb, t), (b - a) / maxf(L, 0.001), seg]
		rest -= L
	return [Vector2.ZERO, 0.0, Vector2.UP, route[0]]


func _lane_offset(road: Array) -> float:
	return lane_offset(road, lane_pick)


## Metres to the left of the road's middle at which a car drives (`pick` = lane from the left on a one-way road).
static func lane_offset(road: Array, pick := 0) -> float:
	var w: float = road[3]
	var ow: int = road[4] if road.size() > 4 else 0
	if ow == 0:
		return w * 0.25
	var n: int = maxi(1, road[5] if road.size() > 5 else 1)
	var k := mini(pick, n - 1)
	return w * 0.5 - (k + 0.5) * w / n


func on_rb() -> bool:
	if mode != "road" or route.is_empty():
		return false
	return Traffic.is_rb(_at(s)[3].road)


## [distance, point] of the next roundabout entry within `within` metres, or [].
func rb_entry_ahead(within: float) -> Array:
	if mode != "road":
		return []
	var acc := -s
	for i in route.size():
		var seg: Dictionary = route[i]
		if i > 0 and Traffic.is_rb(seg.road) and not Traffic.is_rb(route[i - 1].road) and acc > -2.0:
			return [maxf(acc, 0.0), seg.a]
		acc += _len(seg)
		if acc > within:
			break
	return []


## [distance to the junction point, the segment leaving it] for the next junction within `within`
## metres that has a give-way line or signals (segment key "jk" > 0, set by Traffic.next_seg), or [].
## The distance can be slightly negative just after the car has crossed the junction point.
func junction_ahead(within: float) -> Array:
	if mode != "road":
		return []
	var acc := -s
	for i in route.size():
		var seg: Dictionary = route[i]
		if i > 0 and acc > -6.0 and int(seg.get("jk", 0)) > 0:
			return [acc, seg]
		acc += _len(seg)
		if acc > within:
			break
	return []


static func lanes_of(road: Array) -> int:
	return 0 if road.size() <= 4 or int(road[4]) == 0 else maxi(1, road[5] if road.size() > 5 else 1)


## Names a directed piece of road.
static func seg_key(seg: Dictionary) -> Vector4i:
	if not seg.has("sk"):
		var a := Traffic.jkey(seg.a)
		var b := Traffic.jkey(seg.b)
		seg["sk"] = Vector4i(a.x, a.y, b.x, b.y)
	return seg.sk


## Fill `merges` with the merge points within `within` metres (segment key "mg", set by Traffic.next_seg), and `way`.
func find_merges(within: float) -> void:
	merges.clear()
	way.clear()
	var acc := -s
	for i in route.size():
		var seg: Dictionary = route[i]
		way[seg_key(seg)] = [acc, _lane_offset(seg.road)]
		if i > 0 and acc > -half_len - 3.0 and seg.get("mg", false):
			var prev: Dictionary = route[i - 1]
			var din: Vector2 = (prev.b as Vector2) - (prev.a as Vector2)
			var out: Vector2 = ((seg.b as Vector2) - (seg.a as Vector2)).normalized()
			var jk := int(seg.get("jk", 0))
			var held := jk > 0 and acc - float(seg.jb) - half_len > -0.8 and (jk == 1 or sys.signal_state(seg.jp, seg.ja) != 0)
			merges.append([Traffic.jkey(seg.a), acc, Traffic.jkey(prev.a), Traffic.jkey(seg.b), _lane_offset(prev.road),
				_lane_offset(seg.road), out.dot(Vector2(din.y, -din.x).normalized()), held, stuck_t > 2.0 and acc > 0.0])
		acc += _len(seg)
		if acc > within:
			break


func fwd2() -> Vector2:
	return f2


func bend_speed() -> float:
	var v := _pv[mini(_k + 1, _pv.size() - 1)] if not _pv.is_empty() else 99.0
	return v if speed < 13.0 else minf(v, _bend_far())      # faster than that it must look beyond the path laid


func _bend_far() -> float:
	var d := 12.0 + speed * 1.6
	var here: Array = _at(s)
	var there: Array = _at(s + d)
	var ang := acos(clampf((here[2] as Vector2).dot(there[2]), -1.0, 1.0))
	if ang < 0.05:
		return 99.0
	return maxf(4.0, sqrt(3.2 * d / ang))


func drive(dt: float) -> void:
	if mode == "chase":
		_drive_chase(dt)
		return
	if mode == "stop" or route.is_empty():
		_drive_stop(dt)
		return
	var acc := acc_up if target_speed > speed else (9.0 if urgent else acc_dn)
	var was := speed
	speed = move_toward(speed, target_speed, acc * dt)
	if _pause > 0.0:
		_pause -= dt
		speed = 0.0
	_d += speed * dt
	_grow(8)
	var on := _along() - _s0
	var gone := on - s
	s = on
	for m: Array in merges:
		m[M_DIST] -= gone      # both cars of a pair must see the same order, whichever looked last
	_brake(speed < was - 0.01 or speed < 0.3)
	# drop segments well behind, add more ahead
	while route.size() > 2 and s > _len(route[0]) + 12.0:
		var L0 := _len(route[0])
		s -= L0
		_rlen -= L0
		_s0 += L0
		_laid -= 1
		var was_rb := Traffic.is_rb(route[0].road)
		route.pop_front()
		if was_rb and not Traffic.is_rb(route[0].road):
			sys.rb_done += 1
	if not _extend():
		if _rlen - s < 3.0:
			if special:
				mode = "stop"   # a special vehicle stays where its road ran out
				_yaw = atan2(f2.x, f2.y)
				_gy = global_position.y
				_gy_goal = _gy
				return
			alive = false
			return
	_place(dt)


func _place(dt: float) -> void:
	var here: Array = _at(s)
	var road: Array = here[3].road
	limit = minf(sys.SPEED.get(road[2], 11.0), vmax)
	cur_rb = Traffic.is_rb(road)
	on_seg = seg_key(here[3])
	on_d = (here[0] as Vector2).distance_to(here[3].a)
	on_off = _lane_offset(road)
	# where the path has it: the rear axle on it, the body along its heading
	var k := mini(_k, _pt.size() - 2)
	var t := clampf((_d - _pd[k]) / maxf(_pd[k + 1] - _pd[k], 0.001), 0.0, 1.0)
	var yaw := lerp_angle(_pyaw[k], _pyaw[k + 1], t)
	var dir := Vector2(sin(yaw), cos(yaw))
	f2 = dir
	var c: Vector2 = _pt[k].lerp(_pt[k + 1], t) + dir * axle
	# speed humps: slow down for one and ride over it
	limit = minf(limit, SpeedHumps.limit(road, c, dir))
	var up_f := SpeedHumps.lift(road, c + dir * 1.3)
	var up_r := SpeedHumps.lift(road, c - dir * 1.3)
	var pos := Vector3(c.x, (here[1] as float) + ROAD_LIFT + (up_f + up_r) * 0.5, c.y)
	var hill := ((here[3].hb as float) - (here[3].ha as float)) / maxf(_len(here[3]), 1.0) * dir.dot(here[2])
	_hill = hill if dt == 0.0 else lerpf(_hill, hill, minf(1.0, speed * dt / 3.0))
	var f3 := Vector3(dir.x, _hill + (up_f - up_r) / 2.6, dir.y).normalized()
	var to := Transform3D(Basis.looking_at(-f3, Vector3.UP), pos)
	# Being put on a road from elsewhere moves the car metres in one tick. The physics engine reads that as speed
	# (over 1000 m/s) and flung a car it touched off the map. A body set to kinematic anew takes its next place
	# without a speed.
	var turned := (to.basis.z - global_transform.basis.z).length() * half_len
	if pos.distance_to(global_position) > speed * dt * 1.5 + JUMP or turned > speed * dt + JUMP:
		PhysicsServer3D.body_set_mode(get_rid(), PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_mode(get_rid(), PhysicsServer3D.BODY_MODE_KINEMATIC)
	global_transform = to
	_roll(dt, _pk[k + 1])


## The wheels turn with the speed and the front ones point where it goes (curve: 1/m, + to the left).
func _roll(dt: float, curve: float) -> void:
	if _far:
		return
	_steer = move_toward(_steer, atan(wb * curve), 1.6 * dt)
	for i in wheels.size():
		wheels[i].rotation.x += speed * gear * dt / wheel_r
		if i < 2:
			wheels[i].rotation.y = _steer


# ---------- the path ahead ----------

## Begin a path: on the lane at s, or from where the car stands.
func _new_path(from_here := false) -> void:
	_s0 = 0.0
	_laid = 0
	_ln.clear()
	_ln_s.clear()
	_ln_i = 0
	_sharp.clear()
	_sharp_t.clear()
	_ends.clear()
	for arr in [_pyaw, _ps, _pd, _pk, _pv]:
		arr.clear()
	_pt.clear()
	_pg.clear()
	_k = 0
	_d = 0.0
	_pause = 0.0
	_steer = 0.0
	gear = 1
	turning = false
	_look = rmin
	_lay()
	var c := _lane_at(s)
	var f := (_lane_at(s + 1.0) - _lane_at(s - 1.0)).normalized()
	if from_here:
		c = Vector2(global_position.x, global_position.z)
		f = f2
	elif f == Vector2.ZERO:
		f = _at(s)[2]
	_point(c - f * axle, atan2(f.x, f.y), s, 0.0, 0.0, 1)
	_grow(30)


func _point(p: Vector2, yaw: float, at_s: float, ds: float, curve: float, kind: int) -> void:
	var v := minf(99.0, sqrt(LAT / maxf(absf(curve), 0.0001)))
	if kind != 1:
		v = minf(v, 2.2)
	var n := _pt.size()
	if n > 0 and signi(_pg[n - 1]) != signi(kind):
		_pv[n - 1] = 0.35      # it stops there to change gear
	_pt.append(p)
	_pyaw.append(yaw)
	_ps.append(at_s)
	_pd.append((_pd[n - 1] if n > 0 else 0.0) + ds)
	_pk.append(curve)
	_pv.append(v)
	_pg.append(kind)
	# slow down in time for it
	var i := n - 1
	while i >= _k:
		var w := sqrt(_pv[i + 1] * _pv[i + 1] + 2.0 * EASE * (_pd[i + 1] - _pd[i]))
		if _pv[i] <= w:
			break
		_pv[i] = w
		i -= 1


## Move on along the path to _d; returns S there.
func _along() -> float:
	var last := _pt.size() - 1
	while _k < last - 1 and _d >= _pd[_k + 1]:
		_k += 1
		if signi(_pg[_k + 1]) != signi(_pg[_k]):
			_d = _pd[_k]
			speed = 0.0
			_pause = 0.5
			break
	_d = minf(_d, _pd[last])
	var kind := _pg[_k + 1]
	gear = signi(kind)
	turning = kind != 1
	var at_s := lerpf(_ps[_k], _ps[_k + 1], clampf((_d - _pd[_k]) / maxf(_pd[_k + 1] - _pd[_k], 0.001), 0.0, 1.0))
	if _k > 60:
		_pt = _pt.slice(_k)
		_pyaw = _pyaw.slice(_k)
		_ps = _ps.slice(_k)
		_pd = _pd.slice(_k)
		_pk = _pk.slice(_k)
		_pv = _pv.slice(_k)
		_pg = _pg.slice(_k)
		_k = 0
		var cut := maxi(0, _ln_i - 3)
		if cut > 20:
			_ln = _ln.slice(cut)
			_ln_s = _ln_s.slice(cut)
			_ln_i -= cut
	return at_s


## The first point of the path within `within` metres where it turns sharply, counted from where it is, or -1.
func next_bend(within: float) -> int:
	var far := _d + within
	for i in range(_k + 1, _pt.size()):
		if _pd[i] > far:
			break
		if absf(_pk[i]) > 0.07:
			return i - _k
	return -1


## The next `n` points of the path, about a metre apart (`way`), and how far on each is (`at`).
func path_ahead(n: int, way: PackedVector2Array, at: PackedFloat32Array) -> void:
	var last := -9.0
	for i in range(_k + 1, mini(_k + n, _pt.size())):
		if _pd[i] - last >= 0.9:
			last = _pd[i]
			way.append(_pt[i])
			at.append(last - _d)


## The first point of `way` that this car's body, or its path for the next `secs` seconds, comes within `gap` metres of, or -1.
func path_meets(way: PackedVector2Array, gap: float, secs: float) -> int:
	var far := _d + speed * secs
	var a := Vector2(global_position.x, global_position.z) - f2 * half_len
	var b := a + f2 * half_len * 2.0
	var best := -1
	var i := _k + 1
	while true:
		var u := b - a
		var len2 := maxf(u.length_squared(), 0.0001)
		for w in (way.size() if best < 0 else best):
			var q := way[w] - a
			if (q - u * clampf(q.dot(u) / len2, 0.0, 1.0)).length_squared() < gap * gap:
				best = w
				break
		while i < _pt.size() and _pd[i] < _d + axle + half_len:
			i += 1
		if i >= _pt.size() or _pd[i] > far + axle + half_len:
			return best
		a = b
		b = _pt[i]
		i += 1 if _pd[mini(i + 1, _pt.size() - 1)] - _pd[i] > 1.0 else 3
	return best

## The lane line of the pieces of the route not laid yet: where the lane's middle turns at each joint, going over to
## another offset (a road of another width, a lane less) little by little.
func _lay() -> void:
	if _laid >= route.size() - 1 and not _ln.is_empty():
		return
	var at := _s0
	for i in _laid:
		at += _len(route[i])
	while _laid < route.size():
		var seg: Dictionary = route[_laid]
		var L := _len(seg)
		var a: Vector2 = seg.a
		var d := ((seg.b as Vector2) - a) / maxf(L, 0.001)
		var n := Vector2(d.y, -d.x)
		var want := _lane_offset(seg.road)
		if _ln.is_empty():
			_off = want
			_ln.append(a + n * _off)
			_ln_s.append(at)
		if _laid == route.size() - 1:
			break      # its end depends on what comes next
		var slope: float = 1.0 / (6.0 + float(sys.SPEED.get(seg.road[2], 11.0)))
		if absf(want - _off) > 0.05:
			var need := absf(want - _off) / slope
			if need < L - 1.0:
				_ln.append(a + d * need + n * want)
				_ln_s.append(at + need)
		_off = move_toward(_off, want, L * slope)
		var nx: Dictionary = route[_laid + 1]
		var Ln := _len(nx)
		var dn := ((nx.b as Vector2) - (nx.a as Vector2)) / maxf(Ln, 0.001)
		var nn := Vector2(dn.y, -dn.x)
		var j: Vector2 = seg.b
		at += L
		_laid += 1
		var c := d.dot(dn)
		if c < -0.94:
			_ln.append(j + n * _off)
			_ln_s.append(at)
			_off = _lane_offset(nx.road)
			_ln.append(j + nn * _off)
			_ln_s.append(at + 0.01)
			_ends.append([at, j, d, float(seg.road[3])])
			continue
		var x := d.cross(dn)
		var p := j + (n + nn).normalized() * _off
		if c < 0.94:      # over 20 degrees: the two lanes' lines meet there
			_sharp.append(at)
			_sharp_t.append(clampf(sqrt((1.0 - c) / (1.0 + c)), 1.0, 2.0))
			var o2 := _lane_offset(nx.road)
			if absf(x) > 0.1:
				var u := (nn * o2 - n * _off).cross(dn) / x
				var w := (nn * o2 - n * _off).cross(d) / x
				if u > -0.8 * L and w < 0.8 * Ln and absf(u) < 9.0:
					p = j + n * _off + d * u
			if x < -0.7:
				p += (d - dn).normalized() * 0.5      # a tight left: swing out a little, clear of the kerb
			_off = o2
		_ln.append(p)
		_ln_s.append(at)


## The lane line at S, going on straight beyond its ends.
func _lane_at(at_s: float) -> Vector2:
	var n := _ln.size()
	if n < 2:
		var h: Array = _at(at_s - _s0)
		var d: Vector2 = h[2]
		return (h[0] as Vector2) + Vector2(d.y, -d.x) * _off + d * maxf(0.0, at_s - _s0 - _rlen)
	_ln_i = clampi(_ln_i, 0, n - 2)
	while _ln_i < n - 2 and _ln_s[_ln_i + 1] < at_s:
		_ln_i += 1
	while _ln_i > 0 and _ln_s[_ln_i] > at_s:
		_ln_i -= 1
	var a := _ln_s[_ln_i]
	var b := _ln_s[_ln_i + 1]
	var t := (at_s - a) / maxf(b - a, 0.001)
	if at_s > b:
		# past the last joint laid: along the piece of route after it
		var h: Array = _at(at_s - _s0)
		var d: Vector2 = h[2]
		return (h[0] as Vector2) + Vector2(d.y, -d.x) * _off + d * maxf(0.0, at_s - _s0 - _rlen)
	return _ln[_ln_i].lerp(_ln[_ln_i + 1], t)


## Lay the path on, at most `most` points, as far as the car may need to brake. It steers at a point of the lane a little
## ahead of the rear axle, as a driver does, with no more lock than it has.
func _grow(most: int) -> void:
	var far := _d + clampf(speed * speed / (2.0 * EASE) + 10.0, 14.0, 60.0)
	var n := _pt.size() - 1
	if _pd[n] >= far and n > _k + 1:
		return
	_lay()
	for turn in most:
		if _pd[n] >= far and n > _k + 1:
			return
		var at_s := _ps[n]
		var p := _pt[n]
		var yaw := _pyaw[n]
		if not _ends.is_empty() and at_s >= float(_ends[0][0]) - maxf(r_out - axle, half_len + 0.5):
			_turn_round(_ends.pop_front())
			n = _pt.size() - 1
			continue
		while not _sharp.is_empty() and _sharp[0] < at_s + 0.5:
			_sharp.remove_at(0)
			_sharp_t.remove_at(0)
		var road_v: float = sys.SPEED.get(_at(at_s - _s0)[3].road[2], 11.0)
		var want := rmin * LOOK + maxf(0.0, road_v - 9.0) * 0.9
		var corner := 99.0
		if not _sharp.is_empty():
			corner = _sharp[0] - at_s + axle
			var least := rmin * LOOK * _sharp_t[0]
			want = clampf(corner, least, maxf(want, least))
		_look = minf(want, _look + 0.5)
		var to_s := at_s - axle + _look
		var aim := Vector2.ZERO
		if not _ends.is_empty() and to_s > float(_ends[0][0]):
			var e: Array = _ends[0]
			aim = _lane_at(float(e[0])) + (e[2] as Vector2) * (to_s - float(e[0]))
		else:
			aim = _lane_at(to_s)
		var f := Vector2(sin(yaw), cos(yaw))
		var r := aim - p
		var left := r.dot(Vector2(f.y, -f.x))
		var kmax := 1.0 / rmin
		var curve := 2.0 * left / maxf(r.length_squared(), 1.0)
		if r.dot(f) < 0.0:
			curve = kmax * (1.0 if left >= 0.0 else -1.0)
		var ds := 0.5 if _look < 8.0 or corner < 14.0 or absf(curve) > 0.03 else (1.5 if _look < 16.0 else 3.0)
		curve = clampf(curve, -kmax, kmax)
		curve = move_toward(_pk[n], curve, kmax * ds / 1.5)      # the time it takes to turn the wheel
		yaw += curve * ds * 0.5
		f = Vector2(sin(yaw), cos(yaw))
		p += f * ds
		yaw += curve * ds * 0.5
		# how far along the route its middle has got
		var mid := p + Vector2(sin(yaw), cos(yaw)) * axle
		var lane := _lane_at(at_s)
		var way := (_lane_at(at_s + 1.5) - _lane_at(at_s - 1.5)).normalized()
		_point(p, wrapf(yaw, -PI, PI), at_s + clampf((mid - lane).dot(way), 0.25 * ds, 2.0 * ds), ds, curve, 1)
		n += 1


const LOOK := 1.15            # how far ahead of the rear axle it steers at the least, in turning radii


## Turn round where the road ends, e: [S, end of the road, direction in, road width]. Full lock to the right until the
## front is at the far kerb, back on the other lock until the tail is at the near one, and so on, the way a driver does.
func _turn_round(e: Array) -> void:
	var j: Vector2 = e[1]
	var d: Vector2 = e[2]
	var left := Vector2(d.y, -d.x)
	var yaw0 := atan2(d.x, d.y)
	var side := maxf(float(e[3]) * 0.5 + 0.2, half_len + 0.4)      # room to each side of the road's middle
	var n := _pt.size() - 1
	var p := _pt[n]
	var yaw := _pyaw[n]
	var s_in := _ps[n]
	var first := n + 1
	var fwd := true
	var len_leg := 0.0
	var ds := 0.25
	for i in 260:
		var ny := yaw - ds / rmin
		var m := Vector2(sin((yaw + ny) * 0.5), cos((yaw + ny) * 0.5))
		var np := p + m * (ds if fwd else -ds)
		var f := Vector2(sin(ny), cos(ny))
		var mid := np + f * axle
		var tip := mid + f * (half_len if fwd else -half_len)
		var out := false
		for w: float in [half_w, -half_w]:
			var q := tip + Vector2(f.y, -f.x) * w - j
			var l := q.dot(left)
			out = out or absf(l) > side and signf(l) == signf((f if fwd else -f).dot(left)) or q.dot(d) > 0.8 and (f if fwd else -f).dot(d) > 0.0
		if out:
			if len_leg < 0.4:
				side += 0.2      # no room at all: over the kerb a little
			fwd = not fwd
			len_leg = 0.0
			continue
		p = np
		yaw = ny
		len_leg += ds
		_point(p, wrapf(yaw, -PI, PI), s_in, ds, (-1.0 if fwd else 1.0) / rmin, 2 if fwd else -1)
		if yaw0 - yaw > (2.5 if fwd else PI - 0.2):
			break
	var back := (j - (p + Vector2(sin(yaw), cos(yaw)) * axle)).dot(d)
	var s_out: float = float(e[0]) + maxf(back, 0.5)
	n = _pt.size()
	for i in range(first, n):
		_ps[i] = lerpf(s_in, s_out, float(i - first + 1) / (n - first))
	_look = rmin * LOOK

## Brake lights, touching the lamp material only when something changed: setting it for every car on every
## step was 60 needless calls into the renderer.
func _brake(on: bool) -> void:
	var lit: bool = parts.get("lit", false)
	var broken: bool = parts.get("broken", false)
	var burnt: bool = parts.get("burnt", false)
	if not _brk.is_empty() and _brk[0] == on and _brk[1] == lit and _brk[2] == broken and _brk[3] == burnt \
			and (tail == null or tail.emission_energy_multiplier == _brk[4]):
		return
	CarModel.set_brake(parts, on, 3.5)
	_brk = [on, lit, broken, burnt, tail.emission_energy_multiplier if tail else 0.0]


func _drive_stop(dt: float) -> void:
	var was := speed
	speed = move_toward(speed, 0.0, acc_dn * dt)
	_brake(true)
	if speed > 0.01 or was > 0.01:
		_free_move(dt)


# ---------- chase ----------

## Drive toward `target` (a Node3D) until told otherwise.
func set_chase(target: Node3D) -> void:
	if mode == "road" and not route.is_empty():
		_gy = global_position.y
	elif mode != "chase":
		_gy = global_position.y
	_gy_goal = _gy
	_yaw = atan2(f2.x, f2.y)
	chase_target = target
	mode = "chase"
	_repath = 0.0
	_path = PackedVector2Array()
	_pi = 0
	_tprev = Vector3.INF
	route = []


## Back to ordinary traffic on the nearest road (false if there is none within 30 m).
func set_road() -> bool:
	var p := global_position
	var seg: Dictionary = sys.seg_near(Vector2(p.x, p.z), f2, 30.0)
	if seg.is_empty():
		mode = "stop"
		return false
	mode = "road"
	chase_target = null
	var keep := speed
	if not start(seg, float(seg.get("frac", 0.5)), true):
		mode = "stop"
		return false
	speed = keep
	return true


func stop_here() -> void:
	if mode == "road":
		_yaw = atan2(f2.x, f2.y)
		_gy = global_position.y
		_gy_goal = _gy
	mode = "stop"
	route = []


func _drive_chase(dt: float) -> void:
	if chase_target == null or not is_instance_valid(chase_target) or not chase_target.is_inside_tree():
		chase_target = null
		mode = "stop"
		return
	var gp := global_position
	var p := Vector2(gp.x, gp.z)
	var tp3 := chase_target.global_position
	var tp := Vector2(tp3.x, tp3.z)
	if _tprev != Vector3.INF and dt > 0.0:
		_tvel = lerpf(_tvel, tp3.distance_to(_tprev) / dt, 0.2)
	_tprev = tp3
	var dist := p.distance_to(tp)
	_repath -= dt
	if _repath <= 0.0 and dist > 45.0 and sys.take_path_budget():
		_path = sys.road_path(p, f2, tp)
		_pi = 0
		_repath = 1.5 if dist < 300.0 else 3.0
	var aim := tp
	var n := _path.size()
	if dist > 40.0 and n >= 2:
		while _pi < n - 1:
			var a := _path[_pi]
			var b := _path[_pi + 1]
			if (p - b).dot(b - a) > -2.0 * (b - a).length() or p.distance_to(b) < 6.0:
				_pi += 1
			else:
				break
		if _pi < n - 1:
			var look := 8.0 + speed * 0.6
			var j := _pi + 1
			aim = _path[j]
			var rem := look - p.distance_to(aim)
			while rem > 0.0 and j < n - 1:
				var L := _path[j].distance_to(_path[j + 1])
				if L >= rem:
					aim = _path[j].lerp(_path[j + 1], rem / maxf(L, 0.001))
					break
				rem -= L
				j += 1
				aim = _path[j]
	var want := aim - p
	var v := 0.0
	if avoid_mask != 0:
		_look_ahead()
	else:
		_avoid = 0.0
		_avoid_slow = 99.0
	if want.length() > 0.5:
		var ang := wrapf(atan2(want.x, want.y) - _yaw, -PI, PI)
		# rad/s; never more than its lock gives at that speed: it cannot turn at a stand
		var rate := minf(0.25 + clampf(speed / 6.0, 0.0, 1.6), speed / rmin)
		# obstacle ahead: bend the wanted heading away from it (fades out close to the target)
		var steer := ang + _avoid * AVOID_TURN * clampf((dist - 8.0) / 10.0, 0.0, 1.0)
		_bent = clampf(steer, -rate * dt, rate * dt)
		_yaw += _bent
		v = maxf(5.0, chase_top * (1.0 - absf(ang) / 1.4))
	# close in without overshooting: brake in time to sit about 7 m off the target at its speed
	v = minf(v, _tvel + sqrt(2.0 * 6.0 * maxf(dist - 7.0, 0.0)))
	v = minf(v, _avoid_slow)
	# never run into keep_off (the player's car): brake to a stand keep_gap metres off it
	if keep_off != null and keep_gap > 0.0 and is_instance_valid(keep_off) and keep_off.is_inside_tree():
		var kp := keep_off.global_position
		var kd := p.distance_to(Vector2(kp.x, kp.z))
		v = minf(v, sqrt(2.0 * 8.0 * maxf(kd - keep_gap, 0.0)) + (_tvel if keep_off == chase_target else 0.0))
	v = minf(v, chase_top)
	var was := speed
	speed = move_toward(speed, v, (acc_up * 1.8 if v > speed else 8.0) * dt)
	_brake(speed < was - 0.01 or speed < 0.3)
	_free_move(dt)


## Chase-mode look-ahead: two rays from the front corners along the heading (avoid_mask), every AVOID_EVERY
## physics frames. Sets _avoid (steer away from the nearer hit) and _avoid_slow (brake when both are blocked).
## Hits on near-flat surfaces (road decks, ramps, the ground uphill) are ignored.
func _look_ahead() -> void:
	_av_t -= 1
	if _av_t > 0:
		return
	_av_t = AVOID_EVERY
	var w: World3D = get_world_3d() if is_inside_tree() else null
	if w == null:
		_avoid = 0.0
		_avoid_slow = 99.0
		return
	var space := w.direct_space_state
	if _aq == null:
		_aq = PhysicsRayQueryParameters3D.new()
	_aq.collision_mask = avoid_mask
	var ex: Array[RID] = avoid_exclude.duplicate()
	ex.append(get_rid())
	_aq.exclude = ex
	var f := Vector2(sin(_yaw), cos(_yaw))
	var sd := Vector2(f.y, -f.x)          # turning towards sd is +yaw
	var look := minf(AVOID_LOOK + speed * AVOID_LOOK_V, 30.0)
	var gp := global_position
	var y := gp.y + 0.8
	var near: Array[float] = [1.0, 1.0]   # [on the +sd side, on the -sd side], fraction of `look`
	for k in 2:
		var sg := 1.0 if k == 0 else -1.0
		var o := Vector2(gp.x, gp.z) + f * half_len * 0.8 + sd * (sg * half_w * 0.9)
		var e := o + (f + sd * (sg * 0.05)).normalized() * look
		_aq.from = Vector3(o.x, y, o.y)
		_aq.to = Vector3(e.x, y, e.y)
		var hit := space.intersect_ray(_aq)
		if not hit.is_empty() and absf((hit.normal as Vector3).y) < 0.7:
			near[k] = _aq.from.distance_to(hit.position) / look
	var a := near[0]
	var b := near[1]
	if a >= 1.0 and b >= 1.0:
		_avoid = move_toward(_avoid, 0.0, 0.4)
		_avoid_slow = 99.0
		return
	var push := 1.0 - minf(a, b)
	# dead ahead (both rays blocked at about the same range): keep turning the same way. Only when BOTH hit:
	# one ray just clipping something near its far end (a=0.95, b=1.0) must still turn away from that side.
	if a < 1.0 and b < 1.0 and absf(a - b) < 0.1:
		_avoid = (signf(_avoid) if _avoid != 0.0 else 1.0) * push
	else:
		_avoid = -push if a < b else push      # the +sd side is nearer: turn towards -sd
	if a < 1.0 and b < 1.0:
		_avoid_slow = maxf(3.0, sqrt(2.0 * 6.0 * maxf(minf(a, b) * look - 2.0, 0.0)))
	else:
		_avoid_slow = 99.0


## Move along the current yaw at the current speed, following the ground.
func _free_move(dt: float) -> void:
	var f := Vector2(sin(_yaw), cos(_yaw))
	var gp := global_position
	var p := Vector2(gp.x, gp.z) + f * speed * dt
	# hard floor for keep_off: a step that would end inside the gap and closer than now is not taken
	if keep_off != null and keep_gap > 0.0 and speed > 0.0 and is_instance_valid(keep_off) and keep_off.is_inside_tree():
		var kp := keep_off.global_position
		var k2 := Vector2(kp.x, kp.z)
		var dn := p.distance_to(k2)
		if dn < keep_gap and dn < Vector2(gp.x, gp.z).distance_to(k2):
			p = Vector2(gp.x, gp.z)
			# hold here; when the body is the chased car keep its pace (not 0), so a unit that overshoots onto a
			# braking car does not drop to a stand and fall far behind once it pulls away. A player on foot (not
			# a RigidBody3D) still stops the unit dead, so police.gd's officer gets out (speed < 2).
			speed = minf(speed, _tvel) if keep_off == chase_target and keep_off is RigidBody3D else 0.0
	_gy_t -= 1
	if _gy_t <= 0:
		_gy_t = 5
		_gy_goal = sys.ground_at(p, _gy)
	_gy = lerpf(_gy, _gy_goal, minf(1.0, dt * 8.0))
	f2 = f
	cur_rb = false
	global_transform = Transform3D(Basis(Vector3.UP, _yaw), Vector3(p.x, _gy, p.y))
	gear = 1
	turning = false
	_roll(dt, clampf(_bent / maxf(speed * dt, 0.001), -1.0 / rmin, 1.0 / rmin))
	_bent = 0.0


# ---------- level of detail ----------

static func has_far_mesh(st_name: String) -> bool:
	return _far_meshes.has(st_name)


## The same mesh as CarModel.parked_mesh(st_name), put together from arrays on the CPU (about 1 ms).
## parked_mesh() joins its parts with SurfaceTool.append_from(), which reads each part back from the graphics
## card (as does PrimitiveMesh.get_mesh_arrays(), hence box_arrays() and tube_arrays() here): a wait of about
## 30 ms for each style, in the middle of a physics step. Same surfaces, vertex formats
## and materials, so the pipelines the warm-up compiled for parked cars fit (tools/traffic_test.gd compares them).
static func far_mesh(st_name: String) -> ArrayMesh:
	if _far_meshes.has(st_name):
		return _far_meshes[st_name]
	var ms := CarModel.model(st_name)
	if ms != null:
		_far_meshes[st_name] = ms.far      # a modelled body: its far level of detail on its wheels, 4 draw calls
		return ms.far
	var st: Dictionary = CarModel.spec(st_name)
	var shell := CarModel._loft_solid(st_name, CarModel._profile(st_name, "shell"), st.get("sec_shell", CarModel.SEC_SHELL), true, 1.0, 8, 5)
	var glass := CarModel._loft_solid(st_name, CarModel._profile(st_name, "glass"), st.get("sec_glass", CarModel.SEC_GLASS), false, 1.0, 6, 5)
	var roof := CarModel._loft_solid(st_name, CarModel._profile(st_name, "roof"), st.get("sec_roof", CarModel.SEC_ROOF), false, 1.0, 4, 5)
	var fit := CarModel._fittings(st_name, 1.0)
	var tyre := tube_arrays(0.34, 0.23, 12)
	var rim := tube_arrays(0.22, 0.235, 10)
	var lamp := box_arrays(Vector3(0.4, 0.12, 0.06))
	var plate := box_arrays(Vector3(0.52, 0.11, 0.02))
	var axles: Array = []
	var k := float(st.wr) / 0.34
	var wx := float(st.hw) - 0.14
	var wzr := CarModel.rear_axle(st)
	for w in [[-wx, st.wz], [wx, st.wz], [-wx, -wzr], [wx, -wzr]]:
		axles.append(Transform3D(Basis(Vector3.BACK, PI / 2.0).scaled(Vector3.ONE * k), Vector3(w[0], st.wr, w[1])))
	var am := ArrayMesh.new()
	for g in [
		["parked_paint", _join_solids([shell, roof])],
		["glass", _join_solids([glass])],
		["tyre", join_arrays([[tyre, axles]])],
		["rim", join_arrays([[rim, axles]])],
		["head_off", join_arrays([[lamp, fit.head]])],
		["tail_off", join_arrays([[lamp, fit.tail]])],
		["plate_f", join_arrays([[plate, [Transform3D(Basis(), fit.plate_f)]]])],
		["plate_r", join_arrays([[plate, [Transform3D(Basis(), fit.plate_r)]]])],
	]:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, g[1])
		am.surface_set_material(am.get_surface_count() - 1, CarModel._shared(g[0]))
	_far_meshes[st_name] = am
	return am


## TileBuilder.Solids as one surface's arrays. The tangents are there only to keep parked_mesh()'s vertex format.
static func _join_solids(list: Array) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	for s in list:
		v.append_array(s.v)
		n.append_array(s.n)
		c.append_array(s.c)
	var tg := PackedFloat32Array()
	tg.resize(v.size() * 4)
	tg.fill(1.0)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TANGENT] = tg
	arr[Mesh.ARRAY_COLOR] = c
	return arr


## A BoxMesh's triangles, as [vertices, normals, indices].
static func box_arrays(size: Vector3) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var h := size * 0.5
	for face in [
		[Vector3(0, 0, 1), Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(-1, -1, 1), Vector3(1, -1, 1)],
		[Vector3(0, 0, -1), Vector3(1, 1, -1), Vector3(-1, 1, -1), Vector3(1, -1, -1), Vector3(-1, -1, -1)],
		[Vector3(1, 0, 0), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(1, -1, 1), Vector3(1, -1, -1)],
		[Vector3(-1, 0, 0), Vector3(-1, 1, -1), Vector3(-1, 1, 1), Vector3(-1, -1, -1), Vector3(-1, -1, 1)],
		[Vector3(0, 1, 0), Vector3(1, 1, 1), Vector3(-1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)],
		[Vector3(0, -1, 0), Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(-1, -1, -1), Vector3(1, -1, -1)],
	]:
		var b := v.size()
		for k in 4:
			v.append((face[k + 1] as Vector3) * h)
			n.append(face[0])
		idx.append_array(PackedInt32Array([b, b + 1, b + 2, b + 1, b + 3, b + 2]))
	return [v, n, idx]


## A CylinderMesh's triangles (radius the same all along, no rings), as [vertices, normals, indices].
static func tube_arrays(radius: float, height: float, segs: int) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var rim: Array[Vector3] = []
	for i in segs + 1:
		var a := TAU * float(i % segs) / segs
		rim.append(Vector3(sin(a), 0.0, cos(a)))
	for y in [height * 0.5, height * -0.5]:
		for r in rim:
			v.append(r * radius + Vector3(0.0, y, 0.0))
			n.append(r)
	for i in range(1, segs + 1):
		var j := i + segs + 1
		idx.append_array(PackedInt32Array([i - 1, i, j - 1, i, j, j - 1]))
	for up in [1.0, -1.0]:
		var c := v.size()
		v.append(Vector3(0.0, up * height * 0.5, 0.0))
		n.append(Vector3(0.0, up, 0.0))
		for r in rim:
			v.append(r * radius + v[c])
			n.append(n[c])
		for i in range(1, segs + 1):
			idx.append_array(PackedInt32Array([c, c + i + 1, c + i] if up > 0.0 else [c, c + i, c + i + 1]))
	return [v, n, idx]


## Box and tube arrays at several places as one surface's arrays:
## [[[vertices, normals, indices], [Transform3D (rotation and even scale), ...]], ...]. No material here has a
## texture or a normal map: the texture places and tangents only keep parked_mesh()'s vertex format.
static func join_arrays(list: Array) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for part in list:
		var a: Array = part[0]
		for xf: Transform3D in part[1]:
			var base := v.size()
			v.append_array(xf * (a[0] as PackedVector3Array))
			n.append_array(Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (a[1] as PackedVector3Array))
			for i in (a[2] as PackedInt32Array):
				idx.append(base + i)
	var tg := PackedFloat32Array()
	tg.resize(v.size() * 4)
	tg.fill(1.0)
	var uv := PackedVector2Array()
	uv.resize(v.size())
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TANGENT] = tg
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## Far off, show one low-poly mesh (far_mesh, 4 draw calls; 8 when lofted) instead of the body and its wheels. The
## lamps keep this car's own materials, so lights and brakes still show, and a patrol car's beacons go on flashing.
func set_far(far: bool) -> void:
	if far == _far:
		return
	if far and (parts.root as Node).has_node(^"ArmedBody"):
		return      # police_armed.gd has dressed it in another body, which has its own levels of detail
	_far = far
	if far and _lod == null:
		_lod = MeshInstance3D.new()
		_lod.mesh = far_mesh(style)
		_lod.set_surface_override_material(0, parts.paint)
		if parts.get("glb", false):
			CarModel.dress(_lod, parts)
			if parts.has("beacons"):
				for side in 2:
					var b := MeshInstance3D.new()
					b.mesh = CarModel.model(style).beacons[2][side]
					b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					b.material_override = (parts.beacons[side][0] as MeshInstance3D).material_override
					b.set_surface_override_material(0, CarModel._shared("car_trim"))
					_lod.add_child(b)
					(parts.beacons[side] as Array).append(b)
		else:
			_lod.set_surface_override_material(4, parts.head)
			_lod.set_surface_override_material(5, parts.tail)
		add_child(_lod)
	if _lod:
		_lod.visible = far
	(parts.root as Node3D).visible = not far
	for w in wheels:
		w.visible = not far
