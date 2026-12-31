extends Node3D
## The house types of one tile round the camera (made by house_swap.gd): one MultiMesh for each part in use, refilled when the camera has come to
## other squares. Near squares get every part, the next ones the middle model; beyond them today's plain blocks are shown, square by square.
## All in one frame, so there is never a gap or a double. The rows are made on the tile's worker; here they are only put together.

const NEAR := [26.0, 38.0, 52.0, 72.0]        # m from the camera to the edge of a square (Low, Medium, High, Ultra): every part up to here
const MIDDLE := [80.0, 115.0, 160.0, 220.0]   # ... then the middle model up to here
const STEP := 4.0
const SLACK := 6.0             # a square changes back only this much later: no flicker on the line

static var preset := 2
static var stamp := 0

var cells := {}                # 62.5 m square -> [box, today's block, what the model lacks, model shown?]
var _subs := {}                # 31.25 m square -> [box, near rows, middle rows, level: 0 near 1 middle 2 not]
var _sets := [{}, {}]          # part -> MultiMeshInstance3D, near and middle
var _was := Vector3(INF, INF, INF)
var _stamp := -1
var _box := AABB()
var refill_us := 0
var worst_us := 0


func fill(subs: Dictionary) -> void:
	var first := true
	for k: Vector2i in subs:
		var c: Array = subs[k]
		_subs[k] = [c[0], c[1], c[2], 2]
		_box = c[0] if first else _box.merge(c[0])
		first = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


static func _away(b: AABB, p: Vector3) -> float:
	return Vector2(maxf(maxf(b.position.x - p.x, p.x - b.end.x), 0.0), maxf(maxf(b.position.z - p.z, p.z - b.end.z), 0.0)).length()


func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var eye := cam.global_position
	if _stamp == stamp and eye.distance_squared_to(_was) < STEP * STEP: return
	var far: float = MIDDLE[preset] + SLACK
	var here := _away(_box, eye) <= far + 100.0
	if not here and _away(_box, _was) > far + 100.0 and _stamp == stamp:
		_was = eye
		return
	_was = eye
	_stamp = stamp
	_look(eye)


func _look(eye: Vector3) -> void:
	var t := Time.get_ticks_usec()
	var up := maxf(eye.y - _box.end.y, 0.0)
	# which 62.5 m squares show models at all, and which of their quarters in full
	var level := {}
	var changed := false
	for k: Vector2i in cells:
		var c: Array = cells[k]
		var d := Vector2(_away(c[0], eye), up).length()
		var on: bool = d < MIDDLE[preset] + (SLACK if c[3] else 0.0)
		if on != c[3]:
			c[3] = on
			changed = true
			if is_instance_valid(c[1]): c[1].visible = not on
			if is_instance_valid(c[2]): c[2].visible = on
	var show := [{}, {}]
	for k: Vector2i in _subs:
		var s: Array = _subs[k]
		var to := 2
		if cells[Vector2i(floori(k.x / 2.0), floori(k.y / 2.0))][3]:
			to = 0 if Vector2(_away(s[0], eye), up).length() < NEAR[preset] + (SLACK if s[3] == 0 else 0.0) else 1
		if to != s[3]:
			s[3] = to
			changed = true
	if not changed: return
	for k: Vector2i in _subs:
		var s: Array = _subs[k]
		if s[3] > 1: continue
		var rows: Dictionary = s[1 + s[3]]
		var all: Dictionary = show[s[3]]
		for part: String in rows:
			if not all.has(part): all[part] = PackedFloat32Array()
			all[part].append_array(rows[part])
	for l in 2:
		for part: String in show[l]: _put(l, part, show[l][part])
		for part: String in _sets[l]:
			if not show[l].has(part): _sets[l][part].visible = false
	refill_us = Time.get_ticks_usec() - t
	worst_us = maxi(worst_us, refill_us)


func _put(l: int, part: String, rows: PackedFloat32Array) -> void:
	var node: MultiMeshInstance3D = _sets[l].get(part)
	if node == null:
		node = MultiMeshInstance3D.new()
		var m := MultiMesh.new()
		m.transform_format = MultiMesh.TRANSFORM_3D
		m.use_custom_data = true
		m.mesh = HouseTypes._m[part]
		node.multimesh = m
		node.name = "%s_%s" % [["Near", "Middle"][l], part]
		if HouseTypes.flat(part): node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_sets[l][part] = node
	var mm := node.multimesh
	var n := rows.size() / 16
	if mm.instance_count < n: mm.instance_count = maxi(4, nearest_po2(n))
	mm.visible_instance_count = n
	mm.custom_aabb = _box
	rows.resize(mm.instance_count * 16)
	mm.buffer = rows
	node.visible = true
