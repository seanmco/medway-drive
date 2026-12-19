extends SceneTree
## Builds one tile exactly as the game does and lists building wall and collision triangles near a point.
##   godot --headless --script tools/wall_probe.gd -- <x> <z> [radius]
func _init() -> void:
	Terrain.setup()
	var a := OS.get_cmdline_user_args()
	var q := Vector2(float(a[0]), float(a[1]))
	var r := float(a[2]) if a.size() > 2 else 4.0
	var key := "%d_%d" % [floori(q.x / 1000.0), floori(q.y / 1000.0)]
	if a.size() > 3: key = a[3]
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://data/tiles/t_%s.json" % key))
	var res: Dictionary = TileBuilder.build(data, key)
	for part in [["walls", res.walls[0]], ["roofs", res.roofs[0]], ["gwalls", res.get("gwalls", [PackedVector3Array()])[0]], ["parkcol", res.get("parkcol", PackedVector3Array())], ["col", res.col], ["detail", res.detail[0]]]:
		var v: PackedVector3Array = part[1]
		var hits := 0
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for i in range(0, v.size() - 2, 3):
			var p0 := Vector2(v[i].x, v[i].z)
			var p1 := Vector2(v[i + 1].x, v[i + 1].z)
			var p2 := Vector2(v[i + 2].x, v[i + 2].z)
			var dd := minf(Geometry2D.get_closest_point_to_segment(q, p0, p1).distance_to(q), minf(Geometry2D.get_closest_point_to_segment(q, p1, p2).distance_to(q), Geometry2D.get_closest_point_to_segment(q, p2, p0).distance_to(q)))
			if dd < r or Geometry2D.point_is_inside_triangle(q, p0, p1, p2):
				hits += 1
				for k in 3:
					lo = lo.min(v[i + k])
					hi = hi.max(v[i + k])
		print("WALLPROBE %s: %d triangles within %.0f m%s" % [part[0], hits, r, (" spanning %s to %s" % [lo, hi]) if hits > 0 else ""])
	var segs: PackedFloat32Array = res.segs
	for i in range(0, segs.size(), TileBuilder.SEG):
		var p := Geometry2D.get_closest_point_to_segment(q, Vector2(segs[i], segs[i + 1]), Vector2(segs[i + 2], segs[i + 3]))
		if p.distance_to(q) < r:
			var road: Array = res.roads[int(segs[i + 4])]
			print("WALLPROBE road %s (%s, %.1f m wide) heights %.2f..%.2f" % [road[0], road[2], road[3], segs[i + 5], segs[i + 6]])
	var pk: PackedFloat32Array = res.get("parked", PackedFloat32Array())
	for i in range(0, pk.size(), 6):
		var c := Vector2(pk[i], pk[i + 2])
		if c.distance_to(q) > r * 3.0: continue
		var best := INF
		var half := 0.0
		var nm := ""
		for s in range(0, segs.size(), TileBuilder.SEG):
			var d := Geometry2D.get_closest_point_to_segment(c, Vector2(segs[s], segs[s + 1]), Vector2(segs[s + 2], segs[s + 3])).distance_to(c)
			if d < best:
				best = d
				half = float(res.roads[int(segs[s + 4])][3]) * 0.5
				nm = res.roads[int(segs[s + 4])][0]
		print("WALLPROBE parked car at (%.1f, %.1f): %.2f m from the centre of %s (half width %.2f), inner edge %.2f m inside the kerb" % [c.x, c.y, best, nm, half, half - (best - 0.86)])
	# hand-built models for this tile: landmark factories and bridge dressing
	var nodes: Array = []
	for maker in LandmarkSets.factories(key):
		var built = (maker as Callable).call() if maker is Callable else maker
		if built is Array: nodes.append_array(built)
		elif built is Node: nodes.append(built)
	nodes.append_array(LmBridges.build(key, LmBridges.prepare(key)))
	for n in nodes:
		_scan(n, Transform3D.IDENTITY, q, r, String(n.name))
	print("WALLPROBE ground %.2f" % Terrain.height(q.x, q.y))
	quit(0)


func _scan(n: Node, parent: Transform3D, q: Vector2, r: float, top: String) -> void:
	var xf := parent
	if n is Node3D:
		xf = parent * (n as Node3D).transform
	var faces := PackedVector3Array()
	var kind := ""
	if n is MeshInstance3D and (n as MeshInstance3D).mesh:
		faces = (n as MeshInstance3D).mesh.get_faces()
		kind = "mesh"
	elif n is CollisionShape3D and (n as CollisionShape3D).shape is ConcavePolygonShape3D:
		faces = ((n as CollisionShape3D).shape as ConcavePolygonShape3D).get_faces()
		kind = "COLLISION"
	if not faces.is_empty():
		var hits := 0
		var lo := Vector3(INF, INF, INF)
		var hi := Vector3(-INF, -INF, -INF)
		for i in range(0, faces.size() - 2, 3):
			var a := xf * faces[i]
			var b := xf * faces[i + 1]
			var c := xf * faces[i + 2]
			var p0 := Vector2(a.x, a.z)
			var p1 := Vector2(b.x, b.z)
			var p2 := Vector2(c.x, c.z)
			var dd := minf(Geometry2D.get_closest_point_to_segment(q, p0, p1).distance_to(q), minf(Geometry2D.get_closest_point_to_segment(q, p1, p2).distance_to(q), Geometry2D.get_closest_point_to_segment(q, p2, p0).distance_to(q)))
			if dd < r or Geometry2D.point_is_inside_triangle(q, p0, p1, p2):
				hits += 1
				lo = lo.min(a).min(b).min(c)
				hi = hi.max(a).max(b).max(c)
		if hits > 0:
			print("WALLPROBE model %s %s: %d triangles, spanning %s to %s" % [top, kind, hits, lo, hi])
	for ch in n.get_children():
		_scan(ch, xf, q, r, top)