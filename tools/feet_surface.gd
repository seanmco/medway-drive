extends SceneTree
# where the drawn surface lies above what a person's ground ray hits: tile by tile, by layer
const Layers = preload("res://scripts/layers.gd")
const Main = preload("res://scripts/main.gd")
func body(faces: PackedVector3Array, layer: int) -> int:
	if faces.is_empty(): return 0
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(faces)
	cs.shape = sh
	b.add_child(cs)
	get_root().add_child(b)
	return faces.size() / 3
func _initialize() -> void:
	_go()
func _go() -> void:
	Terrain.setup()
	await process_frame
	for key in ["0_0", "-2_-1", "1_1"]:
		var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
		var res: Dictionary = TileBuilder.build(data if data is Array else [], key)
		var t0 := Time.get_ticks_usec()
		var n := [body(res.ground.faces, Layers.TERRAIN), body(res.col, Layers.WORLD)]
		for li in 8:
			n.append(body(res.layers[li][0], 1 << (12 + li)))
		print(key, " tris terrain, col, layers 0-7: ", n, " tar ", (res.layers[5][0] as PackedVector3Array).size() / 3)
		await physics_frame
		await physics_frame
		var sp := get_root().get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.new()
		for li in [3, 4, 5, 6]:
			var v: PackedVector3Array = res.layers[li][0]
			var d := PackedFloat32Array()
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			if v.is_empty(): continue
			for s in 4000:
				var i := rng.randi() % (v.size() / 3) * 3
				var p := (v[i] + v[i + 1] + v[i + 2]) / 3.0
				q.collision_mask = 0xFF000
				q.from = p + Vector3.UP * 0.9
				q.to = p + Vector3.DOWN * 0.45
				var top := sp.intersect_ray(q)
				q.collision_mask = Layers.SOLID
				var h := sp.intersect_ray(q)
				if top.is_empty() or h.is_empty(): continue
				d.append(top.position.y - h.position.y)
			d.sort()
			var c := d.size()
			if c > 0:
				print("  layer %d n %d gap p5 %.3f p50 %.3f p95 %.3f max %.3f min %.3f" % [li, c, d[c / 20], d[c / 2], d[c * 19 / 20], d[-1], d[0]])
		for c in get_root().get_children():
			if c is StaticBody3D: c.free()
	quit()