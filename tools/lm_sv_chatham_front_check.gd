extends SceneTree
## godot --headless --path . -s tools/lm_sv_chatham_front_check.gd : SKIP points, models, materials, solids against the tile.
func _init() -> void:
	Terrain.setup()
	var bad := 0
	var d: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_-1_0.json"))
	var firsts := []
	var lanes := []
	for f: Dictionary in d:
		var p: Array = f.get("p", [])
		if p.size() < 4: continue
		var t: Dictionary = f["t"]
		if t.has("building") and not t.has("highway"):
			firsts.append(Vector2(p[0], p[1]) * 0.1)
		elif t.get("highway", "") in ["primary", "tertiary", "unclassified", "residential", "service"]:
			var w: float = {"primary": 11.0, "tertiary": 8.5, "service": 4.0}.get(t["highway"], 6.5)
			for i in range(0, p.size() - 3, 2):
				lanes.append([Vector2(p[i], p[i + 1]) * 0.1, Vector2(p[i + 2], p[i + 3]) * 0.1, w * 0.5])
	for q: Vector2 in LmSvChathamFront.SKIP:
		var n := 0
		for a: Vector2 in firsts:
			if a.distance_to(q) < 1.5: n += 1
		if n != 1:
			print("SKIP ", q, " matches ", n, " outlines")
			if n == 0: bad += 1
		if not LandmarkSets.skipped(q): bad += 1
		for l in [LmRochester.SKIP, LmChatham.SKIP, LmMaritime.SKIP, LmGillingham.SKIP, LmStrood.SKIP, LmRainham.SKIP, LmBridges.SKIP]:
			for a: Vector2 in l:
				if a.distance_to(q) < 1.5: print("also in another list: ", q); bad += 1
	var tris := 0
	for f in LmSvChathamFront.factories("-1_0"):
		var n: Node3D = f.call()
		var kinds := {}
		for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			kinds[String(mi.name).left(3)] = true
			for s in mi.mesh.get_surface_count():
				var nm := mi.mesh.surface_get_material(s).resource_name
				var short := nm.trim_prefix(LmSvChathamFront.K)
				if not nm.begins_with(LmSvChathamFront.K) or not (LmSvChathamFront._shaders.has(short) or Landmarks._mats.has(nm)):
					print("no material: ", n.name, " ", nm); bad += 1
				if mi.visibility_range_begin == 0.0:
					tris += (mi.mesh as ArrayMesh).surface_get_array_index_len(s) / 3
		if kinds.size() != 2: print("near or far missing: ", n.name); bad += 1
		for cs: CollisionShape3D in n.find_children("*", "CollisionShape3D", true, false):
			var fs: PackedVector3Array = (cs.shape as ConcavePolygonShape3D).get_faces()
			for i in range(0, fs.size(), 6):
				var a := Vector2(fs[i].x, fs[i].z)
				var b := Vector2(fs[i + 1].x, fs[i + 1].z)
				for l: Array in lanes:
					var c := Geometry2D.get_closest_points_between_segments(a, b, l[0], l[1])
					var gap := c[0].distance_to(c[1]) - float(l[2])
					if gap < 0.4:
						print("%s: " % ("SOLID IN A LANE" if gap < 0.0 else "close to a lane"), n.name, " ", a, " ", b, " gap ", snappedf(gap, 0.01))
						if gap < 0.0: bad += 1
		n.free()
	var outside := LmSvChathamFront.factories("0_0").size()
	print("CHECK ", "OK" if bad == 0 and outside == 0 else "FAILED %d" % bad, ", near triangles ", tris)
	quit(0 if bad == 0 else 1)
