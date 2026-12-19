class_name TrafficCar
extends AnimatableBody3D
## One traffic car, moved along a short route of road segments (centrelines).
## The car's position is the centreline point plus a lane offset to the left, measured
## across a smoothed direction so it rounds corners instead of jumping.

var sys: Traffic
var route := []          # directed segments; route[0] may already be behind the car
var s := 0.0             # distance travelled along route[0] onwards
var speed := 0.0
var target_speed := 0.0
var limit := 12.0
var lane_pick := 0
var alive := true
var rb_exit := -1        # exits still to pass on the current roundabout
var rb_len := 0.0
var tail: StandardMaterial3D
var parts := {}          # what CarModel.body() returned (lamp materials); lights stay off, there is no night yet
var wheel_r := 0.34      # this car's wheel radius
## The drawn road surface and the bridge decks' collision surface lie about this far above the
## centreline heights in the route, so this is where the tyres' undersides belong.
const ROAD_LIFT := 0.04
var wheels: Array[Node3D] = []


func _init(owner_sys: Traffic, col: Color, lane: int) -> void:
	sys = owner_sys
	lane_pick = lane
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	var style: String = ["hatch", "civic", "fiesta", "golf", "golf", "fiesta", "civic"][lane * 2 % 7 if randf() < 0.5 else randi() % 7]
	if randf() < 0.03:
		style = "wedge" if randf() < 0.5 else "gt"
	var st: Dictionary = CarModel.STYLES[style]
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(st.hw) * 2.0, 1.1, float(st.get("len", 4.2)) + 0.1)
	cs.shape = box
	cs.position = Vector3(0, 0.85, 0)
	add_child(cs)
	var m := CarModel.body(col, 1.0, false, style)
	add_child(m.root)
	tail = m.tail
	parts = m
	wheel_r = st.wr
	var wx: float = st.hw - 0.14
	var wz: float = st.wz
	for spec in [[-wx, wz], [wx, wz], [-wx, -wz], [wx, -wz]]:
		var w := CarModel.wheel()
		w.scale = Vector3.ONE * ((st.wr as float) / 0.34)
		w.position = Vector3(spec[0], st.wr, spec[1])
		add_child(w)
		wheels.append(w)


static func _len(seg: Dictionary) -> float:
	return (seg.a as Vector2).distance_to(seg.b)


func start(seg: Dictionary, frac: float) -> bool:
	route = [seg]
	s = _len(seg) * frac
	if not _extend():
		return false
	limit = sys.SPEED.get(seg.road[2], 11.0)
	speed = limit * 0.7
	_place(0.0)
	return true


## Keep at least ~120 m of road ahead.
func _extend() -> bool:
	var ahead := -s
	for seg in route:
		ahead += _len(seg)
	var guard := 0
	while ahead < 120.0 and guard < 40:
		guard += 1
		var n: Dictionary = sys.next_seg(route[route.size() - 1], self)
		if n.is_empty():
			return ahead > 8.0
		route.append(n)
		ahead += _len(n)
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
	var w: float = road[3]
	var ow: int = road[4] if road.size() > 4 else 0
	if ow == 0:
		return w * 0.25
	var n: int = maxi(1, road[5] if road.size() > 5 else 1)
	var k := mini(lane_pick, n - 1)
	return w * 0.5 - (k + 0.5) * w / n


func on_rb() -> bool:
	return Traffic.is_rb(_at(s)[3].road)


## [distance, point] of the next roundabout entry within `within` metres, or [].
func rb_entry_ahead(within: float) -> Array:
	var acc := -s
	for i in route.size():
		var seg: Dictionary = route[i]
		if i > 0 and Traffic.is_rb(seg.road) and not Traffic.is_rb(route[i - 1].road) and acc > -2.0:
			return [maxf(acc, 0.0), seg.a]
		acc += _len(seg)
		if acc > within:
			break
	return []


func fwd2() -> Vector2:
	var f := global_transform.basis.z
	return Vector2(f.x, f.z).normalized()


func bend_speed() -> float:
	var d := 12.0 + speed * 1.6
	var here: Array = _at(s)
	var there: Array = _at(s + d)
	var ang := acos(clampf((here[2] as Vector2).dot(there[2]), -1.0, 1.0))
	if ang < 0.05:
		return 99.0
	return maxf(4.0, sqrt(3.2 * d / ang))


func drive(dt: float) -> void:
	var acc := 2.6 if target_speed > speed else 6.5
	var was := speed
	speed = move_toward(speed, target_speed, acc * dt)
	s += speed * dt
	CarModel.set_brake(parts, speed < was - 0.01 or speed < 0.3, 3.5)
	# drop segments well behind, add more ahead
	while route.size() > 2 and s > _len(route[0]) + 12.0:
		s -= _len(route[0])
		var was_rb := Traffic.is_rb(route[0].road)
		route.pop_front()
		if was_rb and not Traffic.is_rb(route[0].road):
			sys.rb_done += 1
	if not _extend():
		var left := -s
		for seg in route:
			left += _len(seg)
		if left < 3.0:
			alive = false
			return
	_place(dt)


func _place(dt: float) -> void:
	var p0: Array = _at(maxf(s - 4.0, 0.0))
	var p1: Array = _at(s + 4.0)
	var here: Array = _at(s)
	var dir: Vector2 = ((p1[0] as Vector2) - (p0[0] as Vector2))
	if dir.length() < 0.01:
		dir = here[2]
	dir = dir.normalized()
	limit = sys.SPEED.get(here[3].road[2], 11.0)
	var off := _lane_offset(here[3].road)
	var c: Vector2 = here[0] + Vector2(dir.y, -dir.x) * off
	var pos := Vector3(c.x, (here[1] as float) + ROAD_LIFT, c.y)
	var f3 := Vector3(dir.x, ((p1[1] as float) - (p0[1] as float)) / 8.0, dir.y).normalized()
	global_transform = Transform3D(Basis.looking_at(-f3, Vector3.UP), pos)
	for w in wheels:
		w.rotation.x += speed * dt / wheel_r
