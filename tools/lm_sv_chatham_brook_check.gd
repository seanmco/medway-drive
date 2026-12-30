extends SceneTree
## Checks lm_sv_chatham_brook.gd: factories run, every surface has a game material, and a car-sized box swept along
## every mapped car road, and a person-sized one along the footways, touches none of its collision.
func _init() -> void:
	Terrain.setup()
	var world := Node3D.new()
	root.add_child(world)
	var tris := 0
	for mk: Callable in LmSvChathamBrook.factories("-1_0"):
		var t0 := Time.get_ticks_usec()
		var n: Node3D = mk.call()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		world.add_child(n)
		var bare := 0
		var c := [0, 0]
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			for s in mi.mesh.get_surface_count():
				var al := mi.mesh.surface_get_arrays(s)
				var cnt: int = (al[Mesh.ARRAY_INDEX].size() if al[Mesh.ARRAY_INDEX] != null else al[Mesh.ARRAY_VERTEX].size()) / 3
				c[1 if mi.visibility_range_begin > 0.0 else 0] += cnt
				if mi.get_surface_override_material(s) == null and mi.material_override == null and mi.mesh.surface_get_material(s) == null: bare += 1
		print("CHECK %s: %.0f ms, near %d far %d tris, surfaces without material %d, bodies %d" % [n.name, ms, c[0], c[1], bare, n.find_children("*", "StaticBody3D", true, false).size()])
	await physics_frame
	await physics_frame
	var sp := world.get_world_3d().direct_space_state
	var hits := {}
	var samples := 0
	for f in JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_-1_0.json")):
		var hw: String = f.t.get("highway", "")
		var foot := hw in ["footway", "steps", "path"]
		if hw == "" or not (TileBuilder.ROAD.has(hw) or foot) or hw == "corridor": continue
		var box := BoxShape3D.new()
		box.size = Vector3(0.6, 1.5, 0.6) if foot else Vector3(2.0, 1.2, 2.0)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = box
		var p: Array = f.p
		for i in range(0, p.size() - 2, 2):
			var a := Vector2(p[i], p[i + 1]) * 0.1
			var b := Vector2(p[i + 2], p[i + 3]) * 0.1
			if not Rect2(-420, 440, 360, 480).has_point(a): continue
			var k := maxi(1, int(a.distance_to(b)))
			for j in k + 1:
				var c := a.lerp(b, float(j) / k)
				var h := Terrain.height(c.x, c.y)
				if f.has("e") and f.e.size() * 2 == p.size(): h = lerpf(f.e[i / 2], f.e[i / 2 + 1], float(j) / k) * 0.1
				q.transform = Transform3D(Basis(Vector3.UP, -(b - a).angle()), Vector3(c.x, h + 1.3, c.y))
				samples += 1
				for r in sp.intersect_shape(q, 4):
					var who: String = (r.collider as Node).get_parent().name
					hits["%s x %s %s at (%.0f, %.0f)" % [who, hw, f.t.get("name", ""), c.x, c.y]] = true
	print("CHECK swept %d places, touching: %d" % [samples, hits.size()])
	for h in hits: print("CHECK   ", h)
	quit()
