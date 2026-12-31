class_name PlantField
extends Node3D
## The trees and bushes of one tile near the camera: one MultiMesh for each model in use (near, middle, shadow), refilled
## whenever the camera has moved a few metres. So a tile costs a handful of nodes and draws however its trees are spread,
## and no far tree is ever sent to the graphics card at full detail. Made by PlantKit.plants().

const STEP := 6.0            # metres the camera moves before a refill
const SLACK := 11.0          # taken in beyond each ring, so that nothing is missing before the next refill
const CELL := 32.0

var _mid := Vector3.ZERO
var _half := Vector2.ZERO      # half the size of the field
var _cells := {}               # Vector2i -> [models, places x z in turn, rows for the camera, rows for the shadow]
var _reach: Array = []         # near to, middle to, -, shadow to
var _was := Vector3(INF, INF, INF)
var _sets := {}                # ring * 100 + model -> MultiMeshInstance3D
var _todo: Array = []
var stamp := 0                 # PlantKit.stamp when the rings were taken
var _made := 0                 # and when this node was made
var refill_us := 0             # how long the last refill took


func fill(list: PackedFloat32Array, reach: Array) -> void:
	_reach = reach
	_made = stamp
	var n := list.size() / PlantKit.STRIDE
	if n == 0:
		set_process(false)
		return
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for i in n:
		var p := Vector3(list[i * 8 + 1], list[i * 8 + 2], list[i * 8 + 3])
		lo = lo.min(p)
		hi = hi.max(p)
	_mid = (lo + hi) * 0.5
	_half = Vector2(hi.x - lo.x, hi.z - lo.z) * 0.5
	for i in n:
		var q := i * 8
		var id := Vector2i(floori(list[q + 1] / CELL), floori(list[q + 3] / CELL))
		if not _cells.has(id):
			_cells[id] = [PackedInt32Array(), PackedVector3Array(), [], []]
		var c: Array = _cells[id]
		c[0].append(int(list[q]))
		c[1].append(Vector3(list[q + 1], list[q + 2], list[q + 3]))
		c[2].append(PlantKit.row(list, q, _mid, false))
		c[3].append(PlantKit.row(list, q, _mid, true))


## The graphics preset or the player's tree distance has changed: other rings for what stands here.
func _new_rings() -> void:
	stamp = PlantKit.stamp
	_reach = PlantKit.rings()
	for n: Node in _sets.values(): n.queue_free()
	_sets.clear()
	_todo.clear()
	_was = Vector3(INF, INF, INF)
	for c in get_children():
		if (c.name as String).begins_with("Far_"): PlantKit.far_ring(c, _reach[1], _reach[2])


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # the settings are changed while the game stands still
	# main.gd hangs the far pictures on some frames after this node: if the setting changed meanwhile they still have the old rings
	child_entered_tree.connect(func(c: Node) -> void:
		if stamp != _made and (c.name as String).begins_with("Far_"):
			var now: Array = PlantKit.rings()
			PlantKit.far_ring(c, now[1], now[2]))


func _process(_dt: float) -> void:
	if stamp != PlantKit.stamp and PlantKit.force == "": _new_rings()
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := to_local(cam.global_position)
	if _todo.is_empty():
		if eye.distance_squared_to(_was) < STEP * STEP:
			return
		# after a jump (or at the start) everything at once, otherwise one ring in each frame
		var jump := eye.distance_squared_to(_was) > 400.0
		_was = eye
		_todo = [0, 1, 3]
		if jump:
			while not _todo.is_empty(): _refill(eye, _todo.pop_front())
			return
	_refill(eye, _todo.pop_front())


func _refill(eye: Vector3, ring: int) -> void:
	var t := Time.get_ticks_usec()
	var out := {}        # model -> rows
	var far: float = _reach[ring] + SLACK if _reach[ring] > 0.0 else 0.0
	# the changeover between models lies wholly before the end of the nearer ring, so the middle one starts that much earlier
	var from: float = maxf(0.0, _reach[0] - 6.0 - SLACK) if ring == 1 else 0.0
	if far > 0.0 and absf(eye.x - _mid.x) < _half.x + far and absf(eye.z - _mid.z) < _half.y + far:
		var rows := 3 if ring == 3 else 2
		for cx in range(floori((eye.x - far) / CELL), floori((eye.x + far) / CELL) + 1):
			for cz in range(floori((eye.z - far) / CELL), floori((eye.z + far) / CELL) + 1):
				var c = _cells.get(Vector2i(cx, cz))
				if c == null: continue
				for j in c[0].size():
					var d: float = eye.distance_to(c[1][j])
					if d < from or d > far: continue
					var n: int = PlantKit.model(c[0][j], ring)
					if not out.has(n): out[n] = PackedFloat32Array()
					out[n].append_array(c[rows][j])
	var box := AABB(eye - _mid - Vector3(far + 15.0, far + 40.0, far + 15.0), Vector3(far + 15.0, far + 40.0, far + 15.0) * 2.0)
	for n: int in out:
		_put(ring * 100 + n, out[n], box)
	for id: int in _sets:
		if id / 100 == ring and not out.has(id % 100): _sets[id].visible = false
	refill_us = Time.get_ticks_usec() - t

func _put(id: int, rows: PackedFloat32Array, box: AABB) -> void:
	var n := rows.size() / 16
	var ring := id / 100
	var node: MultiMeshInstance3D = _sets.get(id)
	if node == null:
		node = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = PlantKit.mesh(id % 100, ring)
		node.multimesh = mm
		node.position = _mid
		node.name = "%s_%d" % [["Near", "Middle", "", "Shade"][ring], id % 100]
		node.material_override = PlantKit.material(_reach[0] if ring == 1 else 0.0, _reach[ring], [4.0, 6.0, 0.0, 0.1][ring], {"shade": true} if ring == 3 else {})
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if ring == 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		_sets[id] = node
	var mm := node.multimesh
	if mm.instance_count < n:
		mm.instance_count = maxi(8, nearest_po2(n))
	mm.visible_instance_count = n
	mm.custom_aabb = box
	rows.resize(mm.instance_count * 16)
	mm.buffer = rows
	node.visible = true