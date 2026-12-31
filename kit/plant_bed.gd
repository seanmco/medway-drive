class_name PlantBed
extends Node3D
## The hedges and the grass of one tile. Every row of a MultiMesh is made once and kept by cells; when the camera has moved a
## few metres the cells near it are put together again, whole cells at a time. So a tile costs a handful of nodes however
## many hedges and tufts it has. Which model shows at which distance is settled piece by piece in the shader.
## Made by PlantKit.hedges() and PlantKit.grasses().

const STEP := 4.0             # metres the camera moves before a refill
const SLACK := 9.0            # taken in beyond each ring, so that nothing is missing before the next refill

var _sets: Array = []         # each: cells, size, from, to, node, ring, more
var _far: Array = []          # blocks of the far ring: node, half its width, more
var grass := false
var stamp := 0                # PlantKit.stamp when the rings were taken
var _was := Vector3(INF, INF, INF)
var _todo: Array = []
var refill_us := 0            # how long the longest refill of one set took since it was last set to 0


## cells: Vector2i -> rows of 16 numbers, places measured from this node. ring: PlantKit.bed_ring(), more: PlantKit.material().
func add_set(name_: String, cells: Dictionary, size: float, ring: int, mesh: Mesh, more: Dictionary, shadow_only: bool) -> void:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	node.multimesh = mm
	node.name = name_
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow_only else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	add_child(node)
	var s := {"cells": cells, "size": size, "node": node, "ring": ring, "more": more}
	_sets.append(s)
	_ring(s)


func _ring(s: Dictionary) -> void:
	var r := PlantKit.bed_ring(grass, s.ring)
	s.from = r[0]
	s.to = r[1]
	s.node.material_override = PlantKit.material(r[0], r[1], r[2], s.more)


func add_far(node: GeometryInstance3D, half: float, more: Dictionary) -> void:
	_far.append([node, half, more])
	_far_ring(_far[-1])
	add_child(node)


func _far_ring(e: Array) -> void:
	var r := PlantKit.bed_ring(grass, 3)
	e[0].material_override = PlantKit.material(r[0], r[1], r[2], e[2])
	e[0].visibility_range_end = r[1] + e[1] + 4.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS      # the settings are changed while the game stands still


func _process(_dt: float) -> void:
	if _sets.is_empty(): return
	if stamp != PlantKit.stamp:
		stamp = PlantKit.stamp
		for s: Dictionary in _sets: _ring(s)
		for e: Array in _far: _far_ring(e)
		_todo.clear()
		_was = Vector3(INF, INF, INF)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := to_local(cam.global_position)
	if _todo.is_empty():
		var far := eye.distance_squared_to(_was)
		if far < STEP * STEP:
			return
		_was = eye
		_todo = range(_sets.size())
		if far > 400.0:         # after a jump, or at the start, everything at once
			while not _todo.is_empty(): _refill(eye, _sets[_todo.pop_front()])
			return
	_refill(eye, _sets[_todo.pop_front()])


func _refill(eye: Vector3, s: Dictionary) -> void:
	var t := Time.get_ticks_usec()
	var size: float = s.size
	var far: float = s.to + SLACK
	var near: float = s.from - SLACK - 6.0
	var rows := PackedFloat32Array()
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	if absf(eye.y) < far + 120.0:
		for cx in range(floori((eye.x - far) / size), floori((eye.x + far) / size) + 1):
			for cz in range(floori((eye.z - far) / size), floori((eye.z + far) / size) + 1):
				var c = s.cells.get(Vector2i(cx, cz))
				if c == null: continue
				var x := absf(eye.x - (cx + 0.5) * size)
				var z := absf(eye.z - (cz + 0.5) * size)
				if Vector2(maxf(x - size * 0.5, 0.0), maxf(z - size * 0.5, 0.0)).length() > far: continue
				if Vector2(x + size * 0.5, z + size * 0.5).length() < near: continue       # wholly in the ring before
				rows.append_array(c[0])
				lo = lo.min(c[1])
				hi = hi.max(c[2])
	var node: MultiMeshInstance3D = s.node
	var n := rows.size() / 16
	node.visible = n > 0
	if n > 0:
		var mm := node.multimesh
		if mm.instance_count < n: mm.instance_count = maxi(8, nearest_po2(n))
		mm.visible_instance_count = n
		mm.custom_aabb = AABB(lo, hi - lo).grow(4.0)
		rows.resize(mm.instance_count * 16)
		mm.buffer = rows
	refill_us = maxi(refill_us, Time.get_ticks_usec() - t)